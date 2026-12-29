-- What the tests of the groups share: a member whose client knows zone, journal and
-- activities, a search of his and what is known of it.
local addon, equal = ...
local Groups = {}

function Groups.player(world, name, order, level, zone, quests, mapped)
    local fixture = world:player(name, order)
    local core = world:connect(fixture)
    fixture.level, fixture.presence = level, 1
    local api = core.platform.api
    api.UnitLevel = function()
        return fixture.level
    end
    api.C_Map = {
        GetBestMapForUnit = function()
            return fixture.zone
        end,
        GetMapInfo = function(id)
            return { name = id == 10 and "Mulgore" or "Durotar", mapType = 3 }
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #fixture.quests
        end,
        GetInfo = function(index)
            local id = fixture.quests[index]
            return {
                questID = id,
                title = "Missione " .. id,
                difficultyLevel = fixture.questLevels and fixture.questLevels[id],
            }
        end,
        IsOnQuest = function(id)
            for _, active in ipairs(fixture.quests) do
                if active == id then
                    return true
                end
            end
            return false
        end,
        GetQuestsOnMap = function(zoneId)
            return zoneId == fixture.zone and fixture.mapped and { { questID = fixture.mapped } } or {}
        end,
    }
    api.C_LFGList = {
        GetActivityInfoTable = function(id)
            if id == 81 then
                return {
                    categoryID = 2,
                    fullName = "Spedizione",
                    minLevel = 12,
                    minLevelSuggestion = 15,
                    maxLevelSuggestion = 25,
                }
            end
        end,
    }
    fixture.zone, fixture.quests, fixture.mapped = zone or 10, quests or {}, mapped
    return core, fixture
end

function Groups.publish(core, input)
    local status, key = core.groups:publish(input)
    equal(status, "signalPublished")
    return assert(key)
end

function Groups.noticeCount(core, key)
    local count = 0
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == key then
            count = count + 1
        end
    end
    return count
end

function Groups.boardEntry(core, key)
    for _, entry in ipairs(core.groups:list(nil, core.platform:serverTime())) do
        if entry.key == key then
            return entry
        end
    end
end

return Groups
