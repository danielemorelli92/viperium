local _, addon = ...
local Catalogue = addon.DungeonCatalogue
-- Filters and rows of the dungeon loot journal, without widgets.
local Model = {}
addon.DungeonLootModel = Model

local weaponClass, armorClass, recipeClass = 2, 4, 9

-- Slot filters in the order they are listed. "recipes" and "other" collect
-- what cannot be equipped.
Model.slots = {
    "head",
    "neck",
    "shoulder",
    "back",
    "chest",
    "wrist",
    "hands",
    "waist",
    "legs",
    "feet",
    "finger",
    "trinket",
    "weapon",
    "offhand",
    "ranged",
    "recipes",
    "other",
}
local slotOrder = {}
for index, slot in ipairs(Model.slots) do
    slotOrder[slot] = index
end
local slotByType = {
    INVTYPE_HEAD = "head",
    INVTYPE_NECK = "neck",
    INVTYPE_SHOULDER = "shoulder",
    INVTYPE_CLOAK = "back",
    INVTYPE_CHEST = "chest",
    INVTYPE_ROBE = "chest",
    INVTYPE_WRIST = "wrist",
    INVTYPE_HAND = "hands",
    INVTYPE_WAIST = "waist",
    INVTYPE_LEGS = "legs",
    INVTYPE_FEET = "feet",
    INVTYPE_FINGER = "finger",
    INVTYPE_TRINKET = "trinket",
    INVTYPE_WEAPON = "weapon",
    INVTYPE_2HWEAPON = "weapon",
    INVTYPE_WEAPONMAINHAND = "weapon",
    INVTYPE_WEAPONOFFHAND = "offhand",
    INVTYPE_SHIELD = "offhand",
    INVTYPE_HOLDABLE = "offhand",
    INVTYPE_RANGED = "ranged",
    INVTYPE_RANGEDRIGHT = "ranged",
    INVTYPE_THROWN = "ranged",
    INVTYPE_RELIC = "ranged",
}

function Model.slot(facts)
    if not facts then
        return "other"
    end
    return slotByType[facts.invType] or facts.class == recipeClass and "recipes" or "other"
end

local function set(...)
    local values = {}
    for _, value in ipairs({ ... }) do
        values[value] = true
    end
    return values
end

-- Armor subclass worn from level 40, by class ID: 1 cloth, 2 leather,
-- 3 mail, 4 plate. Mail and plate classes wear the lighter kind before.
local armor = { [1] = 4, [2] = 4, [3] = 3, [4] = 2, [5] = 1, [7] = 3, [8] = 1, [9] = 1, [11] = 2 }
local lateArmor = set(1, 2, 3, 7)
-- Shields and relics: armor subclass to the classes that use it.
local armorUsers = { [6] = set(1, 2, 7), [7] = set(2), [8] = set(11), [9] = set(7) }
-- Weapon subclasses each class can train.
local weapons = {
    [1] = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
    [2] = set(0, 1, 4, 5, 6, 7, 8),
    [3] = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    [4] = set(2, 3, 4, 7, 13, 15, 16, 18),
    [5] = set(4, 10, 15, 19),
    [7] = set(0, 1, 4, 5, 10, 13, 15),
    [8] = set(7, 10, 15, 19),
    [9] = set(7, 10, 15, 19),
    [11] = set(4, 5, 10, 13, 15),
}

-- Whether an item belongs in the list of a class. Unknown items, recipes and
-- everything that is not weapon or armor always do.
function Model.forClass(facts, classID, level)
    local worn = armor[classID]
    if not facts or not worn or not facts.subclass then
        return true
    end
    local kind = facts.subclass
    if facts.class == weaponClass then
        return kind == 14 or weapons[classID][kind] == true
    elseif facts.class ~= armorClass or facts.invType == "INVTYPE_CLOAK" then
        return true
    elseif armorUsers[kind] then
        return armorUsers[kind][classID] == true
    elseif kind >= 1 and kind <= 4 then
        return kind == worn or (lateArmor[classID] and (level or 60) < 40 and kind == worn - 1) or false
    end
    return true
