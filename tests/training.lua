local addon, World, equal, test = ...

test("training keeps exact trainer prices and spell ranks private to the local character", function()
    local world = World.new()
    local player, guildmate = world:player("Mage", 1), world:player("Guildmate", 2)
    player.level = 18
    local core, other = world:connect(player), world:connect(guildmate)
    local api, private = core.platform.api, core.private
    local partial, rankTwo, trainerType = false, false, 0
    local money = 82047
    api.GetMoney = function()
        return money
    end
    api.UnitLevel = function()
        return player.level
    end
    api.Enum.SpellBookSpellBank, api.Enum.SpellBookItemType = { Player = 0 }, { Spell = 1 }
    api.C_SpellBook = {
        GetNumSpellBookSkillLines = function()
            return 1
        end,
        GetSpellBookSkillLineInfo = function()
            return { itemIndexOffset = 0, numSpellBookItems = rankTwo and 2 or 1 }
        end,
        GetSpellBookItemInfo = function(index, bank)
            equal(bank, 0)
            if not partial then
                return { spellID = index + 10, itemType = 1, name = "Fireball", subName = "Rank " .. index }
            end
        end,
    }
    api.Enum.TrainerType = { General = 0, Tradeskills = 2 }
    api.C_Trainer = {
        GetTrainerType = function()
            return trainerType
        end,
    }
    api.GetNumTrainerServices = function()
        return 6
    end
    local rows = {
        { "Fireball", "used", 15, 1, "Rank 1", 0 },
        { "Fireball", "available", 15, 6, "(Rank 2)", 1000 },
        { "Blink", "unavailable", 16, 20, "", 8800 },
        { "New Spell", "unavailable", 18, 12, "", 2400 },
        { "Free Spell", "available", 19, 10, "", 0 },
        { "Alchemy Recipe", "available", 20, 1, "", 200, true },
    }
    api.GetTrainerServiceInfo = function(index)
        return unpack(rows[index], 1, 5)
    end
    api.GetTrainerServiceCost = function(index)
        return rows[index][6], rows[index][7]
    end
    private:enter()
    private:trainer(true)
    world:step(1)
    private:tick()
    local progress = assert(private:progression(player.guid))
    equal(progress.money.value, 82047)
    equal(#progress.spells.value, 1)
    local training = addon.TrainingReader
    local missing, total, unpriced = training.missing(progress.trainer.value, progress.spells.value)
    equal(#missing, 3)
    equal(total, 1000)
    equal(unpriced, false)
    equal(missing[2].blocked, true)
    equal(other.private:progression(player.guid), nil)
    equal(private:progression(guildmate.guid), nil)
    local public = core.profiles:memberProfile(player.guid)
    equal(public and public.progression, nil)

    trainerType, money, rankTwo, partial = 2, 81047, true, true
    local stamp = progress.trainer.observedAt
    private:dirty("money")
    private:dirty("spells")
    private:dirty("trainer")
    world:step(1)
    private:tick()
    progress = private:progression(player.guid)
    equal(progress.money.value, 81047)
    equal(#progress.spells.value, 1)
    equal(progress.trainer.observedAt, stamp)
    partial = false
    private:dirty("spells")
    world:step(1)
    private:tick()
    progress = private:progression(player.guid)
    missing, total = training.missing(progress.trainer.value, progress.spells.value)
    equal(#missing, 2)
    equal(total, 0)
end)

test("the public training baseline uses spell IDs and the highest learned rank", function()
    local reader = addon.TrainingReader
    local candidates, total = reader.estimate(8, 18, { { id = 9999, base = 145 } })
    assert(total > 1800)
    local fireball
    for _, row in ipairs(candidates) do
        assert(row.minimum <= 18)
        if row.name == "Fireball" then
            assert(not fireball)
            fireball = row
        end
    end
    equal(fireball.spell, 3140)
    equal(fireball.cost, 1800)
    equal(fireball.rankNumber, 4)
    equal(reader.estimate(8, 18, nil), nil)
    for _, class in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local rows = assert(reader.estimate(class, 60, {}))
        assert(#rows >= 85)
    end
end)

test(
    "reputation is stored locally with faction thresholds and refreshed through collapsed headers",
    function()
        local world = World.new()
        local player = world:player("Trader", 1)
        local core = world:connect(player)
        local api, standing, collapsed = core.platform.api, 2000, false
        api.UnitFactionGroup = function()
            return "Horde"
        end
        local function row(id, name, rank, low, high, current)
            return {
                factionID = id,
                name = name,
                reaction = rank,
                currentReactionThreshold = low,
                nextReactionThreshold = high,
                currentStanding = current,
            }
        end
        api.C_Reputation = {
            GetNumFactions = function()
                return collapsed and 0 or 1
            end,
            GetFactionDataByIndex = function()
                return row(76, "Orgrimmar", 5, 3000, 9000, 3800)
            end,
            GetFactionDataByID = function(id)
                if id == 2587 then
                    local friendly = standing >= 3000
                    return row(
                        id,
                        "Durotar Supply and Logistics",
                        friendly and 5 or 4,
                        friendly and 3000 or 0,
                        friendly and 9000 or 3000,
                        standing
                    )
                end
            end,
        }
        local record = assert(core.private:record())
        core.private:observeProgression(record, "reputation", 100)
        local first = core.private:progression(player.guid).reputation.value
        equal(first[2587].standing, 2000)
        equal(first[2587].high, 3000)
        equal(first[76].standing, 3800)
        standing, collapsed = 3200, true
        core.private:observeProgression(record, "reputation", 200)
        local nextRead = core.private:progression(player.guid).reputation.value
        equal(nextRead[2587].low, 3000)
        equal(nextRead[2587].high, 9000)
        equal(nextRead[76].observedAt, 100)
        local profile = core.profiles:localProfile(player.guid)
        equal(profile and profile.reputation, nil)
    end
)

test("a profession trainer's prices are kept for the guided recipes only", function()
    local world = World.new()
    local core = world:connect(world:player("Tanner", 1))
    local api, private = core.platform.api, core.private
    local kind = 2
    api.Enum.TrainerType = { General = 0, Tradeskills = 2 }
    api.C_Trainer = {
        GetTrainerType = function()
            return kind
        end,
    }
    local rows = {
        { "Nightscape Pants", 4500 },
        { "Swift Boots", 900 },
        { "Kit pesante", 700 },
        { "Dark Leather Pants", 0 },
    }
    api.C_Spell = {
        GetSpellName = function(id)
            return id == 3780 and "Kit pesante" or nil
        end,
    }
    api.GetNumTrainerServices = function()
        return #rows
    end
    api.GetTrainerServiceInfo = function(index)
        return rows[index][1], "available"
    end
    api.GetTrainerServiceCost = function(index)
        return rows[index][2]
    end
    local function visit()
        private:trainer(true)
        world:step(1)
        private:tick()
        private:trainer(false)
    end
    private:enter()
    equal(private:recipeCost(10548), nil)
    kind = 0
    visit()
    equal(private:recipeCost(10548), nil)
    kind = 2
    visit()
    equal(private:recipeCost(10548), 4500)
    -- Matched by the client's own name; a free or unknown price stays unknown.
    equal(private:recipeCost(3780), 700)
    equal(private:recipeCost(7135), nil)
    -- The window's lines: the price only once seen.
    local view = setmetatable({ core = core, farmLearnTrainer = { npc = "Hahrana Ironhide", map = 1444 } }, {
        __index = addon.RewardRecipeMaterialsView,
    })
    local route = { recipe = { id = 10548, source = "trainer" }, preview = { map = 1444 } }
    local labels = addon.L.guidamiFacts
    local facts = view:recipeFacts(route)
    assert(facts:find(labels.trainer:format("Hahrana Ironhide"), 1, true), facts)
    assert(facts:find(labels.cost:format(core.prices:money(4500)), 1, true), facts)
    route.recipe.id = 7135
    assert(not view:recipeFacts(route):find("Costo", 1, true))
    view.farmLearnTrainer = nil
    route.recipe = { id = 19049, source = "vendor", pattern = 15725, npc = "Werg Thickblade" }
    facts = view:recipeFacts(route)
    assert(facts:find(labels.vendor:format("Werg Thickblade"), 1, true), facts)
end)
