local _, addon = ...
local L, Theme, Widgets, Parts = addon.L, addon.Theme, addon.Widgets, addon.PadParts
local Gathering, Spots, WorldMap = addon.GatheringMapView, addon.SourceMapView, addon.WorldMap
local colors, line = Theme.colors, Parts.line
local words = L.padMap

-- A map of the world with the joystick, over the whole page: the zones turned by LB
-- and RB, the map as large as it can be, and beside it the chosen place with the
-- golden button that leads there. What the maps hold, and how it is drawn, is of
-- GatheringMapView.lua («Dove farmare») and of SourceMapView.lua (where a piece
-- comes from); here there is only another room around them.
local Map = {}
addon.PadMap = Map

local margin, headHeight, zoneHeight, between, padding = 44, 62, 46, 28, 22

--- Whether the joystick is in the window, on the whole screen.
function Map.wanted()
    local ui = addon.GameWindows.ui
    return addon.GamepadWheel.mode == "page"
        and ui ~= nil
        and ui.stage ~= nil
        and ui:onScreen()
        and addon.GamepadPage.ui == ui
end

--- No map of these is open: without the joystick nothing here could close it.
function Map.close()
    for _, own in ipairs({ Map.spots or false, Map.gathering and Map.gathering.room or false }) do
        if own then
            own.frame:Hide()
        end
    end
end

-- The room: { frame, title, zones, canvas, marks, panel }.
local function room(onZone)
    local ui = addon.GameWindows.ui
    local frame = CreateFrame("Frame", nil, ui.frame)
    frame:Hide()
    frame:SetAllPoints()
    frame:SetFrameLevel((ui.frame:GetFrameLevel() or 1) + 120)
    frame:EnableMouse(true)
    Theme.overPages(frame)
    Theme.rectangle(frame, colors.window, "BACKGROUND"):SetAllPoints()
    frame.signed = true
    function frame.stepBack()
        frame:Hide()
    end
    -- With the window it goes away, and it does not come back with it.
    frame:SetScript("OnHide", function()
        frame:Hide()
    end)
    local self = { frame = frame, ui = ui, platform = ui.core.platform }
    self.title = line(frame, "padLarge", colors.goldBright)
    self.title:SetPoint("TOPLEFT", margin, -16)
    self.zones = Parts.names(frame, self.platform, zoneHeight, onZone, true)
    self.zones:ClearAllPoints()
    self.zones:SetPoint("TOPLEFT", margin, -headHeight)
    self.canvas = CreateFrame("Frame", nil, frame)
    self.canvas:SetPoint("TOPLEFT", margin, -headHeight - zoneHeight)
    self.marks = CreateFrame("Frame", nil, self.canvas)
    self.marks:SetAllPoints()
    self.marks:SetFrameLevel((self.canvas:GetFrameLevel() or 1) + 2)
    Theme.roundMap(self.canvas, self.marks)
    local panel = CreateFrame("Frame", nil, frame)
    Theme.roundGround(panel, colors.surface)
    panel:SetPoint("TOPRIGHT", -margin, -headHeight)
    panel:SetPoint("BOTTOMLEFT", self.canvas, "BOTTOMRIGHT", between, 0)
    self.panel = panel
    -- What lives in an area can take two lines.
    self.name = line(panel, "padHead", colors.goldTitle)
    self.name:SetWordWrap(true)
    self.name:SetMaxLines(2)
    self.facts = addon.PadFacts.new(panel)
    self.gold = Parts.signed(panel, "primary", "PAD3", function()
        self.onGold()
    end)
    self.gold:SetPoint("BOTTOMLEFT", padding, padding)
    self.world = Theme.actionButton(panel, "secondary", words.world, 100, function()
        self.onWorld()
    end, Parts.button)
    Theme.buttonFont(self.world, "padBody")
    self.world:SetPoint("BOTTOMLEFT", padding, padding + Parts.button + 10)
    return self
end

-- Gives the map the size the screen leaves. Returns its width and height. The window is
-- measured, which was on screen before this room.
local function measure(self)
    local across = self.ui.frame:GetWidth() or 0
    local down = (self.ui.frame:GetHeight() or 0) - headHeight - zoneHeight - 14
    local width = math.floor(math.min(down * 1.5, across * 0.64))
    local height = math.floor(width * 2 / 3)
    self.canvas:SetSize(width, height)
    self.across, self.wide, self.tall = across - 2 * margin, width, height + zoneHeight
    self.inner = math.floor(self.across - width - between - 2 * padding)
    return width, height
