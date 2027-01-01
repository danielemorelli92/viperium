local _, addon = ...
-- What comes from the guild: events, answers and choices of the lineup, also
-- when they arrive before their event or from the copy of a third member.
local Event, Calendar = addon.CalendarEvent, addon.Calendar

-- Whether the record belongs to an event deleted from the guild.
function Calendar:refuses(row, actor)
    return self.core.competitions.removals:refuses(
        "E",
        Event.key(row.owner, row.id),
        actor,
        row.cancelled == true
    )
end

-- Answers that arrive before their event wait for it: at a login everybody
-- answers at once, and the organizer of many events is the slowest. The own room
-- holds what who organizes says of the loot of one raid.
local waitingRows, waitingOwn, waitingSeconds = 600, 100, 600

function Calendar:defer(key, lead, payload, sender, at)
    local slot = table.concat({ key, lead, sender, payload.slot or payload.target or "" }, "|")
    local previous = self.pending[slot]
    if previous and previous.expires >= at and payload.revision <= previous.payload.revision then
        return
    end
    local count, own = 0, 0
    for waiting, row in pairs(self.pending) do
        if row.expires < at then
            self.pending[waiting] = nil
        else
            count = count + 1
            own = own + (row.sender == sender and 1 or 0)
        end
    end
    if previous or (count < waitingRows and own < waitingOwn) then
        self.pending[slot] =
            { key = key, lead = lead, payload = payload, sender = sender, expires = at + waitingSeconds }
    end
end

