local _, addon = ...
local Guide = {}
addon.ReputationGuide = Guide

-- Reactions 1-8 (Hated to Exalted) and the standing where each one starts.
local floors = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local exalted = 8
Guide.floors = floors

-- Reputations a Horde character can raise, reviewed on 2026-12-22 for
-- Forever 1.60.1. Sources by faction: docs/FOREVER-REPUTATIONS.md.
--   low, high   levels where the reputation is worth proposing; without
--               `high` it stays useful at the level cap.
--   steps       in order. `upTo` is the reaction where the source stops,
--               `from` the first reaction that can use it, `gain` the base
--               reputation of one completion (absent when no source gives
--               it), `quest` a one-time quest checked in the quest log,
--               `quests` the one-time quests of ReputationJourney.lua: true
--               for its own, or the reputations whose quests give it a
--               `share` of their points,
--               `once` a one-time source without a checked quest ID. An NPC
--               inside a camp or a cave takes the published point of its
--               camp or entrance.
--   initial     the starting standing when it is not Neutral.
--   rewards     `rank` is the reaction that unlocks the item; `skill` and
--               `need` its profession; `level` the level to use it;
--               `versions` the same reward at several levels, best first, as
--               { level, item } (`item` is the best); `npc` its vendor when
--               it is not the faction's; `minor` a consumable.
-- The Italian texts of the steps are L.reputationGuide[id].steps, same order.
local alchemy, blacksmithing, cooking, enchanting, engineering = 171, 164, 185, 333, 202
local firstAid, leatherworking, tailoring = 129, 165, 197

