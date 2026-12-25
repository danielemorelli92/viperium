local _, addon = ...
local L, Theme, Advisor = addon.L, addon.Theme, addon.GatheringAdvisor
local Names = addon.GameNames
local colors = Theme.colors

-- "Dove farmare": the zones GatheringAdvisor puts first for the character and
-- the map of the chosen one, with its richest areas joined in a loop. The window
-- opens from Professioni and from Guidami, and shows places only while it is
-- open: Viperium marks nothing on the game's maps, apart from the pin of the
-- area the player asks to reach.
local Map = {}
Map.__index = Map
addon.GatheringMapView = Map

local WIDTH, HEIGHT = 800, 546
local SMALL_WIDTH, SMALL_HEIGHT = 372, 378
local HEADER, PAD, LIST = 32, 12, 252
local ROWS, ROW = 7, 50
local MAP_TOP = 74
local MAXIMUM_DOTS, MAXIMUM_STEPS = 260, 120
local REFRESH = 0.5

local function zoneName(platform, map)
    local name = addon.NameCatalog.zoneName(platform, map) or L.rewardProfessionZones[map]
    return name and addon.Widgets.display(name) or tostring(map)
end

local function named(names, creature)
    if not names[1] then
        return L.gatherMapFound
    end
    local shown = {}
    for index, name in ipairs(names) do
        shown[index] = creature and Names.npc(name, true) or addon.Widgets.display(name)
    end
    return table.concat(shown, ", ")
end

local function saved(core)
    local private = core.private
    local record = private and private:record()
    if not record then
        return {}
    end
    record.gatherMap = type(record.gatherMap) == "table" and record.gatherMap or {}
    return record.gatherMap
end

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function buildRow(self, index)
    local row = Theme.button(self.list, "", LIST, ROW - 4, function()
        local zone = self.zones[index]
        if zone then
            self.map, self.target = zone.map, nil
            self:present()
        end
    end)
    row.edges = Theme.outline(row, colors.divider)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 10, -7)
    row.meta = line(row, "meta", colors.muted)
    row.meta:SetPoint("BOTTOMLEFT", 10, 7)
    row.meta:SetPoint("BOTTOMRIGHT", -8, 7)
    row.chip = Theme.chip(row, "green", "")
    row.chip:SetPoint("TOPRIGHT", -6, -6)
    row.name:SetPoint("RIGHT", row.chip, "LEFT", -6, 0)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
    return row
end

