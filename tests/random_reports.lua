-- The raid evenings played at random on several clients: who comes late, leaves before the
-- others, reloads, leaves the game or finds itself in a fight where the client hides who
-- is there, while two raids may go on together. Somebody never goes, and is away when the
-- evening ends. The day after they come back one at a time: in the end every client tells
-- the same.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, Random, equal)
local Group = assert(loadfile("tests/raid_group.lua"))()
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local raids = {
    { "The Barrow Deeps", { 3483, 3489, 3484, 3491 } },
    { "Onyxia's Lair", { 1084 } },
}

local function enter(world, player, group)
    for _, other in ipairs(world.groups) do
        other.inside[player] = nil
    end
    player.raids = group ~= nil or nil
    player.group = group
    if group then
        group.inside[player] = true
    end
end

local function back(world, player)
    world:reload(player)
    world:setPresence(player, 1)
    -- One reader of the group for both raids: the one it is in now.
    for _, group in ipairs(world.groups) do
        if group == (player.group or world.groups[1]) then
            group:attach(player)
        end
    end
end

local function silence(group, on)
    for player in pairs(group.inside) do
        player.silenced = on or nil
    end
end

local actions = {
    {
        40,
        function(world)
            local group = one(world.groups)
            if group.fight then
                local won = number(3) == 1
                silence(group, false)
                group:finish(group.fight, nil, won)
                group.down[group.fight] = won or nil
                group.fight, group.hides = nil, nil
                world:tell(group.name, won and "a boss falls" or "a try")
                return
            end
            local left = {}
            for _, encounter in ipairs(group.encounters) do
                left[#left + 1] = not group.down[encounter] and encounter or nil
            end
            group.fight = one(left)
            if group.fight and next(group.inside) then
                -- The client may hide who is there as soon as the fight begins.
                group.hides = number(2) == 1 or nil
                group:pull(group.fight)
                silence(group, true)
                world:tell(group.name, "pulls", group.fight)
            else
                group.fight = nil
            end
        end,
    },
    {
        25,
        function(world)
            local player = one(world.players)
            if player.core and not player.silenced and not player.stays then
                local group = number(3) > 1 and one(world.groups) or nil
                if not (group and group.fight) then
                    enter(world, player, group)
                    if group then
                        group:attach(player)
                    end
                    world:tell(player.name, group and "enters " .. group.name or "goes out")
                end
            end
        end,
    },
    {
        15,
        function(world)
            local player = one(world.players)
            if player.core and number(2) == 1 and not player.group then
                world:close(player)
                world:setPresence(player, 3)
                world:tell(player.name, "leaves the game")
            elseif not (player.group and player.silenced) then
                back(world, player)
                world:tell(player.name, "starts the game")
            end
        end,
    },
    {
        10,
        function(world)
            world.now = world.now + 60 * number(20)
        end,
    },
}

local function leave(world, player)
    if player.core then
        world:close(player)
        world:setPresence(player, 3)
    end
end

-- Whoever logs in may find nobody of the raid in the game.
local function dayAfter(world)
    local order = {}
    for index, player in ipairs(world.players) do
        leave(world, player)
        table.insert(order, number(index), player)
    end
    for _, player in ipairs(order) do
        back(world, player)
        world:tell(player.name, "comes back the day after")
        world:step(30 + number(200))
    end
    world:step(300)
end

test("raid evenings played at random: every client ends with the same story", function()
    Random.play(6, function(wrong)
        local world = Random.new()
        for index = 1, 3 + number(5) do
            local player = world:player(names[index], index)
            player.presence, player.classID, player.level = 1, 1, 60
            world:connect(player)
        end
        world:step(30)
        world.groups = {}
        local leader = world.players[1].core
        for index, raid in ipairs(raids) do
            local group = Group.new(world, raid[1])
            group.encounters, group.down, group.strangers = raid[2], {}, number(2) - 1
            world.groups[index] = group
            local start = leader.platform:serverTime() + number(3000)
            group.key = calendar.create(leader, {
                kind = "raid",
                title = raid[1],
                location = raid[1],
                capacity = 40,
                duration = 180,
                start = start,
                cutoff = start,
            })
        end
        for _, player in ipairs(world.players) do
            world.groups[1]:attach(player)
        end
        for index, player in ipairs(world.players) do
            player.stays = index > 2 and number(2) == 1 or nil
        end
        world:step(90)
        world.lag = number(5)
        for _ = 1, 90 do
            Random.act(actions, world)
            world:step(number(20))
        end
        -- Everybody goes home.
        for _, group in ipairs(world.groups) do
            silence(group, false)
            group.fight, group.hides = nil, nil
        end
        for _, player in ipairs(world.players) do
            enter(world, player, nil)
            if player.stays then
                leave(world, player)
            elseif not player.core then
                back(world, player)
            end
        end
        world:step(200)
        dayAfter(world)
        local Report = addon.RaidReport
        for _, group in ipairs(world.groups) do
            local first = world.players[1].core.raidReport:of(group.key)
            local good = first and Report.codec.encode(group.key, first) or "nothing"
            world:tell(good)
            for index = 2, #world.players do
                local player = world.players[index]
                local own = player.core.raidReport:of(group.key)
                local text = own and Report.codec.encode(group.key, own) or "nothing"
                if text ~= good then
                    wrong(("%s\n  %s\n  %s %s"):format(player.name, text, world.players[1].name, good))
                end
            end
        end
    end)
end)
