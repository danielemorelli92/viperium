local _, addon = ...
-- What a quest asks before it is offered, besides the level and the quests
-- finished before it: a standing, the rank of a profession, another quest in
-- the journal, a dungeon entered once. The facts are in QuestNeedsData.lua;
-- here they become what this character still misses, in words.
local Needs = {}
addon.QuestNeeds = Needs

local Data = addon.QuestNeedsData
local display = addon.Widgets.display
-- Where each reaction starts, and the names of the two the guide has no page for.
local floors = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local factions = { [270] = "Zandalar Tribe", [910] = "Brood of Nozdormu" }

-- The dungeons this character has been in, kept in its saved record.
local entered = {}

--- Called with the saved record of the character and the dungeon it is in.
function Needs.remember(record, key)
    if type(record.dungeonsEntered) ~= "table" then
        record.dungeonsEntered = {}
    end
    entered = record.dungeonsEntered
    if key then
        entered[key] = true
    end
end

local function finished(platform, id)
    local log = platform.api.C_QuestLog
    return log ~= nil and platform:read(log.IsQuestFlaggedCompleted, id) == true
end

-- The wings of one dungeon count as one. Before the addon kept them, a quest
-- finished inside tells it too.
local function visited(platform, key)
    local Model = addon.DungeonLootModel
    local function same(other)
        return other == key or Model.together(other, key)
    end
    local current = Model.current(platform)
    if current and same(current) then
        return true
    end
    for other in pairs(entered) do
        if same(other) then
            return true
        end
    end
    for id, quest in pairs(addon.DungeonData.quests) do
        if
            quest.objective
            and #quest.dungeons == 1
            and same(quest.dungeons[1])
            and finished(platform, id)
        then
            return true
        end
    end
    return false
end

local readers = {}

function readers.standing(platform, need)
    local L, Advice = addon.L, addon.HomeAdvice
    local id, points = need[1], need[2]
    local faction = addon.ReputationGuide.faction(id)
    local row = addon.ReputationReader.faction(platform, id, 0)
    local now = row and row.standing or faction and faction.initial and faction.initial.standing or 0
    if now >= points then
        return nil
    end
    local rank = 1
    for index, floor in ipairs(floors) do
        rank = points >= floor and index or rank
    end
    local name = row and row.name or faction and faction.name or factions[id] or ""
    return {
        kind = "standing",
        title = L.itemStepStanding:format(Advice.standingName(rank), display(name)),
        meta = row and L.howToStandingNow:format(Advice.standingName(row.rank)) or nil,
        faction = faction and id or nil,
    }
end

function readers.skill(platform, need)
    local L = addon.L
    local read = addon.ProfileReader.professions(platform, 0)
    if type(read) ~= "table" or type(read.values) ~= "table" then
        return nil
    end
    local own
    for _, row in ipairs(read.values) do
        own = row.id == need[1] and row.rank or own
    end
    if own and own >= need[2] then
        return nil
    end
    local name = L.professionNames[need[1]]
    return {
        kind = "skill",
        title = need[2] > 1 and L.itemStepProfession:format(name, need[2])
            or L.questNeedProfession:format(name),
        meta = own and L.howToRankNow:format(own) or nil,
    }
end

readers["with"] = function(platform, need)
    if finished(platform, need) or addon.Navigation.questStage(platform, need) then
        return nil
    end
    local lead = addon.QuestLead.read(platform, need, nil, nil, true)
    return { kind = "with", title = lead.title, meta = lead.meta, quest = need }
end

function readers.visit(platform, need)
    if visited(platform, need) then
        return nil
    end
    -- Any wing will do: the name is the one of the whole dungeon.
    local name = addon.DungeonCatalogue.name(platform, need):gsub("%s*%b()$", "")
    return {
        kind = "visit",
        title = addon.L.questNeedVisit:format(display(name)),
        meta = addon.L.questNeedVisitHow,
        dungeon = need,
    }
end

local order = { "standing", "skill", "with", "visit" }

--- What the character still misses for the giver to offer the quest: a list of
--- { kind, title, meta?, faction?, quest?, dungeon? }, empty when nothing is
--- known to be missing, or when the quest is already taken or done.
function Needs.read(platform, id)
    local facts, list = Data[id], {}
    if not facts or finished(platform, id) or addon.Navigation.questStage(platform, id) then
        return list
    end
    for _, name in ipairs(order) do
        list[#list + 1] = facts[name] and readers[name](platform, facts[name]) or nil
    end
    return list
end

--- Whether the giver offers it, as far as it is known.
function Needs.met(platform, id)
    return not Data[id] or #Needs.read(platform, id) == 0
end

--- Whether something comes before the quest can be taken. `waits` says what: this
--- one is asked for every quest of every reputation at once.
function Needs.blocked(platform, id)
    if Data[id] then
        return Needs.waits(platform, id) ~= nil
    end
    return not (
        addon.ItemSources.free(platform, id)
        or finished(platform, id)
        or addon.Navigation.questStage(platform, id)
    )
end

--- What comes before the quest can be taken, in words: the first need or the
--- quest to do first. Nil when nothing does, or when it is taken or done.
function Needs.waits(platform, id)
    if finished(platform, id) or addon.Navigation.questStage(platform, id) then
        return nil
    end
    local need = Needs.read(platform, id)[1]
    if need then
        return need.title
    end
    local first, count = addon.ItemSources.nextQuest(platform, id)
    return count > 0 and (addon.QuestLead.name(platform, first) or addon.L.questUnnamed) or nil
end
