local _, addon = ...
local Advice = {}
addon.ProfessionAdvice = Advice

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
                    levelUnverified = true,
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
                    levelUnverified = true,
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
                -- Tradebook 2.0.3 observed skill 50; character level is unverified.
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
                    levelUnverified = true,
                    target = 225,
                    source = { map = 1454, npc = "Thuwd", npcID = 7088 },
                },
                [225] = {
                    action = "trainer",
                    minimum = 200,
                    levelUnverified = true,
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

-- A documented trainer as a map source, with the spot when it is known.
local function trainerPoint(row)
    return { npc = row[1], map = row[2], x = row[3], y = row[4] }
end

-- The trainer to send the player to for a cap: the one in their city (see
-- RewardRecipeMaterials.preferredCapital) when it teaches that cap, else the
-- documented source, with its coordinates. Books and quest givers have one
-- place only and are returned as they are.
function Advice.localTrainer(id, source, cap, capital)
    if type(source) ~= "table" or source.quest or source.item then
        return source
    end
    local documented
    for _, row in ipairs(cityTrainers[id] or {}) do
        documented = row[1] == source.npc and row or documented
    end
    for _, row in ipairs(cityTrainers[id] or {}) do
        if documented and row[2] == capital and addon.isInteger(cap, 1, row[5]) then
            return trainerPoint(row)
        end
    end
    return documented and trainerPoint(documented) or source
end

-- Where a trainer recipe is learned: its documented NPC when it has one,
-- else a trainer of its rank in the player's city, in Orgrimmar, or the
-- first that teaches the rank.
function Advice.recipeTrainer(id, skill, npc, capital)
    local cap = skill < 75 and 75 or skill < 150 and 150 or skill < 225 and 225 or 300
    local choice, weight
    for _, row in ipairs(cityTrainers[id] or {}) do
        local value
        if npc then
            value = row[1] == npc and 1
        elseif row[5] >= cap then
            value = row[2] == capital and 3 or row[2] == 1454 and 2 or 1
        end
        if value and (not weight or value > weight) then
            choice, weight = row, value
        end
    end
    return choice and trainerPoint(choice)
end

-- The trainer of the last rank, which no capital teaches for some
-- professions (Enchanting: Annora, inside Uldaman).
function Advice.seniorTrainer(id)
    local row = trainers[id] and trainers[id][3]
    return row and { map = row[1], npc = row[2] }
end

-- The highest cap a documented trainer teaches, nil when unknown.
function Advice.trainerCap(id, npc)
    for _, row in ipairs(cityTrainers[id] or {}) do
        if row[1] == npc then
            return row[5]
        end
    end
end

function Advice.rankEntry(id)
    return rankRegistry[id]
end

function Advice.rankRoute(id, maximum, faction)
    local entry = rankRegistry[id]
    if entry and (faction == "Horde" or faction == "Alliance") then
        local factionRoutes = entry.ranks[faction]
        local neutral = entry.ranks.neutral
        return (factionRoutes and factionRoutes[maximum]) or (neutral and neutral[maximum])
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
-- EG Link 71427 loot.json, blob 5045189f0e000f35f8fa700ad91e8424e359883a.
-- Observed node locations only; existing rank thresholds are unchanged.
local function gatheringRoute(id, rank)
    local selected
    for _, route in ipairs(gathering[id] or {}) do
        if rank >= route[1] then
            selected = route
        end
    end
    return selected
end

-- The representative gathering map for a Herbalism, Mining or Skinning rank.
function Advice.gatheringZone(id, rank)
    local route = addon.isInteger(rank, 1, 300) and gatheringRoute(id, rank)
    return route and route[2] or nil
end

function Advice.miningRoute(skill, faction)
    if
        faction ~= "Horde"
        or not skill
        or skill.id ~= 186
        or not addon.isInteger(skill.rank, 1, 300)
        or not addon.isInteger(skill.maximum, 1, 300)
        or skill.rank >= skill.maximum
    then
        return nil
    end
    local route = gatheringRoute(186, skill.rank)
    if route and route[2] == 1411 then
        return "rewardMiningCopper"
    elseif route and route[2] == 1413 then
        return "rewardMiningTin"
    end
end

local skillUpWeight = { optimal = 46, medium = 28, easy = 10 }

local function makeRow(profession, kind, name, priority)
    return {
        family = "profession",
        kind = kind,
        id = profession.id,
        profession = profession,
        goal = "profession",
        name = name or profession.name,
        priority = priority,
    }
end

local function rankPlan(platform, profession, level)
    local maximum, id = profession.maximum, profession.id
    if profession.rank ~= maximum then
        return
    end
    local source = ranks[id] and ranks[id][maximum]
    local row = makeRow(profession, "profession", nil, 106)
    if source then
        row.source, row.map, row.questID = source, source.map, source.quest
        row.name = (source.quest and addon.NameCatalog.questName(platform, source.quest))
            or (source.item and addon.NameCatalog.itemName(platform, source.item))
            or (source.quest and addon.GameNames.quest(source.quest, source.title))
            or addon.GameNames.item(source.title)
            or row.name
        row.requiredLevel = source.level
        local log = platform.api.C_QuestLog
        if log and source.quest then
            local active = platform:read(log.IsOnQuest, source.quest)
            local complete = platform:read(log.IsQuestFlaggedCompleted, source.quest)
            if complete == true and active ~= true then
                return
            end
            row.active = active == true
            if not row.active and source.lead and platform:read(log.IsOnQuest, source.lead) == true then
                row.nextQuestID, row.nextQuest = source.quest, row.name
                row.questID, row.active = source.lead, true
                row.name = addon.NameCatalog.questName(platform, source.lead)
                    or addon.GameNames.quest(source.lead, source.leadTitle)
            end
            row.ready = row.active and platform:read(log.ReadyForTurnIn, row.questID) == true
        end
    else
        local index = ({ [75] = 1, [150] = 2, [225] = 3 })[maximum]
        local choices = trainers[id]
        local trainer = index and choices and (choices[index] or choices[1])
        if not trainer then
            return
        end
        local materials = addon.RewardRecipeMaterials
        row.source = Advice.localTrainer(
            id,
            { map = trainer[1], npc = trainer[2] },
            maximum + 75,
            materials and materials.preferredCapital(platform)
        )
        row.source.estimate = id == 333 and maximum == 225
        row.map = row.source.map
        local isGatherer = gathering[id] ~= nil
        if id ~= 185 and id ~= 129 then
            row.requiredLevel = isGatherer and ({ 1, 10, 25 })[index] or ({ 10, 20, 35 })[index]
        end
    end
    if row.requiredLevel and level < row.requiredLevel then
        row.locked, row.priority = true, 28
    end
    return row
end

function Advice.guidedQuests(rows)
    local ids = {}
    for _, row in ipairs(rows or {}) do
        local source = row.source
        if source and source.quest then
            ids[source.quest] = true
            if source.lead then
                ids[source.lead] = true
            end
        end
    end
    return ids
end

function Advice.capture(platform, skill, recipes)
    local current = addon.ProfileReader.professions(platform, 0)
    for _, profession in ipairs(current and current.values or {}) do
        if profession.id == skill then
            return { rank = profession.rank, maximum = profession.maximum, recipes = recipes }
        end
    end
end

local function materialsFor(recipe, stock)
    local rows, reserved, missing = {}, {}, 0
    local slots = recipe.materials
    if not slots then
        return rows, nil
    end
    for _, slot in ipairs(slots) do
        local best
        for _, option in ipairs(slot.options) do
            if not option.currency then
                local count = stock(option.id)
                local left = count and math.max(0, count - (reserved[option.id] or 0))
                local short = left and math.max(0, slot.quantity - left)
                if not best or (short or math.huge) < (best.missing or math.huge) then
                    best = { id = option.id, need = slot.quantity, missing = short }
                end
            end
        end
        if not best then
            return rows, nil
        end
        reserved[best.id] = (reserved[best.id] or 0) + best.need
        rows[#rows + 1] = best
        missing = missing and best.missing and (missing + best.missing) or nil
    end
    return rows, missing
end

local function craftOptions(platform, snapshot, step)
    local rows, counts = {}, {}
    local api = platform.api
    local function stock(id)
        if counts[id] == nil then
            local count = platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, id, false)
            counts[id] = addon.isInteger(count, 0, 10000000) and count or false
        end
        return counts[id] or nil
    end
    for index, recipe in ipairs(snapshot.recipes) do
        local materials, missing = materialsFor(recipe, stock)
        local score = skillUpWeight[recipe.difficulty]
        score = score + (missing == 0 and 24 or 0) - math.min(20, missing or 20)
        rows[#rows + 1] = {
            recipe = recipe,
            materials = materials,
            score = score,
            availabilityKnown = missing ~= nil,
        }
        if index % 8 == 0 then
            step()
        end
    end
    table.sort(rows, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        if a.availabilityKnown ~= b.availabilityKnown then
            return a.availabilityKnown
        end
        return a.recipe.id < b.recipe.id
    end)
    for index = #rows, 3, -1 do
        rows[index] = nil
    end
    return rows
end

function Advice.leatherFarmMaps(materialID, skinning, level)
    local zone = leather[materialID]
    if zone and skinning and skinning.rank >= zone[1] and level and level >= zone[2] then
        return zone[3], zone[4]
    end
end

local function farmRoute(options, skinning, level)
    if skinning then
        for _, option in ipairs(options) do
            for _, material in ipairs(option.materials) do
                local map, alternative = Advice.leatherFarmMaps(material.id, skinning, level)
                if map and material.missing and material.missing > 0 then
                    return {
                        item = material.id,
                        quantity = material.missing,
                        map = map,
                        alternative = alternative,
                    }
                end
            end
        end
    end
end

function Advice.plan(platform, observed, level, faction, step)
    local snapshot = addon.ProfileReader.professions(platform, 0, nil, true)
    local professions = snapshot and snapshot.values or {}
    local rows, bySkill = {}, {}
    if faction ~= "Horde" then
        return rows, snapshot ~= nil
    end
    for _, profession in ipairs(professions) do
        bySkill[profession.id] = profession
    end
    for _, profession in ipairs(professions) do
        local id = profession.id
        local row
        -- No gathering route from an unreadable Mining rank.
        local unreadable = id == 186
            and (
                not addon.isInteger(profession.rank, 1, 300)
                or not addon.isInteger(profession.maximum, 1, 300)
            )
        if unreadable then
            row = nil
        elseif profession.rank >= profession.maximum then
            row = rankPlan(platform, profession, level)
        elseif gathering[id] or id == 356 then
            row = makeRow(profession, "gather", nil, 30)
            local route = gatheringRoute(id, profession.rank)
            row.map = route and route[2]
        elseif trainers[id] then
            row = makeRow(profession, "craft", nil, 25)
            local capture = observed and observed[id]
            if capture and capture.rank == profession.rank and capture.maximum == profession.maximum then
                row.options = craftOptions(platform, capture, step)
                local best = row.options[1]
                if best then
                    row.priority, row.product = 73, best.recipe.item
                    if id == 165 then
                        row.farm = farmRoute(row.options, bySkill[393], level)
                        row.map = row.farm and row.farm.map
                    end
                end
            end
        end
        if row then
            rows[#rows + 1] = row
        end
        step()
    end
    return rows, snapshot ~= nil
end
