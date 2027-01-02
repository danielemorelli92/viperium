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

test("equipment choices: a craft is of the guild only when somebody there makes it", function()
    local core, clock = connected(1), 100
    core.platform.api.GetTime = function()
        return clock
    end
    -- Whitesoul Helm: anybody can wear it, Blacksmithing makes it.
    local id = 12633
    local route = { kind = "recipe", data = addon.WorldGear.source(core, id, "c164") }
    equal(Choices.effort(core, id, "recipe", route.data), "short")
    local rows = {
        entry("HeadSlot", 40, vendor),
        entry("HeadSlot", 30, route, { id = id }),
        entry("HeadSlot", 20, nil, crafted("Zulrin")),
    }
    local head = Choices.build(core, rows, {}, {}).bySlot.HeadSlot
    -- The place of the guild is for the piece somebody really makes.
    equal(head.choices[2].place, L.equipmentMakes:format("Zulrin"))
    equal(head.choices[3].id, id)
    equal(head.choices[3].effort, "short")
    local maker = "Player-100-0000000A"
    core.roster.members[maker] = { guid = maker, target = "Zulrin", level = 60, classID = 1 }
    core.crafting:data(true).artisans[maker] = { { active = true } }
    local memberProfile = core.profiles.memberProfile
    core.profiles.memberProfile = function(self, guid)
        if guid == maker then
            return { recipes = { [164] = { values = { [16724] = {} } } } }
        end
        return memberProfile(self, guid)
    end
    clock = clock + 1
    equal(Choices.effort(core, id, "recipe", route.data), "guild")
    equal(Choices.build(core, rows, {}, {}).bySlot.HeadSlot.choices[2].id, id)
end)