function Map.new(core)
    -- The window of a rehearsal is another one: the name stays with the real.
    local title = not core.rehearsal and "ViperiumGatheringFrame" or nil
    local frame = CreateFrame("Frame", title, UIParent)
    local self = setmetatable({ core = core, frame = frame, zones = {}, dots = {}, steps = {} }, Map)
    self.areas, self.tiles, self.rows = {}, {}, {}
    local special = _G.UISpecialFrames
    if title and type(special) == "table" then
        special[#special + 1] = title
    end
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    Theme.rectangle(frame, colors.window, "BACKGROUND"):SetAllPoints()
    Theme.outline(frame, colors.frame)

    local header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:savePlace()
    end)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    self.heading = line(header, "panel", colors.goldTitle)
    self.heading:SetPoint("LEFT", PAD, 0)
    self.close = Theme.iconButton(header, "close", L.gatherMapClose, 22, function()
        frame:Hide()
    end)
    self.close:SetPoint("RIGHT", -5, 0)
    self.shrink = Theme.iconButton(header, "down", L.gatherMapShrink, 22, function()
        local state = saved(core)
        self.small = not self.small
        state.small = self.small or nil
        self:present()
    end)
    self.shrink:SetPoint("RIGHT", self.close, "LEFT", -4, 0)
    self.heading:SetPoint("RIGHT", self.shrink, "LEFT", -8, 0)

    self.modes = Theme.choices(frame, { L.gatherMapRank, L.gatherMapGold }, function(index)
        self.mode, self.item, self.map, self.target = index == 2 and "gold" or "rank", nil, nil, nil
        self:present()
    end, true, 28)
    self.modes:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    self.list = CreateFrame("Frame", nil, frame)
    self.list:SetPoint("TOPLEFT", PAD, -(HEADER + PAD + 38))
    self.list:SetSize(LIST, ROWS * ROW)
    for index = 1, ROWS do
        self.rows[index] = buildRow(self, index)
    end
    self.empty = Theme.text(frame, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", PAD, -(HEADER + PAD + 44))
    self.empty:SetPoint("TOPRIGHT", -PAD, -(HEADER + PAD + 44))
    self.empty:SetJustifyH("LEFT")
    self.empty:SetWordWrap(true)

    local canvas = CreateFrame("Frame", nil, frame)
    self.canvas = canvas
    Theme.rectangle(canvas, colors.well, "BACKGROUND"):SetAllPoints()
    -- Above the tiles, so that their order never hides a mark.
    local marks = CreateFrame("Frame", nil, canvas)
    marks:SetAllPoints()
    marks:SetFrameLevel((canvas:GetFrameLevel() or 1) + 2)
    self.marks = marks
    Theme.outline(marks, colors.frame)
    self.player = Theme.disc(marks, 11, colors.shaman, "OVERLAY", 6)
    self.zoneTitle = line(frame, "panel", colors.goldBright)
    self.zoneMeta = line(frame, "meta", colors.secondary)
    self.zoneMeta:SetJustifyH("RIGHT")
    self.look = line(frame, "body", colors.text)
    self.look:SetWordWrap(true)
    self.look:SetMaxLines(2)
    self.loop = line(frame, "meta", colors.secondary)
    self.note = line(frame, "meta", colors.muted)
    self.go = Theme.actionButton(frame, "primary", L.gatherMapGo, 168, function()
        self:reach(self:upcoming())
    end, 28)
    self.world = Theme.actionButton(frame, "secondary", L.rewardProfessionOpenMap, 130, function()
        self:openWorld()
    end, 28)

    frame:SetScript("OnShow", function()
        self.elapsed = 0
    end)
    frame:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed >= REFRESH then
            self.elapsed = 0
            self:follow()
        end
    end)
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function(_, event)
        -- Fights are constant while gathering: fade instead of hiding.
        local fighting = event == "PLAYER_REGEN_DISABLED"
        frame:SetAlpha(fighting and 0.45 or 1)
        if not fighting and self.waiting and frame:IsShown() then
            self:reach(self.waiting)
        end
    end)
    return self
end

function Map:savePlace()
    local x, y = self.frame:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if x and y and cx and cy then
        local state = saved(self.core)
        state.x, state.y = math.floor(x - cx + 0.5), math.floor(y - cy + 0.5)
    end
end

local function offset(value)
    return type(value) == "number" and value > -4000 and value < 4000 and value or 0
end

--- Opens the window for a profession, to raise it or to gather `item`.
--- `request` = { skill, item, map }. False when the character has no such
--- profession or no place is known for it.
function Map:open(request)
    local core = self.core
    local goal = Advisor.goal(core, request.skill, nil, request.item)
    local zones = Advisor.zones(core, goal)
    if not zones[1] then
        return false
    end
    self.skill, self.item, self.map, self.target = request.skill, request.item, nil, nil
    self.mode, self.waiting = nil, nil
    for _, zone in ipairs(zones) do
        self.map = zone.map == request.map and zone.map or self.map
    end
    local state = saved(core)
    self.small = state.small == true
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", offset(state.x), offset(state.y))
    self.frame:SetAlpha(core.platform:inCombat() and 0.45 or 1)
    self:present()
    self.frame:Show()
    self.frame:Raise()
    return true
end

-- The player on the shown map, as shares of it.
function Map:position()
    local platform = self.core.platform
    local maps = platform.api.C_Map
    local current = maps and platform:read(maps.GetBestMapForUnit, "player")
    if not current or current ~= self.map then
        return nil
    end
    return addon.FieldData.standing(platform, current)
end

