local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local texts = L.rehearsalTexts
local add, clock = Cases.add, Cases.clock

-- Rehearsals of a dungeon: Seguimi, the card at the entrance, the quests to
-- share, the arrow and the pages with its plan and one of its quests.

-- A run of Sunken Temple: rooms, fights and kills as the client tells them.
add("notices", "dungeonWalk", function(stage)
    local walk, key = stage.ui.dungeonWalk, "sunkenTemple"
    local function room(seconds, name)
        stage:after(seconds, function()
            walk:arrive(key, name)
        end)
    end
    local function fight(seconds, encounter)
        stage:after(seconds, function()
            walk:pulled(encounter)
        end)
        stage:after(seconds + 4, function()
            walk:ended(encounter, nil, true)
        end)
    end
    walk:arrive(key, "")
    -- Shown here also by who turned the opening off.
    walk.dismissed = nil
    walk:refresh()
    room(4, "Hall of the Cursed")
    stage:after(8, function()
        walk:finish()
    end)
    room(12, "The Pit of Sacrifice")
    room(16, "Lair of the Chosen")
    fight(20, 3589)
    room(27, "The Pit of Sacrifice")
    fight(30, 3588)
    fight(36, 3587)
    room(41, "")
    stage:after(50, function()
        walk:leave()
    end)
end)

add("notices", "entrance", function(stage)
    local entrance = stage.ui.entrance
    entrance:show("scholomance")
    stage:after(15, function()
        entrance:show("drownedCity")
    end)
    stage:after(30, function()
        entrance.card:close()
    end)
end)

-- Maraudon with two members of the party: one has none of the player's quests,
-- the other only the first. The journal is invented and nothing is shared.
add("notices", "dungeonShare", function(stage)
    local platform = stage.core.platform
    -- Only for this window: the other rehearsals keep the client as it is.
    local api = setmetatable({}, { __index = platform.api })
    local rows = {
        { title = "Maraudon", isHeader = true },
        { title = "The Pariah's Instructions", questID = 7067 },
        { title = "Shadowshard Fragments", questID = 7068 },
    }
    api.C_QuestLog = setmetatable({
        GetNumQuestLogEntries = function()
            return #rows
        end,
        GetInfo = function(index)
            return rows[index]
        end,
        IsOnQuest = function(id)
            return id == 7067 or id == 7068
        end,
        IsPushableQuest = function()
            return true
        end,
        IsUnitOnQuest = function() end,
        SetSelectedQuest = function() end,
        GetSelectedQuest = function() end,
    }, { __index = api.C_QuestLog })
    api.GetInstanceInfo = function()
        return "Maraudon", "party", 1, "", 5, 0, false, 349
    end
    api.IsInGroup = function()
        return true
    end
    local function guest(unit)
        return stage.core.roster.members[stage.guests[unit == "party1" and 1 or 2]]
    end
    -- Only the two of them are invented: the player stays who they are.
    local function invent(name, answer)
        local real = api[name]
        api[name] = function(unit, ...)
            if unit == "party1" or unit == "party2" then
                return answer(guest(unit))
            end
            return real(unit, ...)
        end
    end
    invent("UnitExists", function()
        return true
    end)
    invent("UnitGUID", function(member)
        return member.guid
    end)
    invent("UnitName", function(member)
        return member.target
    end)
    for _, name in ipairs({ "UnitIsConnected", "UnitIsVisible" }) do
        invent(name, function() end)
    end
    local share = stage.ui.dungeonShare
    share.idle = nil
    share.core = setmetatable({
        platform = setmetatable({ api = api }, { __index = platform }),
        questShares = {
            takes = function(_, guid, id)
                return guid == guest("party1").guid or id == 7068
            end,
        },
    }, { __index = stage.core })
    share:look(clock(stage))
    stage:after(30, function()
        share:dismiss()
    end)
end)

