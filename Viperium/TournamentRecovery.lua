local _, addon = ...
-- What the tournaments do by themselves: the stages follow their races until
-- the final results, what is missing is asked for, and others are answered.
local Model, Codec = addon.TournamentModel, addon.TournamentWire
local Service, copy = addon.Tournaments, addon.copy

-- Somebody else may have changed a tournament while this client was away: it
-- asks first, and touches its own tournaments once the answers had time.
Service.settleDelay = 25

function Service:start(now)
    -- Also without tournaments: who was away at the first one has all to receive.
    self.probe, self.settleAt = now + self.core.platform.jitter(), now + Service.settleDelay
end

-- When another manager changes the tournament in the same moment and that change wins, it
-- names a stage that this client has already written over, and nobody else may have it: the
-- stage goes out again in its place.
function Service:rewrite(record)
    for id, revision in pairs(copy(record.header.stages)) do
        local stage = record.stages[id]
        if stage and stage.revision > revision then
            self:change(record, copy(stage))
        end
    end
end

function Service:maintain(at, now)
    local me = self.core.character
    if self.probe and now and now >= self.probe and self:discover(now) then
        self.probe = nil
    end
    if self.settleAt and now and now < self.settleAt then
        return
    end
    self.settleAt = nil
    for _, record in pairs(self:data() or {}) do
        local header = record.header
        if header.owner == me and not header.closed and self:canEdit(record) then
            self:rewrite(record)
            local complete = select(2, Model.stages(record, header.first, header.finish))
            -- Also when this client has changed the tournament since: what somebody else
            -- changed in the same moment may not be here yet.
            if not complete then
                self:request(record, now)
            end
            if complete or not record.editor then
                self:settle(record, at)
            end
        end
        self:publish(record)
        -- The prizes of a closed tournament need its stages, also when nobody
        -- opens its page.
        local key = Model.key(header)
        self.asked = self.asked or {}
        if
            header.closed
            and not record.copied
            and now
            and now >= (self.asked[key] or 0)
            and (record.verify or not select(2, Model.stages(record, header.first, header.finish)))
            and self:request(record, now)
        then
            self.asked[key] = now + 1800
        end
    end
end

