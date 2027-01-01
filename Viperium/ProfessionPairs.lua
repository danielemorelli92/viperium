local _, addon = ...
-- A crafting profession and the one that gathers its materials, followed as a
-- single path when a character has both: Blacksmithing or Engineering with
-- Mining, Alchemy with Herbalism. Leatherworking with Skinning has its own guided batch.
local Pairs = {}
addon.ProfessionPairs = Pairs

-- The facts are in ViperiumDB/ProfessionPairsData.lua.
local Data = addon.ProfessionPairsData
local smelts = Data.smelts

local ALCHEMY, BLACKSMITHING, ENGINEERING, HERBALISM, MINING = 171, 164, 202, 182, 186
local TOP = 300

--- The gathering profession of a crafting one.
Pairs.gatherer = { [BLACKSMITHING] = MINING, [ENGINEERING] = MINING, [ALCHEMY] = HERBALISM }
local crafters = { [MINING] = { BLACKSMITHING, ENGINEERING }, [HERBALISM] = { ALCHEMY } }

--- Among the professions in `found` (by ID), the one that a gathering one serves.
function Pairs.crafter(found, id)
    for _, craft in ipairs(crafters[id] or {}) do
        if found[craft] then
            return found[craft]
        end
    end
end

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
        local craft, partner = Pairs.crafter(found, skill.id), found[Pairs.gatherer[skill.id]]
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
