-- The recruiting campaign: who takes part, whose turn it is, who answers, the
-- texts with their register and the past campaigns.
local addon, World, equal, test = ...
local Wire, Service = addon.RecruitWire, addon.Recruiting
local Campaign = assert(loadfile("tests/recruiting_world.lua"))(addon, World, equal)
local client, guild, join = Campaign.client, Campaign.guild, Campaign.join
local ORGRIMMAR, BARRENS = Campaign.orgrimmar, Campaign.barrens

local function kinds(services, ...)
    local result = {}
    for _, index in ipairs({ ... }) do
        local state = services[index]:status()
        result[#result + 1] = state and state.kind or "none"
    end
    return table.concat(result, " ")
end

-- Whose button is on, checking that it is of one alone.
local function turn(services)
    local found
    for index, service in ipairs(services) do
        local state = service:status()
        if state and state.kind == "mine" then
            assert(not found, "two members can write at once")
            found = index
        end
    end
    return found
end

local function answer(service, name, text, guid)
    return service:whispered(text, name, "", guid or "Player-7-0000BEEF", false)
end

test("recruiting: packets keep what they carry and refuse the rest", function()
    local campaign = { start = 1800000000, starter = "Player-100-00000001" }
    local person = {
        recruiter = true,
        away = false,
        idle = true,
        map = ORGRIMMAR,
        joined = 1800000001,
        sent = 12,
        replies = { 1, 0, 3, 0, 0 },
        invited = 2,
        entered = 1,
        sends = { { map = BARRENS, version = 5, at = 1800000100, wait = 900 } },
    }
    local packet = Wire.unpack(Wire.beacon(campaign, person, "abcdef", true))
    equal(packet.recruiter, true)
    equal(packet.idle, true)
    equal(packet.away, false)
    equal(packet.asks, true)
    equal(packet.replies[3], 3)
    equal(packet.sends[1].version, 5)
    person.starter = "Player-4294967295-0FFFFFFFFF"
    person.sent = 9999
    for index = 1, 3 do
        person.sends[index] = { map = 999999, version = 5, at = 4294967295, wait = 7200 }
    end
    local longest = Wire.beacon(
        { start = 4294967295, starter = "Player-4294967295-FFFFFFFFFFFFF" },
        person,
        "abcdef",
        true
    )
    assert(#longest <= addon.Wire.maxBytes, #longest)
    assert(Wire.unpack(longest))
    equal(Wire.unpack("B|1|2"), nil)
    equal(Wire.unpack("X|0|Player-100-00000001"), nil)
    equal(Wire.unpack(""), nil)
    local contact = {
        name = "Órën-Dusk",
        guid = "Player-7-0000BEEF",
        text = ("perché no? "):rep(40),
        state = "open",
        from = "Player-100-00000001",
        version = 2,
        map = BARRENS,
        at = 1800000000,
        changed = 1800000010,
    }
    equal(Wire.unpack(Wire.contact(contact)).name, contact.name)
    local line = Wire.line(contact)
    assert(#line <= addon.Wire.maxBytes)
    assert(contact.text:sub(1, 60) == Wire.unpack(line).text:sub(1, 60))
    contact.state = "taken"
    equal(Wire.unpack(Wire.contact(contact)), nil)
end)

test("recruiting: nobody sees a campaign before they accept, and a helper cannot start it", function()
    local world, _, services = guild()
    equal(services[4]:join(), "recruitNoCampaign")
    join(world, services, 1)
    equal(services[4]:active(), false)
    equal(services[4]:status(), nil)
    equal(services[4]:invitation().starter, services[1].core.character)
    services[4]:dismissInvitation()
    equal(services[4]:invitation(), nil)
    join(world, services, 4)
    equal(#services[1]:people(), 2)
    equal(#services[4]:people(), 2)
    equal(services[4]:own().recruiter, false)
    services[4]:leave()
    world:step(4)
    equal(services[4]:status(), nil)
    equal(#services[1]:people(), 1)
    equal(services[4]:invitation(), nil)
end)

test("recruiting: the button is of one at a time and comes to everybody", function()
    local world, _, services = guild()
    join(world, services, 1, 3, 4, 5)
    local seen = {}
    for _ = 1, 100 do
        world:step(1)
        local index = turn(services)
        if index then
            seen[index] = true
        end
    end
    equal(seen[1] and seen[3] and seen[4] and seen[5], true)
end)

test("recruiting: a message holds the zone for everybody, and the texts rotate in it", function()
    local world, players, services = guild({ ORGRIMMAR, ORGRIMMAR, ORGRIMMAR, BARRENS, ORGRIMMAR })
    join(world, services, 1, 3, 4)
    equal(kinds(services, 4), "mine")
    equal(services[4]:status().left, nil)
    local index = assert(turn({ services[1], services[2], services[3] }))
    equal(services[index]:send(), nil)
    world:step(3)
    equal(kinds(services, 1, 3, 4), "wait wait mine")
    equal(services[1]:status().total, 300)
    local version = services[1]:table("zones")[ORGRIMMAR].version
    equal(services[3]:nextText(ORGRIMMAR).version, version % 3 + 1)
    -- Who joins later learns it, and who had never written comes first.
    join(world, services, 5)
    equal(kinds(services, 5), "wait")
    services[4]:send()
    world:step(3)
    equal(services[4]:status().total, 900)
    world:step(292)
    equal(services[1]:order(ORGRIMMAR)[#services[1]:order(ORGRIMMAR)].guid, players[index].guid)
    assert(turn(services))
    equal(services[index]:own().sent, 1)
    -- Another zone is another wait.
    players[4].map = ORGRIMMAR
    world:step(11)
    services[1]:own().idle, services[3]:own().idle, services[5]:own().idle = false, false, false
    services[1].campaign.people[players[3].guid].idle = false
    services[1].campaign.people[players[5].guid].idle = false
    equal(#services[1]:order(ORGRIMMAR), 4)
end)

test("recruiting: a message that does not appear holds nothing; hidden lines count", function()
    local world, players, services = guild()
    join(world, services, 1)
    players[1].muted = true
    services[1]:send()
    equal(kinds(services, 1), "sending")
    equal(players[1].channel, true)
    world:step(6)
    equal(services[1].notice, "recruitNotSent")
    equal(kinds(services, 1), "mine")
    equal(players[1].channel, false)
    services[1]:send()
    services[1]:channelLine("other", "Somebody", "Player-9-00000009")
    services[1]:channelLine(nil, nil, nil)
    world:step(6)
    equal(kinds(services, 1), "wait")
    equal(services[1]:own().sent, 1)
end)

test("recruiting: who is away or lets two turns go is skipped, and comes back moving", function()
    local world, players, services = guild()
    join(world, services, 1, 3)
    players[1].afk = true
    world:step(11)
    equal(#services[3]:order(ORGRIMMAR), 1)
    equal(kinds(services, 3), "mine")
    players[1].afk = nil
    world:step(60)
    equal(services[1]:own().idle or services[3]:own().idle, true)
    world:step(150)
    players[1].speed, players[3].speed = 7, 7
    local idle = services[1]:own().idle and 1 or 3
    world:step(2)
    equal(services[idle]:own().idle, false)
end)

test("recruiting: a helper writes only while a recruiter can take who answers", function()
    local world, players, services = guild({ ORGRIMMAR, ORGRIMMAR, ORGRIMMAR, BARRENS })
    join(world, services, 1, 4)
    equal(kinds(services, 4), "mine")
    players[1].map = nil
    world:step(11)
    equal(kinds(services, 1, 4), "nowhere recruiter")
    players[1].map = ORGRIMMAR
    players[4].outside = true
    world:step(11)
    equal(kinds(services, 4), "channel")
end)

test("recruiting: two campaigns started together become the first", function()
    local world, _, services = guild()
    services[3]:join()
    world.now = world.now + 1
    services[1]:join()
    world:step(12)
    equal(services[1].campaign.start, services[3].campaign.start)
    equal(services[1].campaign.starter, services[3].core.character)
    equal(#services[1]:people(), 2)
end)

test("recruiting: it ends with the last recruiter, and waits for one who vanished", function()
    local world, _, services = guild()
    join(world, services, 1, 3, 4)
    equal(services[1]:last(), false)
    services[3]:leave()
    world:step(3)
    equal(services[1]:last(), true)
    services[1]:leave()
    world:step(3)
    equal(services[4]:active(), false)
    equal(services[4].notice, "recruitEnded")
    equal(services[4].campaign, nil)

    world, _, services = guild()
    join(world, services, 1, 4)
    world:logout(world.players[1])
    world:step(60)
    equal(services[4]:active(), true)
    equal(kinds(services, 4), "recruiter")
    world:step(300)
    equal(services[4]:active(), false)
end)

test("recruiting: a reload goes on, a long absence closes the campaign", function()
    local world, players, services = guild()
    join(world, services, 1, 4)
    services[4]:status()
    local db = players[1].core.db
    players[1].core = nil
    world:step(20)
    world:connect(players[1], db)
    services[1] = client(world, players[1], ORGRIMMAR, true)
    world:step(12)
    equal(services[1]:active(), true)
    equal(#services[1]:people(), 2)

    db = players[4].core.db
    players[4].core = nil
    world:step(400)
    world:connect(players[4], db)
    services[4] = client(world, players[4], ORGRIMMAR, false)
    world:step(12)
    equal(services[4]:active(), false)
end)

test("recruiting: a recruiter alone holds the zones for the campaign, and the other way", function()
    local world, players, services = guild({ BARRENS, ORGRIMMAR, ORGRIMMAR, ORGRIMMAR })
    equal(services[4]:goAlone(), "unavailable")
    services[1]:goAlone()
    world:step(5)
    equal(services[3]:invitation(), nil)
    equal(services[1]:send(), nil)
    world:step(3)
    equal(kinds(services, 1), "wait")
    join(world, services, 3, 4)
    players[4].map = BARRENS
    world:step(12)
    equal(kinds(services, 4), "wait")
    -- Where the campaign has somebody, it writes.
    players[1].map = ORGRIMMAR
    world:step(3)
    equal(kinds(services, 1), "campaign")
    for _ = 1, 20 do
        world:step(1)
        if services[3]:status().kind == "mine" then
            services[3]:send()
            break
        end
    end
    world:step(3)
    equal(kinds(services, 1), "wait")
    -- One who starts later hears of the zones.
    services[2]:table("zones", true)[ORGRIMMAR] = nil
    services[2]:goAlone()
    world:step(12)
    equal(kinds(services, 2), "wait")
    -- Who answers is a contact, and the register keeps it apart.
    equal(answer(services[1], "Oren Dusk", "ciao"), true)
    equal(services[1]:cards()[1].kind, "own")
    services[1]:leave()
    world:step(10)
    equal(services[2]:pastList()[1].solo, true)
    equal(services[2]:totals(services[2]:pastList()[1]).replies, 1)
    services[2]:join()
    equal(services[2].solo, nil)
    equal(#services[2]:people(), 3)
end)

test("recruiting: who starts or comes back hears the zones, also of who has gone", function()
    local world, players, services = guild()
    services[2]:goAlone()
    join(world, services, 1, 4)
    local function writes()
        for _ = 1, 20 do
            world:step(1)
            if services[1]:status().kind == "mine" then
                equal(services[1]:send(), nil)
                return
            end
        end
        error("nobody can write")
    end
    -- Alone, after a reload in which another wrote.
    local db = players[2].core.db
    players[2].core = nil
    writes()
    world:connect(players[2], db)
    services[2] = client(world, players[2], ORGRIMMAR, true)
    world:step(12)
    equal(kinds(services, 2), "wait")
    -- Who wrote has left the game: another of the campaign says it, with their name.
    services[3]:table("zones", true)[ORGRIMMAR] = nil
    world:logout(players[1])
    world:step(5)
    services[3]:goAlone()
    world:step(5)
    equal(kinds(services, 3), "wait")
    equal(services[3]:status().last, players[1].guid)
end)

test("recruiting: alone, who enters a dungeon hands who answers over", function()
    local world, _, services = guild()
    services[3]:goAlone()
    services[3]:send()
    world:step(3)
    answer(services[3], "Oren Dusk", "ciao")
    local contact = services[3]:cards()[1].contact
    equal(services[3]:pass(contact), "recruitPassed")
    world:step(5)
    equal(services[1]:cards()[1].kind, "offer")
    equal(services[2]:cards()[1].contact.text, "ciao")
    equal(#services[4]:cards(), 0)
    equal(next(services[4]:contacts()), nil)
    services[1]:take(services[1]:cards()[1].contact)
    world:step(5)
    equal(#services[2]:cards(), 0)
    equal(contact.by, services[1].core.character)
end)

test("recruiting: a forgotten campaign asks once and then lets go", function()
    local world, _, services = guild()
    join(world, services, 1)
    -- The question waits for the end of a fight.
    local api, fighting = services[1].core.platform.api, true
    api.InCombatLockdown = function()
        return fighting
    end
    services[1].askAt = world.now
    world:step(2)
    equal(services[1].askUntil, nil)
    fighting = false
    world:step(2)
    assert(services[1].askUntil)
    services[1]:goOn()
    world:step(2)
    equal(services[1].askUntil, nil)
    services[1].askAt = world.now
    world:step(Service.grace + 3)
    equal(services[1]:active(), false)
    equal(services[1].notice, "recruitForgotten")
end)

test("recruiting: only outsiders who answer soon are contacts", function()
    local world, players, services = guild()
    join(world, services, 1, 4)
    local helper = services[4]
    equal(answer(helper, "Oren Dusk", "ciao"), false)
    helper.core.recruiting:own().sends[1] =
        { map = ORGRIMMAR, version = 2, at = helper.core.platform:serverTime(), wait = 300 }
    equal(answer(helper, players[5].name, "ciao"), false)
    equal(helper:whispered("ciao", "Oren Dusk", "", nil, true), false)
    equal(helper:whispered("ciao", "Oren Dusk", "GM", nil, false), false)
    -- A friend of Battle.net who writes with one of their characters.
    helper.core.platform.api.C_BattleNet = {
        GetAccountInfoByGUID = function(guid)
            return guid == "Player-7-0000FEED" and { isFriend = true } or { isFriend = false }
        end,
    }
    equal(answer(helper, "Oren Dusk", "ciao", "Player-7-0000FEED"), false)
    equal(answer(helper, "Oren Dusk", "ciao, cercate gente?"), true)
    equal(answer(helper, "Oren Dusk", "sono un 34"), true)
    equal(helper:own().replies[2], 1)
    equal(helper:cards()[1].kind, "helper")
    -- The card stays after "Scrivi", to pass them on.
    helper:write(helper:cards()[1].contact)
    equal(helper:cards()[1].kind, "helper")
    helper:discard(helper:cards()[1].contact)
    equal(helper:own().replies[2], 0)
    equal(#helper:cards(), 0)
    -- The choice holds, whatever they write next.
    equal(answer(helper, "Oren Dusk", "sicuro?"), false)
    equal(helper:own().replies[2], 0)
    equal(#helper:cards(), 0)
    equal(#helper:lists().closed, 0)
    world:step(901)
    equal(answer(helper, "Tobin Vale", "ciao"), false)
end)

local function contacted(maps)
    local world, players, services = guild(maps)
    join(world, services, 1, 3, 4)
    local helper = services[4]
    helper:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = helper.core.platform:serverTime(), wait = 300 }
    answer(helper, "Oren Dusk", "ciao, cercate gente?")
    return world, players, services
end

local function key(service, name)
    return service:contacts()[addon.OutsideModel.nameKey(name or "Oren Dusk")]
end

test("recruiting: a contact passes to the recruiters, one of them takes it", function()
    local world, players, services = contacted()
    world:step(5)
    equal(key(services[1]), nil)
    equal(services[4]:pass(key(services[4])), "recruitPassed")
    world:step(5)
    equal(key(services[1]).text, "ciao, cercate gente?")
    equal(services[3]:cards()[1].kind, "offer")
    -- Nobody else holds the line of an outsider.
    equal(key(services[2]), nil)
    equal(key(services[5]), nil)
    services[1]:take(key(services[1]))
    services[3]:take(key(services[3]))
    world:step(5)
    equal(key(services[1]).by, players[1].guid)
    equal(key(services[3]).by, players[1].guid)
    equal(services[4]:cards()[1].kind, "handed")
    services[4]:tell(key(services[4]), "h")
    equal(players[4].whispers[1].text, addon.L.recruit.defaults.h)
    equal(#services[4]:cards(), 0)
    -- Without a word in five minutes it is of everybody again.
    world:step(301)
    equal(key(services[3]).state, "open")
    equal(services[3]:cards()[1].kind, "offer")
end)

test("recruiting: opening the chat is not writing", function()
    local world, players, services = guild()
    join(world, services, 1, 3)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:write(key(services[1]))
    world:step(3)
    equal(key(services[1]).state, "taken")
    -- The card is a line, to invite them while they talk.
    equal(#services[1]:cards(), 0)
    equal(services[1]:talks()[1].name, "Oren Dusk")
    equal(key(services[3]).by, players[1].guid)
    -- Pressed again, the five minutes start again.
    world:step(200)
    services[1]:write(key(services[1]))
    world:step(200)
    equal(key(services[3]).state, "taken")
    -- Nothing left: who received them reads the same card, the others an offer. The
    -- line was never told.
    world:step(101)
    equal(services[1]:cards()[1].kind, "own")
    equal(services[3]:cards()[1].kind, "offer")
    equal(key(services[3]).text, nil)
    equal(services[3]:quote(key(services[3])), addon.L.recruit.wroteUs)
    -- The message that leaves counts, also late.
    services[1]:wroteTo("Oren Dusk")
    world:step(3)
    equal(key(services[3]).state, "written")
    equal(#services[3]:cards(), 0)
    world:step(301)
    equal(key(services[1]).state, "written")
    equal(#services[1]:talks(), 0, "nobody speaks: they are only in the page")
    services[1]:own().sends[1].at = services[1].core.platform:serverTime()
    -- Let go by who received them, everybody lets go.
    answer(services[1], "Tobin Vale", "cerco una gilda inglese")
    services[1]:write(key(services[1], "Tobin Vale"))
    world:step(301)
    services[1]:discard(key(services[1], "Tobin Vale"))
    world:step(3)
    equal(key(services[1], "Tobin Vale").dropped, true)
    equal(key(services[1], "Tobin Vale").text, nil)
    equal(key(services[3], "Tobin Vale").state, "refused")
end)

test("recruiting: one conversation is one card, one line and one sound", function()
    local world, players, services = guild()
    join(world, services, 1)
    local service, api = services[1], players[1].core.platform.api
    api.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
    api.ERR_GUILD_DECLINE_S = "%s declines your guild invitation."
    local function open()
        service:own().sends[1] =
            { map = ORGRIMMAR, version = 1, at = service.core.platform:serverTime(), wait = 300 }
    end
    -- What is on the screen, "!" where it makes a sound.
    local function screen()
        local cards, talks, names = service:cards(), service:talks(), {}
        for _, contact in ipairs(talks) do
            names[#names + 1] = "-" .. contact.name:match("^%a+")
        end
        for _, entry in ipairs(cards) do
            names[#names + 1] = entry.contact.name:match("^%a+")
        end
        return table.concat(names, " ") .. (service:news(cards, talks) and "!" or "")
    end
    open()
    -- Some lines before the first answer are one card, with the last of them.
    answer(service, "Oren Dusk", "ciao")
    answer(service, "Oren Dusk", "siete attivi?")
    equal(screen(), "Oren!")
    answer(service, "Oren Dusk", "sono un 34")
    equal(screen(), "Oren")
    equal(key(service).text, "sono un 34")
    -- Answered in the chat, without a button: the line, silent for each message.
    service:wroteTo("Oren Dusk")
    equal(screen(), "-Oren")
    answer(service, "Oren Dusk", "bene")
    equal(screen(), "-Oren")
    -- Who comes meanwhile is under the line, which stays where it is.
    answer(service, "Mira Fen", "posso entrare?")
    equal(screen(), "-Oren Mira!")
    world:step(1)
    service:write(key(service, "Mira Fen"))
    equal(screen(), "-Oren -Mira")
    service:wroteTo("Mira Fen")
    -- The X holds for the whole conversation.
    service:hide(key(service))
    for _ = 1, 5 do
        world:step(200)
        answer(service, "Oren Dusk", "e poi?")
        equal(screen():find("Oren"), nil)
    end
    -- A /reload keeps it.
    service:resetContacts()
    equal(screen():find("Oren"), nil)
    -- After a quarter of an hour of silence they come back, once, with what they wrote.
    world:step(901)
    answer(service, "Oren Dusk", "ci sei?")
    equal(screen(), "-Oren!")
    world:step(400)
    equal(screen(), "-Oren", "nobody answered yet")
    service:wroteTo("Oren Dusk")
    world:step(299)
    equal(screen(), "-Oren")
    world:step(2)
    equal(screen(), "")
    -- Invited: what they write is for the chat, unless the invitation goes wrong.
    service:systemLine("You have invited Oren Dusk to join your guild.")
    answer(service, "Oren Dusk", "arrivo")
    equal(screen(), "")
    service:systemLine("Oren Dusk declines your guild invitation.")
    equal(screen(), "")
    answer(service, "Oren Dusk", "ho sbagliato, mi reinviti?")
    equal(screen(), "-Oren!")
    equal(key(service).state, "written")
    service:hide(key(service))
    answer(service, "Oren Dusk", "allora?")
    equal(screen(), "")
    -- "Non interessato" is for good, also after a long silence and a /reload.
    service:refuse(key(service))
    service:resetContacts()
    for _, wait in ipairs({ 1, 60, 5000 }) do
        world:step(wait)
        equal(answer(service, "Oren Dusk", "ci ho ripensato"), false)
        equal(screen(), "")
    end
    equal(key(service).state, "refused")
    equal(service:lists().closed[2].name, "Oren Dusk")
    -- Nobody spoke with the other for over half an hour.
    equal(service:lists().closed[1].name, "Mira Fen")
    -- Invited by hand after a long time they count like the others.
    service:refuse(key(service, "Mira Fen"))
    world:step(1200)
    equal(players[1].system, true)
    local invited, came = service:own().invited, service:own().entered
    service:systemLine("You have invited Mira Fen to join your guild.")
    equal(key(service, "Mira Fen").state, "invited")
    local newcomer = world:player("Mira Fen", 6)
    newcomer.classID, newcomer.level = 3, 34
    service.core:rosterChanged()
    world:step(11)
    equal(key(service, "Mira Fen").state, "entered")
    equal(service:own().invited, invited + 1)
    equal(service:own().entered, came + 1)
end)

test("recruiting: a recruiter who hands over hears again only when nobody comes", function()
    local world, _, services = guild()
    join(world, services, 1, 3)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:pass(key(services[1]))
    world:step(3)
    equal(#services[1]:cards(), 0)
    equal(services[3]:cards()[1].kind, "offer")
    world:step(120)
    equal(services[1]:cards()[1].kind, "untaken")
    services[1]:write(key(services[1]))
    world:step(3)
    equal(#services[3]:cards(), 0)
end)

test("recruiting: contacts are kept only by who can invite, whichever the character", function()
    local function kept(finish)
        local world, _, services = contacted()
        local helper = services[4]
        -- The same account has a character who can invite, with a contact of theirs.
        helper:contacts()[addon.OutsideModel.nameKey("Tobin Vale")] = {
            name = "Tobin Vale",
            state = "new",
            from = "Player-100-0000ABCD",
            version = 1,
            map = ORGRIMMAR,
            at = helper.core.platform:serverTime(),
            changed = helper.core.platform:serverTime(),
        }
        finish(world, services, helper)
        equal(helper:active(), false)
        equal(key(helper), nil)
        assert(key(helper, "Tobin Vale"))
    end
    kept(function(_, _, helper)
        helper:leave()
    end)
    -- The campaign ends because the recruiters leave it.
    kept(function(world, services)
        services[1]:leave()
        services[3]:leave()
        world:step(3)
    end)
    -- They closed the game in the campaign and come back the day after.
    kept(function(world, _, helper)
        helper:resetContacts()
        helper.campaign, helper.joined, helper.resumed = nil, nil, nil
        world.now = world.now + 86400
        helper:resumeSession(world.now)
    end)
    local _, _, services = contacted()
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:leave()
    assert(key(services[1]))
end)

-- Who reloads, or is away for a while: `meanwhile` is what the others do.
local function comesBack(world, players, services, index, meanwhile)
    local player = players[index]
    local db = player.core.db
    world:logout(player)
    world:step(5)
    meanwhile()
    world:step(20)
    world:connect(player, db)
    services[index] = client(world, player, player.map, index <= 3)
    world:setPresence(player, nil)
    world:step(12)
    return services[index]
end

test("recruiting: who comes back hears what the others decided meanwhile", function()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    equal(services[3]:cards()[1].kind, "offer")
    services[1]:own().sends[1] = services[4]:own().sends[1]
    local officer = comesBack(world, players, services, 3, function()
        services[1]:refuse(key(services[1]))
        -- Not about the guild: nobody else ever heard of them.
        answer(services[1], "Tobin Vale", "vendi pozioni?")
        services[1]:discard(key(services[1], "Tobin Vale"))
    end)
    equal(key(officer).state, "refused")
    equal(#officer:cards(), 0)
    equal(key(officer, "Tobin Vale"), nil)
end)

test("recruiting: what happened while a contact ran out counts for who comes back", function()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:write(key(services[1]))
    world:step(5)
    equal(key(services[3]).state, "taken")
    world:step(190)
    local officer = comesBack(world, players, services, 3, function()
        world:step(50)
        services[1]:refuse(key(services[1]))
        -- The officer's own copy runs out as soon as they are back.
        world:step(50)
    end)
    equal(key(officer).state, "refused")
    equal(#officer:cards(), 0)
end)

test("recruiting: who left the campaign tells it what they do with its contacts", function()
    local world, players, services = contacted()
    services[1]:own().sends[1] = services[4]:own().sends[1]
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:pass(key(services[1]))
    world:step(5)
    equal(services[3]:cards()[1].kind, "offer")
    services[1]:leave()
    services[1]:write(key(services[1]))
    world:step(5)
    equal(key(services[3]).by, players[1].guid)
    equal(#services[3]:cards(), 0)
end)

test("recruiting: who is not taken goes back to who received it", function()
    local world, _, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    equal(#services[4]:cards(), 0)
    world:step(120)
    equal(services[4]:cards()[1].kind, "untaken")
end)

test("recruiting: an invitation is refused, held by another guild or accepted", function()
    local world, players, services = contacted()
    local api = players[1].core.platform.api
    api.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
    api.ERR_ALREADY_IN_GUILD_S = "%s is already in a guild."
    services[4]:pass(key(services[4]))
    world:step(5)
    equal(services[1]:inviteLine(key(services[1])), "/ginvite Oren Dusk")
    equal(key(services[1]).state, "taken")
    world:step(2)
    equal(players[1].system, true)
    equal(players[4].system or false, false)
    services[1]:systemLine("Somebody is already in a guild.")
    equal(key(services[1]).state, "taken")
    services[1]:systemLine("Oren Dusk is already in a guild.")
    equal(key(services[1]).state, "otherGuild")
    equal(services[1]:cards()[1].kind, "otherGuild")
    -- One box for each: who is written to is a line, without the card.
    services[1]:write(key(services[1]))
    equal(#services[1]:cards() .. " " .. #services[1]:talks(), "0 1")
    services[1]:hide(key(services[1]))
    services[1]:tell(key(services[1]), "g")
    equal(#services[1]:cards(), 0)
    world:step(400)
    equal(key(services[1]).state, "otherGuild")
    -- They write again, also when the campaign is over.
    services[3]:leave()
    world:step(3)
    services[1]:leave()
    equal(answer(services[1], "Oren Dusk", "sono uscito!"), true)
    equal(services[1]:talks()[1].name, "Oren Dusk")
    services[1]:systemLine("You have invited Oren Dusk to join your guild.")
    equal(key(services[1]).state, "invited")
    equal(#services[1]:cards() + #services[1]:talks(), 0)
    local newcomer = world:player("Oren Dusk", 6)
    newcomer.classID, newcomer.level = 3, 34
    services[1].core:rosterChanged()
    world:step(11)
    equal(key(services[1]).state, "entered")
    equal(players[1].system, false)
    equal(services[1]:totals(services[1]:pastList()[1]).entered, 1)
    equal(services[1]:totals(services[1]:pastList()[1]).invited, 1)
    equal(services[1]:totals(services[1]:pastList()[1]).stayed, 1)
end)

local function enters(world, services, name)
    local newcomer = world:player(name, 6)
    newcomer.classID, newcomer.level = 3, 34
    for _, service in ipairs(services) do
        service.core:rosterChanged()
    end
    world:step(11)
end

-- Invited and entered, of everybody who takes part.
local function sums(services)
    local invited, came = 0, 0
    for _, service in ipairs(services) do
        local own = service:own()
        if own then
            invited, came = invited + own.invited, came + own.entered
        end
    end
    return invited .. "/" .. came
end

test("recruiting: who comes in counts once, for who took care of them", function()
    -- Handed over and taken by nobody: of nobody, on every client.
    local world, _, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    enters(world, services, "Oren Dusk")
    equal(key(services[1]).state, "entered")
    equal(sums(services), "0/0")
    -- Taken without a word and back to everybody: the same.
    world, _, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    world:step(Service.hold + 10)
    equal(key(services[1]).state, "open")
    enters(world, services, "Oren Dusk")
    equal(sums(services), "0/0")
    -- Written by one recruiter: theirs alone.
    world, _, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    services[1]:wroteTo("Oren Dusk")
    world:step(5)
    enters(world, services, "Oren Dusk")
    equal(sums(services), "1/1")
    equal(services[1]:own().entered, 1)
    -- Still new for a helper, who cannot invite.
    world, _, services = contacted()
    enters(world, services, "Oren Dusk")
    equal(key(services[4]).state, "entered")
    equal(sums(services), "0/0")
end)

test("recruiting: a new contact of a recruiter and one invited again count too", function()
    for _, declines in ipairs({ false, true }) do
        local world, players, services = guild()
        join(world, services, 1)
        local service, api = services[1], players[1].core.platform.api
        api.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
        api.ERR_GUILD_DECLINE_S = "%s declines your guild invitation."
        service:own().sends[1] =
            { map = ORGRIMMAR, version = 1, at = service.core.platform:serverTime(), wait = 300 }
        answer(service, "Oren Dusk", "ciao")
        if declines then
            service:systemLine("You have invited Oren Dusk to join your guild.")
            service:systemLine("Oren Dusk declines your guild invitation.")
            world:step(3)
            equal(key(service).state, "refused")
            equal(players[1].system, true)
            service:systemLine("You have invited Oren Dusk to join your guild.")
            equal(key(service).state, "invited")
        end
        enters(world, services, "Oren Dusk")
        equal(key(service).state, "entered")
        equal(sums(services), "1/1")
        world:step(3)
        equal(players[1].system, false)
    end
    -- Who declined is listened to for a while, not for the week they are kept.
    local world, players, services = guild()
    join(world, services, 1)
    local service, api = services[1], players[1].core.platform.api
    api.ERR_GUILD_DECLINE_S = "%s declines your guild invitation."
    service:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = service.core.platform:serverTime(), wait = 300 }
    answer(service, "Oren Dusk", "ciao")
    service:systemLine("Oren Dusk declines your guild invitation.")
    world:step(Service.window + 5)
    equal(key(service).state, "refused")
    equal(players[1].system, false)
end)

test("recruiting: each invitation by hand has its answer, and only what the game says counts", function()
    local world, players, services = guild()
    join(world, services, 1)
    local service, api = services[1], players[1].core.platform.api
    api.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
    api.ERR_ALREADY_IN_GUILD_S = "%s is already in a guild."
    api.ERR_ALREADY_INVITED_TO_GUILD_S = "%s has already been invited to a guild."
    api.ERR_GUILD_DECLINE_S = "%s declines your guild invitation."
    api.ERR_GUILD_PLAYER_NOT_FOUND_S = '"%s" not found.'
    service:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = service.core.platform:serverTime(), wait = 300 }
    local names = { "Oren Dusk", "Tobin Vale", "Mirra Fenn", "Halvar Stone", "Ysolde Marr" }
    for _, name in ipairs(names) do
        answer(service, name, "ciao")
    end
    world:step(2)
    equal(players[1].system, true)
    equal(service:own().invited, 0)
    service:systemLine('"Tobin Vale" not found.')
    equal(key(service, "Tobin Vale").state, "written")
    equal(key(service, "Tobin Vale").absent, "away")
    service:systemLine("Halvar Stone has already been invited to a guild.")
    equal(key(service, "Halvar Stone").absent, "asked")
    service:systemLine("You have invited Oren Dusk to join your guild.")
    equal(service:own().invited, 1)
    equal(key(service).state, "invited")
    service:systemLine("You have invited Oren Dusk to join your guild.")
    equal(service:own().invited, 1)
    service:systemLine("Mirra Fenn declines your guild invitation.")
    service:systemLine("Oren Dusk declines your guild invitation.")
    equal(key(service).state, "refused")
    equal(key(service, "Mirra Fenn").state, "refused")
    equal(service:own().invited, 2)
    -- Without a word of the game nobody was invited, however long it takes.
    world:step(30)
    equal(service:own().invited, 2)
    equal(key(service, "Ysolde Marr").state, "new")
    -- Found at last: the reason to wait goes away.
    service:systemLine("You have invited Tobin Vale to join your guild.")
    equal(key(service, "Tobin Vale").state, "invited")
    equal(key(service, "Tobin Vale").absent, nil)
    equal(service:own().invited, 3)
    -- A client that says nothing: who took care of them until they came invited them.
    service:write(key(service, "Ysolde Marr"))
    service:wroteTo("Ysolde Marr")
    local newcomer = world:player("Ysolde Marr", 6)
    newcomer.classID, newcomer.level = 3, 34
    service.core:rosterChanged()
    world:step(11)
    equal(key(service, "Ysolde Marr").state, "entered")
    equal(service:own().invited, 4)
    equal(service:own().entered, 1)
end)

test("recruiting: a deputy writes the texts, only the leader the waits, and the register says who", function()
    local world, players, services = guild()
    equal(services[3]:save({ ["1"] = "no" }), "recruitDenied")
    equal(services[2]:save({ w = "7.12" }), "recruitDenied")
    equal(services[2]:save({ ["1"] = "", ["2"] = "", ["3"] = "" }), "recruitNoText")
    equal(services[2]:save({ ["1"] = ("a"):rep(256) }), "recruitTextInvalid")
    equal(services[2]:save({ ["1"] = "{gilda} recluta! /w me" }), "recruitSaved")
    equal(services[1]:save({ w = "7.12", ["3"] = "" }), "recruitSaved")
    world:step(20)
    for index = 1, 5 do
        local texts = services[index]:texts()
        equal(#texts, 2)
        equal(texts[1].text, "Fixture Guild recluta! /w me")
        equal(services[index]:waits().city, 7)
    end
    local register = services[1]:register()
    equal(#register, 3)
    equal(register[3].actor, players[2].guid)
    equal(register[3].before, addon.L.recruit.defaults["1"])
    -- A change in the name of another is not accepted from who cannot make it.
    local forged =
        { key = "1", at = services[1].core.platform:serverTime(), actor = players[1].guid, text = "x" }
    equal(services[4]:acceptEdit(forged, players[5].guid), false)
    forged.key, forged.text, forged.actor = "w", "1.1", players[2].guid
    equal(services[4]:acceptEdit(forged, players[2].guid), false)
end)

test("recruiting: who was offline hears the texts from one of who writes them", function()
    local world, players, services = guild()
    local dbs = {}
    for _, index in ipairs({ 2, 3 }) do
        dbs[index] = players[index].core.db
        world:logout(players[index])
    end
    world:step(5)
    services[1]:save({ ["1"] = "{gilda} recluta! /w me" })
    world:step(10)
    for _, index in ipairs({ 2, 3 }) do
        world:connect(players[index], dbs[index])
        world:setPresence(players[index], 1)
        services[index] = client(world, players[index], ORGRIMMAR, true)
    end
    world:step(40)
    equal(services[2]:texts()[1].text, "Fixture Guild recluta! /w me")
    assert(services[3]:texts()[1].text ~= "Fixture Guild recluta! /w me")
    join(world, services, 3)
    world:step(20)
    equal(services[3]:texts()[1].text, "Fixture Guild recluta! /w me")
end)

test("recruiting: the past campaigns reach who leads, and only them", function()
    local world, players, services = guild()
    join(world, services, 3, 4)
    local index
    while not index do
        world:step(1)
        index = turn(services)
    end
    services[index]:send()
    world:step(30)
    services[3]:leave()
    world:step(20)
    for _, reader in ipairs({ 1, 2 }) do
        local list = services[reader]:pastList()
        equal(#list, 1)
        local totals = services[reader]:totals(list[1])
        equal(totals.sent, 1)
        equal(totals.recruiters, 1)
        equal(totals.helpers, 1)
        equal(totals.zones[1].map, ORGRIMMAR)
        equal(list[1].people[players[4].guid].recruiter, false)
    end
    equal(#services[4]:pastList(), 0)
    equal(#services[5]:pastList(), 0)
    equal(Wire.unpackPast("P|1|2"), nil)
end)

test("recruiting: ten members in five zones speak little", function()
    local world, services = World.new(), {}
    for index = 1, 10 do
        local player = world:player("Member" .. ("x"):rep(index), math.min(index, 5))
        player.classID, player.level = 1, 60
        world:connect(player)
        services[index] = client(world, player, index % 2 == 0 and ORGRIMMAR or BARRENS, index <= 3)
    end
    world:step(20)
    for index = 1, 10 do
        services[index]:join()
    end
    world:step(60)
    local from = world.now
    world:step(600)
    local count = world:count(from, function(packet)
        return packet.prefix == Wire.prefix
    end)
    assert(count <= 10 * 10 * 1.2, count .. " packets in ten minutes")
end)

test("recruiting: after a border the button waits for General to change too", function()
    local world, players, services = guild()
    local player, service = players[1], services[1]
    service:goAlone()
    world:step(2)
    equal(service:send(), nil)
    equal(service:status().kind, "wait")
    -- In the Barrens, with the General of Orgrimmar: a click would write there twice.
    player.map, player.general = BARRENS, "General - Orgrimmar"
    world:step(120)
    equal(service:status().kind, "arriving")
    equal(service:send(), "recruitNotYourTurn")
    equal(#player.said, 1)
    player.general = nil
    world:step(2)
    equal(service:status().kind, "mine")
    -- The border is crossed right before the click: nothing leaves.
    player.general = "General - Orgrimmar"
    equal(service:send(), "recruitNotYourTurn")
    equal(#player.said, 1)
    player.general = nil
    equal(service:send(), nil)
    equal(#player.said, 2)
    equal(service:own().sends[1].map, BARRENS)
    -- A General with another name is trusted after a while, and only in its zone.
    world:step(1000)
    player.general = "General - Barrens"
    world:step(5)
    equal(service:status().kind, "arriving")
    world:step(30)
    equal(service:status().kind, "mine")
    player.map = ORGRIMMAR
    world:step(60)
    equal(service:status().kind, "arriving")
    player.map = BARRENS
    world:step(2)
    equal(service:status().kind, "mine")
    -- One without a zone tells nothing: the same wait at each border, then the button.
    player.general = "General"
    for _, map in ipairs({ ORGRIMMAR, BARRENS, ORGRIMMAR }) do
        player.map = map
        world:step(5)
        equal(service:status().kind, "arriving")
        world:step(30)
        equal(service:status().kind, "mine")
    end
end)

test("recruiting: each zone and hour has its messages, its answers and who came, for who leads", function()
    local world, players, services = guild()
    join(world, services, 3, 4)
    local index
    while index ~= 4 do
        world:step(1)
        index = turn(services)
    end
    services[4]:send()
    answer(services[4], "Oren Dusk", "ciao")
    answer(services[4], "Another One", "vendi pozioni?", "Player-7-0000BEE1")
    services[4]:discard(services[4]:contacts()[addon.OutsideModel.nameKey("Another One")])
    services[4]:pass(key(services[4]))
    world:step(5)
    services[3]:take(key(services[3]))
    services[3]:wroteTo("Oren Dusk")
    world:step(5)
    enters(world, services, "Oren Dusk")
    world:step(400)
    local day, band = Service.slot(services[4].core.platform:serverTime())
    for _, reader in ipairs({ 1, 2 }) do
        local yields = services[reader]:yields()
        -- The messages are of who wrote, the newcomer is told by who invited.
        local writer = yields[day .. ":" .. players[4].guid]
        local inviter = yields[day .. ":" .. players[3].guid]
        local place = ORGRIMMAR .. "." .. band
        equal(writer.cells[place].sent, 1)
        equal(writer.cells[place].replies, 1)
        equal(writer.cells[place].entered, 0)
        equal(inviter.cells[place].sent, 0)
        equal(inviter.cells[place].entered, 1)
        equal(inviter.cells[place].levels[1], 34)
    end
    equal(next(services[5]:yields()), nil)
    -- Only its own author tells a record, and only one that holds together.
    local row = { day = day, author = players[4].guid, at = 99, cells = {} }
    row.cells["1454.7"] = { sent = 3, replies = 2, entered = 2, levels = { 12, 40 } }
    local body = Wire.packYield(row)
    equal(Wire.unpackYield(body).cells["1454.7"].levels[2], 40)
    equal(Wire.unpackYield(body:gsub("12%-40", "12-40-41")), nil)
    equal(Wire.unpackYield(body .. "|x"), nil)
    services[1]:acceptYield({ day = 1, author = players[4].guid, at = 5, cells = {} }, players[5].guid)
    equal(services[1]:yields()["1:" .. players[4].guid], nil)
    -- Midnight and the weekday are the ones of Italy.
    local evening = addon.CalendarDate.timestamp(2026, 12, 31, 23, 30)
    local later, first = Service.slot(evening)
    equal(first, 0)
    equal(later, addon.CalendarDate.timestamp(2027, 1, 1, 0, 0) / 86400)
end)

test("recruiting: who invited welcomes a newcomer once, in the guild and by whisper", function()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    services[1]:wroteTo("Oren Dusk", "ciao!")
    world:step(5)
    local contact = key(services[1])
    equal(services[1]:greets(contact), false)
    enters(world, services, "Oren Dusk")
    equal(services[1]:cards()[1].kind, "welcome")
    -- Nothing leaves by itself, and nobody else is asked.
    equal(players[1].guildChat, nil)
    equal(#services[4]:cards(), 0)
    for _, card in ipairs(services[3]:cards()) do
        assert(card.kind ~= "welcome")
    end
    equal(services[1]:welcome(contact), "recruitWelcomed")
    equal(players[1].guildChat, 1)
    assert(players[1].guildText:find("Oren", 1, true) and not players[1].guildText:find("Dusk", 1, true))
    local whisper = players[1].whispers[#players[1].whispers]
    equal(whisper.to, "Oren Dusk")
    assert(whisper.text:find("discord", 1, true))
    equal(services[1]:welcome(contact), "recruitNotSent")
    equal(players[1].guildChat, 1)
    equal(#services[1]:cards(), 0)
    -- One text each, written like the others.
    equal(services[1]:save({ b = "ecco {nome}!", d = "ciao {nome}" }), "recruitSaved")
    equal(services[1]:phrase("b", "Oren Dusk"), "ecco Oren!")
    equal(services[1]:save({ b = "" }), "recruitTextInvalid")
end)

test("recruiting: a newcomer is welcomed within five minutes, not later", function()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    local contact = key(services[1])
    services[1]:take(contact)
    services[1]:wroteTo("Oren Dusk", "ciao!")
    enters(world, services, "Oren Dusk")
    world:step(Service.greeting - 20)
    equal(services[1]:greets(contact), true)
    equal(services[1]:cards()[1].kind, "welcome")
    world:step(25)
    equal(services[1]:greets(contact), false)
    equal(#services[1]:cards(), 0)
    equal(services[1]:welcome(contact), "recruitNotSent")
    equal(players[1].guildChat, nil)
    -- They came in while the recruiter was out of the game: nobody knows when. After a
    -- reload in the middle of a conversation they still can be welcomed.
    for minutes, greets in pairs({ [1] = true, [20] = false }) do
        local at = services[1].core.platform:serverTime()
        contact.state, contact.came, contact.changed = "written", nil, at - minutes * 60
        contact.wrote, contact.spoke = contact.changed, contact.changed
        services[1].rosterSeen = nil
        services[1]:tickContacts(at)
        equal(contact.state, "entered")
        equal(services[1]:greets(contact), greets)
    end
end)

test("recruiting: the conversation is kept until the recruiter invites or says no", function()
    local world, _, services = contacted()
    services[4]:wroteTo("Oren Dusk", "ciao, arrivo")
    services[4]:pass(key(services[4]))
    world:step(20)
    local mine = key(services[1])
    equal(#mine.lines, 2)
    equal(mine.lines[2].by, services[4].core.character)
    services[1]:take(mine)
    services[1]:wroteTo("Oren Dusk", "eccomi | sono qui: perché no?")
    world:step(5)
    answer(services[1], "Oren Dusk", "invitami")
    equal(#mine.lines, 4)
    equal(mine.lines[4].by, nil)
    services[1]:inviteLine(mine)
    services[1]:wroteTo("Oren Dusk", "fatto")
    answer(services[1], "Oren Dusk", "grazie")
    equal(#mine.lines, 4)
    world:step(30)
    -- The other recruiter reads it too, whoever only takes part does not.
    equal(#key(services[3]).lines, 4)
    equal(key(services[3]).lines[3].text, mine.lines[3].text)
    equal(#key(services[4]).lines, 2)
    -- Not about the guild: nothing of it stays.
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Another One", "vendi pozioni?", "Player-7-0000BEE1")
    local other = services[1]:contacts()[addon.OutsideModel.nameKey("Another One")]
    equal(#other.lines, 1)
    services[1]:discard(other)
    equal(other.lines, nil)
    -- A long one loses its beginning, not its end.
    local long = {}
    for index = 1, 60 do
        long[index] = { at = index, text = ("è"):rep(60) .. index }
    end
    local talk = Wire.unpackTalk(Wire.packTalk("Oren Dusk", long))
    assert(#talk.lines < 60)
    equal(talk.lines[#talk.lines].at, 60)
    equal(Wire.unpackTalk("T|Oren Dusk|-|1.5.ciao"), nil)
end)

-- The contact of `contacted`, with the first words of recruiter 1.
local function talking()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    services[1]:wroteTo("Oren Dusk", "ciao! di che livello sei?")
    world:step(5)
    return world, players, services
end

local function group(service, name)
    return service:groupOf(key(service, name), service.core.platform:serverTime())
end

test("recruiting: a conversation nobody goes on with closes by itself, and a word opens it again", function()
    local world, players, services = talking()
    for _ = 1, 4 do
        world:step(600)
        answer(services[1], "Oren Dusk", "sono al 34")
    end
    world:step(310)
    -- The others read the last words after a pause, and wait from there.
    equal(key(services[3]).text, "sono al 34")
    equal(#key(services[3]).lines, 6)
    equal(group(services[3]), "running")
    world:step(1480)
    equal(group(services[1]) .. " " .. group(services[3]), "running running")
    world:step(20)
    equal(group(services[1]) .. " " .. group(services[3]), "closed closed")
    equal(key(services[1]).final, nil)
    equal(#services[1]:talks(), 0)
    -- They write to the same recruiter, then after another silence to the other one.
    world:step(100)
    equal(answer(services[1], "Oren Dusk", "scusa, ero in un dungeon"), true)
    equal(services[1]:talks()[1].name, "Oren Dusk")
    world:step(3)
    equal(group(services[3]), "running")
    services[1]:wroteTo("Oren Dusk", "tranquillo")
    world:step(2200)
    equal(group(services[1]) .. " " .. group(services[3]), "closed closed")
    equal(answer(services[3], "Oren Dusk", "cercate ancora?"), true)
    equal(services[3]:talks()[1].name, "Oren Dusk")
    world:step(3)
    equal(key(services[1]).by, players[3].guid)
    -- To who cannot invite: the recruiters have them again.
    world:step(310)
    services[3]:wroteTo("Oren Dusk", "certo")
    world:step(1900)
    equal(group(services[3]), "closed")
    equal(answer(services[4], "Oren Dusk", "eccomi"), true)
    world:step(3)
    equal(key(services[1]).state, "open")
    equal(key(services[1]).text, "eccomi")
    equal(services[3]:cards()[1].kind, "offer")
end)

test("recruiting: who thinks it over stays for every recruiter, a no is still a no", function()
    local world, players, services = talking()
    answer(services[1], "Oren Dusk", "ne parlo con un amico")
    services[1]:think(key(services[1]))
    world:step(20)
    equal(#services[1]:talks(), 0)
    equal(key(services[3]).state, "thinking")
    equal(key(services[3]).text, "ne parlo con un amico")
    answer(services[1], "Oren Dusk", "ciao!")
    equal(#services[1]:talks(), 0, "a goodbye brings nobody back")
    world.now = world.now + 3 * 86400
    world:step(3)
    equal(group(services[1]) .. " " .. group(services[3]), "again again")
    -- Another recruiter goes on with them: they are theirs, and still to hear again.
    services[3]:write(key(services[3]))
    equal(key(services[3]).by, players[1].guid, "opening the chat is not writing")
    services[3]:wroteTo("Oren Dusk", "ciao, ci hai pensato?")
    equal(services[3]:talks()[1].name, "Oren Dusk")
    world:step(3)
    equal(key(services[1]).by, players[3].guid)
    world:step(2000)
    equal(group(services[1]) .. " " .. group(services[3]), "again again")
    answer(services[3], "Oren Dusk", "sì ma no")
    equal(#services[3]:talks(), 1)
    services[1]:refuse(key(services[1]))
    world:step(3)
    equal(group(services[3]), "closed")
    equal(key(services[3]).state, "refused")
    equal(answer(services[3], "Oren Dusk", "anzi"), false)
end)

test("recruiting: an invitation without an answer is to hear again, a week after they are gone", function()
    local world, players, services = talking()
    local api = players[1].core.platform.api
    api.ERR_GUILD_INVITE_S = "You have invited %s to join your guild."
    api.ERR_GUILD_PLAYER_NOT_FOUND_S = "%s not found."
    -- Not in the game when they were invited: the silence does not close them.
    services[1]:inviteLine(key(services[1]))
    services[1]:systemLine("Oren Dusk not found.")
    world:step(1810)
    equal(key(services[1]).state .. " " .. key(services[3]).state, "thinking thinking")
    services[1]:systemLine("You have invited Oren Dusk to join your guild.")
    world:step(1700)
    equal(group(services[1]) .. " " .. group(services[3]), "running running")
    world:step(110)
    equal(group(services[1]) .. " " .. group(services[3]), "again again")
    local campaign = services[1]:session()
    equal(services[1]:outcomes(campaign).again, 1)
    services[3]:inviteLine(key(services[3]))
    world:step(3)
    equal(key(services[1]).by, players[3].guid)
    equal(key(services[1]).state, "thinking")
    -- The campaign ends; its numbers stay when the contact goes away.
    services[3]:leave()
    world:step(3)
    services[1]:leave()
    local past = services[1]:pastList()[1]
    equal(services[1]:outcomes(past).again, 1)
    world.now = world.now + 7 * 86400
    world:step(10)
    equal(key(services[1]), nil)
    equal(services[1]:outcomes(past).again, 0)
    equal(services[1]:outcomes(past).silent, 1)
end)

test("recruiting: what is decided after the campaign reaches who was in it", function()
    local world, _, services = guild()
    join(world, services, 1, 3)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:wroteTo("Oren Dusk", "ciao!")
    world:step(5)
    services[1]:leave()
    answer(services[1], "Oren Dusk", "ci penso stasera")
    services[1]:think(key(services[1]))
    world:step(20)
    equal(key(services[3]).state, "thinking")
    equal(key(services[3]).text, "ci penso stasera")
end)

test("recruiting: what gives most is compared on enough messages, and a choice holds the rest", function()
    local _, players, services = guild()
    local service = services[1]
    local today = Service.slot(service.core.platform:serverTime())
    local function put(days, map, band, sent, replies, levels)
        local day = today - days
        service:yields(true)[day .. ":" .. players[4].guid .. map] = {
            day = day,
            author = players[4].guid,
            at = 1,
            cells = {
                [map .. "." .. band] = { sent = sent, replies = replies, entered = #levels, levels = levels },
            },
        }
    end
    put(1, ORGRIMMAR, 7, 40, 10, { 20, 31 })
    put(2, BARRENS, 6, 100, 10, { 12 })
    put(3, 1458, 7, 5, 5, {})
    put(60, BARRENS, 6, 10, 0, { 60 })
    local data = service:yieldTotals(30, {})
    equal(data.total.sent, 145)
    equal(data.total.level, 21)
    equal(data.zone[1].key, ORGRIMMAR)
    equal(data.zone[1].rate, 25)
    equal(data.zone[1].level, 26)
    equal(data.zone[3].rate, nil)
    equal(Service.bestYield(data.zone).key, ORGRIMMAR)
    equal(Service.bestYield({ data.zone[1], data.zone[3] }), nil)
    equal(#data.day, 3)
    equal(service:yieldTotals(nil, {}).total.sent, 155)
    -- A zone chosen: its table stays whole, the others and the total follow it.
    data = service:yieldTotals(30, { zone = BARRENS })
    equal(#data.zone, 3)
    equal(#data.band, 1)
    equal(data.band[1].key, 6)
    equal(data.total.sent, 100)
    equal(#service:yieldTotals(30, { zone = BARRENS, band = 7 }).day, 0)
    equal(Service.weekday(addon.CalendarDate.timestamp(2026, 12, 31, 0, 0) / 86400), 4)
end)

test("recruiting: after a fight one hears what the others wrote meanwhile", function()
    local world, players, services = guild()
    join(world, services, 1, 2, 4)
    local function writes(index)
        for _ = 1, 60 do
            world:step(1)
            if services[index]:status().kind == "mine" then
                return services[index]:send()
            end
        end
        error("nobody can write")
    end
    players[2].silenced = true
    world:step(2)
    writes(1)
    world:step(20)
    equal(services[2]:table("zones", true)[ORGRIMMAR], nil)
    players[2].silenced = nil
    world:step(8)
    equal(services[2]:table("zones", true)[ORGRIMMAR].guid, players[1].guid)
end)

test("recruiting: a helper holds the zone also for who does not know of the campaign", function()
    local world, players, services = guild()
    join(world, services, 1, 4)
    for _ = 1, 60 do
        world:step(1)
        if services[4]:status().kind == "mine" then
            break
        end
    end
    equal(services[4]:status().kind, "mine")
    -- As after a long fight: the campaign and its zones are forgotten.
    world:step(1)
    services[3].campaign = nil
    equal(services[4]:send(), nil)
    for _ = 1, 4 do
        world:step(1)
        services[3].campaign = nil
    end
    equal(services[3]:table("zones", true)[ORGRIMMAR].guid, players[4].guid)
end)

test("recruiting: a contact taken outside the campaign is known to who is in it", function()
    local world, players, services = guild()
    join(world, services, 1, 2, 3)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:write(key(services[1]))
    world:step(10)
    services[2]:leave()
    -- Nobody writes to them, and five minutes later they are of everybody again.
    world:step(301)
    services[2]:take(key(services[2]))
    world:step(10)
    for index = 1, 3 do
        equal(key(services[index]).by, players[2].guid)
    end
end)

test("recruiting: who kept an older state of a contact hears the newer one", function()
    local world, players, services = guild()
    join(world, services, 1, 2)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:write(key(services[1]))
    world:step(10)
    -- The last word of the leader leaves nobody's client.
    services[1]:leave()
    world:step(5)
    local last = key(services[1])
    last.state, last.changed = "otherGuild", last.changed + 5
    world:step(60)
    equal(key(services[2]).state, "taken")
    services[1]:join()
    world:step(20)
    equal(key(services[1]).state, "otherGuild")
    equal(key(services[2]).state, "otherGuild")
    equal(key(services[2]).by, players[1].guid)
end)

test("recruiting: an old word about who has a contact does not come back over a newer one", function()
    local world, players, services = guild()
    join(world, services, 1, 2, 3)
    services[1]:own().sends[1] =
        { map = ORGRIMMAR, version = 1, at = services[1].core.platform:serverTime(), wait = 300 }
    answer(services[1], "Oren Dusk", "ciao")
    services[1]:write(key(services[1]))
    world:step(10)
    local old = Wire.contact(key(services[3]))
    -- Nobody writes to them, and five minutes later another takes them.
    world:step(301)
    services[2]:take(key(services[2]))
    world:step(10)
    -- Who was in a fight still says the first.
    services[3]:whisper(old, players[2].guid)
    world:step(10)
    for index = 1, 3 do
        equal(key(services[index]).state, "taken")
        equal(key(services[index]).by, players[2].guid)
    end
end)

test("recruiting: two words of the same second are not told back and forth", function()
    local world, players, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    local heard = #services[1].queue
    services[1]:wroteTo("Oren Dusk", "ciao!")
    -- The officer misses the second word, and the time runs out for them.
    while #services[1].queue > heard do
        table.remove(services[1].queue)
    end
    world:step(301)
    equal(key(services[3]).state, "open")
    local told = 0
    local whisper = services[1].whisper
    services[1].whisper = function(...)
        told = told + 1
        return whisper(...)
    end
    services[1]:whisper(Wire.contact(key(services[1])), players[3].guid)
    world:step(60)
    equal(key(services[3]).state, "written")
    equal(told, 1)
end)

test("recruiting: who came into the guild is not offered to a recruiter who starts later", function()
    local world, _, services = contacted()
    services[4]:pass(key(services[4]))
    world:step(5)
    services[1]:take(key(services[1]))
    world:step(301)
    equal(key(services[1]).state, "open")
    local newcomer = world:player("Oren Dusk", 6)
    newcomer.classID, newcomer.level = 3, 34
    for _, player in ipairs(world.players) do
        if player.core then
            player.core:rosterChanged()
        end
    end
    world:step(10)
    equal(key(services[1]).state, "entered")
    join(world, services, 2)
    world:step(10)
    equal(#services[2]:cards(), 0)
end)

test("recruiting: who starts later hears all who wait, then the last who were let go", function()
    local world, players, services = contacted()
    local at = services[1].core.platform:serverTime()
    local function put(name, state, age)
        services[1]:contacts(true)[addon.OutsideModel.nameKey(name)] = {
            name = name,
            text = "ciao",
            state = state,
            by = state ~= "open" and players[1].guid or nil,
            from = players[1].guid,
            version = 1,
            map = ORGRIMMAR,
            at = at - age,
            changed = at - age,
            shared = true,
        }
    end
    for index = 0, 59 do
        local name = string.char(97 + index % 26) .. string.char(97 + math.floor(index / 26))
        put("No" .. name, "refused", 600 + index)
    end
    for index = 1, 12 do
        put("Si" .. string.char(96 + index), "open", 60)
    end
    join(world, services, 2)
    world:step(40)
    local states = {}
    for _, contact in pairs(services[2]:contacts()) do
        states[contact.state] = (states[contact.state] or 0) + 1
    end
    equal(states.open, 12)
    equal(states.refused, 20)
    assert(key(services[2], "Noaa"), "the last who was let go")
end)

test("recruiting: two clients with different copies of a contact agree after a few words", function()
    local world, players, services = guild()
    join(world, services, 1, 3)
    local at = services[1].core.platform:serverTime() - 2000
    local copies, mail = {}, nil
    for _, state in ipairs(Wire.states) do
        for _, later in ipairs({ 0, 5, 20, 300 }) do
            for index = 1, state == "open" and 1 or 3 do
                local by = state ~= "open" and players[index].guid or nil
                copies[#copies + 1] = { state = state, changed = at + later, by = by }
            end
        end
    end
    -- Taken by somebody, and the time ran out.
    for _, later in ipairs({ 0, 5, 20 }) do
        for index = 1, 3 do
            local taken, by = at + later, players[index].guid
            copies[#copies + 1] = { state = "open", changed = taken + 300, lapsed = taken, taker = by }
        end
    end
    for _, index in ipairs({ 1, 3 }) do
        services[index].whisper = function(_, message, guid)
            mail[#mail + 1] = { message = message, from = index, to = guid == players[1].guid and 1 or 3 }
        end
    end
    local function put(index, copy)
        local contact = { name = "Oren Dusk", from = players[1].guid, version = 1, map = ORGRIMMAR, at = at }
        for field, value in pairs(copy) do
            contact[field] = value
        end
        services[index]:contacts(true)[addon.OutsideModel.nameKey("Oren Dusk")] = contact
    end
    for _, left in ipairs(copies) do
        for _, right in ipairs(copies) do
            mail = {}
            put(1, left)
            put(3, right)
            services[1]:briefRecruiter(players[3].guid, at)
            local words = 0
            while mail[1] do
                local letter = table.remove(mail, 1)
                services[letter.to]:heardContact(Wire.unpack(letter.message), players[letter.from].guid)
                words = words + 1
                assert(words < 5, left.state .. " and " .. right.state .. " go on for ever")
            end
        end
    end
end)
