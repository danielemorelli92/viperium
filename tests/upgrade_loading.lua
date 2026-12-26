-- Standalone: lua tests/upgrade_loading.lua [--measure] (run by scripts/check.sh).
--
-- Boots the real addon on the preview client as a level-49 Feral Druid whose
-- client knows no item yet: GetItemInfo answers nil until the item data has
-- arrived, a request or a read schedules the arrival a little later and the
-- arrival fires GET_ITEM_INFO_RECEIVED, as the game does. Opens Progressione ›
-- Equipaggiamento › Per me and follows the page frame by frame.
--
-- Checks the loading behaviour (one loading phase, then a list that is only
-- updated in place) and the dungeon candidate pool (level-appropriate
-- dungeons of the whole catalogue, named in the "Per fonte" groups).
-- --measure prints the counts instead of failing.
bit = require("bit")

local measure = arg and arg[1] == "--measure"
local addon = {}
local files = {}
do
    assert(loadfile("tests/database.lua"))()()
    local toc = assert(io.open("Viperium/Viperium.toc", "r"))
    for line in toc:lines() do
        if line:match("%.lua$") then
            files[#files + 1] = line
            if line ~= "Main.lua" then
                assert(loadfile("Viperium/" .. line))("Viperium", addon)
            end
        end
    end
    toc:close()
end
local World = assert(loadfile("tests/world.lua"))(addon)
local Client = assert(loadfile("tests/preview_client.lua"))()
local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()

local client = Client.new({ width = 1600, height = 1000 })
local world = World.new()
local player = world:administrator(world:player("Muzio Visconti", 1))
local env = world:api(player)
for key, value in pairs(client.env) do
    env[key] = value
end
setmetatable(env, { __index = _G })
env._G = env
env.SlashCmdList = {}
env.print = function() end
env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
env.Minimap:SetSize(140, 140)
env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
env.GameTooltip:Hide()
env.GameTooltip.SetOwner = function(self, owner)
    self.owner = owner
end
env.GameTooltip.IsOwned = function(self, owner)
    return self.owner == owner
end
env.GetCursorPosition = function()
    return 0, 0
end
env.ViperiumDB = nil
local profileClock = 0
env.debugprofilestop = function()
    return profileClock
end

fixtures.prepare(world, player, env, addon)

-- The character -----------------------------------------------------------------------

player.classID, player.level = 11, 49
env.UnitLevel = function()
    return player.level
end
env.UnitClass = function()
    return "Druido", "DRUID", 11
end
player.combatRole = "DAMAGER"
-- Feral talents (Ferocity 5, Sharpened Claws 3, Predatory Strikes 3).
player.talentConfigs = {
    {
        nodeIDs = { 1, 2, 3 },
        nodes = {
            [1] = { ID = 1, activeRank = 5, maxRanks = 5, activeEntry = { entryID = 16934, rank = 5 } },
            [2] = { ID = 2, activeRank = 3, maxRanks = 3, activeEntry = { entryID = 16942, rank = 3 } },
            [3] = { ID = 3, activeRank = 3, maxRanks = 3, activeEntry = { entryID = 16972, rank = 3 } },
        },
    },
}

-- Items ---------------------------------------------------------------------------------

-- Catalogue facts. Every equipment ID of the real dungeon catalogue answers
-- with deterministic data: the slot and armor kind follow from the ID, the
-- required level from the first dungeon that lists it and the stats from that
-- level. Worn items are leather of about level 40.
local Data = addon.DungeonData
local firstDungeon = {}
for key, entry in pairs(Data.instances) do
    for _, id in ipairs(entry.equipment or {}) do
        local known = firstDungeon[id]
        if not known or (entry.level and Data.instances[known].level[1] > entry.level[1]) then
            firstDungeon[id] = key
        end
    end
end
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
-- Catalogue items whose ID falls on these get a ring, trinket or weapon
-- slot instead (one in eight), so the pool also covers the rings, trinkets
-- and hands of Per me. Weapons alternate a kind the druid trains (staff,
-- one-hand mace) with a sword, which the class cannot use.
local otherSlots =
    { "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_2HWEAPON", "INVTYPE_WEAPON", "INVTYPE_HOLDABLE" }
local function otherSlot(id)
    if id % 8 == 3 then
        return otherSlots[math.floor(id / 8) % #otherSlots + 1]
    end
end
local wornOther = {
    MainHandSlot = { 900011, "INVTYPE_2HWEAPON" },
    Finger0Slot = { 900012, "INVTYPE_FINGER" },
    Finger1Slot = { 900013, "INVTYPE_FINGER" },
    Trinket0Slot = { 900014, "INVTYPE_TRINKET" },
    Trinket1Slot = { 900015, "INVTYPE_TRINKET" },
}
local worn = {
    HeadSlot = { 900001, "INVTYPE_HEAD" },
    ShoulderSlot = { 900002, "INVTYPE_SHOULDER" },
    ChestSlot = { 900003, "INVTYPE_CHEST" },
    WaistSlot = { 900004, "INVTYPE_WAIST" },
    LegsSlot = { 900005, "INVTYPE_LEGS" },
    FeetSlot = { 900006, "INVTYPE_FEET" },
    WristSlot = { 900007, "INVTYPE_WRIST" },
    HandsSlot = { 900008, "INVTYPE_HAND" },
    BackSlot = { 900009, "INVTYPE_CLOAK" },
    NeckSlot = { 900010, "INVTYPE_NECK" },
}
local slotTypes = {
    HeadSlot = "INVTYPE_HEAD",
    ShoulderSlot = "INVTYPE_SHOULDER",
    ChestSlot = "INVTYPE_CHEST",
    WaistSlot = "INVTYPE_WAIST",
    LegsSlot = "INVTYPE_LEGS",
    FeetSlot = "INVTYPE_FEET",
    WristSlot = "INVTYPE_WRIST",
    HandsSlot = "INVTYPE_HAND",
    BackSlot = "INVTYPE_CLOAK",
    NeckSlot = "INVTYPE_NECK",
}
-- The reviewed per-slot list keeps the slot it names.
local declared = {}
for slot, entries in pairs(Data.personalEquipmentSlots or {}) do
    for _, entry in ipairs(entries) do
        declared[entry.id] = slotTypes[slot]
    end
end
local function describe(id)
    local dungeon = firstDungeon[id]
    local level, slot, subclass, name, required
    if dungeon then
        local range = Data.instances[dungeon].level
        level = range[1] + id % math.max(1, range[2] - range[1] + 1)
        -- The required level is a few levels under the item's level.
        required = math.max(1, level - 4)
        slot = declared[id] or otherSlot(id) or armorSlots[id % #armorSlots + 1]
        subclass = (slot == "INVTYPE_CLOAK" or slot == "INVTYPE_NECK") and 0 or id % 4 + 1
        name = ("Catalogue %d"):format(id)
    elseif id >= 900001 and id <= 900010 then
        level = 40
        slot = armorSlots[id - 900000]
        subclass = (slot == "INVTYPE_CLOAK" or slot == "INVTYPE_NECK") and 0 or 2
        name = ("Worn %d"):format(id)
    elseif id == 900016 then
        -- The bracers swapped in by the equipment change of the event sequence.
        level, slot, subclass, name = 42, "INVTYPE_WRIST", 2, "Worn 900016"
    elseif id >= 900011 and id <= 900015 then
        level = 40
        for _, row in pairs(wornOther) do
            slot = row[1] == id and row[2] or slot
        end
        subclass = 0
        name = ("Worn %d"):format(id)
    elseif id > 0 and id < 900000 then
        -- Quest rewards and crafted pieces named by the reader: plain level-30
        -- items of the slot the reviewed list gives them, or of their ID.
        level = 30
        slot = declared[id] or armorSlots[id % #armorSlots + 1]
        subclass = (slot == "INVTYPE_CLOAK" or slot == "INVTYPE_NECK") and 0 or 1
        name = ("Reward %d"):format(id)
    else
        return nil
    end
    local weapon = slot == "INVTYPE_2HWEAPON" or slot == "INVTYPE_WEAPON"
    if weapon then
        -- Staff or two-hand sword, one-hand mace or one-hand sword.
        local sword = id % 2 == 0
        subclass = slot == "INVTYPE_2HWEAPON" and (sword and 8 or 10) or (sword and 7 or 4)
    elseif slot == "INVTYPE_FINGER" or slot == "INVTYPE_TRINKET" or slot == "INVTYPE_HOLDABLE" then
        subclass = 0
    end
    return {
        id = id,
        name = name,
        slot = slot,
        level = level,
        required = required or level,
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

for slot, row in pairs(wornOther) do
    worn[slot] = row
end
-- The druid has trained staves and one-hand maces.
player.weaponSkills = {}
for id, label in pairs({ [136] = "Staves", [54] = "Maces" }) do
    player.weaponSkills[id] = { skillID = id, name = label, rank = 245, maxRank = 245, isHeader = false }
end
for slot, row in pairs(worn) do
    player.equipment[slot] = {
        id = row[1],
        link = ("|cff0070dd|Hitem:%d:0:0:0:0:0:0:0:49:::::|h[Worn %d]|h|r"):format(row[1], row[1]),
    }
end

-- The client's item cache: nothing is known at login. A read or a request of
-- an unknown item schedules its arrival 0.3 to 1.5 seconds later.
local cached, arriving = {}, {}
local stats = { requests = 0, arrivals = 0 }
local now = 0
local function want(id)
    if not cached[id] and not arriving[id] and describe(id) then
        arriving[id] = now + 0.3 + (id % 13) * 0.1
        stats.requests = stats.requests + 1
    end
end
local function lookup(query)
    local id = type(query) == "number" and query or addon.Order.item(query)
    id = tonumber(id)
    local item = id and describe(id)
    if item and not cached[id] then
        want(id)
        return nil, id
    end
    return item, id
end
local function link(item)
    return ("|cff0070dd|Hitem:%d:0:0:0:0:0:0:0:49:::::|h[%s]|h|r"):format(item.id, item.name)
end
env.C_Item = env.C_Item or {}
local items = env.C_Item
items.GetItemInfo = function(query)
    local item = lookup(query)
    if item then
        return item.name,
            link(item),
            item.quality,
            item.level,
            item.required,
            nil,
            nil,
            1,
            item.slot,
            134400 + item.id % 50,
            item.level * 10,
            item.class,
            item.subclass,
            2
    end
end
items.GetItemInfoInstant = function(query)
    local id = type(query) == "number" and query or tonumber(addon.Order.item(query))
    local item = id and describe(id)
    if item then
        return item.id, nil, nil, item.slot, 134400 + item.id % 50, item.class, item.subclass
    end
end
items.GetItemStats = function(query)
    local item = lookup(query)
    return item and item.stats
end
items.GetItemQualityByID = function(query)
    local item = lookup(query)
    return item and item.quality
end
items.GetItemIconByID = function(query)
    local id = type(query) == "number" and query or tonumber(addon.Order.item(query))
    return id and 134400 + id % 50
end
items.GetItemNameByID = function(query)
    local item = lookup(query)
    return item and item.name
end
items.IsItemDataCachedByID = function(id)
    return cached[id] == true
end
items.RequestLoadItemDataByID = function(id)
    want(id)
end
env.GetItemInfo = items.GetItemInfo
-- No oil or sharpening stone on the worn weapon.
env.Enum.WeaponSlot = env.Enum.WeaponSlot or { MainHand = 0, OffHand = 1 }
items.GetWeaponEnchantInfo = function()
    return { { hasEnchant = false } }
end
-- Every catalogue belt has an "Equip:" effect the model does not weigh: its
-- comparison stays partial, and a likely gain is listed as an estimate
-- ("Stima") in the waist group.
local function unweighedEffect(item)
    return firstDungeon[item.id] and item.slot == "INVTYPE_WAIST"
end
env.C_TooltipInfo = {
    GetHyperlink = function(query)
        local item = lookup(query)
        local lines = item and { { type = 0, leftText = item.name } }
        if item and unweighedEffect(item) then
            lines[2] = { type = 45, leftText = "Equip: Improves your chance to dodge by 1%." }
        end
        return lines and { lines = lines }
    end,
}
env.C_PlayerInfo = {
    CanUseItem = function(query)
        return (lookup(query)) ~= nil
    end,
}
-- The fixture bags hold items of the generic preview catalogue; keep them
-- empty here so only the catalogue and the worn items are read.
env.C_Container.GetContainerNumSlots = function()
    return 0
end

-- Boot -------------------------------------------------------------------------------------

local runtime = {}
local mainUi
assert(loadfile("tests/database.lua"))()(env)
for _, file in ipairs(files) do
    local chunk = assert(loadfile("Viperium/" .. file))
    setfenv(chunk, env)("Viperium", runtime)
    if file == "Base.lua" then
        runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
        runtime.administratorName = player.name
    elseif file == "UI.lua" then
        local construct = runtime.UI.new
        runtime.UI.new = function(...)
            local made = construct(...)
            mainUi = mainUi or made
            return made
        end
    end
end

-- Count the inventory scans the page starts and the work each slice does.
local scans, slices, longest = 0, 0, 0
do
    local Suggestions = runtime.UpgradeSuggestions
    local inventory = Suggestions.inventory
    Suggestions.inventory = function(service, scan, ...)
        local before = profileClock
        local result = inventory(service, scan, ...)
        if result ~= scan and result and result.worker then
            scans = scans + 1
            if os.getenv("DEBUG_LOADING") then
                print(
                    ("scan %d at %.1f passes=%s retries=%s prev=%s bags=%s loadout=%s rev=%s"):format(
                        scans,
                        now,
                        tostring(result.passes),
                        tostring(result.retries),
                        tostring(scan ~= nil),
                        tostring(scan and scan.bagRevision == result.bagRevision),
                        tostring(scan and scan.loadout == result.loadout),
                        tostring(scan and scan.revision == result.revision)
                    )
                )
            end
        end
        if result and result.worker or result ~= scan then
            slices = slices + 1
        end
        longest = math.max(longest, profileClock - before)
        return result
    end
end
-- Every item read costs simulated profile time, so time slices are visible.
do
    local info = items.GetItemInfo
    items.GetItemInfo = function(...)
        profileClock = profileClock + 0.05
        return info(...)
    end
    env.GetItemInfo = items.GetItemInfo
end

local root
for _, object in ipairs(client.objects) do
    if object._events.PLAYER_ENTERING_WORLD then
        root = object
    end
end
assert(root, "Main.lua registered no event frame")
local function fire(event, ...)
    if root._events[event] then
        root._scripts.OnEvent(root, event, ...)
    end
end
local elapsed, noise = 0, 0
local function frame()
    now = now + 0.1
    world.now = world.now + 0.1
    profileClock = profileClock + 100
    local ready = {}
    for id, at in pairs(arriving) do
        if now >= at then
            ready[#ready + 1] = id
        end
    end
    table.sort(ready)
    for _, id in ipairs(ready) do
        arriving[id], cached[id] = nil, true
        stats.arrivals = stats.arrivals + 1
        fire("GET_ITEM_INFO_RECEIVED", id, true)
    end
    -- Another addon (a tooltip, a gear advisor) reads items the client
    -- already knows: the game fires the event for those too.
    noise = noise + 1
    if noise % 15 == 0 then
        local id = 900001 + (noise / 15) % 10
        fire("GET_ITEM_INFO_RECEIVED", id, true)
    end
    -- A skill-up (weapon, defense or Skinning) every ten seconds: the client
    -- fires SKILL_LINES_CHANGED although nothing the comparisons use changed.
    if noise % 100 == 50 then
        fire("SKILL_LINES_CHANGED")
    end
    elapsed = elapsed + 0.1
    if elapsed >= 0.5 - 1e-9 then
        elapsed = 0
        for _, ticker in ipairs(client.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        world:deliver()
    end
    client.settle(1)
end
local function run(seconds)
    for _ = 1, math.floor(seconds * 10 + 0.5) do
        frame()
    end
end

fire("ADDON_LOADED", "Viperium")
fire("PLAYER_ENTERING_WORLD")
local core = assert(mainUi, "Main.lua built no UI").core
player.core = core
-- This test follows a first open from scratch: the login preload, which
-- would have read Per me before the open, is stopped at once (it has its
-- own test, tests/login_preload.lua).
core.preload:finish("test")
fire("GUILD_ROSTER_UPDATE")
run(3)
assert(core:ready(), "the fixture guild did not become ready: " .. tostring(core.reason))
-- The worn items are in the client's cache from the login, like in game.
for _, row in pairs(worn) do
    cached[row[1]] = true
end
core.profiles:equipmentChanged()
run(2)

-- Open Per me and follow it -------------------------------------------------------------

local ui = mainUi
ui:show()
ui:navigate("upgrades")
client.settle()
local view = assert(ui.upgrades, "no Equipaggiamento view")

-- The list the player sees: loading (card or empty list with the reading
-- caption) or rows.
local function listPages()
    return view.snapshotPages
        or view.personalProjection and view:personalPilotPages(view.personalProjection)
        or {}
end
local function shownRows()
    local count = 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            if not entry.section then
                count = count + 1
            end
        end
    end
    return count
end
local function loading()
    if view.initial then
        return true
    end
    if shownRows() > 0 then
        return false
    end
    local inventory = view.inventory
    return (view.pending or 0) > 0
        or core.profiles.buildTransition ~= nil
        or not inventory
        or inventory.worker ~= nil
end

local phases, state, firstList, settledAt = {}, nil, nil, nil
local timeline, lastCount = {}, nil
local sinceOpen = 0
local function observe()
    local count = shownRows()
    if count ~= lastCount then
        timeline[#timeline + 1] = ("%d@%.1f"):format(count, sinceOpen)
        lastCount = count
    end
    local current = loading() and "loading" or "list"
    if current ~= state then
        phases[#phases + 1] = ("%s@%.1f"):format(current, sinceOpen)
        state = current
        if current == "list" and not firstList then
            firstList = sinceOpen
        end
    end
end
local cycles = 0
for _ = 1, 900 do
    frame()
    sinceOpen = sinceOpen + 0.1
    local before = state
    observe()
    if before == "list" and state == "loading" then
        cycles = cycles + 1
    end
    if os.getenv("DEBUG_LOADING") and math.floor(sinceOpen * 10 + 0.5) % 20 == 0 then
        local inv = view.inventory
        print(
            ("t=%.1f worker=%s pending=%s retry=%s offersRetry=%s passes=%s"):format(
                sinceOpen,
                tostring(inv and inv.worker ~= nil),
                tostring(inv and inv.rows and inv.rows.pending),
                tostring(inv and inv.retry),
                tostring(view.personalOffersRetry),
                tostring(inv and inv.passes)
            )
        )
    end
    if not settledAt and state == "list" and (view.pending or 0) == 0 and not next(arriving) then
        settledAt = sinceOpen
    end
end

-- The dungeons named in the Per fonte groups of the final list.
local dungeons, rows = {}, 0
for _, page in ipairs(listPages()) do
    for _, entry in ipairs(page) do
        if not entry.section then
            rows = rows + 1
            local seen = {}
            for _, route in ipairs(entry.pilotSources or {}) do
                if route.kind == "dungeon" and route.data and route.data.dungeon then
                    seen[route.data.dungeon] = true
                end
            end
            local source = entry.source
            if type(source) == "table" and type(source.dungeonKey) == "string" then
                seen[source.dungeonKey] = true
            end
            for key in pairs(seen) do
                dungeons[key] = (dungeons[key] or 0) + 1
            end
        end
    end
end
local names = {}
for key, count in pairs(dungeons) do
    names[#names + 1] = ("%s=%d"):format(key, count)
end
table.sort(names)

-- The Per fonte group captions of the final list.
local captions = {}
for _, page in ipairs(view:sourcePages(listPages())) do
    for _, entry in ipairs(page) do
        if entry.group then
            captions[entry.group.caption] = true
        end
    end
end

-- The candidate pool of the ten Per me slots and the dungeons it covers.
local reader = runtime.RewardEquipmentReader
local pool, poolDungeons, poolIDs = 0, {}, {}
local function count(candidates)
    for _, candidate in ipairs(candidates or {}) do
        if not poolIDs[candidate.id] then
            poolIDs[candidate.id] = true
            pool = pool + 1
        end
        for _, source in ipairs(candidate.sources or {}) do
            if source.dungeon then
                poolDungeons[source.dungeon] = true
            end
        end
    end
end
count((reader.neckCandidates(core, true)))
count(reader.headCandidates(core, true))
count((reader.shoulderCandidates(core, true, true)))
for _, slot in ipairs({
    "HandsSlot",
    "BackSlot",
    "WristSlot",
    "ChestSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
}) do
    local _, _, _, candidates = reader.catalogueCandidate(slot, true, core)
    count(candidates)
end
local armorPool = pool
-- Rings, trinkets and weapons: the pool the class may wear; the scan then
-- leaves out the weapon kinds not trained.
local swords, weapons = 0, 0
for _, slot in ipairs({
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}) do
    local _, _, _, candidates = reader.catalogueCandidate(slot, true, core)
    for _, candidate in ipairs(candidates or {}) do
        local item = describe(candidate.id)
        if not poolIDs[candidate.id] and item and item.class == 2 then
            weapons = weapons + 1
            swords = swords + ((item.subclass == 7 or item.subclass == 8) and 1 or 0)
        end
    end
    count(candidates)
end
-- The weapons of the final list, by kind.
local suggestedWeapons, suggestedSwords, jewels = 0, 0, 0
for _, page in ipairs(listPages()) do
    for _, entry in ipairs(page) do
        local result = not entry.section and (entry.comparisonResult or entry.comparison)
        local item = result and result.item and describe(result.item.id)
        if item and item.class == 2 then
            suggestedWeapons = suggestedWeapons + 1
            suggestedSwords = suggestedSwords + ((item.subclass == 7 or item.subclass == 8) and 1 or 0)
        elseif item and (item.slot == "INVTYPE_FINGER" or item.slot == "INVTYPE_TRINKET") then
            jewels = jewels + 1
        end
    end
end
local poolNames = {}
for key in pairs(poolDungeons) do
    poolNames[#poolNames + 1] = key
end
table.sort(poolNames)

local report = {
    ("scans=%d slices=%d longestSlice=%.1fms cycles=%d phases=%s"):format(
        scans,
        slices,
        longest,
        cycles,
        table.concat(phases, ",")
    ),
    ("firstList=%s settled=%s requests=%d arrivals=%d rows=%d"):format(
        tostring(firstList),
        tostring(settledAt),
        stats.requests,
        stats.arrivals,
        rows
    ),
    "dungeons: " .. table.concat(names, " "),
    "rows over time: " .. table.concat(timeline, ","),
    ("pool=%d candidates (%d armor slots, %d rings/trinkets/weapons) over %d dungeons: %s"):format(
        pool,
        armorPool,
        pool - armorPool,
        #poolNames,
        table.concat(poolNames, " ")
    ),
    ("weapons in pool=%d swords=%d | suggested weapons=%d swords=%d rings/trinkets=%d"):format(
        weapons,
        swords,
        suggestedWeapons,
        suggestedSwords,
        jewels
    ),
}
if os.getenv("DEBUG_LOADING") then
    local inv = view.inventory
    print("inventory rows", inv and inv.rows and #inv.rows, inv and inv.rows and inv.rows.pending)
    local loadout = core.upgrades:loadout(core.roster.members[core.character])
    print("loadout", loadout and loadout.context and loadout.context.buildStatus, loadout and loadout.pending)
    for slot, group in pairs(inv and inv.rows and inv.rows.pilot or {}) do
        print(slot, group.state, #group.cache, group.equipped and group.equipped.name)
    end
    local proj = view.personalProjection
    print("proj", proj and #proj.owned, proj and #proj.acquire)
    print("profile", core.profiles.buildSnapshot, core.profiles.buildTransition)
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local keys = {}
            for k in pairs(entry) do
                keys[#keys + 1] = k
            end
            print(entry.section or "row", table.concat(keys, ","))
        end
    end
end
local function check(condition, message)
    if not condition then
        error("upgrade_loading: " .. message .. "\n" .. table.concat(report, "\n"), 0)
    end
end
-- One loading phase, then a list that is only updated in place.
check(cycles == 0, "the list went back to loading")
check(
    #phases == 2 and phases[1]:match("^loading") and phases[2]:match("^list"),
    "more than one loading phase"
)
check(firstList and firstList <= 3, "the first list took longer than three seconds")
check(settledAt and settledAt <= 10, "the list did not settle within ten seconds")
-- Arrivals and skill-ups never restart a pass for nothing: a bounded number
-- of passes over 90 seconds of constant arrivals and nine skill-ups.
check(scans <= 15, "too many scan passes: " .. scans)
check(longest <= 8, "a slice took longer than 8 ms")
-- The pool covers the dungeons of the level, not only the old reviewed list,
-- and the Per fonte groups name each dungeon of the list.
check(pool >= 100, "the dungeon candidate pool is too small: " .. pool)
for _, key in ipairs({ "maraudon", "zulfarrak", "sunkenTemple", "uldaman" }) do
    check(poolDungeons[key], "no candidate from " .. key)
end
for _, key in ipairs({ "hyjalSummit", "onyxiasLair", "barrowDeeps", "stratholme", "ragefireChasm" }) do
    check(not poolDungeons[key], "a candidate from " .. key .. " at level 49")
end
check(rows >= 10, "too few suggestions: " .. rows)
-- Rings, trinkets and weapons are in the pool; the druid never gets a sword.
check(pool - armorPool >= 20, "no ring, trinket or weapon candidates")
check(weapons > 0 and swords == 0, "a sword in the druid pool")
check(suggestedWeapons > 0 and suggestedSwords == 0, "no staff or mace suggested, or a sword")
check(jewels > 0, "no ring or trinket suggested")
local listed = 0
for key in pairs(dungeons) do
    listed = listed + 1
    check(Data.instances[key].level[2] >= 37 and not Data.instances[key].raid, "suggestion from " .. key)
    check(captions[Data.instances[key].names[1]], "no Per fonte group named " .. Data.instances[key].names[1])
end
check(listed >= 3 and dungeons.maraudon and dungeons.sunkenTemple, "suggestions from too few dungeons")

-- Switch to the profiles chosen by hand and back -------------------------------------------
--
-- A profile chosen by hand scores the same catalogue, weapons included, and
-- the same other sources (journal quest rewards, artisan offers, guild
-- listings): switching shows at most one short loading phase, never goes
-- back to loading, reads no item again and compares again only for a
-- profile not seen before. The activity scan keeps its own schedule in
-- every profile; its comparisons are reported apart.
local Reader = runtime.UpgradeReader
local itemReads, compares, arrival = 0, 0, false
do
    -- An arrival event checks the item it names; only the scan's reads count.
    local changed = core.upgrades.itemChanged
    core.upgrades.itemChanged = function(...)
        arrival = true
        local ok, err = pcall(changed, ...)
        arrival = false
        assert(ok, err)
    end
    local read = Reader.item
    Reader.item = function(...)
        if not arrival then
            itemReads = itemReads + 1
        end
        return read(...)
    end
    local compare = runtime.Upgrade.compare
    runtime.Upgrade.compare = function(...)
        compares = compares + 1
        return compare(...)
    end
end
-- The comparisons the Per me scan makes (its memo misses), apart from those
-- of the activity scan and of the item detail.
local scanCompares = 0
do
    local measureItem = core.upgrades.measure
    core.upgrades.measure = function(self, ...)
        if self.inventoryMemo then
            scanCompares = scanCompares + 1
        end
        return measureItem(self, ...)
    end
end
local member = core.roster.members[core.character]
local profilesByKey = {}
for _, row in ipairs(view.buildProfiles(member)) do
    profilesByKey[row.key] = row
end
-- The rows of the list by source kind (catalogue groups count as "catalogue").
local function sourceCounts()
    local counts = {}
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            if not entry.section and not entry.heading then
                local kind = entry.pilotSources and "catalogue" or entry.kind or "other"
                counts[kind] = (counts[kind] or 0) + 1
            end
        end
    end
    local parts = {}
    for kind, n in pairs(counts) do
        parts[#parts + 1] = kind .. "=" .. n
    end
    table.sort(parts)
    return table.concat(parts, " "), counts
end
local function switch(key)
    local before = {
        reads = itemReads,
        compares = compares,
        scanCompares = scanCompares,
        scans = scans,
        requests = stats.requests,
    }
    if key then
        view:selectPersonalProfile(assert(profilesByKey[key], "no profile " .. key))
    else
        view:selectPersonalProfile(nil)
    end
    client.settle()
    state, phases, sinceOpen, firstList, lastCount, timeline = nil, {}, 0, nil, nil, {}
    local switchCycles = 0
    for _ = 1, 150 do
        frame()
        sinceOpen = sinceOpen + 0.1
        local previous = state
        observe()
        if previous == "list" and state == "loading" then
            switchCycles = switchCycles + 1
        end
    end
    local result = {
        key = key or "auto",
        rows = shownRows(),
        reads = itemReads - before.reads,
        compares = compares - before.compares,
        scanCompares = scanCompares - before.scanCompares,
        scans = scans - before.scans,
        requests = stats.requests - before.requests,
        cycles = switchCycles,
        phases = table.concat(phases, ","),
        phaseCount = #phases,
        firstList = firstList,
        selection = view.manualSelection,
    }
    local sources, counts = sourceCounts()
    result.sources, result.weapons = counts, 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local result_ = not entry.section and (entry.comparisonResult or entry.comparison)
            local slot = result_ and result_.slot
            if slot == "MainHandSlot" or slot == "SecondaryHandSlot" or slot == "RangedSlot" then
                result.weapons = result.weapons + 1
            end
        end
    end
    report[#report + 1] = ("switch %s: rows=%d (%s, weapons %d) reads=%d compares=%d (scan %d) scans=%d requests=%d cycles=%d phases=%s"):format(
        result.key,
        result.rows,
        sources,
        result.weapons,
        result.reads,
        result.compares,
        result.scanCompares,
        result.scans,
        result.requests,
        result.cycles,
        result.phases
    )
    return result
end
local bear = switch("model:feralBear")
local cat = switch("model:feralCat")
local bearAgain = switch("model:feralBear")
local automatic = switch(nil)

-- Skill-ups, an equipment change and a bag update ----------------------------------------
--
-- While levelling the client fires SKILL_LINES_CHANGED at every weapon,
-- defense or profession skill-up, PLAYER_EQUIPMENT_CHANGED when a piece is
-- swapped and BAG_UPDATE_DELAYED at every loot. None of them may take the
-- list back to loading or empty it, and the partial and estimate rows stay
-- until a fresher result replaces them. Each event reports the item reads and
-- comparisons it cost.
local Presentation = runtime.ComparisonPresentation
local function partialMemo()
    local kept = 0
    for _, entry in pairs(view.inventory and view.inventory.memo or {}) do
        kept = kept + (entry.partial and 1 or 0)
    end
    return kept
end
local function partialRows()
    local partial = 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local result = not entry.section and (entry.comparisonResult or entry.comparison)
            if result and (entry.estimate or Presentation.isPartial(result)) then
                partial = partial + 1
            end
        end
    end
    return partial
end
local function event(name, act, seconds)
    local before = { reads = itemReads, compares = compares, scans = scans, scanCompares = scanCompares }
    local rowsBefore, partialBefore, memoBefore = shownRows(), partialRows(), partialMemo()
    act()
    client.settle()
    local wentLoading, minRows, minPartial = false, shownRows(), partialRows()
    for _ = 1, math.floor((seconds or 6) * 10 + 0.5) do
        frame()
        if loading() then
            wentLoading = true
        end
        minRows = math.min(minRows, shownRows())
        minPartial = math.min(minPartial, partialRows())
    end
    local result = {
        name = name,
        loading = wentLoading,
        rowsBefore = rowsBefore,
        rowsAfter = shownRows(),
        minRows = minRows,
        partialBefore = partialBefore,
        partialAfter = partialRows(),
        minPartial = minPartial,
        reads = itemReads - before.reads,
        compares = compares - before.compares,
        scanCompares = scanCompares - before.scanCompares,
        partialMemo = memoBefore,
        scans = scans - before.scans,
    }
    report[#report + 1] = ("event %s: loading=%s rows=%d>%d (min %d) partial=%d>%d (min %d) reads=%d compares=%d (scan %d, partial memo %d) scans=%d"):format(
        name,
        tostring(wentLoading),
        rowsBefore,
        result.rowsAfter,
        minRows,
        partialBefore,
        result.partialAfter,
        minPartial,
        result.reads,
        result.compares,
        result.scanCompares,
        result.partialMemo,
        result.scans
    )
    return result
end
-- Weapon skill-up: Staves 245 -> 246 of 250.
local staves = player.weaponSkills[136]
staves.maxRank = 250
local weaponSkill = event("weapon skill", function()
    staves.rank = staves.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
-- Defense skill-up: not a weapon skill, the trained skills stay the same.
local defense = event("defense", function()
    fire("SKILL_LINES_CHANGED")
end)
-- Skinning 277 -> 278: the profession rows are read again.
local skinning = player.professions[9]
local profession = event("profession", function()
    skinning.rank = skinning.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
-- A worn piece swapped for another of the same level.
local slotIndex
for index, slot in ipairs(runtime.Profile.slots) do
    if slot == "WristSlot" then
        slotIndex = index
    end
end
local equipment = event("equipment", function()
    player.equipment.WristSlot = {
        id = 900016,
        link = "|cff0070dd|Hitem:900016:0:0:0:0:0:0:0:49:::::|h[Worn 900016]|h|r",
    }
    fire("PLAYER_EQUIPMENT_CHANGED", slotIndex, true)
end, 8)
-- A loot: the bags change, the worn gear does not.
local bag = event("bag update", function()
    fire("BAG_UPDATE_DELAYED")
end)
-- A talent event that changes nothing (the client fires it at a level-up or
-- when the talent pane opens): the build is read again, the list stays.
local talent = event("talent", function()
    fire("PLAYER_TALENT_UPDATE")
end, 8)
local sequence = { weaponSkill, defense, profession, equipment, bag, talent }
-- The same events on a profile chosen by hand: its list, with weapons and
-- the other sources, stays in place too.
local bearLast = switch("model:feralBear")
local manualSkill = event("manual weapon skill", function()
    staves.rank = staves.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
local manualBag = event("manual bag update", function()
    fire("BAG_UPDATE_DELAYED")
end)
local manualTalent = event("manual talent", function()
    fire("PLAYER_TALENT_UPDATE")
end, 8)
if measure then
    print(table.concat(report, "\n"))
    os.exit(0)
end
for _, result in ipairs({ bear, cat, bearAgain, automatic }) do
    check(result.cycles == 0, result.key .. ": the list went back to loading after the switch")
    check(result.phaseCount <= 2 and result.phases:match("list@[%d.]+$"), result.key .. ": loading phases")
    check(result.firstList and result.firstList <= 2, result.key .. ": the list took over two seconds")
    -- Another build looks at a few other world items (WorldGear): only those
    -- are read, once. Coming back to a build reads nothing.
    local fresh = result == bear and 12 or 0
    check(result.reads <= fresh and result.requests <= fresh, result.key .. ": items read again")
    check(result.scans <= 3, result.key .. ": too many scan passes")
end
check(bear.selection and bear.selection == bearAgain.selection, "the Bear selection was not kept")
check(bear.rows >= 5 and cat.rows >= 5, "too few suggestions for a profile chosen by hand")
-- Back on a profile already seen, its list shows at once and its final
-- comparisons are reused (the automatic build still remakes the partial ones).
check(bearAgain.scanCompares == 0, "comparisons made again for a profile already seen")
check(automatic.scanCompares == 0, "comparisons made again back on the automatic build")
-- Weapons are suggested for the profiles chosen by hand too.
check(bear.weapons > 0 and cat.weapons > 0, "no weapon suggested for a profile chosen by hand")
check(bearAgain.phaseCount == 1 and automatic.phaseCount == 1, "loading again for a profile already seen")
check(automatic.rows == rows, "the automatic list changed after the switches")
for _, result in ipairs(sequence) do
    check(not result.loading, result.name .. ": the list went back to loading")
    check(result.minRows > 0, result.name .. ": the list was emptied")
    check(
        result.minPartial >= math.min(result.partialBefore, result.partialAfter),
        result.name .. ": partial rows dropped"
    )
end
-- Skill-ups change nothing the comparisons use: no item is read, the Per me
-- scan does not start again and compares nothing (the activity scan makes
-- its own pass for the profession ranks).
for _, result in ipairs({ weaponSkill, defense, profession }) do
    check(result.reads == 0 and result.scans == 0, result.name .. ": items read or the scan restarted")
    check(result.scanCompares == 0, result.name .. ": comparisons made again")
    check(result.minRows == result.rowsBefore, result.name .. ": rows disappeared")
    check(result.rowsAfter == result.rowsBefore, result.name .. ": the list changed")
end
-- A loot keeps the gear: no item is read and only the partial comparisons,
-- which a bag change may complete, are made again.
check(bag.reads == 0, "bag update: items read again")
check(bag.scanCompares <= bag.partialMemo, "bag update: final comparisons made again")
check(bag.minRows == bag.rowsBefore, "bag update: rows disappeared")
check(bag.rowsAfter == bag.rowsBefore, "bag update: the list changed")
-- On a profile chosen by hand: no loading, no emptied list, the skill-up and
-- the loot read no item and keep the rows.
-- The few world items only this build looks at are read again after the
-- talent event; the client has them, so nothing is asked of the server.
check(bearLast.cycles == 0 and bearLast.requests == 0, "manual: the switch after the events asked for items")
check(bearLast.reads <= 12, "manual: the switch after the events read items")
for _, result in ipairs({ manualSkill, manualBag, manualTalent }) do
    check(not result.loading, result.name .. ": the list went back to loading")
    check(result.minRows > 0, result.name .. ": the list was emptied")
end
for _, result in ipairs({ manualSkill, manualBag }) do
    check(result.reads == 0, result.name .. ": items read again")
    check(result.minRows == result.rowsBefore, result.name .. ": rows disappeared")
    check(result.rowsAfter == result.rowsBefore, result.name .. ": the list changed")
end
check(manualSkill.scans == 0 and manualSkill.scanCompares == 0, "manual weapon skill: the scan restarted")
check(manualBag.scanCompares <= manualBag.partialMemo, "manual bag update: final comparisons made again")
-- New gear makes the comparisons again, reading only the worn items.
check(equipment.reads <= 10, "equipment: items read again: " .. equipment.reads)
print("upgrade_loading: " .. table.concat(report, " | "))
