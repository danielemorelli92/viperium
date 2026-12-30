local _, addon = ...
-- What the vendors of the reputations ask for a reward. Sources and the values
-- left out: docs/FOREVER-REPUTATIONS.md. The price read at the merchant by
-- this character's realm and faction replaces the published one.
local RewardPrices = {}
addon.ReputationPrices = RewardPrices

-- The facts are in ViperiumDB/ReputationPricesData.lua.
local Data = addon.ReputationPricesData
local published = Data.published
local tokens = Data.tokens
local quests = Data.quests

local coppers = {}
for _, row in ipairs(published) do
    for _, item in ipairs(row[2]) do
        coppers[item] = row[1]
    end
end
RewardPrices.published = coppers

local known
--- Every reward of every reputation: the merchant's prices worth keeping.
function RewardPrices.tracked()
    if not known then
        known = {}
        for _, faction in ipairs(addon.ReputationGuide.factions) do
            for _, reward in ipairs(faction.rewards) do
                known[reward.item] = true
                for _, version in ipairs(reward.versions or {}) do
                    known[version[2]] = true
                end
            end
        end
    end
    return known
end

--- The price of one piece in copper and whether a merchant showed it here.
--- Nil when no source gives it.
function RewardPrices.money(prices, item)
    local seen = prices and prices:reward(item)
    if seen then
        return seen, true
    end
    return coppers[item], false
end

--- The quest { id, name } that gives a reward nobody sells.
function RewardPrices.quest(item)
    return quests[item]
end

--- The item (ID) or currency (name) a reward is paid with and how many, for the
--- vendors that do not take money.
function RewardPrices.token(faction, reward)
    local row = tokens[faction.id]
    local count = row and (row.items and row.items[reward.item] or row.ranks and row.ranks[reward.rank])
    if count then
        return row[1], count
    end
end
