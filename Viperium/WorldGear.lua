local _, addon = ...
-- Equipment found outside the dungeons (WorldGearData): quests, recipes,
-- merchants, reputations, creatures of the world, random drops and player
-- versus player rewards. The stats in the data only choose which items are
-- worth asking the client for: the comparison always reads the real item.
local World = {}
addon.WorldGear = World

local data = addon.WorldGearData

-- The best items kept for each kind of source and slot.
World.perKind = 4
-- Points an effect may add for each item level, until the client reads it.
World.effectPerLevel = 0.3
-- Items this far below the character's level are left out.
World.levelsBelow = 25
-- Below this level nobody crosses the world for a piece.
World.travelLevel = 10

local slotLists = {
    HeadSlot = { "Head" },
    NeckSlot = { "Neck" },
    ShoulderSlot = { "Shoulder" },
    BackSlot = { "Back" },
    ChestSlot = { "Chest" },
    WristSlot = { "Wrist" },
    HandsSlot = { "Hands" },
    WaistSlot = { "Waist" },
    LegsSlot = { "Legs" },
    FeetSlot = { "Feet" },
    Finger0Slot = { "Finger" },
    Finger1Slot = { "Finger" },
    Trinket0Slot = { "Trinket" },
    Trinket1Slot = { "Trinket" },
    MainHandSlot = { "Weapon" },
    SecondaryHandSlot = { "OffHand", "Weapon" },
    RangedSlot = { "Ranged" },
}
local letters = {
    a = "strength",
    b = "agility",
    c = "stamina",
    d = "intellect",
    e = "healing",
    f = "spellDamage",
    g = "spirit",
    h = "attackPower",
    i = "hit",
    j = "crit",
    k = "haste",
    l = "expertise",
    m = "defense",
    n = "blockRating",
    o = "blockValue",
    p = "dodge",
    q = "parry",
    r = "armor",
    s = "mana",
    t = "weaponDps",
    u = "rangedAttackPower",
    A = "arcaneDamage",
    P = "spellPiercing",
    D = "physicalDamage",
    F = "fireDamage",
    R = "frostDamage",
    H = "holyDamage",
    N = "natureDamage",
    S = "shadowDamage",
}
local kinds = {
    q = "quest",
    c = "recipe",
    b = "recipe",
    r = "reputation",
    v = "vendor",
    d = "world",
    w = "world",
    p = "pvp",
}
World.kinds = { "quest", "recipe", "reputation", "vendor", "world", "pvp" }

-- A weapon may take the place of two: no plain value of what is worn there.
local weaponSlots = { MainHandSlot = true, SecondaryHandSlot = true }

local parsed = {}
local function list(name)
    local rows = parsed[name]
    if not rows then
        rows = {}
        for id, needs, level, classes, stats, effect, sources in
            data.items[name]:gmatch("(%d+);(%d+);(%d+);(%x*);([^;\n]*);(x?);([^\n]+)")
        do
            rows[#rows + 1] = {
                id = tonumber(id),
                needs = tonumber(needs),
                level = tonumber(level),
                classes = classes,
                stats = stats,
                effect = effect ~= "",
                sources = sources,
            }
        end
        parsed[name] = rows
    end
    return rows
end
World.list = list

-- A bow or a gun is worth its own damage weight, not the one of a hand weapon.
local function weightOf(weights, stat, ranged)
    return stat == "weaponDps" and ranged and weights.rangedDps or weights[stat] or 0
end

--- What the stats of a row are worth to `weights`, with room for an effect.
function World.value(row, weights, ranged)
    local sum = row.effect and row.level * World.effectPerLevel or 0
    for letter, amount in row.stats:gmatch("(%a)([%d%.]+)") do
        sum = sum + weightOf(weights, letters[letter], ranged) * tonumber(amount)
    end
    return sum
end

-- The character's profession { id, rank, … }, nil without it.
function World.profession(core, id)
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions
    for _, row in ipairs(professions and professions.values or {}) do
        if row.id == id then
            return not (professions.removed and professions.removed[id]) and row or nil
        end
    end
    return nil
end

local function zoneName(platform, zone)
    local map = zone and platform.api.C_Map
    local name = map and platform:read(map.GetAreaInfo, zone)
    return addon.Profile.validText(name, 160) and name or nil
end

local function standing(rank)
    local label = _G["FACTION_STANDING_LABEL" .. rank]
    return addon.Profile.validText(label, 80) and label or nil
end

-- The first lands of the Horde, each with its city and with where one walks from
-- there: Durotar, Mulgore, Tirisfal Glades and Zephras Isle. By map, and by the
-- zone written in the codes.
local function landsOf(groups)
    local found = {}
    for land, ids in pairs(groups) do
        for _, id in ipairs(ids) do
            found[id] = land
        end
    end
    return found
