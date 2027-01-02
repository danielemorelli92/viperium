local _, addon = ...
-- Gilda › Raid di gilda, with a date: of who is in the roster, how many can enter the
-- raid that evening, who has not the item it asks for and who has already begun it
-- with others. What each one says of itself is EntryShare.lua; here it is put in words,
-- for the page of the mouse and for the one of the joystick, and drawn in three boxes.
-- Nobody is guessed: who has said nothing is counted apart.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.raidEntry
local Share, Date, Words = addon.EntryShare, addon.CalendarDate, addon.CalendarWords
local Entry = {}
Entry.__index = Entry
addon.GoalsEntry = Entry

local headHeight, inset, gap, boxHeight, rowHeight = 30, 16, 14, 58, 46
local line = Theme.textLine

local tones = { free = colors.successText, busy = colors.dangerText, lacks = colors.goldTitle }
local answerTones = {
    C = colors.successText,
    W = colors.goldTitle,
    U = colors.goldTitle,
    R = colors.goldTitle,
}

-- In words --------------------------------------------------------------------------

--- "mer 27".
function Entry.day(at)
    local _, _, day, _, _, weekday = Date.parts(Date.toRome(at))
    return ("%s %d"):format(L.calendarWeekdays[weekday]:lower(), day)
end

--- What has happened in a raid that somebody has already begun: "già uccisa".
function Entry.begun(raid)
    return texts.begun[raid] or texts.begun.other
end

--- The one thing to know of a member before a raid, and its color: who said no, then
--- the raid already begun, the item that is missing, the answer. `state` is the one of
--- EntryShare.state, `known` whether anybody has said anything.
function Entry.line(raid, state, answer, known)
    if answer and answer.status == "N" then
        return L.calendarStates.N, colors.muted
    elseif state and state.state == "busy" then
        return texts.untilDay:format(Entry.begun(raid), Entry.day(state.til)), tones.busy
    elseif state and state.state == "lacks" then
        return texts.steps[state.done == 1 and 1 or 2]:format(state.done, state.total), tones.lacks
    elseif answer then
        return L.calendarStates[answer.status] or "", answerTones[answer.status] or colors.muted
    elseif known and state and state.state == "unknown" then
        return texts.unknown, colors.muted
    end
    return L.roster.silent, colors.goldTitle
end

--- "oggi", "sabato", or "sabato 23 gennaio" from a week on.
function Entry.evening(start, at)
    local day = Date.midnight(Date.toRome(start))
    local away = (day - Date.midnight(Date.toRome(at))) / Date.day
    if away >= 0 and away < 7 then
        return L.calendarAway[away] or L.calendarWeekdayNames[select(6, Date.parts(day))]
    end
    return Words.date(day)
end

