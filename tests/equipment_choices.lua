-- The few choices of Equipaggiamento (EquipmentChoices) and the step guide of a
-- piece (ItemSteps), on the data the addon ships.
local addon, World, equal, test = ...
local Choices, Steps, L = addon.EquipmentChoices, addon.ItemSteps, addon.L

local function connected(classID)
    local world = World.new()
    local player = world:player("Choice" .. classID, 1)
    player.classID, player.level = classID, 58
    local core = world:connect(player)
    world:step(4)
    return core
end

local nextID = 970000
local function entry(slot, gain, route, options)
    nextID = nextID + 1
    options = options or {}
    local id = options.id or nextID
    return {
        comparisonResult = {
            contractVersion = 1,
            comparisonMetric = "score",
            item = { id = id, link = "item:" .. id .. ":0", name = "Piece " .. id },
            slot = slot,
            deltaRaw = gain,
            baseline = options.worn,
            value = options.worn and options.worn + gain,
            gainPercent = options.percent or gain / 10,
        },
        pilotSources = route and { route } or nil,
        sourceChoices = options.choices,
    }
end

local function dungeon(key)
    return {
        kind = "dungeon",
        key = "dungeon:" .. key,
        data = { dungeon = key, key = "dungeon:" .. key .. ":boss:1" },
    }
end

local vendor = { kind = "vendor", key = "vendor:1", data = { key = "vendor:1", name = "Vendor" } }
local quest = { kind = "quest", key = "quest:1", data = { key = "quest:1", state = "ready", name = "Quest" } }
local pvp = { kind = "pvp", key = "pvp:1", data = { key = "pvp:1", name = "Honor" } }

local function crafted(who)
    return {
        choices = { { route = { kind = "artisan", evidence = {} }, action = { offer = { member = who } } } },
    }
end

