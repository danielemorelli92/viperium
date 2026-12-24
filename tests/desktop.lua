local addon, World, equal, test = ...
local Desktop, Discord = addon.DesktopData, addon.Discord

local function sample()
    local env = {}
    setfenv(assert(loadfile("tests/fixtures/desktop_dati.txt")), env)()
    return env.ViperiumDesktop
end

local function presence(at, members)
    return {
        format = 1,
        discord = {
            at = at,
            server = "Gilda",
            online = 9,
            voice = { { name = "Generale: sera", members = members or { "Alba, la rossa", "Zoé" } } },
            others = { "Carla" },
        },
    }
end

test("the file written by the desktop app reads back in the addon", function()
    local source = sample()
    local row = Desktop.presence(source, 1000)
    equal(row.at, 990)
    equal(row.server, 'La "gilda"')
    equal(row.voice[1].members[2], "Zoé")
    equal(row.others[1], "Carla")
    equal(Desktop.suspended(source, "3.4.9"), "Il calendario non si apre")
    equal(Desktop.suspended(source, addon.version), nil)
    equal(Desktop.presence(source, 10), nil)
end)

test("damaged desktop data never reaches the pages", function()
    for _, source in ipairs({
        false,
        {},
        { format = 2, discord = { at = 5 } },
        { format = 1, discord = { at = "x" }, answers = 3, suspended = 4 },
        {
            format = 1,
            discord = 7,
            answers = { at = 5, events = { bad = {} } },
            suspended = { [addon.version] = 3 },
        },
    }) do
        equal(Desktop.presence(source, 100), nil)
        equal(next(Desktop.answers(source, 100)), nil)
        equal(Desktop.suspended(source, addon.version), nil)
    end
    local source = presence(50, { "Alba", "|cffff0000Falso", 5, ("x"):rep(80) })
    local row = Desktop.presence(source, 100)
    equal(#row.voice[1].members, 1)
    equal(row.voice[1].members[1], "Alba")
end)

test("one member with the app shows Discord to the whole guild", function()
    local world = World.new()
    local first, second = world:player("Alfa", 6), world:player("Beta", 6)
    local a, b = world:connect(first), world:connect(second)
    local at = a.platform:serverTime()
    a.platform.api.ViperiumDesktop = presence(at)
    world:step(4)
    equal(b.discord:setName("Alba, la rossa"), "discordNameSaved")
    world:step(60)
    at = b.platform:serverTime()
    local row = b.discord:presence(at)
    equal(row.voice[1].name, "Generale: sera")
    equal(row.voice[1].members[1], "Alba, la rossa")
    equal(row.others[1], "Carla")
    equal(b.discord:own(at).app, false)
    equal(a.discord:member("ALBA, la rossa").guid, second.guid)
    equal(a.discord:inVoice(second.guid), true)
    equal(a.discord:inVoice(first.guid), false)
    equal(#addon.DiscordView.lines(row), 5)
    -- The same name twice: neither member is believed.
    equal(a.discord:setName("Alba, la rossa"), "discordNameSaved")
    equal(a.discord:member("Alba, la rossa"), nil)
    equal(a.discord:setName("|cffff0000x"), "discordNameInvalid")
    equal(b.discord:presence(at + Discord.lifetime + 60), nil)
end)

test("a crowded Discord server still fits the guild channel", function()
    local world = World.new()
    local a, b = world:connect(world:player("Alfa", 6)), world:connect(world:player("Beta", 6))
    local many = {}
    for index = 1, 100 do
        many[index] = ("Persona molto socievole %d"):format(index)
    end
    a.platform.api.ViperiumDesktop = presence(a.platform:serverTime(), many)
    world:step(60)
    local row = b.discord:presence(b.platform:serverTime())
    assert(#row.voice[1].members > 30 and #row.voice[1].members < 100)
end)

test("Discord answers come from officers and stay beside the enrolments", function()
    local world = World.new()
    local officer, novice = world:player("Ufficiale", 1), world:player("Novizio", 6)
    local a, b = world:connect(officer), world:connect(novice)
    world:step(4)
    local at = a.platform:serverTime()
    local status = a.calendar:save({
        kind = "social",
        title = "Ritrovo",
        description = "",
        location = "Orgrimmar",
        start = at + 7200,
        cutoff = at + 3600,
        duration = 60,
        minimum = 0,
        maximum = 0,
        capacity = 10,
        tanks = 0,
        healers = 0,
        damage = 0,
    }, nil, 1)
    equal(status, "calendarSaved")
    world:step(20)
    local event = b.calendar:list(at, at + 86400)[1]
    assert(event, "the event reaches the second client")
    local function answers(state)
        return {
            format = 1,
            answers = { at = at, events = { [event.key] = { { name = "Nove", state = state } } } },
        }
    end
    b.discord:setName("nove")
    -- A member without the rank keeps their file to themselves.
    b.platform.api.ViperiumDesktop = answers("N")
    b.discord.read, b.discord.shared, b.discord.shareAt = nil, nil, 0
    world:step(10)
    equal(#a.discord:answers(event.key), 0)
    a.platform.api.ViperiumDesktop = answers("C")
    a.discord.read, a.discord.shared, a.discord.shareAt = nil, nil, 0
    world:step(20)
    local rows = b.discord:answers(event.key)
    equal(#rows, 1)
    equal(rows[1].state, "C")
    equal(rows[1].member.guid, novice.guid)
    equal(event.record.responses[novice.guid], nil)
    local export = Desktop.export(b)
    equal(#export.events, 1)
    equal(export.events[1].key, event.key)
    equal(export.events[1].organizer, "Ufficiale Fixture")
    equal(export.events[1].mine, nil)
    b.calendar:respond(event.record, "C", "D")
    equal(Desktop.export(b).events[1].mine, "C")
    equal(#Desktop.export(b).removed, 0)
    -- The app corrects on Discord the message of an event deleted from the guild.
    equal(a.calendar:remove(a.calendar:get(event.key)), "calendarRemoved")
    world:step(20)
    export = Desktop.export(b)
    equal(#export.events, 0)
    equal(table.concat(export.removed, ","), event.key)
end)
