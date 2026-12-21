local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local Catalog, Picker = addon.NameCatalog, addon.NamePicker
local Theme = addon.Theme
local Form = {}
Form.__index = Form
addon.CalendarForm = Form

local function field(parent, label, width, x, y, maximum)
    local caption = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    caption:SetPoint("TOPLEFT", x, y)
    caption:SetText(label)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", x + 4, y - 19)
    if width then
        input:SetSize(width - 6, 22)
    else
        input:SetHeight(22)
        input:SetPoint("TOPRIGHT", -4, y - 19)
    end
    input:SetMaxLetters(maximum)
    input:SetAutoFocus(false)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    return input
end

local function button(parent, label, width, x, y, handler)
    local control = Widgets.button(parent, label, width, handler)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

function Form.new(view)
    local frame = CreateFrame("Frame", nil, view.pane)
    frame:SetAllPoints()
    local self = setmetatable({ frame = frame, view = view }, Form)
    local general, settings = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
    general:SetAllPoints()
    settings:SetAllPoints()
    self.general, self.settings = general, settings
    self.zonePicker = Picker.new(frame)
    self.dates = addon.DatePicker.new(frame, view.core.platform)
    self.start = self.dates:field(general, 1, -209, true)
    self.cutoff = self.dates:field(general, 223, -258, true)
    local when = addon.Theme.label(general, "GameFontNormal")
    when:SetPoint("TOPLEFT", 1, -190)
    when:SetText(L.calendarStartForm)
    self.cutoffToggle = button(general, L.calendarCutoffForm, 223, 223, -234, function()
        local start = self.start:value()
        if not self.customCutoff and start then
            self.cutoff:set(start)
        end
        self.customCutoff = not self.customCutoff
        self:refresh()
    end)
    self.fields = {
        title = field(general, L.calendarTitle, nil, 1, -40, 70),
        description = field(general, L.calendarDescription, nil, 1, -91, 240),
        location = field(general, L.calendarLocation, 296, 1, -142, 70),
        duration = field(general, L.calendarDurationForm, 125, 296, -190, 3),
        capacity = field(settings, L.calendarCapacity, 212, 1, -40, 2),
        minimum = field(settings, L.calendarMinimum, 104, 223, -40, 3),
        maximum = field(settings, L.calendarMaximum, 103, 333, -40, 3),
        tanks = field(settings, L.calendarTanks, 137, 1, -91, 2),
        healers = field(settings, L.calendarHealers, 137, 149, -91, 2),
        damage = field(settings, L.calendarDamage, 136, 298, -91, 2),
        assistant = field(settings, L.calendarAssistant, nil, 1, -142, 72),
        repeats = field(settings, L.calendarRepeats, 212, 1, -193, 1),
    }
    for _, name in ipairs({ "tanks", "healers", "damage" }) do
        local input = self.fields[name]
        input:SetScript("OnEnter", function()
            GameTooltip:SetOwner(input, "ANCHOR_TOP")
            GameTooltip:SetText(L.calendarQuotaHint, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        input:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end
    self.fields.repeats:SetScript("OnTextChanged", function()
        self:refreshPreview()
    end)
    local repetition = Theme.label(settings, "GameFontNormal")
    repetition:SetPoint("TOPLEFT", 223, -193)
    repetition:SetText(L.calendarPattern)
    self.pattern = Picker.dropdown(settings, L.calendarPattern, 205, 223, -212, function(_, menu)
        for index, pattern in ipairs(Event.patterns) do
            menu:CreateRadio(Form.patternLabel(pattern, self.start:value()), function(value)
                return self.patternIndex == value
            end, function(value)
                self.patternIndex = value
                self:refresh()
            end, index)
        end
    end)
    self.preview = Theme.label(settings, "GameFontHighlightSmall", Theme.colors.muted)
    self.preview:SetPoint("TOPLEFT", 1, -246)
    self.preview:SetPoint("TOPRIGHT", -4, -246)
    self.preview:SetJustifyH("LEFT")
    self.preview:SetWordWrap(true)
    self.kind = Picker.dropdown(general, L.calendarActivity, 205, 1, -257, function(_, menu)
        for index, kind in ipairs(self.kinds) do
            menu:CreateRadio(L.calendarKinds[kind], function(value)
                return self.kindIndex == value
            end, function(value)
                self.kindIndex = value
                self:refresh()
            end, index)
        end
    end)
    button(general, L.pickerZone, 119, 310, -161, function()
        local platform = self.view.core.platform
        local maps = platform.api.C_Map
        local current = maps and platform:read(maps.GetBestMapForUnit, "player")
        local rows, issue = Catalog.zones(platform, current)
        self.zonePicker:open(L.pickerZone, function(query)
            return rows and Catalog.results(rows, query), issue
        end, function(row)
            self.fields.location:SetText(row.name)
        end)
    end)
    self.generalButton = Theme.tab(frame, L.calendarGeneral, 132, function()
        self.page = "general"
        self:refresh()
    end)
    self.generalButton:SetPoint("TOPLEFT")
    self.settingsButton = Theme.tab(frame, L.calendarSeats, 152, function()
        self.page = "settings"
        self:refresh()
    end)
    self.settingsButton:SetPoint("TOPLEFT", 140, 0)
    local back = button(frame, L.calendarBack, 111, 0, 0, function()
        view:returnFromForm()
    end)
    back:ClearAllPoints()
    back:SetPoint("BOTTOMLEFT", 0, 5)
    self.saveButton = Theme.primaryButton(frame, L.calendarSave, 156, function()
        self:save()
    end)
    self.saveButton:SetPoint("BOTTOMRIGHT")
    return self
end

local weeklyIndex = 2
assert(Event.patterns[weeklyIndex] == "weekly")

--- The pattern caption; a monthly series names its weekday rule.
function Form.patternLabel(pattern, start)
    if pattern == "monthly" and start then
        local weekday, ordinal = Date.weekdayOrdinal(Date.toRome(start))
        return L.calendarPatternMonthly:format(L.calendarOrdinals[ordinal], L.calendarWeekdayNames[weekday])
    end
    return L.calendarPatterns[pattern]
end

--- "Prossime date: …" for the occurrences a new series would create.
function Form.previewText(start, cutoff, pattern, count, at)
    local rows = start and cutoff and Event.occurrences(start, cutoff, pattern, count)
    if not rows or (at and rows[#rows].start > at + Event.horizon) then
        return L.calendarPreviewInvalid
    end
    local dates = {}
    for index, row in ipairs(rows) do
        local _, month, dayOfMonth, hour, minute, weekday = Date.parts(Date.toRome(row.start))
        dates[index] =
            L.calendarPreviewDate:format(L.calendarWeekdays[weekday], dayOfMonth, month, hour, minute)
    end
    return L.calendarPreview:format(table.concat(dates, ", "))
end

function Form:open(record, at, day)
    self.record, self.page, self.kindIndex = record, "general", 1
    self.patternIndex = weeklyIndex
    self.expected = record and record.current
    Theme.setText(self.saveButton, record and L.calendarSaveChanges or L.calendarSave)
    self.kinds = {}
    local service = self.view.service
    for _, kind in ipairs(Event.kindOrder) do
        if service:canCreate(kind, service.core.character, true) then
            self.kinds[#self.kinds + 1] = kind
        end
    end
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
        capacity = 5,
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
    defaults.repeats = 1
    for key, input in pairs(self.fields) do
        input:SetText(tostring(defaults[key] or ""))
    end
    self.fields.repeats:SetEnabled(record == nil)
    self:refresh()
end

function Form:refresh()
    local active = self.page == "general"
    self.general:SetShown(active)
    self.settings:SetShown(not active)
    Theme.selectTab(self.generalButton, active)
    Theme.selectTab(self.settingsButton, not active)
    local kind = self.record and self.record.current.kind or self.kinds[self.kindIndex]
    Picker.caption(self.kind, kind and L.calendarKinds[kind] or L.none)
    self.kind:SetEnabled(not self.record and #self.kinds > 1)
    self.saveButton:SetEnabled(kind ~= nil)
    self.cutoff.frame:SetShown(self.customCutoff == true)
    addon.Theme.setText(
        self.cutoffToggle,
        self.customCutoff and L.calendarCutoffClear or L.calendarCutoffForm
    )
    self.pattern:SetShown(self.record == nil)
    Picker.caption(self.pattern, Form.patternLabel(Event.patterns[self.patternIndex], self.start:value()))
    self:refreshPreview()
end

function Form:cutoffValue(start)
    if self.customCutoff then
        return self.cutoff:value()
    end
    return start
end

function Form:refreshPreview()
    if not self.patternIndex then
        return
    end
    local count = tonumber(addon.trim(self.fields.repeats:GetText() or ""))
    local shown = self.record == nil and count ~= 1
    self.preview:SetShown(shown)
    if shown then
        local start = self.start:value()
        self.preview:SetText(
            Form.previewText(
                start,
                start and self:cutoffValue(start),
                Event.patterns[self.patternIndex],
                count,
                self.view.core.platform:serverTime()
            )
        )
    end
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
    local status, key = service:save({
        kind = self.record and self.record.current.kind or self.kinds[self.kindIndex],
        title = fields.title,
        description = fields.description,
        location = fields.location,
        start = start,
        cutoff = cutoff,
        duration = tonumber(fields.duration),
        capacity = tonumber(fields.capacity),
        minimum = tonumber(fields.minimum ~= "" and fields.minimum or "0"),
        maximum = tonumber(fields.maximum ~= "" and fields.maximum or "0"),
        tanks = tonumber(fields.tanks ~= "" and fields.tanks or "0"),
        healers = tonumber(fields.healers ~= "" and fields.healers or "0"),
        damage = tonumber(fields.damage ~= "" and fields.damage or "0"),
        assistant = assistant,
    }, self.record, tonumber(fields.repeats), self.expected, Event.patterns[self.patternIndex])
    if key then
        self.view:openEvent(key)
    end
    self.view:result(status)
end
