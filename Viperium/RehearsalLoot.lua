local _, addon = ...
local Cases = addon.RehearsalCases
local add, clock, me = Cases.add, Cases.clock, Cases.me
-- Rehearsals of the loot of a raid: an invented raid of six, whose master looter
-- is an invented member or the player. The numbers of `/roll` are made up here:
-- the real one never leaves.

local size = 6

-- The invented raid in place of the group of the client. `giver` is the place of
-- the master looter, nil while the loot is free.
local function group(stage, giver)
    local core, api = stage.core, stage.core.platform.api
    local state = { giver = giver, method = giver and 2 or 0, body = {} }
    local function member(unit)
        local index = unit == "player" and 1 or tonumber(tostring(unit):match("^raid(%d+)$"))
        if not index or index > size then
            return nil
        end
        local guid = index == 1 and me(stage) or stage.guests[index - 1]
        local row = core.roster.members[guid]
        return row and { guid = guid, name = row.target, class = row.classID, first = index == 1 }
    end
    local function field(name, other)
        return function(unit)
            local found = member(unit)
            if found then
                return found[name]
            end
            return other
        end
    end
    local function invent(name, value)
        stage:replace(api, name, value)
    end
    local function yes()
        return true
    end
    invent("IsInGroup", yes)
    invent("IsInRaid", yes)
    invent("UnitIsConnected", yes)
    invent("UnitExists", function(unit)
        return member(unit) ~= nil
    end)
    invent("UnitGUID", field("guid"))
    invent("GetUnitName", field("name"))
    invent("UnitIsGroupLeader", field("first", false))
    invent("UnitIsGroupAssistant", field("first", false))
    invent("UnitClass", function(unit)
        local found = member(unit)
        return "", "", found and found.class
    end)
    invent("C_PartyInfo", {
        InviteUnit = api.C_PartyInfo.InviteUnit,
        GetLootMethod = function()
            return state.method, nil, state.giver
        end,
        SetLootMethod = function(method)
            state.method, state.giver = method, 1
        end,
    })
    invent("GetLootThreshold", function()
        return 2
    end)
    invent("GetInstanceInfo", function()
        return addon.DungeonData.instances.barrowDeeps.names[1], "raid"
    end)
    invent("GetNumLootItems", function()
        return #state.body
    end)
    invent("GetLootSlotLink", function(slot)
        return "item:" .. state.body[slot]
    end)
    invent("GetLootSlotInfo", function()
        return nil, "", 1, nil, 4
    end)
    invent("GetMasterLootCandidate", function(_, index)
        local found = member("raid" .. index)
        return found and found.name
    end)
    invent("GiveMasterLoot", function(slot)
        stage:soon(0.5, function()
            core.lootNight:slotCleared(slot)
        end)
    end)
    invent("RANDOM_ROLL_RESULT", "%s rolls %d (%d-%d)")
    function state.roll(index, value)
        local found = member("raid" .. index)
        core.lootNight:systemLine(("%s rolls %d (1-100)"):format(found.name, value))
    end
    function state.guid(index)
        return member("raid" .. index).guid
    end
    invent("RandomRoll", function()
        stage:soon(0.7, function()
            state.roll(1, state.mine or math.random(1, 100))
        end)
    end)
    core.lootNight:look()
    -- They all have the addon.
    for index = 2, size do
        core.lootNight.heard[state.guid(index)] = core.platform:time()
    end
    return state
end

-- What the invented master looter says.
local function says(stage, kind, row)
    local night = stage.core.lootNight
    night:receive(addon.LootWire.pack(kind, row), nil, night.masterGuid, stage.core.platform:time())
end

-- The first boss of the raid that gives enough pieces.
local function source()
    for _, boss in ipairs(addon.DungeonCatalogue.lootGroups("barrowDeeps").groups) do
        if boss.kind == "boss" and boss.index and #boss.items >= 6 then
            return boss
        end
    end
end

-- The loot of a boss given by an invented member: `kinds` = { { kind, holders } }.
local function body(stage, state, kinds)
    local at = clock(stage)
    local boss = source()
    says(stage, "B", { night = at, id = 1, raid = "barrowDeeps", at = at, name = boss.name })
    local rows = {}
    for index, kind in ipairs(kinds) do
        local holders = {}
        for place, member in ipairs(kind[2] or {}) do
            holders[place] = state.guid(member)
        end
        rows[index] = {
            night = at,
            id = index,
            revision = 1,
            boss = 1,
            item = boss.items[index],
            state = "N",
            kind = kind[1],
            reason = kind[1] == "H" and "B" or nil,
            at = at,
            holders = holders,
            held = #holders,
        }
        says(stage, "I", rows[index])
    end
    return rows
end

