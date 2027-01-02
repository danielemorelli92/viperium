local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Date, Event, Words = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords
local Mouse, Plan, Catalogue = addon.CalendarForm, addon.CalendarPlan, addon.DungeonCatalogue
local Pad, View, Reserves = addon.PadForm, addon.PadCalendar, addon.RaidReserves

-- The form of an event with the joystick (PadForm.lua). What a choice brings, what
-- is asked and how it is saved are of CalendarForm.lua, which stays out of sight
-- and keeps the values: here each of them is a row.
local Form = setmetatable({}, { __index = Mouse })
Form.__index = Form
addon.PadEventForm = Form

local quarter = 15
local durations = { 30, 45, 60, 90, 120, 150, 180, 240, 300 }
-- How long before the start the answers close.
local closings = { 0, 3600, 2 * 3600, 6 * 3600, 12 * 3600, Date.day, 2 * Date.day }
local quotas = { { "T", "tanks" }, { "H", "healers" }, { "D", "damage" } }

local function wordsOf(field)
    return addon.trim(field:GetText() or "")
end

function Form.new(view)
    local self = setmetatable(Mouse.new(view), Form)
    self.main:Hide()
    self.seats:Hide()
    -- Its path too goes away with it: here it is in the bar.
    self.back:SetParent(self.main)
    self.back.trail:Hide()
    self.dates.host = Pad.over(self.frame, self.zonePicker.pane)
    for _, field in pairs(self.fields) do
        field.wrote = function()
            self:refresh()
        end
    end
    self.fields.title.letterTitle = L.calendarTitle
    self.fields.location.letterTitle = L.calendarLocation
    self.fields.description.letterTitle = L.padForm.note
    self.fields.minimum.letterTitle, self.fields.minimum.letterLimit = L.calendarMinimum, 2
    self.fields.maximum.letterTitle, self.fields.maximum.letterLimit = L.calendarMaximum, 2
    self.pad = Pad.new(view.core, self.frame, view.parent, view.heading)
    return self
end

function Form:open(record, at, day)
    local current = record and record.current
    self.before = current and math.max(0, current.start - current.cutoff) or 0
    local fields = self.fields
    local texts = { title = fields.title, location = fields.location, description = fields.description }
    local kind = self.unsent and self.kindChoice or self.kindBefore
    local words = Pad.unsent(self, texts, not record)
    self.kindBefore = kind
    Mouse.open(self, record, at, day)
    if words.description then
        fields.description:SetText(words.description)
    end
    -- The name comes from the place, but for an event that has none.
    if words.title and not self.view.planned and not Plan.hasPlace(kind) then
        self:chooseKind(kind)
        Pad.bringBack(texts, words)
    end
    self:refresh()
end

function Form:save()
    Mouse.save(self)
    if self.view.screen ~= "form" then
        Pad.sent(self)
    end
end

-- The answers close as long before the start as was chosen, also when it moves.
function Form:refresh()
    local start = self.start:value()
    self.customCutoff = self.before > 0
    if start then
        self.cutoff:set(start - self.before)
    end
    Mouse.refresh(self)
end

