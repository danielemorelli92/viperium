local _, addon = ...
local Model, Codec = addon.GroupModel, addon.GroupWire
local Groups = {}
Groups.__index = Groups
addon.Groups = Groups

local max = 4294967295
local roles = { TANK = "T", HEALER = "H", DAMAGER = "D" }

local function copy(row)
    local result = {}
    for key, value in pairs(row) do
        result[key] = value
    end
    return result
end

function Groups.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Groups)
    self:reset()
    return self
end

function Groups:reset()
    self.questShare = addon.QuestShare.new(self)
    self.transport, self.guild, self.probe, self.matches = nil, nil, nil, nil
    self.pending, self.nextProbe, self.nextReply, self.nextScan = {}, 0, 0, 0
end

function Groups:data(create)
    local guild = self.core.guild
    if guild and type(guild.groups) ~= "table" and create then
        guild.groups = {}
    end
    return guild and type(guild.groups) == "table" and guild.groups or nil
end

function Groups:ready()
    return self.transport and self.core:verified()
end

function Groups:start(now)
    if not self.transport and self.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
    if self.transport and self.guild ~= self.core.guild then
        self.guild = self.core.guild
        if next(self:data() or {}) then
            self.probe = now + self.platform.jitter()
        end
    end
end

function Groups:touch()
    local now = self.platform:time()
    if now and now >= self.nextProbe and self:ready() and self.transport:enqueue({ "H" }) then
        self.nextProbe = now + 45 + self.platform.jitter()
    end
end

function Groups:get(key)
    local data = self:data()
    local record = data and data[key]
    if self:ready() and record and self.core.roster.members[record.current.owner] then
        return record
    end
end

function Groups:canModerate(actor)
    local core = self.core
    return addon.Permissions.can(core.roster, core.policy.master, core.policy.deputy, actor, "moderatePublic")
end

function Groups:capacity()
    local platform, api = self.platform, self.platform.api
    local count = platform:read(api.GetNumGroupMembers)
    if addon.isInteger(count, 1, 40) then
        return count
    end
    return platform:read(api.IsInGroup) == false and 1 or 0
end

function Groups:zone()
    local api = self.platform.api.C_Map
    local zone = api and self.platform:read(api.GetBestMapForUnit, "player")
    return addon.isInteger(zone, 1, max) and zone or 0
end

function Groups:role()
    local profile = self.core.profiles:localProfile(self.core.character)
    return roles[addon.MemberDirectory.combatRole(profile)]
end

function Groups:partyMembers(size)
    local members = {}
    for i = 1, math.min(size - 1, 4) do
        local guid = self.platform:read(self.platform.api.UnitGUID, "party" .. i)
        if addon.isGUID(guid) then
            members[guid] = true
        end
    end
    return members
end

function Groups:reservations(record, size)
    local row, confirmed = record.current, 0
    local counted = self:partyMembers(size)
    for guid, app in pairs(record.applications) do
        local decision = record.decisions[guid]
        if
            not counted[guid]
            and app.status == "A"
            and decision
            and decision.status == "A"
            and decision.application == app.revision
            and Model.eligible(row, self.core.roster.members[guid], app.role)
        then
            confirmed = confirmed + 1
        end
    end
    return confirmed
end

function Groups:available(record)
    local row = record.current
    local size, reserved = row.size, row.reserved
    if row.owner == self.core.character then
        local current = self:capacity()
        size = current > 0 and current or size
        reserved = self:reservations(record, size)
    end
    return math.max(0, row.capacity - math.max(1, size) - reserved)
end

function Groups:prune(at)
    local data = self:data()
    for key, record in pairs(data or {}) do
        if record.current.expires < at - Model.retention then
            addon.Finalizations.help(self.core, record)
            data[key] = nil
        end
    end
    for key, pending in pairs(self.pending) do
        if pending.untilAt < at then
            self.pending[key] = nil
        end
    end
end

function Groups:acceptSnapshot(row, actor, at)
    if
        not self:ready()
        or row.owner ~= actor
        or not self.core.roster.members[actor]
        or not Model.valid(row, at)
        or Model.raidText(row.title)
    then
        return false
    end
    local key, data = Model.key(row), self:data(true)
    local record = data[key]
    if record then
        local previous = record.current
        if
            row.kind ~= previous.kind
            or row.created ~= previous.created
            or row.expires ~= previous.expires
            or row.changed < previous.changed
            or row.revision <= previous.revision
            or previous.state ~= "O"
        then
            return false
        end
        record.current = row
        addon.Finalizations.help(self.core, record)
        return true
    end
    local count = 0
    self:prune(at)
    for _ in pairs(data) do
        count = count + 1
    end
    if count >= Model.maxEntries then
        return false
    end
    data[key] = { current = row, applications = {}, decisions = {} }
    addon.Finalizations.help(self.core, data[key])
    local role = actor ~= self.core.character and self:role()
    if
        role
        and row.state == "O"
        and Model.eligible(row, self.core.roster.members[self.core.character], role)
    then
        self.core:notify("noticeGroup", false, row.title, key, "groups", key, row.changed)
    end
    for pendingKey, pending in pairs(self.pending) do
        if pending.key == key then
            self.pending[pendingKey] = nil
            self:acceptAction(pending.lead, pending.action, pending.actor, at)
        end
    end
    return true
