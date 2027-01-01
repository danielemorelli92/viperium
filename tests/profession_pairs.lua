local addon, _, equal, test = ...
local Pairs, Choice = addon.ProfessionPairs, addon.ProfessionChoice

local function skill(id, rank, maximum)
    return { id = id, name = "Fixture", rank = rank, maximum = maximum or 300 }
end

local function ids(skills)
    local result = {}
    for index, row in ipairs(skills) do
        result[index] = row.gathering and row.id .. "+" .. row.gathering.id or tostring(row.id)
    end
    return table.concat(result, ",")
end

local function joined(...)
    local skills = { ... }
    Pairs.join(skills, "Horde")
    return ids(skills)
end

test("Blacksmithing and Engineering join Mining, Alchemy joins Herbalism, in any order", function()
    equal(joined(skill(164, 80), skill(186, 40), skill(185, 10)), "164+186,185")
    equal(joined(skill(182, 40), skill(185, 10), skill(171, 80)), "185,171+182")
    -- A finished gathering profession still gathers for the other one.
    equal(joined(skill(164, 80), skill(186, 300)), "164+186")
    equal(joined(skill(186, 40), skill(202, 80)), "202+186")
    equal(Pairs.successor({ skill(202, 300), skill(186, 40) }, 202), 186)
end)

test("a pair stays apart when a half is missing, finished or unreadable", function()
    equal(joined(skill(164, 80), skill(182, 40)), "164,182")
    equal(joined(skill(202, 300), skill(186, 40)), "202,186")
    equal(joined(skill(164, 300), skill(186, 40)), "164,186")
    equal(joined({ id = 164 }, skill(186, 40)), "164,186")
    local alliance = { skill(164, 80), skill(186, 40) }
    Pairs.join(alliance, "Alliance")
    equal(ids(alliance), "164,186")
end)

test("joining leaves the saved professions alone and Mining goes on after Blacksmithing", function()
    local smith = skill(164, 80)
    local skills = { smith, skill(186, 40) }
    Pairs.join(skills, "Horde")
    equal(smith.gathering, nil)
    equal(Pairs.successor({ skill(164, 300), skill(186, 40) }, 164), 186)
    equal(Pairs.successor({ skill(164, 299), skill(186, 40) }, 164), nil)
    equal(Pairs.successor({ skill(164, 300), skill(186, 300) }, 164), nil)
end)

local function fixture(miner, prices)
    local core = {
        character = "Fixture",
        profiles = {
            localProfile = function()
                return { professions = { values = { { id = 164, rank = 80 }, miner } }, recipes = {} }
            end,
        },
    }
    local result = setmetatable({ core = core }, { __index = addon.AuctionPrices })
    function result.unit(_, item)
        return prices[item] and { price = prices[item], source = "auction" } or nil
    end
    return result
end

local function none()
    return 0
end

test("a miner digs and smelts the bars, also when they cost less at the auction", function()
    local prices = fixture({ id = 186, rank = 70 }, { [2841] = 1, [2770] = 500, [2771] = 500 })
    local function place(item)
        return (item == 2770 or item == 2771 or item == 2841) and {} or nil
    end
    local plan = Choice.plan(prices, 164, { { 2841, 6 } }, 10, none, place)
    equal(#plan.missing, 2)
    equal(plan.missing[1][1], 2770)
    equal(plan.missing[1][2], 30)
    equal(plan.missing[2][1], 2771)
    equal(plan.sources[2770], "gather")
    equal(plan.made[#plan.made].item, 2841)
    equal(plan.made[#plan.made].make.own, true)
end)

test("a material chosen from the auction is bought finished, whatever it costs", function()
    local miner = { id = 186, rank = 70, maximum = 75 }
    local prices = fixture(miner, { [2841] = 900, [2770] = 1, [2771] = 1 })
    local function place()
        return {}
    end
    local plan = Choice.plan(prices, 164, { { 2841, 6 }, { 2840, 1 } }, 10, none, place, function(item)
        return item == 2841
    end)
    equal(plan.missing[1][1], 2841)
    equal(plan.missing[1][2], 60)
    equal(plan.sources[2841], "auction")
    equal(plan.chosen[2841], true)
    -- The other material is still dug and smelted.
    equal(plan.missing[2][1], 2770)
    equal(plan.sources[2770], "gather")
    -- What was chosen from the auction asks for no higher Mining.
    plan = Choice.plan(prices, 164, { { 2841, 6 } }, 10, none, function() end, function()
        return true
    end)
    equal(Pairs.need({ id = 186, rank = 1 }, plan), nil)
end)

test("a low Mining names the rank that the missing bar asks for", function()
    local miner = { id = 186, rank = 40, maximum = 75 }
    local plan = Choice.plan(fixture(miner, {}), 164, { { 2841, 6 } }, 10, none, function() end)
    local need = Pairs.need(miner, plan)
    equal(need.rank, 65)
    equal(need.item, 2841)
    equal(need.missing, 60)
    equal(Pairs.need({ id = 186, rank = 65 }, plan), nil)
    equal(Pairs.need({ id = 182, rank = 1 }, plan), nil)
end)

test("an engineer digs the stones of the powders and smelts the bars of the parts", function()
    local prices = fixture({ id = 186, rank = 70 }, { [2836] = 1, [2841] = 1, [2770] = 500, [2771] = 500 })
    local function place(item)
        return (item == 2836 or item == 2770 or item == 2771) and {} or nil
    end
    local plan = Choice.plan(prices, 202, { { 2836, 1 } }, 16, none, place)
    equal(plan.sources[2836], "gather")
    plan = Choice.plan(prices, 202, { { 2841, 2 }, { 2880, 1 } }, 25, none, place)
    equal(plan.made[#plan.made].item, 2841)
    equal(plan.sources[2770], "gather")
    -- The stone of the next powder asks for a higher Mining.
    local need = Pairs.need(
        { id = 186, rank = 70 },
        Choice.plan(prices, 202, { { 2838, 1 } }, 10, none, function() end)
    )
    equal(need.item, 2838)
    equal(need.rank, 125)
end)

test("the parts of an engineer who digs are made, also when they cost less at the auction", function()
    local function makes(item, ...)
        local slots = {}
        for index, material in ipairs({ ... }) do
            slots[index] = { quantity = 1, options = { { id = material } } }
        end
        return { output = { item = item, minimum = 1, materials = slots } }
    end
    local recipes = { [202] = { values = { [3918] = makes(4357, 2835), [3922] = makes(4359, 2840) } } }
    local costs = { [4357] = 1, [4359] = 1, [2835] = 500, [2840] = 500, [2770] = 500 }
    local function place(item)
        return (item == 2835 or item == 2770) and {} or nil
    end
    local function plan(gatherer)
        local prices = fixture(gatherer, costs)
        local profile = prices.core.profiles.localProfile()
        profile.recipes = recipes
        prices.core.profiles.localProfile = function()
            return profile
        end
        return Choice.plan(prices, 202, { { 4359, 2 }, { 4357, 2 } }, 10, none, place)
    end
    local dug = plan({ id = 186, rank = 70 })
    equal(dug.sources[2835], "gather")
    equal(dug.sources[2770], "gather")
    equal(dug.sources[4357], nil)
    equal(dug.made[#dug.made].item, 4357)
    -- Without Mining the cheaper way stays, also after a plan of a miner.
    local alone = plan({ id = 197, rank = 70 })
    equal(alone.sources[4357], "auction")
    equal(alone.sources[4359], "auction")
end)
