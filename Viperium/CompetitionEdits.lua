local _, addon = ...
-- What a race is: who creates, changes, ends, cancels and deletes it, which of
-- two versions of it wins, and what is only a copy handed over by a third
-- member while the organizer is away.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service, count = addon.Competitions, addon.count

function Service:create(row)
    local at = self.platform:serverTime()
    if not at or not self:canCreate() then
        return "competitionDenied"
    end
    row.owner, row.id, row.created, row.packet = self.core.character, self:id(), at, "E"
    row.totals = row.kind == 3 or nil
    if not Model.valid(row, at) or row.start <= at then
        return "competitionInvalid"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, row.owner, at, "GUILD") then
        return "competitionLimit"
    end
    self.transport:enqueue(Codec.event(row))
    if addon.DebugLog then
        addon.DebugLog.event("competition_created")
    end
    return "competitionSaved", Model.key(row)
end

--- Takes a new race, with what arrived before it.
function Service:acceptRace(row, actor, at, channel)
    local key, data, copied = Model.key(row), self:data(true), channel == "COPY"
    self:prune(at)
    if data[key] and not copied then
        return self:settle(data[key], row, actor)
            or (data[key].lost and self:revise(data[key], row, actor, at))
            or false
    end
    if data[key] or not self:can(actor, "createRestrictedEvent") or count(data) >= 96 then
        return false
    end
    data[key] = { event = row, players = {}, ledger = {}, duels = {}, index = {}, head = 0, pending = {} }
    data[key].copied = copied or nil
    if actor ~= self.core.character and row.start > at then
        self.core:notify("noticeCompetition", false, row.title, key, "competitions", key, row.created)
    end
    -- Decided by hand while this client did not have the race yet.
    self.adjustments:apply("C", key, true)
    for token, entry in pairs(self.early) do
        if entry.key == key then
            self.early[token] = nil
            if entry.row.packet then
                self:acceptSnapshot(entry.row, entry.actor, at, entry.channel)
            else
                self:acceptAction(entry.row.lead, entry.row, entry.actor, at, entry.channel)
            end
        end
    end
    return true
end

function Service:canEdit(record, preview)
    return record ~= nil
        and self:ready()
        and self:canRecord(record, preview)
        and not record.cancelled
        and not record.seal
end

-- The organizer or who manages the races of the guild changes an existing
-- competition. Every edit carries the next revision number.
function Service:edit(record, changes)
    local at = self.platform:serverTime()
    if not at or not self:canEdit(record) then
        return "competitionDenied"
    end
    local event = record.event
    local row = { packet = "V", owner = event.owner, id = event.id }
    for _, key in ipairs(Model.editable) do
        row[key] = changes[key]
    end
    row.creatureDrops = (event.kind == 2 and row.creatureDrops == true) or nil
    row.revision, row.edited = (event.revision or 0) + 1, at
    local candidate = Model.revise(event, row)
    if not Model.valid(candidate, at) then
        return "competitionInvalid"
    end
    if not Model.changed(event, candidate) then
        return "competitionUnchanged"
    end
    if
        not Model.revisionAllowed(record, candidate, at, true)
        or (Model.locked(event, candidate) and candidate.start <= at)
    then
        return at >= event.start and "competitionEditLocked" or "competitionInvalid"
    end
    -- Results on their way when a race gets shorter still fall inside it.
    if candidate.duration < event.duration and Model.finish(candidate) < at + Service.endMargin then
        return "competitionInvalid"
    end
    -- Teams and levels never orphan a team choice or exclude an enrolled member.
    if not Model.enrolmentKept(record, candidate, self.core.roster and self.core.roster.members) then
        return "competitionEnrolmentKept"
    end
    if not self.transport.outbox:canEnqueue(1, "V:" .. Model.key(event)) then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, self.core.character, at, "GUILD") then
        return "competitionDenied"
    end
    self.transport:enqueue(Codec.revision(record.event), nil, "V:" .. Model.key(event))
    if addon.DebugLog then
        addon.DebugLog.event("competition_edited")
    end
    return "competitionEdited"
