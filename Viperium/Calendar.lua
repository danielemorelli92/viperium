local _, addon = ...
-- The events of the guild: where they are kept, who may do what with them and
-- what this character tells who logs in. The other files of the service add
-- the changes (CalendarEdits), the answers (CalendarSignups), what comes from
-- the guild (CalendarArrivals) and what the player is told (CalendarNotices).
local Event, Codec = addon.CalendarEvent, addon.CalendarWire
local Calendar = {}
Calendar.__index = Calendar
addon.Calendar = Calendar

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
        if Event.finish(current) < at - Event.retention then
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
-- told: the events first, then its answers, its choices of the lineup and what
-- it reserved.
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
            for _, said in ipairs(addon.RaidReserves.written(record, me)) do
                rows[#rows + 1] = { event = event, lead = "L", action = said }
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
        -- Also what was deleted: who opens the calendar may still have it.
        self.core.competitions.removals:recover(answer.recipient, now)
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
            self:remindReserves(at)
        end
    end
    if self.requestAt <= now and self.startProbe then
        self.startProbe = nil
        self:touch()
    end
    return self.transport:tick(now, canSend)
end
