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
    equal(b.discord:setName("Alba, la rossa"), nil)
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
    -- The name of another member is refused.
    equal(a.discord:setName("alba, la rossa"), "taken")
    -- Declared before knowing it, by two players: neither is believed.
    a.guild.discord.identities[first.guid] = { name = "Alba, la rossa", at = at }
    equal(a.discord:member("Alba, la rossa"), nil)
    equal(a.discord:inVoice(second.guid), false)
    equal(b.discord:presence(at + Discord.lifetime + 60), nil)
end)

test("the Discord name chosen on a character is the same for all of its player's", function()
    local world = World.new()
    local main, alt = world:player("Alfa", 6), world:player("Beta", 6)
    local other, late = world:player("Gamma", 6), world:player("Delta", 6)
    main.level, alt.level = 60, 20
    local watcher = world:connect(other)
    local a = world:connect(main)
    local db = a.db
    world:step(30)
    equal(a.discord:setName("Dan"), nil)
    world:step(30)
    equal(watcher.discord:member("Dan").guid, main.guid)

    -- A character created after the choice has it at the first login, and the
    -- main one stays recognized until it confirms the new one.
    world:logout(main)
    local b = world:connect(alt, db)
    world:step(60)
    equal(b.discord:ownName(), "Dan")
    equal(b.discord:member("Dan").guid, alt.guid)
    equal(b.discord:takenBy("Dan"), nil)
    equal(watcher.guild.discord.identities[alt.guid].name, "Dan")
    equal(watcher.discord:member("Dan").guid, main.guid)

    -- Back on the main one, both are known and the one online is shown.
    world:logout(alt)
    world:setPresence(main, 1)
    world:connect(main, db)
    world:step(160)
    watcher.discord:touch()
    world:step(30)
    equal(watcher.discord:samePlayer(main.guid, alt.guid), true)
    equal(watcher.discord:member("Dan").guid, main.guid)
    world:logout(main)
    world:setPresence(alt, 1)
    b = world:connect(alt, db)
    world:step(60)
    equal(watcher.discord:member("Dan").guid, alt.guid)

    -- A change or a removal counts at once for the characters that are away.
    equal(b.discord:setName("Dan il cuoco"), nil)
    world:step(30)
    equal(watcher.guild.discord.identities[main.guid].name, "Dan il cuoco")
    equal(watcher.discord:member("Dan"), nil)

    -- Somebody else who claims the name and our characters gains nothing.
    local thief = world:connect(late)
    world:step(30)
    thief.guild.discord = {
        identities = { [late.guid] = { name = "Dan il cuoco", at = thief.platform:serverTime() } },
        answers = {},
    }
    thief.guild.members[main.guid], thief.guild.members[alt.guid] = true, true
    thief.discord.transport:enqueue(thief.discord:namePackets(), nil, "name")
    world:step(30)
    equal(watcher.guild.discord.identities[late.guid].name, "Dan il cuoco")
    equal(watcher.discord:samePlayer(late.guid, main.guid), false)
    equal(watcher.discord:member("Dan il cuoco").guid, alt.guid)

    equal(b.discord:setName(""), nil)
    world:step(30)
    equal(watcher.guild.discord.identities[main.guid].name, "")
    equal(watcher.guild.discord.alts[alt.guid], nil)
    equal(b.guild.discord.identities[main.guid].name, "")
end)