-- An invented master looter rolls the first piece; `numbers` = { [place] = { value,
-- choice } } of the others.
local function rolled(stage, state, row, mode, people, numbers)
    local night, id = stage.core.lootNight, 1
    local guids = {}
    for index, place in ipairs(people) do
        guids[index] = state.guid(place)
    end
    stage:soon(4, function()
        says(
            stage,
            "P",
            { night = row.night, piece = row.id, roll = id, mode = mode, copies = 1, people = guids }
        )
    end)
    stage:soon(9, function()
        says(stage, "G", { roll = id, seconds = 10 })
        local wait = 2
        for place, number in pairs(numbers) do
            stage:soon(wait, function()
                local now = stage.core.platform:time()
                if number[1] then
                    night:receive(
                        addon.LootWire.pack("K", { roll = id, choice = number[2], after = 2 }),
                        nil,
                        state.guid(place),
                        now
                    )
                    state.roll(place, number[1])
                end
            end)
            wait = wait + 1.5
        end
        stage:soon(10.5, function()
            local roll = night.roll
            local ranking = roll and roll:ranking() or {}
            if not ranking[1] then
                return -- Nobody rolled, or the client hides the rolls.
            end
            local winner, rows = roll:result()[1], {}
            for index, person in ipairs(ranking) do
                rows[index] = {
                    guid = person.guid,
                    choice = person.choice,
                    value = person.value,
                    mark = person.guid == winner and "W" or "-",
                }
            end
            says(stage, "E", { roll = id, code = "W", rows = rows, ignored = 0 })
            row.revision, row.state, row.target = 2, "W", winner
            row.how, row.value = mode == "S" and "S" or rows[1].choice, rows[1].value
            says(stage, "I", row)
        end)
    end)
end

add("notices", "lootReserved", function(stage)
    local state = group(stage, 2)
    state.mine = 87
    local rows = body(stage, state, { { "S", { 1, 3 } }, { "F" }, { "F" }, { "S", { 4 } }, { "H" } })
    rolled(stage, state, rows[1], "S", { 1, 3 }, { [3] = { 42, "N" } })
end)

add("notices", "lootFree", function(stage)
    local state = group(stage, 2)
    state.mine = 95
    local rows = body(stage, state, { { "F" }, { "F" }, { "S", { 3, 4 } } })
    rolled(
        stage,
        state,
        rows[1],
        "F",
        { 1, 3, 4, 5 },
        { [3] = { 31, "N" }, [4] = { 64, "G" }, [5] = { 12, "G" } }
    )
end)

add("notices", "lootWatched", function(stage)
    local state = group(stage, 2)
    local rows = body(stage, state, { { "S", { 3, 4 } }, { "F" } })
    rolled(stage, state, rows[1], "S", { 3, 4 }, { [3] = { 58, "N" }, [4] = { 77, "N" } })
end)

-- The player gives the loot: the others roll by themselves.
add("notices", "lootMaster", function(stage)
    local core = stage.core
    local key = Cases.reservedRaid(stage, clock(stage) - 600, me(stage))
    local state = group(stage, 1)
    local night = core.lootNight
    local boss = source()
    local ids = boss.items
    local loot = core.calendar:get(key).loot
    -- Two of the group reserved the first piece, one the second.
    for index, places in ipairs({ { 2, 3 }, { 4 } }) do
        for _, place in ipairs(places) do
            local guid = state.guid(place)
            loot["V" .. guid] = {
                slot = "V" .. guid,
                actor = guid,
                target = guid,
                at = clock(stage) - 3000,
                revision = 2,
                items = { ids[index] },
            }
        end
    end
    loot["H" .. ids[3]] = {
        slot = "H" .. ids[3],
        actor = me(stage),
        item = ids[3],
        reason = "T",
        at = clock(stage) - 3000,
        revision = 1,
    }
    loot["N" .. ids[3]] = {
        slot = "N" .. ids[3],
        actor = me(stage),
        piece = ids[3],
        heir = state.guid(5),
        at = clock(stage) - 3000,
        revision = 1,
    }
    state.body = { unpack(ids, 1, 5) }
    night:won(boss.name)
    night:opened()
    local function play()
        local roll, now = night.roll, core.platform:time()
        for index = 2, size do
            local guid = state.guid(index)
            local person = roll and roll.people[guid]
            if person and not person.value and roll.phase == "open" then
                roll:signal(guid, now, roll.mode == "F" and index % 2 == 0 and "G" or "N", 1)
                if now - roll.startedAt > index then
                    state.roll(index, math.random(1, 100))
                end
            end
        end
        if night:data() and core.lootNight.roll then
            stage:soon(0.5, play)
        elseif stage.ui.lootDesk:shown() then
            stage:soon(1, play)
        end
    end
    stage:soon(1, play)
end)

add("notices", "masterLootOff", function(stage)
    Cases.reservedRaid(stage, clock(stage) - 600, stage.guests[1])
    group(stage, nil)
end)

add("notices", "lootRecord", function(stage)
    local state = group(stage, 2)
    local rows = body(stage, state, { { "F" }, { "S", { 3 } }, { "H" }, { "F" }, { "F" } })
    local at = clock(stage)
    for index, given in ipairs({
        { "W", "G", 5, 64 },
        { "D", "S", 3, 87 },
        { "D", "H", 4 },
        { "D", "N", 6, 71 },
        { "B", "B" },
    }) do
        local row = rows[index]
        row.revision, row.state, row.how, row.value = 2, given[1], given[2], given[4]
        row.target = given[3] and state.guid(given[3])
        row.at, row.done = at - 1080 - index * 60, given[1] == "D" and at - index * 60 or nil
        says(stage, "I", row)
    end
    -- And an evening of last week.
    local old = { id = at - 7 * 86400, at = at - 7 * 86400, raid = "barrowDeeps", pieces = {} }
    for index, given in ipairs({ { "N", 3, 92 }, { "S", 6, 45 }, { "O", 2 } }) do
        old.pieces[index] = {
            id = index,
            boss = 1,
            item = rows[index].item,
            state = "D",
            how = given[1],
            value = given[3],
            target = state.guid(given[2]),
            at = old.at - index * 300,
            done = old.at - index * 240,
        }
    end
    stage.core.guild.lootLog = { old }
    stage.ui.lootDesk:open("record")
end)
