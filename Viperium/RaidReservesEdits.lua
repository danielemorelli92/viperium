local _, addon = ...
-- What the player does with the loot of a raid: chooses pieces, for himself or
-- as who organizes for others, and sets the rules. And the reminder for who
-- comes and has not chosen.
local Event, Codec = addon.CalendarEvent, addon.CalendarWire
local Reserves, Calendar = addon.RaidReserves, addon.Calendar

local max = 4294967295

-- Writes one row about `record`, here and to the guild. A row still waiting to
-- leave is replaced by the next one about the same thing.
local function tell(self, record, row, at)
    local event, held = record.current, record.loot and record.loot[row.slot]
    row.revision, row.at = held and held.revision + 1 or 1, at
    if row.revision > max then
        return "calendarLimit"
    end
    local key = table.concat({ "L", event.owner, event.id, row.slot }, "|")
    if not self.transport.outbox:canEnqueue(1, key) then
        return "syncQueueFull"
    end
    local message = Codec.action("L", event, row)
    local lead, action = Codec.decodeAction(message, at)
    if not lead or not self:acceptAction(lead, action, self.core.character, at) then
        return "calendarDenied"
    end
    self.transport:enqueue({ message }, nil, key)
    return "reservesSaved"
end

-- The time and the loot of a raid that is still on.
local function open(self, record)
    local at = self:ready() and self.platform:serverTime()
    if not at or not record or record.current.kind ~= "raid" or not Event.live(record.current, at) then
        return nil
    end
    return at, Reserves.read(self.core, record, at)
end

--- Why the player cannot choose for `target` now, nil when it is possible.
--- Without a target, for himself.
function Calendar:reserveProblem(record, target, board)
    local rules, me = board.rules, self.core.character
    if not rules.raid then
        return "reservesNoRaid"
    elseif rules.count == 0 then
        return "reservesNone"
    elseif target and target ~= me then
        return not self:canAct(record.current) and "calendarDenied" or nil
    elseif rules.closed then
        -- Also for who organizes: a late choice for himself would be a privilege.
        return "reservesClosed"
    elseif not Reserves.enrolled(record, me) then
        return "reservesNotIn"
    end
end

