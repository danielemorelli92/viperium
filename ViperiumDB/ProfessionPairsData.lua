local _, addon = ...
-- The bars a miner smelts, read by ProfessionPairs.lua.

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

addon.ProfessionPairsData = {
    smelts = smelts,
}
