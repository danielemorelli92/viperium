local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- Drawings of the guides, seen from above: where to stand in an encounter
-- (the scenes below, one per plan, or one of its own) and the maps of a way
-- through. Shapes and glyphs are white in GuideTokens.tga and take their color
-- here. An encounter stands on a painted floor, a map on its painting. Under a plan
-- without one GuideFloor.tga gives the relief, black and more or less see-through:
-- it lies over the ground and the roads, which bring the color.
local Diagram = { questColor = Theme.hex("#6CC4F0") }
Diagram.__index = Diagram
addon.DungeonGuideDiagram = Diagram

local texture = "Interface\\AddOns\\Viperium\\GuideTokens.tga"
local floorTexture = "Interface\\AddOns\\Viperium\\GuideFloor.tga"
local glyphs = {
    tank = 0,
    heal = 1,
    melee = 2,
    range = 3,
    kill = 4,
    interrupt = 5,
    dispel = 6,
    move = 7,
    face = 8,
    spread = 9,
    stack = 10,
    control = 11,
    slow = 12,
    kite = 13,
    watch = 14,
    arrow = 15,
    stairs = 32,
    door = 33,
    snake = 34,
    flame = 35,
    egg = 36,
    totem = 37,
    sleep = 38,
    knock = 39,
    blood = 40,
    fear = 41,
    crack = 42,
    wing = 43,
}
-- Cells of 128 pixels: column and row.
local shapes = {
    cone = { 0, 1 },
    area = { 1, 1 },
    puddle = { 2, 1 },
    ring = { 3, 1 },
    lane = { 0, 3 },
    corridor = { 1, 3 },
    pit = { 2, 3 },
    fall = { 3, 3 },
}
local danger, safe = colors.danger, colors.success
local tints = {
    danger = danger,
    safe = safe,
    gold = colors.gold,
    stone = Theme.hex("#7F9187"),
    path = Theme.hex("#4A5A52"),
    dark = Theme.hex("#050807"),
    water = Theme.hex("#3E8FA8"),
    acid = Theme.hex("#7FA83E"),
    fire = Theme.hex("#E0763A"),
    lava = Theme.hex("#5E2A1B"),
    hall = Theme.hex("#5A5333"),
    -- Water and poison to walk by on a floor plan, dark enough for its names.
    lake = Theme.hex("#235062"),
    slime = Theme.hex("#46622A"),
}
-- A floor plan: the edge of its roads, then their floor along the walls and in the
-- middle, also for the room of the group.
local border = Theme.hex("#A9B8A6")
local road = { side = Theme.hex("#33413A"), middle = Theme.hex("#46574E") }
local lit = { side = Theme.hex("#23503B"), middle = Theme.hex("#2F6B4F") }
-- Water over the stones of a floor, darker than the water of the signs.
local floors = setmetatable({ water = Theme.hex("#2E6E84") }, { __index = tints })
-- The light that the relief takes away on average (LIGHT in generate_guide_floor.py).
local relief = 0.33
-- The client's maps are light paper: a little darker, for the signs and the names.
local chartShade = 0.8
-- Grounds: half of the relief (0 flagstones, 1 rock) and tint under a plan, and the
-- painted floor of an encounter.
local grounds = {
    stone = { 0, 0.33, 0.40, 0.36, "FloorStone" },
    temple = { 0, 0.32, 0.40, 0.30, "FloorTemple" },
    water = { 0, 0.20, 0.36, 0.40, "FloorWater" },
    cave = { 1, 0.36, 0.33, 0.29, "FloorCave" },
    lava = { 1, 0.48, 0.27, 0.21, "FloorLava" },
}
-- The width of a painted floor for its height.
local floorAspect = 1.5
local tokens = {
    tank = { "tank", Theme.roleColors.TANK },
    healer = { "heal", Theme.roleColors.HEALER },
    melee = { "melee", Theme.roleColors.DAMAGER },
    ranged = { "range", Theme.roleColors.DAMAGER },
    add = { "kill", danger },
}

--- A glyph of the atlas, tinted; flipped turns arrows to the left.
function Diagram.glyph(region, name, color, flipped)
    local index = glyphs[name] or glyphs.watch
    local x, y = index % 8 * 64, math.floor(index / 8) * 64
    local left, right = (x + 1) / 512, (x + 63) / 512
    if flipped then
        left, right = right, left
    end
    region:SetTexture(texture)
    region:SetTexCoord(left, right, (y + 1) / 512, (y + 63) / 512)
    region:SetVertexColor(unpack(color))
end

local function shape(region, name, color, flipped)
    local x, y = shapes[name][1] * 128, shapes[name][2] * 128
    local left, right = (x + 1) / 512, (x + 127) / 512
    local top, bottom = (y + 1) / 512, (y + 127) / 512
    -- The fall points down: flipped, it points up.
    if flipped and name == "fall" then
        top, bottom = bottom, top
    elseif flipped then
        left, right = right, left
    end
    region:SetTexture(texture)
    region:SetTexCoord(left, right, top, bottom)
    region:SetVertexColor(unpack(color))
