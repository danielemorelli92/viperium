local addon, equal, test = ...
local Share = addon.DungeonShare

-- A party in a dungeon. `state`: { map, journal = { { id, header } }, party = { { guid,
-- level, class, has = { [id] = true } } }, private = { [id] = true }, combat }.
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
        UnitLevel = function(unit)
            return member(unit).level or 50
        end,
        UnitClass = function(unit)
            return "", "", member(unit).class or 1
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

local function service(state)
    local share = Share.new({
        core = {
            platform = client(state),
            settings = state.settings or {},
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
    equal(summary(Share.rows(client(state), "maraudon", {})), "7068:A+B 7067:B")
    -- One the client does not let share, and one that everybody has.
    state.private = { [7068] = true }
    state.party[2].has = { [7067] = true }
    equal(summary(Share.rows(client(state), "maraudon", {})), "")
end)

test("A quest the data does not know counts by its section of the journal", function()
    equal(Share.belongs("maraudon", 9999999, "Maraudon"), true)
    equal(Share.belongs("maraudon", 9999999, "Durotar"), false)
    equal(Share.belongs("maraudon", 9999999, nil), false)
end)

test("Who cannot take the quest is left out", function()
    local quest = addon.DungeonData.quests[7068]
    equal(Share.fits(7068, { level = quest.minimum - 1 }), false)
    equal(Share.fits(7068, { level = quest.minimum }), true)
    equal(Share.fits(7068, {}), true)
    for id, own in pairs(addon.DungeonData.quests) do
        if own.class then
            equal(Share.fits(id, { class = own.class }), true)
            equal(Share.fits(id, { class = own.class + 1 }), false)
        end
    end
    local state = maraudon({ { guid = "A", far = true }, { guid = "B", level = 5 } })
    equal(summary(Share.rows(client(state), "maraudon", {})), "")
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
