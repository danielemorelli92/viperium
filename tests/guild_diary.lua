-- What the guild reaches, who comes and who leaves (GuildDiary): found by comparing
-- two readings, never from the first one.
local addon, World, equal, test = ...
local Diary = addon.GuildDiary
local DAY = 86400

-- Five in the guild, the first one online with the addon.
local function guild()
    local world = World.new()
    for index, name in ipairs({ "Leader", "Healer", "Fighter", "Scout", "Smith" }) do
        local player = world:player(name, index)
        player.classID, player.level = 1, 55
    end
    local core = world:connect(world.players[1])
    world:step(4)
    local diary = Diary.of(core)
    -- The roster and the profiles again, `seconds` later.
    local function read(seconds)
        world.now = world.now + seconds
        core:rosterChanged()
        world:step(8)
        diary.nextRound = nil
        world:step(4)
    end
    read(20)
    return core, diary, world, read
end

local function titles(diary, core)
    local names = {}
    for index, entry in ipairs(diary:recent(core.platform:serverTime())) do
        names[index] = entry.title .. (entry.greets and " +" or "")
    end
    return table.concat(names, "; ")
end

local function profiles(core, known)
    local read = core.profiles.memberProfile
    function core.profiles.memberProfile(service, guid)
        return known[guid] or read(service, guid)
    end
end

test("diary: who was already at the last level has reached nothing, who gets there has", function()
    local core, diary, world, read = guild()
    equal(titles(diary, core), "")
    world.players[2].level = 60
    world.players[1].level = 60
    local newcomer = world:player("Ready", 6)
    newcomer.classID, newcomer.level = 1, 60
    read(20)
    equal(titles(diary, core), "Leader Fixture è al 60; Healer Fixture è al 60 +")
    read(20)
    equal(#core.guild.diary.milestones, 2)
    read(8 * DAY)
    equal(titles(diary, core), "")
    equal(#core.guild.diary.milestones, 0)
end)

test("diary: a profession counts when it was seen below the top before", function()
    local core, diary, world, read = guild()
    local smith, healer = world.players[5].guid, world.players[2].guid
    local function with(rank)
        return { professions = { values = { { id = 164, name = "Blacksmithing", rank = rank } } } }
    end
    local known = { [smith] = with(290), [healer] = with(300) }
    profiles(core, known)
    read(40)
    equal(titles(diary, core), "")
    known[smith] = with(300)
    read(40)
    equal(titles(diary, core), "Smith Fixture: " .. addon.L.professionNames[164] .. " a 300 +")
    read(40)
    equal(#core.guild.diary.milestones, 1)
end)

test("diary: the first raid is of at least two guildmates and after the count began", function()
    local core, diary, world, read = guild()
    local healer, fighter = world.players[2].guid, world.players[3].guid
    local at = core.platform:serverTime()
    local function with(key, time, mates)
        return { combat = { runs = { { key = key, at = time, mates = mates } } } }
    end
    local known = { [healer] = with("onyxiasLair", at + 30, 1) }
    profiles(core, known)
    read(40)
    equal(titles(diary, core), "")
    known[healer] = with("onyxiasLair", at + 50, 20)
    read(40)
    equal(titles(diary, core), "Onyxia's Lair: la prima volta della gilda +")
    -- Somebody comes back with an older one: it was not the first.
    known[fighter] = with("onyxiasLair", at - 5 * DAY, 20)
    read(40)
    equal(titles(diary, core), "")
    known[fighter] = with("maraudon", at + 90, 5)
    read(40)
    equal(titles(diary, core), "")
end)

test("diary: one click, one line in the guild chat, once", function()
    local core, diary, world, read = guild()
    local said = {}
    core.platform.api.C_ChatInfo = setmetatable({
        SendChatMessage = function(text, kind)
            said[#said + 1] = kind .. ": " .. text
        end,
    }, { __index = core.platform.api.C_ChatInfo })
    world.players[1].level, world.players[4].level = 60, 60
    read(20)
    equal(#said, 0, "nothing is written by itself")
    local shown = diary:recent(core.platform:serverTime())
    for _, entry in ipairs(shown) do
        diary:greet(entry.row)
        diary:greet(entry.row)
    end
    equal(#said, 1)
    assert(said[1]:find("^GUILD: ") and said[1]:find("Scout") and not said[1]:find("[{}]"), said[1])
    equal(titles(diary, core):find("+", 1, true), nil)
    for kind, texts in pairs(addon.L.diary.greetings) do
        for _, text in ipairs(texts) do
            assert(#text < 180, kind)
        end
    end
end)

test("diary: who leaves is missing from two whole lists, and half a list says nothing", function()
    local core, diary, world, read = guild()
    local function moves()
        local board, names = diary:moves(core.platform:serverTime(), 7), {}
        for _, key in ipairs({ "came", "left" }) do
            for _, row in ipairs(board[key]) do
                names[#names + 1] = key .. " " .. row.name
            end
        end
        return table.concat(names, ", "), board
    end
    equal(moves(), "")
    local scout = world.players[4]
    scout.guild = 99
    read(30)
    equal(moves(), "", "one reading is not enough")
    scout.guild = 17
    read(90)
    scout.guild = 99
    read(90)
    equal(moves(), "", "who is back starts again")
    read(90)
    local text, board = moves()
    equal(text, "left Scout Fixture")
    equal(board.left[1].came, nil, "who was there from the beginning has no entry date")
    -- A list with members that cannot be read, then one cut in half.
    local members = core.platform.api.C_Club.GetClubMembers
    core.platform.api.C_Club.GetClubMembers = function(...)
        local ids = members(...)
        return { ids[1] }
    end
    for _ = 1, 4 do
        read(90)
    end
    equal(moves(), "left Scout Fixture")
    core.platform.api.C_Club.GetClubMembers = members
    core.platform.api.GetNumGuildMembers = function()
        return 9
    end
    world.players[3].guild = 99
    for _ = 1, 4 do
        read(90)
    end
    equal(moves(), "left Scout Fixture", "the game says that there are more")
    core.platform.api.GetNumGuildMembers = nil
    read(90)
    read(90)
    equal(moves(), "left Fighter Fixture, left Scout Fixture")
end)

test("diary: newcomers have a date, and after a month whether they stayed", function()
    local core, diary, world, read = guild()
    local start = core.platform:serverTime()
    read(2 * DAY)
    local second
    for index, name in ipairs({ "Uno", "Due", "Tre" }) do
        local player = world:player(name, 6)
        player.classID, player.level = 1, 20
        second = index == 2 and player or second
    end
    read(2 * DAY)
    local board = diary:moves(core.platform:serverTime(), 7)
    equal(#board.came, 3)
    assert(board.came[1].from >= start + 2 * DAY and board.came[1].to > board.came[1].from + 2 * DAY - 60)
    equal(board.new, nil)
    second.guild = 99
    read(DAY)
    read(DAY)
    board = diary:moves(core.platform:serverTime(), 7)
    equal(#board.left, 1)
    equal(board.left[1].came[2], board.came[1].to)
    read(31 * DAY)
    board = diary:moves(core.platform:serverTime(), 7)
    equal(#board.came + #board.left, 0)
    equal(board.stayed .. " " .. board.new, "2 3")
    read(150 * DAY)
    equal(#core.guild.diary.came + #core.guild.diary.left, 0)
end)
