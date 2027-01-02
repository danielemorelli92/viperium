local _, addon = ...
local L, Theme = addon.L, addon.Theme

-- The arrow to a place chosen in Viperium, from any map button or from the
-- steps of Seguimi. One arrow at a time is on screen:
-- * TomTom, or World of Tools when it answers in its place, gets the place
--   through TomTom's public functions, with its name;
-- * World of Tools' own arrow follows the pin WorldMap placed on the client's
--   map: a second later its list of places tells whether it took it;
-- * otherwise this small window points there, with the distance. When the place is
--   in another zone and there is a quicker way than walking (Journey), it leads to
--   the flight, the ship or the zeppelin to take first and says which one.
-- Nothing here is needed by the map buttons: without coordinates, or with the
-- option off, they work as before.
local Pointer = {}
Pointer.__index = Pointer
addon.Pointer = Pointer

local WIDTH, HEIGHT, ARROW = 226, 48, 34
-- With a line for what to take, and room for where.
local FAR_WIDTH, FAR_HEIGHT = 286, 64
Pointer.arrival = 12 -- yards
Pointer.wait = 1 -- seconds World of Tools gets to take the pin
Pointer.period = 0.05
Pointer.look = 1 -- seconds between two looks at the way to a far place
-- Within this angle the player is going the right way.
local AHEAD = math.rad(20)
local colors = Theme.colors

function Pointer.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Pointer)
end

function Pointer:enabled()
    local settings = self.core.settings
    return not settings or settings.pointer ~= false
end

-- { x, y } like the race window, and nothing else.
function Pointer:saved()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.pointer) ~= "table" then
        record.pointer = {}
    end
    return record.pointer
end

-- Other arrows --------------------------------------------------------------

-- Gives the place to TomTom's interface. A place somebody else saved there
-- with the same name is used but never removed.
local function giveTomTom(self, place)
    local title = addon.joined(place.label, place.detail)
    local platform = self.core.platform
    local tomtom = platform.api.TomTom
    if type(tomtom) ~= "table" or type(tomtom.AddWaypoint) ~= "function" then
        return false
    end
    local x, y = place.x / 100, place.y / 100
    local known = platform:read(tomtom.WaypointExists, tomtom, place.map, x, y, title)
    local waypoint = platform:read(tomtom.AddWaypoint, tomtom, place.map, x, y, {
        title = title,
        from = "Viperium",
        persistent = false,
        crazy = true,
    })
    if type(waypoint) ~= "table" then
        return false
    end
    if known then
        platform:read(tomtom.SetCrazyArrow, tomtom, waypoint, Pointer.arrival, title)
    end
    local previous = self.waypoint
    -- Asked for again, the same place comes back: still Viperium's own.
    self.waypoint = (not known or waypoint == previous) and waypoint or nil
    -- After the new one, so removing it does not move the arrow elsewhere.
    if previous and previous ~= waypoint then
        platform:read(tomtom.RemoveWaypoint, tomtom, previous)
    end
    return true
end

--- Whether World of Tools' arrow has taken the place from the client's pin
--- (its list of places, seen from 1.3.9 to 1.4.2; another layout means it has not).
local function takenByWorldOfTools(platform, place)
    local saved = platform.api.WorldOfToolsCharDB
    local list = type(saved) == "table" and saved.wayList
    for _, row in ipairs(type(list) == "table" and list or {}) do
        if
            type(row) == "table"
            and row.m == place.map
            and type(row.x) == "number"
            and type(row.y) == "number"
            and math.abs(row.x - place.x / 100) < 0.001
            and math.abs(row.y - place.y / 100) < 0.001
        then
            return true
        end
    end
    return false
end

-- Where ---------------------------------------------------------------------

-- The place in yards on its continent: north, west and the continent.
function Pointer.worldPoint(platform, map, x, y)
    local api = platform.api
    local maps, vector = api.C_Map, api.CreateVector2D
    if
        type(maps) ~= "table"
        or type(maps.GetWorldPosFromMapPos) ~= "function"
        or type(vector) ~= "function"
    then
        return nil
    end
    return platform:read(function()
        local continent, position = maps.GetWorldPosFromMapPos(map, vector(x / 100, y / 100))
        local north, west = position:GetXY()
        return {
            north = platform:plain(north),
            west = platform:plain(west),
            continent = platform:plain(continent),
        }
    end)
end

--- The same place on another map, in hundredths; nil when the client does not
--- say or the two are on different continents. It can fall outside the map.
function Pointer.onMap(platform, map, x, y, other)
    local point = Pointer.worldPoint(platform, map, x, y)
    local first = point and Pointer.worldPoint(platform, other, 0, 0)
    local last = first and Pointer.worldPoint(platform, other, 100, 100)
    if not last or point.continent ~= first.continent then
        return nil
    end
    for _, corner in ipairs({ point, first, last }) do
        if type(corner.north) ~= "number" or type(corner.west) ~= "number" then
            return nil
        end
    end
    local wide, tall = first.west - last.west, first.north - last.north
    if wide <= 0 or tall <= 0 then
        return nil
    end
    return (first.west - point.west) / wide * 100, (first.north - point.north) / tall * 100
