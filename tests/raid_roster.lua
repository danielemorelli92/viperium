-- The roster of the raids: who wants to come, the evenings, what an officer decides
-- and what the guild hears of it.
local addon, World, equal, test = ...
local Roster, Wire = addon.RaidRoster, addon.RecordWire
local Codec = Roster.codec
local now = 1700000000
local other = "Player-1-00000002"

-- The first one leads the guild, the others create no raids.
local function guild(names)
    local world, cores, players = World.new(), {}, {}
    for index, name in ipairs(names) do
        players[index] = world:player(name, index == 1 and 1 or index + 2)
        cores[index] = world:connect(players[index])
    end
    world:step(90)
    return world, cores, players
end

local function inside(core, guid)
    return (core.raidRoster:of(guid))
end

test("roster: a record says only what the rules allow", function()
    local row = Codec.unpack("S|100|200|5|TD", now)
    equal(row.evenings, 5)
    equal(row.roles, "TD")
    equal(Codec.unpack(Codec.own(row), now).changed, 200)
    for _, body in ipairs({
        "S|100|200|8|T",
        "S|200|100|1|T",
        "S|100|200|1|TT",
        "S|100|200|1|X",
        "S|100|200|1|THDT",
        "S|100|" .. now + 9999 .. "|1|T",
        "S|0|200|1|T",
        "S|100|200|1|T|x",
        "S|1e3|2000|1|T",
        "O|",
        "O|" .. other .. ":100:?:T",
        "O|" .. other .. ":100:+:X",
        "O|nobody:100:+:T",
        "O|" .. other .. ":" .. now + 9999 .. ":+:T",
        "X|1",
        "",
    }) do
        equal(Codec.unpack(body, now), nil, body)
    end
    local many = {}
    for index = 1, Roster.decided + 1 do
        many[index] = { target = ("Player-1-%08X"):format(index), at = 100, inside = true, role = "T" }
    end
    equal(Codec.unpack(Codec.decisions(many), now), nil)
    many[#many] = nil
    local full = Codec.decisions(many)
    equal(#Codec.unpack(full, now).rows, Roster.decided)
    equal(#Wire.frames(full, Codec.maxParts) <= Codec.maxParts, true)
    for _, frame in ipairs(Wire.frames(full, Codec.maxParts)) do
        equal(#frame <= 255, true)
    end
end)

test("roster: one click enters for the whole guild, another leaves", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local own = cores[2].raidRoster
    equal(own:say(0), false)
    equal(own:say(9), false)
    equal(own:say(5), true)
    world:step(30)
    for _, core in ipairs(cores) do
        local there, evenings = core.raidRoster:of(cores[2].character)
        equal(there, true)
        equal(evenings, 5)
        equal(#core.raidRoster:rows(), 1)
    end
    equal(own:say(0), true)
    world:step(30)
    equal(inside(cores[3], cores[2].character), false)
    equal(#cores[3].raidRoster:rows(), 0)
end)

test("roster: who logs in later hears it from each member", function()
    local world, cores = guild({ "Muzio", "Beta" })
    cores[2].raidRoster:say(2)
    cores[1].raidRoster:decide(cores[2].character, false)
    world:step(30)
    local gamma = world:player("Gamma", 5)
    local late = world:connect(gamma)
    world:setPresence(gamma, nil)
    world:step(120)
    equal(inside(late, cores[2].character), false)
    equal(late.guild.raidRoster.members[cores[2].character].evenings, 2)
end)

test("roster: only who creates raids decides for the others, and a later click wins", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local target = cores[3].character
    equal(cores[2].raidRoster:decides(), false)
    equal(cores[2].raidRoster:decide(target, true, "T"), false)
    equal(cores[1].raidRoster:decide(target, true, "T"), true)
    world:step(30)
    local there, evenings, roles = cores[2].raidRoster:of(target)
    equal(there, true)
    equal(evenings, 0)
    equal(roles, "T")
    -- Chosen by hand afterwards, then taken away, then back with a click.
    cores[3].raidRoster:say(3)
    world:step(30)
    equal(inside(cores[1], target), true)
    cores[1].raidRoster:decide(target, false)
    world:step(30)
    equal(inside(cores[3], target), false)
    equal(inside(cores[2], target), false)
    cores[3].raidRoster:say(1)
    world:step(30)
    for _, core in ipairs(cores) do
        equal(inside(core, target), true)
    end
    -- The closed decision is not told any more.
    equal(select(2, cores[1].raidRoster:bodies()), nil)
end)

test("roster: what an officer decided lives on when its author decides no longer", function()
    local world, cores, players = guild({ "Muzio", "Beta", "Gamma" })
    local target = cores[3].character
    players[2].order = 2
    world:step(40)
    equal(cores[2].raidRoster:decide(target, true, "H"), true)
    world:step(30)
    equal(inside(cores[1], target), true)
    -- Who decides tells it itself.
    equal(select(2, cores[1].raidRoster:bodies()), nil)
    players[2].order = 5
    world:step(40)
    equal(cores[2].raidRoster:decides(), false)
    equal(select(2, cores[2].raidRoster:bodies()), nil)
    local late = world:player("Delta", 5)
    local core = world:connect(late)
    world:setPresence(late, nil)
    world:step(120)
    local there, _, roles = core.raidRoster:of(target)
    equal(there, true)
    equal(roles, "H")
    equal(core.raidRoster:data().decisions[target].by, cores[1].character)
end)

test("roster: two decisions of the same moment leave the same one everywhere", function()
    local _, cores = guild({ "Muzio", "Beta", "Gamma" })
    local target, at = cores[3].character, cores[1].platform:serverTime()
    local said = { { true, "T" }, { true, "H" }, { false } }
    local function hear(order)
        local service = cores[2].raidRoster
        service:data(true).decisions = {}
        for _, index in ipairs(order) do
            local row = { target = target, at = at, inside = said[index][1], role = said[index][2] }
            service:acceptSnapshot(Codec.unpack(Codec.decisions({ row }), at), cores[1].character)
        end
        local decision = service:data().decisions[target]
        return tostring(decision.inside) .. tostring(decision.role)
    end
    equal(hear({ 1, 2, 3 }), hear({ 3, 2, 1 }))
    equal(hear({ 2, 1, 3 }), hear({ 3, 1, 2 }))
end)

test("roster: forged and old records change nothing", function()
    local _, cores = guild({ "Muzio", "Beta", "Gamma" })
    local service, beta, gamma = cores[1].raidRoster, cores[2].character, cores[3].character
    local at = cores[1].platform:serverTime()
    local function decision(actor, when, sign)
        return service:acceptSnapshot(Codec.unpack(("O|%s:%d:%s:T"):format(gamma, when, sign), at), actor)
    end
    equal(decision(beta, at - 5, "+"), false)
    equal(inside(cores[1], gamma), false)
    local function word(actor, body)
        return service:acceptSnapshot(Codec.unpack(body, at), actor)
    end
    equal(word("Player-9-00000009", ("S|%d|%d|1|T"):format(at - 9, at - 9)), false)
    equal(word(cores[1].character, ("S|%d|%d|1|T"):format(at - 9, at - 9)), false)
    equal(word(beta, ("S|%d|%d|1|T"):format(at - 9, at - 9)), true)
    equal(word(beta, ("S|%d|%d|0|T"):format(at - 20, at - 20)), false)
    equal(word(beta, ("S|%d|%d|1|T"):format(at - 9, at - 9)), false)
    equal(inside(cores[1], beta), true)
end)

test("roster: damaged saved rows and members gone leave it", function()
    local _, cores = guild({ "Muzio", "Beta" })
    local core = cores[1]
    core.guild.raidRoster = { members = 5 }
    equal(#core.raidRoster:rows(), 0)
    core.guild.raidRoster.members = {
        [cores[2].character] = { at = 1, changed = "x", evenings = 3, roles = "T" },
        ["Player-9-00000009"] = { at = 1, changed = 1, evenings = 3, roles = "T" },
    }
    core.guild.raidRoster.decisions = { [cores[2].character] = 7 }
    core.raidRoster:prune()
    equal(next(core.guild.raidRoster.members), nil)
    equal(next(core.guild.raidRoster.decisions), nil)
end)

test("roster: who has been away for long is not counted", function()
    local world, cores = guild({ "Muzio", "Beta" })
    cores[2].raidRoster:say(1)
    world:step(30)
    local absence = addon.GuildBoard.absence
    addon.GuildBoard.absence = function()
        return Roster.away
    end
    local rows = #cores[1].raidRoster:rows()
    addon.GuildBoard.absence = absence
    equal(rows, 0)
    equal(#cores[1].raidRoster:rows(), 1)
end)

test("roster: another role is told without a click", function()
    local world, cores = guild({ "Muzio", "Beta" })
    local service, role = cores[2].raidRoster, "D"
    function service.ownRoles()
        return role
    end
    service:say(1)
    world:step(30)
    local before = cores[1].guild.raidRoster.members[cores[2].character].at
    role = "HD"
    world:step(60)
    local row = cores[1].guild.raidRoster.members[cores[2].character]
    equal(row.roles, "HD")
    equal(row.at, before)
end)

test("roster: the best evening fills most seats, then has most people", function()
    local seats = { T = 2, H = 2, D = 6 }
    local function row(evenings, roles, level)
        return { evenings = evenings, roles = roles, ready = (level or 60) >= 60 }
    end
    local plan, best = Roster.plan({}, seats)
    equal(best, nil)
    equal(#plan, 3)
    plan, best = Roster.plan({
        row(1, "D"),
        row(1, "D"),
        row(3, "DT"),
        row(2, "H"),
        row(2, "T"),
        row(4, "T", 58),
        row(2, ""),
        row(4, ""),
        row(4, ""),
        row(4, ""),
        row(4, ""),
        row(4, ""),
    }, seats)
    equal(plan[1].total, 3)
    equal(plan[1].counts.T, 1)
    equal(plan[2].total, 4)
    equal(plan[3].total, 5)
    equal(best, plan[2])
    equal(best.lacks.H, 1)
end)
