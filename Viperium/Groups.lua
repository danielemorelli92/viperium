local _, addon = ...
local Model, Codec, Reader = addon.SignalModel, addon.SignalWire, addon.SignalReader
local Profile = addon.Profile
local Groups = {}
Groups.__index = Groups
addon.Groups = Groups

local window, maxPerOwner, maxRows = 30, 16, 512
local copy = addon.copy

local noContext = { quests = {} }
local notices = {
    questing = "noticeSignalQuesting",
    help = "noticeSignalHelp",
    dungeon = "noticeSignalDungeon",
    battleground = "noticeSignalBattleground",
}
-- The same notices when the player has something to do there (GroupNeeds).
local neededNotices = { help = "noticeSignalHelpNeeded", dungeon = "noticeSignalDungeonNeeded" }
-- How long a notice may wait for the recommendations still being read.
local needsPatience, needsRetry = 20, 3

function Groups.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Groups)
    self:reset()
    return self
end

function Groups:reset()
    self.transport, self.probe, self.nextProbe, self.nextReply = nil, nil, nil, nil
    self.context, self.contextAt, self.nextScan, self.listCache = nil, nil, nil, nil
    self.waiting, self.guessedRoles, self.guessedAt = {}, nil, nil
    self.early = {}
    self.needs = addon.GroupNeeds.new(self.core)
    self.copies = addon.SignalCopies.new(self)
    self.labels = setmetatable({}, { __mode = "k" })
end

function Groups:data(create)
    local guild = self.core.guild
    if guild and guild.signals == nil and create then
        guild.signals = {}
    end
    return guild and guild.signals
end

function Groups:ready()
    return self.transport ~= nil and self.core:ready() and not self.core.rosterStaleAt
end

function Groups:start(now)
    if not self.transport and self.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
        self.probe = now + self.platform.jitter()
        if self.core.roster.size > 1 then
            self.copies.nextQuery = now + 18 + self.platform.jitter()
        end
    end
end

function Groups:touch()
    local now = self.platform:time()
    if
        now
        and now >= (self.nextProbe or 0)
        and self:ready()
        and self.core.roster.size > 1
        and self.transport:enqueue({ "H" })
    then
        self.nextProbe = now + 90
    end
end

function Groups:active(row, at)
    local member = row and self.core.roster and self.core.roster.members[row.owner]
    return member ~= nil
        and Model.active(row, at)
        and (
            row.kind ~= "questing"
            or row.owner == self.core.character
            or member.presence == "memberStatusOnline"
        )
end

function Groups:get(key)
    local data, at = self:data(), self.platform:serverTime()
    local row = (data and data[key]) or (key and self.copies.rows[key])
    return self.core:ready() and self:active(row, at) and row or nil
end

function Groups:level()
    local core = self.core
    local level = self.platform:read(self.platform.api.UnitLevel, "player")
    local member = core.roster and core.roster.members[core.character]
    return Model.level(level) and level or member and member.level
end

function Groups:questContext(at)
    if not self.contextAt or at >= self.contextAt then
        self.context, self.contextAt = Reader.context(self.platform), at + window
    end
    return self.context
end

function Groups:label(row)
    local cached = self.labels[row]
    if cached then
        return cached
    end
    local L, Catalog = addon.L, addon.NameCatalog
    local name
    if row.kind == "questing" then
        name = Catalog.zoneName(self.platform, row.zone) or L.signalKinds.questing
    elseif row.kind == "help" then
        name = Catalog.questName(self.platform, row.quests[1])
            or addon.GameNames.quest(row.quests[1], row.questNames[1])
    elseif row.kind == "pvp" then
        name = L.signalPvpActivities[row.activity]
    else
        local activity = Reader.activity(self.platform, row.activity)
        name = activity and activity.name or row.activityName
    end
    self.labels[row] = name
    return name
end

function Groups.timing(_, row, at)
    if row.start == 0 then
        return addon.L.signalNow
    end
    return (at < row.start and addon.L.signalScheduled or addon.L.signalSince):format(
        addon.CalendarDate.formatRome(row.start)
    )
