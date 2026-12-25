local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors
-- Round boss portraits drawn by the client from a creature display ID.
-- The Forever client paints a portrait as a black square above every window
-- until its model has loaded (seen by other journal addons), so each one is
-- made on a hidden stage outside the screen and moves into its token only
-- after a wait. A finished portrait keeps its picture when it moves.
local Portrait = {}
addon.BossPortrait = Portrait

local loadSeconds = 3
local pool = {} -- display ID -> finished or loading textures
local waiting = {} -- token -> texture still loading
local stage

local function park(texture)
    if not stage then
        stage = CreateFrame("Frame", nil, UIParent)
        stage:SetSize(64, 64)
        stage:SetPoint("TOPLEFT", UIParent, "TOPRIGHT", 600, 0)
    end
    texture.token = nil
    texture:SetParent(stage)
    texture:ClearAllPoints()
    texture:SetAllPoints(stage)
    texture:Show()
end

local function create(platform, display)
    local draw = platform.api.SetPortraitTextureFromCreatureDisplayID
    if type(draw) ~= "function" then
        return nil
    end
    local texture = (stage or UIParent):CreateTexture(nil, "ARTWORK", nil, 2)
    park(texture)
    if not pcall(draw, texture, display) then
        texture:Hide()
        return nil
    end
    texture.readyAt = (platform:read(platform.api.GetTime) or 0) + loadSeconds
    return texture
end

-- A portrait no other token shows, made now when there is none. False marks
-- a display ID the client refuses.
local function take(platform, display)
    local list = pool[display]
    if list == false then
        return nil
    end
    for _, texture in ipairs(list or {}) do
        if not texture.token then
            return texture
        end
    end
    local texture = create(platform, display)
    if not texture then
        pool[display] = list or false
        return nil
    end
    list = list or {}
    list[#list + 1], pool[display] = texture, list
    return texture
end

local function place(token, texture)
    waiting[token] = nil
    texture:SetParent(token)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER")
    texture:SetSize(token.inner, token.inner)
    texture:Show()
    token.stand:Hide()
end

--- A round token: ring, portrait and level. Until the portrait is ready it
--- shows the initial, or a skull where `skull` is set (the guides).
function Portrait.new(parent, size, skull)
    local token = CreateFrame("Frame", nil, parent)
    token:SetSize(size, size)
    token.inner = size - 6
    token.ring = Theme.disc(token, size, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    token.fill = Theme.disc(token, token.inner, Theme.hex("#0E1713"), "BORDER", 1)
    token.fill:SetPoint("CENTER")
    token.initial = Theme.text(token, size >= 60 and "page" or "body", colors.goldTitle)
    token.initial:SetPoint("CENTER")
    token.stand = token.initial
    if skull then
        token.initial:Hide()
        token.stand = token:CreateTexture(nil, "ARTWORK", nil, 1)
        token.stand:SetSize(math.floor(size * 0.56), math.floor(size * 0.56))
        token.stand:SetPoint("CENTER")
        addon.DungeonGuideDiagram.glyph(token.stand, "kill", colors.goldTitle)
    end
    token.glyph = Theme.icon(token, "treasury", math.floor(size * 0.5), colors.gold)
    token.glyph:SetPoint("CENTER")
    local badge = CreateFrame("Frame", nil, token)
    badge:SetSize(22, 22)
    badge:SetPoint("CENTER", token, "BOTTOMLEFT", math.floor(size * 0.16), math.floor(size * 0.16))
    badge:SetFrameLevel((token:GetFrameLevel() or 1) + 2)
    Theme.disc(badge, 22, colors.frame, "BORDER", 0):SetPoint("CENTER")
    Theme.disc(badge, 20, Theme.hex("#0A0F0D"), "BORDER", 1):SetPoint("CENTER")
    badge.text = Theme.text(badge, "chip", colors.text)
    badge.text:SetPoint("CENTER")
    token.badge = badge
    return token
end

--- Shows a loot source (DungeonCatalogue.lootGroups) on the token.
function Portrait.set(token, platform, group)
    token.ring:SetVertexColor(unpack(group.rare and colors.info or colors.frame))
    token.badge:SetShown(group.level ~= nil)
    Theme.setText(token.badge.text, group.level and tostring(group.level) or "")
    local display = group.portrait
    if token.display == display and token.texture then
        return
    end
    if token.texture then
        waiting[token] = nil
        park(token.texture)
        token.texture = nil
    end
    token.display = display
    token.glyph:SetShown(group.kind ~= "boss")
    Theme.setIcon(token.glyph, group.kind == "container" and "treasury" or "dungeon", colors.gold)
    token.stand:SetShown(group.kind == "boss")
    Theme.setText(token.initial, group.name and group.name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?")
    local texture = display and take(platform, display)
    if texture then
        texture.token, token.texture, waiting[token] = token, texture, texture
        Portrait.settle(platform)
    end
end

--- Moves the portraits that had time to load into their tokens.
function Portrait.settle(platform)
    local now = platform:read(platform.api.GetTime) or 0
    for token, texture in pairs(waiting) do
        if now >= texture.readyAt then
            place(token, texture)
        end
    end
end
