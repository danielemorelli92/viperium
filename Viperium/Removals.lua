local _, addon = ...
-- Deleted events. A deletion is a small record that outlives the event: it
-- keeps the event from coming back when somebody who was away sends it again,
-- and every member entitled to delete the event hands it to who was offline.
local Record = addon.RecordWire
local Removals = {}
Removals.__index = Removals
addon.Removals = Removals

-- E: calendar event, C: competition, T: tournament.
Removals.kinds = { E = true, C = true, T = true }
Removals.limit, Removals.batch = 512, 40
-- Deletions kept for a member who can delete only their own events, so that
-- one member cannot push out those of the guild.
Removals.ownLimit = 128
-- Seconds the packets for earlier versions wait after a deletion.
Removals.legacyDelay = 6
-- Seconds before the same member is sent the whole list, or one record, again.
Removals.replyEvery, Removals.correctEvery = 600, 120
-- At login: the deletions of the last three days, this many (two packets).
Removals.repeatFor, Removals.repeated = 3 * 86400, 8

function Removals.new(competitions)
    return setmetatable({ competitions = competitions, core = competitions.core, replies = {} }, Removals)
end

local function slot(kind, key)
    return kind .. ":" .. key
end

local function owner(key)
    return addon.TournamentModel.source(key)
end

function Removals:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.removals) ~= "table" and create then
        guild.removals = {}
    end
    return type(guild.removals) == "table" and guild.removals or nil
end

function Removals:has(kind, key)
    local rows = self:data()
    return rows ~= nil and rows[slot(kind, key)] ~= nil
end

