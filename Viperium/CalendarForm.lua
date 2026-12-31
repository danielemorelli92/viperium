local _, addon = ...
-- The form of an event, new or changed: kind, name and place, times, seats of
-- each role, and the dates when it is repeated.
local L = addon.L
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local Catalog, Picker = addon.NameCatalog, addon.NamePicker
local Theme = addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local Form = {}
Form.__index = Form
addon.CalendarForm = Form

local quotaFields = { T = "tanks", H = "healers", D = "damage" }
local roleChips = { T = "sky", H = "green", D = "red" }
local maximumRepeats, partySeats = 8, 5

-- A caption and the input right under it; the input is created first after
-- its caption so the pair stays together.
local function field(parent, label, limit)
    local caption = Theme.caption(parent, label)
    local input = Theme.input(parent, 120, limit)
    input.caption = caption
    return input
end

local function place(control, x, y, width)
    control.caption:ClearAllPoints()
    control.caption:SetPoint("TOPLEFT", x, y)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", x, y - 18)
    if width then
        control:SetWidth(width)
    end
end

function Form.new(view)
    local frame = CreateFrame("Frame", nil, view.pane)
    frame:SetAllPoints()
    local self = setmetatable({ frame = frame, view = view, counts = {} }, Form)
    self.zonePicker = Picker.new(frame)
    self.dates = addon.DatePicker.new(frame, view.core.platform)
    self.back = Theme.backLink(frame, L.calendarBack, function()
        view:returnFromForm()
    end)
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
    self.loot = addon.RaidReserves.fields(content, view.core.platform, function(raid)
        self:chooseRaid(raid)
        self:refresh()
    end, function(count)
        self.raidCount = count
        self:refresh()
    end)
    self.fields = {
        title = field(content, L.calendarTitle, 70),
    }
    self.startCaption = Theme.caption(content, L.calendarStartForm)
    self.start = self.dates:field(content, 0, 0, true)
    self.fields.duration = field(content, L.calendarDurationForm, 3)
    self.fields.duration:SetNumeric(true)
    self.fields.location = field(content, L.calendarLocation, 70)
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
    self.fields.description = field(content, L.calendarDescription, 240)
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
    self:buildSeats(frame)
    return self
end

-- A new raid starts from the seats of a raid, any other event from a party,
-- until the organizer changes them.
function Form:chooseKind(kind)
    local counts, before = self.counts, self.kindChoice
    if kind == "raid" and before ~= "raid" and counts.capacity == partySeats then
        counts.capacity = Event.raidSizes[1]
    elseif before == "raid" and kind ~= "raid" and counts.capacity == Event.raidSizes[1] then
        counts.capacity = math.max(partySeats, Event.reserved(counts))
    end
    self.kindChoice = kind
end

--- The raid whose loot is reserved; it also writes the name and the place while
--- they are empty or still those of another raid.
function Form:chooseRaid(raid)
    local names, name = {}, nil
    for _, entry in ipairs(addon.RaidReserves.raidList(self.view.core.platform)) do
        names[entry.name] = true
        name = entry.key == raid and entry.name or name
    end
    self.raidChoice = raid
    for _, input in ipairs({ self.fields.title, self.fields.location }) do
        local written = addon.trim(input:GetText() or "")
        if name and (written == "" or names[written]) then
            input:SetText(name)
        end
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
        true,
        28
    )
    self.cutoff = self.dates:field(content, 0, 0, true)
    self.fields.assistant = field(content, L.calendarAssistant, 72)
    self.discard = Theme.actionButton(seats.body, "secondary", L.calendarDiscard, 100, function()
        self.view:returnFromForm()
    end, 34)
    self.saveButton = Theme.actionButton(seats.body, "primary", L.calendarSave, 150, function()
        self:save()
    end, 34)
end

