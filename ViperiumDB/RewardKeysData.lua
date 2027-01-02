local _, addon = ...
-- The way to each dungeon key, read by RewardKeys.lua.

-- How a player gets each dungeon key for themselves. Steps follow
-- L.accessKeyRoutes by position; sources in REFERENCES.md.
--   quests  every quest of the step must be turned in
--   items   or all of these are carried
--   ready   or this quest only waits for its turn-in
--   taken   or this quest, which the step starts, is in the log
--   map     zone of the step
--   dungeon the instance where it is done, for who looks for a group
-- `faction` marks a chain verified for that faction only.
local routes = {
    dalaran = {
        item = 277507,
        faction = "Horde",
        steps = {
            { quests = { 544, 93680 }, map = 1424 },
            { quests = { 545 }, map = 1424 },
            { quests = { 92434 }, map = 1421 },
            { quests = { 96984 }, map = 1421 },
        },
    },
    scholomance = {
        item = 13704,
        faction = "Horde",
        steps = {
            { quests = { 5096 }, map = 1420 },
            { quests = { 5098 }, map = 1422 },
            { quests = { 838, 964 }, map = 1422 },
            { quests = { 5514 }, map = 1446 },
            { quests = { 5802 }, map = 1449 },
            { quests = { 5804 }, map = 1422 },
            { quests = { 5511 }, map = 1420 },
        },
    },
    ubrs = {
        item = 12344,
        steps = {
            { items = { 12219 }, map = 1428, dungeon = "lowerBlackrockSpire" },
            { items = { 12335, 12336, 12337 }, map = 1428, dungeon = "lowerBlackrockSpire" },
            { quests = { 4742 }, map = 1428, dungeon = "lowerBlackrockSpire" },
            { ready = 4743, map = 1445 },
            { quests = { 4743 }, map = 1428, dungeon = "lowerBlackrockSpire" },
        },
    },
    -- The five shards combine into the Corrupted Gemstone, which starts 96265.
    barrow = {
        item = 277136,
        steps = {
            { items = { 277154 }, taken = 96265, dungeon = "barrowDeeps" },
            { quests = { 96265 }, map = 1452 },
            { items = { 277153 }, map = 1452 },
            { quests = { 96266 }, map = 1452 },
        },
    },
}

addon.RewardKeysData = {
    routes = routes,
}
