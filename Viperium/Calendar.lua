local _, addon = ...
local Event, Date, Codec = addon.CalendarEvent, addon.CalendarDate, addon.CalendarWire
local Calendar = {}
Calendar.__index = Calendar
addon.Calendar = Calendar

local max = 4294967295

function Calendar.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Calendar)
    self:reset()
    return self
end

function Calendar:reset()
    self.transport, self.guild = nil, nil
    self.pending, self.reply, self.answer = {}, {}, nil
    self.requestAt, self.maintainAt, self.nextRecovery, self.startProbe = 0, 0, 0, nil
end

function Calendar:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.calendar) ~= "table" then
        if not create then
            return nil
        end
        guild.calendar = {}
    end
    return guild.calendar
end

function Calendar:get(key)
    local events = self:data()
    local record = events and events[key]
    if record and self.core:ready() and self.core.roster.members[record.current.owner] then
        return record
    end
end

function Calendar:can(actor, capability)
    local core = self.core
    local policy = core.policy
    return addon.Permissions.can(core.roster, policy.record, actor, capability)
end

function Calendar:canCreate(kind, actor, preview)
    local capability = Event.kinds[kind]
    -- Competitions need a linked competition record.
    if not capability or kind == "competition" then
        return false
    end
    if kind == "raid" then
        if preview then
            return self.core.policy:displayModerates()
        end
        return self:moderates(actor)
    end
    if preview then
        return self.core.policy:displayCan(capability)
    end
    return self:can(actor, capability)
end

-- A high rank or the addon administrator (owner, 2026-12-24).
function Calendar:moderates(actor)
    return addon.Permissions.moderates(self.core.roster, self.core.policy.record, actor)
end

function Calendar:mayManage(event, actor)
    return self:moderates(actor)
        or ((actor == event.owner or actor == event.assistant) and self:can(actor, "manageOwnEvent"))
end

function Calendar:ready()
    return self.transport and self.core:verified()
end

function Calendar:canAct(event, preview)
    local core = self.core
    if preview then
        return self:ready()
            and (
                core.policy:displayModerates()
                or (
                    (core.character == event.owner or core.character == event.assistant)
                    and core.policy:displayCan("manageOwnEvent")
                )
            )
    end
    return self:ready() and self:mayManage(event, core.character)
end

function Calendar:publish(event)
    self.transport:enqueue(Codec.fragments(event))
end

function Calendar:start(now)
    if not self.transport and self.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
    if self.transport and self.guild ~= self.core.guild then
        self.guild = self.core.guild
        -- Also without stored events: a new member has the most to receive.
        self.startProbe = true
        self.requestAt = now + self.platform:probeDelay(next(self:data() or {}))
    end
end

function Calendar:touch()
    local now = self.platform:time()
    if self.transport and now and now >= self.requestAt then
        if self.transport:enqueue({ "H" }) then
            self.requestAt = now + 48 + self.platform.jitter()
        end
    end
end

function Calendar:prune(at)
    local events = self:data()
    for key, record in pairs(events or {}) do
        local current = record.current
        if current.start + current.duration * 60 < at - Event.retention then
            events[key] = nil
        end
    end
    for key, row in pairs(self.pending) do
        if row.expires < at then
            self.pending[key] = nil
        end
    end
    for guid, due in pairs(self.reply) do
        if due < at then
            self.reply[guid] = nil
        end
    end
end

function Calendar:space(owner, at, count)
    self:prune(at)
    local total, own = 0, 0
    for _, record in pairs(self:data() or {}) do
        total = total + 1
        if record.current.owner == owner then
            own = own + 1
        end
    end
    return total + count <= Event.maxEvents and own + count <= Event.maxPerOwner
end

function Calendar:nextID()
    self.serial = self.serial + 1
    return self.platform:nonce(self.core.character .. ":calendar:" .. self.serial)
end

