-- Equipment outside the dungeons (WorldGear): which items each slot asks for.
local addon, World, equal, test = ...
local Gear = addon.WorldGear

local slotTypes = {
    HeadSlot = "INVTYPE_HEAD",
    ShoulderSlot = "INVTYPE_SHOULDER",
    ChestSlot = "INVTYPE_CHEST",
    WaistSlot = "INVTYPE_WAIST",
    FeetSlot = "INVTYPE_FEET",
    Finger1Slot = "INVTYPE_FINGER",
}

-- Runs `run(core, candidates)` for a character. The client reads every item
-- as wearable for the slot: `subclass` is the armor it says, or a function that
-- answers the facts of an item.
local function character(classID, level, weights, run)
    local world = World.new()
    local player = world:player("Gear" .. classID, 1)
    player.classID, player.level = classID, level
    local core = world:connect(player)
    world:step(4)
    local real = addon.DungeonCatalogue.itemFacts
    local slotNow, subclass
    addon.DungeonCatalogue.itemFacts = function(_, id)
        if type(subclass) == "function" then
            return subclass(id)
        end
        return { invType = slotTypes[slotNow], class = 4, subclass = subclass }
    end
    local loadout = { context = { weights = weights, skills = {} }, equipment = {} }
    local ok, err = pcall(run, core, function(slot, armor)
        slotNow, subclass = slot, armor
        return Gear.candidates(core, slot, loadout)
    end, loadout)
    addon.DungeonCatalogue.itemFacts = real
    assert(ok, err)
end

local cat = { strength = 1.22, agility = 1.38, attackPower = 0.5, stamina = 0.1, armor = 0.002 }
local caster = { intellect = 0.4, spellDamage = 1, healing = 0, stamina = 0.1 }

