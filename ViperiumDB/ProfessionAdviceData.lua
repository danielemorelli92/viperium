local _, addon = ...
-- Trainers, rank gates and gathering zones, read by ProfessionAdvice.lua.

-- Skill line -> rank cap -> requirement, location and source. See docs/FOREVER-PROFESSIONS.md.
local ranks = {
    [185] = {
        [150] = { map = 1443, x = 26.2, y = 69.7, npc = "Wulan", item = 16072, title = "Expert Cookbook" },
        [225] = {
            map = 1446,
            x = 52.6,
            y = 28.1,
            npc = "Dirge Quikcleave",
            quest = 6610,
            title = "Clamlette Surprise",
            lead = 6611,
            leadTitle = "To Gadgetzan You Go!",
            level = 35,
            materials = { { 12207, 12 }, { 7974, 10 }, { 8932, 20 } },
        },
    },
    [129] = {
        [150] = {
            map = 1445,
            x = 36.5,
            y = 30.4,
            npc = "Balai Lok'Wein",
            item = 16084,
            title = "Expert First Aid – Under Wraps",
        },
        [225] = {
            map = 1417,
            x = 73.4,
            y = 36.8,
            npc = "Doctor Gregory Victor",
            quest = 6622,
            title = "Triage",
            lead = 6623,
            leadTitle = "Horde Trauma",
            level = 35,
        },
    },
    [356] = {
        [150] = {
            map = 1434,
            x = 27.4,
            y = 77.1,
            npc = "Old Man Heming",
            item = 16083,
            title = "Expert Fishing – The Bass and You",
            level = 20,
        },
        [225] = {
            map = 1445,
            x = 58.5,
            y = 60.0,
            npc = "Nat Pagle",
            quest = 6607,
            title = "Nat Pagle, Angler Extreme",
            lead = 6608,
            leadTitle = "You Too Good.",
            level = 35,
        },
    },
}

local trainers = {
    [171] = { { 1454, "Yelmak" }, { 1458, "Doctor Herbert Halsey" }, { 1435, "Rogvar" } },
    [164] = { { 1454, "Snarl" }, { 1454, "Saru Steelfury" }, { 1434, "Brikk Keencraft" } },
    [333] = { { 1454, "Godan" }, { 1442, "Hgarth" }, { 1418, "Annora" } },
    [202] = { { 1454, "Nogg" }, { 1454, "Roxxik" }, { 1446, "Buzzek Bracketswing" } },
    [182] = { { 1454, "Jandi" } },
    [165] = { { 1454, "Karolek" }, { 1456, "Una" }, { 1444, "Hahrana Ironhide" } },
    [186] = { { 1454, "Makaru" } },
    [393] = { { 1454, "Thuwd" } },
    [197] = { { 1454, "Magar" }, { 1458, "Josef Gregorian" }, { 1424, "Daryl Stack" } },
    [185] = { { 1454, "Zamja" } },
    [129] = { { 1454, "Arnok" } },
    [356] = { { 1454, "Lumak" } },
}

