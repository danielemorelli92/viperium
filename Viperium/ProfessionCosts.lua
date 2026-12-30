local _, addon = ...
-- What learning a recipe or a rank and buying a supply cost, until the price is
-- seen in game: Private.learningCost replaces these.
local Costs = {}
addon.ProfessionCosts = Costs

-- The facts are in ViperiumDB/ProfessionCostsData.lua.
local Data = addon.ProfessionCostsData
local recipes = Data.recipes
local patterns = Data.patterns
local supplies = Data.supplies
local ranks = Data.ranks
local rankNames = Data.rankNames
local professions = Data.professions

function Costs.recipe(spell)
    return recipes[spell] or addon.RecipeOffers and addon.RecipeOffers.trained(spell) or nil
end

function Costs.pattern(item)
    return patterns[item]
end

function Costs.supply(item)
    return supplies[item]
end

function Costs.rank(skill, cap)
    return professions[skill] and ranks[cap]
end

-- The trainer service names of the ranks: { [name] = { skill, cap } }.
function Costs.rankServices()
    local names = {}
    for skill, profession in pairs(professions) do
        for cap, rank in pairs(rankNames) do
            names[rank .. " " .. profession] = { skill = skill, cap = cap }
        end
    end
    return names
end
