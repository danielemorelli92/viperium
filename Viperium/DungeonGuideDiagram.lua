local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- Drawings of the guides, seen from above: where to stand in an encounter
-- (the scenes below, one per plan, or one of its own) and the maps of a way
-- through. Shapes and glyphs are white in GuideTokens.tga and take their color
-- here. An encounter stands on a painted floor, a map on its painting. Under a plan
-- without one GuideFloor.tga gives the relief, black and more or less see-through:
-- it lies over the ground and the roads, which bring the color.
local Diagram = {}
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
-- The dots of a way: the space between them, how far they go in a second, and the
-- seconds between two moves.
local trailGap, trailSpeed, trailStep = 24, 26, 1 / 30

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
        dot:SetAlpha(math.max(0, math.min(1, at / trail.gap * 2, (trail.length - at) / trail.gap * 2)))
        at = at + trail.gap
    end
end

-- The way to go: a line of dots that flow towards its end. It moves only while the
-- drawing is on screen, a few times a second, and moves the same textures.
function Diagram:drawTrail(row)
    local path, color = row and row.path or {}, row and row.color
    local gap, legs, length = trailGap * self.scale, {}, 0
    for index = 1, #path - 3, 2 do
        local x, y = path[index] * self.width, path[index + 1] * self.height
        local dx, dy = path[index + 2] * self.width - x, path[index + 3] * self.height - y
        local own = math.sqrt(dx * dx + dy * dy)
        length = length + own
        legs[#legs + 1] = { x = x, y = y, dx = dx, dy = dy, length = own, till = length }
    end
    local count = length > 0 and math.ceil(length / gap) or 0
    for index = 1, count do
        local dot = self.dots[index]
        if not dot then
            dot = self.middle:CreateTexture(nil, "OVERLAY")
            self.dots[index] = dot
        end
        dot:SetColorTexture(color[1], color[2], color[3], 1)
        dot:SetSize(11 * self.scale, 11 * self.scale)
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

-- The dots of the whole road, still: a stretch walked twice has them once.
function Diagram:drawRoads(ways)
    local gap, laid, count = 15 * self.scale, {}, 0
    self.steady = self.steady or {}
    local function lay(path, color)
        local rest = gap / 2
        -- A way that starts beside the road is joined to it.
        local sx, sy, near, best = path[1] * self.width, path[2] * self.height, nil, nil
        for _, dot in ipairs(laid) do
            local far = math.sqrt((dot[1] - sx) ^ 2 + (dot[2] - sy) ^ 2)
            if not best or far < best then
                near, best = dot, far
            end
        end
        if near and best > gap and best < 90 * self.scale then
            local joined = { near[1] / self.width, near[2] / self.height }
            for _, value in ipairs(path) do
                joined[#joined + 1] = value
            end
            path = joined
        end
        for index = 1, #path - 3, 2 do
            local x, y = path[index] * self.width, path[index + 1] * self.height
            local dx, dy = path[index + 2] * self.width - x, path[index + 3] * self.height - y
            local length = math.sqrt(dx * dx + dy * dy)
            while rest <= length and length > 0 do
                local px, py, free = x + dx * rest / length, y + dy * rest / length, true
                for _, dot in ipairs(laid) do
                    local ox, oy = dot[1] - px, dot[2] - py
                    if ox * ox + oy * oy < gap * gap * 0.72 then
                        free = false
                        break
                    end
                end
                if free then
                    laid[#laid + 1] = { px, py }
                    count = count + 1
                    local dot = self.steady[count]
                    if not dot then
                        dot = { Theme.disc(self.middle, 11, colors.frame), Theme.disc(self.middle, 7, colors.frame) }
                        dot[1]:SetDrawLayer("OVERLAY", 0)
                        dot[2]:SetDrawLayer("OVERLAY", 1)
                        self.steady[count] = dot
                    end
                    for at, size in ipairs({ 11, 7 }) do
                        local tone = at == 1 and { 0.02, 0.04, 0.03 } or color
                        dot[at]:SetVertexColor(tone[1], tone[2], tone[3], at == 1 and 0.75 or 1)
                        dot[at]:SetSize(size * self.scale, size * self.scale)
                        dot[at]:ClearAllPoints()
                        dot[at]:SetPoint("CENTER", self.pane, "TOPLEFT", self.left + px, -py)
                        dot[at]:Show()
                    end
                end
                rest = rest + gap
            end
            rest = rest - length
        end
    end
    for _, path in ipairs(ways and ways.roads or {}) do
        lay(path, colors.goldBright)
    end
    for _, path in ipairs(ways and ways.detours or {}) do
        lay(path, Diagram.questColor)
    end
    for index = count + 1, #self.steady do
        self.steady[index][1]:Hide()
        self.steady[index][2]:Hide()
    end
end
Diagram.questColor = Theme.hex("#6CC4F0")

local marks = { take = "!", hand = "?" }
local function newBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(22, 22)
    badge.ring = Theme.disc(badge, 22, colors.frame, "BORDER", 0)
    badge.ring:SetPoint("CENTER")
    badge.fill = Theme.disc(badge, 18, Theme.hex("#0E1713"), "BORDER", 1)
    badge.fill:SetPoint("CENTER")
    badge.text = Theme.text(badge, "body", colors.goldBright)
    badge.text:SetPoint("CENTER")
    badge.target = Theme.disc(badge, 9, Diagram.questColor, "ARTWORK")
    badge.target:SetPoint("CENTER")
    return badge
end

-- The number of a stop on the left of its token, what a quest asks on its right.
function Diagram:badge(x, y, side, text, color)
    local badge = self:take("badge", 22, newBadge)
    badge:SetFrameLevel((self.top:GetFrameLevel() or 1) + 6)
    badge.ring:SetVertexColor(unpack(color))
    badge.text:SetTextColor(unpack(color))
    Theme.setText(badge.text, text or "")
    Theme.setText(badge.label, "")
    badge.target:SetShown(text == nil)
    self:place(badge, x + side * 21 * self.scale / self.width, y - 16 * self.scale / self.height)
end

function Diagram:drawMarks(ways, tokens_)
    for _, token in ipairs(tokens_) do
        local number = ways.numbers[token.task or token[1]]
        if number then
            self:badge(token[2], token[3], -1, tostring(number), colors.goldTitle)
        end
    end
    for _, mark in ipairs(ways.marks) do
        self:badge(mark[2], mark[3], 1, marks[mark[1]], Diagram.questColor)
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
--- the middle, `resolve(id)` finds the others, `choose(group)` opens one.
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
    self:drawRoads(drawing.ways)
    -- A small window has smaller tokens and only the labels of its own.
    local small, tiny = self.scale < 0.8, self.scale < 0.5
    local named = {}
    for _, row in ipairs(drawing.tokens) do
        local kind = row[1]
        if type(kind) == "number" then
            self:drawBoss(
                platform,
                resolve(kind),
                row[2],
                row[3],
                tiny and 28 or small and 32 or 44,
                row.text,
                choose
            ):SetAlpha(drawing.focus and not drawing.focus[kind] and 0.4 or 1)
        else
            local look = tokens[kind] or { kind, tints[row.color] or colors.gold }
            local token = self:take("token", tiny and 23 or small and 26 or 36, newToken)
            token.ring:SetVertexColor(unpack(tints[row.color] or look[2]))
            token.glyph:SetShown(row.number == nil)
            if kind == "spell" then
                token.glyph:SetTexture((select(2, addon.ClassGuide.spell(platform, row.spell))))
                token.glyph:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                token.glyph:SetVertexColor(1, 1, 1, 1)
            else
                Diagram.glyph(token.glyph, look[1], colors.text)
            end
            Theme.setText(token.number, row.number and tostring(row.number) or "")
            token.mark:SetShown(row[4] ~= nil)
            if row[4] then
                Diagram.glyph(token.mark, row[4], colors.goldTitle)
            end
            local text = row.text or not named[kind] and L.dungeonGuideTokens[kind] or ""
            local note = drawing.ways and drawing.ways.notes[row.text]
            Theme.setText(token.label, note and text .. "\n|cffE08A7A" .. note .. "|r" or text)
            named[kind] = true
            self:place(token, row[2], row[3])
        end
    end
    if drawing.boss then
        self:drawBoss(platform, group, drawing.boss, drawing.bossY or 0.5, tiny and 40 or small and 44 or 62)
            :SetAlpha(1)
    end
    if drawing.ways then
        self:drawMarks(drawing.ways, drawing.tokens)
    end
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