--- Reserves a piece for the player or for `target`, or gives it up when it is
--- already chosen. `outsider` is the name of a target of another guild.
function Calendar:toggleReserve(record, id, target, outsider)
    local at, board = open(self, record)
    target = target or self.core.character
    if not at then
        return "calendarDenied"
    end
    local problem = self:reserveProblem(record, target, board)
    if problem then
        return problem
    end
    local entry, items, found = board.byGuid[target], {}, false
    for _, choice in ipairs(entry and entry.items or {}) do
        if choice.id == id then
            found = true
        elseif choice.state ~= "gone" and choice.state ~= "kind" then
            items[#items + 1] = choice.id
        end
    end
    if not found then
        if board.hard[id] then
            return "reservesHard"
        elseif #addon.DungeonCatalogue.sources(board.rules.raid, id) == 0 then
            return "calendarDenied"
        elseif not Reserves.bookable(self.core, board.rules.raid, id) then
            return "reservesKind"
        elseif entry and entry.valid >= board.rules.count then
            return "reservesFull"
        end
        items[#items + 1] = id
        -- The pieces the guild took in the meantime wait only while there is room.
        for place = #items - 1, 1, -1 do
            if #items > Reserves.maximum and board.hard[items[place]] then
                table.remove(items, place)
            end
        end
    end
    if outsider then
        return tell(self, record, { slot = target, name = outsider, items = items }, at)
    end
    return tell(self, record, { slot = "V" .. target, target = target, items = items }, at)
end

--- Keeps a piece for the guild, with the letter of the reason, or gives it back
--- with none. After the closing a piece somebody reserved stays theirs.
function Calendar:keepPiece(record, id, reason)
    local at, board = open(self, record)
    if not at or not self:canAct(record.current) or not board.rules.raid then
        return "calendarDenied"
    elseif reason then
        local count = 0
        for _ in pairs(board.hard) do
            count = count + 1
        end
        if count >= Reserves.maxHard and not board.hard[id] then
            return "reservesHardLimit"
        elseif board.rules.closed and board.byItem[id] then
            return "reservesTaken"
        elseif #addon.DungeonCatalogue.sources(board.rules.raid, id) == 0 then
            return "calendarDenied"
        end
    end
    -- Another reason, or none, takes the place of the name.
    local named = record.loot and record.loot["N" .. id]
    if named and named.heir then
        local status = tell(self, record, { slot = named.slot, piece = id }, at)
        if status ~= "reservesSaved" then
            return status
        end
    end
    return tell(self, record, { slot = "H" .. id, item = id, reason = reason }, at)
end

--- Writes who has a piece the guild keeps: a member, or `outsider`, the name of
--- somebody of another guild. Also after the closing.
function Calendar:keepPieceFor(record, id, heir, outsider)
    local at, board = open(self, record)
    if not at or not self:canAct(record.current) or not board.hard[id] then
        return "calendarDenied"
    end
    return tell(self, record, { slot = "N" .. id, piece = id, heir = heir, outsider = outsider }, at)
end

--- Changes the rules: any of { raid, count, hidden, manual, closed }. A value
--- given as "none" is taken away.
function Calendar:setReserveRules(record, changes)
    local at = self:ready() and self.platform:serverTime()
    if
        not at
        or not record
        or record.current.kind ~= "raid"
        or not Event.live(record.current, at)
        or not self:canAct(record.current)
    then
        return "calendarDenied"
    end
    local held = record.loot and record.loot.S
    local row = { slot = "S" }
    for _, name in ipairs({ "raid", "count", "hidden", "manual", "closed" }) do
        local value = changes[name]
        if value == nil and held then
            value = held[name]
        end
        if value ~= "none" then
            row[name] = value
        end
    end
    -- A raid made up on the spot would be born closed.
    if not held and record.current.start - Reserves.lead <= at then
        row.manual = true
    end
    return tell(self, record, row, at)
end

--- Closes the choices now. The list as it stands leaves with the closing and
--- holds for everybody, also where a later choice came first.
function Calendar:closeReserves(record)
    local at, board = open(self, record)
    if not at or board.rules.closed then
        return "calendarDenied"
    elseif not self.transport.outbox:canEnqueue(#board.members + 1) then
        return "syncQueueFull"
    end
    local status = self:setReserveRules(record, { closed = at })
    if status ~= "reservesSaved" then
        return status
    end
    for _, entry in ipairs(board.members) do
        local row = entry.row
        if row and row.actor == entry.guid and #row.items > 0 then
            tell(self, record, { slot = row.slot, target = row.target, items = row.items, final = true }, at)
        end
    end
    return "reservesClosedNow"
end

--- Opens the choices again, until who organizes closes them.
function Calendar:reopenReserves(record)
    return self:setReserveRules(record, { closed = "none", manual = true })
end

-- Seconds before the closing, or before the start when it is closed by hand.
local notice = 3600

--- Tells once who comes to a raid and has no piece that counts, an hour before
--- the closing.
function Calendar:remindReserves(at)
    local mode = self:reminderMode()
    local own = self.core.settings.calendarReminders
    own = own and own[self.core.character]
    if mode == "off" or not own then
        return
    end
    for _, row in ipairs(self:list(at, at + 86400)) do
        local record, event = row.record, row.record.current
        local key = ("%s:%s:loot"):format(self.core.identity.key, row.key)
        if
            event.kind == "raid"
            and record.loot
            and not event.cancelled
            and Reserves.enrolled(record, self.core.character)
            and (not own[key] or own[key].start ~= event.start)
        then
            local rules = Reserves.rules(record, at)
            if rules.count > 0 and not rules.closed and at >= (rules.closes or event.start) - notice then
                local entry = Reserves.read(self.core, record, at).byGuid[self.core.character]
                if entry and entry.valid == 0 then
                    own[key] = { start = event.start, seconds = 0 }
                    self.core:notify(
                        "noticeReserves",
                        mode == "center",
                        event.title,
                        event.id .. ":" .. event.start,
                        "calendar",
                        row.key
                    )
                end
            end
        end
    end
end
