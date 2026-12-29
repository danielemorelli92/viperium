-- Standalone: lua tests/login_preload.lua [--measure] (run by scripts/check.sh).
--
-- The login preload and the loading screen, on the real addon booted on the
-- preview client as the level-49 Feral Druid of tests/upgrade_loading.lua
-- (same item world: the client knows no item at login, a read or request
-- schedules its arrival and GET_ITEM_INFO_RECEIVED). Each login boots a
-- fresh client and addon on the SavedVariables the previous one left.
--
-- * cold login: time until the preload is over and the client requests;
-- * warm login on the saved reads: client requests near zero;
-- * an item that never arrives: preload and screen still end by their caps;
-- * the window opened mid-preload shows the loading screen, then the page;
-- * opened after the preload: no screen; combat pauses the preload;
-- * the equipment step timed out on data shaped like the owner's (items that
--   never arrive, stats that never come, slow reads): the scan goes on in the
--   background, the page resumes it and shows a list at once or within
--   seconds, never goes back to loading and settles;
-- * a row picked on the provisional list keeps its docked detail while the
--   list fills, the pass publishes and later passes run;
-- * reputation rewards that improve the character: Home shows them and
--   Ricompense "Per me" its names as soon as the window opens; standing,
--   gear and level changes update them in place (3.2.4);
-- * Per me ready at login on the owner's data with every step: the search
--   ends inside the preload, the page opens on its list with no reading
--   caption (groups folded too) and no new pass, a follow-up pass over the
--   list shows none, and a warm login shows the saved list at once (3.3.1).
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
local RecipeWorld = assert(loadfile("tests/recipe_world.lua"))()

-- Every reward item of the reputation guide, each level version included.
local reputationRewards = {}
for _, faction in ipairs(addon.ReputationGuide.factions) do
    for _, reward in ipairs(faction.rewards) do
        if not reward.skill and not reward.minor then
            reputationRewards[reward.item] = true
            for _, version in ipairs(reward.versions or {}) do
                reputationRewards[version[2]] = true
            end
        end
    end
end

local function boot(savedDB, options)
    options = options or {}
    local lost = options.lost or {}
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
    env.ViperiumDB = savedDB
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
        elseif options.reputationUpgrades and reputationRewards[id] then
            -- Reputation rewards above the worn level-40 gear (section 8).
            level = 52
            required = 48
            slot = armorSlots[id % #armorSlots + 1]
            subclass = (slot == "INVTYPE_CLOAK" or slot == "INVTYPE_NECK") and 0 or 2
            name = ("Reputation %d"):format(id)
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
            link = World.itemLink(row[1], "Worn " .. row[1]),
        }
    end

    -- The client's item cache: nothing is known at login. A read or a request of
    -- an unknown item schedules its arrival 0.3 to 1.5 seconds later.
    local cached, arriving = {}, {}
    local stats = { requests = 0, arrivals = 0, quests = 0 }
    local now = 0
    local function want(id)
        if not cached[id] and not arriving[id] and describe(id) then
            -- A lost item is asked for but never arrives.
            arriving[id] = lost[id] and math.huge or now + 0.3 + (id % 13) * 0.1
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
        return "|cff0070dd" .. World.itemLink(item.id, item.name) .. "|r"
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
    -- Items the client knows whose stats never come: GetItemStats answers
    -- nil ("nil") or an empty table ("empty"), like 11122 and 263411 in game.
    local blankStats = options.blankStats or {}
    items.GetItemStats = function(query)
        local item = lookup(query)
        if item and blankStats[item.id] then
            return blankStats[item.id] == "empty" and {} or nil
        end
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

    -- The Leatherworking recipe catalogue (3.2.4): recipe items the client
    -- loads like the others; catalogue equipment IDs stay equipment. The
    -- owner-data sessions of the equipment step keep the world of 3.2.3
    -- (`noRecipes`): their recipe items answer as plain items.
    local install = options.noRecipes and function()
        return { requests = 0, recipes = {} }
    end or RecipeWorld.install
    local recipeStats = install(env, addon, {
        profession = 165,
        name = "Conciatura",
        cached = function(id)
            return cached[id] == true
        end,
        request = function(id)
            if not cached[id] and not arriving[id] then
                arriving[id] = lost[id] and math.huge or now + 0.3 + (id % 13) * 0.1
                stats.requests = stats.requests + 1
            end
        end,
        exclude = function(id)
            return firstDungeon[id] ~= nil or declared[id] ~= nil or id >= 900000
        end,
    })
    stats.recipes = recipeStats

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

    -- Every item read costs simulated profile time, so time slices are visible.
    do
        local info = items.GetItemInfo
        items.GetItemInfo = function(...)
            profileClock = profileClock + (options.readCost or 0.05)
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

    -- Quest data requests count as client requests too.
    local log = env.C_QuestLog
    if log and log.RequestLoadQuestByID then
        local request = log.RequestLoadQuestByID
        log.RequestLoadQuestByID = function(...)
            stats.quests = stats.quests + 1
            return request(...)
        end
    end
    return {
        env = env,
        client = client,
        world = world,
        player = player,
        stats = stats,
        cached = cached,
        worn = worn,
        fire = fire,
        frame = frame,
        run = run,
        runtime = runtime,
        ui = function()
            return mainUi
        end,
        clock = function()
            return now
        end,
    }
end

-- Helpers ----------------------------------------------------------------------------------

-- SavedVariables survive a logout as plain data: copy them as the client
-- would write and read them back, and refuse anything that is not data.
local function saved(value, path)
    local kind = type(value)
    if kind == "table" then
        local result = {}
        for key, child in pairs(value) do
            assert(type(key) == "string" or type(key) == "number", "bad SavedVariables key at " .. path)
            result[key] = saved(child, path .. "." .. tostring(key))
        end
        return result
    end
    assert(kind == "string" or kind == "number" or kind == "boolean", "not data at " .. path .. ": " .. kind)
    return value
end

local function size(value)
    if type(value) ~= "table" then
        return #tostring(value) + 2
    end
    local total = 2
    for key, child in pairs(value) do
        total = total + #tostring(key) + 2 + size(child)
    end
    return total
end

-- Logs in: a fresh client and addon on `db`, the worn items known from the
-- login screen like in game. Returns the session.
local function login(db, options)
    local session = boot(db and saved(db, "ViperiumDB"), options)
    for _, row in pairs(session.worn) do
        session.cached[row[1]] = true
    end
    session.fire("ADDON_LOADED", "Viperium")
    session.fire("PLAYER_ENTERING_WORLD")
    local ui = assert(session.ui(), "Main.lua built no UI")
    session.core = ui.core
    session.player.core = ui.core
    session.fire("GUILD_ROSTER_UPDATE")
    return session
end

-- Runs frames until `done()` or `limit` seconds; returns the seconds taken.
local function until_(session, done, limit)
    local start = session.clock()
    for _ = 1, math.floor(limit * 10 + 0.5) do
        if done() then
            break
        end
        session.frame()
    end
    return session.clock() - start
end

local function preloadOver(session)
    return function()
        return session.core.preload.finished ~= nil
    end
end

local function requests(session)
    return session.stats.requests + session.stats.quests
end

