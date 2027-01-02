local _, addon = ...
-- What the documents say of the professions: where a rank and a recipe are
-- learned, the zone that raises a gathering one; and the plan of Home, one row
-- for each profession of the character (`Advice.plan`).
local Advice = {}
addon.ProfessionAdvice = Advice

-- The facts are in ViperiumDB/ProfessionAdviceData.lua.
local Data = addon.ProfessionAdviceData
local ranks = Data.ranks
local trainers = Data.trainers
local cityTrainers = Data.cityTrainers
local rankRegistry = Data.rankRegistry
local leather = Data.leather
local gathering = Data.gathering

-- A documented trainer as a map source, with the spot when it is known.
local function trainerPoint(row)
    return { npc = row[1], map = row[2], x = row[3], y = row[4] }
end

local merchants
--- The place of a recipe's merchant by name, nil when it is not known.
function Advice.merchant(npc)
    if not merchants then
        merchants = {}
        for _, row in ipairs(Data.merchants) do
            merchants[row[1]] = row
        end
    end
    local row = npc and merchants[npc]
    if row then
        return trainerPoint(row)
    end
    local known = npc and addon.RewardRecipeMaterials.merchantNamed(npc)
    return known and { npc = npc, map = known.map, x = known.x * 100, y = known.y * 100 } or nil
end

--- `source` { map, npc, x?, y? } with the exact spot of its merchant, when it
--- has none of its own and the merchant is known to stand on that map. For a
--- creature that stands in many places `area` is its key in ItemSources.
function Advice.located(source)
    local spot = type(source) == "table" and not source.x and not source.quest and Advice.merchant(source.npc)
    if not spot or source.map and source.map ~= spot.map then
        -- A creature stands in many places: the one with most of them.
        local area = type(source) == "table"
            and not source.x
            and not source.quest
            and addon.ItemSources.area(source.npc, source.map)
        if not area then
            return source
        end
        local placed = addon.copy(source)
        placed.area, placed.x, placed.y = area.key, area.x, area.y
        return placed
    end
    local placed = addon.copy(source)
    placed.map, placed.x, placed.y = spot.map, spot.x, spot.y
    return placed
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