-- Annulla beside the save button, right-aligned as in the mockup; a narrow
-- column stacks them, the save button at the bottom.
function Form:placeActions(inner)
    local discard, save = self.discard, self.saveButton
    discard:SetWidth(math.max(90, math.ceil(Theme.textWidth(discard.label, 7)) + 28))
    save:SetWidth(math.max(120, math.ceil(Theme.textWidth(save.label, 7)) + 28))
    discard:ClearAllPoints()
    save:ClearAllPoints()
    if discard:GetWidth() + save:GetWidth() + 8 <= inner then
        save:SetPoint("BOTTOMRIGHT")
        discard:SetPoint("RIGHT", save, "LEFT", -8, 0)
        self.seats.scroll:SetPoint("BOTTOMRIGHT", -20, 44)
    else
        save:SetPoint("BOTTOMLEFT")
        save:SetPoint("BOTTOMRIGHT")
        discard:SetPoint("BOTTOMLEFT", 0, 42)
        discard:SetPoint("BOTTOMRIGHT", 0, 42)
        self.seats.scroll:SetPoint("BOTTOMRIGHT", -20, 86)
    end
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
    self.patternIndex, self.repeatCount = nil, 4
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
    self.kindChoice = record and record.current.kind or self.kinds[1]
    local initial = addon.DatePicker.upcoming(at)
    if day and day > Date.midnight(Date.toRome(at)) then
        initial = Date.fromRome(day + 19 * 3600)
    end
    local defaults = {
        title = "",
        description = "",
        location = "",
        start = initial,
        duration = 60,
        cutoff = "",
        capacity = partySeats,
        minimum = 0,
        maximum = 0,
        tanks = 0,
        healers = 0,
        damage = 0,
        assistant = "",
    }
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
    self.raidChoice = rules and rules.raid
    self.raidCount = rules and rules.set and rules.count or nil
    self.raidBefore, self.countBefore = self.raidChoice, self.raidCount
    self.main.scroll:SetVerticalScroll(0)
    self.seats.scroll:SetVerticalScroll(0)
    self:refresh()
end

