local _, addon = ...
-- What an organizer does with an event: writes and changes it, alone or as a
-- series, ends it, cancels it, deletes it.
local Event, Date, Codec = addon.CalendarEvent, addon.CalendarDate, addon.CalendarWire
local Calendar = addon.Calendar
local copy = addon.copy

function Calendar:nextID()
    self.serial = self.serial + 1
    return self.platform:nonce(self.core.character .. ":calendar:" .. self.serial)
end

-- Why what the player wrote cannot become an event, if it cannot.
function Calendar:inputProblem(input, previous)
    if
        input.kind == "custom"
        and Event.validText(input.title, 1, 70)
        and Event.restrictedText(input.title)
    then
        return "calendarRestrictedName"
    end
    if
        input.assistant
        and (
            not self.core.roster.members[input.assistant]
            or (
                (not previous or input.assistant ~= previous.assistant)
                and not self:can(input.assistant, "manageOwnEvent")
            )
        )
    then
        return "calendarInvalidAssistant"
    end
    if
        addon.isInteger(input.capacity, 1, 40)
        and (tonumber(input.tanks) or 0)
                + (tonumber(input.healers) or 0)
                + (tonumber(input.damage) or 0)
            > input.capacity
    then
        return "calendarQuotaTooMany"
    end
end

-- The event with what the player wrote, or the next revision of `previous`.
function Calendar:draft(input, previous, repeats, at)
    local event = copy(input)
    event.owner = previous and previous.owner or self.core.character
    event.id = previous and previous.id or self:nextID()
    event.series = previous and previous.series or (repeats > 1 and event.id or nil)
    event.created = previous and previous.created or at
    event.kind = previous and previous.kind or input.kind
    event.revision = previous and previous.revision + 1 or 1
    event.changed, event.cancelled = at, false
    return event
end

-- The event and its repetitions, each an event of its own; nil when one of the
-- dates cannot be.
function Calendar:occurrences(event, pattern, repeats, at)
    local dates = Event.occurrences(event.start, event.cutoff, pattern, repeats)
    if not dates then
        return nil
    end
    local rows = { event }
    for index = 2, repeats do
        local occurrence = copy(event)
        occurrence.id = self:nextID()
        occurrence.start, occurrence.cutoff = dates[index].start, dates[index].cutoff
        if not Event.valid(occurrence, at) then
            return nil
        end
        rows[index] = occurrence
    end
    return rows
end

