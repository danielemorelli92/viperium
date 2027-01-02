-- The hour before a raid played at random on several clients (RaidCheck): gear that wears
-- out, potions bought and drunk, reloads, who leaves the game and comes back, who changes
-- the answer. In the end who organizes knows of everybody in the game what is true, and
-- nobody has spoken more than it should.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, Random, equal)
local bags = assert(loadfile("tests/raid_bags.lua"))()
local number, one = Random.number, Random.one
local Check = addon.RaidCheck
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local mongoose, dumplings = 13452, 20452

local function back(world, player)
    world:reload(player)
    player.dress()
    world:setPresence(player, 1)
    player.starts = player.starts + 1
end

local actions = {
    {
        40,
        function(world)
            local player = one(world.players)
            player.carries.repair = one({ 0, 5, 30, 48, 52, 55, 70, 100 })
            world:tell(player.name, "gear at", player.carries.repair)
        end,
    },
    {
        25,
        function(world)
            local player = one(world.players)
            local id = one({ mongoose, dumplings })
            player.carries.items[id] = number(2) - 1
            world:tell(player.name, id, player.carries.items[id])
        end,
    },
    {
        15,
        function(world)
            local player = one(world.players)
            if player.core and number(2) == 1 then
                world:close(player)
                world:setPresence(player, 3)
                world:tell(player.name, "leaves the game")
            else
                back(world, player)
                world:tell(player.name, "starts the game")
            end
        end,
    },
    {
        10,
        function(world)
            local player = one(world.players)
            local service = player.core and player.core.calendar
            local record = service and service:get(world.key)
            if record then
                local status = one({ "C", "R", "N" })
                service:respond(record, status, "D")
                world:tell(player.name, "says", status)
            end
        end,
    },
}

test("the hour before a raid played at random: who organizes knows what is true", function()
    Random.play(6, function(wrong)
        local world = Random.new()
        for index = 1, 3 + number(5) do
            local player = world:player(names[index], index)
            player.presence, player.classID, player.level, player.starts = 1, 1, 60, 1
            player.index = index
            world:connect(player)
            player.dress = bags(player, { repair = 100, items = {} })
            player.dress()
        end
        world:step(30)
        local lead = world.players[1]
        local start = lead.core.platform:serverTime() + 3900
        world.key = calendar.create(lead.core, {
            kind = "raid",
            title = "The Barrow Deeps",
            location = "The Barrow Deeps",
            capacity = 40,
            duration = 180,
            start = start,
            cutoff = start,
        })
        world:step(90)
        for _, player in ipairs(world.players) do
            local service = player.core.calendar
            service:respond(service:get(world.key), one({ "C", "C", "R" }), "D")
        end
        world.lag = number(5)
        world.bosses = number(2) == 1 or nil
        local from = world.now
        for _ = 1, 60 do
            Random.act(actions, world)
            world:step(number(50))
        end
        world:calm()
        for _, player in ipairs(world.players) do
            if not player.core then
                back(world, player)
            end
        end
        -- Long enough for the last change to be told.
        world:step(420)
        if os.getenv("STORY") then
            for _, packet in ipairs(world.traffic) do
                if packet.prefix == Check.prefix then
                    world:tell(packet.at, packet.from.name, packet.message)
                end
            end
        end
        local at = lead.core.platform:serverTime()
        local check, record = lead.core.raidCheck, lead.core.calendar:get(world.key)
        if at >= start + Check.late then
            wrong("the evening took too long")
        end
        local questions = world:count(from, function(packet)
            return packet.prefix == Check.prefix and packet.message:find("Q|", 1, true) ~= nil
        end)
        for _, player in ipairs(world.players) do
            local answer, said = record.responses[player.guid], check:of(world.key, player.guid)
            local carries = player.carries
            if answer and answer.status ~= "N" then
                local truth = {
                    repair = carries.repair,
                    drinks = (carries.items[mongoose] or 0) > 0,
                    food = (carries.items[dumplings] or 0) > 0,
                }
                local good = table.concat(Check.lacks(truth), ", "):gsub("%d+", "")
                local told = said and table.concat(Check.lacks(said), ", "):gsub("%d+", "") or "nothing"
                if told ~= good then
                    wrong(("%s: %s instead of %s"):format(player.name, told, good))
                end
            end
            local spoken = world:count(from, function(packet)
                return packet.prefix == Check.prefix
                    and packet.from == player
                    and packet.message:find("S|", 1, true) ~= nil
            end)
            -- Once at every start, once every five minutes and once for every question.
            local most = math.ceil((world.now - from) / Check.every) + 1 + player.starts + questions
            if spoken > most then
                wrong(("%s has spoken %d times, %d at most"):format(player.name, spoken, most))
            end
        end
    end)
end)