end

-- Where the player stands and looks; nil in the instances, where the client
-- does not say.
function Pointer.playerPoint(platform)
    local api = platform.api
    if type(api.UnitPosition) ~= "function" or type(api.GetPlayerFacing) ~= "function" then
        return nil
    end
    return platform:read(function()
        local north, west, _, continent = api.UnitPosition("player")
        return {
            north = platform:plain(north),
            west = platform:plain(west),
            continent = platform:plain(continent),
            facing = platform:plain(api.GetPlayerFacing()),
        }
    end)
end

--- The angle the arrow turns by (0 = ahead, positive to the left) and the
--- distance in yards; nil without both positions on one continent.
function Pointer.direction(target, player)
    if not target or not player or target.continent ~= player.continent then
        return nil
    end
    for _, point in ipairs({ target, player }) do
        if type(point.north) ~= "number" or type(point.west) ~= "number" then
            return nil
        end
    end
    local north, west = target.north - player.north, target.west - player.west
    local distance = math.sqrt(north * north + west * west)
    if type(player.facing) ~= "number" then
        return nil, distance
    end
    local turn = (math.atan2(west, north) - player.facing) % (2 * math.pi)
    return turn > math.pi and turn - 2 * math.pi or turn, distance
end

-- The trip ------------------------------------------------------------------

--- What to take to get to a far place, as Journey works it out: nil when one walks
--- there, is in its zone already or the client does not say where the player is.
function Pointer:trip(place)
    local platform, tours = self.core.platform, self.core.tours
    local journey, now = tours and tours.journey, platform:time() or 0
    if not journey or not place.map then
        return place.way
    end
    if not place.looked or now < place.looked or now - place.looked >= Pointer.look then
        place.looked = now
        local here = addon.SignalReader.zone(platform)
        local way = here ~= 0 and here ~= place.map and journey:way(place) or nil
        local leg = way and way.legs and way.legs[1]
        if way and not way.flying and (not leg or leg.kind == "walk") then
            way = nil
        end
        place.way, place.station = way, way and leg and journey:world(leg.from) or nil
    end
    return place.way
end