test("a whole list finds the same members as one name at a time", function()
    local world = World.new()
    local a, guids = world:connect(world:player("Alfa", 6)), {}
    for index, name in ipairs({ "Beta", "Gamma", "Delta", "Epsilon", "Zeta" }) do
        guids[index] = world:player(name, 6).guid
    end
    world:step(4)
    local service = a.discord
    local data = service:data(true)
    -- Dan has two characters, two members say they are Eva, one took his name
    -- away and one left the guild.
    for index, name in ipairs({ "Dan", " dan ", "Eva", "EVA", "" }) do
        data.identities[guids[index]] = { name = name, at = 1 }
    end
    data.identities["Player-9-00000009"] = { name = "Lontano", at = 1 }
    data.alts = {
        [guids[1]] = { at = 1, guids = { [guids[2]] = true } },
        [guids[2]] = { at = 1, guids = { [guids[1]] = true } },
    }
    local holders, found = service:holders(), 0
    for _, name in ipairs({ "Dan", "DAN ", "Eva", "", "Lontano", "Nessuno" }) do
        for _, account in ipairs({ "", "dan", "eva", "Nessuno" }) do
            local member = service:member(name, account)
            equal(service:member(name, account, holders), member)
            found = found + (member and 1 or 0)
        end
        equal(service:member(name, nil, holders), service:member(name))
    end
    assert(found > 0)
    equal(service:member("Eva"), nil)
    equal(service:member("Lontano"), nil)
    -- The answers to an event go through the names once.
    data.answers.key = {
        at = 1,
        rows = {
            { name = "Dan", state = "C" },
            { name = "Nessuno", state = "N", account = "dan" },
            { name = "Eva", state = "U" },
        },
    }
    local read, original = 0, service.holders
    service.holders = function(...)
        read = read + 1
        return original(...)
    end
    local rows = service:answers("key")
    equal(read, 1)
    equal(#rows, 3)
    assert(rows[1].member and rows[1].member == rows[2].member)
    equal(rows[3].member, nil)
    equal(#service:answers("other"), 0)
    equal(read, 1)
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

test("only invites of Discord and Telegram are links", function()
    local Links = addon.GuildLinks
    for text, code in pairs({
        ["https://discord.gg/abC-12"] = "abC-12",
        [" http://www.Discord.com/invite/abc123/?event=5 "] = "abc123",
        ["discordapp.com/invite/abc"] = "abc",
    }) do
        equal(Links.parse("D", text), code)
        equal(Links.parse("T", text), nil)
    end
    equal(Links.url("D", "abC-12"), "https://discord.gg/abC-12")
    for text, code in pairs({
        ["https://t.me/+AbCdEf_-123456"] = "+AbCdEf_-123456",
        ["https://t.me/joinchat/AbCdEf_-123456"] = "+AbCdEf_-123456",
        ["telegram.me/nome_gruppo"] = "nome_gruppo",
    }) do
        equal(Links.parse("T", text), code)
        equal(Links.parse("D", text), nil)
    end
    for _, text in ipairs({
        "",
        "ciao",
        "https://discord.gg/",
        "https://discord.gg.evil.com/abc",
        "https://evil.com/discord.gg/abc",
        "https://discord.gg@evil.com/abc",
        "https://discord.com/channels/1/2",
        "https://discord.gg/abc/../x",
        "https://discord.gg/abc|cffff0000",
        "javascript:discord.gg/abc",
        "https://t.me/nome/12",
        "https://discord.gg/" .. ("a"):rep(80),
    }) do
        equal(Links.parse("D", text), nil)
        equal(Links.parse("T", text), nil)
    end
end)

test("only the administrator gives the guild its links", function()
    local world = World.new()
    local muzio = world:administrator(world:player("Muzio", 6))
    local leader, novice = world:player("Capo", 1), world:player("Novizio", 6)
    local a, b, c = world:connect(muzio), world:connect(leader), world:connect(novice)
    world:step(8)
    -- Everybody starts from the default invites.
    equal(c.discord:link("D"), "https://discord.gg/VX5sS44C2j")
    equal(c.discord:link("T"), "https://t.me/+sgcT0CkV62EwMjNk")
    for _, channel in ipairs(addon.GuildLinks.order) do
        equal(addon.GuildLinks.parse(channel, c.discord:link(channel)), addon.GuildLinks.defaults[channel])
    end
    equal(next(addon.DesktopData.export(c).links), nil)
    equal(b.discord:setLink("D", "https://discord.gg/falso"), "guildLinkDenied")
    equal(a.discord:setLink("D", "https://example.com/abc"), "guildLinkInvalid")
    equal(a.discord:setLink("D", "https://discord.com/invite/vero"), "guildLinkSaved")
    equal(a.discord:setLink("T", "https://t.me/+AbCdEf123456"), "guildLinkSaved")
    world:step(20)
    equal(c.discord:link("D"), "https://discord.gg/vero")
    equal(c.discord:link("T"), "https://t.me/+AbCdEf123456")
    equal(b.discord:link("D"), "https://discord.gg/vero")
    equal(addon.DesktopData.export(c).links.D.code, "vero")

    -- A changed client, also of the guild leader, is not believed.
    local at = c.platform:serverTime()
    local function inject(sender, body, channel)
        for _, frame in ipairs(addon.RecordWire.frames(body)) do
            c:receive(Discord.prefix, c.release:encode(frame), channel or "GUILD", sender.name)
        end
    end
    inject(leader, ("K|%d|D|falso"):format(at + 60))
    inject(leader, ("K|%d|D|falso"):format(at + 60), "WHISPER")
    inject(muzio, ("K|%d|D|evil.com/x"):format(at + 60))
    inject(muzio, ("K|%d|X|falso"):format(at + 60))
    inject(muzio, ("K|%d|D|vecchio"):format(at - 5000))
    equal(c.discord:link("D"), "https://discord.gg/vero")
    c.discord:shareLinks()
    equal(#c.discord.transport.queue, 0)

    -- Who comes online later gets them, and a removal reaches the guild.
    local late = world:connect(world:player("Tardi", 6))
    world:step(Discord.linkPause + 60)
    equal(late.discord:link("T"), "https://t.me/+AbCdEf123456")
    equal(a.discord:setLink("T", " "), "guildLinkRemoved")
    world:step(20)
    equal(late.discord:link("T"), nil)
    -- The app hears of the removal too.
    equal(addon.DesktopData.export(late).links.T.code, "")
    equal(late.discord:link("D"), "https://discord.gg/vero")
    -- A damaged save goes back to the default.
    late.guild.discord.links.D = { at = 5, code = "evil.com/x" }
    equal(late.discord:link("D"), "https://discord.gg/VX5sS44C2j")
    late.guild.discord.links = 3
    equal(late.discord:link("D"), "https://discord.gg/VX5sS44C2j")
end)

--- The copies that the app keeps writing: `write` changes what the next one holds.
local function copies(core, source)
    local api = core.platform.api
    local app = { source = source, loaded = {}, count = 40 }
    api.ViperiumDesktop = source
    api.C_AddOns = api.C_AddOns or {}
    api.C_AddOns.LoadAddOn = function(name)
        local index = tonumber(name:match("^ViperiumLive(%d%d)$"))
        assert(index and not app.loaded[index], "each copy is loaded once")
        if index > app.count then
            return nil, "MISSING"
        end
        app.loaded[index] = true
        app.used = (app.used or 0) + 1
        api.ViperiumDesktop = app.source
        return true
    end
    return app
end

test("the list of Discord stays current with no reload, for the whole guild", function()
    local world = World.new()
    local a, b = world:connect(world:player("Alfa", 6)), world:connect(world:player("Beta", 6))
    local app = copies(a, presence(a.platform:serverTime()))
    world:step(60)
    local start = b.discord:presence(b.platform:serverTime()).at
    equal(app.used, nil)
    local messages = 0
    local send = a.discord.transport.outbox.enqueue
    a.discord.transport.outbox.enqueue = function(outbox, packets, ...)
        messages = messages + #packets
        return send(outbox, packets, ...)
    end
    for _ = 1, 12 do
        world:step(60)
        app.source = presence(a.platform:serverTime())
    end
    -- One copy in ten minutes; the same list travels as one short message.
    equal(app.used, 1)
    equal(messages, 1)
    local row = b.discord:presence(b.platform:serverTime())
    assert(row.at > start + 500, "the time moves on for who has no app")
    equal(row.voice[1].members[2], "Zoé")
    for _ = 1, 12 do
        world:step(60)
        app.source = presence(a.platform:serverTime(), { "Nove" })
    end
    equal(app.used, 2)
    equal(b.discord:presence(b.platform:serverTime()).voice[1].members[1], "Nove")
end)

test("the button reads a copy here, or asks the members with the app", function()
    local world = World.new()
    local first = world:player("Alfa", 6)
    local a, b = world:connect(first), world:connect(world:player("Beta", 6))
    local app = copies(a, presence(a.platform:serverTime()))
    world:step(30)
    equal(a.discord:update(), "discordListFresh")
    world:step(90)
    app.source = presence(a.platform:serverTime(), { "Nove" })
    first.combat = true
    equal(a.discord:update(), "discordListCombat")
    first.combat = false
    equal(a.discord:update(), "discordListUpdated")
    world:step(20)
    equal(b.discord:presence(b.platform:serverTime()).voice[1].members[1], "Nove")
    equal(app.used, 1)

    world:step(90)
    app.source = presence(a.platform:serverTime(), { "Dieci" })
    equal(b.discord:update(), "discordListAsked")
    equal(b.discord:request(), "discordListAsked")
    world:step(14)
    equal(b.discord:request(), "discordListUpdated")
    equal(b.discord:presence(b.platform:serverTime()).voice[1].members[1], "Dieci")
    equal(app.used, 2)

    -- Nobody has a newer list: the page says so.
    world:logout(first)
    world:step(90)
    equal(b.discord:update(), "discordListAsked")
    world:step(20)
    equal(b.discord:request(), "discordListNobody")
end)

test("several members with the app load and send only what is needed", function()
    local world = World.new()
    local cores, apps = {}, {}
    for index = 1, 4 do
        cores[index] = world:connect(world:player("Membro" .. index, 6))
        apps[index] = copies(cores[index], presence(cores[index].platform:serverTime()))
    end
    for _ = 1, 60 do
        world:step(60)
        for _, app in ipairs(apps) do
            app.source = presence(cores[1].platform:serverTime())
        end
    end
    local used = 0
    for _, app in ipairs(apps) do
        used = used + (app.used or 0)
    end
    assert(used >= 5 and used <= 12, "copies used in an hour: " .. used)
end)

test("copies that hold nothing new are not used up", function()
    local world = World.new()
    local a = world:connect(world:player("Alfa", 6))
    local app = copies(a, presence(a.platform:serverTime()))
    world:step(3 * 3600)
    assert(app.used <= 6, "copies used with the app closed: " .. app.used)
    -- Without copies nothing is tried again.
    local b = world:connect(world:player("Beta", 6))
    local none = copies(b, presence(b.platform:serverTime() - 700))
    none.count = 0
    world:step(60)
    equal(none.used, nil)
    equal(b.discord:canLoad(b.platform:serverTime()), false)
end)

test("the name of the access with Discord reaches all the characters", function()
    local world = World.new()
    local main, other = world:player("Alfa", 6), world:player("Beta", 6)
    local a, b = world:connect(main), world:connect(other)
    local at = a.platform:serverTime()
    local function me(name, moment)
        local source = presence(a.platform:serverTime())
        source.me = { at = moment, name = name }
        return source
    end
    equal(Desktop.me(sample(), 1000).name, "Alba")
    equal(Desktop.me({ format = 1, me = { at = 5, name = "|cffff0000x" } }, 100), nil)
    equal(Desktop.me({ format = 1, me = { name = "x" } }, 100), nil)
    local app = copies(a, me("Alba", at))
    -- Names chosen by hand in the old versions count no more, here and in the guild.
    world:step(4)
    a.guild.discord = { names = { [main.guid] = { name = "Scelto a mano", at = at } }, answers = {} }
    equal(a.discord:ownName(), "")
    equal(a.guild.discord.names, nil)
    equal(Discord.codec.unpack(("L|%d|Beta"):format(at), at), nil)
    world:step(60)
    equal(a.discord:ownName(), "Alba")
    equal(b.discord:member("Alba").guid, main.guid)

    -- Changed on Discord, then taken away with "Scollega".
    world:step(60)
    app.source = me("Alba la rossa", at + 100)
    a.discord:update()
    world:step(30)
    equal(b.discord:member("Alba la rossa").guid, main.guid)
    world:step(60)
    app.source = me("", at + 200)
    a.discord:update()
    world:step(30)
    equal(a.discord:ownName(), "")

    -- The name of the access on another PC is not this one's to remove.
    a.discord:setName("Altro PC")
    world:step(60)
    app.source = me("", at + 200)
    a.discord:update()
    world:step(30)
    equal(a.discord:ownName(), "Altro PC")

    -- The name of another member is refused and told.
    b.discord:setName("Beta")
    world:step(60)
    app.source = me("Beta", at + 300)
    a.discord:update()
    world:step(30)
    equal(a.discord:ownName(), "Altro PC")
    equal(a.discord.refused, "Beta")
    equal(b.discord:member("Beta").guid, other.guid)
end)

-- The app writes the copies only while the game runs: after an access made with
-- the game closed they still hold what was true the last time.
test("an older copy does not take away the name read at login", function()
    for _, old in ipairs({ "Vecchio nome", "", false }) do
        local world = World.new()
        local a, b = world:connect(world:player("Alfa", 6)), world:connect(world:player("Beta", 6))
        local at = a.platform:serverTime()
        local login = presence(at - 900)
        login.me = { at = at - 600, name = "Alba" }
        local app = copies(a, login)
        app.source = presence(at - 90000)
        app.source.me = old and { at = at - 95000, name = old } or nil
        world:step(60)
        equal(app.used, 1)
        equal(a.discord:ownName(), "Alba")
        equal(b.discord:member("Alba").guid, a.character)
        -- A later access counts as before.
        app.source = presence(at)
        app.source.me = { at = at, name = "Alba la rossa" }
        world:step(1200)
        equal(b.discord:member("Alba la rossa").guid, a.character)
    end
end)

test("the number of copies is the one that the app reads in the TOC", function()
    local toc = assert(io.open("Viperium/Viperium.toc", "rb"))
    local text = toc:read("*a")
    toc:close()
    equal(tonumber(text:match("## X%-Viperium%-Live: (%d+)")), addon.DiscordLive.count)
end)