end
local mapLands = landsOf({
    D = { 1411, 1454 },
    M = { 1412, 1456 },
    DM = { 1413, 1440, 1441, 1442 },
    T = { 1420, 1421, 1424, 1458 },
    Z = { 2521, 2665 },
})
local zoneLands = landsOf({
    D = { 14, 363, 1637, 2437 },
    M = { 215, 220, 1638 },
    DM = { 17, 331, 400, 406, 718 },
    T = { 85, 130, 154, 267, 1497, 16611 },
    Z = { 16593 },
})

local function playerMap(platform)
    local maps = platform.api.C_Map
    return maps and platform:read(maps.GetBestMapForUnit, "player") or 0
end

local function near(land, other)
    return land ~= nil and other ~= nil and land:find("[" .. other .. "]") ~= nil
end

-- The merchant of a piece nearest to the character, and his map: the first lands
-- sell the same goods. The one of the code when none is near.
local function merchant(id, number, here)
    local best, place, distance
    for _, npc in ipairs(addon.ItemSources.merchants(id)) do
        local found = addon.ItemSources.creature(npc)
        local map = found and found.place and found.place.map
        local away = map == here and 1
            or map and near(mapLands[map], mapLands[here]) and 2
            or npc == number and 3
            or 4
        if not distance or away < distance then
            best, place, distance = npc, map, away
        end
    end
    return best or number, place
end

-- One source of a row as the slot lists show it, nil once its quest is done.
local function source(core, id, code)
    local L, platform = addon.L, core.platform
    local set = addon.PieceCosts.raidPiece(id)
    if set then
        return addon.PieceCosts.raidSource(core, id, set)
    end
    local letter, first, second = code:match("^(%l)(%d*):?(%d*)")
    local zone = tonumber(code:match("@(%d+)"))
    local number = tonumber(first)
    -- `letter`, `number`, `zone` and `rank` are for ItemSources.
    local result = {
        key = "world:" .. code .. ":" .. id,
        kind = kinds[letter],
        state = "unknown",
        letter = letter,
        number = number,
        zone = zoneName(platform, zone),
    }
    if letter == "q" then
        local log = platform.api.C_QuestLog
        if log and platform:read(log.IsQuestFlaggedCompleted, number) == true then
            return nil
        end
        -- The journal and the reviewed quests name the same way by this key.
        result.key = ("quest:%d:%d"):format(number, id)
        result.questID, result.name = number, data.quests[number]
        result.detail = result.zone
    elseif letter == "c" or letter == "b" then
        result.name = L.worldGearProfessions[number]
        result.detail = letter == "b" and L.worldGearOwnRecipe or L.worldGearRecipe
    elseif letter == "r" then
        local api = platform.api.C_Reputation
        local native = api and platform:read(api.GetFactionDataByID, number)
        local name = type(native) == "table" and platform:plain(native.name)
        local rank = type(native) == "table" and platform:plain(native.reaction)
        local needed = tonumber(second)
        result.rank = needed
        local guide = addon.ReputationGuide.faction(number)
        result.name = addon.Profile.validText(name, 160) and name
            or guide and guide.name
            or L.upgradePilotSourceKinds.reputation
        result.standing = addon.isInteger(rank, 1, 8) and rank or nil
        result.detail = standing(needed)
        if addon.isInteger(rank, 1, 8) and needed then
            result.state = rank >= needed and "ready" or "locked"
        end
    elseif letter == "v" then
        local npc, map = merchant(id, number, playerMap(platform))
        if npc ~= number then
            number, result.number = npc, npc
            result.zone = map and addon.NameCatalog.zoneName(platform, map) or nil
        end
        local found = addon.ItemSources.creature(number)
        result.name = data.creatures[number] or found and found.name
        result.detail = result.zone
    elseif letter == "d" then
        result.name = data.creatures[number]
        result.detail = result.zone
    elseif letter == "w" then
        result.name = result.zone or L.worldGearAnywhere
        result.detail = not zone and L.worldGearRandom or nil
    else
        result.name = L.worldGearPvp
    end
    return result
end

World.source = source

-- Whether the character can use a source now: a recipe only its maker can wear
-- asks for the profession, a quest for its level. What is on Zephras Isle is only
-- for who is there, as in GatheringAdvisor, and the other first lands are too far
-- for who just began.
local function open(core, id, code, level, here)
    local letter, number = code:match("^(%l)(%d*)")
    local land, mine = zoneLands[tonumber(code:match("@(%d+)")) or 0], mapLands[here]
    if letter == "v" then
        local _, map = merchant(id, tonumber(number), here)
        land = map and mapLands[map] or land
    end
    if land and not near(land, mine) and (land == "Z" or mine and level < World.travelLevel) then
        return false
    end
    if letter == "b" then
        return World.profession(core, tonumber(number)) ~= nil
    elseif letter == "q" then
        local quest = addon.ItemSources.quest(tonumber(number))
        return not quest or quest.level <= level
    end
    return true
