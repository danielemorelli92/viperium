local _, addon = ...
-- The form of an event, new or changed: kind, dungeon or raid, when, and the
-- seats of each role; name, place, repetition and the rest under "Altre
-- opzioni". What the choice of a dungeon writes is in CalendarPlan, where each
-- part stands in CalendarFormLayout.
local L = addon.L
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local Catalog, Picker, Plan = addon.NameCatalog, addon.NamePicker, addon.CalendarPlan
local Theme, Widgets = addon.Theme, addon.Widgets
local colors, sizes = Theme.colors, Theme.sizes
local Form = {}
Form.__index = Form
addon.CalendarForm = Form

local quotaFields = { T = "tanks", H = "healers", D = "damage" }
local roleChips = { T = "sky", H = "green", D = "red" }
local maximumRepeats = 8
-- The days with a button of their own, from today; the last button opens the month.
local nearDays = 4

-- A caption and the input right under it; the input is created first after
-- its caption so the pair stays together.
local function field(parent, label, limit)
    local caption = Theme.caption(parent, label)
    local input = Theme.input(parent, 120, limit)
    input.caption = caption
    return input
end

function Form.new(view)
    local frame = CreateFrame("Frame", nil, view.pane)
    frame:SetAllPoints()
    local self = setmetatable({ frame = frame, view = view, counts = {} }, Form)
    self.zonePicker = Picker.new(frame)
    self.dates = addon.DatePicker.new(frame, view.core.platform)
    self.back = Theme.pageBack(frame, L.calendarBack, function()
        view:returnFromForm()
    end, 34)
    self.back:SetPoint("TOPLEFT")
    local main, content = Theme.scrollPanel(frame, L.calendarNew)
    self.main, self.content = main, content
    main:SetPoint("TOPLEFT", 0, -34)
    main:SetPoint("BOTTOMLEFT", 0, 22)
    local captions = {}
    for index, kind in ipairs(Event.kindOrder) do
        captions[index] = L.calendarKinds[kind]
    end
    self.kindCaption = Theme.caption(content, L.calendarActivity)
    self.kind = Theme.choices(content, captions, function(index)
        if not self.record then
            self:chooseKind(Event.kindOrder[index])
            self:refresh()
        end
    end)
    self:buildPlaces(content)
    self.loot = addon.RaidReserves.fields(content, view.core.platform, function(raid)
        self:choosePlace(raid)
        self:refresh()
    end, function(count)
        self.raidCount = count
        self:refresh()
    end)
    Theme.setText(self.loot.raidCaption, L.calendarWhich.raid)
    self:buildStart(content)
    self.fields = {
        title = field(content, L.calendarTitle, 70),
        duration = field(content, L.calendarDurationForm, 3),
        location = field(content, L.calendarLocation, 70),
        description = field(content, L.calendarNote, 240),
        assistant = field(content, L.calendarAssistant, 72),
    }
    self.fields.duration:SetNumeric(true)
    -- For the joystick (Letters.lua).
    self.fields.duration.step = 15
    self.fields.description.notes = L.letters.eventNotes
    self.zoneButton = Theme.actionButton(content, "secondary", L.pickerZone, 110, function()
        local platform = self.view.core.platform
        local maps = platform.api.C_Map
        local current = maps and platform:read(maps.GetBestMapForUnit, "player")
        local rows, issue = Catalog.zones(platform, current)
        self.zonePicker:open(L.pickerZone, function(query)
            return rows and Catalog.results(rows, query), issue
        end, function(row)
            self.fields.location:SetText(row.name)
        end)
    end, 30)
    self.fold = Widgets.fold(content)
    self.fold.title:SetText(L.calendarMore)
    self.fold.onClick = function()
        self.more = not self.more
        self:refresh()
    end
    self.moreNote = Theme.text(content, "meta", colors.muted)
    self.moreNote:SetWordWrap(true)
    self:buildRepeats(content)
    self:buildCutoff(content)
    self:buildSeats(frame)
    return self
end