test("equipment choices: at most five, alone first and the guild always second", function()
    local core = connected(11)
    local rows = {
        { section = "Polsi" },
        entry("WristSlot", 30, nil, crafted("Zulrin")),
        entry("WristSlot", 20, dungeon("blackrockDepths")),
        entry("WristSlot", 21, pvp),
        entry("WristSlot", 19, vendor),
        entry("WristSlot", 12, quest),
        entry("WristSlot", 11, vendor),
        entry("WristSlot", 10, vendor),
        entry("WristSlot", -3, vendor),
    }
    local model = Choices.build(core, rows, {}, {})
    local wrist = model.bySlot.WristSlot
    equal(#wrist.all, 7)
    equal(#wrist.choices, Choices.limit)
    -- 19 at hand is worth more than 20 in a dungeon and 21 after weeks.
    equal(wrist.choices[1].value, 19)
    equal(wrist.choices[1].effort, "now")
    equal(wrist.choices[2].effort, "guild")
    equal(wrist.choices[2].place, L.equipmentMakes:format("Zulrin"))
    equal(wrist.choices[3].effort, "short")
    equal(wrist.choices[4].effort, "long")
    -- Without another way the guild comes first.
    model = Choices.build(core, { rows[2] }, {}, {})
    equal(model.bySlot.WristSlot.choices[1].effort, "guild")
end)

test("equipment choices: the worn pieces are counted by how much they gain", function()
    local core = connected(11)
    local worn = {
        HeadSlot = { id = 1 },
        NeckSlot = { id = 2 },
        BackSlot = { id = 3 },
        FeetSlot = { id = 4 },
    }
    local model = Choices.build(core, {
        entry("HeadSlot", 40, vendor, { percent = 4 }),
        entry("NeckSlot", 2, vendor, { percent = 0.2 }),
        entry("WristSlot", 2, vendor, { percent = 0.2 }),
    }, worn, { FeetSlot = "rewardComparisonIncomplete" })
    -- An empty slot is always worth a trip.
    equal(model.much, 2)
    equal(model.little, 1)
    equal(model.fine, 1)
    equal(model.bySlot.FeetSlot.level, nil)
    equal(#model.slots, #Choices.slots)
end)

test("equipment choices: the bar of a slot is the worn piece against the best choice", function()
    local core = connected(11)
    local worn =
        { HeadSlot = { id = 1 }, NeckSlot = { id = 2 }, BackSlot = { id = 3 }, FeetSlot = { id = 4 } }
    local model = Choices.build(core, {
        entry("HeadSlot", 60, vendor, { worn = 20 }),
        entry("HeadSlot", 20, vendor, { worn = 20 }),
        entry("NeckSlot", 5, vendor, { worn = 45 }),
        entry("WristSlot", 30, vendor, { worn = 0 }),
        entry("LegsSlot", 30, vendor, { worn = -10 }),
    }, worn, { FeetSlot = "rewardComparisonIncomplete" })
    local function quality(slot)
        return model.bySlot[slot].quality
    end
    equal(quality("HeadSlot"), 0.25)
    equal(quality("NeckSlot"), 0.9)
    equal(quality("WristSlot"), 0)
    equal(quality("LegsSlot"), 0)
    -- Nothing better: full. A comparison still missing: no bar.
    equal(quality("BackSlot"), 1)
    equal(quality("FeetSlot"), nil)
end)

test("equipment choices: a choice compared with an owned piece counts from the worn one", function()
    local core = connected(11)
    local held = entry("ChestSlot", 20, vendor, { worn = 20 })
    local found = entry("ChestSlot", 40, vendor, { worn = 40 })
    found.comparisonResult.equipped = { ChestSlot = { id = held.comparisonResult.item.id, held = "bank" } }
    local model = Choices.build(core, { held, found }, { ChestSlot = { id = 1 } }, {})
    -- Worn 20, in the bank 40, to get 80.
    equal(model.bySlot.ChestSlot.quality, 0.25)
end)

test("equipment choices: the stronger ring is judged by the second best choice", function()
    local core = connected(11)
    local worn = { Finger0Slot = { id = 1 }, Finger1Slot = { id = 2 } }
    local first = entry("Finger1Slot", 30, vendor, { worn = 10 })
    local second = entry("Finger1Slot", 15, vendor, { worn = 10 })
    local worth = { Finger0Slot = 20, Finger1Slot = 10 }
    local model = Choices.build(core, { first, second }, worn, {}, nil, worth)
    equal(model.bySlot.Finger0Slot.better, "Finger1Slot")
    equal(model.bySlot.Finger0Slot.quality, 0.8)
    -- One better ring takes the other place: this one is the best to keep.
    model = Choices.build(core, { first }, worn, {}, nil, worth)
    equal(model.bySlot.Finger0Slot.level, "fine")
    equal(model.bySlot.Finger0Slot.better, nil)
    equal(model.bySlot.Finger0Slot.keeps, "Finger1Slot")
end)

test("equipment choices: the owner's two healing trinkets, one with a value and one without", function()
    local core = connected(11)
    local context = addon.Upgrade.context(
        { classID = 11, level = 54 },
        { combat = { role = "HEALER" } },
        nil,
        false,
        "HEALER"
    )
    local function worth(...)
        local stats = {}
        for _, line in ipairs({ ... }) do
            local state, values = addon.ItemEffects.read(line, { trigger = "onEquip", level = 50 })
            assert(state ~= "unknown", line)
            for stat, value in pairs(values) do
                stats[stat] = (stats[stat] or 0) + value
            end
        end
        return addon.Upgrade.itemScore({ stats = stats }, "Trinket0Slot", context)
    end
    local jewel = worth(
        "Equip: Improves your chance to get a critical strike by 0.5%.",
        "Equip: Increases damage and healing done by magical spells and effects by up to 8. This effect is tripled in Forest and Grassland areas."
    )
    local seed = worth(
        "Equip: Chance to embed a seed into enemy humanoids, beasts, or dragonkin hit by your abilities or spells. If the creature is slain within 30 seconds of the seed being embedded, a Healing Blossom will grow from its corpse."
    )
    equal(jewel > 8 and seed == 0, true)
    local worn = { Trinket0Slot = { id = 1 }, Trinket1Slot = { id = 2 } }
    local model = Choices.build(core, {
        entry("Trinket1Slot", 33, vendor, { worn = seed }),
        entry("Trinket1Slot", 18, vendor, { worn = seed }),
    }, worn, {}, nil, { Trinket0Slot = jewel, Trinket1Slot = seed })
    equal(model.bySlot.Trinket0Slot.better, "Trinket1Slot")
    equal(model.bySlot.Trinket0Slot.quality, jewel / 18)
    equal(model.fine, 0)
end)

test("equipment choices: a dungeon counts one piece for each slot", function()
    local core = connected(11)
    local ring = entry("Finger0Slot", 9, dungeon("maraudon"))
    local model = Choices.build(core, {
        entry("HeadSlot", 9, dungeon("maraudon")),
        entry("HeadSlot", 12, dungeon("maraudon")),
        ring,
        entry("Finger1Slot", 9, dungeon("maraudon"), { id = ring.comparisonResult.item.id }),
        entry("NeckSlot", 50, dungeon("stratholme")),
        entry("LegsSlot", 5, dungeon("blackrockDepths")),
        entry("FeetSlot", 5, dungeon("blackrockDepths")),
        entry("BackSlot", 5, dungeon("blackrockDepths")),
    }, {}, {})
    -- One piece alone does not make a dungeon worth naming.
    equal(#model.dungeons, 2)
    equal(model.dungeons[1].key, "blackrockDepths")
    equal(#model.dungeons[1].items, 3)
    equal(#model.dungeons[2].items, 2)
    equal(model.dungeons[2].items[1].value, 12)
end)

test("item steps: every known piece has a way, with steps that end in wearing it", function()
    local core = connected(1)
    local checked = 0
    for name in pairs(addon.WorldGearData.items) do
        for index, row in ipairs(addon.WorldGear.list(name)) do
            -- One in three is enough for every kind of source.
            if index % 3 == 0 then
                local guide = Steps.read(core, row.id)
                for _, step in ipairs(guide.steps) do
                    assert(type(step.title) == "string" and step.title ~= "", row.id)
                    assert(not step.title:find("%%"), step.title)
                    assert(step.state == "done" or step.state == "todo", row.id)
                end
                equal(guide.steps[#guide.steps].title, L.itemStepWear)
                if guide.way then
                    assert(#guide.steps > 1, row.id .. " " .. guide.way.kind)
                    assert(L.equipmentEffort[guide.way.effort], row.id)
                    assert(L.itemGuideKinds[guide.way.kind], guide.way.kind)
                    checked = checked + 1
                end
                assert(not guide.finished, row.id)
            end
        end
    end
    assert(checked > 900, checked)
end)

test("item steps: a dungeon piece asks for the level, a group and its boss", function()
    local core = connected(11)
    local id = addon.DungeonCatalogue.equipment("blackrockDepths")[1]
    local source = addon.RewardEquipmentReader.dungeonSources("blackrockDepths", id, "unknown")[1]
    local way = { kind = "dungeon", data = source }
    local steps = Steps.build(core, id, way)
    equal(steps[1].title, L.itemStepLevel:format(52))
    equal(steps[1].state, "done")
    equal(steps[2].actions[1][1], "group")
    equal(steps[2].actions[1][2], "blackrockDepths")
    equal(#steps, 4)
    -- What is in the bags only has to be worn.
    core.platform.api.C_Item = core.platform.api.C_Item or {}
    core.platform.api.C_Item.GetItemCount = function()
        return 1
    end
    steps = Steps.build(core, id, way)
    equal(#steps, 2)
    equal(steps[1].state, "done")
    equal(steps[2].state, "todo")
end)

test("item steps: a followed piece is a guide of Panoramica", function()
    local core = connected(11)
    local guides = addon.Guides.of(core)
    local id = addon.DungeonCatalogue.equipment("blackrockDepths")[1]
    local key = addon.Guides.id("item", id)
    assert(guides:follow(key, true))
    local guide = guides:read(key)
    equal(guide.kind, "item")
    equal(guide.page, "upgrades")
    equal(guide.target.guide, id)
    assert(guide.total >= 3 and guide.done >= 1 and guide.next)
    equal(guides:read("item:x"), nil)
end)