-- The lines of a trip, made again only when it is another one: what to take, where,
-- and what comes after it.
local function told(platform, place, way)
    if place.told ~= way or place.toldFlying ~= way.flying then
        place.told, place.toldFlying = way, way.flying
        local lines = {}
        for _, row in ipairs(addon.QuestTourWords.way(platform, way)) do
            lines[#lines + 1] = (row.lead and row.lead .. " " or "") .. row.text
        end
        place.lines = lines
    end
    return place.lines
end

-- The window ----------------------------------------------------------------

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Pointer:place()
    local card = self.card
    if card.dragging then
        return
    end
    local saved = self:saved()
    -- By default high in the middle, clear of the character.
    local x, y = fraction(saved and saved.x) or 0, fraction(saved and saved.y) or 0.32
    card:ClearAllPoints()
    card:SetPoint("CENTER", UIParent, "CENTER", x * UIParent:GetWidth(), y * UIParent:GetHeight())
end

--- The words of its tooltip: the place, how to get there, what to do there, what the
--- mouse does.
function Pointer.hint(place)
    local rows = {}
    if place.way then
        for _, text in ipairs(place.lines or {}) do
            rows[#rows + 1] = text
        end
    end
    rows[#rows + 1] = place.detail
    for _, action in ipairs(L.pointerActions) do
        rows[#rows + 1] = action
    end
    return place.label or L.pointerTitle, rows
end

local function build(self)
    local card = CreateFrame("Button", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetSize(WIDTH, HEIGHT)
    card:RegisterForDrag("LeftButton")
    addon.GuideWindow.ground(card, 0.9)
    addon.GuideWindow.addStep(card)
    card.arrow = card:CreateTexture(nil, "ARTWORK")
    card.arrow:SetTexture("Interface\\AddOns\\Viperium\\Pointer.tga")
    card.arrow:SetSize(ARROW, ARROW)
    card.arrow:SetPoint("LEFT", 10, 0)
    card.close = Theme.iconButton(card, "close", L.pointerClose, 18, function()
        self:clear()
    end)
    card.close:SetPoint("TOPRIGHT", -3, -3)
    card.name = Theme.text(card, "panel", colors.goldBright)
    card.name:SetPoint("TOPLEFT", ARROW + 18, -8)
    card.name:SetPoint("RIGHT", card.close, "LEFT", -4, 0)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    for key, color in pairs({ take = colors.successText, distance = colors.text }) do
        local text = Theme.text(card, "meta", color)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        card[key] = text
    end
    Theme.hint(card, function()
        return Pointer.hint(self.target or {})
    end)
    card:SetScript("OnClick", function()
        local place = self.target
        if place and place.map then
            addon.WorldMap.show(self.core.platform, place.map, place.x, place.y, place.label, place.detail)
        end
    end)
    card:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    local function stop()
        if not card.dragging then
            return
        end
        card:StopMovingOrSizing()
        card.dragging = false
        local saved = self:saved()
        local x, y = card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if saved and x and cx then
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / UIParent:GetWidth()))
            saved.y = math.max(-0.5, math.min(0.5, (y - cy) / UIParent:GetHeight()))
        end
        self:place()
    end
    card:SetScript("OnDragStop", stop)
    card:SetScript("OnHide", stop)
    card.since = 0
    card:SetScript("OnUpdate", function(_, elapsed)
        card.since = card.since + elapsed
        if card.since >= Pointer.period then
            card.since = 0
            self:turn()
        end
    end)
    card:Hide()
    self.card = card
    return card
end

-- The place of the lines: one more when there is something to take.
local function arrange(card, far)
    if card.far == far then
        return
    end
    card.far = far
    local height = far and FAR_HEIGHT or HEIGHT
    card:SetSize(far and FAR_WIDTH or WIDTH, height)
    addon.GuideWindow.placeStep(card, 1, height - 1, colors.success)
    card.take:SetShown(far)
    for key, top in pairs({ take = -27, distance = far and -43 or -27 }) do
        card[key]:ClearAllPoints()
        card[key]:SetPoint("TOPLEFT", ARROW + 18, top)
        card[key]:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    end
end

--- Turns the arrow and writes the distance; closes it on arrival.
function Pointer:turn()
    local card, place = self.card, self.target
    if not card or not place then
        return
    end
    local platform = self.core.platform
    local way = self:trip(place)
    local flying = way and way.flying
    local goal = place.world
    if way then
        goal = not flying and place.station or nil
    end
    local turn, distance = Pointer.direction(goal, Pointer.playerPoint(platform))
    arrange(card, way ~= nil)
    if not way and distance and distance <= Pointer.arrival then
        addon.WorldMap.dropPin(platform)
        self:clear(true)
        return
    end
    card.arrow:SetShown(turn ~= nil)
    if turn then
        card.arrow:SetRotation(turn)
        local ahead = math.abs(turn) <= AHEAD
        if card.ahead ~= ahead then
            card.ahead = ahead
            card.arrow:SetVertexColor(unpack(ahead and colors.success or colors.goldTitle))
        end
    end
    local far = distance and L.pointerDistance:format(distance)
    if way then
        local lines = told(platform, place, way)
        Theme.setText(card.take, lines[1])
        Theme.setText(card.distance, flying and place.zone or addon.joined(far, lines[2]))
        return
    end
    -- On another continent, or where the client hides the position: the zone.
    -- The distance first: what does not fit is in the tooltip.
    Theme.setText(card.distance, addon.joined(far or place.zone, place.detail))
end

function Pointer:show(place)
    local card = self.card or build(self)
    self.target = place
    place.world = place.world or Pointer.worldPoint(self.core.platform, place.map, place.x, place.y)
    card.ahead = nil
    Theme.setText(card.name, place.label)
    self:place()
    card:Show()
    self:turn()
end

--- Shows the window with a place 120 yards to the north (Diagnostica › Prove). With
--- `way` the place is far, and to the north there is what to take.
function Pointer:rehearse(label, way)
    local player = Pointer.playerPoint(self.core.platform)
    local north = player and player.north and player.north + 120
    local point = north and { north = north, west = player.west, continent = player.continent } or {}
    self:show({ label = label, world = point, way = way, station = point })
end

--- Leads to a place (coordinates 0-100). `owner` marks who may move the
--- arrow on by itself: the steps of Seguimi do, until another place is chosen.
--- `detail` says what to do there.
function Pointer:follow(map, x, y, label, owner, detail)
    local platform = self.core.platform
    self.request = (self.request or 0) + 1
    self.target, self.owner = nil, nil
    if self.card then
        self.card:Hide()
    end
    if not self:enabled() then
        return nil
    end
    self.owner = owner
    local zone = addon.NameCatalog.zoneName(platform, map)
    local place = { map = map, x = x, y = y, label = label or zone or L.title, zone = zone, detail = detail }
    if giveTomTom(self, place) then
        return "tomtom"
    end
    local timer = platform.api.C_Timer
    if
        type(platform.api.WorldOfToolsArrow) ~= "table"
        or type(timer) ~= "table"
        or type(timer.After) ~= "function"
    then
        self:show(place)
        return "own"
    end
    local request = self.request
    timer.After(Pointer.wait, function()
        if self.request == request and not takenByWorldOfTools(platform, place) then
            self:show(place)
        end
    end)
    return "worldOfTools"
end

--- Ends the guidance Viperium gives: its window and its own TomTom place.
--- `keep` leaves the owner in charge of the next place.
function Pointer:clear(keep)
    self.request = (self.request or 0) + 1
    self.target = nil
    if not keep then
        self.owner = nil
    end
    if self.card then
        self.card:Hide()
    end
    local tomtom = self.core.platform.api.TomTom
    if self.waypoint and type(tomtom) == "table" then
        self.core.platform:read(tomtom.RemoveWaypoint, tomtom, self.waypoint)
    end
    self.waypoint = nil
end