-- Every dungeon, first those at hand.
function Form:dungeonChoices()
    local platform, near, values = self.view.core.platform, {}, {}
    local function put(key)
        local entry = Plan.entry(key)
        local name = Widgets.display(Catalogue.name(platform, key))
        values[#values + 1] = { key, L.calendarPlace:format(name, entry.low, entry.high) }
    end
    for _, key in ipairs(self.places) do
        near[key] = true
        put(key)
    end
    values[#values + 1] = { title = L.calendarAllDungeons }
    for _, entry in ipairs(Catalogue.journal()) do
        if not entry.raid and not near[entry.key] then
            put(entry.key)
        end
    end
    return values
end

function Form:placeRow()
    local raid, platform = self.kindChoice == "raid", self.view.core.platform
    local values = {}
    if raid then
        for index, entry in ipairs(Reserves.raidList(platform)) do
            values[index] = { entry.key, Widgets.display(entry.name) }
        end
    else
        values = self:dungeonChoices()
    end
    return {
        key = "place",
        name = raid and L.padForm.raid or L.padForm.dungeon,
        value = self.place and Widgets.display(Catalogue.name(platform, self.place)) or L.padForm.choose,
        choices = Pad.list(values, function()
            return self.place
        end, function(key)
            -- The list stays as it is while the choice runs through it.
            local places = self.places
            self:choosePlace(key)
            self.places = places
            self:refresh()
        end),
        about = raid and L.padForm.raidAbout or L.padForm.dungeonAbout,
    }
end

function Form:durationRow()
    local field, values = self.fields.duration, {}
    local minutes = tonumber(field:GetText()) or 0
    for index, value in ipairs(durations) do
        values[index] = { value, Words.lasting(value) }
    end
    local function set(value)
        field:SetText(tostring(value))
        self:refresh()
    end
    return {
        key = "duration",
        name = L.calendarFactDuration,
        value = Words.lasting(minutes),
        turn = function(step)
            set(math.max(quarter, math.min(999, minutes + step * quarter)))
        end,
        choices = Pad.list(values, function()
            return minutes
        end, set),
    }
end

-- How many of each role, and of everybody: the ones of CalendarForm between their
-- two bounds.
function Form:seatRows(rows)
    local counts = self.counts
    rows[#rows + 1] = { title = L.calendarSeats }
    for _, quota in ipairs(quotas) do
        local key = quota[2]
        rows[#rows + 1] = {
            key = key,
            name = L.calendarRoles[quota[1]],
            value = tostring(counts[key]),
            turn = function(step)
                counts[key] = math.max(0, math.min(counts.capacity, counts[key] + step))
                self:refresh()
            end,
            about = L.padForm.seatsAbout,
        }
    end
    rows[#rows + 1] = {
        key = "capacity",
        name = L.padForm.everybody,
        value = tostring(counts.capacity),
        turn = function(step)
            counts.capacity =
                Event.stepCapacity(self.kindChoice, counts.capacity, step, Event.reserved(counts))
            self:refresh()
        end,
        about = L.padForm.capacityAbout,
    }
end

function Form:closingRow()
    local values, known = {}, false
    for index, before in ipairs(closings) do
        known = known or before == self.before
        values[index] = { before, L.padForm.closings[index] }
    end
    local shown = L.padForm.closingOther
    for _, value in ipairs(values) do
        shown = value[1] == self.before and value[2] or shown
    end
    if not known then
        values[#values + 1] = { self.before, L.padForm.closingOther }
    end
    return {
        key = "closing",
        name = L.padForm.closing,
        value = shown,
        choices = Pad.list(values, function()
            return self.before
        end, function(before)
            self.before = before
            self:refresh()
        end),
        about = L.padForm.closingAbout,
    }
end

-- Who helps to run it: a member, found by name.
function Form:assistantRow()
    local field, roster = self.fields.assistant, self.view.core.roster
    local name = wordsOf(field)
    return {
        key = "assistant",
        name = L.calendarAssistant,
        value = name ~= "" and Widgets.display(name) or L.padForm.nobody,
        verb = L.gamepadPage.choose,
        press = function()
            local rows = {}
            for guid, member in pairs(roster.members) do
                if member.target and guid ~= self.view.core.character then
                    rows[#rows + 1] = { id = guid, name = member.target, detail = member.className }
                end
            end
            self.zonePicker:open(L.calendarAssistant, function(query)
                local found = { unpack((addon.NameCatalog.results(rows, query))) }
                if query == "" then
                    table.insert(found, 1, { name = L.padForm.nobody, none = true })
                end
                return found
            end, function(row)
                field:SetText(row.none and "" or row.name)
                self:refresh()
            end)
        end,
        about = L.padForm.assistantAbout,
    }
end

local function levelRow(self, key, name)
    return Pad.levelRow(self.fields[key], key, name, function()
        self:refresh()
    end)
end

function Form:repeatRows(rows)
    local patterns = { { 0, L.calendarPatternNever } }
    for index, pattern in ipairs(Event.patterns) do
        patterns[index + 1] = { index, L.calendarPatterns[pattern] }
    end
    local pattern = self.patternIndex or 0
    rows[#rows + 1] = {
        key = "pattern",
        name = L.calendarPattern,
        value = patterns[pattern + 1][2],
        choices = Pad.list(patterns, function()
            return pattern
        end, function(index)
            self.patternIndex = index > 0 and index or nil
            self:refresh()
        end),
        about = pattern > 0 and Mouse.patternLabel(Event.patterns[pattern], self.start:value()) or nil,
    }
    if pattern > 0 then
        rows[#rows + 1] = {
            key = "count",
            name = L.calendarRepeats,
            value = tostring(self.repeatCount),
            turn = function(step)
                self.repeatCount = math.max(2, math.min(#self.previewChips, self.repeatCount + step))
                self:refresh()
            end,
        }
    end
end

function Form:nameRows(rows)
    for _, entry in ipairs({ { "title", L.calendarTitle }, { "location", L.calendarLocation } }) do
        rows[#rows + 1] = { key = entry[1], name = entry[2], field = self.fields[entry[1]] }
    end
end

function Form:rows(at)
    local rows, placed = {}, Plan.hasPlace(self.kindChoice)
    if not self.record then
        local kinds = {}
        for index, kind in ipairs(self.kinds) do
            kinds[index] = { kind, L.calendarKinds[kind] }
        end
        rows[1] = {
            key = "kind",
            name = L.calendarActivity,
            value = L.calendarKinds[self.kindChoice],
            choices = Pad.list(kinds, function()
                return self.kindChoice
            end, function(kind)
                self:chooseKind(kind)
                self:refresh()
            end),
        }
    end
    if placed then
        rows[#rows + 1] = self:placeRow()
    else
        self:nameRows(rows)
    end
    if self.kindChoice == "raid" and self.place then
        local count = self.raidCount or Reserves.advised(self.place)
        rows[#rows + 1] = {
            key = "reserves",
            name = L.reserves.count,
            value = count > 0 and tostring(count) or L.padForm.none,
            turn = function(step)
                self.raidCount = math.max(0, math.min(Reserves.maximum, count + step))
                self:refresh()
            end,
            about = L.reserves.advised:format(Reserves.advised(self.place)),
        }
    end
    local function changed()
        self:refresh()
    end
    rows[#rows + 1] = Pad.dayRow(self.start, at, self.dates)
    rows[#rows + 1] = Pad.hourRow(self.start, changed)
    rows[#rows + 1] = self:durationRow()
    rows[#rows + 1] = {
        key = "note",
        name = L.padForm.note,
        field = self.fields.description,
        about = L.padForm.noteAbout,
    }
    self:seatRows(rows)
    rows[#rows + 1] = { title = L.calendarMore }
    if placed then
        self:nameRows(rows)
    end
    if not self.record then
        self:repeatRows(rows)
    end
    rows[#rows + 1] = self:closingRow()
    rows[#rows + 1] = self:assistantRow()
    rows[#rows + 1] = levelRow(self, "minimum", L.calendarMinimum)
    rows[#rows + 1] = levelRow(self, "maximum", L.calendarMaximum)
    return rows
end

-- The event as the guild will see it. Returns also what is wrong with its dates.
function Form:summary(at)
    local counts, start = self.counts, self.start:value()
    local title, place = wordsOf(self.fields.title), wordsOf(self.fields.location)
    local facts, seats = {}, {}
    for _, quota in ipairs(quotas) do
        if counts[quota[2]] > 0 then
            seats[#seats + 1] = counts[quota[2]] .. " " .. L.calendarRoles[quota[1]]
        end
    end
    facts[1] = { L.calendarFactDuration, Words.lasting(tonumber(self.fields.duration:GetText()) or 0) }
    facts[2] = {
        L.calendarSeats,
        counts.capacity .. (seats[1] and "  (" .. table.concat(seats, ", ") .. ")" or ""),
    }
    if place ~= "" and place ~= title then
        facts[#facts + 1] = { L.calendarLocation, Widgets.display(place) }
    end
    local levels = Words.levels({
        minimum = tonumber(self.fields.minimum:GetText()) or 0,
        maximum = tonumber(self.fields.maximum:GetText()) or 0,
    })
    if levels then
        facts[#facts + 1] = { L.calendarFactLevel, levels }
    end
    local parts, problem
    if not self.record and self.patternIndex then
        local pattern = Event.patterns[self.patternIndex]
        local dates = start
            and Mouse.previewDates(start, self:cutoffValue(start), pattern, self.repeatCount, at)
        local rows = {}
        for index, row in ipairs(dates or {}) do
            rows[index] =
                { "calendar", Words.sentence(Words.shortDate(Date.midnight(Date.toRome(row.start)), at)) }
        end
        parts = rows[1] and { { L.calendarPreviewCaption, rows, 2 } } or nil
        problem = not dates and L.calendarPreviewInvalid or nil
    end
    return {
        title = title ~= "" and Widgets.display(title) or L.calendarKinds[self.kindChoice] or "",
        text = start and Words.sentence(Words.moment(start)) or L.calendarInvalidDate,
        facts = facts,
        parts = parts,
    },
        problem
end

--- Draws the rows in place of the fields of the mouse (Mouse.refresh ends here).
function Form:layout()
    local at, view = self.view.core.platform:serverTime(), self.view
    if not at or not self.kindChoice or not self.start.civilDay then
        return
    end
    local summary, problem = self:summary(at)
    local missing
    if Plan.hasPlace(self.kindChoice) and wordsOf(self.fields.title) == "" then
        missing = self.kindChoice == "raid" and L.calendarPickRaid or L.calendarPickDungeon
    end
    self.pad:draw({
        title = self.record and L.calendarEdit or L.calendarNew,
        text = self.record and L.padForm.eventEdit or L.padForm.eventNew,
        subject = view:subjectOf({
            kind = self.kindChoice,
            title = wordsOf(self.fields.title),
            location = wordsOf(self.fields.location),
        }),
        rows = self:rows(at),
        summary = summary,
        problem = problem,
        answer = view.message and L[view.message],
        gold = {
            self.record and L.calendarSaveChanges or L.calendarSave,
            function()
                self:save()
            end,
            missing,
        },
    })
end

--- The first thing to choose: where, or when once that is known.
function Form:begin()
    self.pad:begin(Plan.hasPlace(self.kindChoice) and not self.place and "place" or "day")
end

function View:buildForm()
    self.form = Form.new(self)
end

function View:openForm(record, day)
    addon.CalendarView.openForm(self, record, day)
    if self.screen == "form" then
        self.form:begin()
    end
end

function View:plan(key, back, day)
    self.planned = true
    addon.CalendarView.plan(self, key, back, day)
    self.planned = nil
    if self.screen == "form" then
        self.form:begin()
    end
end
