local _, addon = ...
local Theme = addon.Theme

-- Contextual pictures drawn from art the game client already holds: the
-- dungeon journal and finder art, loading screens, zone map tiles and the
-- standard profession icons. Viperium ships none of these files; it only
-- names them, and every lookup falls back to the next candidate.
local Art = {}
addon.Art = Art

-- File stems the client uses for instance art.
Art.dungeonStems = {
    blackfathomDeeps = "BlackfathomDeeps",
    blackrockDepths = "BlackrockDepths",
    deadmines = "Deadmines",
    direMaulEast = "DireMaul",
    direMaulNorth = "DireMaul",
    direMaulWest = "DireMaul",
    gnomeregan = "Gnomeregan",
    lowerBlackrockSpire = "BlackrockSpire",
    maraudon = "Maraudon",
    onyxiasLair = "OnyxiasLair",
    ragefireChasm = "RagefireChasm",
    razorfenDowns = "RazorfenDowns",
    razorfenKraul = "RazorfenKraul",
    scarletArmory = "ScarletMonastery",
    scarletCathedral = "ScarletMonastery",
    scarletGraveyard = "ScarletMonastery",
    scarletLibrary = "ScarletMonastery",
    scholomance = "Scholomance",
    shadowfangKeep = "ShadowfangKeep",
    stockade = "StormwindStockade",
    stratholme = "Stratholme",
    sunkenTemple = "SunkenTemple",
    uldaman = "Uldaman",
    upperBlackrockSpire = "BlackrockSpire",
    wailingCaverns = "WailingCaverns",
    zulfarrak = "ZulFarrak",
}

--- The path of a picture that ships with Viperium.
function Art.addonFile(name)
    return "Interface\\AddOns\\Viperium\\" .. name .. ".tga"
end

-- One original picture for every instance, composed for a wide, low band: a
-- dark, calm left side for text and the subject at two thirds of the width,
-- which stays in sight when a narrower frame crops the sides.
Art.custom = {}
for key in pairs(addon.DungeonData and addon.DungeonData.instances or {}) do
    Art.custom[key] = {
        file = "Cover" .. key:sub(1, 1):upper() .. key:sub(2),
        aspect = 6,
        focus = 0.66,
    }
end
local covers = {}
for _, cover in pairs(Art.custom) do
    covers[Art.addonFile(cover.file)] = cover
end

--- The original picture of a reputation, composed like the instance ones, or
--- nil.
function Art.reputationFile(id)
    local journey = addon.ReputationJourney.get(id)
    local file = journey and journey.cover and Art.addonFile(journey.cover)
    if file and not covers[file] then
        covers[file] = { aspect = 6, focus = 0.66 }
    end
    return file
end

-- Original pictures of the professions, the competitions and the guild. The
-- forge and the workshop share the instance pictures that show an anvil and
-- the gears, battlegrounds the banner of the Warsong Outriders.
Art.professionPictures = {
    [129] = "ProfFirstAid",
    [164] = "CoverBlackrockDepths",
    [165] = "ProfLeather",
    [171] = "ProfAlchemy",
    [182] = "ProfHerbalism",
    [185] = "ProfFishing",
    [186] = "ProfMining",
    [197] = "ProfTailoring",
    [202] = "CoverGnomeregan",
    [333] = "ProfEnchanting",
    [356] = "ProfFishing",
    [393] = "ProfLeather",
}
-- In the order of Locale competitionKinds.
Art.competitionPictures =
    { "ProfFishing", "ProfHerbalism", "EventHunt", "EventDuel", "EventTrophy", "RepWarsong" }

--- The path of a wide picture by its name, ready for a banner.
function Art.picture(name)
    local file = Art.addonFile(name)
    covers[file] = covers[file] or { aspect = 6, focus = 0.66 }
    return file
end

--- The picture of a profession by skill line; the guild fire for others.
function Art.professionPicture(id)
    return Art.picture(Art.professionPictures[id] or "GuildFire")
end

function Art.competitionPicture(kind)
    return Art.picture(Art.competitionPictures[kind] or "EventTrophy")
end

local kept, keeper = {}, nil