end

function Groups:altNames(row)
    local core, names = self.core, {}
    local links = core.guild and core.guild.characterLinks
    local role, main = core.profiles:characterLink(core.character)
    if not role or not main then
        return names
    end
    for guid, member in pairs(core.roster.members) do
        if
            guid ~= core.character
            and (guid == main.guid or (links.alts and links.alts[guid] == true))
            and core.profiles:localProfile(guid)
            and Model.pvpCompatible(row, member.level)
            and member.target
        then
            names[#names + 1] = member.target
        end
    end
    table.sort(names)
    return names
end

function Groups:board(at)
    local cached, roster, level = self.listCache, self.core.roster, self:level()
    if cached and cached.at == at and cached.roster == roster and cached.level == level then
        return cached.rows
    end
    local rows, direct = {}, self:data() or {}
    local function collect(key, row)
        if self:active(row, at) then
            local context = row.kind == "questing" and self:questContext(at) or noContext
            local reason, dashboard = Model.relevance(row, level, context)
            local own = row.owner == self.core.character
            if own then
                reason, dashboard = nil, true
            end
            rows[#rows + 1] = { key = key, row = row, reason = reason, dashboard = dashboard, own = own }
        end
    end
    for key, row in pairs(direct) do
        collect(key, row)
    end
    for key, row in pairs(self.copies.rows) do
        if not direct[key] then
            collect(key, row)
        end
    end
    table.sort(rows, function(a, b)
        if a.dashboard ~= b.dashboard then
            return a.dashboard
        end
        local first, second = a.row, b.row
        if first.start ~= second.start then
            return first.start < second.start
        elseif first.created ~= second.created then
            return first.created > second.created
        end
        return a.key < b.key
    end)
    self.listCache = { at = at, roster = roster, level = level, rows = rows }
    return rows
end

function Groups:list(kind, at)
    local rows = self:board(at)
    if not kind then
        return rows
    end
    local filtered = {}
    for _, entry in ipairs(rows) do
        if entry.row.kind == kind then
            filtered[#filtered + 1] = entry
        end
    end
    return filtered
end

local function hasRoom(data, owner, at)
    local owned, total = 0, 0
    for _, row in pairs(data) do
        if Model.expires(row) > at then
            total = total + 1
            owned = owned + (row.owner == owner and 1 or 0)
        end
    end
    return owned < maxPerOwner and total < maxRows
end

local function sameQuests(a, b)
    if #a ~= #b then
        return false
    end
    for i, id in ipairs(a) do
        if id ~= b[i] then
            return false
        end
    end
    return true
end

-- Moderations received before their signal, bounded and kept for the
-- longest signal lifetime (seven days ahead plus two hours on the board).
local maxModerations, moderationLifetime = 64, 8 * 86400

function Groups:moderations(at)
    local guild = self.core.guild
    if not guild then
        return {}
    end
    if type(guild.signalModerations) ~= "table" then
        guild.signalModerations = {}
    end
    local pending = guild.signalModerations
    if at then
        for key, entry in pairs(pending) do
            if type(entry) ~= "table" or entry.at + moderationLifetime <= at then
                pending[key] = nil
            end
        end
    end
    return pending
end

function Groups:acceptSnapshot(row, actor, at, channel)
    local pending = self:moderations()[Model.key(row)]
    if channel == "COPY" then
        return not pending and self.copies:accept(row, actor, at)
    end
    if
        not self:ready()
        or not self.core.roster.members[actor]
        or actor ~= row.owner
        or not Model.valid(row, at)
        or Model.expires(row) <= at
    then
        return false
    end
    local data, key = self:data(true), Model.key(row)
    local old = data[key]
    if old then
        if
            old.closed
            or old.revision >= row.revision
            or old.changed > row.changed
            or old.kind ~= row.kind
            or old.created ~= row.created
            or old.start ~= row.start
            or old.activity ~= row.activity
            or old.activityName ~= row.activityName
            or old.minimum ~= row.minimum
            or old.low ~= row.low
            or old.high ~= row.high
            or old.roles ~= row.roles
            or (row.kind ~= "questing" and old.zone ~= row.zone)
            or old.xp ~= row.xp
            or old.loot ~= row.loot
            or (row.kind ~= "questing" and (old.level ~= row.level or not sameQuests(old.quests, row.quests)))
        then
            return false
        end
    elseif not hasRoom(data, row.owner, at) then
        return false
    end
    if pending and pending.at >= row.created and (not row.closed or pending.at <= row.changed) then
        row = copy(row)
        row.closed, row.moderator, row.moderatedAt = true, pending.moderator, pending.at
    end
    self:moderations()[key] = nil
    data[key], self.listCache = row, nil
    self.copies.rows[key] = nil
    if #self.early > 0 then
        self:releaseInterest(key)
    end
    local now = self.platform:time()
    if now then
        self.nextScan = math.min(self.nextScan or now + 1, now + 1)
    end
    return true
end

function Groups:queue(row)
    return self.transport:enqueue(Codec.fragments(row), nil, Model.key(row))
end

function Groups:publish(input)
    local core, at = self.core, self.platform:serverTime()
    if not at or not core:verified() or not self:ready() then
        return "signalUnavailable"
    end
    local me, level = core.character, self:level()
    if not Model.level(level) then
        return "signalUnknownLevel"
    end
    local data = self:data(true)
    if not hasRoom(data, me, at) then
        return "signalLimit"
    end
    self.serial = self.serial + 1
    local row = {
        owner = me,
        level = level,
        id = addon
            .sha256(("%s:%d:%s:%d"):format(me, at, tostring(self.platform:time()), self.serial))
            :sub(1, 16),
        kind = input.kind,
        revision = 1,
        created = at,
        changed = at,
        start = input.start or 0,
        closed = false,
        activity = 0,
        activityName = "",
        zone = 0,
        minimum = 0,
        low = 0,
        high = 0,
        quests = {},
        questNames = {},
        roles = 0,
        xp = false,
        loot = false,
    }
    if data[Model.key(row)] then
        return "signalRetry"
    end
    if row.kind == "questing" then
        for _, existing in pairs(data) do
            if existing.owner == me and existing.kind == "questing" and Model.active(existing, at) then
                return "signalQuestingExists"
            end
        end
        local context = Reader.context(self.platform, Model.maxQuests)
        if not context.available or context.zone == 0 then
            return "signalContextUnavailable"
        end
        row.zone, row.quests = context.zone, context.ids
    elseif row.kind == "help" then
        local chosen = input.quests and input.quests[1]
        local name, minimum = Reader.helpQuest(self.platform, chosen, level)
        if not name then
            return "signalSelectHelpQuest"
        end
        row.questNames = { name }
        row.quests, row.minimum, row.low, row.high = { chosen }, minimum, minimum, 100
    else
        local activity = input.activity
            and (
                row.kind == "pvp" and Reader.pvpActivity(input.activity)
                or Reader.activity(self.platform, input.activity)
            )
        if not activity or activity.kind ~= row.kind then
            return "signalSelectActivity"
        end
        row.activity = activity.id
        if row.kind == "pvp" then
            local low, high = Model.bracket(row.activity, level)
            if not low then
                return "signalBracketInvalid"
            end
            row.minimum, row.low, row.high = low, low, high
        else
            row.activityName = activity.name
            row.minimum, row.low, row.high = activity.minimum, activity.low, activity.high
            row.roles = input.roles or 0
            row.xp, row.loot = input.xp == true, input.loot == true
            if input.quests and #input.quests > Model.maxSelected then
                return "signalQuestLimit"
            end
            if input.quests and #input.quests > 0 then
                local context = Reader.context(self.platform)
                local seen = {}
                for _, id in ipairs(input.quests) do
                    if not context.quests[id] or seen[id] then
                        return "signalQuestUnavailable"
                    end
                    row.quests[#row.quests + 1], seen[id] = id, true
                end
                table.sort(row.quests)
                for _, id in ipairs(row.quests) do
                    row.questNames[#row.questNames + 1] = context.names[id]
                end
            end
            if not row.xp and not row.loot and #row.quests == 0 then
                return "signalChooseGoal"
            end
        end
    end
    if not Model.valid(row, at) then
        return "signalInvalid"
    end
    if not self:queue(row) then
        return "signalRetry"
    end
    self:acceptSnapshot(row, me, at)
    if addon.DebugLog then
        addon.DebugLog.event("group_published")
    end
    return "signalPublished", Model.key(row)
end

function Groups:withdraw(key)
    local at, row = self.platform:serverTime(), self:get(key)
    if
        not at
        or not self.core:verified()
        or not self:ready()
        or not row
        or row.owner ~= self.core.character
    then
        return "signalUnavailable"
    end
    local closed = copy(row)
    closed.closed, closed.changed, closed.revision = true, at, row.revision + 1
    if not self:queue(closed) then
        return "signalRetry"
    end
    self:acceptSnapshot(closed, row.owner, at)
    if addon.DebugLog then
        addon.DebugLog.event("group_closed")
    end
    return "signalWithdrawn"
end

-- Besides the author, the addon administrator, Signore and Vicario may
-- withdraw any signal (owner, 2026-12-21). Authority comes from the verified
-- native roster and the policy in force.
function Groups:canModerate(actor)
    local core = self.core
    if not core:verified() or core.rosterStaleAt or not core.roster.members[actor] then
        return false
    end
    local Permissions = addon.Permissions
    local role = Permissions.roleFor(core.roster, core.policy and core.policy.record, actor)
    return Permissions.isAdministrator(core.roster, actor) or role == 1 or role == 2
end

--- Applies a moderator's withdrawal. The closed row keeps who moderated it
--- and when, until it expires like any other signal.
function Groups:acceptModeration(key, moderatedAt, actor, at)
    local data = self:data(true)
    local row = data and (data[key] or self.copies.rows[key])
    if
        row
        and row.closed
        and not row.moderator
        and not row.copy
        and moderatedAt <= row.changed
        and actor ~= row.owner
        and self:ready()
        and self:canModerate(actor)
    then
        -- The author's republished closure arrived first: keep the trace.
        row.moderator, row.moderatedAt = actor, moderatedAt
        return true
    end
    if not row then
        -- The signal may reach this client later: keep the moderation.
        local pending = self:moderations(at)
        local owner = key:match("^([^:]+):")
        local count = 0
        for _ in pairs(pending) do
            count = count + 1
        end
        if
            not self:ready()
            or actor == owner
            or not self:canModerate(actor)
            or moderatedAt > at + 300
            or moderatedAt + moderationLifetime <= at
            or pending[key]
            or count >= maxModerations
        then
            return false
        end
        pending[key] = { moderator = actor, at = moderatedAt }
        return true
    end
    if
        not self:ready()
        or row.closed
        or actor == row.owner
        or not self:canModerate(actor)
        or moderatedAt < row.created
        or moderatedAt > at + 300
        or Model.expires(row) <= at
    then
        return false
    end
    local closed = copy(row)
    closed.copy, closed.closed = nil, true
    closed.moderator, closed.moderatedAt = actor, moderatedAt
    data[key], self.copies.rows[key], self.listCache = closed, nil, nil
    if addon.DebugLog then
        addon.DebugLog.event("group_moderated")
    end
    -- The author's client republishes the closure, so peers that missed the
    -- moderation converge through the author as for an ordinary withdrawal.
    if row.owner == self.core.character then
        local published = copy(closed)
        published.moderator, published.moderatedAt = nil, nil
        published.changed, published.revision = math.max(at, row.changed), row.revision + 1
        if self:queue(published) then
            closed.changed, closed.revision = published.changed, published.revision
        end
    end
    return true
end

function Groups:moderate(key)
    local at, me = self.platform:serverTime(), self.core.character
    local row = self:get(key)
    if not at or not self:ready() or not row or row.owner == me or not self:canModerate(me) then
        return "signalUnavailable"
    end
    local packet = Codec.moderation(row.owner, row.id, at)
    if not self.transport.outbox:canEnqueue(1, "M/" .. key) or not self:acceptModeration(key, at, me, at) then
        return "signalRetry"
    end
    self.transport:enqueue({ packet }, nil, "M/" .. key)
    return "signalModerated"
end

function Groups:interests()
    local guild = self.core.guild
    guild.dungeonInterest = guild.dungeonInterest or {}
    return guild.dungeonInterest
end

-- At login the answers of the interested members can arrive before the search
-- they are for, or when only its copy is known: the last ones wait for it.
local maxEarly = 64

function Groups:holdInterest(key, revision, active, sender)
    if not (self:data() or {})[key] and self.core.roster.members[sender] then
        self.early[#self.early + 1] = { key = key, revision = revision, active = active, sender = sender }
        if #self.early > maxEarly then
            table.remove(self.early, 1)
        end
    end
    return false
end

function Groups:releaseInterest(key)
    local early = self.early
    self.early = {}
    for _, entry in ipairs(early) do
        if entry.key ~= key then
            self.early[#self.early + 1] = entry
        elseif self:acceptInterest(key, entry.revision, entry.active, entry.sender) and entry.roles then
            self:acceptInterestRoles(key, entry.revision, entry.roles, entry.sender)
        end
    end
end

function Groups:acceptInterest(key, revision, active, sender)
    local row = self:get(key)
    if not row or row.copy then
        return self:holdInterest(key, revision, active, sender)
    end
    local member = self.core.roster.members[sender]
    if
        not Model.joinable(row)
        or row.owner == sender
        or not member
        or (active and not Model.fitsLevel(row, member.level))
    then
        return false
    end
    local data = self:interests()
    local entries = data[key]
    if not entries then
        entries = {}
        data[key] = entries
    end
    local previous = entries[sender]
    if previous and revision <= previous.revision then
        return false
    end
    if not previous then
        local count = 0
        for _ in pairs(entries) do
            count = count + 1
        end
        if count >= 64 then
            return false
        end
    end
    entries[sender] = {
        revision = revision,
        active = active,
        roles = active and previous and previous.roles or nil,
        told = previous and previous.told or nil,
    }
    local now = self.platform:time()
    if active and row.owner == self.core.character and now then
        -- The roles follow in their own packet: tell the author with them.
        self.nextScan = math.min(self.nextScan or now + 2, now + 2)
    end
    return true
end

--- Places of each search held by people outside the guild, by role, as the
--- author tells them. No name or character ever travels.
function Groups:outsiders()
    local guild = self.core.guild
    if type(guild.signalOutsiders) ~= "table" then
        guild.signalOutsiders = {}
    end
    return guild.signalOutsiders
end

function Groups:acceptOutsiders(key, revision, seats, sender)
    local row = self:get(key)
    if not row or row.copy or row.kind ~= "dungeon" or row.owner ~= sender then
        return false
    end
    local data = self:outsiders()
    if data[key] and revision <= data[key].revision then
        return false
    end
    data[key] = { revision = revision, T = seats.T, H = seats.H, D = seats.D }
    return true
end

function Groups:acceptInterestRoles(key, revision, roles, sender)
    for _, held in ipairs(self.early) do
        if held.key == key and held.sender == sender and held.revision == revision then
            held.roles = roles
        end
    end
    local entry = (self:interests()[key] or {})[sender]
    if not entry or not entry.active or entry.revision ~= revision then
        return false
    end
    entry.roles = roles
    return true
end

--- The roles the player offers: the last ones chosen on this character, else
--- those declared in the profile, else the role of the active build. Zero when
--- none is known.
function Groups:myRoles()
    local me, settings = self.core.character, self.core.settings
    local saved = settings and type(settings.groupRoles) == "table" and settings.groupRoles[me]
    if addon.isInteger(saved, 1, 7) then
        return saved
    end
    local profile = self.core.profiles and self.core.profiles:localProfile(me)
    local declared = profile and type(profile.combat) == "table" and Profile.declaredRoles(profile.combat)
    if declared and declared > 0 then
        return declared
    end
    local now = self.platform:time() or 0
    if not self.guessedAt or now >= self.guessedAt then
        self.guessedAt = now + 10
        self.guessedRoles = addon.GroupNeeds.buildRoles(self.core)
    end
    return self.guessedRoles or 0
end

function Groups:chooseRoles(roles)
    local settings = self.core.settings
    if settings and self.core.character and addon.isInteger(roles, 0, 7) then
        if type(settings.groupRoles) ~= "table" then
            settings.groupRoles = {}
        end
        settings.groupRoles[self.core.character] = roles > 0 and roles or nil
    end
end

--- The roles declared in the profile replace the last ones offered.
function Groups:forgetRoles()
    self:chooseRoles(0)
    self.guessedAt = nil
end

function Groups:setInterest(key, active, roles)
    local row = self:get(key)
    local me = self.core.character
    if
        not self:ready()
        or not self.core:verified()
        or not row
        or row.copy
        or not Model.joinable(row)
        or row.owner == me
        or (active and not Model.fitsLevel(row, self:level()))
    then
        return "signalUnavailable"
    end
    local previous = (self:interests()[key] or {})[me]
    local revision = previous and previous.revision + 1 or 1
    local packets = { Codec.interest(row.owner, row.id, revision, active) }
    roles = row.kind == "dungeon" and active and (roles or self:myRoles()) or 0
    if roles > 0 then
        packets[2] = Codec.interestRoles(row.owner, row.id, revision, roles)
    end
    local outboundKey = "J/" .. key
    if
        self.transport.outbox:canEnqueue(#packets, outboundKey)
        and self:acceptInterest(key, revision, active, me)
    then
        self:interests()[key][me].roles = roles > 0 and roles or nil
        self.transport:enqueue(packets, nil, outboundKey)
        return active and "signalInterestAdded" or "signalInterestRemoved"
    end
    return "signalRetry"
end

--- Whether a member still wants to join a search.
function Groups:wants(key, guid)
    local interest = (self:interests()[key] or {})[guid]
    return interest ~= nil and interest.active
end

function Groups:interestRoster(key)
    local me, names, interested = self.core.character, {}, false
    for guid, row in pairs(self:interests()[key] or {}) do
        local member = self.core.roster.members[guid]
        if member and row.active then
            names[#names + 1] = member.name or member.target or addon.L.none
            interested = interested or guid == me
        end
    end
    table.sort(names)
    return names, interested
end

--- Who is in for a signal: the author first, then the interested members in
--- name order, as { guid, member, name, roles, author, own, online }.
function Groups:people(key)
    local row, me, members = self:get(key), self.core.character, self.core.roster.members
    if not row then
        return {}
    end
    local function person(guid, roles)
        local member = members[guid]
        return {
            guid = guid,
            member = member,
            name = member.name or member.target or addon.L.none,
            roles = roles or 0,
            author = guid == row.owner,
            own = guid == me,
            online = guid == me or member.presence == "memberStatusOnline",
        }
    end
    local people = {}
    for guid, interest in pairs(self:interests()[key] or {}) do
        if interest.active and members[guid] then
            people[#people + 1] = person(guid, interest.roles)
        end
    end
    table.sort(people, function(a, b)
        return a.name < b.name or (a.name == b.name and a.guid < b.guid)
    end)
    table.insert(people, 1, person(row.owner, row.roles))
    -- Then who holds a place without having answered: the party and outsiders.
    if row.kind == "dungeon" and not row.copy and self.core.outside then
        local listed = {}
        for _, entry in ipairs(people) do
            listed[entry.guid] = true
        end
        for _, extra in ipairs(self.core.outside:extras(key, row, listed)) do
            people[#people + 1] = extra
        end
    end
    return people
end

--- The player's own active searches, the oldest first.
function Groups:own(at)
    local rows = {}
    for _, entry in ipairs(self:ready() and self:board(at) or {}) do
        if entry.own then
            rows[#rows + 1] = entry
        end
    end
    table.sort(rows, function(a, b)
        if a.row.created ~= b.row.created then
            return a.row.created < b.row.created
        end
        return a.key < b.key
    end)
    return rows
end

--- How many members online would be told about a signal like this one: their
--- level fits it. Used by the form before publishing.
function Groups:audience(row)
    local count = 0
    for guid, member in pairs(self.core.roster and self.core.roster.members or {}) do
        if
            guid ~= self.core.character
            and member.presence == "memberStatusOnline"
            and Model.fitsLevel(row, member.level)
            and (row.kind ~= "dungeon" or (member.level >= row.low and member.level <= row.high))
        then
            count = count + 1
        end
    end
    return count
end

function Groups:questTurnedIn(id)
    local at = self.platform:serverTime()
    for key, row in pairs(self:data() or {}) do
        if
            row.owner == self.core.character
            and row.kind == "help"
            and row.quests[1] == id
            and Model.active(row, at)
        then
            self:withdraw(key)
        end
    end
end

function Groups:recover(recipient, now, at)
    if not self:ready() then
        return
    elseif now < (self.nextReply or 0) then
        return false
    end
    self.nextReply = now + 2
    for _, row in pairs(self:data() or {}) do
        if row.owner == self.core.character and at < Model.expires(row) then
            self.transport:enqueue(Codec.fragments(row), recipient)
        elseif row.moderator == self.core.character and at < Model.expires(row) then
            self.transport:enqueue({ Codec.moderation(row.owner, row.id, row.moderatedAt) }, recipient)
        end
    end
    for key, seats in pairs(self:outsiders()) do
        local row = self:get(key)
        if row and row.owner == self.core.character then
            local packet = Codec.outsiders(row.owner, row.id, seats.revision, seats)
            self.transport:enqueue({ packet }, recipient)
        end
    end
    for key, entries in pairs(self:interests()) do
        local row, interest = self:get(key), entries[self.core.character]
        if row and interest then
            local packets = { Codec.interest(row.owner, row.id, interest.revision, interest.active) }
            if interest.active and (interest.roles or 0) > 0 then
                packets[2] = Codec.interestRoles(row.owner, row.id, interest.revision, interest.roles)
            end
            self.transport:enqueue(packets, recipient)
        end
    end
end

-- Tells the author, once per member, who wants to join.
function Groups:announceInterest(key, row, entries, at)
    for guid, interest in pairs(entries) do
        local member = self.core.roster.members[guid]
        if interest.active and not interest.told and member then
            interest.told = true
            local subject = member.target or addon.L.none
            local roles = addon.GroupNeeds.roleNames(interest.roles or 0)
            if roles ~= "" then
                subject = subject .. " (" .. roles .. ")"
            end
            subject = subject .. " · " .. self:label(row)
            self.core:notify("noticeGroupInterest", false, subject, key .. "/" .. guid, "groups", key, at)
        end
    end
end

-- The notice for a signal: everybody who fits it is told; who also needs
-- something there gets the important notice, with the reason. The third value
-- asks to wait for recommendations still being read.
function Groups:noticeFor(key, row, announce, at)
    local category = Model.category(row)
    local needed = neededNotices[category]
    if not needed or not Model.fitsLevel(row, self:level()) then
        return announce and notices[category]
    end
    local needs = self.needs:of(row, at)
    local since = self.waiting[key] or at
    self.waiting[key] = since
    if needs.pending and at < since + needsPatience then
        return nil, nil, true
    elseif needs.strong then
        return needed, addon.GroupNeeds.reason(needs)
    end
    return announce and notices[category]
end

function Groups:maintain(at)
    local core, me = self.core, self.core.character
    local data = self:data()
    for key, entries in pairs(self:interests()) do
        local row = data and data[key]
        if not Model.active(row, at) then
            self:interests()[key] = nil
        elseif row.owner == me then
            self:announceInterest(key, row, entries, at)
        end
    end
    for key in pairs(self:outsiders()) do
        if not Model.active(data and data[key], at) then
            self:outsiders()[key] = nil
        end
    end
    if not data or not next(data) then
        return
    end
    local localState = core.settings and core.settings.signalNotices
    if type(localState) ~= "table" then
        localState = {}
        core.settings.signalNotices = localState
    end
    if type(localState[me]) ~= "table" then
        localState[me] = {}
    end
    local notified, level = localState[me], self:level()
    for key, expiry in pairs(notified) do
        if type(expiry) ~= "number" or expiry <= at then
            notified[key] = nil
        end
    end
    for key, row in pairs(data) do
        if Model.expires(row) <= at then
            data[key] = nil
        elseif self:active(row, at) then
            if row.owner == me and row.kind == "questing" and row.changed + window <= at then
                local context = self:questContext(at)
                if context.available and context.zone > 0 then
                    local ids = { unpack(context.ids, 1, math.min(#context.ids, Model.maxQuests)) }
                    if
                        row.zone ~= context.zone
                        or not sameQuests(row.quests, ids)
                        or (Model.level(level) and row.level ~= level)
                    then
                        local update = copy(row)
                        update.zone, update.quests = context.zone, ids
                        update.level = Model.level(level) and level or row.level
                        update.changed, update.revision = at, row.revision + 1
                        if self:queue(update) then
                            self:acceptSnapshot(update, me, at)
                        end
                    end
                end
            elseif row.owner ~= me and not notified[key] then
                local context = row.kind == "questing" and self:questContext(at) or noContext
                local _, _, announce = Model.relevance(row, level, context)
                local member = core.roster.members[row.owner]
                local notice, reason, wait = self:noticeFor(key, row, announce, at)
                if wait then
                    local now = self.platform:time()
                    self.nextScan = now and math.min(self.nextScan or now + needsRetry, now + needsRetry)
                elseif notice then
                    self.waiting[key] = nil
                    notified[key] = Model.expires(row)
                    local subject = (member.target or addon.L.none) .. " · " .. self:label(row)
                    if row.start > 0 then
                        subject = subject .. " · " .. self:timing(row, at)
                    end
                    if reason then
                        subject = subject .. " · " .. reason
                    end
                    core:notify(notice, false, subject, key, "groups", key, at)
                end
            end
        end
    end
end

function Groups:receive(message, channel, sender, now)
    if type(message) == "string" and message:sub(1, 2) == "J|" then
        local key, revision, active = Codec.decodeInterest(message)
        if key and self:ready() then
            self:acceptInterest(key, revision, active, sender)
        end
    elseif type(message) == "string" and message:sub(1, 2) == "R|" then
        local key, revision, roles = Codec.decodeInterestRoles(message)
        if key and self:ready() then
            self:acceptInterestRoles(key, revision, roles, sender)
        end
    elseif type(message) == "string" and message:sub(1, 2) == "X|" then
        local key, revision, seats = Codec.decodeOutsiders(message)
        if key and self:ready() then
            self:acceptOutsiders(key, revision, seats, sender)
        end
    elseif type(message) == "string" and message:sub(1, 2) == "M|" then
        local key, moderatedAt = Codec.decodeModeration(message)
        local at = self.platform:serverTime()
        if key and at then
            self:acceptModeration(key, moderatedAt, sender, at)
        end
    elseif channel == "WHISPER" and message == "K" then
        local at = self.platform:serverTime()
        if at and self:ready() then
            self.copies:respond(sender, now, at)
        end
    elseif channel == "WHISPER" and type(message) == "string" and message:sub(1, 2) == "Y|" then
        local at = self.platform:serverTime()
        if at and self.copies:requested(sender, now) and addon.RecordWire.packet(message) then
            self.transport:snapshot("D" .. message:sub(2), sender, now, at, "COPY")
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
    if now >= (self.nextScan or 0) then
        local at = self.platform:serverTime()
        self.nextScan = now + window
        if at then
            self:maintain(at)
        end
    end
    self.copies:tick(now)
    return self.transport:tick(now, canSend)
end