local factions = {
    {
        id = 2587,
        name = "Durotar Supply and Logistics",
        low = 10,
        map = 1413,
        vendor = { npc = "Gishah", map = 1413, x = 49.4, y = 29.4 },
        steps = {
            { npc = "Dokimi", map = 1413, x = 50.1, y = 29.4, level = 10, gain = 2000, once = true },
            {
                npc = "Dokimi",
                map = 1413,
                x = 50.1,
                y = 29.4,
                level = 10,
                gain = 3000,
                quest = 100361,
            },
            { npc = "Dokimi", map = 1413, x = 50.1, y = 29.4, level = 10, gain = 4000, quest = 100363 },
            {
                npc = "Kurvelk Shadowhoof",
                map = 1413,
                x = 49.8,
                y = 30.1,
                level = 10,
                from = 5,
                gain = 50,
            },
            { map = 1413, level = 10 },
        },
        rewards = {
            { rank = 5, item = 262902 },
            { rank = 6, item = 270887 },
            { rank = 7, item = 284664 },
            { rank = 8, item = 262764 },
            { rank = 8, item = 262766 },
        },
    },
    {
        id = 470,
        name = "Ratchet",
        low = 15,
        high = 29,
        map = 1413,
        vendor = { npc = "Winklespark", map = 1413, x = 62.4, y = 37.6 },
        steps = {
            { npc = "Mupsi Shacklefridd", map = 1413, x = 61.2, y = 37.8, gain = 500, upTo = 4 },
            { map = 1413, level = 10, quests = true },
            { map = 1413, level = 12, gain = 5, upTo = 7 },
            { map = 1444, level = 56, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 274740, level = 20 },
            { rank = 5, item = 274742, level = 20 },
            { rank = 5, item = 274741, level = 20 },
            { rank = 6, item = 274744, level = 20 },
            { rank = 6, item = 274743, level = 20 },
            { rank = 7, item = 274021 },
        },
    },
    {
        id = 21,
        name = "Booty Bay",
        low = 30,
        high = 39,
        map = 1434,
        vendor = { npc = "Gezzy Gunkgear", map = 1434, x = 28.2, y = 74.8 },
        steps = {
            { npc = "Bloodsail Traitor", map = 1434, x = 31.6, y = 70.8, gain = 500, upTo = 4 },
            { map = 1434, level = 26, quests = true },
            { map = 1434, level = 34, gain = 5, upTo = 7 },
            { map = 1444, level = 56, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 274745, level = 30 },
            { rank = 5, item = 274746, level = 30 },
            { rank = 5, item = 274747, level = 30 },
            { rank = 6, item = 274748, level = 30 },
            { rank = 6, item = 274749, level = 30 },
            { rank = 7, item = 274022 },
        },
    },
    {
        id = 369,
        name = "Gadgetzan",
        low = 40,
        high = 50,
        map = 1446,
        vendor = { npc = "Rettrick", map = 1446, x = 51.6, y = 28.6 },
        steps = {
            { npc = "Rumsen Fizzlebrack", map = 1446, x = 50.4, y = 26.2, gain = 500, upTo = 4 },
            { map = 1446, level = 40, quests = true },
            { map = 1446, level = 44, gain = 5, upTo = 7 },
            { map = 1444, level = 56, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 274750, level = 40 },
            { rank = 5, item = 274751, level = 40 },
            { rank = 5, item = 274752, level = 40 },
            { rank = 6, item = 274753, level = 40 },
            { rank = 6, item = 274754, level = 40 },
            { rank = 7, item = 274023 },
        },
    },
    {
        id = 577,
        name = "Everlook",
        low = 50,
        map = 1452,
        vendor = { npc = "Zippie Fizzbolt", map = 1452, x = 61.4, y = 38.4 },
        steps = {
            { npc = "Bronn Fitzwrench", map = 1452, x = 60.0, y = 40.0, gain = 500, upTo = 4 },
            { map = 1452, level = 50, quests = true },
            { map = 1446, level = 44, gain = 2, upTo = 7 },
            { map = 1444, level = 56, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 274755, level = 50 },
            { rank = 5, item = 274756, level = 50 },
            { rank = 5, item = 274757, level = 50 },
            { rank = 5, item = 274758, level = 50 },
            { rank = 6, item = 274759, level = 50 },
            { rank = 6, item = 274760, level = 50 },
            { rank = 6, item = 274761, level = 50 },
            { rank = 7, item = 274024 },
        },
    },
    {
        id = 2827,
        name = "Powderfuse",
        low = 36,
        high = 48,
        map = 2548,
        vendor = { npc = "Friz Frazzlespark", map = 2548, x = 77.2, y = 52.8 },
        steps = {
            { npc = "Fimbo Greasemitz", map = 2548, level = 36, gain = 100, quest = 95121 },
            { npc = "Friz Frazzlespark", map = 2548, x = 77.2, y = 52.8, level = 38, quests = true },
            { map = 1434, level = 26, quests = { 21, 369, 577, 470 }, share = 0.5 },
            { map = 1444, level = 56, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 276200, level = 40 },
            { rank = 5, item = 276201, level = 40 },
            { rank = 5, item = 276202, level = 40 },
            { rank = 6, item = 276203, level = 40 },
            { rank = 6, item = 276204, level = 40 },
            { rank = 7, item = 276199 },
        },
    },
    {
        id = 889,
        name = "Warsong Outriders",
        low = 10,
        pvp = true,
        map = 1413,
        vendor = { npc = "Kelm Hargunth", map = 1413, x = 46.7, y = 8.4 },
        steps = {
            {
                npc = "Captain Shatterskull",
                map = 1413,
                x = 46.6,
                y = 8.4,
                level = 10,
                gain = 200,
                once = true,
            },
            { level = 10, gain = 35 },
            { npc = "Horde Warbringer", level = 10, gain = 100 },
        },
        rewards = {
            { rank = 5, item = 21567, versions = { { 40, 21567 }, { 20, 21568 } } },
            { rank = 5, item = 21565, versions = { { 40, 21565 }, { 20, 21566 } } },
            {
                rank = 5,
                item = 19060,
                minor = true,
                versions = { { 45, 19060 }, { 35, 19061 }, { 25, 19062 } },
            },
            { rank = 5, item = 19066, minor = true, skill = firstAid, need = 225, level = 45 },
            { rank = 5, item = 19067, minor = true, skill = firstAid, need = 175, level = 35 },
            { rank = 5, item = 19068, minor = true, skill = firstAid, need = 125, level = 25 },
            { rank = 5, item = 17349, level = 35, minor = true },
            { rank = 5, item = 17352, level = 35, minor = true },
            { rank = 6, item = 17348, level = 45, minor = true },
            { rank = 6, item = 17351, level = 45, minor = true },
            {
                rank = 6,
                item = 19526,
                versions = { { 58, 19526 }, { 48, 19527 }, { 38, 19528 }, { 28, 19529 }, { 18, 20427 } },
            },
            {
                rank = 6,
                item = 19518,
                versions = { { 58, 19518 }, { 48, 19519 }, { 38, 19520 }, { 28, 19521 }, { 18, 20426 } },
            },
            {
                rank = 6,
                item = 19510,
                versions = { { 58, 19510 }, { 48, 19511 }, { 38, 19512 }, { 28, 19513 }, { 18, 20429 } },
            },
            {
                rank = 6,
                item = 19534,
                versions = { { 58, 19534 }, { 48, 19535 }, { 38, 19536 }, { 28, 19537 }, { 18, 20442 } },
            },
            {
                rank = 7,
                item = 19542,
                versions = { { 58, 19542 }, { 48, 19543 }, { 38, 19544 }, { 28, 19545 }, { 18, 20441 } },
            },
            {
                rank = 7,
                item = 19550,
                versions = { { 58, 19550 }, { 48, 19551 }, { 38, 19552 }, { 28, 19553 }, { 18, 20430 } },
            },
            {
                rank = 7,
                item = 19558,
                versions = { { 58, 19558 }, { 48, 19559 }, { 38, 19560 }, { 28, 19561 }, { 18, 20437 } },
            },
            {
                rank = 7,
                item = 19566,
                versions = { { 58, 19566 }, { 48, 19567 }, { 38, 19568 }, { 28, 19569 }, { 18, 20425 } },
            },
            { rank = 8, item = 19578, versions = { { 60, 19578 }, { 50, 19580 }, { 40, 19581 } } },
            { rank = 8, item = 19582, versions = { { 60, 19582 }, { 50, 19583 }, { 40, 19584 } } },
            { rank = 8, item = 19587, versions = { { 60, 19587 }, { 50, 19589 }, { 40, 19590 } } },
            { rank = 8, item = 19595, versions = { { 60, 19595 }, { 50, 19596 }, { 40, 19597 } } },
            { rank = 8, item = 22651, level = 60 },
            { rank = 8, item = 22676, level = 60 },
            { rank = 8, item = 22673, level = 60 },
            { rank = 8, item = 22740, level = 60 },
            { rank = 8, item = 22741, level = 60 },
            { rank = 8, item = 22747, level = 60 },
            { rank = 8, item = 19505 },
        },
    },
    {
        id = 510,
        name = "The Defilers",
        low = 20,
        pvp = true,
        map = 1417,
        vendor = { npc = "Rutherford Twing", map = 1417, x = 73.4, y = 29.8 },
        steps = {
            { npc = "Deathstalker Mortis", map = 1417, level = 20, gain = 200, once = true },
            { level = 20, gain = 120 },
            { npc = "Horde Warbringer", level = 20, gain = 100 },
        },
        rewards = {
            {
                rank = 5,
                item = 20072,
                versions = { { 58, 20072 }, { 48, 21115 }, { 38, 21116 }, { 28, 21120 } },
            },
            {
                rank = 5,
                item = 20222,
                minor = true,
                versions = { { 45, 20222 }, { 35, 20224 }, { 25, 20223 } },
            },
            { rank = 5, item = 20234, minor = true, skill = firstAid, need = 225, level = 45 },
            { rank = 5, item = 20232, minor = true, skill = firstAid, need = 175, level = 35 },
            { rank = 5, item = 20235, minor = true, skill = firstAid, need = 125, level = 25 },
            { rank = 5, item = 17349, level = 35, minor = true },
            { rank = 5, item = 17352, level = 35, minor = true },
            { rank = 6, item = 17348, level = 45, minor = true },
            { rank = 6, item = 17351, level = 45, minor = true },
            {
                rank = 6,
                item = 20150,
                versions = { { 58, 20150 }, { 48, 20151 }, { 40, 20153 }, { 28, 20152 } },
            },
            {
                rank = 6,
                item = 20195,
                versions = { { 58, 20195 }, { 48, 20196 }, { 40, 20198 }, { 28, 20197 } },
            },
            {
                rank = 6,
                item = 20163,
                versions = { { 58, 20163 }, { 48, 20165 }, { 38, 20166 }, { 28, 20164 } },
            },
            {
                rank = 6,
                item = 20190,
                versions = { { 58, 20190 }, { 48, 20193 }, { 38, 20192 }, { 28, 20191 } },
            },
            {
                rank = 6,
                item = 20171,
                versions = { { 58, 20171 }, { 48, 20174 }, { 38, 20173 }, { 28, 20172 } },
            },
            {
                rank = 6,
                item = 20204,
                versions = { { 58, 20204 }, { 48, 20205 }, { 40, 20206 }, { 28, 20207 } },
            },
            {
                rank = 7,
                item = 20154,
                versions = { { 58, 20154 }, { 48, 20155 }, { 40, 20156 }, { 28, 20157 } },
            },
            {
                rank = 7,
                item = 20199,
                versions = { { 58, 20199 }, { 48, 20202 }, { 40, 20200 }, { 28, 20201 } },
            },
            {
                rank = 7,
                item = 20159,
                versions = { { 58, 20159 }, { 48, 20160 }, { 38, 20161 }, { 28, 20162 } },
            },
            {
                rank = 7,
                item = 20186,
                versions = { { 58, 20186 }, { 48, 20189 }, { 38, 20187 }, { 28, 20188 } },
            },
            {
                rank = 7,
                item = 20167,
                versions = { { 58, 20167 }, { 48, 20170 }, { 38, 20168 }, { 28, 20169 } },
            },
            {
                rank = 7,
                item = 20208,
                versions = { { 58, 20208 }, { 48, 20211 }, { 40, 20209 }, { 28, 20210 } },
            },
            { rank = 8, item = 20068, level = 60 },
            { rank = 8, item = 20158, level = 60 },
            { rank = 8, item = 20203, level = 60 },
            { rank = 8, item = 20176, level = 60 },
            { rank = 8, item = 20194, level = 60 },
            { rank = 8, item = 20175, level = 60 },
            { rank = 8, item = 20212, level = 60 },
            { rank = 8, item = 20220, level = 60 },
            { rank = 8, item = 20214, level = 60 },
            { rank = 8, item = 20131, level = 60 },
        },
    },
    {
        id = 2798,
        name = "Darkspear Raiders",
        low = 30,
        pvp = true,
        map = 1413,
        vendor = { npc = "Creeg Bothunk", map = 1413, x = 65.0, y = 34.6 },
        steps = {
            { npc = "Horde Warbringer", level = 30, gain = 150, quest = 98894 },
            { npc = "Horde Warbringer", level = 30, gain = 100 },
        },
        rewards = {
            { rank = 5, item = 272061, versions = { { 48, 272061 }, { 33, 272059 } } },
            { rank = 5, item = 272060, versions = { { 48, 272060 }, { 33, 272062 } } },
            {
                rank = 5,
                item = 272055,
                minor = true,
                versions = { { 45, 272055 }, { 35, 272054 }, { 25, 272053 } },
            },
            { rank = 5, item = 272058, minor = true, skill = firstAid, need = 225, level = 45 },
            { rank = 5, item = 272057, minor = true, skill = firstAid, need = 175, level = 35 },
            { rank = 5, item = 272056, minor = true, skill = firstAid, need = 125, level = 25 },
            { rank = 5, item = 17349, level = 35, minor = true },
            { rank = 5, item = 17352, level = 35, minor = true },
            { rank = 6, item = 17348, level = 45, minor = true },
            { rank = 6, item = 17351, level = 45, minor = true },
            {
                rank = 6,
                item = 272063,
                versions = { { 58, 272063 }, { 48, 272076 }, { 38, 272077 }, { 28, 272078 } },
            },
            {
                rank = 6,
                item = 272068,
                versions = { { 58, 272068 }, { 48, 272069 }, { 38, 272070 }, { 28, 272071 } },
            },
            {
                rank = 6,
                item = 272064,
                versions = { { 58, 272064 }, { 48, 272065 }, { 38, 272066 }, { 28, 272067 } },
            },
            {
                rank = 6,
                item = 272072,
                versions = { { 58, 272072 }, { 48, 272073 }, { 38, 272074 }, { 28, 272075 } },
            },
            {
                rank = 7,
                item = 272087,
                versions = { { 58, 272087 }, { 48, 272088 }, { 38, 272089 }, { 28, 272090 } },
            },
            {
                rank = 7,
                item = 272083,
                versions = { { 58, 272083 }, { 48, 272084 }, { 38, 272085 }, { 28, 272086 } },
            },
            {
                rank = 7,
                item = 272091,
                versions = { { 58, 272091 }, { 48, 272092 }, { 38, 272093 }, { 28, 272094 } },
            },
            {
                rank = 7,
                item = 272079,
                versions = { { 58, 272079 }, { 48, 272080 }, { 38, 272081 }, { 28, 272082 } },
            },
            { rank = 8, item = 272097, versions = { { 60, 272097 }, { 50, 272098 } } },
            { rank = 8, item = 272099, versions = { { 60, 272099 }, { 50, 272100 } } },
            { rank = 8, item = 272101, versions = { { 60, 272101 }, { 50, 272102 } } },
            { rank = 8, item = 272095, versions = { { 60, 272095 }, { 50, 272096 } } },
            { rank = 8, item = 272103, level = 60 },
            { rank = 8, item = 272105, level = 60 },
            { rank = 8, item = 272104, level = 60 },
            { rank = 8, item = 272106, level = 60 },
            { rank = 8, item = 272958, level = 60 },
            { rank = 8, item = 272107, level = 60 },
            { rank = 8, item = 272108, level = 60 },
            { rank = 8, item = 276502 },
        },
    },
    {
        id = 729,
        name = "Frostwolf Clan",
        low = 51,
        pvp = true,
        map = 1416,
        vendor = { npc = "Jekyll Flandring", map = 1416, x = 62.8, y = 59.4 },
        steps = {
            { level = 51, quests = true },
            { level = 51 },
            { npc = "Horde Warbringer", level = 51, gain = 100 },
        },
        rewards = {
            { rank = 5, item = 19031 },
            { rank = 5, item = 19318, level = 55, minor = true },
            { rank = 5, item = 19307, minor = true, skill = firstAid, need = 225 },
            { rank = 5, item = 17349, level = 35, minor = true },
            { rank = 5, item = 17352, level = 35, minor = true },
            { rank = 6, item = 17348, level = 45, minor = true },
            { rank = 6, item = 17351, level = 45, minor = true },
            { rank = 6, item = 19083, level = 55 },
            { rank = 6, item = 19085, level = 55 },
            { rank = 6, item = 19087, level = 55 },
            { rank = 6, item = 19088, level = 55 },
            { rank = 6, item = 19089, level = 55 },
            { rank = 6, item = 19090, level = 55 },
            { rank = 6, item = 19095, level = 55 },
            { rank = 6, item = 19096, level = 55 },
            { rank = 6, item = 19316, level = 51, minor = true },
            { rank = 6, item = 19317, level = 51, minor = true },
            { rank = 6, item = 19301, level = 51, minor = true },
            { rank = 7, item = 19099, level = 60 },
            { rank = 7, item = 19103, level = 60 },
            { rank = 7, item = 19101, level = 60 },
            { rank = 7, item = 19319, level = 55 },
            { rank = 7, item = 19320, level = 55 },
            { rank = 7, item = 19046 },
            { rank = 8, item = 19029, level = 60 },
            { rank = 8, item = 19325, level = 60 },
            { rank = 8, item = 21563, level = 60 },
            { rank = 8, item = 19323, level = 60 },
            { rank = 8, item = 19324, level = 60 },
            { rank = 8, item = 19321, level = 60 },
            { rank = 8, item = 19308, level = 60 },
            { rank = 8, item = 19309, level = 60 },
            { rank = 8, item = 19310, level = 60 },
            { rank = 8, item = 19311, level = 60 },
            { rank = 8, item = 19312, level = 60 },
            { rank = 8, item = 19315, level = 60 },
        },
    },
    {
        id = 2787,
        name = "Earthen Ring",
        low = 48,
        map = 1412,
        vendor = { npc = "Sutara Plainstalker", map = 1412, x = 34.6, y = 22.8 },
        steps = {
            { map = 1412, level = 20, quests = true, upTo = 6 },
            { npc = "Nuara Tremorhoof", map = 1412, x = 33.4, y = 22.6, level = 48, gain = 150, upTo = 6 },
        },
        rewards = {
            { rank = 5, item = 276976, skill = blacksmithing, need = 175 },
            { rank = 5, item = 276977, skill = blacksmithing, need = 175 },
            { rank = 5, item = 276978, skill = leatherworking, need = 175 },
            { rank = 5, item = 276979, skill = leatherworking, need = 175 },
            { rank = 5, item = 276980, skill = leatherworking, need = 175 },
            { rank = 5, item = 276981, skill = leatherworking, need = 175 },
            { rank = 5, item = 276982, skill = tailoring, need = 175 },
            { rank = 5, item = 276983, skill = tailoring, need = 175 },
        },
    },
    {
        id = 576,
        name = "Timbermaw Hold",
        low = 45,
        initial = { rank = 3, standing = -3000 },
        map = 1448,
        vendor = { npc = "Meilosh", map = 1448, x = 65.6, y = 2.8 },
        steps = {
            { npc = "Grazle", map = 1448, x = 51, y = 85, level = 45, quest = 8460 },
            { map = 1448, level = 45, quests = true },
            { npc = "Nafien", map = 1448, x = 64.8, y = 8.2, level = 45, gain = 50 },
            { npc = "Ekkal", map = 1447, x = 42, y = 38.9, level = 47, gain = 100 },
            { npc = "Salfa", map = 1452, x = 27.8, y = 34.6, level = 50, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 13484, skill = alchemy, need = 275 },
            { rank = 5, item = 22392, skill = enchanting, need = 290 },
            { rank = 5, item = 20253, skill = leatherworking, need = 250 },
            { rank = 5, item = 20254, skill = leatherworking, need = 260 },
            { rank = 6, item = 19445, skill = enchanting, need = 290 },
            { rank = 6, item = 19326, skill = leatherworking, need = 265 },
            { rank = 6, item = 19215, skill = tailoring, need = 255 },
            { rank = 6, item = 19202, skill = leatherworking, need = 265 },
            { rank = 6, item = 16768, npc = "Gorn One Eye" },
            { rank = 6, item = 16769, npc = "Gorn One Eye" },
            { rank = 7, item = 19218, skill = tailoring, need = 290 },
            { rank = 7, item = 19327, skill = leatherworking, need = 295 },
            { rank = 7, item = 19204, skill = leatherworking, need = 295 },
            { rank = 7, item = 251469, skill = blacksmithing, need = 300 },
            { rank = 7, item = 251470, skill = blacksmithing, need = 300 },
            { rank = 8, item = 21326, npc = "Gorn One Eye" },
        },
    },
    {
        id = 59,
        name = "Thorium Brotherhood",
        low = 48,
        map = 1427,
        vendor = { npc = "Lokhtos Darkbargainer" },
        steps = {
            { map = 1427, x = 38.4, y = 28.4, level = 45, quests = true },
            {
                npc = "Master Smith Burninate",
                map = 1427,
                x = 38.4,
                y = 28.4,
                level = 45,
                gain = 25,
                upTo = 5,
            },
            {
                npc = "Master Smith Burninate",
                map = 1427,
                x = 38.4,
                y = 28.4,
                level = 45,
                from = 5,
                gain = 25,
                upTo = 6,
            },
            { npc = "Lokhtos Darkbargainer", level = 60, from = 6, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 17051, skill = blacksmithing, need = 270 },
            { rank = 5, item = 17022, skill = leatherworking, need = 295 },
            { rank = 5, item = 17023, skill = leatherworking, need = 300 },
            { rank = 5, item = 17018, skill = tailoring, need = 300 },
            { rank = 5, item = 19444, skill = enchanting, need = 290 },
            { rank = 5, item = 20761, skill = alchemy, need = 300 },
            { rank = 6, item = 17049, skill = blacksmithing, need = 270 },
            { rank = 6, item = 19206, skill = blacksmithing, need = 300 },
            { rank = 6, item = 17059, skill = blacksmithing, need = 300 },
            { rank = 6, item = 17060, skill = blacksmithing, need = 300 },
            { rank = 6, item = 17025, skill = leatherworking, need = 300 },
            { rank = 6, item = 19330, skill = leatherworking, need = 300 },
            { rank = 6, item = 17017, skill = tailoring, need = 300 },
            { rank = 6, item = 19219, skill = tailoring, need = 300 },
            { rank = 6, item = 19448, skill = enchanting, need = 300 },
            { rank = 6, item = 229008, skill = enchanting, need = 300 },
            { rank = 6, item = 229009, skill = enchanting, need = 300 },
            { rank = 7, item = 17052, skill = blacksmithing, need = 300 },
            { rank = 7, item = 17053, skill = blacksmithing, need = 300 },
            { rank = 7, item = 19331, skill = leatherworking, need = 300 },
            { rank = 7, item = 19332, skill = leatherworking, need = 300 },
            { rank = 7, item = 19220, skill = tailoring, need = 300 },
            { rank = 7, item = 19449, skill = enchanting, need = 300 },
            { rank = 7, item = 19207, skill = blacksmithing, need = 300 },
            { rank = 7, item = 19208, skill = blacksmithing, need = 300 },
            { rank = 7, item = 19209, skill = blacksmithing, need = 300 },
            { rank = 7, item = 19333, skill = leatherworking, need = 300 },
            { rank = 8, item = 20040, skill = blacksmithing, need = 300 },
            { rank = 8, item = 19210, skill = blacksmithing, need = 300 },
            { rank = 8, item = 19211, skill = blacksmithing, need = 300 },
            { rank = 8, item = 19212, skill = blacksmithing, need = 300 },
        },
    },
    {
        id = 529,
        name = "Argent Dawn",
        low = 50,
        map = 1423,
        vendor = { npc = "Quartermaster Miranda Breechlock", map = 1423, x = 71.8, y = 50.2 },
        steps = {
            { npc = "Argent Officer Garush", map = 1420, x = 83.3, y = 68.1, level = 50, quest = 5401 },
            { map = 1422, level = 50, gain = 5, upTo = 5 },
            { level = 55, gain = 450 },
            { map = 1422, level = 50, from = 6, gain = 50 },
        },
        rewards = {
            { rank = 5, item = 13724, level = 45, minor = true },
            { rank = 6, item = 22014 },
            { rank = 6, item = 13482, skill = alchemy, need = 275 },
            { rank = 6, item = 19203, skill = blacksmithing, need = 265 },
            { rank = 6, item = 19328, skill = leatherworking, need = 265 },
            { rank = 6, item = 19216, skill = tailoring, need = 255 },
            { rank = 6, item = 19442, skill = firstAid, need = 300 },
            { rank = 6, item = 19446, skill = enchanting, need = 290 },
            { rank = 7, item = 19205, skill = blacksmithing, need = 300 },
            { rank = 7, item = 19329, skill = leatherworking, need = 295 },
            { rank = 7, item = 19217, skill = tailoring, need = 290 },
            { rank = 7, item = 19447, skill = enchanting, need = 300 },
            { rank = 7, item = 12698, skill = blacksmithing, need = 265 },
            { rank = 7, item = 22704, skill = blacksmithing, need = 300 },
            { rank = 7, item = 18169, level = 55 },
            { rank = 7, item = 18170, level = 55 },
            { rank = 7, item = 18171, level = 55 },
            { rank = 7, item = 18172, level = 55 },
            { rank = 7, item = 18173, level = 55 },
            { rank = 7, item = 13810, level = 45, minor = true },
            { rank = 7, item = 13813, level = 45, minor = true },
            { rank = 8, item = 18182, level = 55 },
            { rank = 8, item = 22703, skill = blacksmithing, need = 300 },
        },
    },
    {
        id = 2747,
        name = "Barkskin Burrow",
        low = 54,
        initial = { rank = 2, standing = -3400 },
        map = 2482,
        vendor = { npc = "Dala Fairmaw", map = 2482, x = 20.6, y = 71.6 },
        steps = {
            { npc = "Brerufa", map = 2482, x = 20.6, y = 71.6, level = 54, gain = 400, quest = 93952 },
            { map = 2482, x = 20.6, y = 71.6, level = 54, quests = true },
            { npc = "Brerufa", map = 2482, x = 20.6, y = 71.6, level = 54, from = 3, gain = 150 },
        },
        rewards = {
            { rank = 5, item = 274415, skill = cooking, need = 275 },
            { rank = 6, item = 262801 },
            { rank = 6, item = 274424, skill = enchanting, need = 295 },
            { rank = 6, item = 254134, skill = tailoring, need = 255 },
            { rank = 7, item = 274417 },
            { rank = 7, item = 274418 },
            { rank = 7, item = 274419 },
            { rank = 7, item = 274420 },
            { rank = 8, item = 13517, skill = alchemy, need = 275 },
            { rank = 8, item = 268873, level = 55 },
        },
    },
    {
        id = 609,
        name = "Cenarion Circle",
        low = 55,
        map = 1451,
        vendor = { npc = "Vargus" },
        steps = {
            { map = 1451, level = 54, quests = true },
            { map = 1451, level = 55, gain = 100 },
            { npc = "Bor Wildmane", map = 1451, x = 48.6, y = 37.4, level = 58, gain = 50 },
            { map = 1451, level = 55, gain = 1, upTo = 6 },
        },
        rewards = {
            { rank = 5, item = 275580, skill = tailoring, need = 285, npc = "Mishta" },
            { rank = 5, item = 275583, skill = tailoring, need = 285, npc = "Mishta" },
            { rank = 5, item = 22310, skill = tailoring, need = 230, npc = "Mishta" },
            { rank = 5, item = 22772, skill = tailoring, need = 300, npc = "Mishta" },
            { rank = 5, item = 275598, skill = blacksmithing, need = 285, npc = "Vargus" },
            { rank = 5, item = 275601, skill = blacksmithing, need = 285, npc = "Vargus" },
            { rank = 5, item = 275592, skill = leatherworking, need = 285, npc = "Aendel Windspear" },
            { rank = 5, item = 275586, skill = leatherworking, need = 285, npc = "Aendel Windspear" },
            { rank = 5, item = 275589, skill = leatherworking, need = 285, npc = "Aendel Windspear" },
            { rank = 5, item = 275595, skill = leatherworking, need = 285, npc = "Aendel Windspear" },
            { rank = 5, item = 20732, skill = enchanting, need = 300, npc = "Kania" },
            { rank = 6, item = 275581, skill = tailoring, need = 290, npc = "Mishta" },
            { rank = 6, item = 275584, skill = tailoring, need = 290, npc = "Mishta" },
            { rank = 6, item = 275582, skill = tailoring, need = 295, npc = "Mishta" },
            { rank = 6, item = 275585, skill = tailoring, need = 295, npc = "Mishta" },
            { rank = 6, item = 22773, skill = tailoring, need = 300, npc = "Mishta" },
            { rank = 6, item = 275599, skill = blacksmithing, need = 290, npc = "Vargus" },
            { rank = 6, item = 275602, skill = blacksmithing, need = 290, npc = "Vargus" },
            { rank = 6, item = 275600, skill = blacksmithing, need = 295, npc = "Vargus" },
            { rank = 6, item = 275603, skill = blacksmithing, need = 295, npc = "Vargus" },
            { rank = 6, item = 275593, skill = leatherworking, need = 290, npc = "Aendel Windspear" },
            { rank = 6, item = 275587, skill = leatherworking, need = 290, npc = "Aendel Windspear" },
            { rank = 6, item = 275590, skill = leatherworking, need = 290, npc = "Aendel Windspear" },
            { rank = 6, item = 275596, skill = leatherworking, need = 290, npc = "Aendel Windspear" },
            { rank = 6, item = 275594, skill = leatherworking, need = 295, npc = "Aendel Windspear" },
            { rank = 6, item = 275588, skill = leatherworking, need = 295, npc = "Aendel Windspear" },
            { rank = 6, item = 275591, skill = leatherworking, need = 295, npc = "Aendel Windspear" },
            { rank = 6, item = 275597, skill = leatherworking, need = 295, npc = "Aendel Windspear" },
            { rank = 6, item = 20733, skill = enchanting, need = 300, npc = "Kania" },
            { rank = 7, item = 22312, skill = tailoring, need = 255, npc = "Mishta" },
            { rank = 7, item = 22683, skill = tailoring, need = 300, npc = "Mishta" },
            { rank = 7, item = 22774, skill = tailoring, need = 300, npc = "Mishta" },
            {
                rank = 7,
                item = 22219,
                skill = blacksmithing,
                need = 300,
                npc = "Lieutenant General Andorov",
            },
            {
                rank = 8,
                item = 22221,
                skill = blacksmithing,
                need = 300,
                npc = "Lieutenant General Andorov",
            },
        },
    },
    {
        id = 2765,
        name = "Guardians of Hyjal",
        low = 54,
        map = 2482,
        vendor = { npc = "Rhylin Stonethorn", map = 2482, x = 70.6, y = 51.2 },
        steps = {
            { npc = "Tiala Whitemane", map = 2482, x = 68.8, y = 50.4, level = 54, quests = true },
            { map = 2482, level = 60, gain = 30, upTo = 5 },
            { map = 2482, level = 60, gain = 250 },
        },
        rewards = {
            { rank = 5, item = 274389, skill = engineering, need = 300 },
            { rank = 5, item = 274390, skill = engineering, need = 300 },
            { rank = 5, item = 274391, skill = enchanting, need = 300 },
            { rank = 5, item = 274392, skill = enchanting, need = 300 },
            { rank = 5, item = 274395, skill = enchanting, need = 300 },
            { rank = 5, item = 274400, skill = enchanting, need = 300 },
            { rank = 5, item = 274020 },
            { rank = 7, item = 274379, level = 60 },
            { rank = 8, item = 274025 },
        },
    },
    {
        id = 2819,
        name = "The Watchers",
        low = 60,
        map = 1452,
        vendor = { npc = "Nelanna Keeneye", map = 1452, x = 52.8, y = 40.4 },
        steps = {
            { map = 1452, x = 52.8, y = 40.4, level = 60, gain = 20, upTo = 5 },
            { map = 1452, x = 52.8, y = 40.4, level = 60, gain = 700 },
            { npc = "Nelanna Keeneye", map = 1452, x = 52.8, y = 40.4, level = 60, gain = 1500, once = true },
        },
        rewards = {
            { rank = 5, item = 275968, level = 60 },
            { rank = 5, item = 275969, level = 60 },
            { rank = 5, item = 275970, level = 60 },
            { rank = 5, item = 275971, level = 60 },
            { rank = 6, item = 275972, level = 60 },
            { rank = 6, item = 275973, level = 60 },
            { rank = 6, item = 275974, level = 60 },
            { rank = 6, item = 275975, level = 60 },
            { rank = 6, item = 277153 },
            { rank = 7, item = 275976, level = 60 },
            { rank = 7, item = 275977, level = 60 },
            { rank = 7, item = 275979, level = 60 },
            { rank = 7, item = 275980, level = 60 },
            { rank = 8, item = 275981, level = 60 },
            { rank = 8, item = 275982, level = 60 },
            { rank = 8, item = 275983, level = 60 },
            { rank = 8, item = 275984, level = 60 },
            { rank = 8, item = 280579 },
        },
    },
    {
        -- Zephras Isle needs a paid pack, so Home proposes it only once the
        -- character has earned some reputation there.
        id = 2758,
        name = "Nightclaw Druids",
        low = 10,
        high = 25,
        started = true,
        map = 2521,
        vendor = { npc = "Vayn Moongaze", map = 2521, x = 63.8, y = 36.0 },
        steps = {
            { npc = "Lotheluum Starbreeze", map = 2521, x = 64.0, y = 75.0, level = 8, quests = true },
            { npc = "Vayn Moongaze", map = 2521, x = 63.8, y = 36.0, level = 10, gain = 200 },
        },
        rewards = {
            { rank = 5, item = 276929, skill = blacksmithing, need = 50 },
            { rank = 5, item = 276930, skill = blacksmithing, need = 55 },
            { rank = 5, item = 276931, skill = blacksmithing, need = 50 },
            { rank = 5, item = 276933, skill = blacksmithing, need = 55 },
            { rank = 5, item = 276953, skill = blacksmithing, need = 50 },
            { rank = 5, item = 276954, skill = blacksmithing, need = 55 },
            { rank = 5, item = 276955, skill = blacksmithing, need = 50 },
            { rank = 5, item = 276957, skill = blacksmithing, need = 55 },
            { rank = 5, item = 276935, skill = leatherworking, need = 50 },
            { rank = 5, item = 276936, skill = leatherworking, need = 55 },
            { rank = 5, item = 276937, skill = leatherworking, need = 50 },
            { rank = 5, item = 276939, skill = leatherworking, need = 55 },
            { rank = 5, item = 276941, skill = leatherworking, need = 50 },
            { rank = 5, item = 276942, skill = leatherworking, need = 55 },
            { rank = 5, item = 276943, skill = leatherworking, need = 50 },
            { rank = 5, item = 276945, skill = leatherworking, need = 55 },
            { rank = 5, item = 276959, skill = leatherworking, need = 50 },
            { rank = 5, item = 276960, skill = leatherworking, need = 55 },
            { rank = 5, item = 276961, skill = leatherworking, need = 50 },
            { rank = 5, item = 276963, skill = leatherworking, need = 55 },
            { rank = 5, item = 276965, skill = leatherworking, need = 50 },
            { rank = 5, item = 276966, skill = leatherworking, need = 55 },
            { rank = 5, item = 276967, skill = leatherworking, need = 50 },
            { rank = 5, item = 276969, skill = leatherworking, need = 55 },
            { rank = 5, item = 276947, skill = tailoring, need = 50 },
            { rank = 5, item = 276948, skill = tailoring, need = 55 },
            { rank = 5, item = 276949, skill = tailoring, need = 50 },
            { rank = 5, item = 276951, skill = tailoring, need = 55 },
            { rank = 5, item = 276971, skill = tailoring, need = 50 },
            { rank = 5, item = 276972, skill = tailoring, need = 55 },
            { rank = 5, item = 276973, skill = tailoring, need = 50 },
            { rank = 5, item = 276975, skill = tailoring, need = 55 },
            { rank = 6, item = 276928, skill = blacksmithing, need = 60 },
            { rank = 6, item = 276932, skill = blacksmithing, need = 60 },
            { rank = 6, item = 276952, skill = blacksmithing, need = 60 },
            { rank = 6, item = 276956, skill = blacksmithing, need = 60 },
            { rank = 6, item = 276934, skill = leatherworking, need = 60 },
            { rank = 6, item = 276938, skill = leatherworking, need = 60 },
            { rank = 6, item = 276940, skill = leatherworking, need = 60 },
            { rank = 6, item = 276944, skill = leatherworking, need = 60 },
            { rank = 6, item = 276958, skill = leatherworking, need = 60 },
            { rank = 6, item = 276962, skill = leatherworking, need = 60 },
            { rank = 6, item = 276964, skill = leatherworking, need = 60 },
            { rank = 6, item = 276968, skill = leatherworking, need = 60 },
            { rank = 6, item = 276946, skill = tailoring, need = 60 },
            { rank = 6, item = 276950, skill = tailoring, need = 60 },
            { rank = 6, item = 276970, skill = tailoring, need = 60 },
            { rank = 6, item = 276974, skill = tailoring, need = 60 },
            { rank = 7, item = 280347 },
            { rank = 8, item = 280363, level = 15 },
        },
    },
    {
        id = 92,
        name = "Gelkis Clan Centaur",
        low = 30,
        high = 45,
        initial = { rank = 4, standing = 2000 },
        map = 1443,
        vendor = { npc = "Molkar", map = 1443, x = 35.7, y = 92.2 },
        steps = {
            { npc = "Gurda Wildmane", map = 1443, x = 56.3, y = 59.7, level = 30, gain = 250, quest = 1368 },
            { map = 1443, x = 70, y = 72, level = 30, gain = 20, upTo = 6 },
            {
                npc = "Gurda Wildmane",
                map = 1443,
                x = 56.3,
                y = 59.7,
                level = 30,
                gain = 3000,
                quest = 94873,
            },
            { map = 1443, level = 30, quests = true },
            { npc = "Molkar", map = 1443, x = 35.7, y = 92.2, level = 30, gain = 750 },
        },
        rewards = {
            { rank = 6, item = 249486, skill = enchanting, need = 140 },
            { rank = 6, item = 249489, skill = enchanting, need = 205 },
            { rank = 6, item = 274491, skill = leatherworking, need = 165 },
            { rank = 6, item = 252833, skill = leatherworking, need = 185 },
            { rank = 6, item = 253974, skill = tailoring, need = 125 },
            { rank = 6, item = 254682, skill = tailoring, need = 185 },
            { rank = 8, item = 250979, skill = alchemy, need = 185 },
            { rank = 8, item = 250985, skill = alchemy, need = 190 },
            { rank = 8, item = 251458, skill = blacksmithing, need = 165 },
            { rank = 8, item = 251390, skill = blacksmithing, need = 175 },
            { rank = 8, item = 269903, skill = engineering, need = 140 },
            { rank = 8, item = 269901, skill = engineering, need = 190 },
        },
    },
    {
        id = 93,
        name = "Magram Clan Centaur",
        low = 30,
        high = 45,
        initial = { rank = 4, standing = 2000 },
        map = 1443,
        vendor = { npc = "Gorhak", map = 1443, x = 66.2, y = 79.4 },
        steps = {
            { npc = "Gurda Wildmane", map = 1443, x = 56.3, y = 59.7, level = 30, gain = 250, quest = 1367 },
            { map = 1443, x = 37, y = 85, level = 30, gain = 20, upTo = 6 },
            {
                npc = "Gurda Wildmane",
                map = 1443,
                x = 56.3,
                y = 59.7,
                level = 30,
                gain = 3000,
                quest = 94872,
            },
            { map = 1443, level = 30, quests = true },
            { npc = "Gorhak", map = 1443, x = 66.2, y = 79.4, level = 30, gain = 750 },
        },
        rewards = {
            { rank = 6, item = 250979, skill = alchemy, need = 185 },
            { rank = 6, item = 250985, skill = alchemy, need = 190 },
            { rank = 6, item = 251458, skill = blacksmithing, need = 165 },
            { rank = 6, item = 251390, skill = blacksmithing, need = 175 },
            { rank = 6, item = 269903, skill = engineering, need = 140 },
            { rank = 6, item = 269901, skill = engineering, need = 190 },
            { rank = 8, item = 249486, skill = enchanting, need = 140 },
            { rank = 8, item = 249489, skill = enchanting, need = 205 },
            { rank = 8, item = 274491, skill = leatherworking, need = 165 },
            { rank = 8, item = 252833, skill = leatherworking, need = 185 },
            { rank = 8, item = 253974, skill = tailoring, need = 125 },
            { rank = 8, item = 254682, skill = tailoring, need = 185 },
        },
    },
    {
        id = 630,
        name = "Ravasaur Trainers",
        low = 58,
        map = 1449,
        vendor = { npc = "Mor'vek", map = 1449, x = 71.4, y = 73.5 },
        steps = {
            { npc = "Mor'vek", map = 1449, x = 71.4, y = 73.5, level = 58, gain = 50 },
        },
        rewards = {
            { rank = 8, item = 46102, level = 60 },
        },
    },
}
Guide.factions = factions

