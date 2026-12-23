local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
-- The positions of an encounter seen from above: boss in the middle, tank on
-- the left, the others where the plan wants them. Shapes and glyphs are white
-- in GuideTokens.tga and take their color here.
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
}
local shapes = { cone = 0, area = 1, puddle = 2, ring = 3 }
local danger, safe = colors.danger, colors.success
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
    region:SetTexCoord(left, right, (y + 1) / 256, (y + 63) / 256)
    region:SetVertexColor(unpack(color))
end

local function shape(region, name, color, flipped)
    local x = shapes[name] * 128
    local left, right = (x + 1) / 512, (x + 127) / 512
    if flipped then
        left, right = right, left
    end
    region:SetTexture(texture)
    region:SetTexCoord(left, right, 129 / 256, 255 / 256)
    region:SetVertexColor(unpack(color))
end

-- Positions are fractions of the drawing; sizes are units of the screen.
-- Shapes: { kind, x, y, width, height, color, flipped }.
-- Tokens: { kind, x, y, glyph shown beside it }.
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

local tokenSize = 36

local function newToken(self)
    local token = CreateFrame("Frame", nil, self.top)
    token:SetSize(tokenSize, tokenSize)
    token.ring = Theme.disc(token, tokenSize, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    Theme.disc(token, tokenSize - 5, Theme.hex("#0E1713"), "BORDER", 1):SetPoint("CENTER")
    token.glyph = token:CreateTexture(nil, "ARTWORK")
    token.glyph:SetSize(20, 20)
    token.glyph:SetPoint("CENTER")
    token.mark = token:CreateTexture(nil, "OVERLAY")
    token.mark:SetSize(24, 24)
    token.mark:SetPoint("CENTER", token, "TOPRIGHT", 4, 0)
    token.label = Theme.text(token, "label", colors.text)
    token.label:SetPoint("TOP", token, "BOTTOM", 0, -1)
    return token
end

function Diagram.new(parent, height)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetHeight(height)
    local floor = pane:CreateTexture(nil, "BACKGROUND")
    floor:SetTexture(floorTexture)
    floor:SetAllPoints()
    Theme.outline(pane, colors.divider)
    local top = CreateFrame("Frame", nil, pane)
    top:SetAllPoints()
    top:SetFrameLevel((pane:GetFrameLevel() or 1) + 2)
    local self = setmetatable({ pane = pane, top = top, height = height, shapes = {}, tokens = {} }, Diagram)
    self.boss = addon.BossPortrait.new(top, 62)
    return self
end

local function at(region, pane, width, height, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", pane, "TOPLEFT", math.floor(x * width), -math.floor(y * height))
end

--- Draws a plan around the portrait of an encounter.
function Diagram:set(platform, plan, group, width)
    local drawing = scenes[plan] or scenes.simple
    local pane, height = self.pane, self.height
    pane:SetWidth(width)
    -- A narrow panel shrinks the areas with the distances.
    local scale = math.min(1, width / 480)
    for index, row in ipairs(drawing.shapes) do
        local region = self.shapes[index]
        if not region then
            region = pane:CreateTexture(nil, "ARTWORK")
            self.shapes[index] = region
        end
        local kind, color = row[1], { row[6][1], row[6][2], row[6][3], 0.85 }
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
        region:SetSize(row[4] * scale, kind == "wall" and row[5] or row[5] * scale)
        at(region, pane, width, height, row[2], row[3])
        region:Show()
    end
    for index = #drawing.shapes + 1, #self.shapes do
        self.shapes[index]:Hide()
    end
    local named = {}
    for index, row in ipairs(drawing.tokens) do
        local token = self.tokens[index] or newToken(self)
        self.tokens[index] = token
        local kind = tokens[row[1]]
        token.ring:SetVertexColor(unpack(kind[2]))
        Diagram.glyph(token.glyph, kind[1], colors.text)
        token.mark:SetShown(row[4] ~= nil)
        if row[4] then
            Diagram.glyph(token.mark, row[4], colors.goldTitle)
        end
        Theme.setText(token.label, named[row[1]] and "" or L.dungeonGuideTokens[row[1]])
        named[row[1]] = true
        at(token, pane, width, height, row[2], row[3])
        token:Show()
    end
    for index = #drawing.tokens + 1, #self.tokens do
        self.tokens[index]:Hide()
    end
    at(self.boss, pane, width, height, drawing.boss, drawing.bossY or 0.5)
    addon.BossPortrait.set(self.boss, platform, group)
    self.boss.badge:Hide()
end