test("equipment choices: no row left out of the pool would have been chosen", function()
    local core = connected(11)
    local raid
    for key, instance in pairs(addon.DungeonData.instances) do
        raid = raid or instance.raid and key
    end
    -- Mostly dungeons and raids, as in the slots with many rows.
    local routes = { vendor, quest, pvp, false }
    for index = 5, 20 do
        routes[index] = dungeon(index % 3 == 0 and "blackrockDepths" or raid)
    end
    local seed, kept, left = 1, 0, 0
    local function random(count)
        seed = (seed * 1103515245 + 12345) % 2147483648
        return math.floor(seed / 65536) % count + 1
    end
    for _ = 1, 60 do
        local all, taken, value = {}, {}, 400
        local wanted = Choices.sifter(core)
        for index = 1, 40 do
            local route = routes[random(#routes)]
            value = value - random(6)
            local row = entry("HeadSlot", value, route or nil, not route and crafted("Maker" .. index) or nil)
            all[index] = row
            if wanted(row.comparisonResult.item.id, row.pilotSources or {}, row.sourceChoices) then
                taken[#taken + 1] = row
            else
                left = left + 1
            end
        end
        assert(#taken >= Choices.pool)
        kept = math.max(kept, #taken)
        local function ids(rows)
            local list = {}
            for _, choice in ipairs(Choices.build(core, rows, {}, {}).bySlot.HeadSlot.choices) do
                list[#list + 1] = choice.id
            end
            return table.concat(list, " ")
        end
        equal(ids(taken), ids(all))
    end
    assert(left > 1000 and kept < 24, left .. " " .. kept)
end)

test("equipment choices: the reward of a quest is at hand only to hand it in", function()
    local core = connected(11)
    local ready = {}
    core.platform.api.C_QuestLog = {
        ReadyForTurnIn = function(id)
            return ready[id] == true
        end,
    }
    local function effort(id)
        return Choices.effort(core, 1, "quest", { questID = id })
    end
    -- Nothing comes before the first, three quests before the second (the
    -- aquatic form), ten before the third (three of them open Redemption).
    for id, before in pairs({ [3379] = 0, [31] = 3, [5944] = 10 }) do
        equal(select(2, addon.ItemSources.nextQuest(core.platform, id)), before)
        equal(effort(id), before > 3 and "long" or "short")
        ready[id] = true
        equal(effort(id), "now")
    end
end)

test("equipment choices: a merchant whose price nobody saw is not an errand", function()
    local core = connected(11)
    local id = 276274
    local code = assert(addon.WorldGearData.items.Feet:match("\n%s*" .. id .. ";[^\n]*;(v[%d@]+)"))
    local source = addon.WorldGear.source(core, id, code)
    local function price()
        for _, fact in ipairs(addon.ItemSources.describe(core, id, source).facts) do
            if fact[1] == L.howTo.price then
                return fact[2]
            end
        end
    end
    equal(Choices.effort(core, id, "vendor", source), "long")
    equal(price(), L.howToPriceUnseen)
    core.prices.reward = function(_, item)
        return item == id and 120000 or nil
    end
    local clock = 100
    core.platform.api.GetTime = function()
        return clock
    end
    equal(Choices.effort(core, id, "vendor", source), "now")
    equal(price(), core.prices:money(120000))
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
    -- A slot the scan had nothing to compare for is not called good.
    model = Choices.build(
        core,
        {},
        worn,
        { FeetSlot = Choices.nothingCompared, HeadSlot = "upgradePilotNoGain" }
    )
    equal(model.bySlot.FeetSlot.level, nil)
    equal(model.bySlot.HeadSlot.level, "fine")
    equal(model.fine, 3)
end)

test("equipment choices: what is already in the bags comes first and is counted apart", function()
    local core = connected(11)
    local function link(id)
        return "item:" .. id .. ":0"
    end
    -- A piece to put on, as OwnedGear says it.
    local function held(slot, id, gain, with)
        local item = { id = id, link = link(id), name = "Held " .. id, held = "bags" }
        local result = entry(slot, gain, nil, { id = id }).comparisonResult
        result.item = item
        return { slot = slot, item = item, result = result, with = with }
    end
    local better = entry("HeadSlot", 90, vendor)
    local bags = { kind = "bags", key = "bags", data = { key = "bags", kind = "bags", state = "ready" } }
    -- The scan has the same helm, and a second one of the bags.
    local same, second = entry("HeadSlot", 41, bags, { id = 501 }), entry("HeadSlot", 20, bags)
    local made = entry("HeadSlot", 70, nil, crafted("Zulrin"))
    local tome = { id = 505, name = "Tome" }
    local worn = { HeadSlot = { id = 1 }, NeckSlot = { id = 2 }, FeetSlot = { id = 504, link = link(504) } }
    local model = Choices.build(
        core,
        {
            better,
            same,
            second,
            made,
            entry("NeckSlot", 9, vendor),
            entry("FeetSlot", 30, bags, { id = 504 }),
        },
        worn,
        {},
        nil,
        nil,
        {
            held("HeadSlot", 501, 40),
            held("MainHandSlot", 503, 25, tome),
            -- Put on a moment ago, while its bag is not read again.
            held("FeetSlot", 504, 30),
        }
    )
    local head = model.bySlot.HeadSlot
    equal(#head.all, 4)
    equal(#head.choices, 4)
    -- What gains more to get stays after what costs nothing, the guild second.
    equal(head.choices[1], head.wear)
    equal(head.choices[1].id, 501)
    equal(head.choices[1].value, 40)
    equal(head.choices[2].effort, "guild")
    equal(head.choices[3].entry, better)
    equal(Choices.atHand(head.choices[1]), true)
    equal(Choices.atHand(head.choices[3]), false)
    equal(Choices.atHand(head.choices[4]), true)
    equal(head.choices[4].held, nil)
    -- What the character has says where it is, also when a merchant sells it.
    equal(head.choices[4].owned, "bags")
    equal(head.choices[3].owned, nil)
    local stored = entry("HeadSlot", 12, vendor)
    stored.pilotSources = { vendor, { kind = "bank", key = "bank", data = { key = "bank", kind = "bank" } } }
    local inBank = Choices.read(core, stored)
    equal(inBank.owned, "bank")
    equal(inBank.place, L.upgradePilotSourceKinds.bank)
    equal(Choices.atHand(inBank), false)
    -- Nor does it count among the pieces of a dungeon that drops it.
    local function stratholme(slot, owned)
        local row = entry(slot, 12, dungeon("stratholme"))
        row.pilotSources[2] = owned and { kind = owned, key = owned, data = { key = owned, kind = owned } }
            or nil
        return row
    end
    local places = { stratholme("HeadSlot"), stratholme("NeckSlot"), stratholme("BackSlot", "bank") }
    local dropped = Choices.build(core, places, {}, {})
    equal(#dropped.dungeons, 1)
    equal(#dropped.dungeons[1].items, 2)
    local mine = dropped.bySlot.BackSlot.all[1]
    equal(mine.owned, "bank")
    equal(mine.dungeon, nil)
    equal(mine.filters.dungeon, nil)
    equal(dropped.bySlot.HeadSlot.all[1].filters.dungeon, true)
    places[2] = stratholme("NeckSlot", "bags")
    equal(#Choices.build(core, places, {}, {}).dungeons, 0)
    equal(model.bySlot.MainHandSlot.wear.with, tome)
    -- Counted once: to put on now, or to improve.
    equal(model.ready, 2)
    equal(model.much, 0)
    equal(model.little, 1)
    -- The piece already on is not advised any more.
    equal(#model.bySlot.FeetSlot.all, 0)
    equal(model.bySlot.FeetSlot.wear, nil)
    equal(model.bySlot.FeetSlot.level, "fine")
    -- The first one keeps its place in a longer list, and with a best piece.
    local rows = {}
    for index = 1, 9 do
        rows[index] = entry("HeadSlot", 90 - index, vendor)
    end
    local last = rows[9].comparisonResult.item.id
    head =
        Choices.build(core, rows, {}, {}, { [last] = "pre" }, nil, { held("HeadSlot", 501, 3) }).bySlot.HeadSlot
    equal(#head.choices, Choices.limit)
    equal(head.choices[1].id, 501)
    equal(head.choices[Choices.limit].id, last)
end)

test("equipment choices: two copies of a piece are told apart by their enchant", function()
    local function piece(id, link)
        return { id = id, link = link }
    end
    local plain, enchanted = "item:7:0:0:0:0:0:0:0:58", "item:7:911:0:0:0:0:0:0:58"
    equal(Choices.same(piece(7, plain), piece(7, plain)), true)
    -- The level of who wrote the link says nothing of the piece.
    equal(Choices.same(piece(7, plain), piece(7, "item:7:0:0:0:0:0:0:0:60")), true)
    equal(Choices.same(piece(7, plain), piece(7, enchanted)), false)
    equal(Choices.same(piece(7), piece(7, enchanted)), true)
    equal(Choices.same(piece(7), piece(8)), false)
    equal(Choices.same(nil, piece(8)), false)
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
    -- The rings compared were all better, so neither place has a refusal: they answer
    -- for both all the same. Without any ring, neither is called good.
    local silent = { Finger0Slot = Choices.nothingCompared, Finger1Slot = Choices.nothingCompared }
    model = Choices.build(core, { first, second }, worn, silent, nil, worth)
    equal(model.bySlot.Finger0Slot.better, "Finger1Slot")
    model = Choices.build(core, {}, worn, silent, nil, worth)
    equal(model.fine, 0)
    equal(model.bySlot.Finger0Slot.silent, true)
    -- What was refused for the weaker one was compared with the stronger one too.
    silent.Finger1Slot = "upgradePilotNoGain"
    equal(Choices.build(core, {}, worn, silent, nil, worth).fine, 2)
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
                    -- The client knows no material yet: the data names them.
                    -- A quest may have a question mark in its name.
                    assert(not (step.meta or ""):find("%f[%S]%?"), step.meta)
                    assert(not (step.meta or ""):find(" 0%%"), step.meta)
                end
                equal(guide.steps[#guide.steps].title, L.itemStepWear)
                -- Also what only its maker can wear: he has to learn it.
                assert(#guide.steps > 1, row.id .. " " .. guide.way.kind)
                assert(L.equipmentEffort[guide.way.effort], row.id)
                assert(L.itemGuideKinds[guide.way.kind], guide.way.kind)
                checked = checked + 1
                assert(not guide.finished, row.id)
            end
        end
    end
    assert(checked > 1400, checked)
end)

test("item steps: what a reputation sells asks for its rank before the merchant", function()
    local core = connected(11)
    local reaction
    core.platform.api.C_Reputation = {
        GetFactionDataByID = function()
            return reaction and { name = "Warsong Outriders", reaction = reaction } or nil
        end,
    }
    -- Rune of Perfection, sold by Kelm Hargunth from Friendly.
    local id = 21565
    local function read()
        local guide = Steps.read(core, id)
        equal(#guide.ways, 1)
        equal(guide.way.kind, "reputation")
        return guide
    end
    local standing = addon.HomeAdvice.standingName
    local title = L.itemStepStanding:format(standing(5), "Warsong Outriders")
    for _, known in ipairs({ false, 4 }) do
        reaction = known or nil
        local guide = read()
        equal(guide.way.effort, "long")
        equal(guide.next.title, title)
        equal(guide.next.actions[1][1], "reputation")
        equal(guide.next.actions[1][2], 889)
    end
    reaction = 5
    local guide = read()
    equal(guide.way.effort, "now")
    assert(guide.next.title:find("Kelm Hargunth", 1, true), guide.next.title)
end)

test("item steps: no reward of a reputation is offered as open to everybody", function()
    local ranks = {}
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        for _, reward in ipairs(faction.rewards) do
            ranks[reward.item] = true
            for _, version in ipairs(reward.versions or {}) do
                ranks[version[2]] = true
            end
        end
    end
    local checked = 0
    for name in pairs(addon.WorldGearData.items) do
        for _, row in ipairs(addon.WorldGear.list(name)) do
            local sources = "," .. row.sources
            local faction = sources:match(",r(%d+):")
            if ranks[row.id] or faction then
                assert(faction, row.id)
                assert(not sources:find(",[vp]"), row.id .. sources)
                -- Its guide opens from the piece.
                assert(addon.ReputationGuide.faction(tonumber(faction)), faction)
                checked = checked + 1
            end
        end
    end
    assert(checked > 200, checked)
end)

test("item steps: the reward of a quest says the level of the piece too", function()
    local core = connected(1)
    local function levels(id)
        local found = {}
        for _, step in ipairs(Steps.read(core, id).steps) do
            found[#found + 1] = step.title:match("livello (%d+)")
        end
        return table.concat(found, " ")
    end
    -- Fordring's Seal: the quest from 52, the ring from 58. Shadowy Bracers:
    -- the quest comes after the level of the piece.
    -- Who has both reads one step; the others the second before wearing it.
    equal(levels(16058), "58")
    core.roster.members[core.character].level = 55
    equal(levels(16058), "52 58")
    core.roster.members[core.character].level = 58
    equal(levels(10461), "46")
end)

test("item steps: the crafts reviewed by hand have a guide like the others", function()
    local core = connected(1)
    local reader = addon.RewardEquipmentReader
    local profile = core.profiles:localProfile(core.character)
    for id, source in pairs({
        [7922] = reader.blacksmithSource(profile, core.platform),
        [8176] = reader.leatherworkingSource(profile, core.platform),
    }) do
        local ways = Choices.ways(core, {
            comparisonResult = { item = { id = id } },
            pilotSources = { { kind = source.kind, data = source } },
        })
        equal(ways[1].effort, "short")
        local steps = Steps.read(core, id, ways).steps
        equal(steps[#steps - 2].title, L.itemStepAsk:format(L.worldGearProfessions[source.number]))
        equal(steps[#steps - 1].title, L.itemStepOrAuction)
    end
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

test("equipment choices: a row kept while the scan reads again is not the piece just put on", function()
    local core = connected(1)
    local function enchanted(id)
        return "|cffffffff|Hitem:" .. id .. ":1891:0:0:0:0:0:0|h[Piece]|h|r"
    end
    local rows = { entry("HeadSlot", 20, vendor), entry("Finger1Slot", 15, vendor) }
    local head, ring = rows[1].comparisonResult.item.id, rows[2].comparisonResult.item.id
    local worn = {
        HeadSlot = { id = head, link = enchanted(head) },
        Finger0Slot = { id = ring, link = enchanted(ring) },
    }
    local model = Choices.build(core, rows, worn, {})
    equal(#model.bySlot.HeadSlot.all, 0)
    equal(#model.bySlot.Finger1Slot.all, 0)
    equal(#Choices.build(core, rows, {}, {}).bySlot.HeadSlot.all, 1)
end)

test("the same item: an enchant and a place do not change it, a suffix and a bonus do", function()
    local Upgrade = addon.Upgrade
    local function same(a, b)
        return Upgrade.sameItem({ id = 50, identity = a }, { id = 50, link = b })
    end
    equal(same("item:50:1891:0:0:0:0:0:77::::11", "item:50"), true)
    equal(same("item:50:0:0:0:0:0:584:77", "item:50:911:0:0:0:0:584:78"), true)
    equal(same("item:50:0:0:0:0:0:584:77", "item:50:0:0:0:0:0:585:77"), false)
    equal(same("item:50:::::::::::11:1:3524", "item:50:::::::::::12:1:3525"), false)
    equal(same("item:50:::::::::::11:2:1:2", "item:50:::::::::::12:2:2:1:9"), true)
    -- The catalogue reads the item without its suffix.
    equal(same("item:50:0:0:0:0:0:584:77", "item:50:0:0:0:0:0:0:0"), true)
    equal(Upgrade.sameItem({ id = 50 }, { id = 51 }), false)
    equal(Upgrade.isWorn({ id = 50 }, { HeadSlot = false, NeckSlot = { id = 50 } }), true)
end)
