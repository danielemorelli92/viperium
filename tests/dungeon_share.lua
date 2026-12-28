local addon, World, equal, test = ...
local Share = addon.DungeonShare

-- A party in a dungeon. `state`: { map, journal = { { id, header } }, party = { { guid,
-- has, takes = { [id] = true }, silent, far } }, private = { [id] = true }, combat }.
local function client(state)
    local function member(unit)
        return state.party[tonumber(unit:match("^party(%d)$"))]
    end
    local entries = {}
    for _, quest in ipairs(state.journal) do
        entries[#entries + 1] = { title = quest[2] or "Altro", isHeader = true }
        entries[#entries + 1] = { title = "Quest " .. quest[1], questID = quest[1] }
    end
    local api = {
        GetTime = function()
            return state.now
        end,
        InCombatLockdown = function()
            return state.combat == true
        end,
        IsInGroup = function()
            return #state.party > 0
        end,
        GetInstanceInfo = function()
            return "", "party", 1, "", 5, 0, false, state.map
        end,
        UnitExists = function(unit)
            return member(unit) ~= nil
        end,
        UnitGUID = function(unit)
            return member(unit).guid
        end,
        UnitName = function(unit)
            return member(unit).guid
        end,
        UnitIsVisible = function(unit)
            return not member(unit).far
        end,
        QuestLogPushQuest = function()
            state.pushed = state.selected
        end,
        C_QuestLog = {
            GetNumQuestLogEntries = function()
                return #entries
            end,
            GetInfo = function(index)
                return entries[index]
            end,
            IsOnQuest = function()
                return true
            end,
            IsPushableQuest = function(id)
                return not (state.private and state.private[id])
            end,
            IsUnitOnQuest = function(unit, id)
                return member(unit).has ~= nil and member(unit).has[id] == true
            end,
            GetSelectedQuest = function()
                return state.selected
            end,
            SetSelectedQuest = function(id)
                state.selected = id
            end,
        },
    }
    return addon.Platform.new(api)
end

-- What each member said: everything, unless `takes` or `silent` tell otherwise.
local function takes(state)
    return function(guid, id)
        for _, member in ipairs(state.party) do
            if member.guid == guid then
                return not member.silent and (not member.takes or member.takes[id] == true)
            end
        end
    end
end

local function service(state)
    local share = Share.new({
        core = {
            platform = client(state),
            settings = state.settings or {},
            questShares = {
                takes = function(_, guid, id)
                    return takes(state)(guid, id)
                end,
            },
            ready = function()
                return true
            end,
        },
    })
    share.card = {
        open = function(_, _, rows)
            state.card = rows
        end,
        close = function()
            state.card = nil
        end,
    }
    return share
end

local function summary(rows)
    local list = {}
    for _, row in ipairs(rows or {}) do
        local to = {}
        for _, member in ipairs(row.to) do
            to[#to + 1] = member.guid
        end
        list[#list + 1] = row.id .. ":" .. table.concat(to, "+")
    end
    return table.concat(list, " ")
end

local function maraudon(party, extra)
    local state = {
        now = 100,
        map = 349,
        -- The last two are of another dungeon and of the open world.
        journal = {
            { 7067, "Desolace" },
            { 7068, "Maraudon" },
            { 3525, "Razorfen Downs" },
            { 9999999, "Durotar" },
        },
        party = party,
    }
    for key, value in pairs(extra or {}) do
        state[key] = value
    end
    return state
end

test("The quests of the dungeon that one member or more can take are shared", function()
    local state = maraudon({ { guid = "A", has = { [7067] = true } }, { guid = "B" } })
    equal(summary(Share.rows(client(state), "maraudon", {}, takes(state))), "7068:A+B 7067:B")
    -- One the client does not let share, and one that everybody has.
    state.private = { [7068] = true }
    state.party[2].has = { [7067] = true }
    equal(summary(Share.rows(client(state), "maraudon", {}, takes(state))), "")
end)

test("A quest the data does not know counts by its section of the journal", function()
    equal(Share.belongs("maraudon", 9999999, "Maraudon"), true)
    equal(Share.belongs("maraudon", 9999999, "Durotar"), false)
    equal(Share.belongs("maraudon", 9999999, nil), false)
end)

test("Only who said to be able to take the quest is named", function()
    -- The client may call missing what a member has, finished or cannot take.
    local state = maraudon({ { guid = "A" }, { guid = "B", silent = true } })
    equal(summary(Share.rows(client(state), "maraudon", {}, takes(state))), "7067:A 7068:A")
    state.party[1].takes = { [7068] = true }
    equal(summary(Share.rows(client(state), "maraudon", {}, takes(state))), "7068:A")
    state.party[1].far = true
    equal(summary(Share.rows(client(state), "maraudon", {}, takes(state))), "")
end)

test("The card shows inside, waits for the end of a fight and shares on a click", function()
    local state = maraudon({ { guid = "A", has = { [7067] = true } } }, { combat = true })
    local share = service(state)
    share:tick()
    equal(state.card, nil)
    state.combat, state.now = false, 104
    share:tick()
    equal(summary(state.card), "7068:A")
    -- The journal goes back to the quest that was open.
    state.selected = 7067
    share:send(state.card[1])
    equal(state.pushed, 7068)
    equal(state.selected, 7067)
    state.pushed = nil
    share:send(state.card[1])
    equal(state.pushed, nil)
    -- No answer: not proposed again to that member, but to one who arrives.
    state.now = 110
    share:tick()
    equal(summary(state.card), "7068:A")
    state.now = 140
    share:tick()
    equal(state.card, nil)
    state.party[2], state.now = { guid = "B" }, 144
    share:tick()
    equal(summary(state.card), "7067:B 7068:B")
end)

test("The cross closes it for those members, the option for good", function()
    local state = maraudon({ { guid = "A" } })
    local share = service(state)
    share:tick()
    equal(summary(state.card), "7067:A 7068:A")
    share:dismiss()
    equal(state.card, nil)
    state.now = 110
    share:tick()
    equal(state.card, nil)
    state = maraudon({ { guid = "A" } }, { settings = { dungeonShare = false } })
    service(state):tick()
    equal(state.card, nil)
end)

test("Nothing alone or outside", function()
    local state = maraudon({})
    service(state):tick()
    equal(state.card, nil)
    state = maraudon({ { guid = "A" } }, { map = 1 })
    service(state):tick()
    equal(state.card, nil)
end)

-- Two clients in one party ---------------------------------------------------

local Service = addon.QuestShares

local function talker(world, guid, other)
    local api = {
        IsInGroup = function()
            return world.together
        end,
        UnitExists = function(unit)
            return unit == "party1"
        end,
        UnitGUID = function(unit)
            return unit == "party1" and world.together and other or nil
        end,
    }
    local core = {
        character = guid,
        platform = addon.Platform.new(api),
        roster = { members = { A = {}, B = {} } },
        sync = { peers = { [other] = 1 } },
    }
    local talk = Service.new(core)
    talk.registered = true
    function talk.own()
        return world[guid]
    end
    function core.sendAddon(_, message, target, prefix)
        equal(prefix, Service.prefix)
        if world.silence then
            return "failed"
        end
        world.sent[#world.sent + 1] = guid .. ">" .. message
        world.services[target]:receive(message, "WHISPER", guid)
        return "sent"
    end
    world.services[guid] = talk
    return talk
end

test("Each member tells the others what they can take, once for each change", function()
    local world = { together = true, services = {}, sent = {}, A = "1,2", B = "" }
    local a, b = talker(world, "A", "B"), talker(world, "B", "A")
    local function turns(from)
        world.sent = {}
        for now = from, from + 20 do
            a:tick(now, true)
            b:tick(now, true)
        end
        return table.concat(world.sent, " ")
    end
    equal(turns(0), "A>A|1,2")
    equal(b:takes("A", 1), true)
    equal(b:takes("A", 3), false)
    equal(a:takes("B", 1), false)
    world.B = "3"
    equal(turns(100), "B>T|3")
    equal(a:takes("B", 3), true)
    -- Taken in the meantime, and no more news.
    world.B = ""
    equal(turns(200), "B>T|")
    equal(a:takes("B", 3), false)
    equal(turns(300), "")
    -- A reload forgets: the first word asks for the other's list again.
    a:reset()
    world.A, world.B = "1", "5"
    turns(400)
    equal(a:takes("B", 5), true)
    equal(b:takes("A", 1), true)
    -- A client that is silent for a while speaks afterwards.
    world.silence, world.A = true, "9"
    equal(turns(500), "")
    world.silence = false
    turns(600)
    equal(b:takes("A", 9), true)
    world.together = false
    turns(700)
    equal(b:takes("A", 9), false)
end)

test("A list is read only when it is a valid one from the party", function()
    equal(Service.unpack("T|"), "T")
    equal(select(2, Service.unpack("A|7,8"))[8], true)
    for _, bad in ipairs({ "", "T", "X|1", "T|a", "T|0", "T|99999999999", "T|" .. ("1,"):rep(31) }) do
        equal(Service.unpack(bad), nil)
    end
    local world = { together = false, services = {}, sent = {}, A = "", B = "" }
    local a = talker(world, "A", "B")
    a:receive("T|7", "WHISPER", "B")
    equal(a:takes("B", 7), false)
    local many = {}
    for index = 1, 60 do
        many[index] = 1000000 + index
    end
    local text = Service.pack(many)
    assert(#text + 2 <= addon.Wire.maxBytes and Service.unpack("T|" .. text) == "T")
end)

test("What a character can take leaves out what it has, finished or cannot reach", function()
    local journal, held = {}, 3
    local platform = addon.Platform.new({
        C_QuestLog = {
            IsQuestFlaggedCompleted = function(id)
                return journal[id] == "done"
            end,
            IsOnQuest = function(id)
                return journal[id] == "active"
            end,
            GetQuestObjectives = function()
                return { {} }
            end,
            GetNumQuestLogEntries = function()
                return held + 2, held
            end,
            GetMaxNumQuestsCanAccept = function()
                return 25
            end,
        },
    })
    local who = { level = 60, faction = "Horde", class = 11, race = 6 }
    local function free(id)
        for _, other in ipairs(addon.DungeonPlan.takeable(platform, "maraudon", who)) do
            if other == id then
                return true
            end
        end
        return false
    end
    equal(free(7068), true)
    journal[7068] = "active"
    equal(free(7068), false)
    journal[7068] = "done"
    equal(free(7068), false)
    journal[7068] = nil
    who.level = 10
    equal(free(7068), false)
    who.level, held = 60, 25
    equal(free(7068), false)
    held = 3
    -- Only with everything before it finished.
    local checked = 0
    for _, entry in ipairs(addon.DungeonCatalogue.journal()) do
        for _, id in ipairs(addon.DungeonPlan.takeable(platform, entry.key, who)) do
            local quest = addon.DungeonData.quests[id] or addon.DungeonData.steps[id]
            assert(#(quest.all or {}) == 0 and #(quest.any or {}) == 0, id)
            assert(quest.faction ~= "Alliance", id)
            checked = checked + 1
        end
    end
    assert(checked > 20, checked)
end)

test("The lists travel between two real clients of the guild", function()
    local world = World.new()
    local one, two = world:player("Uno", 1), world:player("Due", 6)
    for _, player in ipairs({ one, two }) do
        player.presence = 1
    end
    for _, player in ipairs({ one, two }) do
        world:connect(player)
    end
    world:step(30)
    for player, other in pairs({ [one] = two, [two] = one }) do
        local api = player.core.platform.api
        api.IsInGroup = function()
            return true
        end
        api.UnitExists = function(unit)
            return unit == "party1"
        end
        api.UnitGUID = function(unit)
            return unit == "party1" and other.guid or unit == "player" and player.guid or nil
        end
        player.core.questShares.own = function()
            return player == one and "7067" or "7068"
        end
    end
    world:step(30)
    equal(one.core.questShares:takes(two.guid, 7068), true)
    equal(two.core.questShares:takes(one.guid, 7067), true)
    equal(two.core.questShares:takes(one.guid, 7068), false)
end)