-- Brings the linked stages of an open tournament up to date with their
-- races: dates and titles, final results, deleted races. With `at` it also
-- asks for the results that are missing.
function Service:settle(record, at)
    local linked, orphans = {}, {}
    for id, revision in pairs(record.header.stages) do
        local stage = record.stages[id]
        -- One whose last change is not here yet would be written over.
        local held = stage and stage.revision >= revision
        if held and self:orphan(stage) then
            orphans[#orphans + 1] = id
        elseif held and stage.source and not stage.confirmed then
            linked[#linked + 1] = stage
        end
    end
    if #orphans > 0 then
        self:change(record, nil, orphans)
    end
    for _, stage in ipairs(linked) do
        stage = self:follow(record, stage)
        if stage.void ~= "cancelled" then
            local scores, places = self:sourceScores(stage.source)
            local archive = scores and self.core.guild.competitionResults[stage.source]
            if scores then
                self:confirmLinked(record, stage, scores, archive.start, places)
            elseif at then
                self:requestSource(stage, at)
            end
        end
    end
end

-- The tournament organizer's client republishes a linked stage when the
-- competition's date, title, visibility or state changes.
function Service:follow(record, stage)
    local live = self.competitions:get(stage.source)
    if not live then
        return stage
    end
    local derived = Model.derive(record.header, stage, live.event, live.cancelled ~= nil)
    if Model.sameDerived(stage, derived) then
        return stage
    end
    local updated = copy(stage)
    updated.start, updated.title, updated.void = derived.start, derived.title, derived.void
    updated.hidden, updated.revision = derived.hidden or nil, stage.revision + 1
    self:change(record, updated)
    self:moved(record, stage, updated)
    return updated
end

-- Confirms a linked stage with the sealed totals. The sealed start is final,
-- so the stage takes it unless it lies outside the tournament.
function Service:confirmLinked(record, stage, scores, start, places)
    local header, updated = record.header, copy(stage)
    if start and (start < header.first or start >= header.finish) then
        if stage.void == "outside" then
            return
        end
        updated.void, updated.scores = "outside", {}
    else
        updated.start, updated.void = start or stage.start, nil
        updated.scores, updated.places, updated.confirmed = scores, places, true
    end
    updated.revision = stage.revision + 1
    self:change(record, updated)
    self:moved(record, stage, updated)
end

-- A tournament organizer who has no sealed totals for an ended linked stage
-- (offline at the seal, or the ledger did not arrive) asks the competition
-- organizer for them (`I`). The answer carries the public final totals.
function Service:requestSource(stage, at)
    if stage.start > at or (self.nextSourceRequest or 0) > at then
        return
    end
    local sourceOwner = Model.source(stage.source)
    local owner = self.core.roster.members[sourceOwner]
    if sourceOwner == self.core.character or not owner or owner.presence == "memberStatusOffline" then
        return
    end
    local live = self.competitions:get(stage.source)
    if live and (live.cancelled or addon.CompetitionModel.finish(live.event) > at) then
        return
    end
    self.sourceRequests = self.sourceRequests or {}
    if
        at >= (self.sourceRequests[stage.source] or 0)
        and self.competitions.transport:enqueue({ "I|" .. stage.source }, sourceOwner)
    then
        self.sourceRequests[stage.source], self.nextSourceRequest = at + 120, at + 12
    end
end

function Service:acceptSource(row, actor)
    local source = Model.key(row)
    if
        actor ~= row.owner
        or not self.competitions:canCreate()
        or not self.sourceRequests
        or not self.sourceRequests[source]
    then
        return false
    end
    local accepted = false
    for _, record in pairs(self:data() or {}) do
        if self:canEdit(record) then
            for _, stage in pairs(record.stages) do
                if stage.source == source and not stage.confirmed and stage.void ~= "cancelled" then
                    self:confirmLinked(record, stage, row.scores, row.start, row.places)
                    accepted = true
                end
            end
        end
    end
    return accepted
end

function Service:recoverSource(row, actor, now)
    if row.owner ~= self.core.character or #self.competitions.transport.queue >= 24 then
        return
    end
    self.sourceReplies = self.sourceReplies or {}
    if now < (self.sourceReplies[actor] or 0) then
        return
    end
    local source = Model.key(row)
    if self:sourceScores(source) then
        self.competitions.transport:enqueue(Codec.archive(self.core.guild.competitionResults[source]), actor)
        self.sourceReplies[actor] = now + 8
    end
end

function Service:discover(now)
    if not now then
        return false
    end
    if now < (self.nextDiscover or 0) then
        return true
    end
    if self.competitions.transport:enqueue({ "K" }, nil, false) then
        self.nextDiscover = now + 45
        return true
    end
end

-- Who may have what is missing of a tournament: the last to change it, the organizer, then
-- the other managers online. With every stage here, only the first has something to confirm.
function Service:holders(record, now)
    local core, header = self.core, record.header
    local rows, seen, others = {}, { [core.character] = true }, {}
    local function add(guid)
        local member = core.roster.members[guid]
        if not seen[guid] and member and member.presence ~= "memberStatusOffline" then
            seen[guid], rows[#rows + 1] = true, guid
        end
    end
    add(record.editor or header.owner)
    if rows[1] and select(2, Model.stages(record, header.first, header.finish)) then
        return rows
    end
    add(header.owner)
    for guid, expires in pairs(core.sync.peers) do
        if expires > now and self:manages(guid) then
            others[#others + 1] = guid
        end
    end
    table.sort(others)
    for _, guid in ipairs(others) do
        add(guid)
    end
    return rows
end

-- Who is asked may miss the same stage, also after having changed another one: they are
-- asked in turn, with a longer pause after every round that brought nothing (`accept`).
function Service:request(record, now)
    local key = Model.key(record.header)
    self.requests = self.requests or {}
    local asked = self.requests[key] or { at = 0, turn = 0 }
    if not now or now < asked.at then
        return
    end
    local holders = self:holders(record, now)
    local guid = holders[asked.turn % math.max(#holders, 1) + 1]
    if guid and self.competitions.transport:enqueue({ "K|" .. key }, guid) then
        local round = math.floor(asked.turn / #holders)
        self.requests[key] = { at = now + math.min(30 * 2 ^ round, 600), turn = asked.turn + 1 }
        return true
    end
end

function Service:recover(row, recipient, now, channel)
    local me, transport = self.core.character, self.competitions.transport
    if
        (row and (channel ~= "WHISPER" or not self:manages(me)))
        or (not row and (channel ~= "GUILD" or not self:manages(me)))
    then
        return
    end
    local record = row and self:get(Model.key(row))
    self.replies = self.replies or {}
    local slot = recipient .. (row and "|" .. Model.key(row) or "")
    if (row and not record) or now < (self.replies[slot] or 0) or #transport.queue >= 90 then
        return
    end
    self.replies[slot] = now + 8
    if record then
        transport:enqueue(Codec.header(record.header), recipient)
        for id, revision in pairs(record.header.stages) do
            local stage = record.stages[id]
            if stage and stage.revision == revision then
                transport:enqueue(Codec.stage(stage), recipient)
            end
        end
    else
        for _, item in ipairs(self:list()) do
            -- A manager also hands out what somebody changed for the organizer.
            if item.header.owner == me or (item.editor and self.competitions:managesRaces(me)) then
                transport:enqueue(Codec.header(item.header), recipient)
            end
        end
    end
end
