-- Equipment outside the dungeons (WorldGear): which items each slot asks for.
local addon, World, equal, test = ...
local Gear = addon.WorldGear

local slotTypes = {
    HeadSlot = "INVTYPE_HEAD",
    ShoulderSlot = "INVTYPE_SHOULDER",
    ChestSlot = "INVTYPE_CHEST",
    FeetSlot = "INVTYPE_FEET",
    Finger1Slot = "INVTYPE_FINGER",
}

-- Runs `run(core, candidates)` for a character. The client reads every item
-- as wearable for the slot: `subclass` is the armor it says.
local function character(classID, level, weights, run)
    local world = World.new()
    local player = world:player("Gear" .. classID, 1)
    player.classID, player.level = classID, level
    local core = world:connect(player)
    world:step(4)
    local real = addon.DungeonCatalogue.itemFacts
    local slotNow, subclass
    addon.DungeonCatalogue.itemFacts = function()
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
