local _, addon = ...
-- What arrives from the other members: who may send each packet, the function
-- that takes it, and what waits for a race that is not here yet.
local Model, Service = addon.CompetitionModel, addon.Competitions

-- Who may send a packet of a race. Its organizer must still be in the guild:
-- without them a manager closes it, tells the closed race or cancels it.
local function present(self, row)
    return self.core.roster.members[row.owner] ~= nil
end

local function organizer(self, row, actor)
    return actor == row.owner and present(self, row)
end

local function organizerOrManager(self, row, actor)
    return present(self, row) and (actor == row.owner or self:managesRaces(actor))
end

local function anyManager(self, row, actor)
    return organizer(self, row, actor) or self:managesRaces(actor)
end

-- The archive awards points and Scaglie: only who may organize a race can
-- send one, as for the race itself.
local function managingOrganizer(self, row, actor)
    return organizer(self, row, actor) and self:managesRaces(actor)
end

-- For the organizer: a result of the game comes from who made it, one written
-- by hand from the manager who wrote it.
local function toOrganizer(self, row)
    return row.owner == self.core.character and present(self, row)
end

local function writtenToOrganizer(self, row, actor)
    return toOrganizer(self, row)
        and row.actor == actor
        and self:managesRaces(actor)
        and row.source ~= "N"
        and row.source ~= "D"
end

local function organizerToMe(self, row, actor)
    return organizer(self, row, actor) and row.target == self.core.character
end

-- Who leaves says it itself; who tells the race says it with the team that
-- keeps the points (see `acceptDeparture`).
local function whoLeaves(self, row, actor)
    if row.team then
        return present(self, row) or self:managesRaces(actor)
    end
    return present(self, row) and (actor == row.target or actor == row.owner)
end

-- The packets of a race: who may send them (`from`), whether only to one
-- member (`whisper`), and the method that takes them.
local packets = {
    -- Snapshots.
    E = { from = organizer, take = "acceptRace" },
    V = { from = organizerOrManager, take = "acceptRevision" },
    L = { from = anyManager, take = "acceptResult" },
    F = { from = anyManager, take = "acceptSeal" },
    M = { from = writtenToOrganizer, take = "commitEntry", whisper = true },
    Z = { from = managingOrganizer, take = "acceptArchive", whisper = true },
    -- Actions.
    J = { from = present, take = "acceptPlayer" },
    P = { from = anyManager, take = "acceptPlayer" },
    Q = { from = whoLeaves, take = "acceptDeparture" },
    X = { from = anyManager, take = "acceptCancellation" },
    N = { from = toOrganizer, take = "acceptObservation", whisper = true },
    A = { from = organizer, take = "acceptReceipt", whisper = true },
    R = { from = organizer, take = "acceptReceipt", whisper = true },
    G = { from = organizerToMe, take = "receiveGain", whisper = true },
}

function Service:allows(lead, row, actor, channel)
    local rule = packets[lead]
    return rule ~= nil
        and self:ready()
        and (channel == "WHISPER" or not rule.whisper)
        and rule.from(self, row, actor)
end

-- Whether the packet belongs to an event deleted from the guild.
function Service:removed(row, actor)
    local kind, key = "C", row.id
    if row.packet == "T" then
        kind, key = "T", Model.key(row)
    elseif row.packet == "U" then
        kind, key = "T", row.owner .. ":" .. row.tournament
    elseif row.packet ~= "Z" then
        key = row.owner .. ":" .. (row.competition or row.id)
    end
    return self.removals:refuses(kind, key, actor)
end

-- Records waiting for their race: in all, and from one member.
Service.earlyLimit, Service.earlyOwn = 96, 64

function Service:defer(key, lead, row, sender, at, channel)
    self:prune(at)
    local total, own = 0, 0
    for _, entry in pairs(self.early) do
        total = total + 1
        own = own + (entry.actor == sender and 1 or 0)
    end
    local entryID = row.entry or (row.packet == "M" and row.id) or ""
    local slot = table.concat({ key, lead, sender, row.target or "", row.sequence or 0, entryID }, "|")
    if total < Service.earlyLimit and own < Service.earlyOwn then
        self.early[slot] = { key = key, row = row, actor = sender, untilAt = at + 90, channel = channel }
    end
end

-- What a third member may hand over in place of an organizer who is away
-- (channel "COPY"): the definition of a race or tournament, never its results
-- or its seal.
local copies = { E = true, V = true, T = true, U = true }

--- Takes a complete record from `actor`. Returns whether it changed something.
function Service:acceptSnapshot(row, actor, at, channel)
    local lead, copied = row.packet, channel == "COPY"
    if copied and not copies[lead] then
        return false
    elseif lead == "W" then
        return self.removals:accept(row, actor)
    elseif lead == "B" then
        return self.adjustments:accept(row, actor, channel)
    elseif lead == "H" then
        return self.prices:accept(row, actor, channel)
    elseif self:removed(row, actor) then
        return false
    elseif lead == "T" or lead == "U" then
        local accepted = self.tournaments:accept(row, actor, copied)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("tournament_received")
        end
        return accepted
    elseif lead == "I" then
        return channel == "WHISPER" and self.tournaments:acceptSource(row, actor)
    elseif not self:allows(lead, row, actor, channel) then
        return false
    elseif lead == "E" or lead == "Z" then
        return self[packets[lead].take](self, row, actor, at, channel)
    end
    local key = row.owner .. ":" .. (row.competition or row.id)
    local record = self:get(key)
    if not record then
        if not copied then
            self:defer(key, lead, row, actor, at, channel)
            if lead == "F" then
                self:askUnknown(key)
            end
        end
        return false
    end
    self.heard[key] = self.platform:time()
    return self[packets[lead].take](self, record, row, actor, at, channel)
end

--- Answers the questions of a member on something else than one race. `now` is
--- missing for what waited (see `defer`).
function Service:answerQuestion(lead, row, actor, at, channel, now)
    if not now or not self:ready() then
        return
    elseif lead == "K" then
        self.tournaments:recover(row, actor, now, channel)
    elseif lead == "I" and channel == "WHISPER" then
        self.tournaments:recoverSource(row, actor, now)
    elseif lead == "Y" and channel == "GUILD" then
        self:recoverArchive(actor, now, at)
    end
end

--- Takes a short packet from `actor`. Returns whether it changed something.
function Service:acceptAction(lead, row, actor, at, channel, now)
    if
        row
        and row.owner
        and self:ready()
        and self.removals:refuses(lead == "K" and "T" or "C", Model.key(row), actor, lead == "X")
    then
        return false
    elseif lead == "S" or lead == "O" then
        return self.adjustments:exchange(lead, row, actor, now, channel)
    elseif lead == "V" or lead == "W" then
        return self.prices:exchange(lead, row, actor, now, channel)
    elseif lead == "I" or lead == "K" or lead == "Y" then
        self:answerQuestion(lead, row, actor, at, channel, now)
        return true
    elseif lead == "C" then
        return self:hearHolding(row, actor, channel)
    elseif not self:allows(lead, row, actor, channel) then
        return false
    end
    local record = self:get(Model.key(row))
    if channel == "COPY" then
        return lead == "X" and record ~= nil and self:copyCancellation(record, row, actor)
    elseif not record then
        row.lead = lead
        self:defer(Model.key(row), lead, row, actor, at, channel)
        return false
    end
    return self[packets[lead].take](self, record, row, actor, at, lead)
end
