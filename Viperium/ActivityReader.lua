local _, addon = ...
local Catalogue = addon.DungeonCatalogue
local Data = addon.QuestData
local Reader = {}
addon.ActivityReader = Reader

local classes, direct = {}, { [0] = {} }
for class, rows in pairs(Data.classes) do
    direct[class] = {}
    for _, id in ipairs(rows) do
        classes[id] = class
    end
end
for id, quest in pairs(Data.quests) do
    if quest.recommend then
        local ids = direct[quest.class or 0]
        ids[#ids + 1] = id
    end
end
for _, ids in pairs(direct) do
    table.sort(ids)
end

function Reader.configured(id)
    return Catalogue.quest(id) or Data.quests[id]
end

function Reader.directLists(class)
    return direct[0], direct[class]
end

local function questDatabase(api)
    return type(api.LibQuestieDB) == "table" and api.LibQuestieDB.Quest
end

function Reader.isClassQuest(platform, id, class)
    local configured = Reader.configured(id)
    local indexed = configured and configured.class or classes[id]
    if indexed then
        return indexed == class
    end
    local database = questDatabase(platform.api)
    local mask = type(database) == "table" and platform:read(database.requiredClasses, id)
    return addon.isInteger(class, 1, 16) and mask == 2 ^ (class - 1)
end

function Reader.area(platform, id)
    local api = platform.api
    local database = questDatabase(api)
    local area = type(database) == "table" and platform:read(database.zoneOrSort, id)
    local name = addon.Profile.id(area) and api.C_Map and platform:read(api.C_Map.GetAreaInfo, area)
    return addon.Profile.validText(name, 110) and name or nil
end

local function allowsMask(mask, id)
    return not addon.isInteger(mask, 1, 4294967295)
        or not addon.isInteger(id, 1, 32)
        or math.floor(mask / 2 ^ (id - 1)) % 2 == 1
end

local function eligible(platform, database, id, member, level)
    local minimum = platform:read(database.requiredLevel, id)
    local maximum = platform:read(database.requiredMaxLevel, id)
    return (not addon.SignalModel.level(minimum) or level >= minimum)
        and (not addon.SignalModel.level(maximum) or level <= maximum)
        and allowsMask(platform:read(database.requiredClasses, id), member.classID)
        and allowsMask(platform:read(database.requiredRaces, id), member.raceID)
end

local function completed(platform, id)
    return addon.Profile.id(id) and platform:read(platform.api.C_QuestLog.IsQuestFlaggedCompleted, id) == true
end

local function prerequisites(platform, all, any)
    if type(all) == "table" then
        for index = 1, #all do
            if index > 32 or not completed(platform, platform:plain(all[index])) then
                return false
            end
        end
    end
    if type(any) == "table" and #any > 0 then
        for index = 1, math.min(64, #any) do
            if completed(platform, platform:plain(any[index])) then
                return true
            end
        end
        return false
    end
    return true
end

local function raceAllowed(quest, race)
    if not quest.races then
        return true
    end
    for _, id in ipairs(quest.races) do
        if id == race then
            return true
        end
    end
    return false
end

local function catalogueEligible(quest, member, level, faction)
    return level >= quest.minimum
        and (not quest.maximum or level <= quest.maximum)
        and (not quest.faction or quest.faction == faction)
        and (not quest.class or quest.class == member.classID)
        and raceAllowed(quest, member.raceID)
end

function Reader.dungeonSteps(platform, key, questID, member, level, faction)
    local names, seen = {}, {}
    local catalogue, log = addon.DungeonCatalogue, platform.api.C_QuestLog
    for _, id in ipairs(catalogue.nextQuests(key, questID)) do
        local quest = catalogue.quest(id)
        if
            not seen[id]
            and catalogueEligible(quest, member, level, faction)
            and log
            and not completed(platform, id)
        then
            names[#names + 1] = addon.NameCatalog.questName(platform, id)
                or addon.GameNames.quest(id, quest.name)
            seen[id] = true
        end
    end
    return names
end

local function catalogueRequirements(platform, quest, log)
    for _, id in ipairs(quest.active or {}) do
        if platform:read(log.IsOnQuest, id) ~= true then
            return false
        end
    end
    for _, id in ipairs(quest.excluded or {}) do
        if
            platform:read(log.IsOnQuest, id) ~= false
            or platform:read(log.IsQuestFlaggedCompleted, id) ~= false
        then
            return false
        end
    end
    return prerequisites(platform, quest.all, quest.any)
end

--- The objectives of a quest in the log as the game words them, with the
--- counts done and needed when it has any.
function Reader.objectives(platform, id)
    local log = platform.api.C_QuestLog
    local rows = platform:read(log and log.GetQuestObjectives, id)
    local objectives = {}
    for index = 1, type(rows) == "table" and math.min(#rows, 8) or 0 do
        local row = rows[index]
        local text = type(row) == "table" and platform:plain(row.text)
        if addon.Profile.validText(text, 200) then
            local have, need = platform:plain(row.numFulfilled), platform:plain(row.numRequired)
            local counted = addon.isInteger(have, 0, 1000000) and addon.isInteger(need, 1, 1000000)
            objectives[#objectives + 1] = {
                text = text,
                done = platform:plain(row.finished) == true,
                have = counted and math.min(have, need) or nil,
                need = counted and need or nil,
            }
        end
    end
    return #objectives > 0 and objectives or nil
end

function Reader.canSuggest(platform, offer, member, level, faction)
    local log = platform.api.C_QuestLog
    if
        not log
        or platform:read(log.IsOnQuest, offer.id) ~= false
        or platform:read(log.IsQuestFlaggedCompleted, offer.id) ~= false
    then
        return false
    end
    if offer.source == "npc" then
        return true
    end
    local configured = offer.zoneFact or Reader.configured(offer.id)
    if configured then
        return catalogueEligible(configured, member, level, faction)
            and catalogueRequirements(platform, configured, log)
    end
    local database = questDatabase(platform.api)
    return type(database) ~= "table"
        or (
            eligible(platform, database, offer.id, member, level)
            and prerequisites(
                platform,
                platform:read(database.preQuestGroup, offer.id),
                platform:read(database.preQuestSingle, offer.id)
            )
        )
end

function Reader.catalogueOffer(platform, id, member, level, faction)
    local quest = Reader.configured(id)
    local standalone = Catalogue.quest(id) == nil
    if not catalogueEligible(quest, member, level, faction) then
        return nil, false
    end
    if standalone then
        local preferredLevel = quest.level or quest.minimum
        if not quest.class and level > preferredLevel + 12 then
            return nil, false
        end
        local goals = quest.spells or quest.goal
        if goals then
            local _, known = Reader.staticUnlock(platform, goals)
            if known and not (quest.reward or quest.choice) then
                return nil, true
            end
        end
    end
    local offer =
        { id = id, source = "catalogue", map = quest.map, npc = quest.npc, progression = standalone }
    if Reader.canSuggest(platform, offer, member, level, faction) then
        offer.name = addon.NameCatalog.questName(platform, id) or addon.GameNames.quest(id, quest.name)
        return offer, true
    end
    return nil, true
end

local function offers(platform, rows, zone, source, npc, limit)
    if type(rows) ~= "table" then
        return
    end
    local result, seen = {}, {}
    for index = 1, math.min(#rows, limit) do
        local row = platform:plain(rows[index])
        if type(row) == "table" then
            local id = platform:plain(row.questID)
            local name = platform:plain(source == "npc" and row.title or row.questName)
            local relevant = source == "npc" and platform:plain(row.isIgnored) ~= true
                or source == "map"
                    and platform:plain(row.isQuestStart) == true
                    and platform:plain(row.isHidden) == false
                    and platform:plain(row.inProgress) == false
            if relevant and addon.Profile.id(id) and not seen[id] and addon.Profile.validText(name, 160) then
                local map = source == "map" and platform:plain(row.startMapID)
                result[#result + 1] = {
                    id = id,
                    name = addon.GameNames.quest(id, name),
                    source = source,
                    map = addon.Profile.id(map) and map or zone,
                    npc = npc,
                    trivial = platform:plain(row.isTrivial) == true,
                    daily = platform:plain(row.isDaily) == true,
                    meta = platform:plain(row.isMeta) == true,
                }
                seen[id] = true
            end
        end
    end
    return result
end

function Reader.mapOffers(platform, zone)
    local quests = platform.api.C_QuestLine
    if quests and addon.Profile.id(zone) then
        return offers(platform, platform:read(quests.GetAvailableQuestLines, zone), zone, "map", nil, 96)
    end
end

function Reader.npcOffers(platform, zone)
    local api = platform.api
    local gossip = api.C_GossipInfo
    if gossip and addon.Profile.id(zone) then
        local npc = platform:read(api.UnitName, "npc")
        npc = addon.Profile.validText(npc, 100) and npc or nil
        return offers(platform, platform:read(gossip.GetAvailableQuests), zone, "npc", npc, 24)
    end
end

function Reader.followUp(platform, completedID)
    local reviewed = Data.quests[completedID]
    local nextQuest = reviewed and Data.quests[reviewed.next]
    if nextQuest then
        return {
            id = reviewed.next,
            name = addon.NameCatalog.questName(platform, reviewed.next)
                or addon.GameNames.quest(reviewed.next, nextQuest.name),
            source = "chain",
            map = nextQuest.map,
            npc = nextQuest.npc,
        }
    end
    local database = questDatabase(platform.api)
    local id = type(database) == "table" and platform:read(database.nextQuestInChain, completedID)
    if addon.Profile.id(id) and id ~= completedID then
        local title = addon.NameCatalog.questName(platform, id)
            or addon.GameNames.quest(id, platform:read(database.name, id))
        if addon.Profile.validText(title, 160) then
            local lines = platform.api.C_QuestLine
            local data = lines and platform:read(lines.GetQuestLineInfo, id)
            local map = type(data) == "table" and platform:plain(data.startMapID)
            return { id = id, name = title, source = "chain", map = addon.Profile.id(map) and map or nil }
        end
    end
end

function Reader.unlock(platform, id)
    local api = platform.api
    local system, book = api.C_QuestInfoSystem, api.C_SpellBook
    local enum = api.Enum
    local kinds, banks = enum and enum.QuestCompleteSpellType, enum and enum.SpellBookSpellBank
    if not system or not book or not banks or banks.Player == nil then
        return
    end
    local spells = platform:read(system.GetQuestRewardSpells, id)
    local alreadyKnown = false
    for index = 1, math.min(type(spells) == "table" and #spells or 0, 12) do
        local spell = platform:plain(spells[index])
        if addon.Profile.id(spell) then
            local info = platform:read(system.GetQuestRewardSpellInfo, id, spell)
            if type(info) == "table" then
                local kind, name = platform:plain(info.type), platform:plain(info.name)
                local learns = (kinds and kind ~= nil and (kind == kinds.Ability or kind == kinds.Spell))
                    or (
                        (not kind or (kinds and kind == kinds.LegacyBehavior))
                        and platform:plain(info.isSpellLearned) == true
                    )
                if
                    learns
                    and addon.Profile.validText(name, 128)
                    and platform:plain(info.isBoostSpell) ~= true
                    and platform:plain(info.isTradeskill) ~= true
                    and platform:plain(info.isTradeskillSpell) ~= true
                then
                    local known = platform:read(book.IsSpellInSpellBook, spell, banks.Player, true)
                    if known == false then
                        return name
                    end
                    alreadyKnown = alreadyKnown or known == true
                end
            end
        end
    end
    return nil, alreadyKnown
end

function Reader.staticUnlock(platform, spells)
    local api = platform.api
    local enum, book = api.Enum, api.C_SpellBook
    local bank = enum and enum.SpellBookSpellBank and enum.SpellBookSpellBank.Player
    if not spells or not book or bank == nil then
        return nil, false
    end
    local knownAll = true
    for _, id in ipairs(spells) do
        local known = platform:read(book.IsSpellInSpellBook, id, bank, true)
        knownAll = knownAll and known == true
        if known == false then
            local name = api.C_Spell and platform:read(api.C_Spell.GetSpellName, id)
            if addon.Profile.validText(name, 128) then
                return name, false
            end
        end
    end
    return nil, knownAll
end

function Reader.rewards(platform, id, kind, staticOnly)
    local api = platform.api
    local getItem, getCount = api.GetQuestLogRewardInfo, api.GetNumQuestLogRewards
    if kind == "choice" then
        getItem, getCount = api.GetQuestLogChoiceInfo, api.GetNumQuestLogChoices
    end
    local count = not staticOnly and platform:read(getCount, id)
    local rewards = {}
    local read = false
    if addon.isInteger(count, 1, 32) and type(getItem) == "function" then
        for index = 1, count do
            local ok, _, _, _, _, usable, item = pcall(getItem, index, id)
            item = ok and platform:plain(item)
            if addon.Profile.id(item) then
                read = true
                if platform:plain(usable) ~= false then
                    rewards[#rewards + 1] = item
                end
            end
        end
    end
    local configured = Reader.configured(id)
    if not read and configured and configured[kind] then
        return configured[kind]
    end
    return rewards
end

function Reader.chainTarget(platform, id, match, member, level)
    local api = platform.api
    local database = questDatabase(api)
    local nextQuest = type(database) == "table" and database.nextQuestInChain
    if type(nextQuest) ~= "function" then
        return
    end
    local seen = { [id] = true }
    for _ = 1, 6 do
        local nextID = platform:read(nextQuest, id)
        if
            not addon.Profile.id(nextID)
            or seen[nextID]
            or not eligible(platform, database, nextID, member, level)
            or platform:read(api.C_QuestLog.IsQuestFlaggedCompleted, nextID) ~= false
            or platform:read(api.C_QuestLog.IsOnQuest, nextID) ~= false
        then
            break
        end
        seen[nextID], id = true, nextID
        local dungeon, unlock = match(id, Reader.area(platform, id)), Reader.unlock(platform, id)
        if dungeon or unlock then
            return dungeon, unlock
        end
    end
end