-- The dungeons at hand and the list of all.
function Form:buildPlaces(content)
    self.whichCaption = Theme.caption(content, L.calendarWhich.dungeon)
    local captions = {}
    for index = 1, Plan.shown do
        captions[index] = ""
    end
    captions[Plan.shown + 1] = L.calendarAllDungeons
    self.which = Theme.choices(content, captions, function(index)
        if index > Plan.shown then
            self:pickPlace()
        elseif self.offered[index] then
            self:choosePlace(self.offered[index])
            self:refresh()
        end
    end)
end

-- Every dungeon, to choose one that is not at hand.
function Form:pickPlace()
    local platform, rows = self.view.core.platform, {}
    for index, entry in ipairs(addon.DungeonCatalogue.journal()) do
        if not entry.raid then
            rows[#rows + 1] = {
                id = index,
                key = entry.key,
                name = addon.DungeonCatalogue.name(platform, entry.key),
                original = entry.name,
                detail = addon.DungeonPickerView.levels(entry),
            }
        end
    end
    self.zonePicker:open(L.calendarAllDungeons, function(query)
        return Catalog.results(rows, query)
    end, function(row)
        self:choosePlace(row.key)
        self:refresh()
    end)
end

-- The days at hand, the hour and the month for any other day.
function Form:buildStart(content)
    self.dayCaption = Theme.caption(content, L.calendarDay)
    local captions = {}
    for index = 1, nearDays do
        captions[index] = ""
    end
    captions[nearDays + 1] = L.calendarOtherDay
    self.day = Theme.choices(content, captions, function(index)
        if index > nearDays then
            self.dates:open(self.start)
        elseif self.today then
            self.start:pick(self.today + (index - 1) * Date.day)
        end
    end, true, 30)
    self.hourCaption = Theme.caption(content, L.dateHour)
    self.start = self.dates:clock(content)
    self.start.changed = function()
        self:refresh()
    end
end

function Form:buildRepeats(content)
    self.repeatCaption = Theme.caption(content, L.calendarPattern)
    local patterns = { L.calendarPatternNever }
    for index, pattern in ipairs(Event.patterns) do
        patterns[index + 1] = L.calendarPatterns[pattern]
    end
    self.pattern = Theme.choices(content, patterns, function(index)
        self.patternIndex = index > 1 and index - 1 or nil
        self:refresh()
    end, true)
    self.countCaption = Theme.caption(content, L.calendarRepeats)
    self.repeatStepper = Theme.stepper(content, function(delta)
        self.repeatCount = math.max(2, math.min(maximumRepeats, self.repeatCount + delta))
        self:refresh()
    end)
    self.previewCaption = Theme.caption(content, L.calendarPreviewCaption)
    self.previewChips = {}
    for index = 1, maximumRepeats do
        self.previewChips[index] = Theme.chip(content, "grey", "")
    end
    self.preview = Theme.text(content, "meta", colors.danger)
end

function Form:buildCutoff(content)
    self.cutoffCaption = Theme.caption(content, L.calendarCutoffCaption)
    self.cutoffToggle = Theme.choices(
        content,
        { L.calendarCutoffAtStart, L.calendarCutoffCustom },
        function(index)
            local start = self.start:value()
            local custom = index == 2
            if custom and not self.customCutoff and start then
                self.cutoff:set(start)
            end
            self.customCutoff = custom
            self:refresh()
        end,
        true
    )
    self.cutoff = self.dates:field(content, 0, 0, true, true)
end

-- Writes what a choice brings where there is still what the choice before
-- brought, or nothing: what the player wrote stays.
function Form:write(values)
    local before, counts = self.written, self.counts
    local function shown(value)
        return value == 0 and "" or tostring(value)
    end
    for key, value in pairs(values) do
        local input = self.fields[key]
        if input then
            local text = addon.trim(input:GetText() or "")
            if text == shown(before[key]) or text == "" and key ~= "minimum" then
                input:SetText(shown(value))
            end
        elseif counts[key] == before[key] then
            counts[key] = value
        end
    end
    if counts.capacity < Event.reserved(counts) then
        counts.capacity = Event.stepCapacity(self.kindChoice, counts.capacity, 1, Event.reserved(counts))
    end
    self.written = values