local copy = addon.copy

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
    local event = copy(input)
    event.owner = previous and previous.owner or me
    event.id = previous and previous.id or self:nextID()
    event.series = previous and previous.series or (repeats > 1 and event.id or nil)
    event.created = previous and previous.created or at
    event.kind = previous and previous.kind or input.kind
    event.revision = previous and previous.revision + 1 or 1
    event.changed, event.cancelled = at, false
    if
        not Event.valid(event, at)
        or (not previous and event.start <= at)
        or event.start + event.duration * 60 <= at
    then
        return "calendarInvalid"
    end
    if not self.transport.outbox:canEnqueue(repeats) then
        return "syncQueueFull"
    end
    local dates = Event.occurrences(event.start, event.cutoff, pattern, repeats)
    if not dates then
        return "calendarInvalid"
    end
    local candidates = { event }
    for index = 2, repeats do
        local occurrence = copy(event)
        occurrence.id = self:nextID()
        occurrence.start, occurrence.cutoff = dates[index].start, dates[index].cutoff
        if not Event.valid(occurrence, at) then
            return "calendarInvalid"
        end
        candidates[#candidates + 1] = occurrence
    end
    -- Accept every occurrence locally before publishing any, so a refused
    -- occurrence cannot leave part of a series in the guild.
    local accepted = {}
    for _, candidate in ipairs(candidates) do
        local key = Event.key(candidate.owner, candidate.id)
        local created = (self:data() or {})[key] == nil
        if not self:acceptSnapshot(candidate, me, at) then
            local events = self:data(true)
            for _, previousKey in ipairs(accepted) do
                events[previousKey] = nil
            end
            return "calendarDenied"
        end
        if created then
            accepted[#accepted + 1] = key
        end
    end
    for _, candidate in ipairs(candidates) do
        self:publish(candidate)
    end
    if addon.DebugLog then
        addon.DebugLog.event("calendar_saved")
    end
    return "calendarSaved", Event.key(event.owner, event.id)
end

function Calendar:cancel(record)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or record.current.cancelled
        or not self:canAct(record.current)
        or record.current.start + record.current.duration * 60 <= at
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
        and at < event.start + event.duration * 60
        and self:canAct(event, preview)
end

-- Whether the record belongs to an event deleted from the guild.
function Calendar:refuses(row, actor)
    return self.core.competitions.removals:refuses(
        "E",
        Event.key(row.owner, row.id),
        actor,
        row.cancelled == true
    )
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
            and event.start + event.duration * 60 > at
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

-- Answers that arrive before their event wait for it: at a login everybody
-- answers at once, and the organizer of many events is the slowest.
local waitingRows, waitingOwn, waitingSeconds = 600, 40, 600

function Calendar:defer(key, lead, payload, sender, at)
    local slot = table.concat({ key, lead, sender, payload.target or "" }, "|")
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
        for _, rows in ipairs({ record.responses, record.decisions }) do
            for guid, row in pairs(rows) do
                if row.copied and row.actor == actor then
                    rows[guid] = row.base
                end
            end
        end
    end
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
    local shown = record and record.current
    if record and not copied then
        Calendar.settle(record, actor, event)
        if record.current == event then
            return true
        end
    end
    if not record then
        if actor ~= event.owner then
            if not copied and (self:can(actor, "manageOwnEvent") or self:moderates(actor)) then
                self:defer(key, "D", event, actor, at)
            end
            return false
        end
        if not self:canCreate(event.kind, actor) or not self:space(actor, at, 1) then
            return false
        end
        local events = self:data(true)
        events[key] = {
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
    local previous = record.current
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
    if previous.cancelled == event.cancelled and not Event.newer(event, previous) then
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
    local response = record.responses[self.core.character]
    local known = shown.revision == event.revision and shown.changed == event.changed
    -- The other characters of this account were away: they find it in their box,
    -- unless one of them changed it (see Core:notifyCharacters).
    local account = self.core.guild.members or {}
    for guid in pairs(not (known or account[actor]) and account or {}) do
        local answer = guid ~= self.core.character and record.responses[guid]
        if answer and answer.status ~= "N" then
            self:collectOffline(key, event, guid)
        end
    end
    if response and response.status ~= "N" and actor ~= self.core.character and not known then
        local mode = self:reminderMode()
        if addon.NoticeSession.wasOffline(self.core, event.changed) then
            self:collectOffline(key, event)
        elseif mode ~= "off" then
            self.core:notify(
                "noticeCalendarChanged",
                mode == "center",
                event.title,
                event.id,
                "calendar",
                key,
                event.changed
            )
        end
    end
    return true
end

-- Changes to answered events made while the member was offline are not
-- notifications: they are listed in a box on the calendar page until the
-- member opens the event from the box or dismisses it. The list is private
-- per character and guild, survives a reload and is never sent.
local offlineLimit = 64

function Calendar:offlineStore(create, guid)
    local settings, identity, me = self.core.settings, self.core.identity, guid or self.core.character
    if not settings or not identity or not me then
        return nil
    end
    if type(settings.calendarOffline) ~= "table" then
        if not create then
            return nil
        end
        settings.calendarOffline = {}
    end
    local scopes = settings.calendarOffline[me]
    if type(scopes) ~= "table" then
        if not create then
            return nil
        end
        scopes = {}
        settings.calendarOffline[me] = scopes
    end
    local store = scopes[identity.key]
    if type(store) ~= "table" then
        if not create then
            return nil
        end
        store = {}
        scopes[identity.key] = store
    end
    return store
end

function Calendar:collectOffline(key, event, guid)
    local store = self:offlineStore(true, guid)
    if not store then
        return
    end
    if store[key] then
        store[key] = math.max(store[key], event.changed)
        return
    end
    local count = 0
    for _ in pairs(store) do
        count = count + 1
    end
    if count < offlineLimit then
        store[key] = event.changed
    end
end

--- Offline changes still to show, sorted by start. Entries whose event is
--- no longer stored are dropped.
function Calendar:offlineChanges()
    local store = self:offlineStore(false)
    local rows = {}
    for key, changed in pairs(store or {}) do
        local record = self:get(key)
        if record then
            rows[#rows + 1] = { key = key, event = record.current, changed = changed }
        elseif self.core:ready() then
            store[key] = nil
        end
    end
    table.sort(rows, function(a, b)
        return a.event.start < b.event.start or (a.event.start == b.event.start and a.key < b.key)
    end)
    return rows
end

--- Remove one entry (opened from the box) or, without a key, the whole box.
function Calendar:dismissOffline(key)
    local store = self:offlineStore(false)
    if not store then
        return
    end
    if key then
        store[key] = nil
    else
        for entry in pairs(store) do
            store[entry] = nil
        end
    end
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
    if event.cancelled or action.at < event.created or action.at >= event.start + event.duration * 60 then
        return false
    end
    action.actor = actor
    if lead == "R" then
        local held = record.responses[actor]
        local previous = direct(held, copied)
        if
            (action.status ~= "N" and action.at > event.cutoff)
            or (previous and (action.revision <= previous.revision or action.at < previous.at))
        then
            return false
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

function Calendar:respond(record, status, role)
    if not self:ready() or not record then
        return "unavailable"
    end
    local at, event, me = self.platform:serverTime(), record.current, self.core.character
    local previous = record.responses[me]
    -- A member who stays signed up keeps the original signup time, so a role
    -- change or a switch between confirmed and reserve does not move them
    -- behind later signups. After the
    -- signup deadline only a role change or a withdrawal remains possible.
    -- Confirming (or taking a reserve place) after an uncertain answer starts
    -- the queue at the confirmation, so members who confirm at once come first
    -- (owner, 2026-12-21).
    local since = at
    if
        at
        and status ~= "N"
        and previous
        and previous.status ~= "N"
        and not (previous.status == "U" and (status == "C" or status == "R"))
    then
        since = previous.at
    end
    if
        not at
        or event.cancelled
        or at >= event.start + event.duration * 60
        or (status ~= "N" and (since > event.cutoff or (at > event.cutoff and previous.status ~= status)))
    then
        return "calendarClosed"
    end
    if status ~= "N" and not Event.eligible(event, self.core.roster.members[me].level) then
        return "calendarLevelDenied"
    end
    if previous and previous.status == status and previous.role == role then
        return "calendarResponseSaved"
    end
    local nextRevision = previous and previous.revision + 1 or 1
    if nextRevision > max then
        return "calendarLimit"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local draft = { revision = nextRevision, status = status, role = role, at = since }
    local message = Codec.action("R", event, draft)
    local lead, action = Codec.decodeAction(message, at)
    if lead and self:acceptAction(lead, action, me, at) then
        self.transport:enqueue({ message })
        if addon.DebugLog then
            addon.DebugLog.event("calendar_signup")
        end
        return "calendarResponseSaved"
    end
    return "calendarDenied"
end

function Calendar:decide(record, target, choice)
    local at = self.platform:serverTime()
    local event = record and record.current
    local response = record and record.responses[target]
    if
        not at
        or not event
        or not self:canAct(event)
        or not response
        or (response.status ~= "C" and response.status ~= "R")
    then
        return "calendarDenied"
    end
    local previous = record.decisions[target]
    local nextRevision = previous and previous.revision + 1 or 1
    if nextRevision > max then
        return "calendarLimit"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local message = Codec.action("P", event, {
        revision = nextRevision,
        at = at,
        target = target,
        choice = choice,
        response = response.revision,
    })
    local lead, action = Codec.decodeAction(message, at)
    if lead and self:acceptAction(lead, action, self.core.character, at) then
        self.transport:enqueue({ message })
        if addon.DebugLog then
            addon.DebugLog.event("calendar_lineup")
        end
        return "calendarLineupSaved"
    end
    return "calendarDenied"
end

function Calendar:lineup(record, at)
    return Event.lineup(
        record.current,
        record.responses,
        record.decisions,
        self.core.roster.members,
        at or self.platform:serverTime()
    )
end

function Calendar:list(first, last)
    local rows = {}
    if self:ready() then
        for key, record in pairs(self:data() or {}) do
            local event = record.current
            if self.core.roster.members[event.owner] and event.start >= first and event.start < last then
                rows[#rows + 1] = { key = key, record = record }
            end
        end
        table.sort(rows, function(a, b)
            local aDate, bDate = a.record.current.start, b.record.current.start
            return aDate < bDate or (aDate == bDate and a.key < b.key)
        end)
    end
    return rows
end

-- What this character wrote about the events, in the order in which it is
-- told: the events first, then its answers and its choices of the lineup.
function Calendar:statement(at)
    local me, rows = self.core.character, {}
    local events = self:list(math.max(0, at - Event.retention), at + Event.horizon)
    for _, row in ipairs(events) do
        local record = row.record
        local authored = record.authored or record.origin
        if authored.actor == me then
            rows[#rows + 1] = { event = authored }
        end
        if record.current ~= authored and record.current.actor == me then
            rows[#rows + 1] = { event = record.current }
        end
    end
    for _, row in ipairs(events) do
        local record = row.record
        if not record.current.cancelled then
            local event, response = record.current, record.responses[me]
            if response then
                rows[#rows + 1] = { event = event, lead = "R", action = response }
            end
            for _, decision in pairs(record.decisions) do
                if decision.actor == me then
                    rows[#rows + 1] = { event = event, lead = "P", action = decision }
                end
            end
        end
    end
    return rows
end

--- The packets of a row of the statement, written when its turn comes.
function Calendar.packets(row)
    if row.lead then
        return { Codec.action(row.lead, row.event, row.action) }
    end
    return Codec.fragments(row.event)
end

-- An answer goes on every three seconds with a few packets more than the queue
-- sends meanwhile: writing the ones of many events at once would stop the game.
local answerPause, answerPackets = 3, 8

--- Answers who has just come back, or opened the page, at the server time
--- `since`. Returns false when it must be called again later: see ReplyTurns.
--- Members who wait together are answered once, on the channel of the guild.
function Calendar:recover(recipient, now, at, since)
    since = since or at
    local transport, answer = self.transport, self.answer
    local function finished()
        return answer
            and answer.sent == #answer.rows
            and since <= answer.since
            and (answer.recipient or recipient) == recipient
    end
    if finished() then
        return
    end
    -- What does not fit in the queue goes on once it is nearly empty again.
    if now < (self.nextRecovery or 0) or #transport.queue > 12 then
        return false
    end
    local waiting = transport.turns.waiting
    if
        not answer
        or answer.sent == #answer.rows
        or (answer.recipient and waiting[answer.recipient] ~= answer.since)
    then
        if (self.reply[recipient] or 0) >= at then
            return false
        end
        answer = { recipient = recipient, since = since, rows = self:statement(at), sent = 0 }
        for guid in pairs(waiting) do
            if guid ~= recipient then
                answer.recipient, answer.since = nil, at
                break
            end
        end
        self.answer, self.reply[recipient] = answer, at + 25
        if addon.DebugLog and #answer.rows > 0 then
            addon.DebugLog.event("calendar_recovered")
        end
    end
    self.nextRecovery = now + answerPause
    local count = 0
    while answer.sent < #answer.rows and count < answerPackets do
        local packets = Calendar.packets(answer.rows[answer.sent + 1])
        if not transport:enqueue(packets, answer.recipient, false) then
            break
        end
        answer.sent, count = answer.sent + 1, count + #packets
    end
    if not finished() then
        return false
    end
end

function Calendar:invite(record, guid)
    local at = self.platform:serverTime()
    local event = record and record.current
    if
        not at
        or not event
        or event.cancelled
        or at >= event.start + event.duration * 60
        or not self:canAct(event)
        or self.platform:inCombat()
        or guid == self.core.character
    then
        return "calendarInviteUnavailable"
    end
    local member = self.core.roster.members[guid]
    if not member or not member.target or member.presence ~= "memberStatusOnline" then
        return "calendarInviteMember"
    end
    local seated
    for _, row in ipairs(self:lineup(record)) do
        if row.guid == guid and row.status == "C" then
            seated = true
            break
        end
    end
    if not seated then
        return "calendarInviteUnavailable"
    end
    if self.platform:inOwnGroup(guid) then
        return "groupsAlreadyInGroup"
    end
    local requested, failure = self.platform:inviteToParty(member.target, event.capacity)
    if requested then
        return "calendarInviteRequested"
    end
    return failure or "calendarInviteUnavailable"
end

local reminderWindows = {
    { seconds = 900, key = "noticeCalendar15" },
    { seconds = 3600, key = "noticeCalendar60" },
    { seconds = 86400, key = "noticeCalendarDay" },
}
local Notice = addon.Notifications

function Calendar:reminderMode()
    local preferences = self.core.settings.calendarReminderMode
    local mode = type(preferences) == "table" and preferences[self.core.character]
    return mode == "center" and mode or mode == "off" and mode or "popup"
end

function Calendar:cycleReminders()
    if not self:ready() then
        return
    end
    local settings = self.core.settings
    if type(settings.calendarReminderMode) ~= "table" then
        settings.calendarReminderMode = {}
    end
    settings.calendarReminderMode[self.core.character] = ({ popup = "center", center = "off", off = "popup" })[self:reminderMode()]
end

function Calendar:remind(at)
    local mode = self:reminderMode()
    if mode == "off" then
        return
    end
    local settings, me = self.core.settings, self.core.character
    local records = settings.calendarReminders
    if type(records) ~= "table" then
        records = {}
        settings.calendarReminders = records
    end
    local own = records[me]
    if type(own) ~= "table" then
        own = {}
        records[me] = own
    end
    for key, value in pairs(own) do
        if value.start < at - Event.retention then
            own[key] = nil
        end
    end
    local first = math.max(0, at - Event.maxDuration * 60 - Notice.boundaryGrace)
    for _, row in ipairs(self:list(first, at + Date.day + 1)) do
        local record = row.record
        local event, response = record.current, record.responses[me]
        if
            response
            and response.status ~= "N"
            and response.at <= event.cutoff
            and not event.cancelled
            and Event.eligible(event, self.core.roster.members[me].level)
        then
            local left = event.start - at
            local key = self.core.identity.key .. ":" .. row.key
            local previous = own[key]
            if left <= 0 then
                Notice.eventBoundary(self.core, "calendar", row.key, event, response.at, at, mode == "center")
            else
                for _, window in ipairs(reminderWindows) do
                    if left <= window.seconds then
                        if
                            not previous
                            or previous.start ~= event.start
                            or window.seconds < previous.seconds
                        then
                            own[key] = { start = event.start, seconds = window.seconds }
                            self.core:notify(
                                window.key,
                                mode == "center",
                                event.title,
                                event.id .. ":" .. event.start,
                                "calendar",
                                row.key
                            )
                        end
                        break
                    end
                end
            end
        end
    end
end

local seatSettle = 60

-- Derive seat changes locally from the lineup each client already computes.
-- Gaining a seat or going back to the waiting list notifies the member.
function Calendar:watchSeats(at)
    local me, mode = self.core.character, self:reminderMode()
    for _, row in ipairs(self:list(at, at + Event.horizon + 1)) do
        local record = row.record
        local event, response = record.current, record.responses[me]
        local status
        if response and not event.cancelled then
            for _, entry in ipairs(self:lineup(record, at)) do
                if entry.guid == me then
                    status = entry.status
                    break
                end
            end
        end
        if type(record.seats) ~= "table" then
            record.seats = {}
        end
        local previous = record.seats[me]
        previous = type(previous) == "table" and previous or nil
        if not status then
            record.seats[me] = nil
        else
            -- A new own revision needs time to meet earlier signups from other
            -- clients, so its first lineups only set the baseline.
            local revision, settle = response.revision, previous and previous.settle
            if not previous or previous.revision ~= revision then
                settle = at + seatSettle
            end
            record.seats[me] = { status = status, revision = revision, settle = settle }
            local key = status == "C" and "noticeCalendarSeated"
                or status == "W" and previous and previous.status == "C" and "noticeCalendarUnseated"
            if
                key
                and previous
                and previous.status ~= status
                and previous.revision == revision
                and not (previous.settle and at < previous.settle)
                and mode ~= "off"
            then
                self.core:notify(
                    key,
                    mode == "center",
                    event.title,
                    ("%s:%d:%s:%d"):format(event.id, event.start, status, revision),
                    "calendar",
                    row.key,
                    at
                )
            end
        end
    end
end

function Calendar:tick(now, canSend)
    if not self.transport then
        return false
    end
    if now >= self.maintainAt then
        self.maintainAt = now + 10
        local at = self.platform:serverTime()
        if at and next(self:data() or {}) and self:ready() then
            self:prune(at)
            self:remind(at)
            self:watchSeats(at)
        end
    end
    if self.requestAt <= now and self.startProbe then
        self.startProbe = nil
        self:touch()
    end
    return self.transport:tick(now, canSend)
end
