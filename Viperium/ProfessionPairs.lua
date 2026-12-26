local _, addon = ...
-- A crafting profession and the one that gathers its materials, followed as a
-- single path when a character has both: Blacksmithing with Mining, Alchemy
-- with Herbalism. Leatherworking with Skinning has its own guided batch.
local Pairs = {}
addon.ProfessionPairs = Pairs

local ALCHEMY, BLACKSMITHING, HERBALISM, MINING = 171, 164, 182, 186
local TOP = 300

--- The gathering profession of a crafting one, and the other way round.
Pairs.gatherer = { [BLACKSMITHING] = MINING, [ALCHEMY] = HERBALISM }
Pairs.crafter = { [MINING] = BLACKSMITHING, [HERBALISM] = ALCHEMY }

-- { bar, Mining it needs, bars made, { { material, quantity }, ... } }. Read on
-- 26 December 2026: https://warcraft.wiki.gg/wiki/Forever_mining_techniques and
-- https://rankedboost.com/world-of-warcraft/forever/professions/mining-leveling/
-- Left out: the bars that need a special forge.
local smelts = {
    { 2840, 1, 1, { { 2770, 1 } } }, -- Copper
    { 3576, 65, 1, { { 2771, 1 } } }, -- Tin
    { 2841, 65, 2, { { 2840, 1 }, { 3576, 1 } } }, -- Bronze
    { 2842, 75, 1, { { 2775, 1 } } }, -- Silver
    { 3575, 125, 1, { { 2772, 1 } } }, -- Iron
    { 3577, 155, 1, { { 2776, 1 } } }, -- Gold
    { 3859, 165, 1, { { 3575, 1 }, { 3857, 1 } } }, -- Steel, with Coal
    { 3860, 175, 1, { { 3858, 1 } } }, -- Mithril
    { 6037, 230, 1, { { 7911, 1 } } }, -- Truesilver
    { 12359, 250, 1, { { 10620, 1 } } }, -- Thorium
    { 249726, 275, 1, { { 249426, 2 }, { 3857, 1 } } }, -- Azerothium, with Coal
}

--- Adds to `makes` (AuctionPrices.makes) the bars a miner of this rank smelts
--- and that no reading of the profession has listed yet.
function Pairs.smelts(rank, makes)
    for _, row in ipairs(smelts) do
        if not makes[row[1]] and addon.isInteger(rank, row[2], 100000) then
            makes[row[1]] = { quantity = row[3], materials = row[4], skill = MINING }
        end
    end
end

local function known(skill)
    return skill and addon.isInteger(skill.maximum, 1, TOP) and addon.isInteger(skill.rank, 1, skill.maximum)
end

--- Joins the pairs in a list of professions: the crafting one becomes a copy
--- with `gathering`, the other row leaves the list. A finished crafting
--- profession lets the gathering one go on alone.
function Pairs.join(skills, faction)
    if faction ~= "Horde" then
        return
    end
    local found = {}
    for _, skill in ipairs(skills) do
        found[skill.id] = skill
    end
    for index = #skills, 1, -1 do
        local skill = skills[index]
        local craft, partner = found[Pairs.crafter[skill.id]], found[Pairs.gatherer[skill.id]]
        if known(skill) and known(craft) and craft.rank < TOP then
            table.remove(skills, index)
        elseif known(skill) and known(partner) and skill.rank < TOP then
            local joined = addon.copy(skill)
            joined.gathering = partner
            skills[index] = joined
        end
    end
end

--- The gathering profession that goes on once `id` is finished, or nil.
function Pairs.successor(skills, id)
    local craft, partner
    for _, skill in ipairs(skills) do
        craft = skill.id == id and skill or craft
        partner = skill.id == Pairs.gatherer[id] and skill or partner
    end
    return craft and partner and craft.rank == TOP and known(partner) and partner.rank < TOP and partner.id
        or nil
end

--- The first rank of the gathering profession that gives one more of the
--- missing materials of `plan` (ProfessionChoice.plan): { rank, item, missing }.
--- Nil when the character already gathers all it can use.
function Pairs.need(gathering, plan)
    local best
    for _, row in ipairs(plan and plan.missing or {}) do
        local skill, rank = addon.GatheringPlaces.requirement(row[1])
        if
            plan.sources[row[1]] == "auction"
            and not plan.chosen[row[1]]
            and skill == gathering.id
            and gathering.rank < rank
            and (not best or rank < best.rank)
        then
            best = { rank = rank, item = row[1], missing = row[2] }
        end
    end
    return best
end
