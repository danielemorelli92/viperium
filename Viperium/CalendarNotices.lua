local _, addon = ...
-- What the calendar tells the player: the changes made while he was away, the
-- reminders before an event and the seats won or lost.
local Event, Date, Notice = addon.CalendarEvent, addon.CalendarDate, addon.Notifications
local Calendar = addon.Calendar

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

--- Tells the characters of this account that `actor` changed an event they
--- answered to.
function Calendar:tellChange(key, record, actor)
    local event, me = record.current, self.core.character
    -- The other characters were away: they find it in their box, unless one of
    -- them changed it (see Core:notifyCharacters).
    local account = self.core.guild.members or {}
    for guid in pairs(account[actor] and {} or account) do
        local answer = guid ~= me and record.responses[guid]
        if answer and answer.status ~= "N" then
            self:collectOffline(key, event, guid)
        end
    end
    local response = record.responses[me]
    if not response or response.status == "N" or actor == me then
        return
    end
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

local reminderWindows = {
    { seconds = 900, key = "noticeCalendar15" },
    { seconds = 3600, key = "noticeCalendar60" },
    { seconds = 86400, key = "noticeCalendarDay" },
}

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
