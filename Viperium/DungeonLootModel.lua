local _, addon = ...
local Catalogue = addon.DungeonCatalogue
-- Sections and search of the dungeon loot journal, without widgets.
local Model = {}
addon.DungeonLootModel = Model

local weaponClass, armorClass, recipeClass = 2, 4, 9

-- Slots in the order they are listed. "recipes" and "other" collect what
-- cannot be equipped.
local slots = {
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
for index, slot in ipairs(slots) do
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
-- Warriors and Paladins keep mail until 46: the dungeons that suit levels 40
-- to 46 drop no wearable plate for some slots (1.60.1.71346 item export).
local armor = { [1] = 4, [2] = 4, [3] = 3, [4] = 2, [5] = 1, [7] = 3, [8] = 1, [9] = 1, [11] = 2 }
local lighterUntil = { [1] = 46, [2] = 46, [3] = 39, [7] = 39 }
-- Shields and relics: armor subclass to the classes that use it.
local armorUsers = { [6] = set(1, 2, 7), [7] = set(2), [8] = set(11), [9] = set(7) }
-- Weapon subclasses each class can train on Forever: Rogues also one-hand
-- axes and Druids polearms, unlike Classic.
local weapons = {
    [1] = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
    [2] = set(0, 1, 4, 5, 6, 7, 8),
    [3] = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    [4] = set(0, 2, 3, 4, 7, 13, 15, 16, 18),
    [5] = set(4, 10, 15, 19),
    [7] = set(0, 1, 4, 5, 10, 13, 15),
    [8] = set(7, 10, 15, 19),
    [9] = set(7, 10, 15, 19),
    [11] = set(4, 5, 6, 10, 13, 15),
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
        return kind == worn or kind == worn - 1 and (level or 60) <= (lighterUntil[classID] or 0)
    end
    return true
end

local function better(a, b)
    if a.order ~= b.order then
        return a.order < b.order
    end
    return a.id < b.id
end

local function rowFor(id, group, options)
    local facts = options.facts(id)
    local slot = Model.slot(facts)
    return { id = id, slot = slot, facts = facts, order = slotOrder[slot], group = group }
end

-- The loot of one source in the order it is listed: equipment for the class,
-- quest items and reagents, equipment of the other classes (only with
-- options.everyone) and recipes. options: classID, level, everyone and
-- facts(id). A member without a known class sees every piece as its own.
function Model.sections(group, options)
    local lists = { mine = {}, other = {}, classes = {}, recipes = {} }
    for _, id in ipairs(group.items) do
        local row = rowFor(id, group, options)
        local kind = row.slot == "recipes" and "recipes"
            or row.slot == "other" and "other"
            or Model.forClass(row.facts, options.classID, options.level) and "mine"
            or "classes"
        table.insert(lists[kind], row)
    end
    local sections = {}
    for _, kind in ipairs({ "mine", "other", "classes", "recipes" }) do
        if #lists[kind] > 0 and (kind ~= "classes" or options.everyone) then
            table.sort(lists[kind], better)
            sections[#sections + 1] = { kind = kind, rows = lists[kind] }
        end
    end
    return sections
end

-- Every dungeon where a source or an item carries the searched name, the
-- open dungeon first. nameKey(id) is the normalized name of an item, nil
-- while unknown. At most limit items are listed; the count covers all.
function Model.search(query, key, options, limit)
    query = addon.NameCatalog.key(query)
    local sections, count = {}, 0
    if query == "" then
        return sections, count
    end
    local function search(dungeon)
        local loot = Catalogue.lootGroups(dungeon.key)
        local groups, rows = {}, {}
        for _, group in ipairs(loot.groups) do
            if group.name and addon.NameCatalog.key(group.name):find(query, 1, true) then
                groups[#groups + 1] = group
            end
        end
        for _, id in ipairs(loot.items) do
            local name = options.nameKey(id)
            if name and name:find(query, 1, true) then
                count = count + 1
                if limit > 0 then
                    limit = limit - 1
                    rows[#rows + 1] = rowFor(id, loot.sources[id][1], options)
                end
            end
        end
        count = count + #groups
        if #groups + #rows > 0 then
            table.sort(rows, better)
            sections[#sections + 1] = { dungeon = dungeon, groups = groups, rows = rows }
        end
    end
    for _, open in ipairs({ true, false }) do
        for _, dungeon in ipairs(Catalogue.journal()) do
            if (dungeon.key == key) == open then
                search(dungeon)
            end
        end
    end
    return sections, count
end

-- Dungeons that suit a level, the others and the raids.
function Model.shelves(level)
    local shelves = { {}, {}, {} }
    for _, entry in ipairs(Catalogue.journal()) do
        local suited = entry.low > 0 and (level or 1) >= entry.low - 2 and (level or 1) <= entry.high + 2
        local shelf = shelves[entry.raid and 3 or suited and 1 or 2]
        shelf[#shelf + 1] = entry
    end
    return shelves
end

-- Dungeons in one instance. Upper Blackrock Spire opens from the halls of the
-- lower one and the client gives both the same map. A room of its own tells the
-- part; elsewhere ("Hordemar City" is in both) the last answer stands.
local shared = {
    [229] = {
        first = "lowerBlackrockSpire",
        rooms = {
            ["Blackrock Spire"] = "lowerBlackrockSpire",
            ["Mok'Doom"] = "lowerBlackrockSpire",
            ["Tazz'Alaor"] = "lowerBlackrockSpire",
            ["Skitterweb Tunnels"] = "lowerBlackrockSpire",
            ["The Storehouse"] = "lowerBlackrockSpire",
            ["Halycon's Lair"] = "lowerBlackrockSpire",
            ["Chamber of Battle"] = "lowerBlackrockSpire",
            ["Dragonspire Hall"] = "upperBlackrockSpire",
            ["Hall of Binding"] = "upperBlackrockSpire",
            ["The Rookery"] = "upperBlackrockSpire",
            ["Hall of Blackhand"] = "upperBlackrockSpire",
            ["Blackrock Stadium"] = "upperBlackrockSpire",
            ["The Furnace"] = "upperBlackrockSpire",
            ["Spire Throne"] = "upperBlackrockSpire",
        },
    },
    -- The four wings of the Scarlet Monastery. Their first halls have no name: there
    -- the portal the character went through tells the wing, or the map if the client
    -- gives one. With no sign at all the answer waits for a room.
    [189] = {
        rooms = {
            ["Chamber of Atonement"] = "scarletGraveyard",
            ["Forlorn Cloister"] = "scarletGraveyard",
            ["Honor's Tomb"] = "scarletGraveyard",
            ["Huntsman's Cloister"] = "scarletLibrary",
            ["Gallery of Treasures"] = "scarletLibrary",
            ["Athenaeum"] = "scarletLibrary",
            ["Training Grounds"] = "scarletArmory",
            ["Footman's Armory"] = "scarletArmory",
            ["Crusader's Armory"] = "scarletArmory",
            ["Hall of Champions"] = "scarletArmory",
            ["Chapel Gardens"] = "scarletCathedral",
            ["Crusader's Chapel"] = "scarletCathedral",
        },
        maps = {
            [302] = "scarletGraveyard",
            [303] = "scarletLibrary",
            [304] = "scarletArmory",
            [305] = "scarletCathedral",
        },
        -- On the map of the zone, with its size in yards.
        portals = {
            map = 1420,
            width = 4518.75,
            height = 3012.5,
            { "scarletGraveyard", 0.848, 0.3031 },
            { "scarletCathedral", 0.8529, 0.3028 },
            { "scarletArmory", 0.857, 0.3185 },
            { "scarletLibrary", 0.8538, 0.3246 },
        },
    },
}
-- Yards from a portal within which the character is going through it.
local NEAR = 15
local part, door

local function wing(platform, map)
    local instance = map and shared[map]
    if not instance then
        part = nil
        return
    end
    local native = platform.api.GetSubZoneText
    if type(native) == "function" then
        local ok, room = pcall(native)
        room = ok and platform:plain(room)
        part = type(room) == "string" and instance.rooms[room] or part
    end
    if not part and instance.maps then
        local maps = platform.api.C_Map
        part = instance.maps[maps and platform:read(maps.GetBestMapForUnit, "player")] or door
    end
    return part or instance.first
end

--- PLAYER_LEAVING_WORLD: the portal the character stands in, for an instance that
--- does not say which of its dungeons it is.
function Model.leaving(platform)
    door = nil
    for _, instance in pairs(shared) do
        local portals = instance.portals
        local x, y
        if portals then
            x, y = addon.FieldData.standing(platform, portals.map)
        end
        local nearest = NEAR
        for _, portal in ipairs(x and portals or {}) do
            local across, down = (x - portal[2]) * portals.width, (y - portal[3]) * portals.height
            local away = math.sqrt(across * across + down * down)
            if away <= nearest then
                door, nearest = portal[1], away
            end
        end
    end
end

-- The dungeon the character is in, or nil.
function Model.current(platform)
    local native = platform.api.GetInstanceInfo
    if type(native) == "function" then
        local ok, _, _, _, _, _, _, _, map = pcall(native)
        map = ok and platform:plain(map)
        for _, entry in ipairs(Catalogue.journal()) do
            if map and entry.map == map then
                return entry.key
            end
        end
        return wing(platform, map)
    end
end

-- The dungeon to open first: the one the character is in, the recommended
-- one, or the closest to the character's level.
function Model.initial(platform, level, recommended)
    local list = Catalogue.journal()
    local current = Model.current(platform)
    if current then
        return current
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

-- The same, with the expedition Consigliate recommends now.
function Model.start(core, member)
    local snapshot = core.activities and core.activities:snapshot()
    local row = snapshot and snapshot.dungeons and snapshot.dungeons[1]
    return Model.initial(core.platform, member and member.level, row and row.dungeonKey)
end