end

-- Two people may edit at the same time: the same revision number then goes to
-- the later edit, and to a fixed order when also the time is the same. Of two
-- edits of the organizer (`own`) the later one wins whatever its number: after
-- a crash of its game it gives again the numbers it lost.
local function supersedes(row, event, own)
    local current = event.revision or 0
    if own and row.edited > (event.edited or 0) then
        return true
    elseif row.revision ~= current then
        return row.revision > current
    end
    if row.edited ~= event.edited then
        return row.edited > (event.edited or 0)
    end
    return table.concat(Codec.revision(row)) > table.concat(Codec.revision(event))
end

-- Who enrolled after the new end, without knowing of it, is not in the race: for who
-- knew it the enrolment never counted.
local function dropLate(self, record)
    for guid, player in pairs(record.players) do
        if player.at >= Model.finish(record.event) then
            record.players[guid] = nil
            if guid == self.core.character then
                record.pending = {}
            end
        end
    end
end

-- Applies a revision. The highest one wins, except when the organizer lost the
-- one here (see `hearVersion`): then its own does, also as it was created. An
-- edit after a cancellation is refused, and so is one that who closed the race had
-- not heard of. `live` when it is told as it is made: an answer or a copy tells the
-- race as the others have it, and the one here can be another edit with the number
-- before.
function Service:revise(record, row, actor, at, live)
    local event = record.event
    local current, edited = event.revision or 0, row.edited or event.created
    local organizer = actor == event.owner
    local lost = record.lost and organizer
    if
        not (lost or supersedes(row, event, organizer and not record.editor))
        or edited < event.created
        or (record.cancelled and edited >= record.cancelled.at)
    then
        return false
    end
    row.creatureDrops = (event.kind == 2 and row.creatureDrops) or nil
    local candidate = Model.revise(event, row)
    if
        not Model.valid(candidate, at)
        or (record.seal and Model.unheard(candidate, record.seal.at))
        or not Model.revisionAllowed(record, candidate, edited, live and row.revision == current + 1)
        -- An organizer who may no longer create races cannot raise the prizes.
        or (not self:managesRaces(actor) and not addon.Scaglie.same(event.prizes, candidate.prizes))
    then
        return false
    end
    if event.owner == self.core.character then
        -- A closing that this client has not heard of undoes the edit, whoever made
        -- it: nobody else may tell the organizer how the race was.
        record.before = { event, unpack(record.before or {}, 1, 2) }
    end
    record.event, record.lost = candidate, nil
    if record.seal then
        -- Heard after the closing: the outcome has the prizes of before.
        self:restoreOutcome(record)
    else
        dropLate(self, record)
    end
    -- Who has the revision besides the organizer, who may be offline.
    record.editor = not organizer and actor or nil
    if actor == self.core.character then
        -- This client now answers for the whole definition.
        record.base = nil
    end
    if Model.meaningful(event, candidate) then
        local key = Model.key(event)
        self.core:notifyCharacters(
            actor,
            function(guid)
                return record.players[guid] ~= nil
            end,
            "noticeCompetitionChanged",
            candidate.title,
            key .. ":" .. (candidate.revision or 0),
            "competitions",
            key,
            lost and at or candidate.edited
        )
    end
    return true
end

--- Takes an edit of the race, or the copy of one that a third member has.
function Service:acceptRevision(record, row, actor, at, channel)
    if channel ~= "COPY" then
        self:settle(record, row, actor)
        return self:revise(record, row, actor, at, channel == "GUILD")
    end
    local base = self:copyBase(record)
    if not self:revise(record, row, actor, at) then
        return false
    end
    record.base = base
    return true
end

-- Seconds a race still lasts, at least, once somebody ends it early.
Service.endMargin = 60

function Service:canEndNow(record, at, preview)
    return self:canEdit(record, preview)
        and at >= record.event.start
        and Model.finish(record.event) - at > 2 * Service.endMargin
end