end

-- The zones over the map and what the panel says of the chosen place. `buttons` says how
-- many stand under it.
local function write(self, data, buttons)
    addon.PadFacts.fit(self.title, data.title, self.across)
    self.zones:set(data.zones, data.at, self.wide)
    local y = (data.top or 0) + padding - 4
    self.name:SetPoint("TOPLEFT", padding, -y)
    self.name:SetWidth(self.inner)
    Theme.setText(self.name, data.name)
    y = y + math.ceil(self.name:GetStringHeight() or 22) + 12
    local floor = self.tall - buttons * (Parts.button + 10) - padding
    self.facts:write(data, padding, y, self.inner, floor)
    Parts.write(self.platform, self.gold, data.gold)
    Theme.fitText(self.gold.label, data.gold, "padHead", self.inner - Parts.picture - 40)
    for _, button in ipairs({ self.gold, self.world }) do
        button:SetWidth(self.inner)
    end
    self.world:SetShown(WorldMap.available(self.platform))
end

-- Dove farmare -----------------------------------------------------------------------

-- The map of GatheringMapView.lua in this room: `present` works out the zones and the
-- areas, and comes back to `draw`.
local Farm = setmetatable({}, { __index = Gathering })
Farm.__index = Farm

local function buildFarm(ui)
    local self = setmetatable({ core = ui.core, dots = {}, steps = {}, areas = {}, tiles = {} }, Farm)
    self.room = room(function(map)
        self.map, self.target = map, nil
        self:present()
    end)
    self.canvas, self.marks = self.room.canvas, self.room.marks
    self.player = Theme.disc(self.marks, 15, colors.shaman, "OVERLAY", 6)
    local panel = self.room.panel
    self.bar = Parts.names(panel, ui.core.platform, zoneHeight, function(index)
        self.target = index
        self:draw()
    end)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPLEFT", padding, -10)
    self.switch = Theme.actionButton(panel, "secondary", "", 100, function()
        local mode = self.goal.mode == "rank" and "gold" or "rank"
        local advisor = addon.GatheringAdvisor
        if advisor.zones(self.core, advisor.goal(self.core, self.skill, mode, self.item))[1] then
            self.mode, self.map, self.target = mode, nil, nil
            self:present()
        end
    end, Parts.button)
    Theme.buttonFont(self.switch, "padBody")
    self.switch:SetPoint("BOTTOMLEFT", self.room.world, "TOPLEFT", 0, 10)
    self.room.onGold = function()
        self:lead()
    end
    self.room.onWorld = function()
        local area = self.route.areas[self.target]
        self.room.frame:Hide()
        WorldMap.open(ui.core.platform, self.map, area.x * 100, area.y * 100, self:areaName(self.target))
    end
    local elapsed = 0
    self.room.frame:SetScript("OnUpdate", function(_, passed)
        elapsed = elapsed + passed
        if elapsed >= 0.5 then
            elapsed = 0
            self:follow()
        end
    end)
    return self
end

function Farm.areaName(_, index)
    return L.gatherMapArea:format(index)
end

function Farm:follow()
    local x, y = self:position()
    self.player:SetShown(x ~= nil and self.route ~= nil)
    if x and self.route then
        self:put(self.player, x, y)
    end
end

-- The small window goes on from here, on the chosen area, while the player gathers.
function Farm:lead()
    local ui, request = self.room.ui, { skill = self.skill, item = self.item, map = self.map }
    local mode, target = self.goal.mode, self.target
    self.room.frame:Hide()
    WorldMap.makeRoom()
    ui.gatheringMap = ui.gatheringMap or Gathering.new(self.core)
    local small = ui.gatheringMap
    if small:open(request) then
        small.small = true
        small.mode, small.map = mode, self.map
        -- The same areas in the same order, whatever the player walked meanwhile.
        small:present()
        small.route = self.route
        small:draw()
        small:reach(target)
    end
end

