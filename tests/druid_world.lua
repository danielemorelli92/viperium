-- The addon of a level-49 Feral Druid whose client knows only the worn items at
-- the login, for tests/upgrade_loading.lua and tests/login_preload.lua:
-- GetItemInfo answers nil until an item has arrived, a read or a request brings
-- it 0.3 to 1.5 seconds later and GET_ITEM_INFO_RECEIVED tells the addon, as in
-- the game. The pieces of the real dungeon catalogue have facts that follow
-- from their IDs.
--
--   local Druid = assert(loadfile("tests/druid_world.lua"))()
--   local game = Druid.start(Game, addon, World, {})
--   game.tick(5)
--   game.stats.requests   items asked of the server so far
local RecipeWorld = assert(loadfile("tests/recipe_world.lua"))()
local Druid = {}

local armorSlots = {
    "INVTYPE_HEAD",
    "INVTYPE_SHOULDER",
    "INVTYPE_CHEST",
    "INVTYPE_WAIST",
    "INVTYPE_LEGS",
    "INVTYPE_FEET",
    "INVTYPE_WRIST",
    "INVTYPE_HAND",
    "INVTYPE_CLOAK",
    "INVTYPE_NECK",
}
-- One catalogue item in eight gets a ring, trinket or weapon slot instead, so
-- the pool also covers the rings, trinkets and hands of Per me. Weapons
-- alternate a kind the druid trains (staff, one-hand mace) with a sword, which
-- the class cannot use.
local otherSlots =
    { "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_2HWEAPON", "INVTYPE_WEAPON", "INVTYPE_HOLDABLE" }
-- The worn pieces: leather of level 40, IDs from 900001 on.
local wornSlots = {
    { "HeadSlot", "INVTYPE_HEAD" },
    { "ShoulderSlot", "INVTYPE_SHOULDER" },
    { "ChestSlot", "INVTYPE_CHEST" },
    { "WaistSlot", "INVTYPE_WAIST" },
    { "LegsSlot", "INVTYPE_LEGS" },
    { "FeetSlot", "INVTYPE_FEET" },
    { "WristSlot", "INVTYPE_WRIST" },
    { "HandsSlot", "INVTYPE_HAND" },
    { "BackSlot", "INVTYPE_CLOAK" },
    { "NeckSlot", "INVTYPE_NECK" },
    { "MainHandSlot", "INVTYPE_2HWEAPON" },
    { "Finger0Slot", "INVTYPE_FINGER" },
    { "Finger1Slot", "INVTYPE_FINGER" },
    { "Trinket0Slot", "INVTYPE_TRINKET" },
    { "Trinket1Slot", "INVTYPE_TRINKET" },
}
local firstWorn = 900001
-- The slots whose pieces have no armor kind.
local withoutKind = {
    INVTYPE_CLOAK = true,
    INVTYPE_NECK = true,
    INVTYPE_FINGER = true,
    INVTYPE_TRINKET = true,
    INVTYPE_HOLDABLE = true,
}
--- The bracers of another level that a test puts on.
Druid.otherBracers = 900016

local function isWorn(id)
    return wornSlots[id - firstWorn + 1] ~= nil
end

-- The first dungeon that lists each piece, by its level, and the slot that the
-- reviewed list of each slot gives to its pieces.
local function catalogue(Data)
    local dungeons, declared, slotTypes = {}, {}, {}
    for key, entry in pairs(Data.instances) do
        for _, id in ipairs(entry.equipment or {}) do
            local known = dungeons[id]
            if not known or (entry.level and Data.instances[known].level[1] > entry.level[1]) then
                dungeons[id] = key
            end
        end
    end
    for index = 1, #armorSlots do
        slotTypes[wornSlots[index][1]] = wornSlots[index][2]
    end
    for slot, entries in pairs(Data.personalEquipmentSlots or {}) do
        for _, entry in ipairs(entries) do
            declared[entry.id] = slotTypes[slot]
        end
    end
    return dungeons, declared
