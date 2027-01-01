local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- The small map under "Come ottenerlo": the zone with a point for every known
-- place of the enemies (or chests) that hold the piece. With more than one zone
-- the buttons above it change zone. A press on the map opens it larger, in a
-- window that stays while one hunts, with the player on it. Nothing is drawn on
-- the game's maps: the button of the window leads there, with the pin.
local View = {}
View.__index = View
addon.SourceMapView = View

View.maximumZones, View.maximumDots = 4, 300
local WIDTH, LARGE = 420, 660
local HEADER, PAD, REFRESH = 32, 12, 0.5

--- `onPress` is called by a press on the map; without it the map is only shown.
function View.new(parent, platform, onPress)
    local frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    local self = setmetatable({ frame = frame, platform = platform, tiles = {}, dots = {} }, View)
    self.zones = Theme.choices(frame, { "", "", "", "" }, function(index)
        self.map = self.places[index].map
        self:present()
    end, false, 24)
    self.zones:SetPoint("TOPLEFT", 0, 0)
    for _, button in ipairs(self.zones.buttons) do
        Theme.buttonFont(button, "meta")
    end
    local canvas = CreateFrame("Button", nil, frame)
    self.canvas = canvas
    canvas:EnableMouse(onPress ~= nil)
    if onPress then
        canvas:SetScript("OnClick", onPress)
        Theme.hint(canvas, function()
            return self:zoneName(self.map), { L.howToMapTip }
        end)
    end
    -- Above the tiles, so that their order never hides a point.
    local marks = CreateFrame("Frame", nil, canvas)
    marks:SetAllPoints()
    marks:SetFrameLevel((canvas:GetFrameLevel() or 1) + 2)
    self.marks = marks
    Theme.roundMap(canvas, marks)
    self.caption = Theme.text(frame, "meta", colors.muted)
    self.caption:SetJustifyH("LEFT")
    self.caption:SetWordWrap(true)
    return self
end

function View:zoneName(map)
    local name = addon.NameCatalog.zoneName(self.platform, map)
    return name and addon.Widgets.display(name) or tostring(map)
end

