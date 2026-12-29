local addon, World, equal, test = ...
-- "Cambia i punti" for the whole guild: only the administrator and the guild
-- leader change what a rule of a closed race is worth (owner, 2026-12-29).
local Codec, Model, Prices = addon.CompetitionWire, addon.CompetitionModel, addon.CompetitionPrices
local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)

local names = { "leader", "admin", "vice", "first", "second" }

-- A race of the deputy, closed: 3 catches of First and 1 of Second at 10.
local function closed()
    local world = World.new()
    local p = {
        leader = world:player("Leader", 1),
        admin = world:player("Admin", 4),
        vice = world:player("Vice", 2),
        first = world:player("First", 6),
        second = world:player("Second", 6),
    }
    world:administrator(p.admin)
    local c = {}
    for _, name in ipairs(names) do
        c[name] = world:connect(p[name])
    end
    world:step(8)
    local races = c.vice.competitions
    local status, key = races:create({
        title = "Gara",
        description = "",
        prize = "",
        prizes = { 100, 50, 25 },
        start = c.vice.platform:serverTime() + 90,
        duration = 30,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 }, { id = 78, points = 1 } },
    })
    equal(status, "competitionSaved")
    world:step(8)
    for _, name in ipairs({ "first", "second" }) do
        equal(c[name].competitions:join(c[name].competitions:get(key), 0), "competitionJoined")
    end
    world:step(10)
    local record = races:get(key)
    tools.setTime(world, c.vice, record.event.start + 5)
    for name, amount in pairs({ first = 3, second = 1 }) do
        local at = c.vice.platform:serverTime()
        equal(races:score(record, p[name].guid, 77, amount, "Conferma", at, 41), "competitionSaved")
        world:step(6)
    end
    tools.setTime(world, c.vice, Model.finish(record.event) + Model.reconciliation)
    equal(races:finalize(record, nil, ""), "competitionFinalized")
    world:step(16)
    return world, c, p, key
end

local function totals(core, p)
    return core.competitions:pointTotal(p.first.guid) .. " " .. core.competitions:pointTotal(p.second.guid)
end

local function change(core, key, rule, points)
    local _, revision = core.competitions:pointRepriceOptions(key)
    return core.competitions:repricePoints(key, rule, points, revision)
end

local function everywhere(c, p, expected)
    for _, name in ipairs(names) do
        equal(totals(c[name], p), expected)
    end
end

test("a changed price of the points counts for everybody, without moving prizes", function()
    local world, c, p, key = closed()
    everywhere(c, p, "30 10")
    equal(change(c.leader, key, 77, 4), true)
    world:step(6)
    everywhere(c, p, "12 4")
    -- The administrator changes it again, on what the leader decided.
    equal(c.admin.competitions:repricePoints(key, 77, 5, 0), false)
    equal(change(c.admin, key, 77, 5), true)
    world:step(6)
    everywhere(c, p, "15 5")
    for _, name in ipairs(names) do
        equal(addon.count(c[name].guild.pointPrices), 1)
        equal(addon.Scaglie.balance(c[name], p.first.guid), 100)
        equal(addon.Scaglie.balance(c[name], p.second.guid), 50)
    end
    c.admin.awardLog:sync()
    local step = c.admin.awardLog:movements(p.first.guid)[1].step
    equal(step.what, "repriced")
    equal(step.by, p.admin.guid)
end)

test("nobody else changes the price of the points", function()
    local world, c, p, key = closed()
    for _, name in ipairs({ "vice", "first" }) do
        equal(c[name].competitions:pointRepriceOptions(key), nil)
        equal(c[name].competitions:repricePoints(key, 77, 1, 0), false)
    end
    -- A forged packet, also in the name of the leader.
    local body = table.concat({ "H", key, 77, 900, c.vice.platform:serverTime(), p.leader.guid }, "|")
    for _, frame in ipairs(addon.RecordWire.frames(body, Codec.maxParts)) do
        for _, channel in ipairs({ "GUILD", "WHISPER" }) do
            c.first:receive(Codec.prefix, c.first.release:encode(frame), channel, p.vice.name)
        end
    end
    world:step(4)
    everywhere(c, p, "30 10")
end)

test("a wrong price is refused", function()
    local key = "Player-1-0000000A:" .. ("a"):rep(16)
    local function decode(...)
        return Prices.decode(table.concat({ "H", ... }, "|"), 1000)
    end
    local actor = "Player-1-0000000B"
    equal(#decode(key, 77, 5, 1000, actor).rows, 1)
    for _, row in ipairs({
        { "x", 77, 5, 1000, actor },
        { key, 0, 5, 1000, actor },
        { key, 77, 0, 1000, actor },
        { key, 77, Model.maximumRulePoints + 1, 1000, actor },
        { key, 77, 5, 1121, actor },
        { key, 77, 5, 1000, "x" },
        { key, 77, 5, 1000 },
    }) do
        equal(decode(unpack(row)), nil)
    end
end)

test("who was away receives the changed points at the next login", function()
    local world, c, p, key = closed()
    local db = c.second.db
    world:logout(p.second)
    equal(change(c.leader, key, 77, 4), true)
    equal(change(c.leader, key, 77, 6), true)
    world:step(6)
    -- The administrator hands on what the leader decided.
    world:logout(p.leader)
    c.second = world:connect(p.second, db)
    world:step(90)
    equal(totals(c.second, p), "18 6")
    equal(c.second.competitions.prices:summary(), c.admin.competitions.prices:summary())
end)

test("two changes in the same second end the same for everybody", function()
    local world, c, p, key = closed()
    equal(change(c.leader, key, 77, 4), true)
    equal(change(c.admin, key, 77, 6), true)
    world:step(8)
    everywhere(c, p, totals(c.leader, p))
end)

test("a deleted race takes its changed points with it", function()
    local world, c, p, key = closed()
    equal(change(c.leader, key, 77, 4), true)
    world:step(6)
    equal(c.leader.competitions:remove(key), "competitionRemoved")
    world:step(20)
    everywhere(c, p, "0 0")
    for _, name in ipairs(names) do
        equal(next(c[name].guild.pointPrices), nil)
    end
end)

test("changes of earlier versions: those of the two reach the guild, the others go", function()
    local world, c, p, key = closed()
    local at = c.admin.platform:serverTime()
    for name, points in pairs({ admin = 7, vice = 99 }) do
        c[name].guild.pointRevisions = {
            [key] = {
                { eventKey = key, revision = 2, actor = p[name].guid, at = at, rule = 77, points = 2 },
                {
                    eventKey = key,
                    revision = 3,
                    actor = p[name].guid,
                    at = at + 1,
                    rule = 77,
                    points = points,
                },
            },
        }
        local db = c[name].db
        world:logout(p[name])
        world:step(2)
        c[name] = world:connect(p[name], db)
        world:step(40)
        equal(c[name].guild.pointRevisions, nil)
    end
    -- Who logs in later has them from the administrator.
    for _, name in ipairs({ "vice", "leader", "first", "second" }) do
        local db = c[name].db
        world:logout(p[name])
        c[name] = world:connect(p[name], db)
        world:step(90)
    end
    everywhere(c, p, "21 7")
end)