end

-- The slot of a catalogue piece that no list names.
local function slotByID(id)
    if id % 8 == 3 then
        return otherSlots[math.floor(id / 8) % #otherSlots + 1]
    end
    return armorSlots[id % #armorSlots + 1]
end

-- The function that tells the facts of an item, or nil for an ID that no item
-- has. `rewards`: the IDs that are better than the worn pieces.
local function describer(Data, rewards)
    local dungeons, declared = catalogue(Data)
    -- Level, required level, slot, armor kind and name.
    local function base(id)
        if dungeons[id] then
            local range = Data.instances[dungeons[id]].level
            local level = range[1] + id % math.max(1, range[2] - range[1] + 1)
            -- The required level is a few levels under the item's level.
            return level, math.max(1, level - 4), declared[id] or slotByID(id), id % 4 + 1, "Catalogue"
        elseif isWorn(id) then
            return 40, 40, wornSlots[id - firstWorn + 1][2], 2, "Worn"
        elseif id == Druid.otherBracers then
            return 42, 42, "INVTYPE_WRIST", 2, "Worn"
        elseif rewards[id] then
            return 52, 48, armorSlots[id % #armorSlots + 1], 2, "Reputation"
        elseif id > 0 and id < 900000 then
            -- Quest rewards and crafted pieces named by the reader.
            return 30, 30, declared[id] or armorSlots[id % #armorSlots + 1], 1, "Reward"
        end
    end
    local function describe(id)
        local level, required, slot, subclass, name = base(id)
        if not level then
            return nil
        end
        local weapon = slot == "INVTYPE_2HWEAPON" or slot == "INVTYPE_WEAPON"
        if weapon then
            -- Staff or two-hand sword, one-hand mace or one-hand sword.
            local sword = id % 2 == 0
            subclass = slot == "INVTYPE_2HWEAPON" and (sword and 8 or 10) or (sword and 7 or 4)
        elseif withoutKind[slot] then
            subclass = 0
        end
        return {
            id = id,
            name = ("%s %d"):format(name, id),
            slot = slot,
            level = level,
            required = required,
            class = weapon and 2 or 4,
            subclass = subclass,
            quality = 3,
            stats = {
                ITEM_MOD_AGILITY_SHORT = math.floor(level / 4),
                ITEM_MOD_STRENGTH_SHORT = math.floor(level / 6),
                ITEM_MOD_STAMINA_SHORT = math.floor(level / 5),
                RESISTANCE0_NAME = not weapon and subclass == 2 and level * 2 or nil,
                ITEM_MOD_DAMAGE_PER_SECOND_SHORT = weapon
                        and (slot == "INVTYPE_2HWEAPON" and level * 0.9 or level * 0.7)
                    or nil,
            },
        }
    end
    -- Every catalogue belt has an "Equip:" effect the model does not weigh: its
    -- comparison stays partial, and a likely gain is listed as an estimate
    -- ("Stima") in the waist group.
    local function unweighed(item)
        return dungeons[item.id] and item.slot == "INVTYPE_WAIST"
    end
    -- What is equipment, never one of the recipe items.
    local function equipment(id)
        return dungeons[id] ~= nil or declared[id] ~= nil or id >= 900000
    end
    return describe, unweighed, equipment
end

-- The character: Feral talents (Ferocity 5, Sharpened Claws 3, Predatory
-- Strikes 3), staves and one-hand maces, the worn pieces, empty bags.
local function dress(game, World)
    local player, env = game.player, game.env
    player.classID, player.level, player.combatRole = 11, 49, "DAMAGER"
    env.UnitLevel = function()
        return player.level
    end
    env.UnitClass = function()
        return "Druido", "DRUID", 11
    end
    player.talentConfigs = {
        {
            nodeIDs = { 1, 2, 3 },
            nodes = {
                { ID = 1, activeRank = 5, maxRanks = 5, activeEntry = { entryID = 16934, rank = 5 } },
                { ID = 2, activeRank = 3, maxRanks = 3, activeEntry = { entryID = 16942, rank = 3 } },
                { ID = 3, activeRank = 3, maxRanks = 3, activeEntry = { entryID = 16972, rank = 3 } },
            },
        },
    }
    player.weaponSkills = {}
    for id, label in pairs({ [136] = "Staves", [54] = "Maces" }) do
        player.weaponSkills[id] = { skillID = id, name = label, rank = 245, maxRank = 245, isHeader = false }
    end
    for index, row in ipairs(wornSlots) do
        local id = firstWorn + index - 1
        player.equipment[row[1]] = { id = id, link = World.itemLink(id, "Worn " .. id) }
    end
    -- The bags of the previews hold items of their own catalogue.
    env.C_Container.GetContainerNumSlots = function()
        return 0
    end
end

-- The items of the server and of the client: `lookup` gives the facts of the
-- item that a query names and asks for it when the client has none.
local function itemStore(game, addon, describe, lost)
    local store = { cached = {}, arriving = {}, stats = { requests = 0, arrivals = 0, quests = 0 } }
    local cached, arriving = store.cached, store.arriving
    local world, stats = game.world, store.stats
    function store.ask(id)
        if not cached[id] and not arriving[id] then
            -- A lost item is asked for but never arrives.
            arriving[id] = lost[id] and math.huge or world.now + 0.3 + (id % 13) * 0.1
            stats.requests = stats.requests + 1
        end
    end
    function store.id(query)
        return type(query) == "number" and query or tonumber((addon.Order.item(query)))
    end
    function store.lookup(query)
        local id = store.id(query)
        local item = id and describe(id)
        if item and not cached[id] then
            store.ask(id)
            return nil
        end
        return item
    end
    -- What has arrived by now, told to the addon.
    function store.deliver()
        local ready = {}
        for id, at in pairs(arriving) do
            if world.now >= at then
                ready[#ready + 1] = id
            end
        end
        table.sort(ready)
        for _, id in ipairs(ready) do
            arriving[id], cached[id] = nil, true
            stats.arrivals = stats.arrivals + 1
            game.fire("GET_ITEM_INFO_RECEIVED", id, true)
        end
    end
    return store
end

-- The functions of the client that tell about items. `blank`: the known items
-- whose stats never come, nil ("nil") or an empty table ("empty").
local function answers(env, World, store, describe, unweighed, blank)
    local items, lookup = env.C_Item, store.lookup
    local function icon(id)
        return 134400 + id % 50
    end
    function items.GetItemInfo(query)
        local item = lookup(query)
        if item then
            return item.name,
                "|cff0070dd" .. World.itemLink(item.id, item.name) .. "|r",
                item.quality,
                item.level,
                item.required,
                nil,
                nil,
                1,
                item.slot,
                icon(item.id),
                item.level * 10,
                item.class,
                item.subclass,
                2
        end
    end
    function items.GetItemInfoInstant(query)
        local id = store.id(query)
        local item = id and describe(id)
        if item then
            return item.id, nil, nil, item.slot, icon(item.id), item.class, item.subclass
        end
    end
    function items.GetItemStats(query)
        local item = lookup(query)
        if item and blank[item.id] then
            return blank[item.id] == "empty" and {} or nil
        end
        return item and item.stats
    end
    function items.GetItemQualityByID(query)
        local item = lookup(query)
        return item and item.quality
    end
    function items.GetItemIconByID(query)
        local id = store.id(query)
        return id and icon(id)
    end
    function items.GetItemNameByID(query)
        local item = lookup(query)
        return item and item.name
    end
    function items.IsItemDataCachedByID(id)
        return store.cached[id] == true
    end
    function items.RequestLoadItemDataByID(id)
        if describe(id) then
            store.ask(id)
        end
    end
    -- No oil or sharpening stone on the worn weapon.
    env.Enum.WeaponSlot = env.Enum.WeaponSlot or { MainHand = 0, OffHand = 1 }
    function items.GetWeaponEnchantInfo()
        return { { hasEnchant = false } }
    end
    env.C_TooltipInfo = {
        GetHyperlink = function(query)
            local item = lookup(query)
            local lines = item and { { type = 0, leftText = item.name } }
            if item and unweighed(item) then
                lines[2] = { type = 45, leftText = "Equip: Improves your chance to dodge by 1%." }
            end
            return lines and { lines = lines }
        end,
    }
    env.C_PlayerInfo = {
        CanUseItem = function(query)
            return lookup(query) ~= nil
        end,
    }
end

-- What the game sends all the time, in each frame of a tenth of a second.
local function noise(game)
    local frames = 0
    return function()
        frames = frames + 1
        -- Another addon (a tooltip, a gear advisor) reads items the client
        -- already knows: the game fires the event for those too.
        if frames % 15 == 0 then
            game.fire("GET_ITEM_INFO_RECEIVED", firstWorn + (frames / 15) % 10, true)
        end
        -- A skill-up (weapon, defense or Skinning) every ten seconds: the client
        -- fires SKILL_LINES_CHANGED although nothing the comparisons use changed.
        if frames % 100 == 50 then
            game.fire("SKILL_LINES_CHANGED")
        end
    end
end

--- Starts the addon as the druid, frame by frame (`Game` is tests/game.lua).
--- `options` are those of Game.start, and
---   recipes     the client has the Leatherworking recipe items too;
---   lost        { [id] = true }: the items asked for that never arrive;
---   blankStats  { [id] = "nil" or "empty" }: the known items without stats;
---   rewards     { [id] = true }: the items better than the worn ones;
---   readCost    simulated milliseconds of each reading of an item (0.05).
--- The game has also `cached`, `arriving` and `stats` (requests, arrivals,
--- quests, recipes) of the client, `describe(id)` for the facts of an item and
--- `clock()`, the milliseconds of the profiler.
function Druid.start(Game, addon, World, options)
    local milliseconds, store, others = 0, nil, nil
    local rewards, readCost = options.rewards or {}, options.readCost or 0.05
    local describe, unweighed, equipment = describer(addon.DungeonData, rewards)
    local function before(game)
        local env = game.env
        dress(game, World)
        store, others = itemStore(game, addon, describe, options.lost or {}), noise(game)
        answers(env, World, store, describe, unweighed, options.blankStats or {})
        local stats = store.stats
        game.cached, game.arriving, game.stats = store.cached, store.arriving, stats
        game.describe = describe
        function game.clock()
            return milliseconds
        end
        env.debugprofilestop = game.clock
        stats.recipes = options.recipes
                and RecipeWorld.install(env, addon, {
                    profession = 165,
                    name = "Conciatura",
                    cached = function(id)
                        return store.cached[id] == true
                    end,
                    request = store.ask,
                    exclude = equipment,
                })
            or { requests = 0, recipes = {} }
        -- Every item read costs time, so the slices of a long work are visible.
        local info = env.C_Item.GetItemInfo
        function env.C_Item.GetItemInfo(...)
            milliseconds = milliseconds + readCost
            return info(...)
        end
        env.GetItemInfo = env.C_Item.GetItemInfo
        -- Quest data requests count as client requests too.
        local request = env.C_QuestLog and env.C_QuestLog.RequestLoadQuestByID
        if request then
            function env.C_QuestLog.RequestLoadQuestByID(...)
                stats.quests = stats.quests + 1
                return request(...)
            end
        end
        -- The worn pieces are in the client's cache from the login.
        for index = 1, #wornSlots do
            store.cached[firstWorn + index - 1] = true
        end
    end
    return Game.start(addon, World, {
        saved = options.saved,
        frames = 5,
        before = before,
        loaded = options.loaded,
        eachFrame = function()
            milliseconds = milliseconds + 100
            store.deliver()
            others()
        end,
    })
end

return Druid
