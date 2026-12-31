-- The rules of a roll for a piece of loot (LootRoll): the clock, the slow
-- connections, what counts and who wins.
local addon, _, equal, test = ...
local Roll = addon.LootRoll

local function id(index)
    return ("Player-1-%08X"):format(index)
end

local function everybody()
    return true
end

-- A roll among `count` people, started at 105 after the presentation; `addons`
-- of them have been heard.
local function start(count, options, addons)
    options = options or {}
    local people = {}
    for index = 1, count do
        people[id(index)] = true
    end
    local roll = Roll.new({
        id = 1,
        mode = options.mode or "F",
        copies = options.copies,
        people = people,
        at = 100,
    })
    for index = 1, addons or count do
        roll:signal(id(index), 101)
    end
    roll:start(105)
    return roll
end

-- The signals of who has still to choose, every two seconds, and the time.
local function run(roll, from, to, talking, online)
    for at = from, to do
        for _, index in ipairs(talking or {}) do
            if at % 2 == 0 then
                roll:signal(id(index), at)
            end
        end
        roll:check(at, online or everybody)
    end
end

test("nothing counts before the start and the first roll of each one after it", function()
    local people = { [id(1)] = true }
    local roll = Roll.new({ id = 1, mode = "S", people = people, at = 100 })
    equal(roll:rolled(id(1), 90, 1, 100, 102), "early")
    roll:start(105, 10)
    equal(roll:rolled(id(1), 90, 1, 1000, 106), "range")
    equal(roll:rolled(id(1), 90, 90, 100, 106), "range")
    equal(roll:rolled(id(2), 90, 1, 100, 106), "outside")
    equal(roll:rolled(id(1), 12, 1, 100, 107), "taken")
    equal(roll:rolled(id(1), 99, 1, 100, 108), "again")
    equal(roll:ranking()[1].value, 12)
    equal(#roll.ignored, 4)
end)

test("ten seconds when everybody has the addon, fifteen when somebody has not", function()
    equal(start(3).seconds, 10)
    equal(start(3, nil, 2).seconds, 15)
end)

test("the roll ends as soon as everybody has answered", function()
    local roll = start(3)
    roll:signal(id(1), 106, "N", 1)
    roll:rolled(id(1), 40, 1, 100, 106)
    roll:signal(id(2), 106, "P", 1)
    roll:check(107, everybody)
    equal(roll.phase, "open")
    roll:signal(id(3), 107, "G", 2)
    roll:rolled(id(3), 95, 1, 100, 107)
    equal(roll:check(108, everybody), true)
    equal(roll.phase, "done")
    -- Need comes before Greed, whatever the number.
    equal(roll:result()[1], id(1))
end)

test("who sends signals and does not choose passes at the end", function()
    local roll = start(2)
    roll:rolled(id(1), 40, 1, 100, 106)
    run(roll, 106, 115, { 2 })
    equal(roll.phase, "done")
    equal(#roll:ranking(), 1)
end)

test("signals that stop are a slow connection: fifteen seconds more", function()
    local roll = start(2)
    roll:rolled(id(1), 40, 1, 100, 106)
    run(roll, 106, 109, { 2 })
    run(roll, 110, 116)
    equal(roll.phase, "waiting")
    equal(roll:awaited(116)[1].reason, "slow")
    equal(roll:rolled(id(2), 77, 1, 100, 121), "taken")
    roll:check(123, everybody)
    equal(roll.phase, "done")
    equal(roll:result()[1], id(2))
    -- Without a number the wait has an end.
    local other = start(2)
    other:rolled(id(1), 40, 1, 100, 106)
    run(other, 106, 129)
    equal(other.phase, "waiting")
    run(other, 130, 130)
    equal(other.phase, "done")
end)

test("a press in time holds although the number comes late", function()
    local roll = start(2)
    roll:rolled(id(1), 40, 1, 100, 106)
    roll:signal(id(2), 112, "N", 7)
    run(roll, 113, 116, { 2 })
    equal(roll.phase, "waiting")
    equal(roll:rolled(id(2), 77, 1, 100, 119), "taken")
    equal(roll:result()[1], id(2))
end)

test("a late roll without a slow connection is seen and not counted", function()
    local roll = start(2)
    roll:rolled(id(1), 40, 1, 100, 106)
    run(roll, 106, 115, { 2 })
    equal(roll:rolled(id(2), 91, 1, 100, 118), "late")
    equal(roll:ranking()[2].late, 3)
    equal(roll:result()[1], id(1))
    equal(roll:accept(id(2)), true)
    equal(roll:result()[1], id(2))
    -- Who passed cannot come back.
    local other = start(1)
    other:signal(id(1), 106, "P", 1)
    other:check(107, everybody)
    equal(other:rolled(id(1), 91, 1, 100, 108), "over")
end)

test("who lost the connection has a minute, and time to press when back", function()
    local roll = start(2)
    local away = true
    local function online(guid)
        return not (away and guid == id(2))
    end
    roll:rolled(id(1), 40, 1, 100, 106)
    run(roll, 106, 150, nil, online)
    equal(roll.phase, "waiting")
    equal(roll:awaited(150)[1].reason, "gone")
    away = false
    run(roll, 151, 160, { 2 }, online)
    equal(roll.phase, "waiting")
    equal(roll:rolled(id(2), 77, 1, 100, 160), "taken")
    -- Who gives the loot may stop waiting.
    local other = start(2)
    away = true
    other:rolled(id(1), 40, 1, 100, 106)
    run(other, 106, 120, nil, online)
    other:leave(id(2))
    other:check(121, online)
    equal(other.phase, "done")
end)

test("when most signals stop together the clock stands for everybody", function()
    local roll = start(5)
    run(roll, 106, 108, { 1, 2, 3, 4, 5 })
    run(roll, 109, 125)
    equal(roll.phase, "open")
    equal(roll.still, true)
    run(roll, 126, 126, { 1, 2, 3, 4, 5 })
    equal(roll.still, nil)
    assert(roll.endsAt > 126)
    -- Not for ever.
    run(roll, 127, 300)
    equal(roll.phase, "done")
end)

test("who is equal is found for one piece and for two", function()
    local roll = start(3)
    for index, value in ipairs({ 80, 80, 20 }) do
        roll:rolled(id(index), value, 1, 100, 106)
    end
    local winners, tied, left = roll:result()
    equal(#winners, 0)
    equal(#tied, 2)
    equal(left, 1)
    local two = start(3, { copies = 2 })
    for index, value in ipairs({ 90, 80, 80 }) do
        two:rolled(id(index), value, 1, 100, 106)
    end
    winners, tied, left = two:result()
    equal(winners[1], id(1))
    equal(#tied, 2)
    equal(left, 1)
    -- Room for both: nobody rolls again.
    local three = start(3, { copies = 2 })
    for index, value in ipairs({ 80, 80, 20 }) do
        three:rolled(id(index), value, 1, 100, 106)
    end
    winners, tied, left = three:result()
    equal(#winners, 2)
    equal(#tied, 0)
    equal(left, 0)
end)

test("a roll written in the chat is Need until who gives the loot moves it", function()
    local roll = start(2, nil, 1)
    roll:rolled(id(2), 80, 1, 100, 106)
    roll:signal(id(1), 107, "N", 2)
    roll:rolled(id(1), 30, 1, 100, 107)
    equal(roll:result()[1], id(2))
    equal(roll:turn(id(2)), true)
    equal(roll:result()[1], id(1))
    -- With a soft reserve there is only Need.
    local soft = start(1, { mode = "S" })
    soft:signal(id(1), 106, "G", 1)
    soft:rolled(id(1), 30, 1, 100, 106)
    equal(soft:ranking()[1].choice, "N")
    equal(soft:turn(id(1)), false)
end)

test("numbers the client hides leave the choice to who gives the loot", function()
    local roll = start(2)
    roll:signal(id(1), 106, "N", 1)
    roll:unread()
    roll:signal(id(2), 107, "N", 2)
    roll:unread()
    roll:check(108, everybody)
    equal(roll.phase, "done")
    equal(roll:blind(), true)
    equal(#roll:ranking(), 0)
end)
