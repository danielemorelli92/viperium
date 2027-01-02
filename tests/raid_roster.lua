-- The rosters of the guild: when everybody is free, who asks, what the officers decide
-- and what the guild hears of it.
local addon, World, equal, test = ...
local Codec, Week, Wire = addon.RosterWire, addon.RosterWeek, addon.RecordWire
local now = 1700000000
local today = Week.today(now)
local seats = { T = 2, H = 2, D = 6 }

-- The first ones lead the guild, the others create no raids.
local function guild(names, officers)
    local world, cores, players = World.new(), {}, {}
    for index, name in ipairs(names) do
        players[index] = world:player(name, index <= (officers or 1) and index or index + 2)
        cores[index] = world:connect(players[index])
    end
    world:step(90)
    return world, cores, players
end

local function draft(name, content)
    return {
        content = content or "barrowDeeps",
        name = name or "The Barrow Deeps",
        seats = { T = 2, H = 2, D = 6 },
        leads = {},
    }
end

local function standing(core, id, guid)
    return (core.raidRoster:standing(core.raidRoster:get(id), guid))
end

test("rosters: a week knows what was said from what never was", function()
    local week = Week.new()
    equal(Week.read(week, today), "unsaid")
    local friday = today
    while Week.weekday(friday) ~= 5 do
        friday = friday + 1
    end
    -- Before the first confirmation a click is the usual evening.
    Week.toggle(week, friday)
    equal(Week.read(week, friday), "usual")
    equal(Week.read(week, friday + 7), "usual")
    equal(Week.read(week, friday + 1), "no")
    Week.confirm(week, today)
    equal(Week.read(week, friday), "can")
    equal(Week.read(week, friday + 7), "usual")
    equal(Week.waits(week, today), false)
    equal(Week.waits(week, today + 7), true)
    -- From then on it is for that day only.
    Week.toggle(week, friday)
    equal(Week.read(week, friday), "no")
    equal(Week.read(week, friday + 7), "usual")
    equal(Week.differs(week, today), true)
    Week.toggle(week, friday)
    equal(Week.differs(week, today), false)
    Week.toggle(week, friday + 1)
    Week.always(week, today)
    equal(Week.read(week, friday + 8), "usual")
    equal(Week.differs(week, today), false)
    -- The hours are said once, and for a day only where they differ.
    equal(Week.hours(week, 44, 44), false)
    equal(Week.hours(week, 44, 50, friday), true)
    equal(select(2, Week.read(week, friday)), 44)
    equal(select(2, Week.read(week, friday + 1)), 42)
    equal(Week.hour(42) .. Week.hour(43) .. Week.hour(48) .. Week.hour(51), "2121:30241:30")
    Week.forget(week, friday + 1)
    equal(week.days[friday], nil)
end)

local function person(guid, roles, from, till, ready)
    local week = Week.new()
    week.usual, week.from, week.till = 127, from or 42, till or 48
    return { guid = guid, roles = roles, ready = ready ~= false, week = week }
end

test("rosters: the hour of an evening fills most seats, and counts who stays to the end", function()
    local people = {
        person("a", "T"),
        person("b", "H", 44, 50),
        person("c", "D", 44, 50),
        person("d", "D", 42, 50),
        person("e", "D", 42, 46),
        person("f", "D", 42, 50, false),
    }
    local evening = Week.evening(people, seats, today, 6)
    equal(evening.start, 44)
    equal(evening.total, 3)
    equal(evening.states.a.state, "until")
    equal(evening.states.a.hour, 48)
    equal(evening.states.e.hour, 46)
    equal(evening.lacks.T, 2)
    equal(evening.lacks.D, 4)
    -- Equal seats: the earliest hour.
    evening = Week.evening({ person("a", "T"), person("b", "T", 44, 50) }, seats, today, 6)
    equal(evening.start, 42)
    equal(evening.states.b.state, "from")
    -- Who has a seat elsewhere does not count, and is named.
    evening = Week.evening(people, seats, today, 6, function(guid)
        return guid == "b" and { name = "Hyjal Summit" } or nil
    end)
    equal(evening.states.b.name, "Hyjal Summit")
    equal(evening.total, 2)
end)

