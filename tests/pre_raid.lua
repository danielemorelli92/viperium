-- The pre-raid list of each build (PreRaidData) and how far a member is from it
-- (PreRaid), on pieces whose worth is one number.
local addon, World, equal, test = ...
local PreRaid, Data = addon.PreRaid, addon.PreRaidData

test("pre-raid: every build has a whole list of pieces with a known source", function()
    local known = {}
    for _, name in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs" }) do
        for _, row in ipairs(addon.WorldGear.list(name)) do
            known[row.id] = true
        end
    end
    for _, name in ipairs({ "Feet", "Finger", "Trinket", "Weapon", "OffHand", "Ranged" }) do
        for _, row in ipairs(addon.WorldGear.list(name)) do
            known[row.id] = true
        end
    end
    local Reader = addon.RewardEquipmentReader
    local lists = {}
    for build, list in pairs(Data.lists) do
        lists[build] = list
        lists[build .. " (raid)"] = assert(Data.raid[build], build)
        assert(addon.L.upgradeManualModelNames[build], build)
    end
    for build in pairs(Data.raid) do
        assert(Data.lists[build], build)
    end
    for build, list in pairs(lists) do
        equal(#list, #Data.slots)
        for _, id in ipairs(list) do
            local found = id == 0 or known[id] or Data.places[id] ~= nil
            for _, entry in ipairs(not found and addon.DungeonCatalogue.journal() or {}) do
                found = found or #Reader.dungeonSources(entry.key, id, "unknown") > 0
            end
            assert(found, build .. " has a piece without a source: " .. id)
        end
    end
    for _, roles in pairs(Data.roles) do
        for _, build in pairs(roles) do
            assert(Data.lists[build], build)
        end
    end
end)

test("pre-raid: every build the comparison knows has a list", function()
    for classID in pairs(Data.roles) do
        for _, row in ipairs(addon.Upgrade.manualProfiles({ classID = classID, level = 60 })) do
            if row.kind == "model" then
                local build = PreRaid.build(classID, row.id)
                -- Against players the list does not count.
                equal(build, not row.pvp and row.id or nil)
            end
        end
    end
    equal(PreRaid.build(1, nil, "TANK"), "warriorProtection")
    equal(PreRaid.build(1, nil, nil), nil)
end)

test("pre-raid: the armor of a list is looked for whenever the comparison accepts it", function()
    local world = World.new()
    local player = world:player("ListArmor", 1)
    player.level = 60
    local core = world:connect(player)
    world:step(4)
    local member = core.roster.members[core.character]
    local armor = {
        HeadSlot = "INVTYPE_HEAD",
        ShoulderSlot = "INVTYPE_SHOULDER",
        ChestSlot = "INVTYPE_CHEST",
        WristSlot = "INVTYPE_WRIST",
        HandsSlot = "INVTYPE_HAND",
        WaistSlot = "INVTYPE_WAIST",
        LegsSlot = "INVTYPE_LEGS",
        FeetSlot = "INVTYPE_FEET",
    }
    local free = {}
    for name in pairs(addon.WorldGearData.items) do
        for _, row in ipairs(addon.WorldGear.list(name)) do
            free[row.id] = row.sources:sub(1, 1) ~= "b" or nil
        end
    end
    local catalogue, reader = addon.DungeonCatalogue, addon.RewardEquipmentReader
    local itemFacts, slotItems, facts, piece = catalogue.itemFacts, catalogue.slotItems, nil, nil
    catalogue.itemFacts = function()
        return facts
    end
    catalogue.slotItems = function()
        return { { id = piece, dungeons = { "blackrockDepths" } } }
    end
    local function among(rows)
        for _, row in ipairs(rows) do
            if row.id == piece then
                return true
            end
        end
        return false
    end
    local lighter = 0
    local ok, problem = pcall(function()
        for classID in pairs(Data.roles) do
            member.classID = classID
            for _, profile in ipairs(addon.Upgrade.manualProfiles(member)) do
                local list = profile.kind == "model" and Data.lists[profile.id] or {}
                local context = addon.Upgrade.context(member, {}, nil, true, nil, profile.key)
                for index, id in ipairs(list) do
                    local slot, preferred = Data.slots[index], context.preferredArmor
                    local kinds = id ~= 0
                        and armor[slot]
                        and { preferred, preferred > 1 and preferred - 1 or nil }
                    for _, kind in ipairs(kinds or {}) do
                        local item = { armor = true, invType = armor[slot], subclass = kind }
                        local wanted = addon.Upgrade.recommendsArmor(item, context)
                        local where = profile.id .. " " .. id .. " " .. kind
                        piece, facts = id, { invType = armor[slot], class = 4, subclass = kind }
                        equal(among(reader.dungeonCandidates(core, slot, { context })), wanted, where)
                        if free[id] then
                            local loadout = { context = context, equipment = {} }
                            equal(among(addon.WorldGear.candidates(core, slot, loadout)), wanted, where)
                            lighter = lighter + (wanted and kind < preferred and 1 or 0)
                        end
                    end
                end
            end
        end
    end)
    catalogue.itemFacts, catalogue.slotItems = itemFacts, slotItems
    assert(ok, problem)
    assert(lighter > 20, lighter)
end)

local worth, types = {}, {}
local function item(id)
    return {
        id = id,
        identity = "i" .. id,
        name = "Piece " .. id,
        stats = { strength = worth[id] or 0 },
        invType = types[id],
        weapon = types[id] and true or nil,
    }
end

-- The comparison service, with the places a two-handed weapon takes.
local upgrades = {}
function upgrades.measure(_, input, loadout)
    local id, slot = tonumber(input), assert(loadout.onlySlot)
    if worth[id] == "loading" then
        return nil, "upgradeLoading"
    end
    local replace, before = { slot }, 0
    if types[id] == "INVTYPE_2HWEAPON" then
        replace = { "MainHandSlot", "SecondaryHandSlot" }
    end
    for _, place in ipairs(replace) do
        local worn = loadout.equipment[place]
        before = before + (worn and worn.stats.strength or 0)
    end
    return { slot = slot, item = item(id), replace = replace, delta = (worth[id] or 0) - before }
end

local function fit(worn, variant)
    local equipment = {}
    for _, slot in ipairs(Data.slots) do
        equipment[slot] = worn[slot] and item(worn[slot]) or false
    end
    return PreRaid.fit(upgrades, {
        equipment = equipment,
        context = {
            buildIdentity = { classID = 1 },
            variant = variant or "warriorFury",
            scale = "physical",
            weights = { strength = 1 },
            skills = {},
            talents = {},
        },
    }),
        equipment
end

local function reset()
    worth, types = {}, {}
end

test("pre-raid: the share counts only the places the list improves", function()
    reset()
    local head, neck = PreRaid.piece("warriorFury", "HeadSlot"), PreRaid.piece("warriorFury", "NeckSlot")
    worth[head], worth[neck], worth[1], worth[2], worth[3] = 40, 10, 20, 15, 45
    local result = assert(fit({ HeadSlot = 1, NeckSlot = 2, ChestSlot = 3 }))
    -- 80 worn, 20 more with the helm; the neck worn is better than the list.
    equal(result.percent, 80)
    equal(#result.gaps, 1)
    equal(result.gaps[1].slot, "HeadSlot")
    equal(result.gaps[1].worn, 1)
    equal(result.gaps[1].percent, 20)
    result = assert(fit({ HeadSlot = head, NeckSlot = neck }))
    equal(result.percent, 100)
    equal(#result.gaps, 0)
end)

test("pre-raid: a ring of the list keeps its place, the other takes the weak one", function()
    reset()
    local first = PreRaid.piece("warriorFury", "Finger0Slot")
    local second = PreRaid.piece("warriorFury", "Finger1Slot")
    worth[first], worth[second], worth[1], worth[2] = 10, 12, 4, 6
    local result = assert(fit({ Finger0Slot = second, Finger1Slot = 1 }))
    equal(#result.gaps, 1)
    equal(result.gaps[1].slot, "Finger1Slot")
    equal(result.gaps[1].id, first)
    equal(result.gaps[1].delta, 6)
    result = assert(fit({ Finger0Slot = 2, Finger1Slot = 1 }))
    equal(#result.gaps, 2)
    equal(result.gaps[1].delta + result.gaps[2].delta, 12)
end)

test("pre-raid: the weapons count together", function()
    reset()
    local main = PreRaid.piece("warriorFury", "MainHandSlot")
    local off = PreRaid.piece("warriorFury", "SecondaryHandSlot")
    types[main], types[off], types[1] = "INVTYPE_WEAPON", "INVTYPE_WEAPON", "INVTYPE_2HWEAPON"
    worth[main], worth[off], worth[1] = 20, 15, 30
    local result = assert(fit({ MainHandSlot = 1 }))
    equal(#result.gaps, 1)
    equal(result.gaps[1].delta, 5)
    equal(result.gaps[1].id, main)
    equal(result.gaps[1].second, off)
    -- The same pair in the other order is the pair of the list.
    equal(#assert(fit({ MainHandSlot = off, SecondaryHandSlot = main })).gaps, 0)
    -- A two-hander in place of a pair.
    local two = PreRaid.piece("warriorArms", "MainHandSlot")
    types[two], worth[two] = "INVTYPE_2HWEAPON", 50
    result = assert(fit({ MainHandSlot = main, SecondaryHandSlot = off }, "warriorArms"))
    equal(result.gaps[1].delta, 15)
end)

test("pre-raid: a piece the client is loading leaves the result open", function()
    reset()
    local head = PreRaid.piece("warriorFury", "HeadSlot")
    worth[head], worth[1] = "loading", 20
    local result, equipment = fit({ HeadSlot = 1 })
    equal(result.pending, true)
    -- The loadout of the caller stays as it was.
    equal(equipment.HeadSlot.id, 1)
end)

test("pre-raid: Equipaggiamento marks the piece and never drops it", function()
    local Choices, rows = addon.EquipmentChoices, {}
    for index = 1, 9 do
        rows[index] = { effort = "now", value = 100 - index, id = index, bis = index == 9 or nil }
    end
    local picked = Choices.pick(rows)
    equal(#picked, Choices.limit)
    equal(picked[1].id, 1)
    equal(picked[Choices.limit].id, 9)
end)

test("pre-raid: a weapon the member never trained still counts", function()
    local world = World.new()
    local player = world:player("Untrained", 1)
    player.classID, player.level = 1, 60
    local core = world:connect(player)
    world:step(4)
    core.roster.members[core.character].level = 60
    core.upgrades.resolve = function(_, id)
        return {
            id = tonumber(id),
            identity = id,
            link = "item:" .. id,
            weapon = true,
            skill = 160,
            invType = "INVTYPE_WEAPON",
            minLevel = 55,
            speed = 2,
            unique = false,
            itemLevel = 60,
            stats = { weaponDps = 50 },
        }
    end
    local loadout = {
        equipment = { MainHandSlot = false, SecondaryHandSlot = false },
        context = addon.Upgrade.manualContext(core.roster.members[core.character], "model:warriorFury", true),
        level = 60,
    }
    equal((core.upgrades:measure("1", loadout, true)), nil)
    loadout.onlySlot = "MainHandSlot"
    local result = assert(core.upgrades:measure("1", loadout, true))
    equal(result.slot, "MainHandSlot")
    assert(result.delta > 0)
end)

local function road(worn, places, fitted)
    local list, counts = addon.GearRoad.read("warriorFury", worn, function(id)
        return places[id]
    end, fitted)
    local bySlot = {}
    for _, stop in ipairs(list) do
        bySlot[stop.slot] = stop
    end
    return list, counts, bySlot
end

test("gear road: each place has its state, and a better piece counts as reached", function()
    local head, neck = PreRaid.piece("warriorFury", "HeadSlot"), PreRaid.raidPiece("warriorFury", "NeckSlot")
    local chest = PreRaid.piece("warriorFury", "ChestSlot")
    local list, counts, at = road(
        { HeadSlot = head, NeckSlot = neck, ChestSlot = 3 },
        { [head] = "worn", [neck] = "worn" },
        { beaten = { [chest] = true } }
    )
    equal(at.HeadSlot.state, "pre")
    equal(at.NeckSlot.state, "raid")
    equal(at.ChestSlot.state, "pre")
    equal(at.LegsSlot.state, "missing")
    equal(counts.raid + counts.pre + counts.missing, #list)
    -- A piece of the raids is a place done for the list before them too.
    local goals = addon.GearRoad.goals(list)
    equal(goals.pre.done, 3)
    equal(goals.raid.done, 1)
    -- The steps: only what is left is the next one.
    local steps = addon.GearRoad.steps(at.HeadSlot)
    equal(steps[1].owned, "worn")
    equal(steps[2].next, true)
    steps = addon.GearRoad.steps(at.ChestSlot)
    equal(#steps, 1)
    equal(steps[1].kind, "raid")
    equal(addon.GearRoad.steps(at.LegsSlot)[1].next, true)
end)

test("gear road: a ring worn in the other place keeps it", function()
    local first = PreRaid.piece("warriorFury", "Finger0Slot")
    local second = PreRaid.piece("warriorFury", "Finger1Slot")
    local _, _, at = road({ Finger0Slot = second, Finger1Slot = 1 }, { [second] = "worn" })
    equal(at.Finger0Slot.pre, second)
    equal(at.Finger1Slot.pre, first)
    equal(at.Finger0Slot.state, "pre")
    equal(at.Finger1Slot.state, "missing")
end)

test("gear road: every piece of the raids is found in its raid", function()
    local world = World.new()
    local player = world:player("Road", 1)
    player.classID, player.level = 1, 60
    local core = world:connect(player)
    world:step(4)
    local outside, wheres = {}, {}
    local function where(id)
        wheres[id] = wheres[id] or addon.GearRoad.where(core, id, true)
        return wheres[id]
    end
    for build in pairs(Data.raid) do
        local list = addon.GearRoad.read(build, {}, function() end)
        for _, stop in ipairs(list) do
            if stop.raid and stop.raid ~= stop.pre and not where(stop.raid).raid then
                outside[stop.raid] = true
            end
        end
        -- Nothing is owned: the goals are the whole list.
        local goals = addon.GearRoad.goals(list)
        assert(goals.pre.done == 0 and goals.raid.done == 0, build)
        assert(goals.pre.total >= 15 and goals.raid.total >= 15, build)
        assert(addon.GearRoad.first(list), build)
    end
    -- What no raid drops: quests, a recipe, reputations and pieces of the other list.
    for id in pairs(outside) do
        local way = where(id).way
        assert(way and way.kind ~= "world", id)
    end
end)
