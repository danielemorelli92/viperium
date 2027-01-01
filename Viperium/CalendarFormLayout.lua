local _, addon = ...
-- Where the parts of the form of an event stand, in a wide window and in the
-- smallest one.
local L, Theme = addon.L, addon.Theme
local Event, Plan = addon.CalendarEvent, addon.CalendarPlan
local sizes = Theme.sizes
local Form = addon.CalendarForm

local gap = 24
local clockWidth, durationWidth = 112, 80

local function put(region, x, y, width)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", x, y)
    if width then
        region:SetWidth(width)
    end
end

local function place(control, x, y, width)
    put(control.caption, x, y)
    put(control, x, y - 18, width)
end

local function show(shown, ...)
    for _, control in ipairs({ ... }) do
        control:SetShown(shown)
        if control.caption and control.caption.SetShown then
            control.caption:SetShown(shown)
        end
    end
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

-- As many dungeons as stand on two lines with the list of all. Returns their
-- height.
function Form:layoutDungeons(width)
    local height
    for count = Plan.shown, 1, -1 do
        self:showPlaces(count)
        height = Theme.layoutChoices(self.which, width)
        if height <= 2 * self.which.rowHeight + 6 then
            break
        end
    end
    return height
end

-- The dungeon, or the raid with its soft reserves.
function Form:layoutPlace(y, width)
    if self.kindChoice == "raid" then
        return self.loot:layout(y, width)
    elseif self.kindChoice ~= "dungeon" then
        return y
    end
    put(self.whichCaption, 0, y)
    put(self.which, 0, y - 18)
    return y - 18 - self:layoutDungeons(width) - 14
end

function Form:layoutNames(y, width)
    place(self.fields.title, 0, y, width)
    y = y - 62
    place(self.fields.location, 0, y, math.max(120, width - 118))
    self.zoneButton:ClearAllPoints()
    self.zoneButton:SetPoint("TOPLEFT", self.fields.location, "TOPRIGHT", 8, 0)
    return y - 62
end

-- Day, hour and duration on one line; the last two go under when it is short.
function Form:layoutStart(y, width)
    put(self.dayCaption, 0, y)
    put(self.day, 0, y - 18)
    Theme.layoutChoices(self.day, width)
    local x = self.day:GetWidth() + gap
    if x + clockWidth + gap + durationWidth > width then
        x, y = 0, y - 62
    end
    put(self.hourCaption, x, y)
    put(self.start.frame, x, y - 18)
    place(self.fields.duration, x + clockWidth + gap, y, durationWidth)
    return y - 62
end

-- How often, how many times and the dates that come of it.
function Form:layoutRepeats(y, width)
    put(self.repeatCaption, 0, y)
    put(self.pattern, 0, y - 18)
    Theme.layoutChoices(self.pattern, width)
    y = y - 64
    if self.patternIndex == nil then
        return y
    end
    put(self.countCaption, 0, y)
    put(self.repeatStepper, 0, y - 18)
    put(self.previewCaption, 112, y)
    put(self.preview, 112, y - 24)
    self.preview:SetPoint("RIGHT", self.content, "LEFT", width, 0)
    local x, rowY = 112, y - 22
    for _, chip in ipairs(self.previewChips) do
        if chip:IsShown() then
            local size = chip:GetWidth()
            if x > 112 and x + size > width then
                x, rowY = 112, rowY - 26
            end
            put(chip, x, rowY)
            x = x + size + 6
        end
    end
    return math.min(y - 62, rowY - 30)
end

-- The line that opens the rest, with what is in it while it is closed: beside
-- its name, or under it where there is no room.
function Form:layoutFold(y, width, placed)
    local fold, note = self.fold, self.moreNote
    put(fold, 0, y, width)
    Theme.setIcon(fold.arrow, self.more and "down" or "right")
    Theme.setText(note, placed and L.calendarMorePlace or L.calendarMoreOther)
    note:SetShown(not self.more)
    if self.more then
        return y - 48
    end
    local x = 28 + math.ceil(Theme.textWidth(fold.title, 7)) + 24
    if x + Theme.textWidth(note, 6) <= width then
        put(note, x, y - 11, width - x)
        return y - 40
    end
    put(note, 28, y - 34, width - 28)
    return y - 34 - math.ceil(note:GetStringHeight() or 14) - 6
end

function Form:layoutOthers(y, width)
    if self.record == nil then
        y = self:layoutRepeats(y, width)
    end
    put(self.cutoffCaption, 0, y)
    put(self.cutoffToggle, 0, y - 18)
    Theme.layoutChoices(self.cutoffToggle, width)
    if self.customCutoff then
        local x = self.cutoffToggle:GetWidth() + gap
        if x + self.cutoff.frame:GetWidth() > width then
            x, y = 0, y - 40
        end
        put(self.cutoff.frame, x, y - 19)
    end
    y = y - 64
    place(self.fields.assistant, 0, y, math.min(width, 320))
    return y - 62
end

--- Places the form for the current pane width.
function Form:layout()
    local width = self.view:size()
    local seatWidth = math.max(220, math.min(320, math.floor(width * 0.36)))
    self.seats:SetWidth(seatWidth)
    local mainWidth = width - seatWidth - sizes.gap - 2 * sizes.panelPadding - 22
    local placed, repeating = Plan.hasPlace(self.kindChoice), self.record == nil
    self:placeActions(seatWidth - 2 * sizes.panelPadding)
    show(not placed or self.more, self.fields.title, self.fields.location, self.zoneButton)
    show(self.more, self.cutoffCaption, self.cutoffToggle, self.fields.assistant)
    show(self.more and self.customCutoff == true, self.cutoff.frame)
    show(self.more and repeating, self.repeatCaption, self.pattern)
    local series = self.more and repeating and self.patternIndex ~= nil
    show(series, self.countCaption, self.repeatStepper, self.previewCaption)
    local y = 0
    put(self.kindCaption, 0, y)
    put(self.kind, 0, y - 18)
    y = y - 18 - Theme.layoutChoices(self.kind, mainWidth) - 14
    y = placed and self:layoutPlace(y, mainWidth) or self:layoutNames(y, mainWidth)
    y = self:layoutStart(y, mainWidth)
    place(self.fields.description, 0, y, mainWidth)
    y = self:layoutFold(y - 66, mainWidth, placed)
    if self.more then
        y = placed and self:layoutNames(y, mainWidth) or y
        y = self:layoutOthers(y, mainWidth)
    end
    self.content:SetSize(mainWidth, -y)
    self:layoutSeats(seatWidth - 2 * sizes.panelPadding - 22)
end

function Form:layoutSeats(width)
    local seat, y = self.seatContent, 0
    for _, role in ipairs(Event.roles) do
        local row = self.roleRows[role]
        row.chip:ClearAllPoints()
        row.chip:SetPoint("LEFT", seat, "TOPLEFT", 0, y - 23)
        row.stepper:ClearAllPoints()
        row.stepper:SetPoint("TOPRIGHT", seat, "TOPLEFT", width, y - 8)
        put(row.rule, 0, y - 46, width)
        y = y - 46
    end
    self.capacityCaption:ClearAllPoints()
    self.capacityCaption:SetPoint("LEFT", seat, "TOPLEFT", 0, y - 23)
    self.capacity:ClearAllPoints()
    self.capacity:SetPoint("TOPRIGHT", seat, "TOPLEFT", width, y - 8)
    y = y - 58
    local half = math.floor((width - 10) / 2)
    place(self.fields.minimum, 0, y, half)
    place(self.fields.maximum, half + 10, y, half)
    seat:SetSize(width, 62 - y)
end