function Farm:draw()
    local own, goal, zone, route = self.room, self.goal, self.zone, self.route
    self.mapWidth, self.mapHeight = measure(own)
    local creature, names, at = self.skill == 393, {}, 1
    for index, entry in ipairs(self.zones) do
        names[index] = { entry.map, Widgets.display(Gathering.zoneName(self.core.platform, entry.map)) }
        at = entry.map == self.map and index or at
    end
    self.target = self.target or 1
    local areas = {}
    for index in ipairs(route.areas) do
        areas[index] = { index, self:areaName(index) }
    end
    self.bar:set(areas, self.target, own.inner)
    local area = route.areas[self.target]
    local state = zone.above and L.gatherMapAbove
        or zone.here and L.gatherMapHere
        or at == 1 and L.gatherMapBest
    local lap = #areas == 1 and L.gatherMapOneArea
        or creature and L.gatherMapHerds:format(#areas)
        or L.gatherMapLoop:format(#areas, route.minutes)
    local facts = { { words.places, tostring(area.places) } }
    if creature and zone.low then
        table.insert(facts, 1, { words.levels, zone.low .. "–" .. zone.high })
    end
    if state then
        table.insert(facts, 1, { words.zone, state })
    end
    local turns = goal.canRise and self.item == nil
    write(own, {
        title = L.gatherMapTitle:format(L.gatherMapSkills[self.skill]),
        zones = names,
        at = at,
        top = zoneHeight,
        name = Gathering.named(area.names, creature),
        note = lap .. ".",
        facts = facts,
        gold = words.lead,
    }, turns and 3 or 2)
    self.switch:SetShown(turns)
    Theme.setText(self.switch, goal.mode == "rank" and words.gold or words.rank)
    self.switch:SetWidth(own.inner)
    self:presentArt()
    self:presentMarks()
    -- LT and RT go from one to the next, in the order of the lap.
    for _, mark in ipairs(self.areas) do
        mark.hit:EnableMouse(false)
    end
    self:follow()
end

--- «Dove farmare» for a request of UI:openGathering. Returns whether it has a place.
function Map.farm(request)
    local ui = addon.GameWindows.ui
    Map.gathering = Map.gathering or buildFarm(ui)
    local self = Map.gathering
    local goal = addon.GatheringAdvisor.goal(self.core, request.skill, nil, request.item)
    if not addon.GatheringAdvisor.zones(self.core, goal)[1] then
        return false
    end
    self.skill, self.item, self.map = request.skill, request.item, request.map
    self.mode, self.target = nil, nil
    Map.close()
    self.room.frame:Show()
    self:present()
    return true
end

-- Where a piece comes from -----------------------------------------------------------

local function buildSpots(ui)
    local view
    local own = room(function(map)
        view.map = map
        Map.drawSpots()
    end)
    view = Spots.new(own.frame, ui.core.platform)
    -- Its points and its player on the map of the room.
    view.canvas, view.marks = own.canvas, own.marks
    own.view = view
    own.onGold = function()
        local point = addon.ItemSources.crowded(view.points)
        own.frame:Hide()
        WorldMap.lead(own.platform, view.map, point[1] * 100, point[2] * 100, own.label)
        WorldMap.makeRoom()
    end
    own.onWorld = function()
        own.frame:Hide()
        own.onOpen(own.how, view.map)
    end
    local elapsed = 0
    own.frame:SetScript("OnUpdate", function(_, passed)
        elapsed = elapsed + passed
        if elapsed >= 0.5 then
            elapsed = 0
            view:follow()
        end
    end)
    return own
end

function Map.drawSpots()
    local own = Map.spots
    local view = own.view
    view.across, view.down = measure(own)
    view:present()
    local names, at = {}, 1
    for index, place in ipairs(view.places) do
        names[index] = { place.map, view:zoneName(place.map) }
        at = place.map == view.map and index or at
    end
    local many = #view.points > 1
    write(own, {
        title = own.label,
        zones = names,
        at = at,
        name = view:zoneName(view.map),
        note = many and (view.rare and words.rare or words.many) or words.one,
        facts = { { words.places, tostring(#view.points) } },
        gold = words.lead,
    }, 2)
    view:follow()
end

--- Opens what SourceMapView.window does; `onOpen(how, map)` opens the map of the game.
function Map.source(title, how, places, map, onOpen)
    Map.spots = Map.spots or buildSpots(addon.GameWindows.ui)
    local own = Map.spots
    own.label, own.how, own.onOpen = title, how, onOpen
    own.view.map = map
    Map.close()
    own.frame:Show()
    own.view:set(places, how.rare)
    own.view.frame:Hide()
    Map.drawSpots()
end