test("world gear: every slot a level 51 Druid left empty has candidates from known sources", function()
    character(11, 51, cat, function(_, candidates)
        for _, slot in ipairs({ "HeadSlot", "ShoulderSlot", "ChestSlot", "FeetSlot", "Finger1Slot" }) do
            local rows = candidates(slot, slot == "Finger1Slot" and 0 or 2)
            assert(#rows > 0, slot)
            local perKind = {}
            for _, row in ipairs(rows) do
                assert(#row.sources > 0)
                local seen = {}
                for _, source in ipairs(row.sources) do
                    assert(addon.L.upgradePilotSourceKinds[source.kind], source.kind)
                    if not seen[source.kind] then
                        seen[source.kind] = true
                        perKind[source.kind] = (perKind[source.kind] or 0) + 1
                    end
                end
            end
            assert(next(perKind))
        end
    end)
end)

test("world gear: each class finds pieces above its level range and below its level", function()
    local levels, asked = {}, 0
    for _, name in ipairs({ "Head", "Chest", "Feet" }) do
        for _, row in ipairs(Gear.list(name)) do
            levels[row.id] = row.needs
        end
    end
    for _, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local magic = classID == 5 or classID == 8 or classID == 9
        local armor = magic and 1 or (classID == 1 or classID == 2) and 3 or 2
        character(classID, 40, magic and caster or cat, function(_, candidates)
            for _, slot in ipairs({ "HeadSlot", "ChestSlot", "FeetSlot" }) do
                for _, row in ipairs(candidates(slot, armor)) do
                    asked = asked + 1
                    assert(levels[row.id] <= 40 and levels[row.id] >= 40 - Gear.levelsBelow)
                end
            end
        end)
    end
    assert(asked > 50, asked)
end)

test("world gear: a finished quest is no source, and worn gear hides weaker pieces", function()
    character(11, 51, cat, function(core, candidates, loadout)
        local before = candidates("HeadSlot", 2)
        local quests = 0
        for _, row in ipairs(before) do
            for _, source in ipairs(row.sources) do
                quests = quests + (source.kind == "quest" and 1 or 0)
            end
        end
        assert(quests > 0)
        core.platform.api.C_QuestLog = {
            IsQuestFlaggedCompleted = function()
                return true
            end,
        }
        for _, row in ipairs(candidates("HeadSlot", 2)) do
            for _, source in ipairs(row.sources) do
                assert(source.kind ~= "quest")
            end
        end
        loadout.equipment.HeadSlot = { stats = { agility = 500 } }
        equal(#candidates("HeadSlot", 2), 0)
    end)
end)

test("world gear: lighter armor is looked for by the rule of the comparison", function()
    character(11, 38, caster, function(_, candidates, loadout)
        loadout.context.preferredArmor = 2
        for scale, lighter in pairs({ HEALER = true, caster = true, TANK = false }) do
            loadout.context.scale = scale
            equal(#candidates("WaistSlot", 1) > 0, lighter, scale)
            assert(#candidates("WaistSlot", 2) > 0, scale)
        end
    end)
    -- Mail comes at 40: before, the comparison would refuse it.
    character(7, 38, caster, function(_, candidates, loadout)
        loadout.context.preferredArmor, loadout.context.scale = 2, "HEALER"
        equal(#candidates("WaistSlot", 3), 0)
        assert(#candidates("WaistSlot", 1) > 0)
    end)
end)

test("world gear: a worn gun is valued as a ranged weapon", function()
    local fury = { weaponDps = 8, rangedDps = 0.7, strength = 1, agility = 0.6, attackPower = 0.5 }
    character(1, 40, fury, function(_, candidates, loadout)
        loadout.equipment.RangedSlot = { stats = { weaponDps = 9 } }
        local gun = function()
            return { invType = "INVTYPE_RANGEDRIGHT", class = 2, subclass = 3 }
        end
        assert(#candidates("RangedSlot", gun) > 0)
        loadout.equipment.RangedSlot = { stats = { weaponDps = 900 } }
        equal(#candidates("RangedSlot", gun), 0)
    end)
end)

test("world gear: each hand keeps its own best weapons", function()
    -- The better half of the weapons needs both hands.
    local weights, heavy, rows = { weaponDps = 5, strength = 1, stamina = 1 }, {}, {}
    for index, row in ipairs(Gear.list("Weapon")) do
        rows[index] = row
    end
    table.sort(rows, function(a, b)
        return Gear.value(a, weights) > Gear.value(b, weights)
    end)
    for index, row in ipairs(rows) do
        heavy[row.id] = index <= #rows / 2
    end
    character(1, 60, weights, function(_, candidates)
        local kept = { [false] = {}, [true] = {} }
        for _, row in
            ipairs(candidates("MainHandSlot", function(id)
                return {
                    invType = heavy[id] and "INVTYPE_2HWEAPON" or "INVTYPE_WEAPON",
                    class = 2,
                    subclass = heavy[id] and 8 or 7,
                }
            end))
        do
            for _, source in ipairs(row.sources) do
                kept[heavy[row.id]][source.kind] = true
            end
        end
        for _, kind in ipairs({ "quest", "recipe", "world" }) do
            assert(kept[true][kind] and kept[false][kind], kind)
        end
    end)
end)

test("world gear: a quest closed to the level is not offered yet", function()
    local offered = 0
    for _, level in ipairs({ 30, 42, 52 }) do
        character(8, level, caster, function(_, candidates)
            for slot in pairs(slotTypes) do
                for _, row in ipairs(candidates(slot, 1)) do
                    for _, source in ipairs(row.sources) do
                        if source.kind == "quest" then
                            local quest = assert(addon.ItemSources.quest(source.questID))
                            assert(quest.level <= level, source.questID)
                            offered = offered + 1
                        end
                    end
                end
            end
        end)
    end
    assert(offered > 40, offered)
end)

test("world gear: the second build asks for its own pieces, shields included", function()
    local world = World.new()
    local player = world:player("GearTwo", 1)
    player.classID, player.level = 11, 50
    local core = world:connect(player)
    world:step(4)
    local service = core.upgrades
    local function build(weights, main)
        return {
            context = {
                weights = weights,
                scale = weights == cat and "feralCat" or "HEALER",
                preferredArmor = 2,
                buildStatus = "committed",
                skills = {},
            },
            equipment = { MainHandSlot = { invType = main, stats = {} } },
        }
    end
    local offhand = {}
    for _, row in ipairs(Gear.list("OffHand")) do
        offhand[row.id] = true
    end
    local real = addon.DungeonCatalogue.itemFacts
    addon.DungeonCatalogue.itemFacts = function(_, id)
        return { invType = offhand[id] and "INVTYPE_HOLDABLE" or "INVTYPE_HEAD", class = 4, subclass = 2 }
    end
    -- What a whole pass asks the client for.
    local function asked(second)
        local active, ids, hands = build(cat, "INVTYPE_2HWEAPON"), {}, 0
        active.second = second and { loadout = second, label = "Cura" }
        service.loadoutBoth = function()
            return active, active
        end
        service.resolve = function(_, id)
            hands = hands + (offhand[id] and not ids[id] and 1 or 0)
            ids[id] = true
            return nil, "upgradeInvalid"
        end
        local clock = core.platform:time()
        local scan = addon.UpgradeSuggestions.inventory(service, nil, clock, true)
        while scan.worker do
            clock = clock + 1
            scan = addon.UpgradeSuggestions.inventory(service, scan, clock, true)
        end
        equal(scan.itemObservation.phase, "done")
        return ids, hands
    end
    local healing = { healing = 1, intellect = 0.5, spirit = 0.5 }
    local ok, problem = pcall(function()
        local alone, hands = asked()
        equal(hands, 0)
        local both
        both, hands = asked(build(healing, "INVTYPE_WEAPON"))
        assert(hands > 0)
        local added = 0
        for _, row in ipairs(Gear.candidates(core, "HeadSlot", build(healing, "INVTYPE_WEAPON"))) do
            assert(both[row.id], row.id)
            added = added + (alone[row.id] and 0 or 1)
        end
        assert(added > 0)
        for id in pairs(alone) do
            assert(both[id], id)
        end
        -- Two hands in both builds: still nothing for the other one.
        local _, none = asked(build(healing, "INVTYPE_2HWEAPON"))
        equal(none, 0)
    end)
    addon.DungeonCatalogue.itemFacts = real
    assert(ok, problem)
end)

test("world gear: a character below level 15 has pieces to get alone in every common slot", function()
    local common = { "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Weapon", "Ranged" }
    for _, name in ipairs(common) do
        for _, level in ipairs({ 5, 10, 14 }) do
            local found = 0
            for _, row in ipairs(Gear.list(name)) do
                if row.needs <= level and row.sources:match("^[qvd]") then
                    found = found + 1
                end
            end
            assert(found >= 2, name .. " " .. level)
        end
    end
    -- The goods of the first merchants and the rewards of the first quests.
    character(1, 5, { strength = 1, armor = 0.02, stamina = 0.2 }, function(_, candidates)
        local kinds = {}
        for _, row in ipairs(candidates("FeetSlot", 3)) do
            for _, source in ipairs(row.sources) do
                kinds[source.kind] = true
            end
        end
        assert(kinds.vendor and kinds.quest)
    end)
end)

test("world gear: what Zephras Isle gives is for who is there", function()
    character(1, 10, { strength = 1, armor = 0.02, stamina = 0.2 }, function(core, candidates)
        local function island()
            local count = 0
            for _, slot in ipairs({ "ChestSlot", "WaistSlot", "FeetSlot" }) do
                for _, row in ipairs(candidates(slot, 3)) do
                    for _, source in ipairs(row.sources) do
                        count = count + (source.key:find("@16593", 1, true) and 1 or 0)
                        local _, quest = source.key:match("^(quest):(%d+)")
                        quest = tonumber(quest)
                        count = count + (quest and quest > 92000 and quest < 93000 and 1 or 0)
                    end
                end
            end
            return count
        end
        local maps = core.platform.api.C_Map or {}
        local before, real = core.platform.api.C_Map, maps.GetBestMapForUnit
        core.platform.api.C_Map, maps.GetBestMapForUnit = maps, function()
            return 1411
        end
        equal(island(), 0)
        maps.GetBestMapForUnit = function()
            return 2521
        end
        assert(island() > 0)
        maps.GetBestMapForUnit, core.platform.api.C_Map = real, before
    end)
end)

test("world gear: who just began finds the merchants and the quests of their own land", function()
    local cities = { [1411] = 1454, [1412] = 1456, [1420] = 1458 }
    local function read(core, candidates, map)
        local maps, before = core.platform.api.C_Map or {}, core.platform.api.C_Map
        local real = maps.GetBestMapForUnit
        core.platform.api.C_Map, maps.GetBestMapForUnit = maps, function()
            return map
        end
        local merchants, quests = {}, {}
        for _, slot in ipairs({ "ChestSlot", "LegsSlot", "FeetSlot" }) do
            for _, row in ipairs(candidates(slot, 3)) do
                for _, source in ipairs(row.sources) do
                    if source.kind == "vendor" then
                        merchants[row.id] = addon.ItemSources.creature(source.number).place.map
                    elseif source.kind == "quest" then
                        quests[source.questID] = true
                    end
                end
            end
        end
        maps.GetBestMapForUnit, core.platform.api.C_Map = real, before
        return merchants, quests
    end
    local weights = { strength = 1, armor = 0.02, stamina = 0.2 }
    character(1, 4, weights, function(core, candidates)
        for map, city in pairs(cities) do
            local merchants, quests = read(core, candidates, map)
            assert(next(merchants) and next(quests))
            for id, place in pairs(merchants) do
                assert(place == map or place == city, map .. " " .. id)
            end
            -- Night Web's Hollow is a quest of Deathknell.
            equal(quests[380] == true, map == 1420)
        end
    end)
    -- From level 10 on one travels; the merchant named is still the nearest.
    character(1, 12, weights, function(core, candidates)
        local near, quests = read(core, candidates, 1411)
        local far, all = read(core, candidates, 1420)
        for quest in pairs(all) do
            assert(quests[quest], quest)
        end
        local moved = 0
        for id, place in pairs(near) do
            moved = moved + (far[id] and far[id] ~= place and 1 or 0)
        end
        assert(moved > 0)
    end)
end)

test("world gear: a slot where the worn piece wins says that pieces exist", function()
    character(1, 10, { strength = 1, armor = 0.02, stamina = 0.2 }, function(_, candidates, loadout)
        loadout.equipment.FeetSlot = { stats = { strength = 500 } }
        local rows, beaten = candidates("FeetSlot", 3)
        equal(#rows, 0)
        equal(beaten, true)
        loadout.equipment.FeetSlot = nil
        rows, beaten = candidates("FeetSlot", 3)
        assert(#rows > 0)
        equal(beaten, false)
    end)
end)
