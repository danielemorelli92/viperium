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
    elseif letter == "v" or letter == "d" then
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

-- Zephras Isle, on its two maps: only for who is already there, as in
-- GatheringAdvisor.
local ISLAND, islandMaps = "@16593", { [2521] = true, [2665] = true }
local function onIsland(platform)
    local maps = platform.api.C_Map
    return islandMaps[maps and platform:read(maps.GetBestMapForUnit, "player") or 0] == true
end

-- Whether the character can use a source now: a recipe only its maker can wear
-- asks for the profession, a quest for its level.
local function open(core, code, level)
    local letter, number = code:match("^(%l)(%d*)")
    if code:sub(-#ISLAND) == ISLAND and not onIsland(core.platform) then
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
    local class = ("%x"):format(classID)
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
            local found = not full and open(core, option.code, level) and source(core, id, option.code)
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
