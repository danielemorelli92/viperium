local _, addon = ...
-- What arrives of a tournament: which of two versions wins, also against the
-- copy of a third member, and what its participants are told of the change.
local Model, Codec = addon.TournamentModel, addon.TournamentWire
local Service, copy, count = addon.Tournaments, addon.copy, addon.count

-- Two people may change a tournament at the same time, so every client needs
-- the same order: a closed tournament wins over an open one, then the higher
-- revision, then a fixed order of the contents.
local function supersedes(row, before)
    if (row.closed ~= nil) ~= (before.closed ~= nil) then
        return row.closed ~= nil
    end
    if row.revision ~= before.revision then
        return row.revision > before.revision
    end
    return Codec.headerBody(row) > Codec.headerBody(before)
end

-- Which of two contents of a stage with the same revision stays: results that close by
-- themselves come again, what a person chose meanwhile does not. `order` decides the rest.
local function precedes(row, other, order)
    local closed, before = row.source and row.confirmed, other.source and other.confirmed
    if (closed or false) ~= (before or false) then
        return not closed
    end
    return order
end

--- Takes a tournament (T) or one of its stages (U) from who may manage them.
--- `copied` when a third member hands it over for its organizer.
function Service:accept(row, actor, copied)
    if not self.competitions:ready() or not self:manages(actor) then
        return false
    end
    local accepted
    if row.packet == "T" then
        accepted = self:acceptHeader(row, actor, copied)
    else
        accepted = self:acceptStage(row, actor, copied)
    end
    local asked = accepted and (self.requests or {})[row.owner .. ":" .. (row.tournament or row.id)]
    if asked then
        asked.turn = 0
    end
    return accepted
end

function Service:acceptHeader(row, actor, copied)
    local comp = self.competitions
    local key = Model.key(row)
    local data = self:data(true)
    local record = data[key]
    if copied and row.closed then
        return false
    elseif copied and record and not record.copied and not record.base then
        if supersedes(row, record.header) then
            record.base = { header = record.header, stages = copy(record.stages), editor = record.editor }
        end
    elseif record and actor == self.core.character then
        -- This client now answers for the whole tournament.
        record.copied, record.base = nil, nil
    elseif record and not copied then
        Service.unwrap(record, actor)
        if not record.header then
            record.header = row
            record.editor = actor ~= row.owner and actor or nil
            comp.adjustments:apply("T", key)
            return true
        end
    end
    if record then
        local before = record.header
        if row.placement ~= before.placement or not supersedes(row, before) then
            return false
        end
        for id in pairs(before.stages) do
            if not row.stages[id] then
                record.stages[id] = nil
            end
        end
        record.header = row
        -- What this client was about to send belongs to the old header.
        record.publication = nil
        self:changed(record, before, actor)
    elseif count(data) < Model.maximumTournaments then
        record = { header = row, stages = {}, copied = copied or nil }
        data[key] = record
    else
        return false
    end
    -- Who has the change besides the organizer, who may be offline.
    record.editor = actor ~= row.owner and actor or nil
    comp.adjustments:apply("T", key)
    if row.closed then
        if actor ~= self.core.character then
            self:verify(record)
        end
        addon.Scaglie.notify(self.core)
        addon.AwardLog.touch(self.core)
    end
    return true
end

function Service:acceptStage(row, actor, copied)
    local record = self:get(row.owner .. ":" .. row.tournament)
    if copied and not (record and (record.copied or record.base)) then
        return false
    end
    if
        not record
        or record.header.stages[row.id] ~= row.revision
        or row.start < record.header.first
        or row.start >= record.header.finish
        or (
            record.header.closed
            and ((not row.confirmed and not row.void) or row.start > record.header.closed)
        )
    then
        return false
    end
    local own, verified = record.stages[row.id], Service.verified(record, row.id, actor)
    local clash = false
    if own and own.revision == row.revision then
        local mine, theirs = Codec.stageBody(own), Codec.stageBody(row)
        if mine == theirs or (not verified and record.header.closed) then
            return false
        end
        -- Two managers changed it without knowing of each other, and the members have one or the
        -- other under the same number: who sees both gives the same one to everybody.
        clash = not copied and not record.copied and not record.base and self:canEdit(record)
        if not verified and not precedes(row, own, theirs > mine) then
            if clash then
                self:change(record, copy(own))
            end
            return false
        end
    end
    for id, stage in pairs(record.stages) do
        if id ~= row.id and row.source and stage.source == row.source and record.header.stages[id] then
            return false
        end
    end
    record.stages[row.id] = row
    self:moved(record, own, row)
    if clash then
        self:change(record, copy(row))
    end
    if record.header.closed then
        addon.Scaglie.notify(self.core)
        addon.AwardLog.touch(self.core)
    end
    return true
end

-- Two people can change a stage at the same time, and a member can miss one of
-- the two: a closed tournament has the stages of who closed it. They follow
-- the closing; who does not get them asks later (`maintain`).
function Service:verify(record)
    local waiting = {}
    for id in pairs(record.header.stages) do
        waiting[id] = true
    end
    record.verify = next(waiting) and waiting or nil
    self.asked = self.asked or {}
    self.asked[Model.key(record.header)] = (self.core.platform:time() or 0) + 30
end

-- Whether a stage comes from who gave the closing, and is then the right one.
function Service.verified(record, id, actor)
    if not record.verify or actor ~= (record.editor or record.header.owner) then
        return false
    end
    record.verify[id] = nil
    if not next(record.verify) then
        record.verify = nil
    end
    return true
end

-- A header from whoever wrote the copied one replaces what a third member
-- handed over.
function Service.unwrap(record, actor)
    local base = record.base
    if (not record.copied and not base) or (actor ~= record.header.owner and actor ~= record.editor) then
        return
    end
    record.header, record.stages = base and base.header or nil, base and base.stages or {}
    record.editor = base and base.editor or nil
    record.copied, record.base, record.publication = nil, nil, nil
end

--- Forgets the copies of the tournaments of `actor`, who did not confirm them.
function Service:forgetCopies(actor)
    local data = self:data() or {}
    for key, record in pairs(data) do
        if (record.copied or record.base) and (record.editor or record.header.owner) == actor then
            Service.unwrap(record, actor)
            if not record.header then
                data[key] = nil
            end
        end
    end
end

-- Tells a participant that the dates, the title or the prizes changed.
function Service:changed(record, before, actor)
    local header = record.header
    if
        header.closed
        or (
            header.first == before.first
            and header.finish == before.finish
            and header.title == before.title
            and addon.Scaglie.same(header.prizes, before.prizes)
        )
    then
        return
    end
    local key = Model.key(header)
    self.core:notifyCharacters(actor, function(guid)
        return self:participates(record, guid)
    end, "noticeTournamentChanged", header.title, key .. ":" .. header.revision, "tournaments", key)
end

-- Tells a participant that a stage moved. Members enrolled in the linked
-- competition already receive the competition's own change notice.
function Service:moved(record, before, after)
    if not before or before.start == after.start or after.void then
        return
    end
    local live = after.source and self.competitions:get(after.source)
    local key = Model.key(record.header)
    self.core:notifyCharacters(
        nil,
        function(guid)
            return not (live and live.players[guid]) and self:participates(record, guid)
        end,
        "noticeTournamentStageMoved",
        after.title,
        key .. ":" .. after.id .. ":" .. after.revision,
        "tournaments",
        key
    )
end
