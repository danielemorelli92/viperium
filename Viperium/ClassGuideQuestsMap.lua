local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- The map of a class quest in Guida di classe › Missioni: the zone as the client
-- draws it, with a numbered mark for each step. Dark marks are people, red
-- ones where the quest is done; the steps to do now are lit.
local Map = {}
Map.__index = Map
addon.ClassGuideQuestsMap = Map

local widest, shape = 640, 668 / 1002
local markSize, near = 24, 4

--- The places of the steps, by zone: { map, marks = { { x, y, entries } } } in the
--- order they are met. An entry is { step, work, name }. Marks on the same
--- spot are one.
function Map.zones(steps)
    local zones, byMap = {}, {}
    local function add(place, step, work, name)
        if not place or not place.map or not place.x then
            return
        end
        local zone = byMap[place.map]
        if not zone then
            zone = { map = place.map, marks = {}, steps = {} }
            byMap[place.map] = zone
            zones[#zones + 1] = zone
        end
        zone.steps[step] = true
        local mark
        for _, other in ipairs(zone.marks) do
            local x, y = other.x - place.x, other.y - place.y
            if x * x + y * y < near * near then
                mark = other
                break
            end
        end
        if not mark then
            mark = { x = place.x, y = place.y, entries = {} }
            zone.marks[#zone.marks + 1] = mark
        end
        mark.entries[#mark.entries + 1] = { step = step, work = work, name = name }
    end
    for index, step in ipairs(steps) do
        for _, id in ipairs(addon.ClassGuideQuests.ids(step)) do
            local places = addon.QuestPlaces.all(id)
            local start, finish = places and places.start, places and places.finish
            if start then
                add(start, index, false, start.npc or L.classQuestTake)
            end
            for _, place in ipairs(places and places.work or {}) do
                add(place, index, true, place.npc or L.classQuestWork)
            end
            if finish and finish ~= start then
                add(finish, index, false, finish.npc or L.classQuestGive)
            end
        end
        for _, pin in ipairs(step.pins or {}) do
            add({ map = pin[1], x = pin[2], y = pin[3] }, index, true, pin[4])
        end
    end
    return zones
end

function Map.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    Theme.rectangle(pane, colors.well):SetAllPoints()
    local canvas = CreateFrame("Frame", nil, pane)
    canvas:SetPoint("TOPLEFT", 1, -1)
    -- Above the tiles, so that their order never hides a mark.
    local marks = CreateFrame("Frame", nil, pane)
    marks:SetAllPoints(canvas)
    marks:SetFrameLevel((canvas:GetFrameLevel() or 1) + 3)
    Theme.outline(marks, colors.frame)
    local self = setmetatable({ pane = pane, canvas = canvas, over = marks, tiles = {}, marks = {} }, Map)
    pane.map = self
    return self
end

local function showMark(mark)
    local rows = {}
    for _, entry in ipairs(mark.place.entries) do
        rows[#rows + 1] = {
            L.classQuestStep:format(entry.step),
            (entry.work and L.classQuestMarkWork or "%s"):format(entry.shown),
        }
    end
    rows[#rows + 1] = L.classQuestMarkOpen
    Theme.showTooltip(mark, mark.zone, rows)
end

function Map:mark(index)
    local mark = self.marks[index]
    if not mark then
        mark = CreateFrame("Button", nil, self.over)
        mark:SetSize(markSize, markSize)
        mark.ring = Theme.disc(mark, markSize, colors.frame, "BORDER", 0)
        mark.ring:SetPoint("CENTER")
        mark.fill = Theme.disc(mark, markSize - 4, colors.backdrop, "BORDER", 1)
        mark.fill:SetPoint("CENTER")
        mark.number = Theme.text(mark, "chip", colors.goldBright)
        mark.number:SetPoint("CENTER")
        mark.number:SetWordWrap(false)
        mark:SetScript("OnEnter", showMark)
        mark:SetScript("OnLeave", Theme.hideTooltip)
        mark:SetScript("OnClick", function(control)
            local place = control.place
            if not self.platform:inCombat() then
                addon.WorldMap.open(self.platform, self.zone, place.x, place.y, place.entries[1].shown)
            end
        end)
        self.marks[index] = mark
    end
    return mark
end

--- Shows a zone of Map.zones; `states` are the rows of ClassGuideQuests.progress.
--- Returns the height.
function Map:set(platform, zone, name, states, room)
    local width = math.min(widest, room) - 2
    local height = math.floor(width * shape)
    self.platform, self.zone = platform, zone.map
    self.canvas:SetSize(width, height)
    self.pane:SetSize(width + 2, height + 2)
    self.hasArt = addon.MapArt.paint(platform, zone.map, self.canvas, self.tiles, width, height, "ARTWORK")
    for index, place in ipairs(zone.marks) do
        local mark = self:mark(index)
        local step, work, now, done, numbers, seen = nil, true, false, true, {}, {}
        for _, entry in ipairs(place.entries) do
            local state = states[entry.step].state
            entry.shown = addon.Widgets.display(addon.GameNames.npc(entry.name))
            local open = state == "offer" or state == "active" or state == "ready"
            now, done = now or open, done and state == "done"
            step = step or (open or state ~= "done") and entry.step
            work = work and entry.work
            if not seen[entry.step] then
                seen[entry.step] = true
                numbers[#numbers + 1] = entry.step
            end
        end
        -- The number of what is left to do here, and that there is more.
        local text = tostring(step or numbers[#numbers]) .. (#numbers > 1 and "+" or "")
        mark.place, mark.zone, mark.now = place, name, now
        mark.ring:SetVertexColor(unpack(now and colors.goldBright or done and colors.success or colors.frame))
        mark.fill:SetVertexColor(unpack(work and colors.badge or colors.backdrop))
        mark.number:SetTextColor(
            unpack(now and colors.goldBright or done and colors.successText or colors.text)
        )
        Theme.setText(mark.number, text)
        local size = now and markSize + 6 or markSize
        mark:SetSize(size, size)
        mark.ring:SetSize(size, size)
        mark.fill:SetSize(size - 4, size - 4)
        mark:SetFrameLevel((self.over:GetFrameLevel() or 1) + (now and 3 or 1))
        mark:ClearAllPoints()
        mark:SetPoint("CENTER", self.over, "TOPLEFT", place.x / 100 * width, -place.y / 100 * height)
        mark:Show()
    end
    for index = #zone.marks + 1, #self.marks do
        self.marks[index]:Hide()
    end
    return height + 2
end
