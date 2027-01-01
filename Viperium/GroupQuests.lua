local _, addon = ...
local Catalog, Reader, Catalogue = addon.NameCatalog, addon.SignalReader, addon.DungeonCatalogue
local Activities, Names = addon.ActivityReader, addon.GameNames

-- The quests a group search can name, in sections. For a dungeon: the
-- journal quests of that dungeon, then the ones still to pick up for it;
-- the rest of the journal appears only when searched by name. For a request
-- for help: the group quests first, then the journal by zone.
local Quests = {}
addon.GroupQuests = Quests

local function finds(quest, key)
    return key == ""
        or Catalog.key(quest.name):find(key, 1, true) ~= nil
        or Catalog.key(quest.detail):find(key, 1, true) ~= nil
        or (quest.original ~= nil and Catalog.key(quest.original):find(key, 1, true) ~= nil)
end

local function byName(rows)
    table.sort(rows, function(a, b)
        local first, second = Catalog.key(a.name), Catalog.key(b.name)
        return first < second or (first == second and a.id < b.id)
    end)
    return rows
end

local function section(sections, title, rows)
    if #rows > 0 then
        sections[#sections + 1] = { title = title, rows = byName(rows) }
    end
end

local function ready(platform, id)
    local log = platform.api.C_QuestLog
    return platform:read(log and log.ReadyForTurnIn, id) == true
end

-- A journal quest as a row; `where` is its section in the journal.
local function journalRow(platform, quest)
    return {
        id = quest.id,
        name = quest.name,
        original = quest.original,
        where = quest.detail,
        ready = ready(platform, quest.id),
        objectives = Activities.objectives(platform, quest.id),
    }
end

--- The quests of the dungeon the character can pick up now, with who gives
--- them: { id, name, npc, map, pickup = true }.
function Quests.pickup(core, activity)
    local platform, rows = core.platform, {}
    local member = core.roster and core.roster.members[core.character]
    local level = core.groups:level()
    local log = platform.api.C_QuestLog
    if not member or not addon.SignalModel.level(level) or not log then
        return rows
    end
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local _, byKey = Catalogue.forActivities(platform, { activity })
    for _, id in ipairs(Catalogue.questIDs(byKey)) do
        if Catalogue.quest(id).objective then
            local offer = Activities.catalogueOffer(platform, id, member, level, faction)
            if offer and addon.QuestNeeds.met(platform, id) then
                rows[#rows + 1] =
                    { id = id, name = offer.name, npc = offer.npc, map = offer.map, pickup = true }
            end
        end
    end
    return rows
end

--- Sections { title, rows } for the dungeon `activity`. `chosen` holds the
--- names already picked, by quest ID: a pick from outside the dungeon stays
--- in sight. Returns nil and the reason when the journal cannot be read.
function Quests.dungeon(core, activity, query, chosen)
    local L, platform = addon.L, core.platform
    local journal, issue = Catalog.quests(platform)
    if not journal then
        return nil, issue
    end
    local key = Catalog.key(query)
    local match = Reader.dungeonMatcher(platform, { activity })
    local here, others, picked, seen = {}, {}, {}, {}
    for _, quest in ipairs(journal) do
        if not seen[quest.id] then
            seen[quest.id] = true
            if match(quest.id, quest.detail) then
                if finds(quest, key) then
                    here[#here + 1] = journalRow(platform, quest)
                end
            elseif key ~= "" and finds(quest, key) then
                others[#others + 1] = journalRow(platform, quest)
            elseif key == "" and chosen[quest.id] then
                picked[#picked + 1] = journalRow(platform, quest)
            end
        end
    end
    local pickup = {}
    for _, quest in ipairs(Quests.pickup(core, activity)) do
        if finds(quest, key) then
            pickup[#pickup + 1] = quest
        end
    end
    local sections = {}
    section(sections, L.groupQuestsHere, here)
    section(sections, L.groupQuestsPicked, picked)
    section(sections, L.groupQuestsPickup, pickup)
    section(sections, L.groupQuestsOthers, others)
    return sections
end

--- Sections for a request for help: any quest of the journal, the ones made
--- for a group first, then zone by zone from the current one.
function Quests.help(core, query)
    local L, platform = addon.L, core.platform
    local journal, issue = Catalog.quests(platform)
    if not journal then
        return nil, issue
    end
    local key = Catalog.key(query)
    local group, zones, order = {}, {}, {}
    for _, quest in ipairs(journal) do
        if finds(quest, key) then
            local row = journalRow(platform, quest)
            local known = Catalogue.quest(quest.id)
            if (known and known.objective) or (quest.group or 0) > 1 then
                group[#group + 1] = row
            else
                local zone = quest.detail or L.groupQuestsNoZone
                if not zones[zone] then
                    zones[zone], order[#order + 1] = {}, zone
                end
                row.where = nil
                table.insert(zones[zone], row)
            end
        end
    end
    local current = Catalog.zoneName(platform, Reader.zone(platform))
    table.sort(order, function(a, b)
        if (a == current) ~= (b == current) then
            return a == current
        end
        return a < b
    end)
    local sections = {}
    section(sections, L.groupQuestsGroup, group)
    for _, zone in ipairs(order) do
        section(sections, zone, zones[zone])
    end
    return sections
end

--- The second line of a row: what is left to do, or where to pick it up.
function Quests.note(platform, row)
    local L = addon.L
    if row.pickup then
        local npc = row.npc and Names.npc(row.npc)
        local zone = row.map and Catalog.zoneName(platform, row.map)
        return npc and zone and L.groupQuestsFrom:format(npc, zone) or npc or zone or ""
    end
    if row.ready then
        return L.groupQuestsReady
    end
    local parts = {}
    for _, objective in ipairs(row.objectives or {}) do
        if not objective.done and #parts < 2 then
            parts[#parts + 1] = Names.objective(row.id, objective.text)
        end
    end
    return #parts > 0 and table.concat(parts, " · ") or row.where or ""
end