function Map:presentRows()
    local goal = self.goal
    local creature = goal.skill == 393
    for index, row in ipairs(self.rows) do
        local zone = self.zones[index]
        row:SetShown(zone ~= nil and not self.small)
        if zone then
            Theme.setText(row.name, zoneName(self.core.platform, zone.map))
            local levels = creature and zone.low and L.gatherMapLevels:format(zone.low, zone.high)
            Theme.setText(row.meta, (levels and levels .. " · " or "") .. named(zone.names, creature))
            local chip = zone.above and { "red", L.gatherMapAbove }
                or zone.here and { "sky", L.gatherMapHere }
                or index == 1 and { "green", L.gatherMapBest }
            row.chip:SetShown(chip ~= nil and chip ~= false)
            if chip then
                Theme.setChip(row.chip, chip[1], chip[2])
            end
            local chosen = zone.map == self.map
            Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
            row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        end
    end
end

function Map:layout()
    local small = self.small
    local left = small and PAD or PAD + LIST + PAD
    local width = (small and SMALL_WIDTH or WIDTH) - left - PAD
    local height = math.floor(width * 2 / 3)
    self.frame:SetSize(small and SMALL_WIDTH or WIDTH, small and SMALL_HEIGHT or HEIGHT)
    self.modes:SetShown(not small and #self.zones > 0)
    self.shrink.tooltip = small and L.gatherMapGrow or L.gatherMapShrink
    self.shrink.icon:SetRotation(small and 0 or math.pi)
    local function place(region, top, regionWidth)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", left, -top)
        region:SetWidth(regionWidth or width)
    end
    place(self.zoneTitle, HEADER + PAD + 2, math.floor(width * 0.5))
    self.zoneMeta:ClearAllPoints()
    self.zoneMeta:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -PAD, -(HEADER + PAD + 5))
    self.zoneMeta:SetWidth(math.floor(width * 0.5) - 8)
    self.canvas:ClearAllPoints()
    self.canvas:SetPoint("TOPLEFT", left, -MAP_TOP)
    self.canvas:SetSize(width, height)
    self.mapWidth, self.mapHeight = width, height
    local top = MAP_TOP + height + 8
    self.look:SetShown(not small)
    if not small then
        place(self.look, top)
        top = top + 36
    end
    place(self.loop, top)
    self.note:SetShown(not small)
    place(self.note, top + 17)
    self.go:ClearAllPoints()
    self.go:SetPoint("BOTTOMLEFT", left, PAD)
    self.world:ClearAllPoints()
    self.world:SetPoint("LEFT", self.go, "RIGHT", 8, 0)
end

-- The client's own picture of the zone. Without it the places stay on a plain
-- ground: they are still in the right position.
function Map:presentArt()
    local platform = self.core.platform
    local width, height, tileWidth, tileHeight, columns, lines, textures =
        addon.FarmZoneMap.art(platform, self.map)
    local count = width and columns * lines or 0
    for index = 1, count do
        local tile = self.tiles[index] or self.canvas:CreateTexture(nil, "ARTWORK")
        self.tiles[index] = tile
        local x = ((index - 1) % columns) * tileWidth
        local y = math.floor((index - 1) / columns) * tileHeight
        local w, h = math.min(tileWidth, width - x), math.min(tileHeight, height - y)
        tile:SetTexture(textures[index])
        tile:SetTexCoord(0, w / tileWidth, 0, h / tileHeight)
        tile:ClearAllPoints()
        tile:SetPoint(
            "TOPLEFT",
            self.canvas,
            "TOPLEFT",
            x / width * self.mapWidth,
            -y / height * self.mapHeight
        )
        tile:SetSize(w / width * self.mapWidth, h / height * self.mapHeight)
        tile:Show()
    end
    for index = count + 1, #self.tiles do
        self.tiles[index]:Hide()
    end
end

function Map:put(region, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.marks, "TOPLEFT", x * self.mapWidth, -y * self.mapHeight)
    region:Show()
end