end

function Groups:publish(row)
    self.transport:enqueue(Codec.fragments(row))
end

function Groups:save(input, expected)
    if not self:ready() then
        return "unavailable"
    end
    local at, me = self.platform:serverTime(), self.core.character
    if not at or not Model.kinds[input.kind] then
        return "groupInvalid"
    end
    local row = copy(input)
    if expected then
        local record = self:get(Model.key(expected))
        if
            not record
            or not Model.sameListing(record.current, expected)
            or expected.owner ~= me
            or not Model.active(record, at)
        then
            return "groupConflict"
        end
        expected = record.current
        row.id, row.created, row.kind, row.expires =
            expected.id, expected.created, expected.kind, expected.expires
        row.revision = expected.revision + 1
    else
        if not Model.duration(row.kind, input.duration) then
            return "groupInvalid"
        end
        self.serial = self.serial + 1
        row.id, row.created, row.revision = self.platform:nonce(me .. ":group:" .. self.serial), at, 1
        row.expires = at + input.duration
    end
    row.owner, row.changed, row.state, row.size = me, at, "O", self:capacity()
    row.start = row.start or (expected and expected.start or at)
    row.reserved = expected and expected.reserved or 0
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, me, at) then
        return "groupInvalid"
    end
    self:publish(row)
    self:observeQuests(self:get(Model.key(row)))
    if addon.DebugLog then
        addon.DebugLog.event("group_published")
    end
    return "groupSaved", Model.key(row)
end

function Groups:sendAction(lead, record, data)
    if not self.transport.outbox:canEnqueue() then
        return false
    end
    local packet = Codec.action(lead, record.current, data)
    local kind, action = Codec.decodeAction(packet, data.at)
    if kind and self:acceptAction(kind, action, self.core.character, data.at) then
        self.transport:enqueue({ packet })
        return true
    end
    return false
end

function Groups:close(record, completed)
    local at = self.platform:serverTime()
    if not record or not self:ready() or not at or not Model.active(record, at) then
        return "groupClosed"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local me, row = self.core.character, copy(record.current)
    if row.owner == me then
        row.state, row.changed, row.revision = completed and "F" or "X", at, row.revision + 1
        if self:acceptSnapshot(row, me, at) then
            self:publish(row)
            if addon.DebugLog then
                addon.DebugLog.event("group_closed")
            end
            return "groupClosed"
        end
    elseif
        not completed
        and self:canModerate(me)
        and self:sendAction("M", record, { at = at, revision = 1 })
    then
        return "groupClosed"
    end
    return "groupDenied"
end

function Groups:acceptAction(lead, action, actor, at)
    if not self:ready() then
        return false
    end
    local members = self.core.roster.members
    if
        not members[actor]
        or not members[action.owner]
        or (lead == "P" and (actor ~= action.owner or not members[action.target]))
        or (lead == "M" and not self:canModerate(actor))
        or (lead == "R" and actor == action.owner)
    then
        return false
    end
    local key = Model.key(action)
    local record = self:get(key)
    if not record then
        self:prune(at)
        local slot = table.concat({ key, actor, lead, action.target or "" }, ":")
        local previous, count = self.pending[slot], 0
        for _ in pairs(self.pending) do
            count = count + 1
        end
        if (not previous and count < 64) or (previous and action.revision > previous.action.revision) then
            self.pending[slot] = { key = key, lead = lead, action = action, actor = actor, untilAt = at + 90 }
        end
        return false
    end
    local row = record.current
    if action.at < row.created or action.at >= row.expires then
        return false
    end
    if lead == "M" then
        local previous = record.moderated
        if
            (row.state ~= "O" and action.at > row.changed)
            or (
                previous
                and (action.at > previous.at or (action.at == previous.at and actor >= previous.actor))
            )
        then
            return false
        end
        action.actor = actor
        record.moderated = action
        addon.Finalizations.help(self.core, record)
        return true
    end
    if not Model.active(record, at) then
        return false
    end
    local rows, target = record.applications, actor
    if lead == "P" then
        rows, target = record.decisions, action.target
    end
    local previous = rows[target]
    if previous and (action.revision <= previous.revision or action.at < previous.at) then
        return false
    elseif not previous then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= Model.maxApplications then
            return false
        end
    end
    rows[target] = action
    return true
