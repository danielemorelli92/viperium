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
            or source.title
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
                row.name = addon.NameCatalog.questName(platform, source.lead) or source.leadTitle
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
        row.source = { map = trainer[1], npc = trainer[2], estimate = id == 333 and maximum == 225 }
        row.map = trainer[1]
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
        rows[#rows + 1] = { recipe = recipe, materials = materials, score = score }
        if index % 8 == 0 then
            step()
        end
    end
    table.sort(rows, function(a, b)
        return a.score == b.score and a.recipe.id < b.recipe.id or a.score > b.score
    end)
    for index = #rows, 3, -1 do
        rows[index] = nil
    end
    return rows
end

local function farmRoute(options, skinning, level)
    if skinning then
        for _, option in ipairs(options) do
            for _, material in ipairs(option.materials) do
                local zone = leather[material.id]
                if
                    zone
                    and material.missing
                    and material.missing > 0
                    and skinning.rank >= zone[1]
                    and level >= zone[2]
                then
                    return {
                        item = material.id,
                        quantity = material.missing,
                        map = zone[3],
                        alternative = zone[4],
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
        if profession.rank >= profession.maximum then
            row = rankPlan(platform, profession, level)
        elseif gathering[id] or id == 356 then
            row = makeRow(profession, "gather", nil, 30)
            for _, route in ipairs(gathering[id] or {}) do
                if profession.rank >= route[1] then
                    row.map = route[2]
                end
            end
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