-- Horde trainers of the three capitals, plus the outposts of the rank routes:
-- name, UI map, x, y and the highest cap they train. From the tables of
-- docs/FOREVER-PROFESSIONS.md; in each list the first match is preferred.
local cityTrainers = {
    [171] = {
        { "Rogvar", 1435, 48.4, 55.7, 300 },
        { "Yelmak", 1454, 56.7, 33.3, 150 },
        { "Bena Winterhoof", 1456, 46.8, 33.5, 150 },
        { "Doctor Herbert Halsey", 1458, 47.7, 73.0, 225 },
    },
    [164] = {
        { "Brikk Keencraft", 1434, 29.0, 75.5, 300 },
        { "Saru Steelfury", 1454, 82.2, 23.1, 225 },
        { "Karn Stonehoof", 1456, 39.5, 55.4, 150 },
        { "James Van Brunt", 1458, 61.3, 30.1, 150 },
    },
    [333] = {
        { "Hgarth", 1442, 49.2, 57.2, 225 },
        { "Godan", 1454, 53.8, 38.4, 150 },
        { "Mot Dawnstrider", 1456, 44.8, 38.9, 150 },
        { "Lavinia Crowe", 1458, 62.3, 61.5, 150 },
    },
    [202] = {
        { "Buzzek Bracketswing", 1446, 52.3, 27.7, 300 },
        { "Roxxik", 1454, 76.0, 25.1, 225 },
        { "Franklin Lloyd", 1458, 76.0, 73.8, 150 },
    },
    [182] = {
        { "Jandi", 1454, 55.5, 39.7, 300 },
        { "Komin Winterhoof", 1456, 49.9, 39.9, 300 },
        { "Martha Alliestar", 1458, 54.2, 49.7, 300 },
    },
    [165] = {
        { "Hahrana Ironhide", 1444, 74.4, 43.1, 300 },
        { "Karolek", 1454, 62.8, 44.4, 150 },
        { "Una", 1456, 41.8, 42.7, 225 },
        { "Arthur Moore", 1458, 70.3, 57.8, 150 },
    },
    [186] = {
        { "Makaru", 1454, 73.1, 26.4, 300 },
        { "Brek Stonehoof", 1456, 34.6, 57.6, 300 },
        { "Brom Killian", 1458, 55.9, 37.1, 300 },
    },
    [393] = {
        { "Thuwd", 1454, 63.2, 45.3, 300 },
        { "Mooranta", 1456, 44.6, 42.9, 300 },
        { "Killian Hagey", 1458, 70.4, 59.1, 300 },
    },
    [197] = {
        { "Daryl Stack", 1424, 63.7, 20.8, 300 },
        { "Magar", 1454, 63.5, 50.0, 150 },
        { "Tepa", 1456, 44.3, 45.0, 150 },
        { "Josef Gregorian", 1458, 70.7, 30.3, 225 },
    },
    [185] = {
        { "Zamja", 1454, 57.5, 53.7, 150 },
        { "Aska Mistrunner", 1456, 51.0, 52.8, 150 },
        { "Eunice Burch", 1458, 62.3, 44.6, 150 },
    },
    [129] = {
        { "Arnok", 1454, 34.1, 84.4, 150 },
        { "Pand Stonebinder", 1456, 29.5, 21.4, 150 },
        { "Mary Edras", 1458, 73.5, 55.5, 150 },
    },
    [356] = {
        { "Lumak", 1454, 69.7, 29.3, 150 },
        { "Kah Mistrunner", 1456, 56.1, 46.9, 150 },
        { "Armand Cromwell", 1458, 81.0, 31.2, 150 },
    },
}

local function trainerRow(trainer, minimum, level, target)
    return {
        action = "trainer",
        minimum = minimum,
        level = level,
        target = target,
        source = { map = trainer[1], npc = trainer[2] },
    }
end