--- The keys of the events of a kind deleted since `at`.
function Removals:recent(kind, at)
    local keys = {}
    for id, row in pairs(self:data() or {}) do
        if id:sub(1, 1) == kind and row.at >= at then
            keys[#keys + 1] = id:sub(3)
        end
    end
    table.sort(keys)
    return keys
end

--- Whether `actor` may delete the event. A race or a tournament: who manages
--- them (owner, 2026-12-24). A calendar event: its organizer, or a member with
--- the moderation permission. What was given outside every event is no race.
function Removals:allowed(kind, key, actor)
    local core = self.core
    if not core.roster or not Removals.kinds[kind] or addon.Adjustments.direct(kind, key) then
        return false
    end
    if kind ~= "E" then
        return addon.Permissions.managesRaces(core.roster, core.policy.record, actor)
    end
    return addon.Permissions.moderates(core.roster, core.policy.record, actor)
        or (
            actor == owner(key)
            and addon.Permissions.can(core.roster, core.policy.record, actor, "manageOwnEvent")
        )
end

--- Whether the page shows the delete action; follows the role preview.
function Removals:canRemove(kind, key)
    local core = self.core
    if not self.competitions:ready() or not self:allowed(kind, key, core.character) then
        return false
    end
    if owner(key) == core.character then
        return true
    elseif kind == "E" then
        return core.policy:displayModerates()
    end
    return core.policy:displayManagesRaces()
end

-- Wire: "W|<kind>:<owner>:<id>:<at>,...".
function Removals.encode(rows)
    local parts = {}
    for index, row in ipairs(rows) do
        parts[index] = ("%s:%s:%d"):format(row.kind, row.key, row.at)
    end
    return Record.frames("W|" .. table.concat(parts, ","), addon.CompetitionWire.maxParts)
end

function Removals.decode(body, now)
    local rows = {}
    for entry in (body:sub(3) .. ","):gmatch("([^,]*),") do
        local kind, key, at = entry:match("^([ECT]):([^:]+:[^:]+):(%d+)$")
        at = Record.number(at)
        if not kind or not owner(key) or not addon.isInteger(at, 1, now + 120) or #rows >= Removals.batch then
            return nil
        end
        rows[#rows + 1] = { kind = kind, key = key, at = at }
    end
    return { packet = "W", rows = rows }
end

-- Every trace of the event leaves with it; what it had awarded is derived
-- from these records, so points and Scaglie are gone too.
function Removals:erase(kind, key, actor, at)
    local core = self.core
    local guild = core.guild
    local title, concerns = nil, nil
    if core.awardLog then
        core.awardLog:keep(kind, key, actor, at)
    end
    self.competitions.adjustments:erase(kind, key)
    self.competitions.prices:erase(kind, key)
    if kind == "C" then
        local record, result = (guild.competitions or {})[key], (guild.competitionResults or {})[key]
        local players = record and not record.cancelled and record.players or {}
        local participants = result and result.participants or {}
        concerns = function(guid)
            return players[guid] ~= nil or participants[guid] ~= nil
        end
        if record then
            title = record.event.title
            guild.competitions[key] = nil
        end
        if result then
            title = title or result.title
            addon.Finalizations.competitionVoided(core, result, { at = at, actor = actor })
            guild.competitionResults[key] = nil
        end
        for _, field in ipairs({ "pointLedger", "privatePointLedger" }) do
            if type(guild[field]) == "table" then
                guild[field][key] = nil
            end
        end
        guild.pointTotals = nil
        self.competitions.history = nil
        for token, row in pairs(self.competitions.early) do
            if row.key == key then
                self.competitions.early[token] = nil
            end
        end
    elseif kind == "T" then
        local record = (guild.tournaments or {})[key]
        if record then
            title = record.header.title
            concerns = function(guid)
                return self.competitions.tournaments:participates(record, guid)
            end
            guild.tournaments[key] = nil
        end
    else
        local record = (guild.calendar or {})[key]
        if record then
            local event = record.current
            local now = core.platform:serverTime() or at
            title = event.title
            local live = not event.cancelled
                and event.start + event.duration * 60 > now
                and core.calendar:reminderMode() ~= "off"
            concerns = function(guid)
                local answer = live and record.responses[guid]
                return answer and answer.status ~= "N"
            end
            guild.calendar[key] = nil
        end
        for token, row in pairs(core.calendar.pending) do
            if row.key == key then
                core.calendar.pending[token] = nil
            end
        end
    end
    if title then
        local notice = kind == "E" and "noticeCalendarRemoved" or "noticeCompetitionRemoved"
        local page = kind == "E" and "calendar" or kind == "T" and "tournaments" or "competitions"
        core:notifyCharacters(actor, concerns, notice, title, slot(kind, key), page, nil, at)
    end
end

-- Drops the oldest deletion of a member at their own limit, or the oldest of
-- all when the list is full.
function Removals:makeRoom(rows, actor)
    local size, own, oldest, oldestOwn = 0, 0, nil, nil
    for id, row in pairs(rows) do
        size = size + 1
        if not oldest or row.at < rows[oldest].at or (row.at == rows[oldest].at and id < oldest) then
            oldest = id
        end
        if row.actor == actor then
            own = own + 1
            if
                not oldestOwn
                or row.at < rows[oldestOwn].at
                or (row.at == rows[oldestOwn].at and id < oldestOwn)
            then
                oldestOwn = id
            end
        end
    end
    local core = self.core
    if
        own >= Removals.ownLimit and not addon.Permissions.moderates(core.roster, core.policy.record, actor)
    then
        rows[oldestOwn] = nil
    elseif size >= Removals.limit then
        rows[oldest] = nil
    end
end

function Removals:store(kind, key, actor, at)
    local rows = self:data(true)
    -- Below the smaller limit there is nothing to drop.
    if addon.count(rows) >= Removals.ownLimit then
        self:makeRoom(rows, actor)
    end
    rows[slot(kind, key)] = { at = at, actor = actor }
    self:erase(kind, key, actor, at)
end

--- Applies the deletions sent by `actor`, each only if the sender may delete
--- that event.
function Removals:accept(packet, actor)
    if not self.competitions:ready() then
        return false
    end
    local accepted = false
    for _, row in ipairs(packet.rows) do
        if not self:has(row.kind, row.key) and self:allowed(row.kind, row.key, actor) then
            self:store(row.kind, row.key, actor, row.at)
            accepted = true
        end
    end
    return accepted
end

--- Deletes events of one kind for the whole guild, all or nothing. `legacy`
--- are the frames that tell an earlier version at least that they are
--- cancelled; { frames, transport } each.
function Removals:remove(kind, keys, legacy)
    local core, me = self.core, self.core.character
    local at = core.platform:serverTime()
    local rows = {}
    if not at or not self.competitions:ready() or #keys == 0 or #keys > Removals.batch then
        return false
    end
    for index, key in ipairs(keys) do
        if not self:allowed(kind, key, me) then
            return false
        end
        rows[index] = { kind = kind, key = key, at = at }
    end
    local transport = self.competitions.transport
    if not transport.outbox:canEnqueue(1 + #(legacy or {})) then
        return false, "syncQueueFull"
    end
    transport:enqueue(Removals.encode(rows))
    for _, row in ipairs(rows) do
        self:store(kind, row.key, me, at)
    end
    -- After the deletion, so that who has this version ignores them. They may
    -- use another service's queue, which does not wait for this one.
    for _, item in ipairs(legacy or {}) do
        if item[2]:enqueue(item[1]) then
            item[2].outbox:hold(item[1], at + Removals.legacyDelay)
        end
    end
    if addon.DebugLog then
        addon.DebugLog.event("event_removed")
    end
    return true
end

--- Hands the deletions to a member who just came back, or to the whole guild when
--- several wait together and there is no `recipient`.
function Removals:recover(recipient, now)
    local rows, me = {}, self.core.character
    local asker = recipient or "guild"
    if
        not self.competitions.transport
        or now < (self.replies[asker] or 0)
        or #self.competitions.transport.queue >= 60
    then
        return
    end
    for id, row in pairs(self:data() or {}) do
        local kind, key = id:sub(1, 1), id:sub(3)
        if self:allowed(kind, key, me) then
            rows[#rows + 1] = { kind = kind, key = key, at = row.at }
        end
    end
    if #rows == 0 then
        return
    end
    table.sort(rows, function(a, b)
        return a.at > b.at or (a.at == b.at and a.key < b.key)
    end)
    while #rows > Removals.batch do
        rows[#rows] = nil
    end
    if self.competitions.transport:enqueue(Removals.encode(rows), recipient, false) then
        self.replies[asker] = now + Removals.replyEvery
    end
end

--- Repeats to the guild, at login, the last deletions of this character: who was
--- away when they were made came back while it was away, and still has the event.
function Removals:repeatOwn(at)
    local rows, me = {}, self.core.character
    for id, row in pairs(self:data() or {}) do
        local kind, key = id:sub(1, 1), id:sub(3)
        if row.actor == me and row.at >= at - Removals.repeatFor and self:allowed(kind, key, me) then
            rows[#rows + 1] = { kind = kind, key = key, at = row.at }
        end
    end
    table.sort(rows, function(a, b)
        return a.at > b.at or (a.at == b.at and a.key < b.key)
    end)
    while #rows > Removals.repeated do
        rows[#rows] = nil
    end
    if #rows > 0 then
        self.competitions.transport:enqueue(Removals.encode(rows), nil, false)
    end
end

--- Whether a received record belongs to a deleted event. Who sent it still
--- has the event, so whoever may delete it answers with the deletion; not
--- when `quiet`, for the cancellation that earlier versions get.
function Removals:refuses(kind, key, actor, quiet)
    if not self:has(kind, key) then
        return false
    end
    local now = self.core.platform:time()
    local token = slot(kind, key) .. ":" .. actor
    if
        now
        and not quiet
        and actor ~= self.core.character
        and now >= (self.replies[token] or 0)
        and self.competitions.transport
        and #self.competitions.transport.queue < 60
        and self:allowed(kind, key, self.core.character)
    then
        local row = { kind = kind, key = key, at = self:data()[slot(kind, key)].at }
        if self.competitions.transport:enqueue(Removals.encode({ row }), actor) then
            self.replies[token] = now + Removals.correctEvery
        end
    end
    return true
end