function Calendar:applyPending(key, at)
    local events, actions = {}, {}
    for slot, row in pairs(self.pending) do
        if row.key == key then
            self.pending[slot] = nil
            if at <= row.expires then
                local list = row.lead == "D" and events or actions
                list[#list + 1] = row
            end
        end
    end
    -- The answers are judged with the dates of the last edit.
    for _, row in ipairs(events) do
        self:acceptSnapshot(row.payload, row.sender, at)
    end
    for _, row in ipairs(actions) do
        self:acceptAction(row.lead, row.payload, row.sender, at)
    end
end

-- What came after the closing that this client knows waits a little: who moved
-- it may be the next one to answer.
local function early(self, key, lead, action, actor, at, copied)
    if not copied and actor ~= self.core.character then
        self:defer(key, lead, action, actor, at)
    end
    return false
end

-- Puts back what this client knew directly, before a packet from the author
-- replaces the provisional copy of it. Edits by other people stay.
function Calendar.settle(record, actor, event)
    local unconfirmed, base = record.unconfirmed, record.base
    if not unconfirmed or not unconfirmed[actor] then
        return
    end
    local authored = base and base.authored or event
    if actor == record.current.owner then
        if record.current.actor == actor then
            record.current = base and base.current or event
        end
        record.origin, record.authored = base and record.origin or event, authored
    elseif record.current.actor == actor then
        record.current = base and base.current or record.authored or record.origin
    end
    unconfirmed[actor] = nil
    if not next(unconfirmed) then
        record.unconfirmed, record.base = nil, nil
    end
end

--- Forgets the provisional copies of `actor`: they were present long enough
--- to confirm them and did not.
function Calendar:forgetCopies(actor)
    for key, record in pairs(self:data() or {}) do
        if record.unconfirmed and record.unconfirmed[actor] then
            if actor == record.current.owner and not record.base then
                self:data()[key] = nil
            else
                Calendar.settle(record, actor, record.authored or record.origin)
            end
        end
        for _, rows in ipairs({ record.responses, record.decisions, record.loot }) do
            for guid, row in pairs(rows) do
                if row.copied and row.actor == actor then
                    rows[guid] = row.base
                end
            end
        end
    end
end

-- An event this client did not know. Only its owner can make it known: the edit
-- of somebody else waits for it.
function Calendar:acceptNew(key, event, actor, at, copied)
    if actor ~= event.owner then
        if not copied and (self:can(actor, "manageOwnEvent") or self:moderates(actor)) then
            self:defer(key, "D", event, actor, at)
        end
        return false
    end
    if not self:canCreate(event.kind, actor) or not self:space(actor, at, 1) then
        return false
    end
    self:data(true)[key] = {
        origin = event,
        current = event,
        responses = {},
        decisions = {},
        unconfirmed = copied and { [actor] = true } or nil,
    }
    self:applyPending(key, at)
    if actor ~= self.core.character and not event.cancelled then
        self.core:notify("noticeEvent", false, event.title, key, "calendar", key, event.changed)
    end
    return true
end

-- Whether `event` can take the place of `previous`: it comes from who may
-- manage it, keeps what never changes and is newer.
function Calendar:acceptsEdit(event, previous, actor)
    if
        event.kind ~= previous.kind
        or event.created ~= previous.created
        or event.series ~= previous.series
        or not self:mayManage(previous, actor)
        or (event.assistant ~= previous.assistant and actor ~= previous.owner and not self:moderates(actor))
        or (previous.cancelled and not event.cancelled)
    then
        return false
    end
    return previous.cancelled ~= event.cancelled or Event.newer(event, previous)
end

-- `channel` is "COPY" for a provisional copy handed over by a third member.
function Calendar:acceptSnapshot(event, actor, at, channel)
    local copied = channel == "COPY"
    if self:refuses(event, actor) then
        return false
    end
    local members = self.core.roster and self.core.roster.members
    if
        not members
        or not members[actor]
        or not members[event.owner]
        or not Event.valid(event, at)
        or (event.kind == "custom" and Event.restrictedText(event.title))
        or event.kind == "competition"
    then
        return false
    end
    local key = Event.key(event.owner, event.id)
    local record = self:get(key)
    event.actor = actor
    if not record then
        return self:acceptNew(key, event, actor, at, copied)
    end
    local shown = record.current
    if not copied then
        Calendar.settle(record, actor, event)
        if record.current == event then
            return true
        end
    end
    local previous = record.current
    if not self:acceptsEdit(event, previous, actor) then
        return false
    end
    if copied then
        record.base = record.base
            or not record.unconfirmed and { current = previous, authored = record.authored or record.origin }
            or nil
        record.unconfirmed = record.unconfirmed or {}
        record.unconfirmed[actor] = true
    end
    record.current = event
    if actor == event.owner then
        record.authored = event
    end
    if shown.revision ~= event.revision or shown.changed ~= event.changed then
        self:tellChange(key, record, actor)
    end
    self:applyPending(key, at)
    return true
end

-- The version of a member's row that a new one is compared with: a packet
-- from the member ignores what a third member handed over.
local function direct(row, copied)
    if row and row.copied and not copied then
        return row.base
    end
    return row
end

function Calendar:acceptAction(lead, action, actor, at, channel)
    local copied = channel == "COPY"
    local core = self.core
    local members = core.roster and core.roster.members
    if not members or not members[actor] or not members[action.owner] or self:refuses(action, actor) then
        return false
    end
    local key = Event.key(action.owner, action.id)
    local record = self:get(key)
    if not record then
        if not copied then
            self:defer(key, lead, action, actor, at)
        end
        return false
    end
    local event = record.current
    if event.cancelled or action.at < event.created or action.at >= Event.finish(event) then
        return false
    end
    action.actor = actor
    if lead == "L" then
        local accepted, late = self:acceptLoot(record, action, copied)
        if late then
            return early(self, key, lead, action, actor, at, copied)
        elseif accepted and action.slot == "S" then
            -- The choices may be open again.
            self:applyPending(key, at)
        end
        return accepted
    elseif lead == "R" then
        local held = record.responses[actor]
        local previous = direct(held, copied)
        if previous and (action.revision <= previous.revision or action.at < previous.at) then
            return false
        elseif action.status ~= "N" and action.at > event.cutoff then
            return early(self, key, lead, action, actor, at, copied)
        end
        if not held then
            local count = 0
            for _ in pairs(record.responses) do
                count = count + 1
            end
            if count >= Event.maxParticipants then
                return false
            end
        end
        action.copied, action.base = copied or nil, copied and direct(held) or nil
        record.responses[actor] = action
        return true
    end
    local held = record.decisions[action.target]
    -- Only the author of the copied decision replaces it.
    local previous = held
    if held and held.actor == actor then
        previous = direct(held, copied)
    end
    if
        not members[action.target]
        or not self:mayManage(event, actor)
        or not Event.newer(action, previous)
    then
        return false
    end
    if not held then
        local count = 0
        for _ in pairs(record.decisions) do
            count = count + 1
        end
        if count >= Event.maxParticipants then
            return false
        end
    end
    action.copied, action.base = copied or nil, copied and direct(held) or nil
    record.decisions[action.target] = action
    return true
end