end

-- Which hands a weapon takes: its plain value says nothing against one that
-- leaves room for a shield, so each kind competes for its own few places.
local function handOf(slot, facts)
    if facts.invType == "INVTYPE_2HWEAPON" then
        return "both"
    end
    return slot == "SecondaryHandSlot" and facts.class == 2 and "other" or "one"
end

--- The items of a slot worth comparing for the character: the best of each
--- kind of source by the weights of the build, above what is worn. `step`
--- lets the page pause its scan between rows. Also whether a piece for the slot
--- is known and adds nothing to what is worn.
function World.candidates(core, slot, loadout, step)
    local member = core.roster and core.roster.members[core.character]
    local level, classID = member and member.level, member and member.classID
    local weights = loadout and loadout.context and loadout.context.weights
    if type(level) ~= "number" or not classID or not weights or not slotLists[slot] then
        return {}
    end
    local platform = core.platform
    local class, here = ("%x"):format(classID), playerMap(platform)
    local worn = weaponSlots[slot] and 0 or World.wornValue(loadout, slot)
    -- A piece of the pre-raid list is always worth comparing.
    local pieces = addon.PreRaid.pieces(addon.PreRaid.of(loadout.context))
    local best, beaten = {}, false
    local function fitting(row)
        local facts = addon.DungeonCatalogue.itemFacts(platform, row.id)
        return facts
                and facts.invType
                and addon.UpgradeSuggestions.fits(slot, facts.invType)
                and addon.UpgradeSuggestions.wearable(facts, loadout.context, classID, level)
                and addon.UpgradeSuggestions.proficient(facts, loadout.context.skills)
                and facts
            or nil
    end
    for _, name in ipairs(slotLists[slot]) do
        for index, row in ipairs(list(name)) do
            if step and index % 40 == 0 then
                step()
            end
            if
                row.needs <= level
                and row.needs >= level - World.levelsBelow
                and (row.classes == "" or row.classes:find(class, 1, true))
            then
                local value = World.value(row, weights, slot == "RangedSlot")
                local wanted = value > worn or pieces[row.id] ~= nil
                local facts = wanted and fitting(row)
                if facts then
                    local hand = handOf(slot, facts)
                    for code in row.sources:gmatch("[^,]+") do
                        local kind = kinds[code:sub(1, 1)]
                        local group = best[kind] or {}
                        best[kind] = group
                        group[#group + 1] = { row = row, code = code, value = value, hand = hand }
                    end
                elseif not wanted and not beaten then
                    beaten = fitting(row) ~= nil
                end
            end
        end
    end
    local entries, byID = {}, {}
    for _, kind in ipairs(World.kinds) do
        local group, kept = best[kind] or {}, {}
        table.sort(group, function(a, b)
            if a.value ~= b.value then
                return a.value > b.value
            end
            return a.row.id < b.row.id
        end)
        local count = {}
        for _, option in ipairs(group) do
            local id, hand = option.row.id, option.hand
            local full = (count[hand] or 0) >= World.perKind and not kept[id] and not pieces[id]
            local found = not full
                and open(core, id, option.code, level, here)
                and source(core, id, option.code)
            if found then
                if not kept[id] then
                    kept[id], count[hand] = true, (count[hand] or 0) + 1
                end
                local entry = byID[id]
                if not entry then
                    entry = { id = id, sources = {} }
                    byID[id], entries[#entries + 1] = entry, entry
                end
                entry.sources[#entry.sources + 1] = found
            end
        end
    end
    return entries, beaten
end

--- The plain value of what is worn in the slot: of the weaker one for rings
--- and trinkets.
function World.wornValue(loadout, slot)
    local pairOf = {
        Finger0Slot = { "Finger0Slot", "Finger1Slot" },
        Finger1Slot = { "Finger0Slot", "Finger1Slot" },
        Trinket0Slot = { "Trinket0Slot", "Trinket1Slot" },
        Trinket1Slot = { "Trinket0Slot", "Trinket1Slot" },
    }
    local least
    for _, name in ipairs(pairOf[slot] or { slot }) do
        local item, sum = loadout.equipment and loadout.equipment[name], 0
        if type(item) == "table" and type(item.stats) == "table" then
            for stat, amount in pairs(item.stats) do
                sum = sum + weightOf(loadout.context.weights, stat, name == "RangedSlot") * amount
            end
        end
        least = math.min(least or sum, sum)
    end
    return math.max(0, least or 0)
end