--- Asks the client for a picture ahead of its page and keeps it loaded.
function Art.keep(file)
    if kept[file] then
        return
    end
    if not keeper then
        keeper = CreateFrame("Frame")
        keeper:Hide()
    end
    kept[file] = keeper:CreateTexture()
    kept[file]:SetTexture(file)
end

--- Crops the subject of an original picture as a square, for a list row.
function Art.thumbnail(texture, file)
    local cover = covers[file]
    texture:SetTexture(file)
    local half = 1 / cover.aspect / 2
    texture:SetTexCoord(cover.focus - half, cover.focus + half, 0, 1)
end

local icons = "Interface\\Icons\\"
Art.professionIcons = {
    [129] = icons .. "Spell_Holy_SealOfSacrifice",
    [164] = icons .. "Trade_BlackSmithing",
    [165] = icons .. "Trade_LeatherWorking",
    [171] = icons .. "Trade_Alchemy",
    [182] = icons .. "Trade_Herbalism",
    [185] = icons .. "INV_Misc_Food_15",
    [186] = icons .. "Trade_Mining",
    [197] = icons .. "Trade_Tailoring",
    [202] = icons .. "Trade_Engineering",
    [333] = icons .. "Trade_Engraving",
    [356] = icons .. "Trade_Fishing",
    [393] = icons .. "INV_Misc_Pelt_Wolf_01",
}
Art.kindIcons = {
    quest = icons .. "INV_Misc_Book_08",
    dungeon = icons .. "INV_Misc_Key_13",
    crafting = icons .. "INV_Hammer_20",
    tournaments = icons .. "INV_Misc_Trophy_Argent",
}

-- The dungeon journal record for an instance, when the client has one.
local function journal(platform, map)
    local api = platform and platform.api
    if not (map and api and api.EJ_GetInstanceForMap and api.EJ_GetInstanceInfo) then
        return nil
    end
    local id = platform:read(api.EJ_GetInstanceForMap, map)
    if not addon.isInteger(id, 1, 1e7) then
        return nil
    end
    local _, _, background, button, lore = platform:read(api.EJ_GetInstanceInfo, id)
    return { background = background, button = button, lore = lore }
end

local function valid(file)
    return (type(file) == "number" and file > 0) or (type(file) == "string" and file ~= "")
end