end

--- Another kind of event: no place is chosen yet, and the seats are its own
--- also where the player wrote others.
function Form:chooseKind(kind)
    if kind ~= self.kindChoice then
        self.kindChoice, self.place = kind, nil
        for key in pairs(self.counts) do
            self.counts[key] = self.written[key]
        end
        self:write(Plan.blank(kind))
    end
end

--- The dungeon or the raid of the event, with all that it brings.
function Form:choosePlace(key)
    self.place = key
    self:offer(key)
    self:write(Plan.fill(self.view.core, key, self.record))
end

--- The evening of a roster: its name, its seats and its hour. `plan.roster` is told to
--- the guild once the event is there.
function Form:takeRoster(plan)
    self.rosterID = plan.roster
    if not plan.seats then
        return
    end
    local seats = plan.seats
    local total = seats.T + seats.H + seats.D
    local values = {
        title = plan.title,
        capacity = total,
        tanks = seats.T,
        healers = seats.H,
        damage = seats.D,
    }
    self.fields.title:SetText(plan.title)
    for _, key in ipairs({ "capacity", "tanks", "healers", "damage" }) do
        self.counts[key] = values[key]
    end
    if self.kindChoice == "raid" then
        -- A raid has few sizes: the smallest one where they all fit.
        self.counts.capacity = Event.raidSizes[#Event.raidSizes]
        for index = #Event.raidSizes, 1, -1 do
            if Event.raidSizes[index] >= total then
                self.counts.capacity = Event.raidSizes[index]
            end
        end
    end
    for key in pairs(values) do
        self.written[key] = self.counts[key] or values[key]
    end
    if plan.start then
        self.start:set(plan.start)
    end
end

-- A dungeon chosen from the list takes the place of the last one at hand.
function Form:offer(key)
    for _, other in ipairs(self.places) do
        if other == key then
            return
        end
    end
    if Plan.kindOf(key) == "dungeon" then
        self.places[math.min(#self.places + 1, Plan.shown)] = key
    end
end

function Form:buildSeats(frame)
    local seats, content = Theme.scrollPanel(frame, L.calendarSeats)
    self.seats, self.seatContent = seats, content
    seats:SetPoint("TOPRIGHT", 0, -34)
    seats:SetPoint("BOTTOMRIGHT", 0, 22)
    seats.scroll:SetPoint("BOTTOMRIGHT", -20, 44)
    self.main:SetPoint("RIGHT", seats, "LEFT", -sizes.gap, 0)
    self.roleRows = {}
    for _, role in ipairs(Event.roles) do
        local row = { chip = Theme.chip(content, roleChips[role], L.calendarRoles[role]) }
        row.stepper = Theme.stepper(content, function(delta)
            local key = quotaFields[role]
            self.counts[key] = math.max(0, math.min(self.counts.capacity, self.counts[key] + delta))
            self:refresh()
        end)
        row.rule = Theme.rectangle(content, colors.divider, "BORDER")
        row.rule:SetHeight(1)
        self.roleRows[role] = row
    end
    self.capacityCaption = Theme.text(content, "body", colors.muted)
    self.capacityCaption:SetText(L.calendarCapacity)
    self.capacity = Theme.stepper(content, function(delta)
        local counts = self.counts
        counts.capacity = Event.stepCapacity(self.kindChoice, counts.capacity, delta, Event.reserved(counts))
        self:refresh()
    end)
    self.fields.minimum = field(content, L.calendarMinimum, 3)
    self.fields.maximum = field(content, L.calendarMaximum, 3)
    self.fields.minimum:SetNumeric(true)
    self.fields.maximum:SetNumeric(true)
    self.discard = Theme.actionButton(seats.body, "secondary", L.calendarDiscard, 100, function()
        self.view:returnFromForm()
    end, 34)
    self.saveButton = Theme.actionButton(seats.body, "primary", L.calendarSave, 150, function()
        self:save()
    end, 34)
end

--- The pattern caption; a monthly series names its weekday rule.
function Form.patternLabel(pattern, start)
    if pattern == "monthly" and start then
        local weekday, ordinal = Date.weekdayOrdinal(Date.toRome(start))
        local ordinals = weekday == 7 and L.calendarOrdinalsSunday or L.calendarOrdinals
        return L.calendarPatternMonthly:format(ordinals[ordinal], L.calendarWeekdayNames[weekday])
    end
    return L.calendarPatterns[pattern]
end

-- The place of the event being changed, what its choice would have written, and
-- whether the other options start open: one of them is not the usual one.
function Form:openPlace(record, raid)
    local core, kind = self.view.core, self.kindChoice
    local member = core.roster.members[core.character]
    self.places = Plan.shortcuts(core, member and member.level or 60)
    self.place, self.more = nil, false
    if not record then
        return
    end
    local event = record.current
    self.more = self.customCutoff or event.assistant ~= nil
    if not Plan.hasPlace(kind) then
        return
    end
    self.place = raid or kind == "dungeon" and Plan.named(core.platform, kind, event.title) or nil
    if not self.place then
        self.more = true
        return
    end
    self:offer(self.place)
    self.written = Plan.fill(core, self.place, record)
    local title, location = Plan.usual(core.platform, self.place, event)
    self.written.title = title and event.title or self.written.title
    self.written.location = location and event.location or self.written.location
    self.more = self.more or not (title and location)
end

--- The occurrences a new series would create, or nil when out of range.
function Form.previewDates(start, cutoff, pattern, count, at)
    local rows = start and cutoff and Event.occurrences(start, cutoff, pattern, count)
    if not rows or (at and rows[#rows].start > at + Event.horizon) then
        return nil
    end
    return rows
end

function Form:open(record, at, day)
    self.record = record
    self.patternIndex, self.repeatCount, self.rosterID = nil, 4, nil
    self.expected = record and record.current
    Theme.setText(self.saveButton, record and L.calendarSaveChanges or L.calendarSave)
    Theme.setText(self.main.title, record and L.calendarEdit or L.calendarNew)
    Theme.setTrail(self.back, record and L.calendarEdit or L.calendarNew)
    self.kinds = {}
    local service = self.view.service
    for _, kind in ipairs(Event.kindOrder) do
        if service:canCreate(kind, service.core.character, true) then
            self.kinds[#self.kinds + 1] = kind
        end
    end
    local core = self.view.core
    local kind = record and record.current.kind or self.kinds[1]
    local defaults = Plan.blank(kind)
    defaults.start, defaults.cutoff = Plan.start(core, at, day), ""
    defaults.description, defaults.maximum, defaults.assistant = "", 0, ""
    if record then
        local current = record.current
        for key in pairs(defaults) do
            defaults[key] = current[key]
        end
        local assistant = current.assistant and service.core.roster.members[current.assistant]
        defaults.assistant = assistant and assistant.target or ""
    end
    self.start:set(defaults.start)
    self.customCutoff = type(defaults.cutoff) == "number" and defaults.cutoff ~= defaults.start
    self.cutoff:set(self.customCutoff and defaults.cutoff or defaults.start)
    for _, key in ipairs({ "capacity", "tanks", "healers", "damage" }) do
        self.counts[key] = defaults[key]
    end
    for key, input in pairs(self.fields) do
        local value = defaults[key]
        input:SetText((value == 0 and (key == "minimum" or key == "maximum")) and "" or tostring(value or ""))
    end
    local rules = record and addon.RaidReserves.rules(record, at)
    self.raidCount = rules and rules.set and rules.count or nil
    self.kindChoice, self.written = kind, Plan.blank(kind)
    self:openPlace(record, rules and rules.raid)
    self.raidBefore, self.countBefore = self.place, self.raidCount
    self.main.scroll:SetVerticalScroll(0)
    self.seats.scroll:SetVerticalScroll(0)
    self:refresh()
end

function Form:refresh()
    local kind = self.kindChoice
    for index, candidate in ipairs(Event.kindOrder) do
        local allowed = false
        if self.record then
            allowed = candidate == kind
        else
            for _, permitted in ipairs(self.kinds or {}) do
                allowed = allowed or permitted == candidate
            end
        end
        self.kind.buttons[index]:SetShown(allowed)
        if candidate == kind then
            Theme.selectChoice(self.kind, index)
        end
    end
    if not kind then
        Theme.selectChoice(self.kind, nil)
    end
    self.loot:show(kind == "raid")
    local raid = kind == "raid" and self.place or nil
    self.loot:set(raid, raid and (self.raidCount or addon.RaidReserves.advised(raid)) or 0)
    self.whichCaption:SetShown(kind == "dungeon")
    self.which:SetShown(kind == "dungeon")
    self:refreshDays()
    Theme.allow(self.saveButton, kind ~= nil, L.why.eventKind)
    self.cutoff.frame:SetShown(self.customCutoff == true)
    Theme.selectChoice(self.cutoffToggle, self.customCutoff and 2 or 1)
    Theme.selectChoice(self.pattern, self.patternIndex and self.patternIndex + 1 or 1)
    local monthly = Form.patternLabel("monthly", self.start:value())
    Theme.setText(self.pattern.buttons[#self.pattern.buttons], L.calendarPatterns.monthly)
    Theme.setText(
        self.previewCaption,
        self.patternIndex == #Event.patterns and L.calendarPreviewCaption .. " · " .. monthly
            or L.calendarPreviewCaption
    )
    for _, role in ipairs(Event.roles) do
        local key = quotaFields[role]
        Theme.setStepper(self.roleRows[role].stepper, self.counts[key], 0, self.counts.capacity)
    end
    -- The buttons stop where a press changes nothing: a raid has few sizes.
    local capacity, reserved = self.counts.capacity, Event.reserved(self.counts)
    Theme.setStepper(
        self.capacity,
        capacity,
        Event.stepCapacity(kind, capacity, -1, reserved),
        Event.stepCapacity(kind, capacity, 1, reserved)
    )
    Theme.setStepper(self.repeatStepper, self.repeatCount, 2, maximumRepeats)
    self:refreshPreview()
    self:layout()
end

--- Shows at most `count` dungeons; the chosen one is always among them, in place
--- of the last.
function Form:showPlaces(count)
    local platform, chosen, last = self.view.core.platform, nil, math.min(count, #self.places)
    self.offered = {}
    for index = 1, last do
        self.offered[index] = self.places[index]
        chosen = self.place == self.places[index] and index or chosen
    end
    if self.place and not chosen and last > 0 then
        self.offered[last], chosen = self.place, last
    end
    for index = 1, Plan.shown do
        local key, control = self.offered[index], self.which.buttons[index]
        control:SetShown(key ~= nil)
        if key then
            local entry = Plan.entry(key)
            local name = Widgets.display(addon.DungeonCatalogue.name(platform, key))
            Theme.setText(control, L.calendarPlace:format(name, entry.low, entry.high))
        end
    end
    Theme.selectChoice(self.which, chosen)
end

-- Today, tomorrow, the two days after by name and, on the last button, the day
-- chosen when it is another one.
function Form:refreshDays()
    local at = self.view.core.platform:serverTime()
    if not at or not self.start.civilDay then
        return
    end
    self.today = Date.midnight(Date.toRome(at))
    local away, buttons = (self.start.civilDay - self.today) / Date.day, self.day.buttons
    local near = away >= 0 and away < nearDays
    for index = 1, nearDays do
        local civil = self.today + (index - 1) * Date.day
        local _, _, day, _, _, weekday = Date.parts(civil)
        local words = L.calendarAway[index - 1]
        words = words and addon.CalendarWords.sentence(words) or L.calendarWeekdays[weekday] .. " " .. day
        Theme.setText(buttons[index], words)
    end
    local other = addon.CalendarWords.sentence(addon.CalendarWords.shortDate(self.start.civilDay, at))
    Theme.setText(buttons[nearDays + 1], near and L.calendarOtherDay or other)
    Theme.selectChoice(self.day, near and away + 1 or nearDays + 1)
end

function Form:cutoffValue(start)
    if self.customCutoff then
        return self.cutoff:value()
    end
    return start
end

function Form:refreshPreview()
    local shown = self.record == nil and self.patternIndex ~= nil
    local rows
    if shown then
        local start = self.start:value()
        local at = self.view.core.platform:serverTime()
        rows = Form.previewDates(
            start,
            start and self:cutoffValue(start),
            Event.patterns[self.patternIndex],
            self.repeatCount,
            at
        )
        for index, chip in ipairs(self.previewChips) do
            local row = rows and rows[index]
            chip:SetShown(row ~= nil)
            if row then
                Theme.setChip(
                    chip,
                    "grey",
                    addon.CalendarWords.shortDate(Date.midnight(Date.toRome(row.start)), at)
                )
            end
        end
    else
        for _, chip in ipairs(self.previewChips) do
            chip:Hide()
        end
    end
    self.preview:SetShown(shown and rows == nil)
    Theme.setText(self.preview, L.calendarPreviewInvalid)
end

-- The raid and the count leave after the event, for every date of a series.
-- Returns why they did not, nil when all is well.
function Form:saveLoot(occurrences)
    if self.kindChoice ~= "raid" or not self.place then
        return nil
    elseif self.place == self.raidBefore and self.raidCount == self.countBefore then
        return nil
    end
    local service, problem = self.view.service, nil
    local rules = { raid = self.place, count = self.raidCount or "none" }
    for _, occurrence in ipairs(self.record and { self.record.current } or occurrences or {}) do
        local record = service:get(Event.key(occurrence.owner, occurrence.id))
        local status = service:setReserveRules(record, rules)
        problem = status ~= "reservesSaved" and status or problem
    end
    return problem
end

-- A new raid belongs to a roster: the one it was made for, or the one chosen now when
-- more than one does that raid.
function Form:tellRoster(occurrences)
    if self.record then
        return
    end
    local view, keys = self.view, {}
    for index, occurrence in ipairs(occurrences) do
        keys[index] = Event.key(occurrence.owner, occurrence.id)
    end
    view.rosterPicker = view.rosterPicker or Picker.new(view.pane)
    addon.RosterPage.assign(
        view.core,
        view.rosterPicker,
        keys,
        self.kindChoice == "raid" and self.place or nil,
        self.rosterID
    )
end

function Form:save()
    local service = self.view.service
    if not service:ready() then
        self.view:result("unavailable")
        return
    end
    local fields = {}
    for key, input in pairs(self.fields) do
        fields[key] = addon.trim(input:GetText() or "")
    end
    if fields.title == "" and Plan.hasPlace(self.kindChoice) then
        self.view:result(self.kindChoice == "raid" and "calendarPickRaid" or "calendarPickDungeon")
        return
    end
    local start = self.start:value()
    local cutoff = start and self:cutoffValue(start)
    if not start or not cutoff then
        self.view:result("calendarInvalidDate")
        return
    end
    local assistant
    if fields.assistant ~= "" then
        local member = addon.RosterReader.resolve(service.core.roster, fields.assistant)
        if not member then
            self.view:result("calendarInvalidAssistant")
            return
        end
        assistant = member.guid
    end
    local repeats = (self.record == nil and self.patternIndex) and self.repeatCount or 1
    local status, key, occurrences = service:save({
        kind = self.record and self.record.current.kind or self.kindChoice,
        title = fields.title,
        description = fields.description,
        location = fields.location,
        start = start,
        cutoff = cutoff,
        duration = tonumber(fields.duration),
        capacity = self.counts.capacity,
        minimum = tonumber(fields.minimum ~= "" and fields.minimum or "0"),
        maximum = tonumber(fields.maximum ~= "" and fields.maximum or "0"),
        tanks = self.counts.tanks,
        healers = self.counts.healers,
        damage = self.counts.damage,
        assistant = assistant,
    }, self.record, repeats, self.expected, Event.patterns[self.patternIndex or 2])
    if key then
        status = self:saveLoot(occurrences) or status
        self:tellRoster(occurrences or { { owner = service.core.character, id = key:match("[^:]+$") } })
        self.view:openEvent(key)
    end
    self.view:result(status)
end