local byID = {}
for _, faction in ipairs(factions) do
    byID[faction.id] = faction
end

function Guide.faction(id)
    return byID[id]
end

local function skillRank(context, skill)
    local rank = context.skills and context.skills[skill]
    return addon.isInteger(rank, 1, 65535) and rank or nil
end

-- The version of a reward for a level: the best one the character can already
-- use, else the first one it will be able to use. Returns item ID and level.
function Guide.version(reward, level)
    local versions = reward.versions
    if not versions then
        return reward.item, reward.level
    end
    for _, version in ipairs(versions) do
        if version[1] <= level then
            return version[2], version[1]
        end
    end
    return versions[#versions][2], versions[#versions][1]
end

-- "yes" for a reward this character can use now, "later" when only the level
-- or the profession rank is missing, "no" for another class or profession.
function Guide.usable(reward, context)
    if context.fits and not context.fits(reward) then
        return "no"
    end
    if reward.skill then
        local rank = skillRank(context, reward.skill)
        if not rank then
            return "no"
        elseif rank < (reward.need or 1) then
            return "later"
        end
    end
    local _, level = Guide.version(reward, context.level)
    return context.level >= (level or 1) and "yes" or "later"
end

-- The next reaction above the current one that unlocks something, with the
-- rewards this character can use first. Consumables are not a goal.
function Guide.nextRewards(faction, rank, context)
    local target
    for _, reward in ipairs(faction.rewards) do
        if not reward.minor and reward.rank > rank and Guide.usable(reward, context) ~= "no" then
            target = math.min(target or reward.rank, reward.rank)
        end
    end
    local rows = {}
    for _, wanted in ipairs({ "yes", "later" }) do
        for _, reward in ipairs(faction.rewards) do
            if not reward.minor and reward.rank == target and Guide.usable(reward, context) == wanted then
                rows[#rows + 1] = reward
            end
        end
    end
    return target, rows
end

-- The rewards by reaction, lowest first, for the character ("mine") or all;
-- consumables close the list in a section without a rank. Returns the
-- sections and how many rewards they hold.
function Guide.rewardSections(faction, context, mine)
    local sections, minor, total = {}, { rows = {} }, 0
    for _, reward in ipairs(faction.rewards) do
        local use = Guide.usable(reward, context)
        if not mine or use ~= "no" then
            local section = reward.minor and minor or sections[#sections]
            if not reward.minor and (not section or section.rank ~= reward.rank) then
                section = { rank = reward.rank, rows = {} }
                sections[#sections + 1] = section
            end
            local item, level = Guide.version(reward, context.level)
            section.rows[#section.rows + 1] = { reward = reward, item = item, level = level, use = use }
            total = total + 1
        end
    end
    if #minor.rows > 0 then
        sections[#sections + 1] = minor
    end
    return sections, total
end

-- The quests of the complete guide the character can take alone now: open
-- while there are any, done once every one the client knows is completed.
-- A step can name other reputations whose quests give it a `share` of theirs.
local function questsState(faction, step, rank, context)
    local solo, points, left = 0, 0, 0
    for _, id in ipairs(type(step.quests) == "table" and step.quests or { faction.id }) do
        local _, totals = addon.ReputationJourney.quests(id, rank, context)
        solo, points = solo + totals.solo, points + totals.soloPoints
        left = left + totals.count - totals.done
    end
    local state = solo > 0 and "open" or left == 0 and "done" or "locked"
    return state, math.floor(points * (step.share or 1))
end

local function stepState(step, rank, context)
    if step.quest and context.completed and context.completed(step.quest) then
        return "done"
    elseif step.upTo and rank >= step.upTo then
        return "done"
    elseif context.level < (step.level or 1) or rank < (step.from or 1) then
        return "locked"
    end
    return "open"
end

-- Reads one faction for a character. `standing` is a ReputationReader row or
-- nil when the client gives none; a missing row counts as a new reputation,
-- and `known` says so. context = { level, skills = { [id] = rank },
-- completed = function(questID) }.
function Guide.status(faction, standing, context)
    local known = standing ~= nil
    local start = standing or faction.initial or { rank = 4, standing = 0 }
    local rank, value = start.rank, start.standing
    local result = {
        faction = faction,
        known = known,
        rank = rank,
        standing = value,
        complete = rank >= exalted,
        steps = {},
    }
    local target, rewards = Guide.nextRewards(faction, rank, context)
    result.target, result.rewards = target, rewards
    if rank < exalted then
        local low, high = floors[rank], floors[rank + 1]
        result.progress = math.max(0, math.min(1, (value - low) / (high - low)))
        result.current, result.size = math.max(0, value - low), high - low
    end
    local goal = target or math.min(exalted, rank + 1)
    result.missing = math.max(0, floors[goal] - value)
    for index, step in ipairs(faction.steps) do
        local state = stepState(step, rank, context)
        local row = { index = index, step = step, state = state, gain = step.gain }
        if step.quests and state == "open" then
            row.state, row.gain = questsState(faction, step, rank, context)
            state = row.state
        end
        -- Completions left to the next goal, or to where the source stops.
        -- One-time steps have no count.
        if state == "open" and step.gain and not step.quest and not step.once then
            local ends = math.min(floors[goal], step.upTo and floors[step.upTo] or floors[goal])
            row.count = math.max(0, math.ceil((ends - value) / step.gain))
        end
        result.steps[index] = row
        if state == "open" and not result.step then
            -- A one-time step without a quest ID cannot be checked: once the
            -- standing shows more than it gives, move on to the next.
            if not (step.once and value >= step.gain) then
                result.step = row
            end
        end
    end
    return result
end

-- How useful a reputation is now; nil when there is nothing to do or to win.
function Guide.score(status, context)
    local faction, level = status.faction, context.level
    if status.complete or not status.step or not status.target or level < faction.low then
        return nil
    end
    if faction.started and not (status.known and status.standing > 0) then
        return nil
    end
    local score = 50
    if faction.high and level > faction.high then
        score = score - 30 -- outgrown: last resort
    end
    local usable, recipe = 0, false
    for _, reward in ipairs(status.rewards) do
        if Guide.usable(reward, context) == "yes" then
            usable = usable + 1
            recipe = recipe or reward.skill ~= nil
        end
    end
    score = score + (usable > 0 and 12 or 0) + (recipe and 10 or 0)
    -- Close goals first: up to 20 points for the last stretch.
    score = score + 20 * (1 - math.min(1, status.missing / 12000))
    -- A reputation opened by the latest levels is news.
    if level - faction.low <= 5 then
        score = score + 6
    end
    return faction.pvp and score - 15 or score
end

--- Every faction, the useful ones first: rows of Guide.status with `score`
--- (nil when it is not a suggestion) and `state` now, later or complete.
function Guide.plan(standings, context)
    local rows = {}
    for index, faction in ipairs(factions) do
        local status = Guide.status(faction, standings[faction.id], context)
        status.score = Guide.score(status, context)
        status.state = status.complete and "complete" or status.score and "now" or "later"
        status.position = index
        rows[#rows + 1] = status
    end
    local order = { now = 1, later = 2, complete = 3 }
    table.sort(rows, function(a, b)
        if a.state ~= b.state then
            return order[a.state] < order[b.state]
        elseif a.score ~= b.score then
            return a.score > b.score
        elseif a.faction.low ~= b.faction.low then
            return a.faction.low < b.faction.low
        end
        return a.position < b.position
    end)
    return rows
end

-- A reward worth comparing with what the character wears.
local function wearable(status, reward, context)
    return context.level >= status.faction.low
        and not reward.skill
        and not reward.minor
        and Guide.usable(reward, context) == "yes"
end

--- The item IDs to compare with the character's equipment.
function Guide.candidates(rows, context)
    local items, seen = {}, {}
    for _, status in ipairs(rows) do
        for _, reward in ipairs(status.faction.rewards) do
            local item = Guide.version(reward, context.level)
            if not seen[item] and wearable(status, reward, context) then
                seen[item] = true
                items[#items + 1] = item
            end
        end
    end
    return items
end

--- The rewards that improve the character's equipment, one for each
--- reputation: what can be taken now first, then the closest standing.
--- `gains` = { [item] = { name, delta, … } } from the comparison. Rows are
--- { status, reward, item, gain, unlocked, missing }.
function Guide.upgrades(rows, context, gains)
    local result = {}
    for _, status in ipairs(rows) do
        local faction, best = status.faction, nil
        local open = status.step and not (faction.started and not (status.known and status.standing > 0))
        for _, reward in ipairs(faction.rewards) do
            local item = Guide.version(reward, context.level)
            local gain = gains[item]
            local unlocked = status.rank >= reward.rank
            if gain and (unlocked or open) and wearable(status, reward, context) then
                local rank = unlocked and 0 or reward.rank
                if not best or rank < best.rank or (rank == best.rank and gain.delta > best.gain.delta) then
                    best = {
                        status = status,
                        reward = reward,
                        item = item,
                        gain = gain,
                        rank = rank,
                        unlocked = unlocked,
                        missing = unlocked and 0 or math.max(0, floors[reward.rank] - status.standing),
                    }
                end
            end
        end
        result[#result + 1] = best
    end
    table.sort(result, function(a, b)
        if a.unlocked ~= b.unlocked then
            return a.unlocked
        elseif (a.status.faction.pvp == true) ~= (b.status.faction.pvp == true) then
            return b.status.faction.pvp == true
        elseif a.missing ~= b.missing then
            return a.missing < b.missing
        elseif a.gain.delta ~= b.gain.delta then
            return a.gain.delta > b.gain.delta
        end
        return a.item < b.item
    end)
    return result
end

-- Whether the character's class can use an item. Armor and weapon types
-- answer for most; a trinket names its classes only in the tooltip, kept once
-- the client has loaded it.
local allowed = {}
local function classAllows(platform, item, className)
    local key = className .. ":" .. item
    if allowed[key] == nil then
        local prefix = tostring(platform.api.ITEM_CLASSES_ALLOWED or ""):match("^(.-)%%s")
        local lines = Guide.tooltip(platform, item)
        if not lines or #lines < 2 or not prefix or prefix == "" then
            return true
        end
        allowed[key] = true
        for _, line in ipairs(lines) do
            if line.left:sub(1, #prefix) == prefix then
                local names = ", " .. line.left:sub(#prefix + 1) .. ","
                allowed[key] = names:find(", " .. className .. ",", 1, true) ~= nil
            end
        end
    end
    return allowed[key]
end

--- The client's own tooltip of an item as { left, right, color } lines, or
--- nil while it is not loaded.
function Guide.tooltip(platform, item)
    local reader = platform.api.C_TooltipInfo
    local data = reader and platform:read(reader.GetHyperlink, "item:" .. item)
    local lines = type(data) == "table" and platform:plain(data.lines)
    if type(lines) ~= "table" then
        return nil
    end
    local result = {}
    for index = 1, math.min(#lines, 60) do
        local line = platform:plain(lines[index])
        local left = type(line) == "table" and platform:plain(line.leftText)
        if type(left) == "string" then
            local right, color = platform:plain(line.rightText), platform:plain(line.leftColor)
            result[#result + 1] = {
                left = left,
                right = type(right) == "string" and right ~= "" and right or nil,
                color = type(color) == "table" and color or nil,
            }
        end
    end
    return result
end

-- Asks the roster at each call: the read is kept for a while and may precede
-- the first roster.
local function fitsClass(core)
    local platform = core.platform
    return function(reward)
        local roster = core.roster
        local member = roster and roster.members and roster.members[core.character]
        if reward.skill or not (member and member.classID) then
            return true
        end
        local level = addon.isInteger(member.level, 1, 65535) and member.level or 1
        local item = Guide.version(reward, level)
        local facts = addon.DungeonCatalogue.itemFacts(platform, item)
        if not addon.DungeonLootModel.forClass(facts, member.classID, level) then
            return false
        elseif not facts or facts.invType ~= "INVTYPE_TRINKET" then
            return true
        end
        local className = platform:read(platform.api.UnitClass, "player")
        return type(className) ~= "string" or classAllows(platform, item, className)
    end
end

--- Reads the player's standings, level, professions and quests.
-- Session cache of the last read: 19 factions, the professions and the plan
-- are read again only after a reputation, skill, quest or level event
-- (`Guide.invalidate`), for another character, or after a minute.
local lastRead
local readLife = 60

function Guide.invalidate()
    lastRead = nil
end

function Guide.read(core)
    local clock = core.platform:time()
    local cached = lastRead
    if
        cached
        and cached.core == core
        and cached.character == core.character
        and type(clock) == "number"
        and clock >= cached.at
        and clock < cached.at + readLife
    then
        return cached.rows, cached.context
    end
    local rows, context = Guide.readNow(core)
    lastRead = rows
            and type(clock) == "number"
            and { core = core, character = core.character, at = clock, rows = rows, context = context }
        or nil
    return rows, context
end

function Guide.readNow(core)
    local platform = core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    if not addon.isInteger(level, 1, 65535) then
        return nil
    end
    local at = platform:serverTime()
    local standings = {}
    for _, faction in ipairs(factions) do
        standings[faction.id] = addon.ReputationReader.faction(platform, faction.id, at)
    end
    local skills = {}
    local professions = addon.ProfileReader.professions(platform, 0)
    for _, row in ipairs(professions and professions.values or {}) do
        skills[row.id] = row.rank
    end
    local log = api.C_QuestLog
    local context = {
        level = level,
        skills = skills,
        fits = fitsClass(core),
        completed = function(id)
            return log ~= nil and platform:read(log.IsQuestFlaggedCompleted, id) == true
        end,
    }
    return Guide.plan(standings, context), context
end