--- Ends a race in progress within two minutes: its duration gets shorter, so
--- the results made so far stay and it is closed like any other.
function Service:endNow(record)
    local at = self.platform:serverTime()
    if not at or not self:canEndNow(record, at) then
        return "competitionDenied"
    end
    local event, row = record.event, {}
    for _, key in ipairs(Model.editable) do
        row[key] = event[key]
    end
    row.duration = math.ceil((at + Service.endMargin - event.start) / 60)
    local status = self:edit(record, row)
    return status == "competitionEdited" and "competitionEnding" or status
end

function Service:cancel(record)
    local at = self.platform:serverTime()
    if not record or not at or not self:ready() then
        return "competitionDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local packet = Codec.action("X", record.event, tostring(at))
    local lead, action = Codec.decodeAction(packet, at)
    if lead and self:acceptAction(lead, action, self.core.character, at, "GUILD") then
        self.transport:enqueue({ packet })
        return "competitionCancelled"
    end
    return "competitionDenied"
end

--- Takes a cancellation. A valid one predates any seal, which needs the event
--- to have ended: clients that sealed first void the stored outcome, so every
--- client converges on the cancellation. Who cancels an edited race after its
--- end may not have heard that it got shorter.
function Service:acceptCancellation(record, row, actor)
    local event = record.event
    if record.cancelled and record.cancelled.copied then
        record.cancelled = nil
    end
    if record.cancelled or row.at < event.created or (row.at > Model.limit(event) and not event.edited) then
        return false
    end
    record.cancelled = { at = row.at, actor = actor }
    if record.seal then
        self:voidOutcome(record)
    end
    self.adjustments:erase("C", Model.key(event))
    self.prices:erase("C", Model.key(event))
    record.adjusted, record.adjustedLater = nil, nil
    self.core.guild.pointTotals = nil
    addon.AwardLog.touch(self.core)
    return true
end

--- Deletes a competition, live, finished or only in the history, for the
--- whole guild. Its stage leaves the tournaments still open, its points and
--- Scaglie are withdrawn.
function Service:remove(key)
    local at = self.platform:serverTime()
    local record, legacy = (self:data() or {})[key], nil
    if at and record and not record.cancelled and at <= Model.limit(record.event) then
        legacy = { { { Codec.action("X", record.event, tostring(at)) }, self.transport } }
    end
    local removed, reason = self.removals:remove("C", { key }, legacy)
    return removed and "competitionRemoved" or reason or "competitionDenied"
end

-- A definition or a cancellation from the organizer replaces what a third
-- member handed over while the organizer was offline. Players and pending
-- results of this client stay. Returns whether the race was only a copy.
function Service:settle(record, row, actor)
    local copied, base, me = record.copied, record.base, self.core.character
    if actor ~= record.event.owner or not (copied or base) then
        return false
    end
    if record.cancelled and record.cancelled.copied then
        record.cancelled = nil
    end
    if base then
        record.event, record.editor, record.base = base.event, base.editor, nil
    elseif row and row.packet == "E" then
        -- An edit made here on the copy stays, on the organizer's race.
        record.event = record.editor == me and Model.revise(row, record.event) or row
        record.editor = record.editor == me and me or nil
        record.copied = nil
        return true
    end
    return false
end

--- Forgets the provisional copies of `actor`: they were present long enough
--- to confirm them and did not.
function Service:forgetCopies(actor)
    local data = self:data() or {}
    for key, record in pairs(data) do
        if record.event.owner == actor then
            if record.copied then
                data[key] = nil
            elseif record.base then
                self:settle(record, nil, actor)
            end
        end
    end
    self.tournaments:forgetCopies(actor)
end

-- What this client knew directly before a copy changes it: nothing when the
-- race itself is a copy.
function Service.copyBase(_, record)
    return record.base or not record.copied and { event = record.event, editor = record.editor } or nil
end

-- Handed over by a third member, so only shown as cancelled: the results stay
-- until the organizer says it.
function Service:copyCancellation(record, row, actor)
    if record.cancelled or record.seal or row.at < record.event.created then
        return false
    end
    record.base = self:copyBase(record)
    record.cancelled = { at = row.at, actor = actor, copied = true }
    return true
end