end

function Groups:apply(record, role, withdraw)
    local at = self.platform:serverTime()
    if not record or not at or not self:ready() or not Model.active(record, at) then
        return "groupClosed"
    end
    local previous = record.applications[self.core.character]
    local status = withdraw and "W" or "A"
    if
        (role ~= "T" and role ~= "H" and role ~= "D")
        or (
            not withdraw
            and not Model.eligible(record.current, self.core.roster.members[self.core.character], role)
        )
    then
        return "groupDenied"
    end
    if previous and previous.status == status and previous.role == role then
        return "groupApplicationSaved"
    end
    if
        self:sendAction(
            "R",
            record,
            { at = at, revision = previous and previous.revision + 1 or 1, status = status, role = role }
        )
    then
        return "groupApplicationSaved"
    end
    return "groupDenied"
end

function Groups:decide(record, target, approve)
    local at = self.platform:serverTime()
    if
        not record
        or not at
        or not self:ready()
        or record.current.owner ~= self.core.character
        or not Model.active(record, at)
    then
        return "groupDenied"
    end
    local application = record.applications[target]
    if not application or application.status ~= "A" then
        return "groupDenied"
    end
    local previous = record.decisions[target]
    local status = approve and "A" or "D"
    if previous and previous.application == application.revision and previous.status == status then
        return "groupDecisionSaved"
    end
    if
        approve
        and (
            self:available(record) == 0
            or not Model.eligible(record.current, self.core.roster.members[target], application.role)
        )
    then
        return "groupFull"
    end
    if
        self:sendAction("P", record, {
            at = at,
            revision = previous and previous.revision + 1 or 1,
            status = status,
            target = target,
            application = application.revision,
        })
    then
        self:refreshCapacity(record, at, self:capacity())
        return "groupDecisionSaved"
    end
    return "groupDenied"
end

function Groups:invite(record, target)
    local at = self.platform:serverTime()
    if
        not record
        or not at
        or not self:ready()
        or not Model.active(record, at)
        or record.current.owner ~= self.core.character
        or Model.status(record, target) ~= "A"
    then
        return "calendarInviteUnavailable"
    end
    if self:partyMembers(self:capacity())[target] then
        return "groupAlreadyInParty"
    end
    local member = self.core.roster.members[target]
    local application = record.applications[target]
    if
        member
        and member.presence == "memberStatusOnline"
        and Model.eligible(record.current, member, application.role)
        and self.platform:inviteToParty(member.target)
    then
        return "calendarInviteRequested"
    end
    return "calendarInviteUnavailable"
end

function Groups:observeQuests(record)
    local row, questLog = record.current, self.platform.api.C_QuestLog
    if row.kind ~= "help" or row.owner ~= self.core.character or not questLog then
        return
    end
    record.questEvidence = record.questEvidence or {}
    for _, id in ipairs(row.quests) do
        if
            not record.questEvidence[id]
            and self.platform:read(questLog.IsOnQuest, id) == true
            and self.platform:read(questLog.IsQuestFlaggedCompleted, id) == false
        then
            record.questEvidence[id] = "active"
        end
    end
end

function Groups:questTurnedIn(id)
    local at = self.platform:serverTime()
    if not at or not self:ready() or not addon.isInteger(id, 1, max) then
        return
    end
    for _, record in pairs(self:data() or {}) do
        local row = record.current
        if row.kind == "help" and row.owner == self.core.character and Model.active(record, at) then
            for _, quest in ipairs(row.quests) do
                if quest == id then
                    record.questEvidence = record.questEvidence or {}
                    record.questEvidence[id] = "done"
                    break
                end
            end
        end
    end
    self.nextScan = 0
end

function Groups:checkHelp(record)
    local row, questLog = record.current, self.platform.api.C_QuestLog
    if row.kind ~= "help" or #row.quests == 0 then
        return
    end
    self:observeQuests(record)
    local evidence = record.questEvidence or {}
    for _, id in ipairs(row.quests) do
        if evidence[id] ~= "done" then
            if
                evidence[id] ~= "active"
                or not questLog
                or self.platform:read(questLog.IsQuestFlaggedCompleted, id) ~= true
            then
                return
            end
            evidence[id] = "done"
        end
    end
    self:close(record, true)
end