-- Accepts every occurrence locally before any is published, or none: a refused
-- one cannot leave part of a series in the guild.
function Calendar:acceptAll(occurrences, at)
    local accepted = {}
    for _, event in ipairs(occurrences) do
        local key = Event.key(event.owner, event.id)
        local created = (self:data() or {})[key] == nil
        if not self:acceptSnapshot(event, self.core.character, at) then
            local events = self:data(true)
            for _, previousKey in ipairs(accepted) do
                events[previousKey] = nil
            end
            return false
        end
        if created then
            accepted[#accepted + 1] = key
        end
    end
    return true
end

--- Saves an edit of one occurrence, or creates an event. A new event with
--- `repeats` above 1 becomes a series of individual occurrences that follow
--- `pattern` ("daily", "weekly" by default, "biweekly" or "monthly"). Edits
--- always apply to a single occurrence.
function Calendar:save(input, record, repeats, expected, pattern)
    if not self:ready() then
        return "unavailable"
    end
    local at, me = self.platform:serverTime(), self.core.character
    local previous = record and record.current
    if expected and previous ~= expected then
        if addon.DebugLog then
            addon.DebugLog.event("calendar_edit_conflict")
        end
        return "calendarEditConflict"
    end
    if
        not at
        or (previous and (previous.cancelled or not self:canAct(previous)))
        or (not previous and not self:canCreate(input.kind, me))
    then
        return "calendarDenied"
    end
    local refused = self:inputProblem(input, previous)
    if refused then
        return refused
    end
    pattern = pattern or "weekly"
    if
        not addon.isInteger(repeats, 1, Event.maxRepeats)
        or (previous and repeats ~= 1)
        or not Date.recurs(pattern)
    then
        return "calendarInvalid"
    end
    if not previous and not self:space(me, at, repeats) then
        return "calendarLimit"
    end
    local event = self:draft(input, previous, repeats, at)
    if not Event.valid(event, at) or (not previous and event.start <= at) or Event.finish(event) <= at then
        return "calendarInvalid"
    end
    if not self.transport.outbox:canEnqueue(repeats) then
        return "syncQueueFull"
    end
    local occurrences = self:occurrences(event, pattern, repeats, at)
    if not occurrences then
        return "calendarInvalid"
    end
    if not self:acceptAll(occurrences, at) then
        return "calendarDenied"
    end
    for _, occurrence in ipairs(occurrences) do
        self:publish(occurrence)
    end
    if addon.DebugLog then
        addon.DebugLog.event("calendar_saved")
    end
    return "calendarSaved", Event.key(event.owner, event.id), occurrences
end

function Calendar:cancel(record)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or record.current.cancelled
        or not self:canAct(record.current)
        or Event.finish(record.current) <= at
    then
        return "calendarDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local event = copy(record.current)
    event.cancelled, event.changed, event.revision = true, at, event.revision + 1
    if self:acceptSnapshot(event, self.core.character, at) then
        self:publish(event)
        if addon.DebugLog then
            addon.DebugLog.event("calendar_cancelled")
        end
        return "calendarCancelled"
    end
    return "calendarDenied"
end

--- Ends an event in progress: it gets shorter, so its end is now.
function Calendar:endNow(record)
    local at = self.platform:serverTime()
    local current = record and record.current
    if not at or not current or not self:canEndNow(current, at) then
        return "calendarDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local event = copy(current)
    event.duration = math.floor((at - event.start) / 60)
    event.changed, event.revision = at, event.revision + 1
    if self:acceptSnapshot(event, self.core.character, at) then
        self:publish(event)
        return "calendarEnded"
    end
    return "calendarDenied"
end

function Calendar:canEndNow(event, at, preview)
    return not event.cancelled
        and at >= event.start + 60
        and at < Event.finish(event)
        and self:canAct(event, preview)
end

function Calendar:canRemove(event)
    return self:ready() and self.core.competitions.removals:canRemove("E", Event.key(event.owner, event.id))
end

--- Deletes an event for the whole guild; `following` also every later one of
--- its series. An earlier version shows them as cancelled.
function Calendar:remove(record, following)
    local at = self.platform:serverTime()
    if not at or not record or not self:ready() then
        return "calendarDenied"
    end
    local rows = following and self:following(record, at) or { record }
    local keys, legacy = {}, {}
    for index, row in ipairs(rows) do
        local event = copy(row.current)
        keys[index] = Event.key(event.owner, event.id)
        if not event.cancelled and self:canAct(event) then
            event.cancelled, event.changed, event.revision = true, at, event.revision + 1
            legacy[#legacy + 1] = { Codec.fragments(event), self.transport }
        end
    end
    if #legacy > 0 and not self.transport.outbox:canEnqueue(#legacy) then
        return "syncQueueFull"
    end
    local removed, reason = self.core.competitions.removals:remove("E", keys, legacy)
    return removed and "calendarRemoved" or reason or "calendarDenied"
end

--- Active occurrences of the record's series from this one onwards, sorted
--- by start. With `manageable`, only those the local character may manage
--- (`preview` checks the displayed permissions instead).
function Calendar:following(record, at, manageable, preview)
    local current, rows = record and record.current, {}
    if not current or not current.series or not at then
        return rows
    end
    for key, other in pairs(self:data() or {}) do
        local event = other.current
        if
            event.owner == current.owner
            and event.series == current.series
            and event.start >= current.start
            and not event.cancelled
            and Event.finish(event) > at
            and self:get(key)
            and (not manageable or self:canAct(event, preview))
        then
            rows[#rows + 1] = other
        end
    end
    table.sort(rows, function(a, b)
        return a.current.start < b.current.start
            or (a.current.start == b.current.start and a.current.id < b.current.id)
    end)
    return rows
end

--- Cancels this occurrence and every later active occurrence of its series
--- that the character may manage, all or nothing.
function Calendar:cancelFollowing(record)
    local at = self.platform:serverTime()
    local rows = self:ready() and self:following(record, at, true) or {}
    if not record or rows[1] ~= record then
        return "calendarDenied"
    end
    if not self.transport.outbox:canEnqueue(#rows) then
        return "syncQueueFull"
    end
    local me, applied = self.core.character, {}
    for _, row in ipairs(rows) do
        local event = copy(row.current)
        event.cancelled, event.changed, event.revision = true, at, event.revision + 1
        local before = { record = row, current = row.current, authored = row.authored }
        if not self:acceptSnapshot(event, me, at) then
            for _, undo in ipairs(applied) do
                undo.record.current, undo.record.authored = undo.current, undo.authored
            end
            return "calendarDenied"
        end
        before.event = event
        applied[#applied + 1] = before
    end
    for _, change in ipairs(applied) do
        self:publish(change.event)
    end
    if addon.DebugLog then
        addon.DebugLog.event("calendar_cancelled")
    end
    return "calendarSeriesCancelled"
end