--- Candidate files for an instance: "wide" for a banner, "icon" for a tile.
function Art.dungeonFiles(platform, key, map, shape)
    local files = {}
    local function add(file)
        if valid(file) then
            files[#files + 1] = file
        end
    end
    local record = journal(platform, map)
    local stem = key and Art.dungeonStems[key]
    if shape ~= "icon" and key and Art.custom[key] then
        add(Art.addonFile(Art.custom[key].file))
    end
    if shape == "icon" then
        if stem then
            add("Interface\\LFGFrame\\LFGIcon-" .. stem)
        end
        add(record and record.button)
        if stem then
            add("Interface\\EncounterJournal\\UI-EJ-DUNGEONBUTTON-" .. stem)
        end
        return files
    end
    add(record and record.lore)
    add(record and record.background)
    if stem then
        add("Interface\\EncounterJournal\\UI-EJ-LOREBG-" .. stem)
        add("Interface\\LFGFrame\\UI-LFG-BACKGROUND-" .. stem)
        add("Interface\\Glues\\LoadingScreens\\LoadScreen" .. stem)
    end
    return files
end

-- A client file path resolves to a file ID only when the client holds the
-- file; the addon's own loose files and numeric IDs need no check.
function Art.loaded(texture, file)
    if type(file) ~= "string" or file:find("^Interface\\AddOns\\") or not texture.GetTextureFileID then
        return true
    end
    local id = texture:GetTextureFileID()
    return type(id) == "number" and id > 0
end

--- Puts the first file the client can load on the texture.
function Art.setFirst(texture, files)
    for _, file in ipairs(files or {}) do
        if texture:SetTexture(file) ~= false and Art.loaded(texture, file) then
            texture.artFile = file
            return file
        end
    end
    texture.artFile = nil
    texture:SetTexture(nil)
    return nil
end

--- Crops a picture of the given aspect so it covers width x height. Focus is
--- the subject's place as a share of the width (the middle by default): a crop
--- of the sides leaves the subject at the same share of the frame.
function Art.cover(texture, width, height, aspect, focus)
    aspect, focus = aspect or 2, focus or 0.5
    if not (width and height and width > 0 and height > 0) then
        texture:SetTexCoord(0, 1, 0, 1)
        return
    end
    local frame = width / height
    if frame > aspect then
        local visible = aspect / frame
        texture:SetTexCoord(0, 1, (1 - visible) / 2, (1 + visible) / 2)
    else
        local visible = frame / aspect
        local left = focus * (1 - visible)
        texture:SetTexCoord(left, left + visible, 0, 1)
    end
end

--- Crops the picture a texture was given, by its own proportions.
function Art.coverFile(texture, file, width, height)
    local cover = covers[file]
    Art.cover(texture, width, height, cover and cover.aspect, cover and cover.focus)
end

--- The outdoor zone of an instance in the catalogue.
function Art.instanceZone(key)
    local instance = key and addon.DungeonData and addon.DungeonData.instances[key]
    return instance and instance.zone or nil
end

-- Tiles of the first art layer of a map, scaled to cover the canvas. The
-- canvas is a child of a frame that clips, so the overflow is cut.
function Art.drawMap(canvas, platform, map, width, height, tiles, alpha)
    for _, texture in ipairs(tiles) do
        texture:Hide()
    end
    local api = platform and platform.api and platform.api.C_Map
    if not (map and api and width and height and width > 0 and height > 0) then
        return false
    end
    local layers = platform:read(api.GetMapArtLayers, map)
    local layer = type(layers) == "table" and layers[1]
    if
        type(layer) ~= "table"
        or not addon.isInteger(layer.tileWidth, 1, 8192)
        or not addon.isInteger(layer.tileHeight, 1, 8192)
        or not addon.isInteger(layer.layerWidth, 1, 32768)
        or not addon.isInteger(layer.layerHeight, 1, 32768)
    then
        return false
    end
    local columns = math.ceil(layer.layerWidth / layer.tileWidth)
    local rows = math.ceil(layer.layerHeight / layer.tileHeight)
    if columns * rows > 24 then
        return false
    end
    local files = platform:read(api.GetMapArtLayerTextures, map, 1)
    if type(files) ~= "table" or #files < columns * rows then
        return false
    end
    local scale = math.max(width / layer.layerWidth, height / layer.layerHeight)
    local left = (width - scale * layer.layerWidth) / 2
    local top = (height - scale * layer.layerHeight) / 2
    for index = 1, columns * rows do
        local texture = tiles[index] or canvas:CreateTexture(nil, "BACKGROUND")
        tiles[index] = texture
        local x = ((index - 1) % columns) * layer.tileWidth
        local y = math.floor((index - 1) / columns) * layer.tileHeight
        local tileWidth = math.min(layer.tileWidth, layer.layerWidth - x)
        local tileHeight = math.min(layer.tileHeight, layer.layerHeight - y)
        texture:SetTexture(files[index])
        texture:SetTexCoord(0, tileWidth / layer.tileWidth, 0, tileHeight / layer.tileHeight)
        texture:ClearAllPoints()
        texture:SetPoint("TOPLEFT", left + x * scale, -top - y * scale)
        texture:SetSize(tileWidth * scale, tileHeight * scale)
        texture:SetAlpha(alpha or 1)
        texture:Show()
    end
    return true
end

--- A banner picture: the instance art or the zone map behind a shade that
--- keeps text on the left readable. banner:set(subject) takes
--- { file, dungeonKey, map, zone, icon }; banner:redraw() follows size changes.
--- quiet hides the glyph when nothing can be drawn; dim darkens the picture.
function Art.banner(parent, platform, shadeFrom, quiet, dim)
    local frame = CreateFrame("Frame", nil, parent)
    if frame.SetClipsChildren then
        frame:SetClipsChildren(true)
    end
    local canvas = CreateFrame("Frame", nil, frame)
    canvas:SetAllPoints()
    frame.canvas = canvas
    local tiles = {}
    local picture = canvas:CreateTexture(nil, "ARTWORK")
    picture:SetAllPoints()
    frame.picture = picture
    local fallback = Theme.icon(canvas, "activities", 56, Theme.colors.gold)
    fallback:SetPoint("CENTER")
    fallback:SetAlpha(0.35)
    local shade = canvas:CreateTexture(nil, "OVERLAY")
    shade:SetPoint("TOPLEFT")
    shade:SetPoint("BOTTOMLEFT")
    local from = shadeFrom or Theme.hex("#0A0F0D", 0.95)
    Theme.gradient(shade, from, { from[1], from[2], from[3], 0 }, "HORIZONTAL")
    if dim then
        -- An even darkening for text laid over the whole picture.
        local layer = canvas:CreateTexture(nil, "ARTWORK", nil, 7)
        layer:SetAllPoints()
        layer:SetColorTexture(from[1], from[2], from[3], dim)
    end
    local veil = canvas:CreateTexture(nil, "OVERLAY")
    veil:SetPoint("BOTTOMLEFT")
    veil:SetPoint("BOTTOMRIGHT")
    Theme.gradient(veil, { from[1], from[2], from[3], 0.85 }, { from[1], from[2], from[3], 0 })

    function frame.redraw()
        local subject = frame.subject
        local width, height = frame:GetWidth(), frame:GetHeight()
        shade:SetWidth(math.max(1, (width or 0) * 0.55))
        veil:SetHeight(math.max(1, (height or 0) * 0.45))
        if not subject then
            return
        end
        local files = subject.file and { subject.file }
            or Art.dungeonFiles(platform, subject.dungeonKey, subject.map, "wide")
        local file = Art.setFirst(picture, files)
        local drawn
        if file then
            Art.coverFile(picture, file, width, height)
            picture:Show()
            for _, texture in ipairs(tiles) do
                texture:Hide()
            end
            drawn = true
        else
            picture:Hide()
            drawn = Art.drawMap(canvas, platform, subject.map, width, height, tiles, 0.9)
                or Art.drawMap(canvas, platform, subject.zone, width, height, tiles, 0.9)
        end
        fallback:SetShown(not drawn and not quiet)
        frame.drawn = drawn
        Theme.setIcon(fallback, subject.icon or "dungeon", Theme.colors.gold)
    end

    function frame.set(_, subject)
        frame.subject = subject
        frame.redraw()
    end

    frame:SetScript("OnSizeChanged", frame.redraw)
    return frame
end

--- The picture for a Home suggestion, or nil to keep its item icon.
function Art.adviceTile(platform, row)
    local target = type(row.target) == "table" and row.target or {}
    if target.special then
        return nil -- The item is the subject, not the zone.
    end
    if row.gather then
        -- Gathering shows its material, else the map of its zone.
        if row.item then
            return nil
        elseif row.map then
            return { map = row.map, glyph = row.icon }
        end
    end
    if row.page == "rewardRecipeMaterials" then
        local icon = Art.professionIcons[target.id]
        if row.item or not icon then
            return row.item == nil and { files = { Art.kindIcons.crafting }, glyph = row.icon } or nil
        end
        return { files = { icon }, glyph = row.icon }
    end
    if target.dungeonKey then
        local files =
            Art.dungeonFiles(platform, target.dungeonKey, target.activity and target.activity.mapID, "icon")
        return {
            files = files,
            map = Art.instanceZone(target.dungeonKey),
            glyph = row.icon,
        }
    end
    if target.map then
        return { map = target.map, files = nil, glyph = row.icon }
    end
    if row.item then
        return nil
    end
    local icon = Art.kindIcons[row.icon]
    return icon and { files = { icon }, glyph = row.icon } or nil
end

--- The banner subject for a Home suggestion: its dungeon or its zone.
function Art.leadSubject(row)
    local target = type(row.target) == "table" and row.target or nil
    if not target then
        return nil
    end
    if target.dungeonKey then
        return {
            dungeonKey = target.dungeonKey,
            map = target.activity and target.activity.mapID,
            zone = Art.instanceZone(target.dungeonKey),
            icon = "dungeon",
        }
    end
    if target.map and row.page == "rewardExperience" then
        return { map = target.map, icon = "quest" }
    end
    return nil
end

local classAtlas = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local classCoords = {
    [1] = { 0, 0.25, 0, 0.25 },
    [2] = { 0, 0.25, 0.5, 0.75 },
    [3] = { 0, 0.25, 0.25, 0.5 },
    [4] = { 0.49609375, 0.7421875, 0, 0.25 },
    [5] = { 0.49609375, 0.7421875, 0.25, 0.5 },
    [7] = { 0.25, 0.49609375, 0.25, 0.5 },
    [8] = { 0.25, 0.49609375, 0, 0.25 },
    [9] = { 0.7421875, 0.98828125, 0.25, 0.5 },
    [11] = { 0.7421875, 0.98828125, 0, 0.25 },
}

--- Puts the class emblem inside a Theme.roundAvatar, over its initial. An
--- unknown class, or a client without the picture, keeps the initial.
function Art.setPortrait(avatar, classID)
    local coords = classCoords[classID]
    local portrait = avatar.portrait
    if not portrait and coords then
        portrait = avatar:CreateTexture(nil, "ARTWORK")
        local size = avatar:GetWidth() - 4
        portrait:SetSize(size, size)
        portrait:SetPoint("CENTER")
        if avatar.CreateMaskTexture and portrait.AddMaskTexture then
            local mask = avatar:CreateMaskTexture()
            mask:SetTexture("Interface\\AddOns\\Viperium\\Disc.tga")
            mask:SetAllPoints(portrait)
            portrait:AddMaskTexture(mask)
            portrait.round = true
        end
        portrait.ready = Art.loaded(portrait, classAtlas)
        avatar.portrait = portrait
    end
    local shown = coords ~= nil and portrait ~= nil and portrait.ready
    if portrait then
        portrait:SetShown(shown)
        if shown then
            local inset = portrait.round and 0.012 or 0.03
            portrait:SetTexCoord(coords[1] + inset, coords[2] - inset, coords[3] + inset, coords[4] - inset)
        end
    end
    avatar.initial:SetShown(not shown)
end

--- The banner subject for a catalogued instance.
function Art.dungeonSubject(key)
    local instance = key and addon.DungeonData and addon.DungeonData.instances[key]
    if not instance then
        return nil
    end
    return { dungeonKey = key, map = instance.map, zone = instance.zone, icon = "dungeon" }
end

--- A small framed icon: a thin gold edge around a game icon.
function Art.iconTile(parent, size)
    local tile = CreateFrame("Frame", nil, parent)
    tile:SetSize(size, size)
    Theme.rectangle(tile, Theme.colors.frameShadow, "BORDER"):SetAllPoints()
    tile.edges = Theme.outline(tile, Theme.colors.frame)
    tile.icon = tile:CreateTexture(nil, "ARTWORK")
    tile.icon:SetPoint("TOPLEFT", 1, -1)
    tile.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return tile
end

function Art.setIconTile(tile, file)
    tile:SetShown(file ~= nil and Art.setFirst(tile.icon, { file }) ~= nil)
end

-- Pictures of an event whose place names no catalogued dungeon.
local eventPictures = { pvp = "RepWarsong", competition = "EventTrophy" }

--- The banner subject for a calendar event: the dungeon whose name appears
--- in its place, otherwise a picture that fits its kind.
function Art.eventSubject(kind, location)
    local text = type(location) == "string" and location:lower() or ""
    local instances = addon.DungeonData and addon.DungeonData.instances or {}
    if text ~= "" then
        local best, length
        for key, instance in pairs(instances) do
            for _, name in ipairs(instance.names or {}) do
                local lowered = name:lower()
                if #lowered > 3 and text:find(lowered, 1, true) and (not length or #lowered > length) then
                    best, length = key, #lowered
                end
            end
        end
        if best then
            return Art.dungeonSubject(best)
        end
    end
    return { file = Art.picture(eventPictures[kind] or "GuildFire") }
end

-- Role icons for the equipment pages; a Druid gets its forms.
local roleIcons = {
    TANK = "Ability_Defend",
    HEALER = "Spell_Holy_Heal",
    physical = "Ability_MeleeDamage",
    caster = "Spell_Fire_Fireball02",
}
local druidIcons = {
    TANK = "Ability_Racial_BearForm",
    HEALER = "Spell_Nature_HealingTouch",
    physical = "Ability_Druid_CatForm",
    caster = "Spell_Nature_StarFall",
}

function Art.roleIcon(mode, classID)
    local name = (classID == 11 and druidIcons[mode]) or roleIcons[mode] or "INV_Misc_QuestionMark"
    return icons .. name
end
