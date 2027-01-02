local _, addon = ...
local Date, L, Theme, Widgets = addon.CalendarDate, addon.L, addon.Theme, addon.Widgets
local NamePicker, Words = addon.NamePicker, addon.CalendarWords
local Picker, Field = {}, {}
Picker.__index, Field.__index = Picker, Field
addon.DatePicker = Picker

local day, quarterHour = Date.day, 900
-- Room for a day of another year, "mer 16 dic 2026".
local dayWidth = 120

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

-- `step` leaves out the values between one and the next, but for `field.odd`:
-- the minute an event already had.
local function clockMenu(parent, caption, x, field, key, count, step)
    local menu = NamePicker.dropdown(parent, caption, 54, x, 0, function(_, menu)
        if field[key] == nil then
            return
        end
        menu:SetScrollMode(235)
        for value = 0, count - 1 do
            if value % step == 0 or value == field.odd then
                menu:CreateRadio(("%02d"):format(value), function(candidate)
                    return field[key] == candidate
                end, function(candidate)
                    if field[key] ~= candidate then
                        field[key], field.original = candidate, nil
                        field:refresh()
                    end
                end, value)
            end
        end
    end)
    menu:SetHeight(30)
    return menu
end

local function addClock(field, x, quarters)
    local frame = field.frame
    field.hours = clockMenu(frame, L.dateHour, x, field, "hour", 24, 1)
    field.minutes = clockMenu(frame, L.dateMinute, x + 58, field, "minute", 60, quarters and 15 or 1)
    local separator = Theme.text(frame, "body", Theme.colors.muted)
    separator:SetPoint("TOPLEFT", x + 38, -8)
    separator:SetText(":")
end

--- The hour alone, a quarter at a time, for a page that shows the days its own
--- way (`Field:pick`).
function Picker:clock(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(112, 30)
    local field = setmetatable({ frame = frame, withClock = true, picker = self }, Field)
    addClock(field, 0, true)
    return field
end

--- A day, and its hour `withClock`; `quarters` offers a quarter at a time.
function Picker:field(parent, x, y, withClock, quarters)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, y)
    frame:SetSize(dayWidth + (withClock and 119 or 0), 30)
    local field = setmetatable({ frame = frame, withClock = withClock, picker = self }, Field)
    -- The day reads as an input well with a calendar glyph.
    local control = Widgets.button(frame, L.dateChooseDay, dayWidth, function()
        self:open(field)
    end)
    control:SetHeight(30)
    Theme.roundSurface(control, Theme.colors.wellEdge)
    control.fill:SetColorTexture(unpack(Theme.colors.well))
    control.label:ClearAllPoints()
    control.label:SetPoint("LEFT", 8, 0)
    control.label:SetPoint("RIGHT", -20, 0)
    control.label:SetJustifyH("LEFT")
    local glyph = Theme.icon(control, "calendar", 14)
    glyph:SetPoint("RIGHT", -5, 0)
    control:SetPoint("TOPLEFT")
    field.button = control
    if withClock then
        addClock(field, dayWidth + 7, quarters)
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
    self.original, self.reference, self.odd = at, at, minute
    self:refresh()
end

--- Another day at the same hour; `changed`, if the page set it, hears of it.
function Field:pick(civil)
    if civil ~= self.civilDay then
        self.civilDay, self.original = civil, nil
        self:refresh()
    end
    if self.changed then
        self.changed()
    end
end

function Field:refresh()
    if self.button then
        local platform = self.picker and self.picker.platform
        local text = Words.shortDate(self.civilDay, platform and platform:serverTime())
        Theme.setText(self.button, text)
        Theme.buttonFont(self.button, Theme.fitText(self.button.label, text, "body", dayWidth - 28))
    end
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

local cellWidth, cellHeight, cellGap = 38, 28, 4

-- A month card over a dimmed host: month title between the arrows, the
-- weekday initials and the day grid; today in gold, the chosen day selected.
function Picker:build()
    local pane = CreateFrame("Frame", nil, self.host)
    pane:SetAllPoints()
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:EnableMouse(true)
    local shade = Theme.rectangle(pane, { 0, 0, 0, 0.55 })
    shade:SetAllPoints()
    local card = Theme.dialog(pane, "")
    if self.host.solid then
        -- The larger words of a page for the joystick would show through it.
        Theme.roundGround(card, Theme.colors.flyout):SetDrawLayer("BACKGROUND", -1)
    end
    local width = 7 * cellWidth + 6 * cellGap + 2 * Theme.sizes.dialogPadding
    card:SetSize(width, Theme.sizes.panelHeader + 48 + 6 * (cellHeight + cellGap) + 50)
    card:SetPoint("CENTER")
    card:EnableMouse(true)
    self.monthTitle = card.title
    local body = card.body
    self.pane, self.cells = pane, {}
    self.previous = Widgets.button(card.header, "‹", 26, function()
        self:move(-1)
    end)
    self.next = Widgets.button(card.header, "›", 26, function()
        self:move(1)
    end)
    self.next:SetPoint("RIGHT", -6, 0)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -4, 0)
    -- With the joystick LB and RB turn the months (GamepadPage.lua).
    card.header.views = true
    function card.header.turn(step)
        self:move(step)
        return true
    end
    for index, name in ipairs(L.calendarWeekdays) do
        local weekday = Theme.text(body, "label", Theme.colors.muted)
        weekday:SetPoint("TOPLEFT", (index - 1) * (cellWidth + cellGap), 0)
        weekday:SetWidth(cellWidth)
        weekday:SetJustifyH("CENTER")
        weekday:SetText(name)
    end
    for index = 1, 42 do
        local cell = button(
            body,
            "",
            cellWidth,
            ((index - 1) % 7) * (cellWidth + cellGap),
            -18 - math.floor((index - 1) / 7) * (cellHeight + cellGap),
            function(control)
                self:pick(control.day)
            end
        )
        cell:SetHeight(cellHeight)
        Theme.roundSurface(cell, Theme.colors.divider)
        self.cells[index] = cell
    end
    self.todayButton = Theme.actionButton(body, "secondary", L.dateToday, 80, function()
        self:pick(self.today)
    end, 28)
    self.todayButton:SetPoint("BOTTOMLEFT")
    local cancel = Theme.actionButton(body, "secondary", L.calendarBack, 90, function()
        self:close()
    end, 28)
    cancel:SetPoint("BOTTOMRIGHT")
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
        self:close()
        field:pick(civil)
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
            local chosen, today = civil == self.active.civilDay, civil == self.today
            if chosen then
                self.pane.begin = cell
            end
            cell.fill:SetColorTexture(unpack(chosen and Theme.colors.selected or Theme.colors.well))
            Theme.setOutline(
                cell.edges,
                chosen and Theme.colors.selectedEdge or today and Theme.colors.gold or Theme.colors.divider
            )
            cell.label:SetTextColor(
                unpack(
                    chosen and Theme.colors.selectedText
                        or today and Theme.colors.goldTitle
                        or Theme.colors.text
                )
            )
        end
    end
end