--- Shows the places of ItemSources.places; hidden without any.
function View:set(places, rare)
    self.places, self.rare = places or {}, rare
    local first = self.places[1]
    self.frame:SetShown(first ~= nil)
    if not first then
        self.map = nil
        return
    end
    -- The zone already chosen, else the one the player is in, else the first.
    local maps = self.platform.api.C_Map
    local here = maps and self.platform:read(maps.GetBestMapForUnit, "player")
    local chosen, near
    for index, place in ipairs(self.places) do
        if index <= View.maximumZones then
            chosen = chosen or place.map == self.map and place.map
            near = near or place.map == here and place.map
        end
    end
    self.map = chosen or near or first.map
    for index, button in ipairs(self.zones.buttons) do
        local place = self.places[index]
        button:SetShown(place ~= nil)
        if place then
            Theme.setText(button, self:zoneName(place.map))
        end
    end
    self.zones:SetShown(#self.places > 1)
    self:present()
end

function View:present()
    local points, selected = {}, nil
    for index, place in ipairs(self.places) do
        if place.map == self.map then
            points, selected = place.points, index
        end
    end
    Theme.selectChoice(self.zones, selected)
    self.points = points
    Theme.setText(
        self.caption,
        (#points > 1 and (self.rare and L.howToMapRare or L.howToMapPoints) or L.howToMapPoint):format(
            self:zoneName(self.map)
        )
    )
    self:draw()
end

function View:draw()
    local across, down = self.across, self.down
    if not across or not self.points then
        return
    end
    addon.MapArt.paint(self.platform, self.map, self.canvas, self.tiles, across, down, "ARTWORK")
    -- One out of several when they are too many to tell apart.
    local points, shown = self.points, 0
    local every = math.max(1, #points / View.maximumDots)
    -- Points a fiftieth of the map apart must not run together.
    local size = math.max(4, math.min(8, math.floor(across / 60)))
    size = #points > 1 and size or size + 4
    while math.floor(shown * every) < #points and shown < View.maximumDots do
        local point = points[math.floor(shown * every) + 1]
        shown = shown + 1
        local dot = self.dots[shown]
        if not dot then
            dot = {
                edge = Theme.disc(self.marks, 1, colors.backdrop, "ARTWORK", 1),
                fill = Theme.disc(self.marks, 1, colors.goldBright, "ARTWORK", 2),
            }
            self.dots[shown] = dot
        end
        for key, region in pairs(dot) do
            local side = key == "edge" and size + 2 or size
            region:SetSize(side, side)
            region:ClearAllPoints()
            region:SetPoint("CENTER", self.marks, "TOPLEFT", point[1] * across, -point[2] * down)
            region:Show()
        end
    end
    for index = shown + 1, #self.dots do
        self.dots[index].edge:Hide()
        self.dots[index].fill:Hide()
    end
end

-- The player on the shown zone.
function View:follow()
    local maps = self.platform.api.C_Map
    local here = maps and self.platform:read(maps.GetBestMapForUnit, "player")
    local x, y
    if here and here == self.map then
        x, y = addon.FieldData.standing(self.platform, here)
    end
    self.player = self.player or Theme.disc(self.marks, 11, colors.shaman, "OVERLAY", 6)
    self.player:SetShown(x ~= nil)
    if x then
        self.player:ClearAllPoints()
        self.player:SetPoint("CENTER", self.marks, "TOPLEFT", x * self.across, -y * self.down)
    end
end

--- The large map in a window of its own, over the main one or without it.
--- `onOpen(how, map)` opens the game's map.
function View.window(platform, onOpen)
    local special, name = _G.UISpecialFrames, "ViperiumSourceMapFrame"
    local frame = CreateFrame("Frame", not _G[name] and name or nil, UIParent)
    if type(special) == "table" and _G[name] == frame then
        special[#special + 1] = name
    end
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    Theme.overPages(frame)
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetPoint("CENTER")
    Theme.raise(frame, colors.window)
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
    end)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local close = Theme.iconButton(header, "close", L.gatherMapClose, 22, function()
        frame:Hide()
    end)
    close:SetPoint("RIGHT", -5, 0)
    local heading = Theme.text(header, "panel", colors.goldTitle)
    heading:SetPoint("LEFT", PAD, 0)
    heading:SetPoint("RIGHT", close, "LEFT", -8, 0)
    heading:SetJustifyH("LEFT")
    heading:SetWordWrap(false)

    local window = { frame = frame, close = close }
    local view = View.new(frame, platform)
    window.view = view
    view.limit = LARGE
    view.frame:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    local go = Theme.actionButton(frame, "primary", L.howToMap, 200, function()
        frame:Hide()
        onOpen(window.how, view.map)
    end, 28)
    go:SetPoint("BOTTOMLEFT", PAD, PAD)
    window.go = go
    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, passed)
        elapsed = elapsed + passed
        if elapsed >= REFRESH then
            elapsed = 0
            view:follow()
        end
    end)

    --- Shows a description of ItemSources from the zone `map` on.
    function window.open(title, how, places, map)
        if addon.PadMap.wanted() then
            return addon.PadMap.source(title, how, places, map, onOpen)
        end
        window.how, view.map = how, map
        Theme.setText(heading, title)
        view:set(places, how.rare)
        frame:SetSize(LARGE + 2 * PAD, HEADER + view:arrange(LARGE) + 28 + 3 * PAD)
        view:follow()
        frame:Show()
        frame:Raise()
    end
    return window
end

local windows = setmetatable({}, { __mode = "k" })
--- The window that every page of `core` opens.
function View.shared(core)
    windows[core] = windows[core]
        or View.window(core.platform, function(how, map)
            addon.ItemSources.open(core, how, map)
        end)
    return windows[core]
end

--- Places everything within `width`; returns the height used.
function View:arrange(width)
    if not self.map then
        return 0
    end
    local top = 0
    if #self.places > 1 then
        top = Theme.layoutChoices(self.zones, width) + 6
    end
    local across = math.floor(math.min(self.limit or WIDTH, width))
    local down = math.floor(across * 2 / 3)
    self.canvas:ClearAllPoints()
    self.canvas:SetPoint("TOPLEFT", 0, -top)
    self.canvas:SetSize(across, down)
    if across ~= self.across then
        self.across, self.down = across, down
        self:draw()
    end
    self.caption:ClearAllPoints()
    self.caption:SetPoint("TOPLEFT", 0, -(top + down + 5))
    self.caption:SetWidth(width)
    local height = top + down + 5 + self.caption:GetStringHeight()
    self.frame:SetSize(width, height)
    return height
end