local function areaMark(self, index)
    local mark = self.areas[index]
    if not mark then
        mark = {
            ground = Theme.disc(self.marks, 10, colors.gold, "BORDER", 0),
            ring = Theme.disc(self.marks, 22, colors.gold, "ARTWORK", 3),
            fill = Theme.disc(self.marks, 18, colors.backdrop, "ARTWORK", 4),
            label = Theme.text(self.marks, "chip", colors.goldBright, "OVERLAY"),
        }
        mark.label:SetText(index)
        mark.hit = CreateFrame("Button", nil, self.marks)
        mark.hit:SetSize(24, 24)
        mark.hit:SetScript("OnClick", function()
            self:reach(index)
        end)
        mark.hit:SetScript("OnEnter", function(owner)
            local area = self.route and self.route.areas[index]
            if area then
                Theme.showTooltip(owner, L.gatherMapArea:format(index), {
                    named(area.names, self.skill == 393),
                    L.gatherMapPlaces:format(area.places),
                    L.gatherMapAreaTip,
                })
            end
        end)
        mark.hit:SetScript("OnLeave", function()
            Theme.hideTooltip()
        end)
        self.areas[index] = mark
    end
    return mark
end

function Map:presentMarks()
    local route = self.route
    local areas = route and route.areas or {}
    for index = 1, math.max(#areas, #self.areas) do
        local area, mark = areas[index], areaMark(self, index)
        local chosen = index == self.target
        for key, region in pairs(mark) do
            region:SetShown(area ~= nil)
            if area then
                self:put(region, area.x, area.y)
                if key == "ground" then
                    local size = 2 * route.reach * self.mapWidth
                    region:SetSize(size, size)
                    local tint = chosen and colors.success or colors.gold
                    region:SetVertexColor(tint[1], tint[2], tint[3], chosen and 0.42 or 0.28)
                elseif key == "ring" then
                    region:SetVertexColor(unpack(chosen and colors.success or colors.gold))
                end
            end
        end
    end
    -- Dotted, because it skips hills and walls: a direction, not a path.
    local step = 0
    for index = 1, #areas > 1 and #areas or 0 do
        local from, to = areas[index], areas[index % #areas + 1]
        local x, y = (to.x - from.x) * self.mapWidth, (to.y - from.y) * self.mapHeight
        local count = math.floor(math.sqrt(x * x + y * y) / 9)
        for part = 1, count - 1 do
            if step < MAXIMUM_STEPS and not (#areas == 2 and index == 2) then
                step = step + 1
                local dot = self.steps[step] or Theme.disc(self.marks, 3, colors.goldBright, "ARTWORK", 1)
                self.steps[step] = dot
                self:put(
                    dot,
                    from.x + (to.x - from.x) * part / count,
                    from.y + (to.y - from.y) * part / count
                )
            end
        end
    end
    for index = step + 1, #self.steps do
        self.steps[index]:Hide()
    end
    -- One place out of several when they are too many to tell apart.
    local places = route and route.dots or {}
    local shown, every = 0, math.max(1, #places / MAXIMUM_DOTS)
    while math.floor(shown * every) < #places and shown < MAXIMUM_DOTS do
        local place = places[math.floor(shown * every) + 1]
        shown = shown + 1
        local dot = self.dots[shown] or Theme.disc(self.marks, 5, colors.gold, "ARTWORK", 2)
        self.dots[shown] = dot
        local tint = place.found and colors.shaman or place.inside and colors.goldBright or colors.muted
        dot:SetVertexColor(tint[1], tint[2], tint[3], place.inside and 0.95 or 0.6)
        self:put(dot, place.x, place.y)
    end
    for index = shown + 1, #self.dots do
        self.dots[index]:Hide()
    end
end

--- Works the zones out again and draws everything.
function Map:present()
    local core = self.core
    local goal = Advisor.goal(core, self.skill, self.mode, self.item)
    self.goal = goal
    self.zones = Advisor.zones(core, goal)
    Theme.setText(self.heading, L.gatherMapTitle:format(L.gatherMapSkills[self.skill]))
    local first = self.zones[1]
    self.empty:SetShown(first == nil)
    Theme.setText(self.empty, first and "" or L.gatherMapEmpty)
    local current
    for _, zone in ipairs(self.zones) do
        current = zone.map == self.map and zone or current
    end
    current = current or first
    self.map = current and current.map
    self:layout()
    for _, region in ipairs({ self.canvas, self.zoneTitle, self.zoneMeta, self.loop, self.go, self.world }) do
        region:SetShown(first ~= nil)
    end
    if not first then
        self.route = nil
        self.look:Hide()
        self.note:Hide()
        for _, row in ipairs(self.rows) do
            row:Hide()
        end
        return
    end
    self.modes.buttons[1]:SetEnabled(goal.canRise)
    Theme.selectChoice(self.modes, goal.mode == "rank" and 1 or goal.mode == "gold" and 2 or nil)
    Theme.layoutChoices(self.modes, LIST)
    self:presentRows()
    local x, y = self:position()
    self.route = Advisor.areas(core, goal, self.map, x and { x = x, y = y })
    local route = self.route
    Theme.setText(self.zoneTitle, zoneName(core.platform, self.map))
    Theme.setText(self.zoneMeta, L.gatherMapPlaces:format(current.places))
    Theme.setText(self.look, L.guidamiLookFor:format(named(route.names, self.skill == 393)))
    self:presentLoop()
    self.world:SetShown(addon.WorldMap.available(core.platform))
    self.go:SetShown(addon.WorldMap.available(core.platform))
    local note = current.presumed and L.gatherMapPresumed
        or goal.mode == "gold" and not self.zones.priced and L.gatherMapUnpriced
        or L.gatherMapEstimate
    Theme.setText(self.note, note)
    self:presentArt()
    self:presentMarks()
    self:follow()
end

function Map:presentLoop()
    local areas = self.route.areas
    local text
    if self.target then
        text =
            L.gatherMapTarget:format(self.target, #areas, named(areas[self.target].names, self.skill == 393))
    elseif #areas == 1 then
        text = L.gatherMapOneArea
    elseif self.skill == 393 then
        -- Creatures come back while one hunts: the lap has no length.
        text = L.gatherMapHerds:format(#areas)
    else
        text = L.gatherMapLoop:format(#areas, self.route.minutes)
    end
    Theme.setText(self.loop, text)
    self.go:SetText(L.gatherMapGo:format(self:upcoming()))
end

-- The area after the one to reach, round the loop.
function Map:upcoming()
    return (self.target or 0) % #self.route.areas + 1
end

--- Makes an area the one to reach, with the client's pin on it. The pin cannot
--- move in combat, so it waits for the end; the player's own pin stays.
function Map:reach(index)
    local area = self.route and self.route.areas[index]
    if not area then
        return
    end
    self.target, self.inside = index, false
    local platform = self.core.platform
    self.waiting = platform:inCombat() and index or nil
    if addon.WorldMap.placePin(platform, self.map, area.x * 100, area.y * 100) == "kept" then
        Theme.setText(self.note, L.gatherMapKept)
    end
    self:presentLoop()
    self:presentMarks()
end

-- The whole window would cover the map; the small one stays beside it.
function Map:openWorld()
    local area = self.route and self.route.areas[self.target or 1]
    local name = L.gatherMapArea:format(self.target or 1)
    local opened = area
        and addon.WorldMap.open(self.core.platform, self.map, area.x * 100, area.y * 100, name)
    if opened and not self.small then
        self.frame:Hide()
    end
end

--- Twice a second while the window is open: the player on the map and, once
--- the area to reach has been visited and left, the next one.
function Map:follow()
    local x, y = self:position()
    self.player:SetShown(x ~= nil and self.route ~= nil)
    if not x or not self.route then
        return
    end
    self:put(self.player, x, y)
    local area = self.target and self.route.areas[self.target]
    if not area then
        return
    end
    local reach = self.route.reach
    local away = math.sqrt((area.x - x) ^ 2 + ((area.y - y) * self.route.tall) ^ 2)
    if away <= reach * 0.6 then
        self.inside = true
    elseif self.inside and away > reach * 1.15 and #self.route.areas > 1 then
        self:reach(self:upcoming())
    end
end
