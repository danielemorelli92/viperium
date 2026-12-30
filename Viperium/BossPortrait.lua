local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors
-- Round boss portraits drawn by the client from a creature display ID.
-- The Forever client paints a portrait as a black square above every window
-- until its model has loaded (seen by other journal addons), so each one is
-- made on a hidden stage outside the screen and moves into its token only
-- after a wait. A finished portrait keeps its picture when it moves.
--
-- The wait is spent ahead of time: from the login on, `prepare` makes the
-- portraits of every dungeon one at a time, out of combat, and the pages
-- find them on the stage. A token off the screen gives its portrait back,
-- so Bottini and Guida share them.
local Portrait = {
    every = 0.2, -- seconds between two portraits made ahead
    spare = 2, -- of the open dungeon, besides the list: title and drawing
}
addon.BossPortrait = Portrait

local loadSeconds = 3
local pool = {} -- display ID -> finished or loading textures
local waiting = {} -- token -> texture still loading
local stage, driver
local owner -- the core whose dungeons are prepared
local dungeons = {} -- keys still to prepare, the likeliest first
local queue = {} -- { display, copies } still to make, the next one last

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

-- Asks for a portrait of every boss, and `spare` more of each; the first
-- one, which a page opens on, has one more in any case. Some bosses share
-- their looks: each one needs its own.
local function ask(groups, spare)
    local asked, uses = {}, {}
    for index, group in ipairs(groups) do
        local display = group.portrait
        if display and pool[display] ~= false then
            uses[display] = (uses[display] or 0) + 1
            asked[#asked + 1] = { display, uses[display] + math.max(spare, index == 1 and 1 or 0) }
        end
    end
    for index = #asked, 1, -1 do
        queue[#queue + 1] = asked[index]
    end
end

-- Makes the next portrait asked for ahead; false when none is left.
local function makeNext(platform)
    while true do
        local wanted = queue[#queue]
        if wanted then
            local list = pool[wanted[1]]
            if list == false or list and #list >= wanted[2] then
                queue[#queue] = nil
            else
                local texture = create(platform, wanted[1])
                if texture then
                    list = list or {}
                    list[#list + 1] = texture
                end
                pool[wanted[1]] = list or false
                if not texture then
                    queue[#queue] = nil
                end
                return true
            end
        elseif dungeons[1] then
            -- One of each boss, and the first one also for the page title.
            ask(addon.DungeonCatalogue.lootGroups(table.remove(dungeons, 1)).groups, 0)
        else
            return false
        end
    end
end

-- Runs only while a portrait is loading or still to be made.
local function drive(platform)
    if not driver then
        driver = CreateFrame("Frame")
    end
    if driver.running then
        return
    end
    driver.running = true
    local passed = 0
    driver:SetScript("OnUpdate", function(frame, elapsed)
        passed = passed + (elapsed or 0)
        if passed < Portrait.every and not addon.releaseBlocked then
            return
        end
        passed = 0
        local left = false
        if not addon.releaseBlocked then
            Portrait.settle(platform)
            left = #queue > 0 or #dungeons > 0
            if left and owner:ready() and not platform:inCombat() then
                left = makeNext(platform)
            end
        end
        if addon.releaseBlocked or not left and not next(waiting) then
            frame.running = nil
            frame:SetScript("OnUpdate", nil)
        end
    end)
end

local function available(platform)
    return type(platform.api.SetPortraitTextureFromCreatureDisplayID) == "function"
end

--- Asks for the portraits of an open dungeon before all the others, enough
--- for every place a page shows them in.
function Portrait.stock(core, key)
    local journal = available(core.platform) and addon.DungeonCatalogue.lootGroups(key)
    if not journal then
        return
    end
    owner = core
    -- A copy of every boss comes before the second ones.
    for spare = Portrait.spare, 0, -1 do
        ask(journal.groups, spare)
    end
    if #queue > 0 then
        drive(core.platform)
    end
end

--- Makes the portraits of every dungeon in the background, once a session:
--- the dungeon the pages open on, the suited ones, the raids, the others.
function Portrait.prepare(core)
    if Portrait.prepared or not available(core.platform) then
        return
    end
    Portrait.prepared = true
    local Model = addon.DungeonLootModel
    local member = core.roster and core.roster.members and core.roster.members[core.character]
    local level = member and member.level
    local shelves = Model.shelves(level)
    for _, shelf in ipairs({ shelves[1], shelves[3], shelves[2] }) do
        for _, entry in ipairs(shelf) do
            dungeons[#dungeons + 1] = entry.key
        end
    end
    owner = core
    Portrait.stock(core, Model.initial(core.platform, level))
    drive(core.platform)
end

--- Whether a portrait is loading or still to be made.
function Portrait.busy()
    return driver ~= nil and driver.running == true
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

-- Gives the portrait back; another token may take it.
local function release(token)
    waiting[token] = nil
    if token.texture then
        park(token.texture)
        token.texture = nil
    end
end

local function claim(token)
    local platform, display = token.platform, token.display
    token.stand:SetShown(token.boss)
    local texture = display and take(platform, display)
    if texture then
        texture.token, token.texture, waiting[token] = token, texture, texture
        Portrait.settle(platform)
        if waiting[token] then
            drive(platform)
        end
    end
end

--- A round token: ring, portrait and level. Until the portrait is ready it
--- shows a skull, never a letter.
function Portrait.new(parent, size)
    local token = CreateFrame("Frame", nil, parent)
    token:SetSize(size, size)
    token.inner = size - 6
    token.ring = Theme.disc(token, size, colors.frame, "BORDER", 0)
    token.ring:SetPoint("CENTER")
    token.fill = Theme.disc(token, token.inner, Theme.hex("#0E1713"), "BORDER", 1)
    token.fill:SetPoint("CENTER")
    token.stand = token:CreateTexture(nil, "ARTWORK", nil, 1)
    token.stand:SetSize(math.floor(size * 0.56), math.floor(size * 0.56))
    token.stand:SetPoint("CENTER")
    addon.DungeonGuideDiagram.glyph(token.stand, "kill", colors.goldTitle)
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
    token:SetScript("OnHide", release)
    token:SetScript("OnShow", function()
        if token.platform and not token.texture then
            claim(token)
        end
    end)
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
    release(token)
    token.platform, token.display, token.boss = platform, display, group.kind == "boss"
    token.glyph:SetShown(group.kind ~= "boss")
    Theme.setIcon(token.glyph, group.kind == "container" and "treasury" or "dungeon", colors.gold)
    claim(token)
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