-- Cohort registry: skill ID -> optional locale label, final cap and routes
-- grouped by faction/current cap. Only documented rank unlocks go here.
-- Gates: docs/FOREVER-PROFESSIONS.md. Alliance Expert:
-- https://www.foreverdb.app/en/forever/spells/3538/blacksmithing
local rankRegistry = {
    -- Two bounded, source-backed Forever cohorts. Unknown gates do not imply eligibility.
    -- Alchimia; https://db.icy-veins.com/wow-forever/npcs/4611
    [171] = {
        cap = 300,
        ranks = {
            Horde = {
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 20,
                    target = 225,
                    source = { map = 1458, npc = "Doctor Herbert Halsey", npcID = 4611 },
                },
            },
        },
    },
    -- Sartoria; https://db.icy-veins.com/wow-forever/npcs/2399
    [197] = {
        cap = 300,
        ranks = {
            Horde = {
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 20,
                    target = 225,
                    source = { map = 1424, npc = "Daryl Stack", npcID = 2399 },
                },
            },
        },
    },
    -- Conciatura; https://db.icy-veins.com/wow-forever/npcs/3007
    [165] = {
        cap = 300,
        ranks = {
            Horde = {
                -- Journeyman 3104: https://db.icy-veins.com/wow-forever/npcs/3365
                [75] = {
                    action = "trainer",
                    minimum = 50,
                    level = 10,
                    target = 150,
                    source = { map = 1454, npc = "Karolek", npcID = 3365 },
                },
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 20,
                    target = 225,
                    source = { map = 1456, npc = "Una", npcID = 3007 },
                },
                -- Artisan 10662: https://db.icy-veins.com/wow-forever/npcs/11098
                [225] = {
                    action = "trainer",
                    minimum = 200,
                    level = 35,
                    target = 300,
                    source = { map = 1444, npc = "Hahrana Ironhide", npcID = 11098 },
                },
            },
        },
    },
    -- Ingegneria; https://db.icy-veins.com/wow-forever/npcs/11017
    [202] = {
        cap = 300,
        ranks = {
            Horde = {
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 20,
                    target = 225,
                    source = { map = 1454, npc = "Roxxik", npcID = 11017 },
                },
            },
        },
    },
    -- Incantamento; https://db.icy-veins.com/wow-forever/npcs/11074
    [333] = {
        cap = 300,
        ranks = {
            Horde = {
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 20,
                    target = 225,
                    source = { map = 1442, npc = "Hgarth", npcID = 11074 },
                },
            },
        },
    },
    -- Erboristeria; https://db.icy-veins.com/wow-forever/npcs/3404
    [182] = {
        cap = 300,
        ranks = {
            Horde = {
                [225] = {
                    action = "trainer",
                    minimum = 200,
                    level = 25,
                    target = 300,
                    source = { map = 1454, npc = "Jandi", npcID = 3404 },
                },
            },
        },
    },
    -- Estrazione; https://db.icy-veins.com/wow-forever/npcs/3357
    [186] = {
        cap = 300,
        ranks = {
            Horde = {
                [225] = {
                    action = "trainer",
                    minimum = 200,
                    level = 25,
                    target = 300,
                    source = { map = 1454, npc = "Makaru", npcID = 3357 },
                },
            },
        },
    },
    -- Scuoiatura; https://db.icy-veins.com/wow-forever/npcs/7088
    -- Expert cap in 1.60.1.71346: https://foreverdiff.com/spells/skinning-1240974/
    [393] = {
        cap = 300,
        ranks = {
            Horde = {
                -- Tradebook 2.0.3 observed skill 50; no level gate is listed.
                [75] = {
                    action = "trainer",
                    minimum = 50,
                    levelUnverified = true,
                    target = 150,
                    source = { map = 1454, npc = "Thuwd", npcID = 7088 },
                },
                [150] = {
                    action = "trainer",
                    minimum = 125,
                    level = 10,
                    target = 225,
                    source = { map = 1454, npc = "Thuwd", npcID = 7088 },
                },
                [225] = {
                    action = "trainer",
                    minimum = 200,
                    level = 25,
                    target = 300,
                    source = { map = 1454, npc = "Thuwd", npcID = 7088 },
                },
            },
        },
    },
    -- Cucina; https://questing.wiki/wow-forever/quests/6610/
    [185] = {
        cap = 300,
        ranks = {
            Horde = {
                -- https://www.wowhead.com/forever/npc=3026/aska-mistrunner
                [75] = {
                    action = "trainer",
                    minimum = 50,
                    target = 150,
                    levelUnverified = true,
                    source = { map = 1456, npc = "Aska Mistrunner", npcID = 3026 },
                },
                [150] = {
                    action = "book",
                    minimum = 125,
                    target = 225,
                    source = ranks[185][150],
                },
            },
            neutral = {
                [225] = {
                    action = "quest",
                    minimum = 225,
                    level = 35,
                    target = 300,
                    source = {
                        map = 1446,
                        npc = "Dirge Quikcleave",
                        npcID = 8125,
                        quest = 6610,
                        title = "Clamlette Surprise",
                    },
                },
            },
        },
    },
    -- Pesca; https://questing.wiki/wow-forever/quests/6607/
    [356] = {
        cap = 300,
        ranks = {
            Horde = {
                -- https://www.wowhead.com/forever/npc=3332/lumak
                [75] = {
                    action = "trainer",
                    minimum = 50,
                    target = 150,
                    levelUnverified = true,
                    source = { map = 1454, npc = "Lumak", npcID = 3332 },
                },
            },
            neutral = {
                [150] = {
                    action = "book",
                    minimum = 125,
                    level = ranks[356][150].level,
                    target = 225,
                    source = ranks[356][150],
                },
                [225] = {
                    action = "quest",
                    minimum = 225,
                    level = 35,
                    target = 300,
                    source = {
                        map = 1445,
                        npc = "Nat Pagle",
                        npcID = 12919,
                        quest = 6607,
                        title = "Nat Pagle, Angler Extreme",
                    },
                },
            },
        },
    },
    [164] = {
        cap = 300,
        ranks = {
            Horde = {
                [75] = trainerRow(trainers[164][1], 50, 10, 150),
                [150] = trainerRow(trainers[164][2], 125, 20, 225),
                [225] = trainerRow(trainers[164][3], 200, 35, 300),
            },
            Alliance = { [150] = trainerRow({ 1455, "Bengus Deepforge" }, 125, 20, 225) },
        },
    },
    [129] = {
        cap = 300,
        ranks = {
            Horde = {
                -- https://www.wowhead.com/forever/npc=3373/arnok
                [75] = {
                    action = "trainer",
                    minimum = 50,
                    target = 150,
                    levelUnverified = true,
                    source = { map = 1454, npc = "Arnok", npcID = 3373 },
                },
                [150] = { action = "book", minimum = 125, target = 225, source = ranks[129][150] },
                [225] = {
                    action = "quest",
                    minimum = 225,
                    level = ranks[129][225].level,
                    target = 300,
                    source = ranks[129][225],
                },
            },
        },
    },
}

