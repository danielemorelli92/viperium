local _, addon = ...
local Reader = {}
addon.ActivityReader = Reader

local function questDatabase(api)
    return type(api.LibQuestieDB) == "table" and api.LibQuestieDB.Quest
end

function Reader.isClassQuest(platform, id, class)
    local database = questDatabase(platform.api)
    local mask = type(database) == "table" and platform:read(database.requiredClasses, id)
    return addon.isInteger(class, 1, 16) and mask == 2 ^ (class - 1)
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

function Reader.rewards(platform, id, kind)
    local api = platform.api
    local getItem, getCount = api.GetQuestLogRewardInfo, api.GetNumQuestLogRewards
    if kind == "choice" then
        getItem, getCount = api.GetQuestLogChoiceInfo, api.GetNumQuestLogChoices
    end
    local count = platform:read(getCount, id)
    local rewards = {}
    if not addon.isInteger(count, 1, 32) or type(getItem) ~= "function" then
        return rewards
    end
    for index = 1, count do
        local ok, _, _, _, _, usable, item = pcall(getItem, index, id)
        item = ok and platform:plain(item)
        if addon.Profile.id(item) and platform:plain(usable) ~= false then
            rewards[#rewards + 1] = item
        end
    end
    return rewards
end

function Reader.chainTarget(platform, id, match)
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
            or platform:read(api.C_QuestLog.IsQuestFlaggedCompleted, nextID) ~= false
            or platform:read(api.C_QuestLog.IsOnQuest, nextID) ~= false
        then
            break
        end
        seen[nextID], id = true, nextID
        local dungeon, unlock = match(id), Reader.unlock(platform, id)
        if dungeon or unlock then
            return dungeon, unlock
        end
    end
end