function Groups:list(kind, at)
    local matches = self.matches
    if not matches or at >= matches.untilAt then
        matches = { untilAt = at + 2, role = self:role(), zone = self:zone(), quests = {} }
        self.matches = matches
    end
    local rows, role, zone = {}, matches.role, matches.zone
    local api = self.platform.api.C_QuestLog
    local questMatches = matches.quests
    for key, record in pairs(self:data() or {}) do
        local row = record.current
        if
            self.core.roster.members[row.owner]
            and (kind == "all" or (kind == "help") == (row.kind == "help"))
        then
            local active, score = Model.active(record, at), 0
            if active then
                if role and Model.eligible(row, self.core.roster.members[self.core.character], role) then
                    score = 1
                end
                if addon.CalendarEvent.eligible(row, self.core.roster.members[self.core.character].level) then
                    for _, id in ipairs(row.quests) do
                        if questMatches[id] == nil then
                            questMatches[id] = api and self.platform:read(api.IsOnQuest, id) == true or false
                        end
                        if questMatches[id] then
                            score = score + 2
                        end
                    end
                    if row.zone > 0 and row.zone == zone then
                        score = score + 1
                    end
                end
            end
            if active or row.owner == self.core.character or record.applications[self.core.character] then
                rows[#rows + 1] = { key = key, record = record, score = score, active = active }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.active ~= b.active then
            return a.active
        elseif a.score ~= b.score then
            return a.score > b.score
        elseif a.record.current.created ~= b.record.current.created then
            return a.record.current.created > b.record.current.created
        end
        return a.key < b.key
    end)
    return rows
end

function Groups:recover(recipient, now, at)
    if now < self.nextReply or not self:ready() then
        return
    end
    self.nextReply = now + 5
    local me = self.core.character
    local rows = self:list("all", at)
    for _, record in pairs(self:data() or {}) do
        local row = record.current
        if row.owner == me and self.core.roster.members[me] then
            self.transport:enqueue(Codec.fragments(row), recipient)
        elseif record.moderated and record.moderated.actor == me then
            self.transport:enqueue({ Codec.action("M", row, record.moderated) }, recipient)
        end
    end
    for _, entry in ipairs(rows) do
        if entry.active then
            local record, row = entry.record, entry.record.current
            local application = record.applications[me]
            if application then
                self.transport:enqueue({ Codec.action("R", row, application) }, recipient)
            elseif row.owner == me then
                for _, decision in pairs(record.decisions) do
                    self.transport:enqueue({ Codec.action("P", row, decision) }, recipient)
                end
            end
        end
    end
end

function Groups:refreshCapacity(record, at, size)
    local row = record.current
    local reserved = self:reservations(record, size)
    if (row.size ~= size or row.reserved ~= reserved) and self.transport.outbox:canEnqueue() then
        row = copy(row)
        row.size, row.reserved, row.changed, row.revision = size, reserved, at, row.revision + 1
        if self:acceptSnapshot(row, self.core.character, at) then
            self:publish(row)
        end
    end
end

function Groups:maintain(at)
    self:prune(at)
    local size, me = self:capacity(), self.core.character
    for _, record in pairs(self:data() or {}) do
        local row = record.current
        if row.owner == me and Model.active(record, at) then
            self:refreshCapacity(record, at, size)
            self:checkHelp(record)
            if row.auto and Model.active(record, at) and self:available(record) > 0 then
                local nextGUID, nextApplication
                for guid, application in pairs(record.applications) do
                    if
                        Model.status(record, guid) == "P"
                        and Model.eligible(row, self.core.roster.members[guid], application.role)
                        and (
                            not nextApplication
                            or application.at < nextApplication.at
                            or (application.at == nextApplication.at and guid < nextGUID)
                        )
                    then
                        nextGUID, nextApplication = guid, application
                    end
                end
                if nextGUID then
                    self:decide(record, nextGUID, true)
                end
            end
        end
    end
end

function Groups:receive(message, channel, sender, now)
    if type(message) == "string" and message:sub(1, 2) == "Q|" then
        local at = channel == "GUILD" and self.platform:serverTime()
        if at then
            self.questShare:receive(message, sender, at)
        end
    else
        self.transport:receive(message, channel, sender, now)
    end
end

function Groups:tick(now, canSend)
    if not self:ready() then
        return false
    end
    if self.probe and now >= self.probe then
        self.probe = nil
        self:touch()
    end
    if now >= self.nextScan then
        self.nextScan = now + 5
        local at = self.platform:serverTime()
        if at then
            self.questShare:tick(at)
        end
        if at and next(self:data() or {}) then
            self:maintain(at)
        end
    end
    return self.transport:tick(now, canSend)
end
