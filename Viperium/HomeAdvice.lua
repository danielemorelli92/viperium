local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local Advice = {}
addon.HomeAdvice = Advice

-- What Home proposes to the character when the guild has nothing for today.
-- The suggestions come from the Progressione services (zones, professions,
-- expeditions) and from the reputation guide; this file only words and
-- orders them.
Advice.sections = { "leveling", "professions", "gear", "extras", "reputations" }

local capped = 60
local primary = {
    [164] = true,
    [165] = true,
    [171] = true,
    [182] = true,
    [186] = true,
    [197] = true,
    [202] = true,
    [333] = true,
    [393] = true,
}
local secondary = { 129, 185, 356 }

local number = addon.grouped
Advice.number = number

function Advice.standingName(rank)
    local label = _G["FACTION_STANDING_LABEL" .. tostring(rank)]
    return type(label) == "string" and label or L.reputationStandings[rank] or ""
end

-- Parts that do not apply are false and leave no trace.
local function joined(parts)
    local shown = {}
    for _, part in ipairs(parts) do
        shown[#shown + 1] = part or nil
    end
    return table.concat(shown, " · ")
end

local function zoneName(platform, map)
    return map and (addon.NameCatalog.zoneName(platform, map) or L.rewardProfessionZones[map]) or nil
end

--- The zones to quest in, the best first: in the order of the rounds of Missioni
--- once they are known, so that the two pages name the same one.
function Advice.zones(core, snapshot)
    local rounds = core.tours and core.tours:zones()
    if not rounds then
        return snapshot and snapshot.zones or {}
    end
    local known, zones = {}, {}
    for _, zone in ipairs(snapshot and snapshot.zones or {}) do
        known[zone.id] = zone
    end
    for index, round in ipairs(rounds) do
        local own = known[round.id] or {}
        local zone = {
            kind = "zone",
            id = round.id,
            map = round.id,
            name = round.name,
            low = own.low,
            high = own.high,
            readyCount = 0,
            active = 0,
            available = 0,
        }
        for _, mission in ipairs(round.missions) do
            local count = mission.offered and "available" or mission.ready and "readyCount" or "active"
            zone[count] = zone[count] + 1
        end
        zones[index] = zone
    end
    return zones
end

--- What a zone to quest in has for the character, as a suggestion.
function Advice.zone(zone)
    local ready = zone.readyCount or 0
    local open = (zone.active or 0) + (zone.available or 0)
    local parts = {}
    if zone.low and zone.high then
        parts[1] = L.homeZoneLevels:format(zone.low, zone.high)
    end
    if ready > 0 then
        parts[#parts + 1] = ready == 1 and L.homeZoneReadyOne or L.homeZoneReady:format(ready)
    end
    if open > 0 then
        parts[#parts + 1] = open == 1 and L.homeZoneOpenOne or L.homeZoneOpen:format(open)
    elseif (zone.potential or 0) > 0 then
        parts[#parts + 1] = zone.potential == 1 and L.homeZonePotentialOne
            or L.homeZonePotential:format(zone.potential)
    end
    return {
        icon = "quest",
        title = display(zone.name),
        meta = joined(parts),
        page = "rewardExperience",
        target = zone,
    }
end

local function leveling(input, add)
    local snapshot = input.snapshot
    if input.level >= capped or not snapshot then
        return
    end
    for _, row in ipairs(snapshot.class or {}) do
        if row.unlock then
            -- Its guide, when there is one.
            local guided = input.classID and addon.ClassGuideQuests.find(input.classID, input.raceID, row.id)
            add({
                icon = "quest",
                title = L.homeClassQuest:format(display(row.name)),
                meta = L.activityUnlock:format(display(row.unlock)),
                page = guided and "classGuide" or "rewardExperience",
                target = guided and row.id or row,
            })
            break
        end
    end
    for index, zone in ipairs(input.zones or snapshot.zones or {}) do
        if index > 2 then
            break
        end
        add(Advice.zone(zone))
    end
end

-- The rank a character of this level can be expected to have.
local function lag(row, level)
    local profession = row.profession
    return math.min(300, level * 5) - (profession.rank or 0)
end

local function professionEntry(platform, row, step)
    local profession = row.profession
    local name = display(addon.GameNames.profession(profession.name))
    local entry = {
        icon = "crafting",
        page = "rewardRecipeMaterials",
        target = { id = row.id },
        title = name,
        chip = ("%d/%d"):format(profession.rank, profession.maximum),
        meta = L.homeProfessionNext,
    }
    if row.kind == "profession" then
        local zone = zoneName(platform, row.map or row.source and row.source.map)
        entry.title = L.homeProfessionRank:format(name)
        entry.meta = joined({
            row.questID and row.name and display(row.name) or false,
            row.source and row.source.npc and display(addon.GameNames.npc(row.source.npc)) or false,
            zone and display(zone) or false,
        })
    elseif step and step.kind == "gather" then
        -- Gathering has its own words and its own picture: the material, or
        -- the map of the zone.
        entry.gather = true
        entry.item, entry.map, entry.meta = step.item, step.map, step.text
    end
    return entry
end

local function professions(input, add)
    local snapshot, platform = input.snapshot, input.platform
    local rows = {}
    for _, row in ipairs(snapshot and snapshot.professions or {}) do
        rows[#rows + 1] = row
    end
    -- A rank to learn blocks every further point, so it comes first; then the
    -- profession furthest behind the character's level.
    table.sort(rows, function(a, b)
        local first = a.kind == "profession" and not a.locked
        local second = b.kind == "profession" and not b.locked
        if first ~= second then
            return first
        elseif (a.locked == true) ~= (b.locked == true) then
            return b.locked == true
        end
        local left, right = lag(a, input.level), lag(b, input.level)
        return left > right or (left == right and a.id < b.id)
    end)
    local shown = 0
    for _, row in ipairs(rows) do
        if shown == 2 then
            break
        elseif not row.locked then
            local step = row.kind ~= "profession" and input.nextStep and input.nextStep(row.id) or nil
            -- Only what this character can use or do now: a rank for a higher
            -- level and a craft it could not wear or eat stay in the guide.
            if not (step and (step.unusable or step.kind == "complete")) then
                shown = shown + 1
                add(professionEntry(platform, row, step))
            end
        end
    end
    -- Only a complete reading can say that a profession is missing.
    if not (snapshot and snapshot.hasProfessions and input.skills) then
        return
    end
    local learned = 0
    for id in pairs(input.skills) do
        learned = learned + (primary[id] and 1 or 0)
    end
    if learned < 2 and input.level >= 5 then
        add({
            icon = "crafting",
            title = learned == 0 and L.homeProfessionFirst or L.homeProfessionSecond,
            meta = L.homeProfessionLearn,
            page = "rewardRecipeMaterials",
        })
    end
    for _, id in ipairs(secondary) do
        if not input.skills[id] and input.level >= 10 then
            add({
                icon = "crafting",
                title = L.homeProfessionStart:format(L.homeSecondary[id]),
                meta = L.homeProfessionSecondary[id],
                page = "rewardRecipeMaterials",
            })
            break
        end
    end
end

local function questNames(quests)
    local names = {}
    for index = 1, math.min(2, #quests) do
        names[index] = display(quests[index].name)
    end
    local text = table.concat(names, ", ")
    if #quests == 3 then
        return L.homeDungeonMoreOne:format(text)
    end
    return #quests > 3 and L.homeDungeonMore:format(text, #quests - 2) or text
end

--- The quests of an expedition still to take and still to complete. Those
--- ready to hand in need no run and are left out.
function Advice.dungeonQuests(row)
    local take, complete, seen = {}, {}, {}
    for _, list in ipairs({ row.quests or {}, row.preparation or {} }) do
        for _, quest in ipairs(list) do
            if quest.name and not seen[quest.id or quest] then
                seen[quest.id or quest] = true
                local target = quest.source and take or complete
                target[#target + 1] = quest
            end
        end
    end
    return take, complete
end

-- The builds an item is for, named only when the character has two.
local function buildNames(item, dual)
    local names = {}
    for _, build in ipairs(dual and item.builds or {}) do
        names[#names + 1] = build.label
    end
    return names[2] and L.homeAnd:format(names[1], names[2]) or names[1]
end

--- The items of an expedition that improve at least one build, best first:
--- { id, name, build }. An item for a role without a build is left out.
function Advice.dungeonItems(row)
    local rows, loot = {}, row.loot
    for _, item in ipairs(loot and (loot.useful or loot.upgrades) or {}) do
        if item.kind ~= "role" then
            rows[#rows + 1] = {
                id = item.id,
                name = addon.GameNames.item(item.name),
                build = buildNames(item, loot.dual),
            }
        end
    end
    return rows
end

local function gear(input, add)
    local best = {}
    for _, row in ipairs(input.snapshot and input.snapshot.dungeons or {}) do
        local take, complete = Advice.dungeonQuests(row)
        local items = Advice.dungeonItems(row)
        -- An expedition with nothing for this character is not a suggestion.
        if #take + #complete + #items > 0 then
            best[#best + 1] = { row = row, take = take, complete = complete, items = items }
        end
    end
    table.sort(best, function(a, b)
        if a.row.priority ~= b.row.priority then
            return (a.row.priority or 0) > (b.row.priority or 0)
        end
        return tostring(a.row.name) < tostring(b.row.name)
    end)
    for index = 1, math.min(2, #best) do
        local value = best[index]
        local row, activity = value.row, value.row.activity
        add({
            icon = "dungeon",
            item = value.items[1] and value.items[1].id,
            title = display(row.name),
            chip = activity and activity.low and activity.high and L.homeZoneLevels:format(
                activity.low,
                activity.high
            ),
            meta = joined({
                #value.take > 0 and L.homeDungeonTake:format(questNames(value.take)),
                #value.complete > 0 and L.homeDungeonComplete:format(questNames(value.complete)),
            }),
            items = #value.items > 0 and value.items or nil,
            page = "activities",
            target = row,
        })
    end
end

-- An item to wear, never a reputation for its own sake: without an
-- improvement the subject stays out of Home and in its own page.
local function reputations(input, add)
    local gains, context = input.gains, input.context
    if not gains or not context then
        return
    end
    for index, row in ipairs(addon.ReputationGuide.upgrades(input.reputations or {}, context, gains)) do
        if index > 2 then
            break
        end
        local faction, comparison = row.status.faction, row.gain.comparison
        local vendor = row.reward.npc or faction.vendor and faction.vendor.npc
        local meta
        if row.unlocked then
            meta = vendor and L.homeRewardReady:format(addon.GameNames.npc(vendor)) or L.homeRewardReadyNow
        else
            meta = L.homeRewardMissing:format(Advice.standingName(row.reward.rank), number(row.missing))
        end
        add({
            icon = "tournaments",
            item = row.item,
            title = display(addon.GameNames.item(row.gain.name)),
            chip = comparison and (addon.ComparisonPresentation.gain(comparison)),
            chipStyle = "green",
            meta = joined({
                faction.name,
                row.gain.build and L.homeForBuild:format(row.gain.build) or false,
                meta,
            }),
            page = "reputations",
            target = { faction = faction.id, reward = row.reward },
        })
    end
end

--- What a special quest gives, in one line: the bag against the one worn, or
--- the use of the item.
function Advice.specialBenefit(row)
    local entry = row.special
    local text = L.specialQuests[entry.key].benefit
    if not row.worn then
        return text
    end
    local gain = row.worn == 0 and L.specialBagFree:format(entry.slots)
        or L.specialBagGain:format(entry.slots, row.worn)
    return text and L.signalListRow:format(gain, text) or gain
end

-- Quests that give a bigger bag, a tool, a toy or a companion. Only those
-- comfortable at this level: the others wait in Collezione.
local function extras(input, add)
    local shown = 0
    for _, row in ipairs(input.snapshot and input.snapshot.extras or {}) do
        if shown < 2 and (row.suited or row.active) then
            shown = shown + 1
            add({
                icon = "quest",
                item = row.special.item,
                title = display(row.name),
                chip = L.specialKinds[row.special.kind],
                meta = Advice.specialBenefit(row),
                page = "collection",
                target = row,
            })
        end
    end
end

local builders = {
    leveling = leveling,
    professions = professions,
    gear = gear,
    extras = extras,
    reputations = reputations,
}

-- Below the cap experience leads; at the cap what the raids need does.
local function sectionOrder(level)
    return level < capped and { "leveling", "professions", "gear", "extras", "reputations" }
        or { "gear", "reputations", "extras", "professions", "leveling" }
end

--- Up to `limit` suggestions, one of each section in turn, so a long section
--- never hides the others.
--- Returned grouped by section. input = { platform, level, snapshot, loading,
--- skills, reputations, context, gains, nextStep = function(skill) returning
--- a ProfessionStep, hidden = { [section] = true } }
function Advice.list(input, limit)
    local bySection, order = {}, sectionOrder(input.level)
    local visible = 0
    for _, id in ipairs(order) do
        local rows = {}
        bySection[id] = rows
        if not (input.hidden and input.hidden[id]) then
            visible = visible + 1
            builders[id](input, function(entry)
                entry.section = id
                rows[#rows + 1] = entry
            end)
        end
    end
    local result = {}
    local added = true
    while added and #result < limit do
        added = false
        for _, id in ipairs(order) do
            local entry = #result < limit and table.remove(bySection[id], 1)
            if entry then
                result[#result + 1], added = entry, true
            end
        end
    end
    -- Suggestions of one kind stay together, in the order of the first ones.
    local groups, position = {}, {}
    for index, entry in ipairs(result) do
        groups[entry.section] = groups[entry.section] or index
        position[entry] = index
    end
    table.sort(result, function(a, b)
        local first, second = groups[a.section], groups[b.section]
        return first < second or (first == second and position[a] < position[b])
    end)
    -- Nothing readable yet (or an unusual character): the expedition finder
    -- still works for everyone. A page with every section off stays empty.
    if #result == 0 and visible > 0 and not input.loading then
        result[1] = {
            section = "gear",
            icon = "dungeon",
            title = L.homeAnyDungeon,
            meta = L.homeAnyDungeonMeta,
            page = "activities",
            any = true,
        }
    end
    return result
end

--- Whether a list has nothing for this character, or only the finder.
function Advice.bare(rows)
    return rows[1] == nil or rows[1].any == true
end
