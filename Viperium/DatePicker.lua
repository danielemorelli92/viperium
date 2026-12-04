local _, addon = ...
local Date, L, Theme, Widgets = addon.CalendarDate, addon.L, addon.Theme, addon.Widgets
local NamePicker = addon.NamePicker
local Picker, Field = {}, {}
Picker.__index, Field.__index = Picker, Field
addon.DatePicker = Picker

local day, quarterHour = Date.day, 900

function Picker.upcoming(now)
    local civil = Date.toRome(now)
    local last = Date.midnight(civil) + day - 60
    for candidate = civil - civil % quarterHour + quarterHour, last, quarterHour do
        local at = Date.fromRome(candidate, now)
        if at and at > now then
            return at
        end
    end
    local at = Date.fromRome(last, now)
    return at and at > now and at or now
end

function Picker.new(host, platform)
    return setmetatable({ host = host, platform = platform }, Picker)
end

local function clockMenu(parent, caption, x, field, key, count)
    return NamePicker.dropdown(parent, caption, 54, x, 0, function(_, menu)
        if field[key] == nil then
            return
        end
        menu:SetScrollMode(235)
        for value = 0, count - 1 do
            menu:CreateRadio(("%02d"):format(value), function(candidate)
                return field[key] == candidate
            end, function(candidate)
                if field[key] ~= candidate then
                    field[key], field.original = candidate, nil
                    field:refresh()
                end
            end, value)
        end
    end)
end

function Picker:field(parent, x, y, withClock)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, y)
    frame:SetSize(withClock and 223 or 104, 24)
    local field = setmetatable({ frame = frame, withClock = withClock }, Field)
    field.button = Widgets.button(frame, L.dateChooseDay, 104, function()
        self:open(field)
    end)
    field.button:SetPoint("TOPLEFT")
    if withClock then
        field.hours = clockMenu(frame, L.dateHour, 111, field, "hour", 24)
        field.minutes = clockMenu(frame, L.dateMinute, 169, field, "minute", 60)
        local separator = Theme.label(frame, "GameFontHighlightSmall", Theme.colors.muted)
        separator:SetPoint("TOPLEFT", 165, -6)
        separator:SetText(":")
    end
    frame:SetScript("OnHide", function()
        if self.active == field then
            self:close()
        end
    end)
    return field
end

function Field:set(at)
    local civil = Date.toRome(at)
    local _, _, _, hour, minute = Date.parts(civil)
    self.civilDay, self.hour, self.minute = Date.midnight(civil), hour, minute
    self.original, self.reference = at, at
    self:refresh()
end

function Field:refresh()
    Theme.setText(self.button, Date.format(self.civilDay):sub(1, 10))
    if self.withClock then
        NamePicker.caption(self.hours, ("%02d"):format(self.hour))
        NamePicker.caption(self.minutes, ("%02d"):format(self.minute))
    end
end

function Field:value(nextDay)
    if not self.civilDay then
        return nil
    end
    if not self.withClock then
        return Date.fromRome(self.civilDay + (nextDay and day or 0))
    end
    return self.original or Date.fromRome(self.civilDay + self.hour * 3600 + self.minute * 60, self.reference)
end

local function button(pane, caption, width, x, y, action)
    local control = Widgets.button(pane, caption, width, action)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

function Picker:build()
    local pane = CreateFrame("Frame", nil, self.host)
    pane:SetAllPoints()
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:EnableMouse(true)
    local fill = Theme.rectangle(pane, Theme.colors.content)
    fill:SetAllPoints()
    self.pane, self.cells = pane, {}
    self.previous = button(pane, "‹", 29, 0, -1, function()
        self:move(-1)
    end)
    self.next = button(pane, "›", 29, 280, -1, function()
        self:move(1)
    end)
    self.monthTitle = Theme.label(pane, "GameFontNormalLarge", Theme.colors.gold)
    self.monthTitle:SetPoint("TOPLEFT", 48, -5)
    local cancel = Widgets.button(pane, L.calendarBack, 85, function()
        self:close()
    end)
    cancel:SetPoint("TOPRIGHT")
    self.todayButton = button(pane, L.dateToday, 74, 0, -227, function()
        self:pick(self.today)
    end)
    for index, name in ipairs(L.calendarWeekdays) do
        local weekday = Theme.label(pane, "GameFontHighlightSmall", Theme.colors.muted)
        weekday:SetPoint("TOPLEFT", (index - 1) * 45 + 8, -38)
        weekday:SetText(name)
    end
    for index = 1, 42 do
        local cell = button(
            pane,
            "",
            39,
            ((index - 1) % 7) * 45,
            -54 - math.floor((index - 1) / 7) * 27,
            function(control)
                self:pick(control.day)
            end
        )
        self.cells[index] = cell
    end
end

function Picker:open(field)
    if not field.civilDay then
        return
    end
    if not self.pane then
        self:build()
    end
    self.active, self.month = field, Date.month(field.civilDay, 0)
    local now = self.platform:serverTime()
    self.today = now and Date.midnight(Date.toRome(now)) or nil
    self.pane:Show()
    self:refresh()
end

function Picker:close()
    self.active = nil
    if self.pane then
        self.pane:Hide()
    end
end

function Picker:move(offset)
    self.month = Date.month(self.month, offset) or self.month
    self:refresh()
end

function Picker:pick(civil)
    local field = self.active
    if field and civil then
        if civil ~= field.civilDay then
            field.civilDay, field.original = civil, nil
            field:refresh()
        end
        self:close()
    end
end

function Picker:refresh()
    local year, month = Date.parts(self.month)
    Theme.setText(self.monthTitle, L.calendarMonthHeading:format(L.calendarMonths[month], year))
    self.previous:SetEnabled(Date.month(self.month, -1) ~= nil)
    self.next:SetEnabled(Date.month(self.month, 1) ~= nil)
    self.todayButton:SetEnabled(self.today ~= nil)
    local first, length = Date.week(self.month), Date.days(year, month)
    for index, cell in ipairs(self.cells) do
        local civil = first + (index - 1) * day
        local number = (civil - self.month) / day + 1
        local shown = number >= 1 and number <= length and Date.fromRome(civil) >= 0
        cell.day = shown and civil or nil
        cell:SetShown(shown)
        if shown then
            Theme.setText(cell, tostring(number))
            cell.fill:SetColorTexture(
                unpack(civil == self.active.civilDay and Theme.colors.selected or Theme.colors.surface)
            )
            cell.label:SetTextColor(unpack(civil == self.today and Theme.colors.gold or Theme.colors.text))
        end
    end
end