-- Blackrock Depths: the choice of the way, the list of the steps, a detour.
add("notices", "dungeonWalkLong", function(stage)
    local walk, key = stage.ui.dungeonWalk, "blackrockDepths"
    local function at(seconds, action)
        stage:after(seconds, action)
    end
    walk:arrive(key, "Detention Block")
    -- Shown here also by who turned the opening off.
    walk.dismissed = nil
    walk:refresh()
    at(6, function()
        walk:choose("emperor")
    end)
    at(12, function()
        walk:arrive(key, "East Garrison")
    end)
    at(18, function()
        walk.listing = true
        walk:refresh()
    end)
    at(24, function()
        walk.listing = nil
        walk:arrive(key, "The Manufactory")
    end)
    at(30, function()
        walk:pulled(237)
    end)
    at(35, function()
        walk:ended(237, nil, true)
        walk:arrive(key, "The Grim Guzzler")
    end)
    -- A wipe: out to the graveyard, back in through the portal.
    at(45, function()
        walk:leave()
    end)
    at(47, function()
        walk:arrive(key, "Detention Block")
    end)
    at(54, function()
        walk:arrive(key, "East Garrison")
    end)
    at(61, function()
        walk:arrive(key, "The Grim Guzzler")
    end)
    at(70, function()
        walk:leave()
    end)
end)

add("notices", "pointer", function(stage)
    stage.message = texts.pointer
    stage.ui.pointer:rehearse(texts.place)
    stage:after(20, function()
        stage.ui.pointer:clear()
    end)
end)

-- A journal with prequests of Maraudon begun, quests to take and quests
-- already taken, whatever the player's own holds.
local function maraudonJournal()
    local done = { [92914] = true, [96010] = true }
    local taken = { [96018] = "ready", [7067] = "active", [7068] = "active", [7066] = "ready" }
    return {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
        IsOnQuest = function(id)
            return taken[id] ~= nil
        end,
        ReadyForTurnIn = function(id)
            return taken[id] == "ready"
        end,
        GetQuestObjectives = function(id)
            return id == 7068
                    and { { text = "Shadowshard Fragment: 4/10", numFulfilled = 4, numRequired = 10 } }
                or { { text = "Amulet of Union: 0/1", numFulfilled = 0, numRequired = 1 } }
        end,
        IsPushableQuest = function()
            return true
        end,
        IsUnitOnQuest = function(unit)
            return unit == "party1"
        end,
    }
end

add("scenes", "dungeonPlan", function(stage)
    local platform, journal = stage.core.platform, maraudonJournal()
    local reader = setmetatable(
        { api = setmetatable({ C_QuestLog = journal }, { __index = platform.api }) },
        { __index = platform }
    )
    local who = { level = 50, faction = "Horde", class = 11, race = 6 }
    local row = {
        id = 0,
        kind = "dungeon",
        name = addon.DungeonCatalogue.name(platform, "maraudon"),
        dungeonKey = "maraudon",
        goal = "level",
        activity = { id = 0, low = 46, high = 55 },
        quests = {},
        preparation = {},
        plan = addon.DungeonPlan.build(reader, "maraudon", who),
    }
    local snapshot = { dungeons = { row }, hasDungeons = true }
    stage.core.activities = {
        snapshot = function()
            return snapshot
        end,
    }
    stage:openPage("activities")
end)

-- One quest of that journal, in a party where one member has it.
add("scenes", "dungeonQuest", function(stage)
    local core = stage.core
    local api = core.platform.api
    for name, value in pairs({
        C_QuestLog = setmetatable(maraudonJournal(), { __index = api.C_QuestLog }),
        UnitLevel = function()
            return 50
        end,
        IsInGroup = function()
            return true
        end,
        IsInRaid = function()
            return false
        end,
        UnitExists = function(unit)
            return unit == "party1" or unit == "party2"
        end,
        UnitName = function(unit)
            local member = core.roster.members[stage.guests[unit == "party1" and 1 or 2]]
            return member and member.target
        end,
    }) do
        stage:replace(api, name, value)
    end
    core.activities = {
        snapshot = function()
            return { dungeons = {}, hasDungeons = true }
        end,
    }
    stage:openPage("dungeonQuests", "maraudon")
    stage.window.views.dungeonQuests:choose(7067)
end)
