-- The reserves of a raid played at random on several clients: who answers, chooses, leaves
-- the game and comes back, while who organizes changes the rules, the date and what is kept.
-- In the end every client shows the same.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, Random, equal)
local Reserves = addon.RaidReserves
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local raids = { "barrowDeeps", "onyxiasLair", "hyjalSummit" }

-- A piece of the raid chosen for the event, nil before one is.
local function anyPiece(core, record)
    local raid = Reserves.rules(record, core.platform:serverTime()).raid
    local items = {}
    for _, group in ipairs(raid and addon.DungeonCatalogue.lootGroups(raid).groups or {}) do
        for _, id in ipairs(group.items) do
            -- A few pieces, so that more members want the same.
            items[#items + 1] = #items < 12 and id or nil
        end
    end
    return one(items)
end

-- What may happen: `core` is the client of a member in the game, `record` the event
-- as it has it, `world.key` the event.
local function respond(core, record)
    return core.calendar:respond(record, one({ "C", "C", "R", "D" }), one({ "T", "H", "D" }))
end

local function choose(core, record, world)
    local id = anyPiece(core, record)
    -- Who organizes chooses also for another.
    local target = number(4) == 1 and one(world.players).guid or nil
    return id and core.calendar:toggleReserve(record, id, target)
end

local function chooseOutside(core, record)
    local id, name = anyPiece(core, record), one({ "Ospite", "Lontano" })
    return id and core.calendar:toggleReserve(record, id, Reserves.outside(name), name)
end

local function keep(core, record)
    local id = anyPiece(core, record)
    return id and core.calendar:keepPiece(record, id, number(3) > 1 and "O" or nil)
end

local function keepFor(core, record, world)
    local board = Reserves.read(core, record, core.platform:serverTime())
    local id = next(board.hard)
    if number(4) == 1 then
        return id and core.calendar:keepPieceFor(record, id, Reserves.outside("Ospite"), "Ospite")
    end
    return id and core.calendar:keepPieceFor(record, id, one(world.players).guid)
end

local function change(core, record)
    local service, what = core.calendar, number(5)
    if what == 1 then
        return service:setReserveRules(record, { raid = one(raids) })
    elseif what == 2 then
        return service:setReserveRules(record, { count = number(5) })
    elseif what == 3 then
        return service:setReserveRules(record, { hidden = number(2) == 1 or "none" })
    elseif what == 4 then
        return service:closeReserves(record)
    end
    return service:reopenReserves(record)
end

local function move(core, record)
    local start = core.platform:serverTime() + 1200 + number(4000)
    local input = calendar.draft(core, { kind = "raid", capacity = 40, start = start, cutoff = start })
    return core.calendar:save(input, record, 1)
end

-- { weight, run }: the first two members organize.
local actions = {
    { 25, respond },
    { 35, choose },
    { 8, keep, true },
    { 8, keepFor, true },
    { 8, change, true },
    { 4, chooseOutside, true },
    { 4, move, true },
}
for _, action in ipairs(actions) do
    local run, organizers = action[2], action[3]
    action[2] = function(world)
        local player = organizers and world.players[number(2)] or one(world.players)
        local record = player.core and player.core.calendar:get(world.key)
        if record then
            world:tell(player.name, run(player.core, record, world))
        end
    end
end
actions[#actions + 1] = {
    12,
    function(world)
        local player = one(world.players)
        if player.core and number(2) == 1 then
            world:tell(player.name, "leaves the game")
            world:close(player)
            world:setPresence(player, 3)
        else
            world:tell(player.name, "starts the game")
            world:reload(player)
            world:setPresence(player, nil)
        end
    end,
}

-- What a client shows of the event, one line for each fact.
local function shown(core, key)
    local record, lines = core.calendar:get(key), {}
    if not record then
        return "no event"
    end
    local board = Reserves.read(core, record, core.platform:serverTime())
    for _, field in ipairs({ "raid", "count", "hidden", "manual", "closes", "closed" }) do
        lines[#lines + 1] = field .. " " .. tostring(board.rules[field])
    end
    for id, reason in pairs(board.hard) do
        lines[#lines + 1] = ("%d kept %s for %s"):format(
            id,
            reason,
            board.heirs[id] and board.heirs[id].guid or "-"
        )
    end
    for _, entry in ipairs(board.members) do
        for _, item in ipairs(entry.items) do
            lines[#lines + 1] = ("%d %s for %s"):format(item.id, item.state, tostring(entry.guid))
        end
    end
    for guid, response in pairs(record.responses) do
        lines[#lines + 1] = guid .. " answers " .. response.status
    end
    table.sort(lines)
    return table.concat(lines, "\n")
end

test("reserves played at random: every client ends with the same", function()
    Random.play(4, function(wrong)
        local ranks = {}
        for index = 1, 3 + number(5) do
            ranks[index] = { names[index], index < 3 and index or 6 }
        end
        local world, players = calendar.guild(ranks)
        for _, player in ipairs(players) do
            world:connect(player)
        end
        world:step(8)
        world.lag = number(5)
        world.bosses = os.getenv("BOSSES") ~= nil
        local lead = players[1].core
        local start = lead.platform:serverTime() + 1500 + number(3000)
        world.key = calendar.create(lead, { kind = "raid", capacity = 40, start = start, cutoff = start })
        world:step(6)
        lead.calendar:setReserveRules(lead.calendar:get(world.key), { raid = one(raids) })
        for _ = 1, 70 do
            Random.act(actions, world)
            world:step(number(40))
        end
        world:calm()
        for _, player in ipairs(players) do
            if not player.core then
                world:reload(player)
                world:setPresence(player, nil)
            end
        end
        world:step(400)
        local good = shown(players[1].core, world.key)
        for index = 2, #players do
            local own = shown(players[index].core, world.key)
            if own ~= good then
                wrong(("%s shows\n%s\nand not\n%s"):format(players[index].name, own, good))
            end
        end
    end)
end)