-- How many were counted, then who does not come and of how many nothing is known.
local function counted(tally, ready, guests)
    local parts = { guests > 0 and texts.guests:format(ready, guests) or texts.ready:format(ready) }
    if tally.no > 0 then
        parts[#parts + 1] = Widgets.counted(texts.no, tally.no)
    end
    if tally.unknown > 0 then
        parts[#parts + 1] = Widgets.counted(texts.silent, tally.unknown)
    end
    return table.concat(parts, ", ")
end

-- The boxes: { count, title, text, color }.
local function boxesOf(raid, tally)
    local key = Share.personal[raid]
    local free = key and (tally.weeks and texts.freeBoth or texts.freeItem) or texts.freeWeek
    local boxes = { { tally.free, Widgets.counted(texts.free, tally.free), free, tones.free } }
    if key then
        boxes[#boxes + 1] = { tally.lacks, texts.lacks, texts.lacksInfo, tones.lacks }
    elseif tally.items then
        local color = tally.items > 0 and tones.free or tones.lacks
        boxes[#boxes + 1] = { tally.items, texts.items, texts.itemsInfo, color }
    end
    if tally.weeks then
        local info = texts.busyInfo[raid] or texts.busyInfo.other
        boxes[#boxes + 1] = { tally.busy, Widgets.counted(texts.busy, tally.busy), info, tones.busy }
    end
    return boxes
end

--- All there is to say of a raid to come (an entry of Squads:upcoming). `rows` are the
--- members of the roster. Returns:
---   answers, guests  the answers by member and who answered from outside the roster
---   states, known    what each one can do (EntryShare.state), whether anybody said it
---   places           for each role { count, quota, lack }: who comes and can enter
---   title, count, boxes  for the three boxes; only when `known`
function Entry.read(core, entry, rows, at)
    local event, raid = entry.event, entry.raid
    local found = { raid = raid, answers = {}, guests = {}, places = {} }
    local listed, people, ready = {}, {}, 0
    for _, row in ipairs(rows) do
        listed[row.guid] = true
        if row.ready then
            people[#people + 1], ready = row, ready + 1
        end
    end
    local seats = core.calendar:lineup(entry.record, at)
    for _, seat in ipairs(seats) do
        found.answers[seat.guid] = seat
        local member = core.roster.members[seat.guid]
        -- Who says no from outside the roster is of no use here.
        if member and not listed[seat.guid] and seat.status ~= "N" then
            local guest =
                { guid = seat.guid, member = member, evenings = 0, roles = seat.role or "", ready = true }
            found.guests[#found.guests + 1] = guest
            people[#people + 1] = guest
        end
    end
    local tally = Share.tally(core, people, raid, event.start, found.answers)
    found.tally, found.states = tally, tally.byGuid
    found.known = tally.free + tally.busy + tally.lacks > 0
    local quotas = addon.CalendarEvent.quotas(event)
    for _, role in ipairs(addon.CalendarEvent.roles) do
        found.places[role] = { count = 0, quota = quotas[role] }
    end
    for _, seat in ipairs(seats) do
        local state, place = tally.byGuid[seat.guid], found.places[seat.role]
        local stays = state and (state.state == "busy" or state.state == "lacks")
        if place and seat.status == "C" and core.roster.members[seat.guid] and not stays then
            place.count = place.count + 1
        end
    end
    for _, place in pairs(found.places) do
        place.lack = math.max(0, place.quota - place.count)
    end
    if found.known then
        found.title = texts.title:format(Entry.evening(event.start, at))
        found.count = counted(tally, ready, #found.guests)
        found.boxes = boxesOf(raid, tally)
    end
    return found
end

--- Asks, in the background, for the profiles of the roster that never arrived or are old.
function Entry.request(core, rows)
    local guids = {}
    for _, row in ipairs(rows) do
        guids[#guids + 1] = row.ready and row.guid or nil
    end
    core.profiles:requestOld(guids)
end

--- Of a role: "1 su 2", and "ne manca 1" when places are kept for it.
function Entry.place(place)
    if place.quota == 0 then
        return tostring(place.count), ""
    end
    return L.goalsOf:format(place.count, place.quota),
        place.lack == 0 and L.goalsSeatsFull
            or place.lack == 1 and L.goalsSeatsOne
            or L.goalsSeatsMissing:format(place.lack)
end

-- The boxes ---------------------------------------------------------------------------

function Entry.new(parent)
    local self = setmetatable({ frame = CreateFrame("Frame", nil, parent), boxes = {} }, Entry)
    self.title = Theme.blockTitle(self.frame, "")
    self.title:SetPoint("TOPLEFT")
    self.count = Theme.text(self.frame, "meta", colors.secondary)
    self.count:SetWordWrap(true)
    return self
end

function Entry:box(index)
    local box = self.boxes[index]
    if not box then
        box = CreateFrame("Frame", nil, self.frame)
        Theme.roundBox(box, colors.surface, colors.divider, boxHeight)
        box.number = line(box, "banner", colors.text)
        box.number:SetPoint("LEFT", inset, 0)
        box.name = line(box, "bar", colors.text)
        box.info = Theme.text(box, "meta", colors.secondary)
        box.info:SetJustifyH("LEFT")
        box.info:SetWordWrap(true)
        box.info:SetMaxLines(2)
        self.boxes[index] = box
    end
    return box
end

--- Shows what Entry.read has found, or nothing.
function Entry:draw(found)
    self.found = found and found.boxes and found or nil
    self.frame:SetShown(self.found ~= nil)
    if not self.found then
        return
    end
    Theme.setText(self.title, found.title)
    Theme.setText(self.count, found.count)
    for index = 1, math.max(#self.boxes, #found.boxes) do
        local data = found.boxes[index]
        local box = data and self:box(index) or self.boxes[index]
        box:SetShown(data ~= nil)
        if data then
            Theme.setText(box.number, tostring(data[1]))
            box.number:SetTextColor(unpack(data[1] > 0 and data[4] or colors.muted))
            Theme.setText(box.info, data[3])
        end
    end
end

--- Lays the boxes out in `width`, side by side when there is room; the height they take.
--- In a narrow window the name is written smaller and the rest goes on a second line.
function Entry:arrange(width)
    local many = #self.found.boxes
    local abreast = width >= 560
    local each = abreast and math.floor((width - (many - 1) * gap) / many) or width
    local height, second, style = abreast and boxHeight or rowHeight, 0, "bar"
    for index = 1, many do
        local box = self.boxes[index]
        local left = math.max(52, math.ceil(Theme.textWidth(box.number, 14)) + inset + 14)
        box.room = each - left - inset
        box.name:SetPoint("TOPLEFT", left, abreast and -11 or -6)
        box.name:SetWidth(box.room)
        style = Theme.fitText(box.name, self.found.boxes[index][2], style, box.room)
        box.info:SetPoint("TOPLEFT", left, abreast and -33 or -26)
        box.info:SetWidth(box.room)
        second = math.max(second, math.ceil(box.info:GetStringHeight() or 0) - 14)
    end
    height = height + second
    -- The count beside the title, or under it where there is no room.
    local title = math.ceil(Theme.textWidth(self.title, 8)) + 16
    local words = math.ceil(Theme.textWidth(self.count, 6)) + 2
    local beside = title + words <= width
    self.count:ClearAllPoints()
    self.count:SetWidth(beside and words or width)
    self.count:SetJustifyH(beside and "RIGHT" or "LEFT")
    self.count:SetPoint(beside and "TOPRIGHT" or "TOPLEFT", 0, beside and -5 or -headHeight + 4)
    local top = headHeight + (beside and 0 or math.ceil(self.count:GetStringHeight() or 14) + 6)
    for index = 1, many do
        local box = self.boxes[index]
        -- All of them in the size of the longest.
        Theme.fitText(box.name, self.found.boxes[index][2], style, box.room)
        box:SetSize(each, height)
        box:ClearAllPoints()
        box:SetPoint(
            "TOPLEFT",
            abreast and (index - 1) * (each + gap) or 0,
            -top - (abreast and 0 or (index - 1) * (height + 8))
        )
    end
    local total = top + (abreast and height or many * (height + 8) - 8)
    self.frame:SetSize(width, total)
    return total
end
