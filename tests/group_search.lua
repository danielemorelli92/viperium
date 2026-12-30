-- What a search chooses and shows: dungeons and quests, the places of the group, the small
-- window, the card and the sounds.
local addon, World, equal, test = ...
local Model = addon.SignalModel
local groups = assert(loadfile("tests/groups_world.lua"))(addon, equal)
local player, publish = groups.player, groups.publish

test(
    "the native dungeon catalogue includes grouped activities, deduplicates entries and prefers short names",
    function()
        local world = World.new()
        local a = player(world, "Author", 1, 20)
        local api = a.platform.api.C_LFGList
        local getActivity = api.GetActivityInfoTable
        api.GetAvailableActivityGroups = function(category)
            equal(category, 2)
            return { 400, 401 }
        end
        api.GetAvailableActivities = function(category, group)
            equal(category, 2)
            return ({ [0] = {}, [400] = { 81 }, [401] = { 81, 82 } })[group]
        end
        api.GetActivityInfoTable = function(id)
            if id == 82 then
                return {
                    categoryID = 2,
                    shortName = "Bastioni",
                    fullName = "Spedizione dei Bastioni",
                    minLevel = 24,
                    minLevelSuggestion = 30,
                    maxLevelSuggestion = 40,
                }
            end
            return getActivity(id)
        end
        local suitable = assert(addon.SignalReader.dungeons(a.platform, 20))
        equal(#suitable, 1)
        equal(suitable[1].id, 81)
        local rows = assert(addon.SignalReader.dungeons(a.platform, 20, true))
        equal(#rows, 2)
        equal(rows[1].id, 81)
        equal(rows[1].recommended, true)
        equal(rows[2].name, "Bastioni")
        api.GetAvailableActivities = function()
            return {}
        end
        equal(#assert(addon.SignalReader.dungeons(a.platform, 20)), 0)
        api.GetAvailableActivityGroups = nil
        equal(addon.SignalReader.dungeons(a.platform, 20), nil)
    end
)

test("dungeon defaults use the active quest section or dungeon map", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local api = a.platform.api
    local journal = {
        { title = "Bastioni", isHeader = true },
        { title = "Prima incursione", questID = 900010 },
        { title = "Da consegnare", questID = 900011 },
        { title = "Non attiva", questID = 900012 },
        { title = "Bastioni superiori", isHeader = true },
        { title = "Altra ala", questID = 900013 },
        { title = "Spedizione dei Bastioni", isHeader = true },
        { title = "Avanguardia", questID = 900014 },
        { isHeader = true },
        { title = "Non eredita la sezione precedente", questID = 900015 },
        { title = "Piano inferiore", questID = 900016 },
        { title = "Un altro obiettivo al piano inferiore", questID = 900017 },
        { title = "Sulla strada", questID = 900018 },
    }
    api.C_QuestLog.GetNumQuestLogEntries = function()
        return #journal
    end
    api.C_QuestLog.GetInfo = function(index)
        return journal[index]
    end
    api.C_QuestLog.IsOnQuest = function(id)
        return id ~= 900012
    end
    api.C_QuestLog.ReadyForTurnIn = function(id)
        return id == 900011
    end
    api.GetQuestUiMapID = function(id, ignoreWaypoints)
        equal(ignoreWaypoints, true)
        return ({ [900016] = 100, [900017] = 100, [900018] = 200 })[id]
    end
    api.Enum = { UIMapType = { Dungeon = 4, Micro = 5 } }
    local maps = {
        [100] = { name = "Piano inferiore", mapType = 4, parentMapID = 101 },
        [101] = { name = "Bastioni", mapType = 4 },
        [200] = { name = "Bastioni", mapType = 3 },
    }
    local reads = 0
    api.C_Map.GetMapInfo = function(id)
        reads = reads + 1
        return maps[id]
    end
    local activity = { name = "Bastioni", fullName = "Spedizione dei Bastioni" }
    local ids, names = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(table.concat(ids, ","), "900010,900014,900016,900017")
    equal(names[900014], "Avanguardia")
    equal(reads, 3)
    journal[#journal + 1] = { title = "Bastioni", isHeader = true }
    for id = 900100, 900110 do
        journal[#journal + 1] = { title = "Missione " .. id, questID = id }
    end
    ids = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(#ids, Model.maxSelected)
    api.C_QuestLog = nil
    ids, names = addon.SignalReader.dungeonQuests(a.platform, activity)
    equal(#ids, 0)
    equal(next(names), nil)
end)

test("the places of a dungeon group seat single roles first and keep who has no place", function()
    local seats, others, free = Model.seat({
        { name = "flex", roles = 7 },
        { name = "tank", roles = 1 },
        { name = "damage", roles = 4 },
        { name = "second", roles = 1 },
        { name = "silent", roles = 0 },
    })
    equal(seats.T[1].name, "tank")
    equal(seats.H[1].name, "flex")
    equal(seats.D[1].name, "damage")
    equal(free.T, 0)
    equal(free.H, 0)
    equal(free.D, 2)
    equal(#others, 2)
end)

test("the search window lists the own searches, who wants to join and the free places", function()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local b = player(world, "Healer", 6, 22)
    world:step(5)
    equal(#a.groups:own(a.platform:serverTime()), 0)
    local key = publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 1 })
    world:step(18)
    equal(b.groups:setInterest(key, true, 2), "signalInterestAdded")
    world:step(8)
    local at = a.platform:serverTime()
    local own = a.groups:own(at)
    equal(#own, 1)
    equal(#b.groups:own(at), 0)
    local state = addon.GroupHud.read(a.groups, own[1], at)
    equal(state.key, key)
    equal(#state.people, 1)
    equal(state.roles[b.character], "H")
    equal(state.status, addon.GroupParts.missing({ T = 0, H = 0, D = 3 }))
    equal(state.toInvite, 1)
    -- Once in the player's party there is nobody left to invite.
    local api, party, exists = a.platform.api, {}, true
    api.IsInGroup = function()
        return next(party) ~= nil
    end
    api.UnitGUID = function(unit)
        return unit == "player" and a.character or party[unit]
    end
    api.UnitExists = function(unit)
        return exists and unit == "party2"
    end
    equal(addon.GroupHud.read(a.groups, own[1], at).toInvite, 1)
    party.party1, party.party2 = "Player-1-0000FFFF", b.character
    state = addon.GroupHud.read(a.groups, own[1], at)
    equal(#state.people, 1)
    equal(state.toInvite, 0)
    equal(addon.GroupParts.invite(a, state.people[1]), "groupsAlreadyInGroup")
    -- A hidden identity keeps the last answer; a free place clears it.
    party.party2 = nil
    equal(a.platform:inOwnGroup(b.character), true)
    exists = false
    equal(a.platform:inOwnGroup(b.character), false)
    -- A raid counts too.
    api.IsInRaid = function()
        return true
    end
    party.raid23 = b.character
    equal(a.platform:inOwnGroup(b.character), true)
    party = {}
    equal(a.platform:inOwnGroup(b.character), false)
    equal(a.groups:withdraw(key), "signalWithdrawn")
    equal(#a.groups:own(a.platform:serverTime()), 0)
end)

test("the proposal card names a few reasons and counts the rest", function()
    local needs = { quests = {}, pickup = {}, items = {}, recipes = {} }
    equal(#addon.GroupAlert.reasons(needs), 0)
    for index = 1, 5 do
        needs.quests[index] = { id = index, name = "Missione " .. index }
    end
    local lines = addon.GroupAlert.reasons(needs)
    equal(#lines, 3)
    equal(lines[1].text, "Missione 1")
    equal(lines[3].text, addon.L.groupsMore:format(3))
    equal(addon.GroupAlert.handles("noticeSignalDungeonNeeded"), true)
    -- Every search of the guild can be answered from its card.
    equal(addon.GroupAlert.handles("noticeSignalDungeon"), true)
    equal(addon.GroupAlert.handles("noticeSignalBattleground"), true)
    equal(addon.GroupAlert.handles("noticeOrder"), false)
end)

test("the sounds of the group search follow their own switch", function()
    local played, core = {}, { settings = {} }
    core.platform = {
        api = {
            PlaySound = function(id)
                played[#played + 1] = id
            end,
            SOUNDKIT = setmetatable({}, {
                __index = function()
                    return 1
                end,
            }),
        },
    }
    equal(addon.GroupParts.soundsOn(core.settings), true)
    addon.Notifications.preferences(core.settings, true).groupSounds = false
    equal(addon.GroupParts.soundsOn(core.settings), false)
    addon.GroupParts.sound(core, "queue")
    equal(#played, 0)
end)

local function titles(sections)
    local rows = {}
    for _, section in ipairs(sections) do
        for _, quest in ipairs(section.rows) do
            rows[#rows + 1] = section.title .. "=" .. quest.id
        end
    end
    return table.concat(rows, "\n")
end

test("the quest choice lists the dungeon first, then what to pick up, the rest only when searched", function()
    local world = World.new()
    local L, Quests = addon.L, addon.GroupQuests
    local core = player(world, "Author", 1, 45)
    local api = core.platform.api
    local journal = {
        { title = "The Hinterlands", isHeader = true },
        { title = "A Sticky Situation", questID = 77 },
        { title = "Broken Alliances", questID = 78, suggestedGroup = 3 },
        -- The journal and the group finder name this dungeon differently.
        { title = "The Temple of Atal'Hakkar", isHeader = true },
        { title = "Unknown to the catalogue", questID = 900020 },
        { title = "Crafting", isHeader = true },
        { title = "Jammal'an the Prophet", questID = 1446 },
    }
    local active = { [77] = true, [78] = true, [900020] = true, [1446] = true }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return #journal
        end,
        GetInfo = function(index)
            return journal[index]
        end,
        IsOnQuest = function(id)
            return active[id] == true
        end,
        IsQuestFlaggedCompleted = function()
            return false
        end,
        ReadyForTurnIn = function(id)
            return id == 900020
        end,
    }
    world:step(4)
    local activity = { id = 5, name = "Sunken Temple" }
    local sections = Quests.dungeon(core, activity, "", {})
    equal(sections[1].title, L.groupQuestsHere)
    equal(#sections[1].rows, 2)
    equal(sections[1].rows[1].id, 1446)
    equal(sections[1].rows[2].ready, true)
    equal(Quests.note(core.platform, sections[1].rows[2]), L.groupQuestsReady)
    assert(not titles(sections):find("=77", 1, true))
    -- A quest left to pick up says who gives it; in the journal it moves up.
    active[1446] = nil
    sections = Quests.dungeon(core, activity, "jammal", {})
    equal(titles(sections), L.groupQuestsPickup .. "=1446")
    equal(sections[1].rows[1].pickup, true)
    equal(sections[1].rows[1].npc, "Atal'ai Exile")
    active[1446] = true
    -- Quests of other places: by name, or once chosen.
    equal(titles(Quests.dungeon(core, activity, "sticky", {})), L.groupQuestsOthers .. "=77")
    local chosen = titles(Quests.dungeon(core, activity, "", { [77] = "A Sticky Situation" }))
    assert(chosen:find(L.groupQuestsPicked .. "=77", 1, true))
    -- A request for help takes any quest: the ones for a group come first.
    sections = Quests.help(core, "")
    equal(sections[1].title, L.groupQuestsGroup)
    equal(#sections[1].rows, 2)
    assert(titles(sections):find("The Hinterlands=77", 1, true))
end)

test("the dungeon of an activity is looked for once, and again until it is found", function()
    local core = player(World.new(), "Reader", 6, 58)
    local Needs, Catalogue = addon.GroupNeeds, addon.DungeonCatalogue
    local search, calls = Catalogue.forActivities, 0
    Catalogue.forActivities = function(...)
        calls = calls + 1
        return search(...)
    end
    local known, unknown = { id = 990001, name = "Maraudon" }, { id = 990002, name = "Un altro posto" }
    for _ = 1, 3 do
        equal(Needs.dungeonKey(core, known), "maraudon")
    end
    equal(calls, 1)
    for _ = 1, 3 do
        equal(Needs.dungeonKey(core, unknown), nil)
    end
    equal(calls, 4)
    equal(Needs.dungeonKey(core, nil), nil)
    Catalogue.forActivities = search
end)

test("the places of a group are all taken when the roles allow it", function()
    local seats, others, free = Model.seat({
        { name = "mage", roles = 4 },
        { name = "rogue", roles = 4 },
        { name = "hunter", roles = 4 },
        { name = "paladin", roles = 3 },
        { name = "warrior", roles = 5 },
    })
    equal(seats.T[1].name, "warrior")
    equal(seats.H[1] and seats.H[1].name, "paladin")
    equal(#others, 0)
    equal(free.H, 0)
end)
