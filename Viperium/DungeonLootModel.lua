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
Model.armor = armor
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

-- The pieces that improve the player first, the largest gain on top.
local function better(a, b)
    if a.gain ~= b.gain then
        return a.gain > b.gain
    end
    if a.order ~= b.order then
        return a.order < b.order
    end
    return a.id < b.id
end

local function rowFor(id, group, options)
    local facts = options.facts(id)
    local slot = Model.slot(facts)
    local gain = options.gain and options.gain(id) or 0
    return { id = id, slot = slot, facts = facts, order = slotOrder[slot], group = group, gain = gain }
end

-- The loot of one source in the order it is listed: equipment for the class,
-- quest items and reagents, equipment of the other classes (only with
-- options.everyone) and recipes. options: classID, level, everyone, facts(id),
-- contexts(), those of the builds of the character, and gain(id), how much a
-- piece improves it. A member without a known class sees every piece as its own.
function Model.sections(group, options)
    local lists = { mine = {}, other = {}, classes = {}, recipes = {} }
    for _, id in ipairs(group.items) do
        local row = rowFor(id, group, options)
        local kind = row.slot == "recipes" and "recipes"
            or row.slot == "other" and "other"
            or addon.UpgradeSuggestions.suits(row.facts, options.classID, options.level, options.contexts) and "mine"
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
    -- The three wings of Dire Maul. Hardly a room there has a name in the
    -- client's data, so the portal the group came through tells the wing first.
    -- The Athenaeum joins West and North: it tells nothing.
    [429] = {
        first = "direMaulEast",
        rooms = {
            ["Warpwood Quarter"] = "direMaulEast",
            ["The Hidden Reach"] = "direMaulEast",
            ["The Conservatory"] = "direMaulEast",
            ["The Shrine of Eldretharr"] = "direMaulEast",
            ["Capital Gardens"] = "direMaulWest",
            ["Court of the Highborne"] = "direMaulWest",
            ["Prison of Immol'thar"] = "direMaulWest",
            ["Gordok Commons"] = "direMaulNorth",
            ["Halls of Destruction"] = "direMaulNorth",
            ["Gordok's Seat"] = "direMaulNorth",
        },
        -- On the map of Feralas, with its size in yards.
        portals = {
            map = 1444,
            width = 6950,
            height = 4633,
            { "direMaulEast", 0.6486, 0.2943 },
            { "direMaulEast", 0.672, 0.3485 },
            { "direMaulEast", 0.7651, 0.3586 },
            { "direMaulWest", 0.6031, 0.3175 },
            { "direMaulWest", 0.6032, 0.2968 },
            { "direMaulNorth", 0.6292, 0.2491 },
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
local NEAR = 20
-- The part the character is in, and the one of the portal last stood at.
local part, door

--- Notes the portal the character stands at. Outside only: inside an instance
--- the client gives no position, and the last answer stands.
function Model.approach(platform)
    local known, found = false, nil
    for _, instance in pairs(shared) do
        local portals, x, y = instance.portals, nil, nil
        if portals then
            x, y = addon.FieldData.standing(platform, portals.map)
        end
        if x and y then
            local nearest = NEAR
            known = true
            for _, portal in ipairs(portals) do
                local east, south = (x - portal[2]) * portals.width, (y - portal[3]) * portals.height
                local away = math.sqrt(east * east + south * south)
                if away <= nearest then
                    found, nearest = portal[1], away
                end
            end
        end
    end
    if known then
        door = found
    end
end

local function has(instance, key)
    for _, other in pairs(instance.rooms) do
        if other == key then
            return true
        end
    end
    return false
end

--- Whether two dungeons are parts of one instance.
function Model.together(one, other)
    for _, instance in pairs(shared) do
        if has(instance, one) and has(instance, other) then
            return true
        end
    end
    return false
end

--- Says which part of the instance the character is in: a boss of it, or the
--- player's own choice.
function Model.settle(key)
    part = key
end

local function wing(platform, map)
    local instance = map and shared[map]
    if not instance then
        part = nil
        return
    end
    if instance.portals and not part then
        part, door = door, nil
    end
    local native = platform.api.GetSubZoneText
    if type(native) == "function" then
        local ok, room = pcall(native)
        room = ok and platform:plain(room)
        part = type(room) == "string" and instance.rooms[room] or part
    end
    if not part and instance.maps then
        local maps = platform.api.C_Map
        part = instance.maps[maps and platform:read(maps.GetBestMapForUnit, "player")]
    end
    return part or instance.first
end

--- Whether two parts have the same way in, and so the same copy of the instance: the
--- group passes through one to come back to the other.
function Model.joined(one, other)
    for _, instance in pairs(shared) do
        if not instance.portals and has(instance, one) and has(instance, other) then
            return true
        end
    end
    return false
end

--- After a reload inside, or on the way back in: the part of the run saved before,
--- unless a room or a portal has told one already.
function Model.recall(platform, key)
    local native = platform.api.GetInstanceInfo
    if part or type(native) ~= "function" then
        return
    end
    local ok, _, _, _, _, _, _, _, map = pcall(native)
    local instance = ok and shared[platform:plain(map) or 0]
    if instance and has(instance, key) and not (instance.portals and door) then
        part = key
    end
end

-- A raid whose instance number is not the published one: by its floor on the
-- client's map, or by its name.
local raidFloors = { [248] = "onyxiasLair" }

local function raidInside(platform, name, kind)
    if platform:plain(kind) ~= "raid" then
        return nil
    end
    local maps = platform.api.C_Map
    local floor = raidFloors[maps and platform:read(maps.GetBestMapForUnit, "player") or 0]
    name = platform:plain(name)
    for _, entry in ipairs(not floor and type(name) == "string" and Catalogue.journal() or {}) do
        if entry.raid and entry.name:lower():gsub("^the ", "") == name:lower():gsub("^the ", "") then
            return entry.key
        end
    end
    return floor
end

-- The dungeon the character is in, or nil.
function Model.current(platform)
    local native = platform.api.GetInstanceInfo
    if type(native) == "function" then
        local ok, name, kind, _, _, _, _, _, map = pcall(native)
        map = ok and platform:plain(map)
        for _, entry in ipairs(Catalogue.journal()) do
            if map and entry.map == map then
                return entry.key
            end
        end
        return wing(platform, map) or ok and raidInside(platform, name, kind) or nil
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