--- Places the form for the current pane width.
function Form:layout()
    local width = self.view:size()
    local seatWidth = math.max(220, math.min(320, math.floor(width * 0.36)))
    self.seats:SetWidth(seatWidth)
    local mainWidth = width - seatWidth - sizes.gap - 2 * sizes.panelPadding - 22
    local seatInner = seatWidth - 2 * sizes.panelPadding - 22
    self:placeActions(seatWidth - 2 * sizes.panelPadding)
    local content, y = self.content, 0
    self.kindCaption:ClearAllPoints()
    self.kindCaption:SetPoint("TOPLEFT", 0, y)
    self.kind:ClearAllPoints()
    self.kind:SetPoint("TOPLEFT", 0, y - 18)
    y = y - 18 - Theme.layoutChoices(self.kind, mainWidth) - 14
    if self.kindChoice == "raid" then
        y = self.loot:layout(y, mainWidth)
    end
    place(self.fields.title, 0, y, mainWidth)
    y = y - 62
    self.startCaption:ClearAllPoints()
    self.startCaption:SetPoint("TOPLEFT", 0, y)
    self.start.frame:ClearAllPoints()
    self.start.frame:SetPoint("TOPLEFT", 0, y - 18)
    place(self.fields.duration, 252, y, math.min(100, math.max(50, mainWidth - 252)))
    y = y - 62
    place(self.fields.location, 0, y, math.max(120, mainWidth - 118))
    self.zoneButton:ClearAllPoints()
    self.zoneButton:SetPoint("TOPLEFT", self.fields.location, "TOPRIGHT", 8, 0)
    y = y - 62
    place(self.fields.description, 0, y, mainWidth)
    y = y - 62
    local repeating = self.record == nil
    for _, control in ipairs({ self.repeatCaption, self.pattern }) do
        control:SetShown(repeating)
    end
    if repeating then
        self.repeatCaption:ClearAllPoints()
        self.repeatCaption:SetPoint("TOPLEFT", 0, y)
        self.pattern:ClearAllPoints()
        self.pattern:SetPoint("TOPLEFT", 0, y - 18)
        Theme.layoutChoices(self.pattern, mainWidth)
        y = y - 64
    end
    local series = repeating and self.patternIndex ~= nil
    for _, control in ipairs({ self.countCaption, self.repeatStepper, self.previewCaption }) do
        control:SetShown(series)
    end
    if series then
        self.countCaption:ClearAllPoints()
        self.countCaption:SetPoint("TOPLEFT", 0, y)
        self.repeatStepper:ClearAllPoints()
        self.repeatStepper:SetPoint("TOPLEFT", 0, y - 18)
        self.previewCaption:ClearAllPoints()
        self.previewCaption:SetPoint("TOPLEFT", 112, y)
        self.preview:ClearAllPoints()
        self.preview:SetPoint("TOPLEFT", 112, y - 24)
        self.preview:SetPoint("RIGHT", content, "LEFT", mainWidth, 0)
        local x, rowY = 112, y - 22
        for _, chip in ipairs(self.previewChips) do
            if chip:IsShown() then
                local size = chip:GetWidth()
                if x > 112 and x + size > mainWidth then
                    x, rowY = 112, rowY - 26
                end
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", x, rowY)
                x = x + size + 6
            end
        end
        y = math.min(y - 62, rowY - 30)
    end
    content:SetSize(mainWidth, -y)
    -- Seats column.
    local seat, sy = self.seatContent, 0
    for _, role in ipairs(Event.roles) do
        local row = self.roleRows[role]
        row.chip:ClearAllPoints()
        row.chip:SetPoint("LEFT", seat, "TOPLEFT", 0, sy - 23)
        row.stepper:ClearAllPoints()
        row.stepper:SetPoint("TOPRIGHT", seat, "TOPLEFT", seatInner, sy - 8)
        row.rule:ClearAllPoints()
        row.rule:SetPoint("TOPLEFT", 0, sy - 46)
        row.rule:SetWidth(seatInner)
        sy = sy - 46
    end
    self.capacityCaption:ClearAllPoints()
    self.capacityCaption:SetPoint("LEFT", seat, "TOPLEFT", 0, sy - 23)
    self.capacity:ClearAllPoints()
    self.capacity:SetPoint("TOPRIGHT", seat, "TOPLEFT", seatInner, sy - 8)
    sy = sy - 58
    local half = math.floor((seatInner - 10) / 2)
    place(self.fields.minimum, 0, sy, half)
    place(self.fields.maximum, half + 10, sy, half)
    sy = sy - 62
    self.cutoffCaption:ClearAllPoints()
    self.cutoffCaption:SetPoint("TOPLEFT", 0, sy)
    self.cutoffToggle:ClearAllPoints()
    self.cutoffToggle:SetPoint("TOPLEFT", 0, sy - 18)
    Theme.layoutChoices(self.cutoffToggle, seatInner)
    sy = sy - 54
    self.cutoff.frame:ClearAllPoints()
    self.cutoff.frame:SetPoint("TOPLEFT", 0, sy)
    if self.customCutoff then
        sy = sy - 40
    end
    place(self.fields.assistant, 0, sy, seatInner)
    sy = sy - 62
    seat:SetSize(seatInner, -sy)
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
    self.loot:set(
        self.raidChoice,
        self.raidChoice and (self.raidCount or addon.RaidReserves.advised(self.raidChoice)) or 0
    )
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
    if self.kindChoice ~= "raid" or not self.raidChoice then
        return nil
    elseif self.raidChoice == self.raidBefore and self.raidCount == self.countBefore then
        return nil
    end
    local service, problem = self.view.service, nil
    local rules = { raid = self.raidChoice, count = self.raidCount or "none" }
    for _, occurrence in ipairs(self.record and { self.record.current } or occurrences or {}) do
        local record = service:get(Event.key(occurrence.owner, occurrence.id))
        local status = service:setReserveRules(record, rules)
        problem = status ~= "reservesSaved" and status or problem
    end
    return problem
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
        self.view:openEvent(key)
    end
    self.view:result(status)
end