test("rosters: the best evenings are at most three, and none when nobody can", function()
    local people = { person("a", "T"), person("b", "H") }
    people[1].week.usual, people[2].week.usual = 127, 2 ^ (Week.weekday(today + 4) - 1)
    local byDay, best = Week.evenings(people, seats, today, 6)
    equal(#best, 3)
    equal(best[1].day, today + 4)
    equal(best[2].day, today)
    equal(byDay[today + 6].total, 1)
    people[1].week.usual, people[2].week.usual = 0, 0
    equal(#select(2, Week.evenings(people, seats, today, 6)), 0)
end)

test("rosters: an evening that could only have begun already is not proposed", function()
    local people = { person("a", "T"), person("b", "H", 44, 50) }
    local nine, ten = Week.moment(today, 42, now), Week.moment(today, 44, now)
    equal(Week.evening(people, seats, today, 6, nil, nine - 1).start, 42)
    -- At nine who is free from ten still can.
    equal(Week.evening(people, seats, today, 6, nil, nine).start, 44)
    equal(Week.evening(people, seats, today, 6, nil, ten), nil)
    equal(Week.evening({}, seats, today, 6, nil, nine), nil)
    local byDay, best = Week.evenings(people, seats, today, 6, nil, ten)
    equal(byDay[today], nil)
    equal(#best, 3)
    equal(best[1].day, today + 1)
end)

test("rosters: a record says only what the rules allow", function()
    local id = Codec.id(now - 100, "Player-1-0000000a")
    equal(Codec.born(id), now - 100)
    local day = today + 1
    local word = {
        changed = now,
        week = 5,
        roles = "TD",
        usual = 48,
        from = 42,
        till = 48,
        sure = today,
        days = { [day] = { free = true, from = 44, till = 50 }, [day + 1] = { free = false } },
        rosters = { [id] = { left = 0, asked = now } },
    }
    local text = Codec.word(word)
    local read = Codec.unpack(text, now)
    equal(Codec.word(read), text)
    equal(read.days[day].from, 44)
    equal(read.rosters[id].asked, now)
    local good = "W|%d|T|48|42|48|0|%s|%s"
    equal(Codec.unpack(good:format(now, "", ""), now) ~= nil, true)
    local wrong = {
        good:format(now + 999, "", ""),
        good:format(now, day .. "+44:44", ""),
        good:format(now, day .. "-42:44", ""),
        good:format(now, day .. "+," .. day .. "-", ""),
        good:format(now, "99999+", ""),
        good:format(now, "", id .. ":0"),
        good:format(now, "", id .. ":0:zzzzzzz"),
        good:format(now, "", "nothing:0:0"),
        good:format(now, "", ""):gsub("|T|", "|TT|"),
        good:format(now, "", ""):gsub("|48|42", "|128|42"),
        good:format(now, "", id .. ":0:0z!"),
        "X|1",
        "",
        "S|100|200|8|T",
        "S|200|100|1|T",
        "O|",
        "O|nobody:100:+:T",
        "L|",
        "L|Player-1-0000000a:1=x@1",
    }
    local roster = "R|%s|%s|%s|%s|%s|%s|%s|%s"
    local changed = text:match(":([0-9a-z]+)$")
    local function with(values)
        local all = { id, changed, "barrowDeeps", "2:2:6", "o", "", "Nome", "" }
        for index, value in pairs(values) do
            all[index] = value
        end
        return roster:format(unpack(all))
    end
    read = Codec.unpack(with({ [8] = "0000000AT5,0000000B-5,0000000Cd5,0000000D?6,0000000Ex7" }), now)
    equal(read.gone["0000000E"], now - 93)
    equal(read.decisions["0000000A"].role, "T")
    equal(read.decisions["0000000B"].inside, false)
    equal(read.asks["0000000C"].role, "D")
    equal(read.asks["0000000D"].at, now - 94)
    -- What a version to come adds at the end of a message or of a row hides nothing.
    read = Codec.unpack(good:format(now, "", id .. ":0:5:later") .. "|more|1", now)
    equal(read.rosters[id].asked, 5)
    read = Codec.unpack(with({ [8] = "0000000AT5:later,0000000B-5" }) .. "|more|1", now)
    equal(read.decisions["0000000A"].role, "T")
    equal(read.decisions["0000000B"].inside, false)
    read = Codec.unpack("L|Player-1-0000000a:1=" .. id .. "@5:later|more", now)
    equal(read.rows[1].id .. read.rows[1].at, id .. 5)
    -- A name cannot draw a link or a texture.
    equal(Codec.unpack(with({ [7] = "%7CHitem" }), now).name, "Hitem")
    for _, values in ipairs({
        { "abc" },
        { [2] = "1" },
        { [3] = "naxxramas" },
        { [4] = "0:0:0" },
        { [4] = "20:20:20" },
        { [5] = "q" },
        { [6] = "0A" },
        { [6] = "0000000A,0000000B,0000000C,0000000D" },
        { [7] = "" },
        { [7] = ("x"):rep(41) },
        { [7] = "%7" },
        { [8] = "0000000A*5" },
        { [8] = "0000000ATzzzzzz" },
    }) do
        wrong[#wrong + 1] = with(values)
    end
    for _, body in ipairs(wrong) do
        equal(Codec.unpack(body, now), nil, body)
    end
end)

test("rosters: the forty of a raid fit in one message, and who is in comes first", function()
    local born = now - 86400 * 300
    local roster = {
        id = Codec.id(born, "Player-1-0000000a"),
        changed = now,
        kind = "onyxiasLair",
        seats = { T = 4, H = 8, D = 28 },
        state = "o",
        name = ("à"):rep(20),
        leads = { "Player-1-0000000a", "Player-1-0000000b", "Player-1-0000000c" },
        decisions = {},
        asks = {},
        gone = {},
    }
    for index = 1, 200 do
        roster.decisions[("Player-1-%08X"):format(index)] =
            { at = now - index, inside = index > 150, role = "D" }
    end
    local body = Codec.roster(roster)
    equal(#Wire.frames(body, Codec.maxParts) <= Codec.maxParts, true)
    local read, inside = Codec.unpack(body, now), 0
    for _, row in pairs(read.decisions) do
        inside = inside + (row.inside and 1 or 0)
    end
    equal(inside, 50)
    equal(read.name, roster.name)
end)

test("rosters: who asks comes in only when an officer says so", function()
    local world, cores = guild({ "Alfa", "Beta", "Gamma" })
    local chief, member, other = cores[1].raidRoster, cores[2].raidRoster, cores[3]
    local me = cores[2].character
    equal(member:decides(), false)
    equal(member:create(draft()), nil)
    local id = chief:create(draft("Sera lunga"))
    world:step(20)
    equal(member:get(id).name, "Sera lunga")
    equal(member:propose(id), true)
    equal(member:propose(id), false)
    equal(standing(cores[2], id, me), "asked")
    world:step(20)
    equal(standing(cores[1], id, me), "asked")
    equal(member:decide(id, { { guid = me } }, true), false)
    equal(standing(cores[2], id, me), "asked")
    chief:decide(id, { { guid = me, role = "H" } }, false)
    world:step(20)
    equal(standing(cores[2], id, me), "later")
    -- Another click does not lift it.
    member:leave(id)
    world:step(20)
    equal(standing(cores[1], id, me), "out")
    member:propose(id)
    world:step(20)
    equal(standing(cores[1], id, me), "later")
    chief:decide(id, { { guid = me, role = "H" } }, true)
    world:step(20)
    for _, core in ipairs(cores) do
        equal(standing(core, id, me), "in")
        equal(#(core.raidRoster:rows(core.raidRoster:get(id))), 1)
    end
    -- Who leaves and asks again waits for another yes.
    member:leave(id)
    world:step(20)
    equal(standing(other, id, me), "out")
    member:propose(id)
    world:step(20)
    equal(standing(other, id, me), "asked")
    -- An officer adds who has no addon, and takes away who never asked.
    local target = other.character
    chief:decide(id, { { guid = target, role = "T" } }, true)
    equal(standing(cores[1], id, target), "in")
    chief:decide(id, { { guid = target } }, false)
    equal(standing(cores[1], id, target), "out")
end)

test("rosters: who asks before hearing the yes stays in", function()
    local world, cores = guild({ "Alfa", "Beta" })
    local id = cores[1].raidRoster:create(draft())
    world:step(20)
    local me = cores[2].character
    cores[1].raidRoster:decide(id, { { guid = me } }, true)
    cores[2].raidRoster:propose(id)
    world:step(20)
    equal(standing(cores[1], id, me), "in")
    equal(standing(cores[2], id, me), "in")
end)

test("rosters: two officers change one in the same second and all read the same", function()
    local world, cores = guild({ "Alfa", "Beta", "Gamma" }, 2)
    local id = cores[1].raidRoster:create(draft())
    world:step(20)
    cores[1].raidRoster:change(id, { name = "Uno" })
    cores[2].raidRoster:change(id, { name = "Due" })
    local target = cores[3].character
    cores[1].raidRoster:decide(id, { { guid = target, role = "T" } }, true)
    cores[2].raidRoster:decide(id, { { guid = target } }, false)
    world:step(30)
    for _, core in ipairs(cores) do
        equal(core.raidRoster:get(id).name, "Uno")
        equal(standing(core, id, target), standing(cores[1], id, target))
    end
end)

test("rosters: the officers repeat all, also who asked and is away, and a closed one stays closed", function()
    local world, cores, players = guild({ "Alfa", "Beta", "Gamma" }, 2)
    local id = cores[1].raidRoster:create(draft())
    world:step(20)
    cores[3].raidRoster:propose(id)
    world:step(20)
    world:logout(players[1])
    world:logout(players[3])
    world:step(20)
    local late = world:connect(world:player("Delta", 4))
    world:step(120)
    equal(standing(late, id, players[3].guid), "asked")
    local gone = cores[2].raidRoster
    equal(gone:change(id, { state = "x" }), true)
    world:step(20)
    equal(late.raidRoster:get(id), nil)
    local back = world:connect(players[1], players[1].db)
    world:setPresence(players[1], nil)
    world:step(150)
    equal(back.raidRoster:get(id), nil)
    equal(late.raidRoster:get(id), nil)
end)

test("rosters: who plays from another computer takes back nothing of what was said", function()
    local world, cores, players = guild({ "Alfa", "Beta", "Gamma" }, 2)
    local id, me = cores[1].raidRoster:create(draft()), players[3].guid
    world:step(20)
    local function everywhere(wanted, what)
        for _, player in ipairs(players) do
            equal(standing(player.core, id, me), wanted, what .. ", for " .. player.name)
        end
    end
    -- An evening said there, before or after the officers have repeated what was asked.
    local function evening(wait)
        world:connect(players[3])
        world:step(wait)
        local service = players[3].core.raidRoster
        equal(service:toggle(Week.today(players[3].core.platform:serverTime()) + 1), true)
        world:step(150)
    end
    cores[3].raidRoster:propose(id)
    world:step(20)
    evening(10)
    everywhere("asked", "said at once")
    evening(150)
    everywhere("asked", "said later")
    -- Let in, then gone: an evening does not bring it back, and to ask again is to ask.
    equal(players[1].core.raidRoster:decide(id, { { guid = me, role = "D" } }, true), true)
    world:step(20)
    everywhere("in", "let in")
    players[3].core.raidRoster:leave(id)
    world:step(20)
    evening(150)
    everywhere("out", "gone")
    equal(players[3].core.raidRoster:propose(id), true)
    world:step(20)
    everywhere("asked", "asked again")
end)

test("rosters: who left has left also for the officer who was away", function()
    local world, cores, players = guild({ "Alfa", "Beta", "Gamma" }, 2)
    local service, me = cores[1].raidRoster, players[3].guid
    local id = service:create(draft())
    service:decide(id, { { guid = me, role = "D" } }, true)
    world:step(20)
    equal(standing(cores[2], id, me), "in")
    local saved = cores[2].db
    world:logout(players[2])
    cores[3].raidRoster:leave(id)
    world:step(20)
    -- Who left is not there to say it again.
    world:logout(players[3])
    world:connect(players[2], saved)
    world:setPresence(players[2], 1)
    world:step(150)
    equal(standing(players[2].core, id, me), "out")
    -- The officers repeat it for a month.
    local function named()
        local at = cores[1].platform:serverTime()
        return Codec.unpack(service:bodies()[id], at).gone[Codec.short(me)] ~= nil
    end
    equal(named(), true)
    local roster, month = service:get(id), 31 * 86400
    local own = service:data().words[me].rosters[id]
    own.left, roster.decisions[me].at = own.left - month, roster.decisions[me].at - month
    equal(service:standing(roster, me), "out")
    equal(named(), false)
end)

test("rosters: nobody decides for the officers, and no word is said for another", function()
    local world, cores = guild({ "Alfa", "Beta", "Gamma" })
    local id = cores[1].raidRoster:create(draft())
    world:step(20)
    local roster = cores[1].raidRoster:get(id)
    local row = Codec.unpack(cores[1].raidRoster:bodies()[id], cores[1].platform:serverTime())
    row.name, row.changed = "Preso", roster.changed + 50
    equal(cores[1].raidRoster:acceptSnapshot(row, cores[2].character), false)
    equal(roster.name, "The Barrow Deeps")
    equal(cores[3].raidRoster:acceptSnapshot({ kind = "L", rows = {} }, cores[2].character), false)
    equal(cores[3].raidRoster:acceptSnapshot(row, "Player-1-0000FFFF"), false)
    equal(cores[3].raidRoster:acceptSnapshot(row, cores[3].character), false)
end)

test("rosters: the evenings of the version before are usual ones, and its members can be carried", function()
    local world, cores = guild({ "Alfa", "Beta", "Gamma" })
    local at = cores[1].platform:serverTime()
    local beta, gamma = cores[2].character, cores[3].character
    for index = 2, 3 do
        local row = Codec.unpack(("S|%d|%d|%d|D"):format(at, at, index), at)
        equal(cores[1].raidRoster:acceptSnapshot(row, cores[index].character), true)
    end
    local friday = Week.today(at)
    while Week.weekday(friday) ~= 5 do
        friday = friday + 1
    end
    equal(Week.read(cores[1].raidRoster:week(beta), friday + 1), "usual")
    equal(Week.read(cores[1].raidRoster:week(beta), friday), "no")
    equal(cores[1].raidRoster:formerMembers()[gamma], false)
    local id = cores[1].raidRoster:create(draft(), "former")
    world:step(20)
    equal(standing(cores[2], id, beta), "in")
    equal(#(cores[1].raidRoster:rows(cores[1].raidRoster:get(id))), 2)
    -- Another roster starts from that one; its people stay in both.
    world:step(5)
    local second = cores[1].raidRoster:create(draft("Hyjal Summit", "hyjalSummit"), id)
    equal(standing(cores[1], second, gamma), "in")
    equal(standing(cores[1], id, gamma), "in")
end)

test("rosters: what was said with the version before is told in the new words", function()
    local world, cores, players = guild({ "Alfa", "Beta" })
    local at = cores[2].platform:serverTime()
    cores[2].raidRoster:data(true).members[cores[2].character] =
        { at = at, changed = at, evenings = 6, roles = "D" }
    world:step(60)
    local word = cores[1].guild.raidRoster.words[players[2].guid]
    equal(word.usual, 96)
    equal(word.week, 0)
end)

test("rosters: the evenings are of the person, for every character of the account", function()
    local _, cores = guild({ "Alfa", "Beta", "Gamma" })
    local service, core = cores[2].raidRoster, cores[2]
    service:toggle(Week.today(core.platform:serverTime()))
    service:confirm()
    local word = core.guild.raidRoster.words[core.character]
    local other = cores[3].character
    core.guild.members[other] = core.guild.members[other] or {}
    core.guild.raidRoster.words[other] = {
        changed = 5,
        week = word.week + 10,
        roles = "T",
        usual = 3,
        from = 44,
        till = 50,
        sure = word.sure,
        days = {},
        rosters = {},
    }
    service:checkOwn(core.platform:serverTime())
    equal(word.usual, 3)
    equal(word.from, 44)
    equal(word.roles ~= "T", true)
end)

test("rosters: an event belongs to the only roster of its raid until there is a second one", function()
    local world, cores = guild({ "Alfa", "Beta" })
    local core, service = cores[1], cores[1].raidRoster
    local first = service:create(draft())
    local at = core.platform:serverTime()
    local _, key = core.calendar:save({
        kind = "raid",
        title = "The Barrow Deeps",
        description = "",
        location = "",
        start = at + 86400,
        cutoff = at + 86400,
        duration = 180,
        capacity = 10,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 2,
        damage = 6,
    }, nil, 1)
    assert(key, "no event")
    equal(service:dates(at)[1].roster.id, first)
    world:step(5)
    local second = service:create(draft("Secondo"))
    equal(service:dates(at)[1].roster.id, first)
    world:step(20)
    equal(cores[2].raidRoster:dates(at)[1].roster.id, first)
    service:link(key, second)
    world:step(20)
    equal(cores[2].raidRoster:dates(at)[1].roster.id, second)
    -- Who has a seat there is not free for another evening at those hours.
    local response = core.calendar:respond(core.calendar:get(key), "C", "T")
    equal(response, "calendarResponseSaved")
    local taken, mine = service:taken(service:get(first), service:dates(at), at)
    local day = Week.today(at + 86400)
    equal(mine[day], true)
    local start = math.floor((addon.CalendarDate.toRome(at + 86400) % 86400) / 1800)
    equal(taken(core.character, day, start, 6).name, "Secondo")
    equal(taken(core.character, day + 1, start, 6), nil)
    equal(taken(cores[2].character, day, start, 6), nil)
end)

test("rosters: damaged saved data is dropped", function()
    local _, cores = guild({ "Alfa", "Beta" })
    local core = cores[1]
    local service = core.raidRoster
    core.guild.raidRoster = { members = 5, words = { [core.character] = 7 }, rosters = { x = 3, y = {} } }
    service:data().links.x = 5
    service:data().members[core.character] = { at = 1, changed = 1, evenings = 9, roles = "T" }
    service:data().words[cores[2].character] = { changed = "x", days = {}, rosters = {} }
    service:prune()
    for _, part in ipairs({ "members", "words", "rosters", "links" }) do
        equal(next(service:data()[part]), nil, part)
    end
end)