end

local function better(a, b)
    if a.order ~= b.order then
        return a.order < b.order
    end
    return a.id < b.id
end

local function accepted(facts, slot, options)
    return (not options.slot or options.slot == slot)
        and (not options.classID or Model.forClass(facts, options.classID, options.level))
end

-- The sections to list for a dungeon. options: group (nil for the whole
-- dungeon), classID and level (nil classID lists every class), slot, query,
-- facts(id) and nameKey(id), the normalized name. Recipes of the whole dungeon form one section.
function Model.sections(key, options)
    local journal = Catalogue.lootGroups(key)
    if not journal then
        return {}
    end
    local query = addon.NameCatalog.key(options.query)
    local sections, recipes, seenRecipes = {}, {}, {}
    local loading = false
    for _, group in ipairs(journal.groups) do
        if not options.group or options.group == group then
            local rows, groupRecipes = {}, options.group and {} or recipes
            for _, id in ipairs(group.items) do
                local facts = options.facts(id)
                local slot = Model.slot(facts)
                local listed = accepted(facts, slot, options)
                if listed and query ~= "" then
                    local name = options.nameKey(id)
                    loading = loading or name == nil
                    listed = name ~= nil and name:find(query, 1, true) ~= nil
                end
                if listed then
                    local row =
                        { id = id, slot = slot, facts = facts, order = slotOrder[slot], group = group }
                    if slot ~= "recipes" then
                        rows[#rows + 1] = row
                    elseif not seenRecipes[id] then
                        seenRecipes[id] = true
                        groupRecipes[#groupRecipes + 1] = row
                    end
                end
            end
            table.sort(rows, better)
            if #rows > 0 then
                sections[#sections + 1] = { group = group, rows = rows }
            end
            if options.group and #groupRecipes > 0 then
                sections[#sections + 1] = { recipes = true, rows = groupRecipes }
            end
        end
    end
    if #recipes > 0 then
        table.sort(recipes, better)
        sections[#sections + 1] = { recipes = true, rows = recipes }
    end
    return sections, loading
end

-- Matches of a search in the other dungeons, one section each, at most
-- limit items in all. Only names already known are searched.
function Model.elsewhere(key, options, limit)
    local query = addon.NameCatalog.key(options.query)
    local sections = {}
    if query == "" then
        return sections
    end
    for _, dungeon in ipairs(Catalogue.journal()) do
        local rows = {}
        for _, id in ipairs(dungeon.key ~= key and Catalogue.lootGroups(dungeon.key).items or {}) do
            local name = limit > 0 and options.nameKey(id)
            if name and name:find(query, 1, true) then
                local facts = options.facts(id)
                local slot = Model.slot(facts)
                if accepted(facts, slot, options) then
                    rows[#rows + 1] = { id = id, slot = slot, facts = facts, order = slotOrder[slot] }
                    limit = limit - 1
                end
            end
        end
        if #rows > 0 then
            table.sort(rows, better)
            sections[#sections + 1] = { dungeon = dungeon, rows = rows }
        end
    end
    return sections
end

-- The dungeon to open first: the one the character is in, the recommended
-- one, or the closest to the character's level.
function Model.initial(platform, level, recommended)
    local list = Catalogue.journal()
    local native = platform.api.GetInstanceInfo
    if type(native) == "function" then
        local ok, _, _, _, _, _, _, _, map = pcall(native)
        map = ok and platform:plain(map)
        for _, entry in ipairs(list) do
            if map and entry.map == map then
                return entry.key
            end
        end
    end
    if recommended and Catalogue.lootGroups(recommended) then
        return recommended
    end
    local best, distance
    for _, entry in ipairs(list) do
        if not entry.raid then
            local away = math.abs((entry.low + entry.high) / 2 - (level or 1))
            if not best or away < distance then
                best, distance = entry.key, away
            end
        end
    end
    return best
end