-- The ranks of the primary professions that have no row of their own above:
-- the gates of docs/FOREVER-PROFESSIONS.md ("Rank gates for primary
-- professions") and a trainer of its tables, Orgrimmar first.
local gates = {
    crafting = { [75] = { 50, 10 }, [150] = { 125, 20 }, [225] = { 200, 35 } },
    gathering = { [75] = { 50 }, [150] = { 125, 10 }, [225] = { 200, 25 } },
}
for id, kind in pairs({
    [164] = "crafting",
    [165] = "crafting",
    [171] = "crafting",
    [197] = "crafting",
    [202] = "crafting",
    [333] = "crafting",
    [182] = "gathering",
    [186] = "gathering",
    [393] = "gathering",
}) do
    local entry = rankRegistry[id] or { cap = 300, ranks = {} }
    rankRegistry[id] = entry
    entry.ranks.Horde = entry.ranks.Horde or {}
    for cap, gate in pairs(gates[kind]) do
        if not entry.ranks.Horde[cap] then
            local found
            for _, row in ipairs(cityTrainers[id]) do
                if row[5] >= cap + 75 and (not found or row[2] == 1454 and found[1] ~= 1454) then
                    found = { row[2], row[1] }
                end
            end
            -- No outpost teaches the last Enchanting rank: Annora, in Uldaman.
            found = found or trainers[id][3]
            entry.ranks.Horde[cap] = trainerRow(found, gate[1], gate[2], cap + 75)
        end
    end
end

-- Material -> minimum practical Skinning and level, then representative farming maps.
local leather = {
    [2318] = { 1, 5, 1411, 1412 },
    [2319] = { 100, 18, 1413, 1424 },
    [4234] = { 150, 30, 1434, 1445 },
    [4304] = { 200, 40, 1444, 1446 },
    [8170] = { 250, 50, 1449, 1452 },
}

local gathering = {
    [393] = { { 1, 1411 }, { 100, 1413 }, { 150, 1434 }, { 200, 1444 }, { 250, 1449 } },
    [186] = { { 1, 1411 }, { 65, 1413 }, { 125, 1417 }, { 175, 1418 }, { 245, 1449 } },
    [182] = { { 1, 1411 }, { 70, 1413 }, { 125, 1417 }, { 185, 1434 }, { 230, 1444 }, { 270, 1449 } },
}

-- Merchants (and one quest giver) of the recipes: name, UI map, x, y. Places of
-- ForeverDB 2026.12.26.331, see REFERENCES.md, "ForeverDB".
local merchants = {
    { "Abigail Shiel", 1420, 61.0, 52.5 },
    { "Andrew Hilbert", 1421, 43.2, 40.7 },
    { "Apothecary Renferrel", 1421, 42.9, 40.9 },
    { "Balai Lok'Wein", 1445, 36.5, 30.5 },
    { "Bale", 1448, 34.7, 53.1 },
    { "Daniel Bartlett", 1458, 64.1, 37.9 },
    { "Dirge", 1446, 52.6, 28.1 },
    { "Gikkix", 1446, 66.6, 22.1 },
    { "Grimtak", 1411, 51.2, 42.6 },
    { "Jase Farlane", 1423, 70.8, 48.1 },
    { "Kania", 1451, 52.0, 39.7 },
    { "Keena", 1417, 74.0, 32.7 },
    { "Kelsey Yance", 1434, 28.2, 74.4 },
    { "Kireena", 1443, 51.0, 53.5 },
    { "Lorelae Wintersong", 1450, 48.2, 40.1 },
    { "Magnus Frostwake", 1422, 68.1, 77.5 },
    { "Meilosh", 1448, 65.0, 1.0 },
    { "Mishta", 1451, 49.9, 36.4 },
    { "Naal", 1456, 51.2, 52.8 },
    { "Nerrist", 1434, 32.6, 29.2 },
    { "Ogg'marr", 1445, 36.7, 31.0 },
    { "Sewa", 1456, 56.0, 47.2 },
    { "Shankys", 1454, 70.0, 29.8 },
    { "Sheendra Tallgrass", 1444, 74.5, 42.8 },
    { "Tari'qa", 1413, 51.7, 30.1 },
    { "Uthok", 1434, 31.5, 28.0 },
    { "Werg Thickblade", 1420, 83.2, 69.8 },
    { "Wulan", 1443, 26.2, 69.7 },
    { "Wunna Darkmane", 1412, 45.5, 61.7 },
    { "Xen'to", 1454, 57.7, 53.1 },
    { "Xizzer Fizzbolt", 1452, 60.8, 38.5 },
    { "Zansoa", 1411, 56.1, 73.4 },
    { "Zargh", 1413, 52.6, 29.8 },
}

addon.ProfessionAdviceData = {
    merchants = merchants,
    ranks = ranks,
    trainers = trainers,
    cityTrainers = cityTrainers,
    rankRegistry = rankRegistry,
    leather = leather,
    gathering = gathering,
}