end

-- A drawing: { ground, height, shapes, tokens, boss, bossY }. Positions are
-- fractions of it; sizes are units on a drawing 530 wide. `focus` ({ [id] =
-- true }) leaves the other encounters faint.
-- Shapes: { kind, x, y, width, height, color, flipped }; "wall" is a plain
-- rectangle, with its opacity in place of `flipped`.
-- Tokens: { kind, x, y, glyph shown beside it }. The kind is a role, a glyph
-- or the ID of an encounter, shown with its portrait. `text` is the label,
-- `plan` is a floor plan below the shapes (DungeonPlans in GuideContents.lua),
-- with the room to light in `room`. `number` replaces the glyph, `color` its ring. The kind "spell" shows the
-- icon of the spell in `spell`.
-- `picture` = { name, left, right, top, bottom } is a painted map in place of the
-- ground and of the plan: its texture and the part to show, as shares of its sides
-- (GuideMapPictures.lua in ViperiumDB). `chart` = { left, right, top, bottom, map = uiMapID }
-- is the part of the client's own map in the same place (GuideCharts.lua), or of the
-- rooms of its minimap (GuideRooms.lua), and comes first. Under the dots of a way both have the `road`.
-- `ways` is the road with the quests of the player (DungeonMapWays.of).
local front = { "cone", 0.295, 0.5, 200, 130, danger, true }
local party = { { "healer", 0.8, 0.28 }, { "ranged", 0.8, 0.72 } }
local function scene(shapeList, tokenList, boss)
    for _, token in ipairs(party) do
        tokenList[#tokenList + 1] = token
    end
    return { shapes = shapeList, tokens = tokenList, boss = boss or 0.5 }
end

local scenes = {
    simple = scene({}, { { "tank", 0.33, 0.5 }, { "melee", 0.63, 0.5 } }),
    cleave = scene({ front }, { { "tank", 0.3, 0.5 }, { "melee", 0.63, 0.5 } }),
    sides = {
        shapes = { front, { "cone", 0.705, 0.5, 200, 110, danger } },
        tokens = {
            { "tank", 0.3, 0.5 },
            { "melee", 0.5, 0.86 },
            { "healer", 0.62, 0.16 },
            { "ranged", 0.38, 0.16 },
        },
        boss = 0.5,
    },
    wall = scene(
        { { "wall", 0.12, 0.5, 14, 150, colors.frame } },
        { { "tank", 0.2, 0.5 }, { "melee", 0.52, 0.5 } },
        0.36
    ),
    range = scene(
        { { "area", 0.4, 0.5, 170, 170, danger } },
        { { "tank", 0.28, 0.5 }, { "melee", 0.52, 0.5 } },
        0.4
    ),
    spread = {
        shapes = {
            { "ring", 0.74, 0.22, 66, 66, safe },
            { "ring", 0.9, 0.5, 66, 66, safe },
            { "ring", 0.74, 0.78, 66, 66, safe },
            { "ring", 0.57, 0.5, 66, 66, safe },
        },
        tokens = {
            { "tank", 0.24, 0.5 },
            { "melee", 0.57, 0.5 },
            { "healer", 0.74, 0.22 },
            { "ranged", 0.9, 0.5 },
            { "ranged", 0.74, 0.78 },
        },
        boss = 0.4,
    },
    stack = {
        shapes = { { "area", 0.7, 0.5, 156, 156, safe } },
        tokens = {
            { "tank", 0.29, 0.5 },
            { "melee", 0.65, 0.68 },
            { "healer", 0.7, 0.3 },
            { "ranged", 0.76, 0.62 },
        },
        boss = 0.45,
    },
    adds = scene({ { "arrow", 0.6, 0.22, 34, 34, danger, true } }, {
        { "tank", 0.27, 0.5 },
        { "add", 0.5, 0.2 },
        { "add", 0.5, 0.8 },
        { "melee", 0.66, 0.5 },
    }, 0.4),
    control = scene(
        {},
        { { "tank", 0.27, 0.5 }, { "add", 0.55, 0.2, "control" }, { "melee", 0.6, 0.62 } },
        0.4
    ),
    interrupt = scene({}, { { "tank", 0.27, 0.5 }, { "melee", 0.6, 0.5, "interrupt" } }, 0.42),
    move = scene({
        { "puddle", 0.64, 0.76, 104, 84, danger },
        { "arrow", 0.72, 0.5, 40, 40, safe },
    }, { { "tank", 0.33, 0.5 }, { "melee", 0.63, 0.44 } }, 0.48),
    kite = {
        shapes = {
            { "ring", 0.34, 0.5, 190, 150, safe },
            { "kite", 0.34, 0.5, 52, 52, safe },
        },
        tokens = {
            { "tank", 0.19, 0.68 },
            { "melee", 0.72, 0.5 },
            { "healer", 0.86, 0.28 },
            { "ranged", 0.86, 0.72 },
        },
        boss = 0.46,
        bossY = 0.24,
    },
    swap = scene({ front, { "kite", 0.28, 0.76, 36, 36, safe } }, {
        { "tank", 0.33, 0.34 },
        { "tank", 0.18, 0.6 },
        { "melee", 0.63, 0.5 },
    }),
}
Diagram.scenes = scenes

local vocabulary = {
    glyph = glyphs,
    shape = setmetatable({ wall = true }, { __index = shapes }),
    token = tokens,
    tint = tints,
    ground = grounds,
}

--- Whether a drawing may use a name; for the checks of the guide data.
function Diagram.known(kind, name)
    return vocabulary[kind][name] ~= nil
end

local canvasWidth, canvasHeight = 530, 190
Diagram.canvas = { canvasWidth, canvasHeight }
-- The dots of a way: the space between them, how far they go in a second, and the
-- seconds between two moves.
local trailGap, trailSpeed, trailStep = 24, 26, 1 / 30
local arrowSize, pointer = 17, "Interface\\AddOns\\Viperium\\Pointer.tga"

local function newToken(parent, size)
    local token = CreateFrame("Frame", nil, parent)
    token:SetSize(size, size)
    token.ring = Theme.disc(token, size, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    Theme.disc(token, size - 5, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    token.glyph = token:CreateTexture(nil, "ARTWORK")
    token.glyph:SetSize(math.floor(size * 0.56), math.floor(size * 0.56))
    token.glyph:SetPoint("CENTER")
    token.number = Theme.text(token, "body", colors.goldBright)
    token.number:SetPoint("CENTER")
    token.mark = token:CreateTexture(nil, "OVERLAY")
    token.mark:SetSize(24, 24)
    token.mark:SetPoint("CENTER", token, "TOPRIGHT", 4, 0)
    return token
end

-- An encounter on a drawing; a click opens it where the page allows.
local function newBoss(parent, size)
    local token = addon.BossPortrait.new(parent, size)
    token.badge:SetAlpha(0)
    token:SetScript("OnMouseUp", function(control, button)
        if button == "LeftButton" and control.choose then
            control.choose(control.group)
        end
    end)
    Theme.hint(token, function(control)
        return control.title, control.hint and { control.hint }
    end)
    return token
end

function Diagram.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local floor = pane:CreateTexture(nil, "BACKGROUND")
    floor:SetTexture(floorTexture)
    floor:SetAllPoints()
    Theme.outline(pane, colors.divider)
    local level = pane:GetFrameLevel() or 1
    local function sheet(parent_, above)
        local frame = CreateFrame("Frame", nil, parent_)
        frame:SetAllPoints()
        frame:SetFrameLevel(level + above)
        return frame
    end
    -- The roads of a plan go on beyond the part that is shown.
    local window = sheet(pane, 1)
    if window.SetClipsChildren then
        window:SetClipsChildren(true)
    end
    local ground = sheet(window, 1)
    local stones = ground:CreateTexture(nil, "OVERLAY")
    stones:SetTexture(floorTexture)
    stones:SetAllPoints(pane)
    return setmetatable({
        pane = pane,
        window = window,
        ground = ground,
        middle = sheet(pane, 2),
        top = sheet(pane, 3),
        floor = floor,
        relief = stones,
        charts = {},
        rooms = {},
        shapes = {},
        pools = {},
        lines = {},
        discs = {},
        dots = {},
        phase = 0,
        -- Of the floor only: the roads, the signs and the dots stay whole.
        opacity = 1,
    }, Diagram)
end

-- The dots of a trail, each `phase` beyond its place: fading in at the start and
-- out at the end, so that none jumps.
function Diagram:layTrail()
    local trail, index, at = self.trail, 1, self.phase
    local dots, legs = self.dots, trail.legs
    for number = 1, trail.count do
        local dot = dots[number]
        while index < #legs and at > legs[index].till do
            index = index + 1
        end
        local leg = legs[index]
        local part = leg.length > 0 and math.min(1, (at - leg.till + leg.length) / leg.length) or 0
        dot:SetPoint(
            "CENTER",
            self.pane,
            "TOPLEFT",
            self.left + leg.x + leg.dx * part,
            -(leg.y + leg.dy * part)
        )
        if dot.leg ~= leg then
            dot.leg = leg
            dot:SetRotation(leg.turn)
        end
        dot:SetAlpha(math.max(0, math.min(1, at / trail.gap * 2, (trail.length - at) / trail.gap * 2)))
        at = at + trail.gap
    end
end

local corners = { { "TOPRIGHT", 1, 0 }, { "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", 1, 1 }, { "BOTTOMLEFT", 0, 1 } }

--- The corner of a map with nothing in it, the top right one first and never `other`:
--- { point, x, y }. `way` is x, y, x, y...
function Diagram.corner(way, tokenList, other)
    local function taken(corner, x, y)
        return math.abs(x - corner[2]) < 0.27 and math.abs(y - corner[3]) < 0.2
    end
    local spare
    for _, corner in ipairs(corners) do
        local free = corner ~= other
        spare = spare or free and corner
        for _, token in ipairs(tokenList) do
            free = free and not taken(corner, token[2], token[3])
        end
        for index = 1, #way - 3, 2 do
            local x1, y1, x2, y2 = unpack(way, index, index + 3)
            for step = 0, 10 do
                free = free and not taken(corner, x1 + (x2 - x1) * step / 10, y1 + (y2 - y1) * step / 10)
            end
        end
        if free then
            return corner
        end
    end
    return spare
end

-- "N" under an arrow: every map has the north at the top, as the minimap.
function Diagram:drawNorth(corner)
    local sign = self.north
    if not sign then
        if not corner then
            return
        end
        sign = CreateFrame("Frame", nil, self.top)
        sign:SetSize(20, 30)
        sign.plate = sign:CreateTexture(nil, "BACKGROUND")
        sign.plate:SetColorTexture(0.03, 0.05, 0.04, 0.72)
        sign.plate:SetAllPoints()
        sign.arrow = Diagram.arrow(sign, 12)
        for _, part in ipairs(sign.arrow) do
            part:SetPoint("CENTER", sign, "TOP", 0, -8)
        end
        sign.text = Theme.text(sign, "label", colors.goldBright)
        sign.text:SetPoint("BOTTOM", 0, 2)
        Theme.setText(sign.text, L.dungeonMap.north)
        self.north = sign
    end
    sign:SetShown(corner ~= nil)
    if corner then
        sign:ClearAllPoints()
        sign:SetPoint(corner[1], self.pane, corner[1], corner[2] == 1 and -4 or 4, corner[3] == 1 and 4 or -4)
    end
end

-- The way to go: a line of arrows that flow towards its end. It moves only while the
-- drawing is on screen, a few times a second, and moves the same textures.
function Diagram:drawTrail(row)
    local path, color = row and row.path or {}, row and row.color
    local gap, legs, length = trailGap * self.scale, {}, 0
    for index = 1, #path - 3, 2 do
        local x, y = path[index] * self.width, path[index + 1] * self.height
        local dx, dy = path[index + 2] * self.width - x, path[index + 3] * self.height - y
        local own = math.sqrt(dx * dx + dy * dy)
        length = length + own
        legs[#legs + 1] =
            { x = x, y = y, dx = dx, dy = dy, length = own, till = length, turn = math.atan2(-dx, -dy) }
    end
    local count = length > 0 and math.ceil(length / gap) or 0
    for index = 1, count do
        local dot = self.dots[index]
        if not dot then
            dot = self.middle:CreateTexture(nil, "OVERLAY")
            self.dots[index] = dot
        end
        dot:SetTexture(pointer)
        dot:SetVertexColor(color[1], color[2], color[3], 1)
        dot:SetSize(arrowSize * self.scale, arrowSize * self.scale)
        dot.leg = nil
        dot:ClearAllPoints()
        dot:Show()
    end
    for index = count + 1, #self.dots do
        self.dots[index]:Hide()
    end
    self.trail = count > 0 and { legs = legs, length = length, gap = gap, count = count } or nil
    if not self.trail then
        self.middle:SetScript("OnUpdate", nil)
        return
    end
    self.phase = self.phase % gap
    self:layTrail()
    local waited = 0
    self.middle:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= trailStep then
            -- After a stop of the game it goes on from there, without a leap.
            self.phase = (self.phase + math.min(waited, 0.1) * trailSpeed * self.scale) % gap
            waited = 0
            self:layTrail()
        end
    end)
end

--- A small arrow over a darker one that makes it readable on any floor.
function Diagram.arrow(parent, size)
    local arrow = {}
    for index, color in ipairs({ tints.dark, colors.goldBright }) do
        local part = parent:CreateTexture(nil, "OVERLAY", nil, index - 1)
        part:SetTexture(pointer)
        part:SetVertexColor(unpack(color))
        arrow[index] = part
    end
    function arrow.resize(_, wanted)
        arrow[1]:SetSize(wanted + 5, wanted + 5)
        arrow[2]:SetSize(wanted, wanted)
    end
    function arrow.show(_, shown)
        arrow[1]:SetShown(shown)
        arrow[2]:SetShown(shown)
    end
    arrow:resize(size)
    return arrow
end

-- The road of a guide (DungeonMapWays): arrows that stand still, gold for the way and
-- blue for the detours of a quest.
function Diagram:drawRoad(ways)
    local dots = ways and ways.dots or {}
    self.road = self.road or {}
    for index, place in ipairs(dots) do
        local arrow = self.road[index] or Diagram.arrow(self.middle, 14)
        self.road[index] = arrow
        arrow:resize(14 * self.scale)
        arrow[2]:SetVertexColor(unpack(place.detour and Diagram.questColor or colors.goldBright))
        for _, part in ipairs(arrow) do
            self:place(part, place.x, place.y)
            part:SetRotation(place.turn)
        end
        arrow:show(true)
    end
    for index = #dots + 1, #self.road do
        self.road[index]:show(false)
    end
end

--- The sign of a quest in a ring of its color: what to take, to hand in or to do.
function Diagram.questSign(parent, size)
    local sign = CreateFrame("Frame", nil, parent)
    sign:SetSize(size, size)
    sign.ring = Theme.disc(sign, size, Diagram.questColor, "BORDER", 0)
    sign.ring:SetPoint("CENTER")
    Theme.disc(sign, size - 4, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    sign.target = Theme.disc(sign, size * 0.4, Diagram.questColor, "ARTWORK")
    sign.target:SetPoint("CENTER")
    sign.text = Theme.text(sign, "body", Diagram.questColor)
    sign.text:SetPoint("CENTER")
    return sign
end

local letters = { take = "!", hand = "?" }

function Diagram.setQuestSign(sign, kind)
    Theme.setText(sign.text, letters[kind] or "")
    sign.target:SetShown(letters[kind] == nil)
end

local function newNumber(parent, size)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(size, size)
    Theme.disc(badge, size, colors.goldTitle, "BORDER", 0):SetPoint("CENTER")
    Theme.disc(badge, size - 4, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    badge.text = Theme.text(badge, "body", colors.goldTitle)
    badge.text:SetPoint("CENTER")
    return badge
end

local function newQuest(parent, size)
    local sign = Diagram.questSign(parent, size)
    sign:EnableMouse(true)
    Theme.hint(sign, function(control)
        return control.title, control.lines
    end)
    return sign
end

-- The order of the stops on the left of their tokens, the quests on the right.
function Diagram:drawSigns(ways, tokenList)
    local function corner(badge, x, y, side, up)
        badge:SetFrameLevel((self.top:GetFrameLevel() or 1) + 6)
        side = side * self.scale / self.width
        -- On the other side of a token at the edge.
        side = (x + side > 0.99 or x + side < 0.01) and -side or side
        self:place(badge, x + side, y - up * self.scale / self.height)
    end
    for _, token in ipairs(tokenList) do
        local number = ways.numbers[token.task or token[1]]
        if number then
            local badge = self:take("number", 22, newNumber)
            Theme.setText(badge.text, tostring(number))
            Theme.setText(badge.label, "")
            corner(badge, token[2], token[3], -25, 3)
        end
    end
    for _, place in ipairs(ways.signs) do
        local badge = self:take("quest", 22, newQuest)
        Diagram.setQuestSign(badge, place.kind)
        Theme.setText(badge.label, place.name or "")
        badge.title, badge.lines = L.dungeonMap.quests, {}
        for index, quest in ipairs(place.quests) do
            badge.lines[index] = quest.title .. ": " .. quest.about
        end
        if place.name then
            badge:SetFrameLevel((self.top:GetFrameLevel() or 1) + 6)
            self:place(badge, place.x, place.y)
        else
            corner(badge, place.x, place.y, 21, 16)
        end
    end
end

-- A color under the relief, as much lighter as the relief darkens it.
function Diagram:under(color)
    local light = 1 / (1 - relief * self.opacity)
    return {
        math.min(1, color[1] * light),
        math.min(1, color[2] * light),
        math.min(1, color[3] * light),
        1,
    }
end

-- A piece of road between two points of the drawing, `drop` lower for its shadow.
function Diagram:line(x1, y1, x2, y2, width, color, sublevel, drop)
    self.lineCount = self.lineCount + 1
    local line = self.lines[self.lineCount]
    if not line then
        line = self.ground:CreateLine(nil, "ARTWORK")
        self.lines[self.lineCount] = line
    end
    line:SetDrawLayer("ARTWORK", sublevel)
    line:SetColorTexture(unpack(color))
    line:SetThickness(width)
    line:SetStartPoint("TOPLEFT", self.ground, self.left + x1 * self.width, -y1 * self.height - drop)
    line:SetEndPoint("TOPLEFT", self.ground, self.left + x2 * self.width, -y2 * self.height - drop)
    line:Show()
end

function Diagram:round(x, y, width, color, sublevel, drop)
    self.discCount = self.discCount + 1
    local disc = self.discs[self.discCount]
    if not disc then
        disc = Theme.disc(self.ground, width, color)
        self.discs[self.discCount] = disc
    end
    disc:SetDrawLayer("ARTWORK", sublevel)
    disc:SetVertexColor(unpack(color))
    disc:SetSize(width, width)
    disc:ClearAllPoints()
    disc:SetPoint("CENTER", self.ground, "TOPLEFT", self.left + x * self.width, -y * self.height - drop)
    disc:Show()
end

function Diagram:stroke(points, width, color, sublevel, wider, drop)
    drop = drop or 0
    if #points == 2 then
        return self:round(points[1], points[2], width + wider, color, sublevel, drop)
    end
    for index = 1, #points - 3, 2 do
        local x1, y1, x2, y2 = unpack(points, index, index + 3)
        -- The border also closes the two ends; the middle of a floor stays off them.
        local dx, dy = (x2 - x1) * self.width, (y2 - y1) * self.height
        local length = math.max(1, math.sqrt(dx * dx + dy * dy))
        local first = index == 1 and wider / 2 / length or 0
        local last = index == #points - 3 and wider / 2 / length or 0
        self:line(
            x1 - (x2 - x1) * first,
            y1 - (y2 - y1) * first,
            x2 + (x2 - x1) * last,
            y2 + (y2 - y1) * last,
            width + wider,
            color,
            sublevel,
            drop
        )
        if index > 1 then
            self:round(x1, y1, width + wider, color, sublevel, drop)
        end
    end
end

function Diagram:paintGround(name, left, right, top, bottom)
    self.floor:SetTexture(addon.Art.painting(name), nil, nil, "TRILINEAR")
    self.floor:SetTexCoord(left, right, top, bottom)
    self.floor:SetVertexColor(1, 1, 1, self.opacity)
    self.relief:Hide()
end

--- What a drawing shows in place of its ground and of its plan: the client's own map
--- of the floor, where the client has it, or a painted map.
function Diagram.picture(platform, drawing)
    local chart = drawing.chart
    return chart and addon.MapArt.chart(platform, chart) and chart or drawing.picture
end

-- The client's own map of the floor, or the rooms of its minimap; false without them.
function Diagram:drawChart(platform, chart)
    local MapArt, floor = addon.MapArt, self.floor
    local left, right, top, bottom = unpack(chart)
    local beyond = self.left / self.width * (right - left)
    local width = self.width + 2 * self.left
    left, right = left - beyond, right + beyond
    self.relief:Hide()
    floor:SetTexture(nil)
    floor:SetColorTexture(0.03, 0.045, 0.04, self.opacity)
    local art = MapArt.chart(platform, chart)
    local drawn
    if chart.rooms then
        MapArt.clear(self.charts)
        drawn = MapArt.drawRooms(
            self.ground,
            self.rooms,
            art,
            left,
            right,
            top,
            bottom,
            width,
            self.height,
            self.opacity
        )
    else
        MapArt.clear(self.rooms)
        drawn = MapArt.drawPart(
            self.pane,
            self.charts,
            art,
            left,
            right,
            top,
            bottom,
            width,
            self.height,
            chartShade,
            self.opacity
        )
    end
    if not drawn then
        MapArt.lose(platform, chart)
    end
    return drawn
end

function Diagram:drawGround(drawing, picture)
    local floor = self.floor
    addon.MapArt.clear(self.charts)
    addon.MapArt.clear(self.rooms)
    if picture then
        local name, left, right, top, bottom = unpack(picture)
        -- At the sides of a drawing narrower than its pane the painting goes on.
        local beyond = self.left / self.width * (right - left)
        return self:paintGround(name, left - beyond, right + beyond, top, bottom)
    end
    local ground = grounds[drawing.ground or "stone"]
    if not drawing.plan then
        -- As much of the floor as keeps its stones in shape and of one size.
        local aspect, part = (self.width + 2 * self.left) / self.height, math.min(1, self.scale)
        return self:paintGround(
            ground[5],
            0,
            part * math.min(1, aspect / floorAspect),
            0,
            part * math.min(1, floorAspect / aspect)
        )
    end
    -- Dark around the roads of a plan.
    local shade = 0.42
    floor:SetTexture(nil)
    floor:SetTexCoord(0, 1, 0, 1)
    floor:SetVertexColor(1, 1, 1, 1)
    floor:SetColorTexture(ground[2] * shade, ground[3] * shade, ground[4] * shade, self.opacity)
    -- A half of the texture is twice as wide as tall: as much of it as keeps the stones
    -- in shape and of one size, on a small map too.
    local aspect, part = self.width / self.height, math.min(1, self.scale)
    local wide, tall = part * math.min(1, aspect / 2), part * math.min(1, 2 / aspect)
    local top = ground[1] / 2 + 0.002
    self.relief:SetTexCoord(0, wide, top, top + 0.496 * tall)
    self.relief:SetAlpha(self.opacity)
    self.relief:Show()
end

-- All the shadows first, then the edges, the floors and their middles: a junction stays
-- open. On a ground that lets the game through there is nothing to cast a shadow on.
function Diagram:drawPlan(plan, room, ground)
    self.lineCount, self.discCount = 0, 0
    local scale, edge = self.scale, self:under(border)
    local plain = { side = self:under(road.side), middle = self:under(road.middle) }
    local here = { side = self:under(lit.side), middle = self:under(lit.middle) }
    local shadow = self.opacity > 0.5 and { ground[2] * 0.13, ground[3] * 0.13, ground[4] * 0.13, 1 }
    for _, stroke in ipairs(plan or {}) do
        local points, width = stroke.points, stroke.width * scale
        if stroke.tint then
            self:stroke(points, width, self:under(floors[stroke.tint]), stroke.over and 4 or -2, 0)
        else
            local floor = room ~= nil and stroke.room == room and here or plain
            if shadow then
                self:stroke(points, width, shadow, -1, 13 * scale, 4 * scale)
            end
            self:stroke(points, width, edge, 1, 3)
            self:stroke(points, width, floor.side, 2, 0)
            self:stroke(points, width, floor.middle, 3, -math.min(width * 0.45, 9 * scale))
        end
    end
    for index = self.lineCount + 1, #self.lines do
        self.lines[index]:Hide()
    end
    for index = self.discCount + 1, #self.discs do
        self.discs[index]:Hide()
    end
end

-- Tokens are made once per size and kind and used again.
function Diagram:take(kind, size, create)
    local key = kind .. size
    local pool = self.pools[key] or {}
    self.pools[key] = pool
    local index = (self.used[key] or 0) + 1
    self.used[key] = index
    local token = pool[index]
    if not token then
        token = create(self.top, size)
        token.label = Theme.text(token, "label", colors.text)
        token.label:SetPoint("TOP", token, "BOTTOM", 0, -1)
        token.label:SetJustifyH("CENTER")
        -- Behind the name on a painted map, to read it over any color.
        token.plate = token:CreateTexture(nil, "BACKGROUND")
        token.plate:SetColorTexture(0.03, 0.05, 0.04, 0.72)
        token.plate:SetPoint("TOPLEFT", token.label, "TOPLEFT", -3, 1)
        token.plate:SetPoint("BOTTOMRIGHT", token.label, "BOTTOMRIGHT", 3, -1)
        pool[index] = token
    end
    token:Show()
    return token
end

function Diagram:place(region, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.pane, "TOPLEFT", self.left + x * self.width, -y * self.height)
    region.spot, region.goal = { x * self.width, y * self.height }, nil
end

local function cross(a, b)
    return a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4]
end

-- Two names over one another, over the token of another or beyond the edge cannot be read:
-- a name goes below its token or above it, within the map, where it covers least. Where only
-- another name is, it goes away; the token to reach always keeps its own. Only on a map: where
-- to stand in a fight is drawn with its names in place.
function Diagram:partLabels(map)
    local list, discs, taken = {}, {}, {}
    for key, pool in pairs(self.pools) do
        for index = 1, self.used[key] or 0 do
            local token = pool[index]
            token.label:ClearAllPoints()
            token.label:SetPoint("TOP", token, "BOTTOM", 0, -1)
            if map and token.spot then
                local x, y, half = token.spot[1], token.spot[2], (token:GetHeight() or 0) / 2
                discs[token] = { x - half, x + half, y - half, y + half }
                if (token.label:GetText() or "") ~= "" then
                    list[#list + 1] = token
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.goal ~= b.goal then
            return a.goal == true
        end
        return a.spot[2] == b.spot[2] and a.spot[1] < b.spot[1] or a.spot[2] < b.spot[2]
    end)
    for _, token in ipairs(list) do
        local x, disc = token.spot[1], discs[token]
        -- The dark plate behind the words is wider than them by 4 on each side.
        local half, high = (token.label:GetStringWidth() or 0) / 2 + 4, token.label:GetStringHeight() or 0
        local shift = math.max(0, half - x) - math.max(0, x + half - self.width)
        local function covers(box, others)
            for other, row in pairs(others) do
                if other ~= token and cross(box, row) then
                    return true
                end
            end
            return false
        end
        local best, box, above
        for side, top in ipairs({ disc[4] + 1, disc[3] - 1 - high }) do
            local place = { x + shift - half, x + shift + half, top, top + high }
            local cost = (covers(place, taken) and 4 or 0) + (covers(place, discs) and 1 or 0)
            cost = cost + ((top < 0 or top + high > self.height) and 2 or 0)
            if not best or cost < best then
                best, box, above = cost, place, side == 2
            end
        end
        if best >= 4 and not token.goal then
            Theme.setText(token.label, "")
        else
            taken[token] = box
            token.label:ClearAllPoints()
            if above then
                token.label:SetPoint("BOTTOM", token, "TOP", shift, 1)
            else
                token.label:SetPoint("TOP", token, "BOTTOM", shift, -1)
            end
        end
    end
end

function Diagram:drawShape(index, row)
    local region = self.shapes[index]
    if not region then
        region = self.middle:CreateTexture(nil, "ARTWORK", nil, math.min(7, index - 8))
        self.shapes[index] = region
    end
    local kind, base = row[1], tints[row[6]] or row[6]
    local color = { base[1], base[2], base[3], kind == "wall" and row[7] or 0.85 }
    if kind == "wall" then
        region:SetTexture(nil)
        region:SetTexCoord(0, 1, 0, 1)
        region:SetVertexColor(1, 1, 1, 1)
        region:SetColorTexture(unpack(color))
    elseif shapes[kind] then
        shape(region, kind, color, row[7])
    else
        Diagram.glyph(region, kind, color, row[7])
    end
    region:SetSize(row[4] * self.scale, row[5] * self.scale)
    self:place(region, row[2], row[3])
    region:Show()
end

function Diagram:drawBoss(platform, group, x, y, size, title, choose)
    local token = self:take("boss", size, newBoss)
    addon.BossPortrait.set(token, platform, group)
    token.group, token.choose, token.hint = group, choose, nil
    token.title = addon.Widgets.display(addon.DungeonCatalogue.sourceName(group))
    token:EnableMouse(choose ~= nil)
    Theme.setText(token.label, title or "")
    self:place(token, x, y)
    return token
end

--- Draws a scene on a width; returns its height. `group` is the encounter in
--- the middle (or, with `walk`, a map of Seguimi: its bosses get their name and its
--- numbers, which speak of the window, are left out), `resolve(id)` finds the others, `choose(group)` opens one.
function Diagram:set(platform, drawing, width, group, resolve, choose)
    self.scale = math.min(1.35, width / canvasWidth)
    self.width = canvasWidth * self.scale
    self.height = math.floor((drawing.height or canvasHeight) * self.scale)
    self.left = (width - self.width) / 2
    self.used = {}
    self.pane:SetSize(width, self.height)
    local picture = Diagram.picture(platform, drawing)
    if picture and picture.map and not self:drawChart(platform, picture) then
        picture = nil
    end
    if not (picture and picture.map) then
        self:drawGround(drawing, picture)
    end
    local plan = drawing.plan
    if picture then
        plan = drawing.road
    end
    self:drawPlan(plan, drawing.room, grounds[drawing.ground or "stone"])
    for index, row in ipairs(drawing.shapes) do
        self:drawShape(index, row)
    end
    for index = #drawing.shapes + 1, #self.shapes do
        self.shapes[index]:Hide()
    end
    self:drawTrail(drawing.trail)
    local ways = drawing.ways
    self:drawRoad(ways)
    -- A small window has smaller tokens and only the labels of its own.
    local small, tiny = self.scale < 0.8, self.scale < 0.5
    local named = {}
    for _, row in ipairs(drawing.tokens) do
        local kind = row[1]
        if type(kind) == "number" then
            local text = row.text
                or drawing.walk
                    and addon.Widgets.display(addon.DungeonCatalogue.sourceName(resolve(kind)))
            local size = tiny and 28 or small and 32 or 44
            local boss = self:drawBoss(platform, resolve(kind), row[2], row[3], size, text, choose)
            boss:SetAlpha(drawing.focus and not drawing.focus[kind] and 0.4 or 1)
            boss.goal = drawing.goals and drawing.goals[kind] or nil
        else
            local look = tokens[kind] or { kind, tints[row.color] or colors.gold }
            local token = self:take("token", tiny and 23 or small and 26 or 36, newToken)
            token.ring:SetVertexColor(unpack(tints[row.color] or look[2]))
            -- With the order of the stops on the map, its own number goes in the name.
            local number = not drawing.walk and row.number or nil
            local own = ways and next(ways.numbers) and number
            token.glyph:SetShown(own or number == nil)
            if kind == "spell" then
                token.glyph:SetTexture((select(2, addon.ClassGuide.spell(platform, row.spell))))
                token.glyph:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                token.glyph:SetVertexColor(1, 1, 1, 1)
            else
                Diagram.glyph(token.glyph, look[1], colors.text)
            end
            Theme.setText(token.number, not own and number and tostring(number) or "")
            token.mark:SetShown(row[4] ~= nil)
            if row[4] then
                Diagram.glyph(token.mark, row[4], colors.goldTitle)
            end
            local text = row.text or not named[kind] and L.dungeonGuideTokens[kind] or ""
            if own then
                text = text .. " " .. own
            elseif ways and ways.doors[text] then
                text = text .. "\n" .. L.dungeonMap.locked
            end
            Theme.setText(token.label, text)
            named[kind] = true
            self:place(token, row[2], row[3])
            token.goal = drawing.goals and drawing.goals[row.task or kind] or nil
        end
    end
    local north = drawing.north
    if drawing.area then
        local way = {}
        for _, dot in ipairs(ways and ways.dots or {}) do
            way[#way + 1], way[#way + 2] = dot.x, dot.y
        end
        north = Diagram.corner(way, drawing.tokens)
    end
    self:drawNorth(north)
    if drawing.boss then
        self:drawBoss(platform, group, drawing.boss, drawing.bossY or 0.5, tiny and 40 or small and 44 or 62)
            :SetAlpha(1)
    end
    if ways then
        self:drawSigns(ways, drawing.tokens)
    end
    self:partLabels(drawing.area ~= nil or drawing.goals ~= nil)
    for key, pool in pairs(self.pools) do
        for _, token in ipairs(pool) do
            token.plate:SetShown(picture ~= nil and (token.label:GetText() or "") ~= "")
        end
        for index = (self.used[key] or 0) + 1, #pool do
            pool[index]:Hide()
        end
    end
    return self.height
end