local function screenShown(ui)
    return ui.loading and ui.loading.pane:IsShown() and ui.loading.steps ~= nil
end

local report, failures = {}, {}
local function check(condition, message)
    if not condition then
        failures[#failures + 1] = message
    end
end
local function states(preload)
    local parts = {}
    for _, step in ipairs(preload.steps) do
        parts[#parts + 1] = step.definition.key .. "=" .. step.state
    end
    return table.concat(parts, " ")
end

-- 1. Cold login -----------------------------------------------------------------------------

local cold = login(nil)
local Preload = cold.runtime.Preload
local coldTime = until_(cold, preloadOver(cold), Preload.cap + 10)
local coldPreload = cold.core.preload
local coldRequests = requests(cold)
local coldScan = cold.core.upgrades.preloadScan
report[#report + 1] = ("cold login: preload %.1fs, %d client requests (%d item, %d quest), %s"):format(
    coldTime,
    coldRequests,
    cold.stats.requests,
    cold.stats.quests,
    states(coldPreload)
)
check(coldPreload.finished, "the cold preload did not finish")
check(coldTime <= Preload.cap, "the cold preload exceeded its cap")
check(coldPreload.steps[1].state == "done", "the roster step did not complete")
check(coldScan and coldScan.rows, "the preload left no Per me rows")
-- The recipes step read the Leatherworking catalogue (Ricette mancanti).
local function missingRecipes(session)
    local job = session.core.recipes.checklist.jobs[165]
    local count = 0
    for _ in pairs(job and job.missing or {}) do
        count = count + 1
    end
    return job, count
end
local coldRecipesStep = coldPreload.steps[7]
local coldJob, coldMissing = missingRecipes(cold)
report[#report + 1] = ("cold recipes: step %s after %.1fs, %d recipe items asked, %d missing recipes"):format(
    coldRecipesStep.state,
    coldRecipesStep.finishedAt or -1,
    cold.stats.recipes.requests,
    coldMissing
)
check(coldRecipesStep.definition.key == "recipes", "the preload has no recipes step")
check(coldRecipesStep.state == "done", "the recipes step did not complete: " .. coldRecipesStep.state)
check(coldJob and coldJob.input == nil, "the recipe catalogue was not read by the preload")
check(coldMissing > 200, "the preload found too few missing recipes: " .. coldMissing)
local equipmentStep = coldPreload.steps[5]
check(
    equipmentStep.definition.key == "equipment"
        and (equipmentStep.state == "done" or equipmentStep.state == "partial"),
    "the equipment step neither completed nor ended partial"
)
-- Opened after the preload: no loading screen, the page at once with the
-- preloaded comparisons.
local coldUi = cold.ui()
coldUi:show()
coldUi:navigate("upgrades")
cold.client.settle()
check(not screenShown(coldUi), "the loading screen showed after the preload")
check(coldUi.upgrades and coldUi.upgrades.pane:IsShown(), "Per me did not open after the preload")
check(
    coldUi.upgrades and coldUi.upgrades.inventory == coldScan,
    "the page did not take the preloaded Per me scan over"
)
cold.run(5)
cold.fire("PLAYER_LOGOUT")
local db = cold.env.ViperiumDB
local record
for _, row in pairs(db["local"].privateCharacters or {}) do
    record = row.itemReads and row or record
end
local itemReads = record and record.itemReads
local savedItems = itemReads and itemReads.count or 0
report[#report + 1] = ("saved reads: %d items (%d bytes), %d quest names, %d item names"):format(
    savedItems,
    itemReads and size(itemReads) or 0,
    db["local"].readNames and db["local"].readNames.count.quest or 0,
    db["local"].readNames and db["local"].readNames.count.item or 0
)
check(savedItems > 50, "the item reads were not saved")
local recipeReads = db["local"].recipeReads
local savedRecipes = recipeReads and recipeReads.count or 0
report[#report + 1] = ("saved recipe reads: %d recipes (%d bytes)"):format(
    savedRecipes,
    recipeReads and size(recipeReads) or 0
)
check(savedRecipes >= 400, "the recipe reads were not saved: " .. savedRecipes)
check(savedRecipes <= cold.runtime.ReadCache.recipeLimit * 1.1, "the recipe reads grew past their bound")
check(savedItems <= cold.runtime.ReadCache.itemLimit * 1.1, "the item reads grew past their bound")

-- 2. Warm login ----------------------------------------------------------------------------

local warm = login(db)
local warmTime = until_(warm, preloadOver(warm), Preload.cap + 10)
local warmRecipeAsks = warm.stats.recipes.requests
local warmRequests = requests(warm)
local hits = warm.runtime.ReadCache.stats.itemHits
report[#report + 1] = ("warm login: preload %.1fs, %d client requests (%d item, %d quest), %d saved reads used, %s"):format(
    warmTime,
    warmRequests,
    warm.stats.requests,
    warm.stats.quests,
    hits,
    states(warm.core.preload)
)
check(warm.core.preload.finished, "the warm preload did not finish")
check(warmTime < coldTime, "the warm preload was not faster than the cold one")
check(hits >= savedItems * 0.8, "the warm login did not use the saved reads")
check(
    warmRequests <= math.max(5, coldRequests * 0.05),
    "the warm login asked the client again: " .. warmRequests
)

-- Recipes from the saved reads: no client request for them, the step over
-- in one pass, and Ricette mancanti open on its rows at once.
do
    local step = warm.core.preload.steps[7]
    local _, missing = missingRecipes(warm)
    local ui = warm.ui()
    ui:show()
    ui:navigate("recipeExchange")
    warm.client.settle()
    local view = ui.recipeExchange
    local reading = view.loading.message ~= nil
    local rows = 0
    for _, row in ipairs(view.rows) do
        rows = rows + (row:IsShown() and 1 or 0)
    end
    report[#report + 1] = ("warm recipes: step %s, %d recipe items asked by the preload (%d by the page icons), %d saved recipe reads used, %d missing, %d rows on open, reading %s"):format(
        step.state,
        warmRecipeAsks,
        warm.stats.recipes.requests - warmRecipeAsks,
        warm.runtime.ReadCache.stats.recipeHits,
        missing,
        rows,
        tostring(reading)
    )
    check(step.state == "done", "the warm recipes step did not complete")
    check(warmRecipeAsks == 0, "the warm preload asked the client for recipes again")
    check(missing == coldMissing, "the warm login found other missing recipes than the cold one")
    check(not reading and rows > 0, "Ricette mancanti did not open on its rows after the warm preload")
    ui:toggle()
end

-- The store stays within its bound (least recently used out) and drops
-- reads unused for longer than its age limit at the next login.
do
    local cache, core = warm.runtime.ReadCache, warm.core
    local limit = cache.itemLimit
    cache.itemLimit = 50
    local sample = core.upgrades:resolve(next(warm.cached) and tostring(next(warm.cached)) or "900001")
    local base = sample and sample.id
    for offset = 1, 80 do
        local copy = {}
        for key, value in pairs(sample or {}) do
            copy[key] = value
        end
        copy.id = 5000000 + offset
        cache.rememberItem(core, copy.id, copy)
    end
    check(base ~= nil and cache.itemCount(core) <= 55, "the item store grew past its bound")
    cache.itemLimit = limit
    local store = core.private:record().itemReads
    local old = 0
    for _, entry in pairs(store.items) do
        entry.at, old = 1, old + 1
    end
    cache.prune(core)
    check(old > 0 and core.private:record().itemReads == nil, "reads past the age limit survived the pruning")
end

-- A new client build retires the saved reads.
do
    local copy = saved(db, "ViperiumDB")
    local session = boot(copy, {})
    session.env.GetBuildInfo = function()
        return "1.60.1", "71542", "Dec 20 2026", 16001
    end
    session.fire("ADDON_LOADED", "Viperium")
    local stale = 0
    for _, row in pairs(session.env.ViperiumDB["local"].privateCharacters or {}) do
        stale = stale + (row.itemReads and 1 or 0)
    end
    check(stale == 0, "item reads of another client build survived the login")
    check(
        session.env.ViperiumDB["local"].readNames == nil,
        "names of another client build survived the login"
    )
    check(
        session.env.ViperiumDB["local"].recipeReads == nil,
        "recipe reads of another client build survived the login"
    )
end

-- 3. An item that never arrives, the window open from the start -------------------------------

-- The screen stays until the preload is over (no screen cap since 3.2.4):
-- the equipment and recipes steps wait for items that never come and end
-- by their own timeouts, marked partial, and the preload by its cap at most.
do
    local lost = {}
    -- Every catalogue and recipe item the cold login asked for never arrives.
    for id in pairs(cold.cached) do
        lost[id] = true
    end
    local session = login(nil, { lost = lost })
    -- And a recipes step that never completes: only its timeout ends it.
    local recipesDefinition = session.runtime.Preload.definitions[7]
    recipesDefinition.run = function() end
    local ui = session.ui()
    session.run(0.5)
    ui:show()
    ui:navigate("upgrades")
    session.client.settle()
    local shownAtOpen = screenShown(ui)
    local hiddenEarly = false
    local screenTime = until_(session, function()
        local over = session.core.preload.finished ~= nil
        if not screenShown(ui) and not over then
            hiddenEarly = true
        end
        return not screenShown(ui) or over
    end, Preload.cap + 10)
    session.run(0.2)
    local preload = session.core.preload
    local recipesStep = preload.steps[7]
    report[#report + 1] = ("items never arrive: screen %.1fs, preload %.1fs active, %s"):format(
        screenTime,
        preload.active,
        states(preload)
    )
    check(shownAtOpen, "the loading screen did not show mid-preload")
    check(not hiddenEarly, "the loading screen closed before the preload was over")
    check(screenTime > 20, "the slow preload did not outlast the old 20 s screen cap")
    check(preload.finished, "the preload never ended with a missing item")
    check(preload.active <= Preload.cap + 1, "the preload outlived its cap")
    check(
        recipesStep.definition.key == "recipes"
            and recipesStep.state == "partial"
            and recipesStep.active <= recipesStep.definition.timeout + 0.5,
        "the recipes step that never completes did not end partial by its timeout: " .. states(preload)
    )
    check(not screenShown(ui), "the loading screen outlived the preload")
    session.run(1)
    check(ui.upgrades and ui.upgrades.pane:IsShown(), "Per me did not open after the screen")
end

-- 3b. "Entra subito" -------------------------------------------------------------------------------

do
    local session = login(nil)
    local ui = session.ui()
    session.run(0.3)
    ui:show()
    ui:navigate("recipeExchange")
    session.client.settle()
    local button = ui.loading.enter
    local offered = screenShown(ui) and button ~= nil and button:IsVisible()
    local caption = ui.loading.progress and ui.loading.progress:GetText() or ""
    if button then
        button:Click()
    end
    session.client.settle()
    local left = not screenShown(ui)
    local running = session.core.preload:running()
    local page = ui.recipeExchange and ui.recipeExchange.pane:IsShown()
    until_(session, preloadOver(session), Preload.cap + 10)
    session.run(0.5)
    report[#report + 1] = ('"Entra subito": offered %s, caption "%s", page %s, preload went on %s, %s'):format(
        tostring(offered),
        caption,
        tostring(page),
        tostring(running),
        states(session.core.preload)
    )
    check(offered, 'the loading screen offered no "Entra subito" button')
    check(caption:find("/", 1, true) ~= nil, "the loading screen showed no steps done/total")
    check(left, '"Entra subito" did not close the loading screen')
    check(page and ui.page == "recipeExchange", '"Entra subito" did not show the requested page')
    check(running, "the preload stopped with the screen")
    check(session.core.preload.finished, "the preload did not finish in the background")
    check(not screenShown(ui), 'the loading screen came back after "Entra subito"')
end

-- 4. The window opened mid-preload shows the screen, then the page ------------------------------

do
    local session = login(nil)
    local ui = session.ui()
    session.run(0.3)
    ui:show()
    ui:navigate("upgrades")
    session.client.settle()
    check(screenShown(ui), "the loading screen did not show mid-preload")
    check(ui.activeView == nil, "a page showed under the loading screen")
    local done, total, label = session.core.preload:progress()
    check(total == #Preload.definitions and done < total and label, "no progress while preloading")
    local fills = {}
    local screenTime = until_(session, function()
        local width = ui.loading.fill:GetWidth()
        if fills[#fills] ~= width then
            fills[#fills + 1] = width
        end
        return not screenShown(ui)
    end, Preload.cap + 5)
    session.run(0.5)
    report[#report + 1] = ("open mid-preload: screen %.1fs, progress widths %d, %s"):format(
        screenTime,
        #fills,
        states(session.core.preload)
    )
    check(#fills >= 3, "the progress bar did not advance")
    check(ui.upgrades and ui.upgrades.pane:IsShown(), "Per me did not open after the screen")
    check(ui.page == "upgrades", "the requested page was lost")
    -- A later open never shows the screen again.
    ui:toggle()
    ui:toggle()
    check(not screenShown(ui), "the loading screen showed again")
end

-- 5. Combat pauses the preload -----------------------------------------------------------------

do
    local session = login(nil)
    session.run(0.5)
    session.player.combat = true
    local before = session.core.preload.active
    session.run(3)
    local paused = session.core.preload.active - before
    session.player.combat = false
    session.run(0.5)
    report[#report + 1] = ("combat: %.1fs of preload work during 3s of combat"):format(paused)
    check(paused < 0.2, "the preload ran in combat")
    check(session.core.preload.paused == nil, "the preload did not resume after combat")
    until_(session, preloadOver(session), Preload.cap + 10)
    check(session.core.preload.finished, "the preload did not finish after combat")
end

-- 6. The equipment step times out on the owner's data, the window opens after ------------------

-- Shaped like the owner's level-50 druid: about 400 catalogue reads, one in
-- four never arrives, one in eight is known to the client with no stats
-- (GetItemStats nil or empty, worn trinkets included), every read is slow,
-- and the equipment step of the preload runs out of time mid-pass.
local function ownerData()
    local ids = {}
    for id in pairs(cold.cached) do
        -- Equipment only: the recipe items keep loading normally.
        if not cold.stats.recipes.recipes[id] then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    local lost, blank = {}, { [900014] = "nil", [900015] = "empty" }
    for index, id in ipairs(ids) do
        if id < 900000 then
            if index % 4 == 0 then
                lost[id] = true
            elseif index % 8 == 1 then
                blank[id] = "nil"
            elseif index % 8 == 5 then
                blank[id] = "empty"
            end
        end
    end
    local session = login(nil, { lost = lost, blankStats = blank, readCost = 8, noRecipes = true })
    -- The client of the report took longer than the step allows.
    session.runtime.Preload.definitions[5].timeout = 1
    return session, #ids
end

local function listShown(view)
    return view ~= nil
        and view.screen == "personal"
        and view.initial == nil
        and (view.personalProjection ~= nil or view.snapshotPages ~= nil)
end

local function openPersonal(session)
    local ui = session.ui()
    ui:show()
    ui:navigate("upgrades")
    -- The checks read the rows of the full list; the worn pieces draw the
    -- same projection.
    if ui.upgrades and ui.upgrades.board then
        ui.upgrades:showLists()
    end
    session.client.settle()
    return ui.upgrades
end

-- Watches the page for `seconds`: loading after the first list counts as a
-- cycle; returns the cycles and the seconds of the last pass start.
local function watch(session, view, seconds)
    local cycles, shown, lastPass, passes = 0, listShown(view), session.clock(), nil
    for _ = 1, math.floor(seconds * 10 + 0.5) do
        session.frame()
        local now = listShown(view)
        if shown and not now then
            cycles = cycles + 1
        end
        shown = shown or now
        local scan = view.inventory
        if scan and scan.passes ~= passes then
            passes, lastPass = scan.passes, session.clock()
        end
    end
    return cycles, lastPass
end

do
    -- 6a. Opened right after the timed-out preload. The scan goes on during the
    -- later steps: they end early, so that it is still at work then.
    local session, count = ownerData()
    for index = 6, #session.runtime.Preload.definitions do
        session.runtime.Preload.definitions[index].timeout = 2
    end
    until_(session, preloadOver(session), Preload.cap + 10)
    local preload = session.core.preload
    local handed = session.core.upgrades.preloadScan
    local partial = preload.steps[5].state == "partial"
    local unfinished = handed ~= nil and (handed.worker ~= nil or handed.rows == nil)
    local view = openPersonal(session)
    local adopted = view and view.inventory == handed
    local firstList = until_(session, function()
        return listShown(view)
    end, 30)
    local cycles, lastPass = watch(session, view, 60)
    local settled = session.clock() - lastPass
    local lines = {}
    view:appendPersonalDiagnostic(lines)
    local scanLine
    for _, line in ipairs(lines) do
        scanLine = line:match("^scan |") and line or scanLine
    end
    report[#report + 1] = ("owner data, open after a timed-out preload: %d reads, %s, first list %.1fs, %d loading cycles, quiet %.0fs, pending %s"):format(
        count,
        states(preload),
        firstList,
        cycles,
        settled,
        tostring(view.pending)
    )
    report[#report + 1] = "  " .. tostring(scanLine)
    check(partial, "the equipment step did not time out on the owner's data")
    check(unfinished, "the timed-out preload left no unfinished scan")
    check(adopted, "the page did not take the timed-out scan over")
    check(firstList <= 3, ("the first list took %.1fs after a timed-out preload"):format(firstList))
    check(cycles == 0, "the page went back to loading after its first list")
    check(settled >= 20 and view.pending == 0, "the scan never settled with items that never arrive")
    check(scanLine and scanLine:find("phase=", 1, true), "Diagnostica has no scan phase line")
end

do
    -- 6b. The timed-out scan goes on in the background; the window opens later.
    local session = ownerData()
    until_(session, preloadOver(session), Preload.cap + 10)
    local handed = session.core.upgrades.preloadScan
    local generation = handed and handed.diagnosticGeneration
    session.run(30)
    local continued = handed ~= nil and handed.rows ~= nil
    local view = openPersonal(session)
    local firstList = until_(session, function()
        return listShown(view)
    end, 30)
    local resumed = view.inventory ~= nil
        and generation ~= nil
        and (view.inventory.diagnosticGeneration or 0) >= generation
    report[#report + 1] = ("owner data, open 30s after a timed-out preload: background pass %s, first list %.1fs"):format(
        continued and "done" or "not done",
        firstList
    )
    check(continued, "the timed-out scan did not go on in the background")
    check(
        firstList <= 0.5,
        ("the list was not there at once after the background pass (%.1fs)"):format(firstList)
    )
    check(resumed, "the page restarted the scan from zero instead of resuming it")
end

do
    -- 6c. Nothing handed over (the scan starts with the page): a first list
    -- within seconds all the same.
    local session = ownerData()
    until_(session, preloadOver(session), Preload.cap + 10)
    session.core.upgrades:takePreloadScan()
    local view = openPersonal(session)
    local fresh = view.inventory == nil or view.inventory.fromPreload == nil
    local firstList = until_(session, function()
        return listShown(view)
    end, 30)
    -- New gear and a loot while the first pass still runs (an oil, an
    -- auction house visit): the pass starts again, the list stays.
    local running = view.inventory and view.inventory.worker ~= nil and view.inventory.rows == nil
    session.core.upgrades:dirty(true)
    session.core.upgrades:bagChanged()
    local cycles = watch(session, view, 20)
    report[#report + 1] = ("owner data, scan started by the page: first list %.1fs, gear change mid-pass, %d loading cycles"):format(
        firstList,
        cycles
    )
    check(running, "the first pass was over before the gear change")
    check(fresh, "the page did not start its own scan")
    check(firstList <= 3, ("the first list of a fresh scan took %.1fs"):format(firstList))
    check(cycles == 0, "a fresh scan went back to loading after its first list")
end

do
    -- 7. The docked detail stays put while the passes run (3.2.3). A fresh
    -- scan started by the page on the owner's data: the player picks a row of
    -- the provisional list, then the list fills, the pass publishes and later
    -- passes (arrivals, retries) run with the list on screen.
    local session = ownerData()
    until_(session, preloadOver(session), Preload.cap + 10)
    session.core.upgrades:takePreloadScan()
    local view = openPersonal(session)
    -- Each provisional refresh that would change nothing compares the list
    -- signatures (two calls) and keeps the list.
    local checks = 0
    if view.listSignature then
        local signature = view.listSignature
        view.listSignature = function(...)
            checks = checks + 1
            return signature(...)
        end
    end
    -- What the list shows (any page), read without counting as a check.
    local function listText()
        if view.listSignature and view.personalProjection then
            local counted = checks
            local text = view:listSignature(view.personalProjection)
            checks = counted
            return text
        end
        local parts = {}
        for _, row in ipairs(view.rows) do
            parts[#parts + 1] = row.control:IsShown()
                    and (row.title:GetText() or "") .. (row.gain:GetText() or "")
                or "-"
        end
        return table.concat(parts, "|")
    end
    -- List rebuilds from the open on: those from one provisional list to the
    -- next, and those of them that changed nothing on screen.
    local projection, text, wasProvisional = view.personalProjection, listText(), view.provisional
    local rebuilds, provisionalRebuilds, idleRebuilds = 0, 0, 0
    local function frame()
        session.frame()
        if view.personalProjection ~= projection then
            rebuilds = rebuilds + 1
            local now = listText()
            if wasProvisional and view.provisional then
                provisionalRebuilds = provisionalRebuilds + 1
                if now == text then
                    idleRebuilds = idleRebuilds + 1
                end
            end
            projection, text = view.personalProjection, now
        end
        wasProvisional = view.provisional
    end
    local function firstRow()
        for index, entry in ipairs(view.visible or {}) do
            local result = entry and not entry.section and (entry.comparisonResult or entry.comparison)
            if result and result.contractVersion == 1 and type(result.item) == "table" then
                return index, result
            end
        end
    end
    for _ = 1, 300 do
        if view.provisional and firstRow() then
            break
        end
        frame()
    end
    local index, picked = firstRow()
    local provisionalPick = index ~= nil and view.provisional ~= nil and view.inventory.worker ~= nil
    if index then
        view.rows[index].control:Click()
        session.client.settle()
    end
    local detail
    local function same(result)
        return type(result) == "table"
            and type(result.item) == "table"
            and result.slot == picked.slot
            and result.item.id == picked.item.id
            and (result.item.identity or result.item.link) == (picked.item.identity or picked.item.link)
    end
    -- The picked item in the list on screen (any page), if listed.
    local function listed()
        local pages = view.snapshotPages
            or view.personalProjection and view:personalPilotPages(view.personalProjection)
            or {}
        for _, page in ipairs(pages) do
            for _, row in ipairs(page) do
                local result = not row.section and (row.comparisonResult or row.comparison)
                if result and same(result) then
                    return row
                end
            end
        end
    end
    -- What the detail would show for the listed item (the panel's own
    -- signature): a draw is due only when it changes.
    local function shown(row)
        if detail and detail.signature and detail.callbacks and row then
            return detail:signature(row, view.personalProjection, detail.callbacks)
        end
    end
    local hides, draws, changes, lost, pageMoves, scrollMoves = 0, 0, 0, 0, 0, 0
    local page, scroll, signature, drawnAt
    -- Follows the panel from the first time it shows (the pick, or the
    -- automatic choice of the first item once the pass has published).
    local function follow()
        detail = view.itemDetail
        if not detail or not detail.pane:IsShown() or detail.followed then
            return
        end
        detail.followed = true
        local hide = detail.pane.Hide
        detail.pane.Hide = function(...)
            hides = hides + 1
            return hide(...)
        end
        local open = detail.open
        detail.open = function(...)
            -- Two changes in one frame are one for who looks.
            draws, drawnAt = draws + (drawnAt == session.clock() and 0 or 1), session.clock()
            return open(...)
        end
        detail.scroll:SetVerticalScroll(math.min(detail.scroll:GetVerticalScrollRange() or 0, 20))
        scroll = detail.scroll:GetVerticalScroll()
    end
    follow()
    local opened = detail ~= nil and detail.pane:IsShown() and same(detail.result)
    page, signature = view.page, shown(listed())
    local passes, laterPass = view.inventory and view.inventory.passes, false
    for tick = 1, 600 do
        local scan = view.inventory
        if tick >= 200 and not laterPass and scan and scan.rows and not scan.worker then
            -- The reads happened to need no further pass: an item the list
            -- waited on arrives now.
            local service = session.core.upgrades
            scan.rows.pending = true
            service.personalArrivals = (service.personalArrivals or 0) + 1
            service.lastPersonalArrivalAt = session.clock() - 1
        end
        frame()
        follow()
        local row = listed()
        if detail and detail.followed and not detail.pane:IsShown() then
            hides = hides + 1
        end
        if row and not (detail and detail.pane:IsShown() and same(detail.result)) then
            lost = lost + 1
        end
        local now = shown(row)
        if now and now ~= signature then
            changes, signature = changes + 1, now
        end
        if view.page ~= page then
            pageMoves, page = pageMoves + 1, view.page
        end
        if detail and detail.followed and detail.scroll:GetVerticalScroll() ~= scroll then
            scrollMoves, scroll = scrollMoves + 1, detail.scroll:GetVerticalScroll()
        end
        if view.inventory and view.inventory.passes ~= passes then
            laterPass, passes = true, view.inventory.passes
        end
    end
    local skipped = math.floor(checks / 2) - provisionalRebuilds
    report[#report + 1] = ("docked detail while passes run: picked on a provisional list %s, hidden %d, drawn %d for %d changes, selection lost %d frames, page moves %d, scroll moves %d, list rebuilds %d (provisional %d, no change %d, skipped %d), later passes %s"):format(
        tostring(provisionalPick),
        hides,
        draws,
        changes,
        lost,
        pageMoves,
        scrollMoves,
        rebuilds,
        provisionalRebuilds,
        idleRebuilds,
        skipped,
        tostring(laterPass)
    )
    check(provisionalPick, "no row to pick while the first pass ran")
    check(opened, "picking a row of the provisional list opened no detail")
    check(hides == 0, ("the docked detail was hidden %d times while the passes ran"):format(hides))
    check(lost == 0, ("the selection was lost for %d frames while the item was listed"):format(lost))
    check(
        draws <= changes,
        ("the detail was drawn %d times for %d changes of its item"):format(draws, changes)
    )
    check(pageMoves == 0 and scrollMoves == 0, "the page or the detail scrolled while the list filled")
    check(idleRebuilds == 0, ("%d provisional list rebuilds changed nothing on screen"):format(idleRebuilds))
    check(skipped >= 1, "no provisional refresh without a change was skipped")
    check(rebuilds <= 30, ("the list was made again %d times in about a minute"):format(rebuilds))
    check(laterPass, "no later pass ran with the detail open")
end

-- 8. Reputation items at login (3.2.4) -----------------------------------------------------------

-- Reputation rewards that improve the druid: the preload compares them, so
-- the Home reputation items and the Ricompense "Per me" names are there the
-- moment the window opens; level, gear and standing changes update them in
-- place, in the background.
local function homeReputations(ui)
    local count = 0
    local home = ui.dashboard or {}
    for _, list in ipairs({ home.followed or {}, home.discovered or {} }) do
        for _, card in ipairs(list) do
            if card.data and card.data.page == "reputations" and card:IsShown() then
                count = count + 1
            end
        end
    end
    return count
end

local function openHome(session)
    local ui = session.ui()
    ui:show()
    ui:navigate("overview")
    ui.dashboard:refresh(true)
    session.client.settle()
    return ui
end

-- Ricompense "Per me" of every reputation: rows shown and rows still loading.
local function rewardNames(session, ui)
    local L = session.runtime.L
    ui:navigate("reputations")
    session.client.settle()
    local view = ui.reputations
    local shown, loading = 0, 0
    for _, status in ipairs(view.rows or {}) do
        view:select(status.faction.id)
        view:show("rewards")
        session.client.settle()
        local page = view.rewardsPage
        check(page.mine, "the Ricompense chapter did not start on Per me")
        for _, row in ipairs(page.rows) do
            if row:IsShown() then
                shown = shown + 1
                loading = loading + (row.name:GetText() == L.reputationItemLoading and 1 or 0)
            end
        end
    end
    return shown, loading
end

local reputationDB
do
    local session = login(nil, { reputationUpgrades = true })
    local preloadTime = until_(session, preloadOver(session), Preload.cap + 10)
    local preload = session.core.preload
    local step = preload.steps[#preload.steps]
    local gains = session.core.reputationGains
    local found = 0
    for _ in pairs(gains:current() or {}) do
        found = found + 1
    end
    local ui = openHome(session)
    local atOpen = homeReputations(ui)
    local wait = until_(session, function()
        return homeReputations(ui) > 0
    end, 20)
    local shown, loading = rewardNames(session, ui)
    report[#report + 1] = ("reputation items, cold login: preload %.1fs, step %s after %.1fs, %d improving rewards, Home items at open %d (wait %.1fs), Ricompense Per me %d rows, %d loading"):format(
        preloadTime,
        step.state,
        step.finishedAt or -1,
        found,
        atOpen,
        wait,
        shown,
        loading
    )
    check(step.definition.key == "reputations", "the preload has no reputations step")
    check(step.state == "done", "the reputations step did not complete: " .. step.state)
    check(found > 0, "the preload found no reputation reward that improves the character")
    check(atOpen > 0, "the Home reputation items were not there when Home opened")
    check(shown > 0 and loading == 0, ("Ricompense Per me waited for %d item names"):format(loading))

    -- Reads still arriving are saved too, as in section 1.
    session.run(5)
    session.fire("PLAYER_LOGOUT")
    reputationDB = session.env.ViperiumDB
end

do
    -- Warm login: the saved reads make the step a local pass.
    local session = login(reputationDB, { reputationUpgrades = true })
    local preloadTime = until_(session, preloadOver(session), Preload.cap + 10)
    local preload = session.core.preload
    local step = preload.steps[#preload.steps]
    local preloadRequests = requests(session)
    local gains = session.core.reputationGains
    local ui = openHome(session)
    local atOpen = homeReputations(ui)
    local shown, loading = rewardNames(session, ui)
    report[#report + 1] = ("reputation items, warm login: preload %.1fs, step %s after %.1fs, %d client requests by the preload, Home items at open %d, Ricompense Per me %d rows, %d loading"):format(
        preloadTime,
        step.state,
        step.finishedAt or -1,
        preloadRequests,
        atOpen,
        shown,
        loading
    )
    check(step.state == "done", "the warm reputations step did not complete")
    check(preloadRequests <= 5, "the warm preload asked the client again: " .. preloadRequests)
    check(atOpen > 0, "the Home reputation items were not there after the warm preload")
    check(shown > 0 and loading == 0, "Ricompense Per me waited for item names after the warm preload")

    -- Changes after the preload: the rows stay on screen while the
    -- comparisons run again in the background.
    ui:navigate("overview")
    session.client.settle()
    local service = session.core.upgrades
    -- Comparisons made for the reputation items (the Per me scan of the
    -- equipment page has its own, not counted here).
    local measured, inside = 0, false
    local measureItem = service.measure
    service.measure = function(...)
        measured = measured + (inside and 1 or 0)
        return measureItem(...)
    end
    local stepGains = gains.step
    gains.step = function(...)
        inside = true
        local result, over = stepGains(...)
        inside = false
        return result, over
    end
    local function follow(seconds)
        local gaps, revision = 0, gains.revision
        local start = session.clock()
        local over
        for _ = 1, math.floor(seconds * 10 + 0.5) do
            session.frame()
            gaps = gaps + (homeReputations(ui) == 0 and 1 or 0)
            if not over and gains.revision ~= revision then
                over = session.clock() - start
            end
        end
        return gaps, over
    end
    -- A standing change compares nothing again.
    session.fire("UPDATE_FACTION")
    local factionGaps, factionPass = follow(3)
    local factionMeasures = measured
    -- New gear or a new build: a new pass, the old items stay meanwhile.
    service:dirty(true)
    local gearGaps, gearPass = follow(15)
    -- A level-up: a new pass for the new level.
    session.player.level = 50
    session.fire("PLAYER_LEVEL_UP", 50)
    local levelGaps, levelPass = follow(15)
    report[#report + 1] = ("reputation items after login: standing change %d comparisons, gear change pass %.1fs, level-up pass %.1fs, frames without items %d/%d/%d"):format(
        factionMeasures,
        gearPass or -1,
        levelPass or -1,
        factionGaps,
        gearGaps,
        levelGaps
    )
    check(factionMeasures == 0 and factionPass == nil, "a standing change compared the rewards again")
    check(gearPass ~= nil, "a gear change did not compare the rewards again in the background")
    check(levelPass ~= nil and gains.level == 50, "a level-up did not compare the rewards again")
    check(
        factionGaps + gearGaps + levelGaps == 0,
        "the Home reputation items disappeared while the comparisons ran again"
    )
end

-- 8b. Reputazioni opens drawn --------------------------------------------------------------------

-- The page is made in slices while Home is open. It is never on screen while
-- the client is still laying it out, reading its names or loading its
-- pictures: the loading panel is there instead.
do
    local function session(options)
        local made = login(reputationDB, { reputationUpgrades = true })
        until_(made, preloadOver(made), Preload.cap + 10)
        -- Every reading of the clock costs time, so a slice ends early.
        local clock = 0
        made.env.debugprofilestop = function()
            clock = clock + 0.4
            return clock
        end
        made.pictures = options and options.pictures
        local texture = getmetatable(made.client.new("Texture")).__index
        texture.IsObjectLoaded = function()
            return made.pictures ~= false
        end
        local ui = made.ui()
        ui:show()
        return made, ui
    end
    local function state(view)
        return view.stage:GetAlpha(), view.loading.pane:IsVisible()
    end

    -- The buttons outside the window work before it was ever opened, and again
    -- once it is closed.
    for _, case in ipairs({ "groups", "competitions", "dungeonGuide" }) do
        local made = login(reputationDB, {})
        until_(made, preloadOver(made), Preload.cap + 10)
        local ui, runtime = made.ui(), made.runtime
        local function open()
            if case == "groups" then
                runtime.GroupHud.new(ui):open("missing")
            elseif case == "competitions" then
                runtime.RaceHud.open({ ui = ui, key = "missing" })
            else
                runtime.DungeonWalkHud.openGuide({ ui = ui, key = "sunkenTemple", plan = {} })
            end
        end
        check(ui.frame == nil, "the window was made at login")
        for _, moment in ipairs({ "never opened", "closed" }) do
            local fine, problem = pcall(open)
            check(fine, ("%s, window %s: %s"):format(case, moment, tostring(problem)))
            check(
                ui.page == case and ui[case] and ui[case].pane:IsVisible(),
                ("%s did not open with the window %s"):format(case, moment)
            )
            ui.frame:Hide()
            ui.page, ui[case] = "overview", nil
        end
    end

    -- Opened after a moment on Home: made already, shown without the panel.
    local ready, ui = session()
    local made = until_(ready, function()
        return ui.reputations and ui.reputations.built
    end, 20)
    local view = ui.reputations
    check(view and view.built, "Reputazioni was not made in the background")
    check(ui.activeView ~= view and not view.pane:IsShown(), "the page made in the background is on screen")
    ui:navigate("reputations")
    check(view.stage:GetAlpha() == 0, "the page is on screen before a second measure")
    local panel = false
    local opened = until_(ready, function()
        panel = panel or view.loading.pane:IsVisible()
        return view.steady
    end, 5)
    local alpha, loading = state(view)
    check(alpha == 1 and not loading, "Reputazioni did not open")
    check(opened <= 0.31, ("a page that was ready took %.1fs"):format(opened))

    -- Opened at once: the panel stays until the page is complete, and the
    -- suggestion that opened it is the one shown.
    local early, now = session()
    now:navigate("reputations", nil, 576)
    local page, half = now.reputations, 0
    local waited = until_(early, function()
        local seen, covered = state(page)
        half = half + ((seen > 0 and not page.steady or seen == 0 and covered and page.steady) and 1 or 0)
        panel = panel or covered
        return page.steady
    end, 20)
    check(page.steady and half == 0, "Reputazioni was on screen while it was being made")
    check(waited > 0.2 and panel, "Reputazioni showed no loading panel")
    check(page.selected == 576, "the reputation asked for while loading was lost")

    -- Pictures that never arrive hold it for a moment only.
    local slow, third = session({ pictures = false })
    third:navigate("reputations")
    local held = until_(slow, function()
        return third.reputations.steady
    end, 20)
    check(held >= 1.4 and held < 4, ("missing pictures held the page for %.1fs"):format(held))

    -- A size read too early is measured again before the page is shown.
    local odd, fourth = session()
    until_(odd, function()
        return fourth.reputations and fourth.reputations.built
    end, 20)
    local target = fourth.reputations
    local scroll = target.scroll
    local width, wrong = scroll.GetWidth, 2
    scroll.GetWidth = function(...)
        wrong = wrong - 1
        return wrong >= 0 and 40 or width(...)
    end
    fourth:navigate("reputations")
    until_(odd, function()
        return target.steady
    end, 5)
    scroll.GetWidth = nil
    check(
        target.content:GetWidth() == math.floor(scroll:GetWidth()),
        "Reputazioni was shown with a size read too early"
    )
    report[#report + 1] = ("Reputazioni: made %.1fs after the window opened, shown %.1fs after the click; opened at once %.1fs, without pictures %.1fs"):format(
        made,
        opened,
        waited,
        held
    )
end

-- 8c. The faces of the bosses ----------------------------------------------------------------------

-- A portrait needs three seconds to load. The addon spends them at login, a
-- portrait at a time, so Bottini and Guida open on faces and not on skulls.
do
    local function session(options)
        local made = login(reputationDB)
        local env = made.env
        made.drawn, made.most, made.combat = 0, 0, false
        env.SetPortraitTextureFromCreatureDisplayID = function(texture, display)
            texture.face = display
            made.drawn = made.drawn + 1
        end
        env.InCombatLockdown = function()
            return made.combat
        end
        made.combat = options and options.combat or false
        made.step = function()
            local before = made.drawn
            made.frame()
            made.most = math.max(made.most, made.drawn - before)
        end
        return made
    end
    -- Boss tokens on screen: faces and skulls.
    local function tokens(made)
        local faces, skulls = 0, 0
        for _, object in ipairs(made.client.visibleTree(made.ui().frame)) do
            -- The common enemies among the sources have no portrait at all.
            if object.stand and object.boss and object.display then
                if object.stand:IsShown() then
                    skulls = skulls + 1
                elseif object.texture and object.texture.face == object.display then
                    faces = faces + 1
                end
            end
        end
        return faces, skulls
    end
    local function open(made, key)
        local ui = made.ui()
        ui:navigate("activities", nil, { dungeonKey = key })
        made.client.settle()
    end

    local calm = session()
    local took = 0
    while calm.runtime.BossPortrait.prepared == nil or calm.runtime.BossPortrait.busy() do
        calm.step()
        took = took + 0.1
        if took > 150 then
            break
        end
    end
    check(took < 120, ("the portraits took %.0fs"):format(took))
    check(calm.most == 1, ("%d portraits were made in one frame"):format(calm.most))
    local ui = calm.ui()
    ui:show()
    calm.run(1)
    local prepared, shownFaces = calm.drawn, 0
    for _, key in ipairs({ "hyjalSummit", "maraudon", "blackrockDepths", "onyxiasLair" }) do
        open(calm, key)
        local faces, skulls = tokens(calm)
        shownFaces = shownFaces + faces
        check(faces > 0 and skulls == 0, ("%s opened on %d faces and %d skulls"):format(key, faces, skulls))
        calm.run(12)
    end
    -- Every boss of the open dungeon has its face in the title of its loot too.
    open(calm, "hyjalSummit")
    calm.run(12)
    ui:navigate("dungeonLoot", nil, { key = "hyjalSummit" })
    calm.client.settle()
    local loot = ui.dungeonLoot
    for _, group in ipairs(calm.runtime.DungeonCatalogue.lootGroups("hyjalSummit").groups) do
        if group.kind == "boss" then
            loot:chooseSource(group)
            calm.client.settle()
            check(select(2, tokens(calm)) == 0, "the title showed a skull for " .. group.name)
        end
    end
    -- Guida takes the faces the other pages gave back: no new ones.
    local before = calm.drawn
    ui:navigate("dungeonGuide", nil, { key = "hyjalSummit" })
    calm.client.settle()
    local faces, skulls = tokens(calm)
    check(faces > 0 and skulls == 0, ("Guida opened on %d faces and %d skulls"):format(faces, skulls))
    check(calm.drawn == before, "Guida made portraits the pages already had")

    -- Combat: nothing is made ahead until it is over.
    local fight = session({ combat = true })
    fight.runtime.BossPortrait.prepare(fight.core)
    fight.run(10)
    check(fight.drawn == 0, "portraits were made ahead in combat")
    fight.combat = false
    fight.run(10)
    check(fight.drawn > 20, "the portraits did not start again after combat")
    report[#report + 1] = ("boss portraits: %d in %.0fs, at most %d a frame, %d faces at once in four dungeons"):format(
        prepared,
        took,
        calm.most,
        shownFaces
    )
end

-- 9. Per me ready at login (3.3.1) --------------------------------------------------------------

-- The owner's data with every step of the preload: about 400 slow catalogue
-- reads, items that never arrive, the Leatherworking recipe world and the
-- reputation rewards. The Per me search ends inside the preload; opening the
-- page afterwards shows the final list, no reading caption and no new pass.
local function ownerFull()
    local ids = {}
    for id in pairs(cold.cached) do
        if not cold.stats.recipes.recipes[id] then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    local lost, blank = {}, { [900014] = "nil", [900015] = "empty" }
    for index, id in ipairs(ids) do
        if id < 900000 then
            if index % 4 == 0 then
                lost[id] = true
            elseif index % 8 == 1 then
                blank[id] = "nil"
            elseif index % 8 == 5 then
                blank[id] = "empty"
            end
        end
    end
    return login(nil, { lost = lost, blankStats = blank, readCost = 8, reputationUpgrades = true })
end

-- Follows the Per me scan frame by frame: every pass start (restart or
-- follow-up) and the moment the last one ended.
local function scanTrace(session)
    local trace = { starts = {}, lastEnd = nil }
    local seen, running = nil, false
    return trace,
        function()
            -- The core makes its services again when the roster first resets.
            local service = session.core.upgrades
            local scan = service.preloadScan or service.preloadAdoptedScan
            local ui = session.ui()
            local view = ui and ui.upgrades
            scan = view and view.inventory or scan
            if scan and scan ~= seen then
                seen = scan
                trace.starts[#trace.starts + 1] = { at = session.clock(), passes = scan.passes }
                if os.getenv("PMDEBUG") then
                    print("START", session.clock(), scan.passes)
                end
            end
            local now = scan ~= nil and scan.worker ~= nil
            if running and not now then
                trace.lastEnd = session.clock()
            end
            running = now
        end
end

-- The reading caption and the state of Per me, frame by frame: "reading"
-- when the page shows "Cerco le migliorie…" in any form (loading pane,
-- table caption) or has no list.
local function personalState(session, view)
    local L = session.runtime.L
    local tip = view.tip and view.tip:GetText() or ""
    local message = view.loading and view.loading.message
    return {
        reading = view.initial ~= nil
            or tip == L.upgradePersonalReading
            or message == L.upgradePersonalReading,
        tip = tip,
        listed = listShown(view),
    }
end

-- Folds every source group of the list, like the owner's screenshot.
local function foldGroups(session, view)
    view.grouping = "source"
    view.collapsed = view.collapsed or {}
    for _, page in ipairs(view.sourceProjection and view.sourceProjection.result or {}) do
        for _, entry in ipairs(page) do
            if entry.group then
                view.collapsed[entry.group.key] = true
            end
        end
    end
    view.sourceProjection = nil
    view:refreshList()
    session.client.settle()
end

local perMeDB
do
    -- 9a. Cold login on the owner's data.
    local session = ownerFull()
    local trace, step = scanTrace(session)
    local preload = session.core.preload
    local start = session.clock()
    for _ = 1, (Preload.cap + 30) * 10 do
        if preload.finished then
            break
        end
        session.frame()
        step()
    end
    local total = session.clock() - start
    local steps = preload.steps
    local equipment = steps[5].finishedAt and steps[5].finishedAt - (steps[4].finishedAt or 0) or -1
    local startsInPreload = #trace.starts
    -- The window opens on Per me right after the preload, its groups folded.
    local view = openPersonal(session)
    step()
    view:refreshList()
    foldGroups(session, view)
    local opened = personalState(session, view)
    local openPasses = #trace.starts
    -- A minute with the page open: whatever pass runs in the background
    -- never shows the reading caption.
    local readingFrames, frames = 0, 0
    for _ = 1, 600 do
        session.frame()
        step()
        frames = frames + 1
        readingFrames = readingFrames + (personalState(session, view).reading and 1 or 0)
    end
    local after, lastEnd = 0, trace.lastEnd
    for _, entry in ipairs(trace.starts) do
        after = after + (entry.at > start + total and 1 or 0)
    end
    -- An item the list waited on arrives: a follow-up pass over the list on
    -- screen, with the groups folded and unfolded.
    local service = session.core.upgrades
    local followUps, followReading = 0, 0
    for _, folded in ipairs({ true, false }) do
        if not folded then
            view.collapsed = {}
            view.sourceProjection = nil
            view:refreshList()
        end
        local scan = view.inventory
        scan.rows.pending = true
        service.personalArrivals = (service.personalArrivals or 0) + 1
        service.lastPersonalArrivalAt = session.clock() - 1
        local ran = false
        for _ = 1, 200 do
            session.frame()
            step()
            ran = ran or (view.inventory and view.inventory.worker ~= nil)
            followReading = followReading + (personalState(session, view).reading and 1 or 0)
            if ran and not view.inventory.worker then
                break
            end
        end
        followUps = followUps + (ran and 1 or 0)
    end
    session.run(30)
    report[#report + 1] = ("per me at login, cold: preload %.1fs (cap %ds; %s), equipment step %.1fs, passes in the preload %d, after it %d, last pass end %s from the preload end"):format(
        total,
        Preload.cap,
        states(preload),
        equipment,
        startsInPreload,
        after,
        lastEnd and ("%+.1fs"):format(lastEnd - (start + total)) or "none"
    )
    report[#report + 1] = ('  open: list %s, reading %s, caption "%s"; reading frames %d/%d with the page open, %d follow-up passes on screen with %d reading frames'):format(
        opened.listed and "shown" or "missing",
        tostring(opened.reading),
        opened.tip,
        readingFrames,
        frames,
        followUps,
        followReading
    )
    check(steps[5].state == "done", "the equipment step did not finish its search: " .. steps[5].state)
    check(preload.reason == nil, "the preload ended by its cap on the owner's data")
    check(opened.listed, "Per me opened without its list after the preload")
    check(not opened.reading, "Per me showed the reading caption after the preload: " .. opened.tip)
    check(openPasses == startsInPreload, "opening Per me started a new pass")
    check(lastEnd and lastEnd <= start + total, "the Per me search ended after the preload")
    check(readingFrames == 0, "a background pass showed the reading caption")
    check(followUps == 2, "the follow-up passes did not run")
    check(followReading == 0, "a follow-up pass over the list showed the reading caption")
    session.fire("PLAYER_LOGOUT")
    perMeDB = session.env.ViperiumDB
end

do
    -- 9b. Warm login: the list saved by the last session shows at once and
    -- is replaced in place.
    local savedList
    for _, row in pairs(perMeDB["local"].privateCharacters or {}) do
        savedList = row.upgradeSnapshot or savedList
    end
    local session = login(perMeDB)
    local ui = session.ui()
    session.run(0.3)
    ui:show()
    ui:navigate("upgrades")
    session.client.settle()
    if ui.loading.enter then
        ui.loading.enter:Click()
    end
    session.client.settle()
    local view = ui.upgrades
    local first = view and personalState(session, view)
    local fromSnapshot = view and view.snapshotPages ~= nil
    local reading, gaps = 0, 0
    until_(session, function()
        local state = personalState(session, view)
        reading = reading + (state.reading and 1 or 0)
        gaps = gaps + (state.listed and 0 or 1)
        return session.core.preload.finished ~= nil and view.personalProjection ~= nil
    end, Preload.cap + 10)
    session.run(2)
    local replaced = view.personalProjection ~= nil and view.snapshotPages == nil
    report[#report + 1] = ("per me at login, warm: saved list %s, shown at once %s (from the saved list %s), reading frames %d, frames without a list %d, replaced in place %s, %s"):format(
        savedList and "present" or "missing",
        tostring(first and first.listed),
        tostring(fromSnapshot),
        reading,
        gaps,
        tostring(replaced),
        states(session.core.preload)
    )
    check(savedList ~= nil, "the Per me list was not saved for the next login")
    check(first and first.listed and not first.reading, "the saved Per me list did not show at once")
    check(reading == 0 and gaps == 0, "Per me went back to reading before its new list")
    check(replaced, "the saved Per me list was not replaced by the new one")
end

local text = table.concat(report, "\n")
if measure then
    print(text)
    for _, message in ipairs(failures) do
        print("FAIL " .. message)
    end
elseif #failures > 0 then
    error("login_preload: " .. table.concat(failures, "; ") .. "\n" .. text, 0)
else
    print(text)
end
