local addon, World, equal, test = ...
local Model, Codec, Evidence = addon.CompetitionModel, addon.CompetitionWire, addon.CompetitionEvidence

local function draft(core, changes)
    local row = {
        title = "Gara di prova",
        description = "Regole e risultati verificabili è | %",
        prize = "Premio manuale",
        start = core.platform:serverTime() + 90,
        duration = 5,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    return row
end

local function create(core, changes)
    local status, key = core.competitions:create(draft(core, changes))
    equal(status, "competitionSaved")
    return assert(key)
end

local function location(core, player)
    core.platform.api.C_Map = {
        GetBestMapForUnit = function()
            return player.zone
        end,
    }
end

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

-- Sends every catch at once, for tests of the loot evidence itself.
local function everyCatch(service)
    service.catchInterval = 0
    service.catchAllowance = function()
        return Model.maximumLedger
    end
end

local function scoreNotices(core)
    local notices = {}
    for _, entry in
        ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
    do
        if entry.key == "noticeCompetitionPoints" then
            notices[#notices + 1] = entry
        end
    end
    return notices
end

test("fifty competition rules and maximum escaped metadata synchronize through bounded fragments", function()
    local world = World.new()
    local a = world:connect(world:player("Organizer", 1))
    local b = world:connect(world:player("Participant", 6))
    world:step(3)
    local rules = {}
    for index = 1, Model.maximumRules do
        rules[index] = { id = 4294967295 - index, points = 1000 }
    end
    local key = create(a, {
        kind = 1,
        title = ("è"):rep(30),
        description = ("è"):rep(100),
        prize = ("è"):rep(40),
        rules = rules,
    })
    local row = a.competitions:get(key).event
    local frames = assert(Codec.event(row))
    assert(#frames > addon.RecordWire.maxParts)
    world:step(35)
    local received = assert(b.competitions:get(key)).event
    equal(#received.rules, Model.maximumRules)
    equal(received.rules[50].id, 4294967245)
    equal(received.description, row.description)
    rules[51] = { id = 123, points = 1 }
    equal(a.competitions:create(draft(a, { rules = rules })), "competitionInvalid")
end)

test("competition permissions and calendar links preserve the existing event authority", function()
    local world = World.new()
    local leader, vice, captain, novice =
        world:player("Leader", 1),
        world:player("Vice", 2),
        world:player("Captain", 3),
        world:player("Novice", 6)
    local a, b, c, d =
        world:connect(leader), world:connect(vice), world:connect(captain), world:connect(novice)
    novice.level = 12
    world:step(8)
    equal(c.competitions:create(draft(c)), "competitionDenied")
    equal(d.competitions:create(draft(d)), "competitionDenied")
    local key = create(b, { minimum = 20 })
    local allowed = create(b)
    world:step(8)
    equal(d.competitions:join(d.competitions:get(key), 0), "competitionDenied")
    equal(d.competitions:join(d.competitions:get(allowed), 0), "competitionJoined")
    world:step(8)
    assert(b.competitions:get(allowed).players[novice.guid])
    local dates = a.competitions:calendarRows(0, 4294967295)
    equal(#dates, 2)
    assert(dates[1].competition and dates[1].record.current.title == "Gara di prova")
    equal(#a.calendar:list(0, 4294967295), 0)
end)

test(
    "hunting counts only a readable own credit in the event window and zone with offline deduplication",
    function()
        local world = World.new()
        local owner, hunter = world:player("Owner", 1), world:player("Hunter", 6)
        local a, b = world:connect(owner), world:connect(hunter)
        hunter.zone = 42
        location(b, hunter)
        world:step(8)
        local key = create(a, { kind = 3 })
        world:step(8)
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
        world:step(8)
        local row = a.competitions:get(key).event
        local creature = "Creature-0-1-2-3-77-000000AB"
        b.competitions:hunt(hunter.guid, creature)
        setTime(world, a, row.start + 1)
        b.competitions:hunt(hunter.guid, creature)
        hunter.zone = 41
        b.competitions:hunt(owner.guid, creature)
        b.competitions:hunt(hunter.guid, "Pet-0-1-2-3-77-000000AC")
        world:step(10)
        equal(a.competitions:get(key).head, 0)
        local saved = a.db
        owner.core = nil
        local secret = {}
        b.platform.api.issecretvalue = function(value)
            return value == secret
        end
        Evidence.kill(b.competitions, secret, creature)
        Evidence.kill(b.competitions, hunter.guid, secret)
        Evidence.kill(b.competitions, owner.guid, creature)
        assert(not next(b.competitions:get(key).pending))
        Evidence.kill(b.competitions, hunter.guid, creature)
        Evidence.kill(b.competitions, hunter.guid, creature)
        assert(next(b.competitions:get(key).pending))
        world:step(14)
        a = world:connect(owner, saved)
        world:step(25)
        local rec = a.competitions:get(key)
        equal(rec.head, 1)
        equal(rec.ledger[1].source, "N")
        equal(next(b.competitions:get(key).pending), nil)
        Evidence.kill(b.competitions, hunter.guid, creature)
        world:step(14)
        equal(rec.head, 1)
        for _, frame in ipairs(world.traffic) do
            if frame.prefix == Codec.prefix then
                assert(not frame.message:find(creature, 1, true))
                if frame.message:match("^N|") then
                    equal(frame.channel, "WHISPER")
                end
            end
        end
    end
)

test("fishing context and duel endings are assisted hints with no automatic point award", function()
    local world = World.new()
    local owner, opponent = world:player("Owner", 1), world:player("Opponent", 6)
    owner.zone = 41
    local a, b = world:connect(owner), world:connect(opponent)
    location(a, owner)
    a.platform.api.IsFishingLoot = function()
        return true
    end
    world:step(8)
    local fish = create(a, { kind = 1 })
    local duel = create(a, { kind = 4, rules = { { id = 1, points = 5 } } })
    for _, key in ipairs({ fish, duel }) do
        equal(a.competitions:join(a.competitions:get(key), 0), "competitionJoined")
    end
    world:step(10)
    equal(b.competitions:join(b.competitions:get(duel), 0), "competitionJoined")
    world:step(8)
    setTime(world, a, a.competitions:get(fish).event.start + 2)
    Evidence.fishing(a.competitions, true)
    equal(a.competitions.hints[fish], nil)
    Evidence.fishing(a.competitions, false)
    Evidence.hint(a.competitions, 4)
    assert(a.competitions.hints[fish] and a.competitions.hints[duel])
    equal(a.competitions:get(fish).head, 0)
    equal(a.competitions:get(duel).head, 0)
    local now = a.platform:serverTime()
    equal(
        a.competitions:score(a.competitions:get(fish), owner.guid, 77, 1, "Conferma", now, 42),
        "competitionInvalidScore"
    )
    equal(
        a.competitions:score(a.competitions:get(duel), owner.guid, 1, 1, "Conferma", now, 41, opponent.guid),
        "competitionSaved"
    )
    equal(
        a.competitions:score(a.competitions:get(duel), opponent.guid, 1, 1, "Doppione", now, 41, owner.guid),
        "competitionDuelRecorded"
    )
end)

test("native loot scoring corroborates context, slot and personal receipt before syncing", function()
    local world = World.new()
    local organizer, participant = world:player("Organizer", 1), world:player("Participant", 6)
    local a, b = world:connect(organizer), world:connect(participant)
    participant.zone = 41
    location(b, participant)
    world:step(8)
    local fish, gather = create(a, { kind = 1 }), create(a, { kind = 2 })
    world:step(12)
    for _, key in ipairs({ fish, gather }) do
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    end
    world:step(12)
    setTime(world, a, a.competitions:get(fish).event.start + 1)
    local api, service, loot = b.platform.api, b.competitions, addon.LootEvidence
    everyCatch(service)
    local fishing, origin = true, "Creature-0-1-2-3-7-000000AB"
    local link = "|Hitem:77:0|h[Fixture]|h"
    api.IsFishingLoot = function()
        return fishing
    end
    api.GetNumLootItems = function()
        return 1
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Fixture", 2
    end
    api.GetLootSourceInfo = function()
        return origin, 2
    end
    api.LOOT_ITEM_SELF = "Ricevi: %s."
    api.LOOT_ITEM_SELF_MULTIPLE = "Ricevi: %2$d x %1$s."
    local message = "Ricevi: 2 x " .. link .. "."

    loot.open(service, false)
    loot.chat(service, message, 1, participant.guid)
    loot.close(service)
    equal(next(service:get(fish).pending), nil)
    loot.open(service, true)
    loot.clear(service, 1)
    loot.chat(service, message, 2, participant.guid)
    equal(next(service:get(fish).pending), nil)

    loot.open(service, false)
    loot.clear(service, 1)
    loot.chat(service, message, 3, organizer.guid)
    equal(next(service:get(fish).pending), nil)
    loot.chat(service, message, 3, participant.guid)
    loot.chat(service, message, 3, participant.guid)
    loot.clear(service, 1)
    world:step(15)
    local first = a.competitions:get(fish)
    equal(first.head, 1)
    equal(first.ledger[1].amount, 2)

    fishing = false
    loot.cast(service, "player", "Cast-fixture", 2575)
    loot.open(service, false)
    loot.clear(service, 1)
    loot.chat(service, message, 4, participant.guid)
    equal(next(service:get(gather).pending), nil)
    origin = "GameObject-0-1-2-3-7-000000AB"
    loot.cast(service, "player", "Cast-fixture-two", 2575)
    loot.open(service, false)
    loot.chat(service, message, 5, participant.guid)
    loot.clear(service, 1)
    world:step(15)
    local second = a.competitions:get(gather)
    equal(second.head, 1)
    equal(second.ledger[1].delta, 20)
end)

test("early gathering scores a known node and rejects ordinary and ambiguous sources", function()
    local world = World.new()
    local player = world:player("Organizer", 1)
    local core = world:connect(player)
    player.zone = 41
    location(core, player)
    world:step(8)
    local key = create(core, { kind = 2, rules = { { id = 2770, points = 3 } } })
    local api, service, loot = core.platform.api, core.competitions, addon.LootEvidence
    everyCatch(service)
    local record = service:get(key)
    equal(service:join(record, 0), "competitionJoined")
    setTime(world, core, record.event.start + 1)

    local node = "GameObject-0-1-2-3-1731-000000AB"
    local origin, quantity, secondSource = node, 2, nil
    local link = "|Hitem:2770:0|h[Fixture]|h"
    local message = "Ricevi: 2 x " .. link
    api.GetNumLootItems = function()
        return 1
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Fixture", 2
    end
    api.GetLootSourceInfo = function()
        return origin, quantity, secondSource
    end
    api.LOOT_ITEM_SELF_MULTIPLE = "Ricevi: %d x %s"

    loot.ready(service)
    local first = assert(service.lootWindow)
    loot.ready(service)
    equal(service.lootWindow, first)
    loot.clear(service, 1)
    loot.close(service)
    loot.chat(service, message, 1, player.guid)
    loot.chat(service, message, 1, player.guid)
    equal(record.head, 1)

    loot.ready(service)
    loot.open(service, false)
    loot.chat(service, message, 2, player.guid)
    loot.clear(service, 1)
    loot.close(service)
    equal(record.head, 2)

    loot.ready(service)
    loot.close(service)
    equal(record.head, 2)

    origin = "GameObject-0-1-2-3-7-000000AB"
    loot.ready(service)
    loot.open(service, false)
    loot.clear(service, 1)
    loot.chat(service, message, 3, player.guid)
    equal(record.head, 2)

    origin, quantity, secondSource = node, 2, "GameObject-0-1-2-3-1731-000000AC"
    loot.cast(service, "player", "Cast-fixture-mining-rank", 2576)
    loot.ready(service)
    loot.clear(service, 1)
    loot.chat(service, message, 4, player.guid)
    equal(record.head, 2)

    origin, quantity, secondSource = "Creature-0-1-2-3-12-000000AD", 2, nil
    loot.cast(service, "player", "Cast-fixture-skinning-rank", 8617)
    loot.ready(service)
    local skinning = assert(service.lootWindow)
    loot.ready(service)
    loot.open(service, false)
    equal(service.lootWindow, skinning)
    loot.chat(service, message, 5, player.guid)
    loot.clear(service, 1)
    equal(record.head, 3)
    equal(Model.board(record)[1].total, 18)
    equal(#core.settings.gatheringLoot[1].items, 1)
    equal(core.settings.gatheringLoot[1].items[1], 2770)
    equal(core.settings.fishingLoot, nil)
end)

test("Peacebloom scores from a verified node and personal receipt without a profession cast", function()
    local world = World.new()
    local player = world:player("Organizer", 1)
    local core = world:connect(player)
    player.zone = 41
    location(core, player)
    world:step(8)
    local key = create(core, { kind = 2, creatureDrops = true, rules = { { id = 2447, points = 3 } } })
    local api, service, loot = core.platform.api, core.competitions, addon.LootEvidence
    everyCatch(service)
    local record = service:get(key)
    equal(service:join(record, 0), "competitionJoined")
    setTime(world, core, record.event.start + 1)

    local node = "GameObject-0-1-2-3-1618-000000AB"
    local origin, otherSource, count = node, nil, 1
    local link = "|Hitem:2447:0|h[Peacebloom]|h"
    local message = "Ricevi bottino: " .. link .. "x2"
    api.GetNumLootItems = function()
        return count
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Peacebloom", 2
    end
    api.GetLootSourceInfo = function()
        return origin, 2, otherSource
    end
    api.LOOT_ITEM_SELF_MULTIPLE = "Ricevi bottino: %sx%d"
    api.LOOT_ITEM_PUSHED_SELF_MULTIPLE = "Ricevi oggetto: %sx%d"

    loot.ready(service)
    loot.open(service, false)
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 1, player.guid)
    loot.chat(service, message, 1, player.guid)
    loot.clear(service, 1)
    equal(record.head, 1)
    equal(record.ledger[1].amount, 2)

    loot.ready(service)
    loot.chat(service, message, 2, player.guid)
    equal(record.head, 1)
    loot.close(service)
    loot.close(service)
    equal(record.head, 2)
    equal(Model.board(record)[1].total, 12)

    loot.ready(service)
    loot.open(service, false)
    loot.clear(service, 1)
    loot.chat(service, message, 3, player.guid)
    loot.close(service)
    equal(record.head, 3)

    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 4, "Player-1-000000AD")
    loot.chat(service, "Ricevi oggetto: " .. link .. "x2", 5, player.guid)
    loot.chat(service, "Ricevi bottino: " .. link .. "x1", 6, player.guid)
    equal(record.head, 3)
    world:step(4)
    loot.chat(service, message, 7, player.guid)
    equal(record.head, 3)

    loot.ready(service)
    loot.close(service)
    loot.ready(service)
    loot.open(service, true)
    loot.chat(service, message, 8, player.guid)
    equal(record.head, 3)

    origin = "Creature-0-1-2-3-7-000000AD"
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 9, player.guid)
    equal(record.head, 3)

    origin, otherSource = node, "GameObject-0-1-2-3-1618-000000AE"
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 10, player.guid)
    equal(record.head, 3)

    otherSource, count = nil, 2
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 11, player.guid)
    equal(record.head, 3)

    count = 1
    loot.ready(service)
    loot.close(service)
    origin = nil
    loot.ready(service)
    loot.chat(service, message, 12, player.guid)
    equal(record.head, 3)

    origin = node
    setTime(world, core, Model.finish(record.event))
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 13, player.guid)
    equal(record.head, 3)
end)

test("Forever Cultivation identifies copied herb loot independently of the cast order", function()
    local world = World.new()
    local player = world:player("Organizer", 1)
    local core = world:connect(player)
    player.zone = 41
    location(core, player)
    world:step(8)
    local key = create(core, { kind = 2, rules = { { id = 2447, points = 3 } } })
    local api, service, loot = core.platform.api, core.competitions, addon.LootEvidence
    everyCatch(service)
    local record = service:get(key)
    equal(service:join(record, 0), "competitionJoined")
    setTime(world, core, record.event.start + 1)

    local origin
    local link = "|Hitem:2447:0|h[Peacebloom]|h"
    local message = "Ricevi bottino: " .. link
    api.GetNumLootItems = function()
        return 1
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Peacebloom", 1
    end
    api.GetLootSourceInfo = function()
        return origin, 1
    end
    api.LOOT_ITEM_SELF = "Ricevi bottino: %s"

    origin = "GameObject-0-1-2-3-657382-000000AB"
    loot.ready(service)
    loot.open(service, false)
    loot.cast(service, "player", "Cast-harvest-after-opening", 1312650)
    loot.clear(service, 1)
    loot.close(service)
    loot.chat(service, message, 1, player.guid)
    equal(record.head, 1)

    origin = "GameObject-0-1-2-3-657456-000000AC"
    world:step(2)
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 2, player.guid)
    equal(record.head, 2)

    origin = "GameObject-0-1-2-3-2849-000000AD"
    loot.cast(service, "player", "Cast-grow-one", 20552)
    loot.cast(service, "player", "Cast-grow-two", 1312643)
    loot.ready(service)
    loot.open(service, false)
    loot.clear(service, 1)
    loot.close(service)
    loot.chat(service, message, 3, player.guid)
    equal(record.head, 2)

    origin = "GameObject-0-1-2-3-658001-000000AE"
    loot.cast(service, "player", "Cast-harvest-before-opening", 1312650)
    loot.ready(service)
    loot.open(service, false)
    loot.clear(service, 1)
    loot.chat(service, message, 4, player.guid)
    loot.close(service)
    equal(record.head, 3)
    equal(Model.board(record)[1].total, 9)

    origin = "GameObject-0-1-2-3-657382-000000AF"
    loot.ready(service)
    loot.open(service, true)
    loot.clear(service, 1)
    loot.chat(service, message, 5, player.guid)
    loot.close(service)
    equal(record.head, 3)
end)

test("creature drops score only in opted-in gathering competitions and sync once", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Participant", 6)
    local a, b = world:connect(owner), world:connect(player)
    player.zone = 41
    location(b, player)
    world:step(8)
    local rules = { { id = 769, points = 3 } }
    equal(a.competitions:create(draft(a, { kind = 1, creatureDrops = true })), "competitionInvalid")
    local enabled = create(a, { kind = 2, rules = rules, creatureDrops = true })
    local ordinary = create(a, { kind = 2, rules = rules })
    world:step(24)
    local service, api, loot = b.competitions, b.platform.api, addon.LootEvidence
    local contest = assert(service:get(enabled))
    equal(contest.event.creatureDrops, true)
    equal(service:get(ordinary).event.creatureDrops, nil)
    equal(service:join(contest, 0), "competitionJoined")
    equal(service:join(service:get(ordinary), 0), "competitionJoined")
    world:step(14)

    local creature = "Creature-0-1-2-3-7-000000AB"
    local another
    local link = "|Hitem:769:0|h[Boar meat]|h"
    local receipt = "Ricevi: 2 x " .. link
    api.GetNumLootItems = function()
        return 1
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Boar meat", 2
    end
    api.GetLootSourceInfo = function()
        return creature, 2, another
    end
    api.LOOT_ITEM_SELF_MULTIPLE = "Ricevi: %d x %s"

    loot.ready(service)
    equal(service.lootWindow, nil)
    setTime(world, a, contest.event.start + 1)
    loot.ready(service)
    loot.open(service, true)
    loot.clear(service, 1)
    loot.chat(service, receipt, 1, player.guid)
    equal(next(contest.pending), nil)

    another = "Creature-0-1-2-3-8-000000AC"
    loot.ready(service)
    equal(service.lootWindow, nil)
    another = nil
    loot.ready(service)
    local early = assert(service.lootWindow)
    equal(early.creatureDrop, true)
    loot.ready(service)
    equal(service.lootWindow, early)
    loot.clear(service, 1)
    loot.close(service)
    loot.chat(service, receipt, 2, owner.guid)
    equal(next(contest.pending), nil)
    loot.chat(service, receipt, 2, player.guid)
    loot.chat(service, receipt, 2, player.guid)
    assert(next(contest.pending))
    equal(next(service:get(ordinary).pending), nil)
    world:step(15)

    local score, disabled = a.competitions:get(enabled), a.competitions:get(ordinary)
    equal(score.head, 1)
    equal(score.ledger[1].source, "D")
    equal(score.ledger[1].amount, 2)
    equal(score.ledger[1].delta, 6)
    equal(contest.ledger[1].source, "D")
    equal(disabled.head, 0)
    equal(#scoreNotices(b), 1)
    equal(scoreNotices(b)[1].points, 6)
    equal(#scoreNotices(a), 0)
    local now = a.platform:serverTime()
    local packet = Codec.action("N", disabled.event, ("abcdef0123456789|769|41|%d|2|D"):format(now))
    local lead, row = Codec.decodeAction(packet, now)
    equal(row.creatureDrop, true)
    equal(a.competitions:acceptAction(lead, row, player.guid, now, "WHISPER"), false)
    equal(disabled.head, 0)

    setTime(world, a, Model.finish(contest.event) + Model.reconciliation)
    loot.ready(service)
    equal(service.lootWindow, nil)
    equal(a.competitions:finalize(score, nil, ""), "competitionFinalized")
    equal(a.guild.competitionResults[enabled].participants[player.guid].attended, true)
end)

test("fishing slots can be verified before an ordinary or suppressed loot opening", function()
    local world = World.new()
    local player = world:player("Organizer", 1)
    local core = world:connect(player)
    player.zone = 41
    location(core, player)
    world:step(8)
    local key = create(core, { kind = 1 })
    local api, service, loot = core.platform.api, core.competitions, addon.LootEvidence
    everyCatch(service)
    local record = service:get(key)
    equal(service:join(record, 0), "competitionJoined")
    setTime(world, core, record.event.start + 1)

    local fishing, count = true, 1
    local link = "|Hitem:77:0|h[Fixture]|h"
    local message = "Ricevi: " .. link
    api.IsFishingLoot = function()
        return fishing
    end
    api.GetNumLootItems = function()
        return count
    end
    api.GetLootSlotLink = function()
        return link
    end
    api.GetLootSlotInfo = function()
        return nil, "Fixture", 1
    end
    api.LOOT_ITEM_SELF = "Ricevi: %s"

    loot.ready(service)
    local first = assert(service.lootWindow)
    loot.ready(service)
    equal(service.lootWindow, first)
    loot.clear(service, 1)
    count = 0
    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 1, player.guid)
    loot.chat(service, message, 1, player.guid)
    equal(record.head, 1)

    count = 1
    loot.ready(service)
    local second = assert(service.lootWindow)
    loot.chat(service, message, 2, player.guid)
    loot.open(service, false)
    equal(service.lootWindow, second)
    loot.clear(service, 1)
    loot.clear(service, 1)
    loot.close(service)
    equal(record.head, 2)

    loot.ready(service)
    loot.close(service)
    loot.chat(service, message, 3, player.guid)
    loot.clear(service, 1)
    equal(record.head, 2)

    loot.ready(service)
    loot.open(service, true)
    loot.clear(service, 1)
    loot.chat(service, message, 4, player.guid)
    equal(record.head, 2)

    loot.ready(service)
    fishing = false
    loot.ready(service)
    loot.clear(service, 1)
    loot.chat(service, message, 5, player.guid)
    equal(record.head, 2)
    equal(Model.board(record)[1].total, 20)
    local function entry(zone)
        for _, row in ipairs(addon.FishingLoot.entries(core.settings, zone)) do
            if row.id == 77 then
                return row
            end
        end
    end
    equal(entry(player.zone).seen, 2)
    equal(#core.settings.fishingLoot[1].items, 1)
    equal(entry(player.zone + 1), nil)
end)

test("positive credits use the same personal notice for every competition kind", function()
    local world = World.new()
    local owner, opponent = world:player("Organizer", 1), world:player("Opponent", 6)
    local a, b = world:connect(owner), world:connect(opponent)
    world:step(8)
    local first = a.platform:serverTime() + 120
    local records = {}
    for kind = 1, #Model.kinds do
        local key = create(a, {
            kind = kind,
            start = first,
            title = "Gara " .. kind,
            zone = kind == Model.battleground and Model.anyBattleground or 41,
            rules = { { id = 1, points = 1 } },
        })
        records[kind] = a.competitions:get(key)
        equal(a.competitions:join(records[kind], 0), "competitionJoined")
    end
    world:step(36)
    local duelKey = Model.key(records[4].event)
    equal(b.competitions:join(assert(b.competitions:get(duelKey)), 0), "competitionJoined")
    world:step(12)
    setTime(world, a, first)
    local at = a.platform:serverTime()
    for kind = 1, 3 do
        assert(a.competitions:nativeScore(kind, 1, 1, 41, at, "Fixture " .. kind))
    end
    equal(
        a.competitions:score(records[4], owner.guid, 1, 1, "Duello", at, 41, opponent.guid),
        "competitionSaved"
    )
    equal(a.competitions:score(records[5], owner.guid, 1, 1, "Verifica", at, 41), "competitionSaved")
    equal(a.competitions:score(records[5], owner.guid, 1, 1, "Verifica", at, 41), "competitionSaved")
    equal(World.correct(a, records[5], owner.guid, 2, "Aggiunta"), true)
    equal(World.correct(a, records[5], owner.guid, -1, "Storno"), true)
    equal(a.competitions:battlegroundGain("honor", 1, at), 1)
    assert(a.competitions:flushBattleground(records[6]))

    local notices = scoreNotices(a)
    equal(#notices, 8)
    equal(notices[8].entity, Model.key(records[6].event))
    equal(notices[8].points, 1)
    for kind = 1, 5 do
        equal(notices[kind].entity, Model.key(records[kind].event))
        equal(notices[kind].points, 1)
    end
    equal(notices[6].points, 1)
    equal(notices[7].points, 2)
    equal(
        addon.Notifications.text(notices[7].key, notices[7].subject, notices[7].points),
        "+2 punti · Gara 5"
    )
    equal(
        addon.Notifications.text(notices[1].key, notices[1].subject, notices[1].points),
        "+1 punto · Gara 1"
    )
    equal(#scoreNotices(b), 0)
    addon.Notifications.preferences(a.settings, true).competitionPoints = "off"
    equal(a.competitions:score(records[5], owner.guid, 1, 1, "Verifica", at, 41), "competitionSaved")
    equal(#scoreNotices(a), 8)
end)

test("hidden competitions keep moderator corrections, personal awards and final results private", function()
    local world = World.new()
    local owner, officer, player =
        world:player("Owner", 1), world:player("Officer", 2), world:player("Player", 6)
    world:administrator(officer)
    local a, b, c = world:connect(owner), world:connect(officer), world:connect(player)
    world:step(8)
    local key = create(a, { hidden = true })
    world:step(8)
    equal(c.competitions:join(c.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 5)
    local now = a.platform:serverTime()
    local outbox = a.competitions.transport.outbox
    outbox.enqueue = function()
        return false
    end
    equal(a.competitions:score(rec, player.guid, 77, 2, "Verifica", now, 41), "competitionSaved")
    assert(rec.pendingGains[rec.ledger[1].id])
    outbox.enqueue = nil
    equal(
        c.competitions:score(c.competitions:get(key), player.guid, 77, 1, "Verifica", now, 41),
        "competitionDenied"
    )
    equal(World.correct(b, b.competitions:get(key), player.guid, -3, "Motivo riservato"), true)
    world:step(20)
    equal(rec.head, 2)
    equal(Model.board(rec)[1].total, 17)
    equal(next(b.competitions:get(key).pending), nil)
    equal(c.competitions:get(key).head, 0)
    equal(c.competitions:canSeeScores(c.competitions:get(key)), false)
    equal(next(rec.pendingGains), nil)
    equal(#scoreNotices(a), 0)
    equal(#scoreNotices(b), 0)
    equal(#scoreNotices(c), 1)
    equal(scoreNotices(c)[1].points, 20)
    -- The participant still sees the points they were told of.
    equal(c.competitions:personalPoints(c.competitions:get(key)), 20)
    equal(b.competitions:personalPoints(b.competitions:get(key)), 0)
    local gain = Codec.gain(rec.event, rec.ledger[1])
    local lead, body = Codec.decodeAction(gain, a.platform:serverTime())
    c = world:connect(player, c.db)
    world:step(8)
    equal(c.competitions:acceptAction(lead, body, owner.guid, now, "WHISPER"), false)
    equal(#scoreNotices(c), 1)
    local different = { id = string.rep("a", 16), target = player.guid, at = now, delta = 20 }
    lead, body = Codec.decodeAction(Codec.gain(rec.event, different), now)
    equal(c.competitions:acceptAction(lead, body, officer.guid, now, "WHISPER"), false)
    equal(c.competitions:acceptAction(lead, body, owner.guid, now, "GUILD"), false)
    equal(b.competitions:acceptAction(lead, body, owner.guid, now, "WHISPER"), false)
    -- During the race nothing but the recipient's own gain leaves the
    -- organizer, and corrections travel only to the organizer.
    for _, frame in ipairs(world.traffic) do
        if frame.prefix == Codec.prefix and frame.message:match("^G|") then
            equal(frame.channel, "WHISPER")
            equal(frame.target, player.name)
        end
        if frame.prefix == Codec.prefix and frame.message:find("Motivo riservato", 1, true) then
            equal(frame.channel, "WHISPER")
            equal(frame.target, owner.name)
        end
    end
    equal(b.guild.competitionResults, nil)
    -- The seal makes the standings public (owner, 2026-12-22): the organizer
    -- publishes the whole ledger and every client shows the leaderboard.
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    world:step(20)
    for _, client in ipairs({ a, b, c }) do
        local copy = client.competitions:get(key)
        assert(copy.seal)
        equal(copy.head, 2)
        equal(client.competitions:canSeeScores(copy), true)
        equal(Model.board(copy)[1].total, 17)
        local outcome = assert(client.guild.competitionResults[key])
        equal(outcome.hidden, false)
        assert(outcome.participants[player.guid].won)
        equal(outcome.tournamentScores[player.guid], 17)
        equal(client.competitions:pointTotal(player.guid), 17)
        equal(#client.competitions:archives(), 1)
    end
    -- The published gain is the one already notified by whisper.
    equal(#scoreNotices(c), 1)
    equal(a.competitions:get(key).publishing, nil)
    -- A member who comes online after the seal recovers the revealed ledger.
    local late = world:connect(world:player("Late", 6))
    a:rosterChanged()
    world:step(5)
    late.competitions:touch()
    world:step(24)
    local copy = assert(late.competitions:get(key))
    equal(copy.head, 2)
    equal(Model.board(copy)[1].total, 17)
    assert(late.guild.competitionResults[key].participants[player.guid].won)
end)

test("a sealed hidden ledger larger than one publishing batch reaches every client", function()
    local world = World.new()
    local owner, observer = world:player("Owner", 1), world:player("Observer", 6)
    local a, b = world:connect(owner), world:connect(observer)
    world:step(8)
    local key = create(a, { hidden = true })
    equal(a.competitions:join(a.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 5)
    local now = a.platform:serverTime()
    local size = a.competitions.publishBatch * 2 + 5
    for _ = 1, size do
        equal(a.competitions:score(rec, owner.guid, 77, 1, "Verifica", now, 41), "competitionSaved")
    end
    world:step(10)
    equal(b.competitions:get(key).head, 0)
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    assert(rec.publishing)
    world:step(90)
    equal(rec.publishing, nil)
    local copy = b.competitions:get(key)
    equal(copy.head, size)
    equal(Model.board(copy)[1].total, size * 10)
    equal(b.guild.competitionResults[key].tournamentScores[owner.guid], size * 10)
end)

test(
    "team ties are frozen with an explicit reason and finalized history survives active record expiry",
    function()
        local world = World.new()
        local owner, first, second =
            world:player("Owner", 1), world:player("First", 6), world:player("Second", 6)
        local a, b, c = world:connect(owner), world:connect(first), world:connect(second)
        world:step(8)
        local key = create(a, { teams = 2 })
        world:step(8)
        equal(b.competitions:join(b.competitions:get(key), 1), "competitionJoined")
        equal(c.competitions:join(c.competitions:get(key), 2), "competitionJoined")
        world:step(8)
        local rec = a.competitions:get(key)
        setTime(world, a, rec.event.start + 6)
        local now = a.platform:serverTime()
        equal(b.competitions:join(b.competitions:get(key), 2), "competitionDenied")
        equal(a.competitions:score(rec, first.guid, 77, 1, "Conferma", now, 41), "competitionSaved")
        equal(a.competitions:score(rec, second.guid, 77, 1, "Conferma", now, 41), "competitionSaved")
        world:step(12)
        local shared = Model.winners(rec)
        assert(shared[1] and shared[2])
        equal(a.competitions:finalize(rec, nil, ""), "competitionDenied")
        setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
        equal(a.competitions:finalize(rec, "2", ""), "competitionInvalidTie")
        equal(a.competitions:finalize(rec, "2", "Spareggio verificato"), "competitionFinalized")
        equal(World.correct(a, rec, first.guid, 5, "Rettifica"), false)
        world:step(14)
        local archive = assert(b.guild.competitionResults[key])
        equal(archive.participants[first.guid].won, false)
        equal(archive.participants[second.guid].won, true)
        world.now = world.now + Model.retention + 180
        world:step(14)
        equal(a.competitions:get(key), nil)
        assert(a.guild.competitionResults[key].participants[second.guid].won)
    end
)

test("a stale public roster waits for organizer evidence before storing the final result", function()
    local world = World.new()
    local organizer, participant, observer, extra =
        world:player("Organizer", 1),
        world:player("Participant", 6),
        world:player("Observer", 6),
        world:player("Extra", 6)
    local a, b, c = world:connect(organizer), world:connect(participant), world:connect(observer)
    world:step(8)
    local key = create(a)
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    local fake = Codec.action("J", rec.event, ("0|%d|1"):format(a.platform:serverTime()))
    c:receive(Codec.prefix, c.release:encode(fake), "GUILD", extra.name)
    assert(c.competitions:get(key).players[extra.guid])
    setTime(world, a, rec.event.start + 1)
    equal(
        a.competitions:score(rec, participant.guid, 77, 1, "Conferma", a.platform:serverTime(), 41),
        "competitionSaved"
    )
    world:step(10)
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    world:step(8)
    assert(c.competitions:get(key).seal)
    equal(c.guild.competitionResults, nil)
    c.competitions:touch()
    world:step(18)
    local result = assert(c.guild.competitionResults and c.guild.competitionResults[key])
    assert(result.participants[participant.guid].won)
    equal(result.participants[extra.guid], nil)
end)

test(
    "sealed hidden scores resolve missing acknowledgements and explicitly exclude late submissions",
    function()
        local world = World.new()
        local owner, hunter = world:player("Owner", 1), world:player("Hunter", 6)
        local a, b = world:connect(owner), world:connect(hunter)
        hunter.zone = 41
        location(b, hunter)
        world:step(8)
        local key = create(a, { kind = 3, hidden = true })
        world:step(8)
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
        world:step(8)
        local rec, remote = a.competitions:get(key), b.competitions:get(key)
        setTime(world, a, rec.event.start + 2)
        local firstCreature = "Creature-0-1-2-3-77-000000FA"
        local secondCreature = "Creature-0-1-2-3-77-000000FB"
        everyCatch(b.competitions)
        local evidence = (":catches:2:N77:1:%d"):format(b.platform:serverTime())
        local secondID = addon.sha256(rec.event.id .. ":" .. hunter.guid .. evidence):sub(1, 16)
        local waiting = true
        world.drop = function(packet)
            return waiting
                and packet.prefix == Codec.prefix
                and (
                    packet.message:match("^A|")
                    or (packet.message:match("^N|") and packet.message:find(secondID, 1, true))
                )
        end
        b.competitions:hunt(hunter.guid, firstCreature)
        b.competitions:hunt(hunter.guid, secondCreature)
        world:step(16)
        equal(b.competitions:submissionStatus(remote), 2)
        equal(rec.head, 1)
        setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
        equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
        world:step(8)
        assert(remote.seal)
        -- The ledger published with the seal acknowledges the accepted entry.
        equal(remote.head, 1)
        equal(b.competitions:submissionStatus(remote), 1)
        waiting = false
        world:step(24)
        local pending, accepted, rejected = b.competitions:submissionStatus(remote)
        equal(pending, 0)
        equal(accepted, 1)
        equal(rejected, 1)
        equal(rec.head, 1)
        equal(remote.head, 1)
    end
)

test(
    "pending native evidence stays with its character across a shared SavedVariables installation",
    function()
        local world = World.new()
        local owner, hunter, alt = world:player("Owner", 1), world:player("Hunter", 6), world:player("Alt", 6)
        hunter.zone = 41
        local a, b, c = world:connect(owner), world:connect(hunter), world:connect(alt)
        location(b, hunter)
        world:step(8)
        local key = create(a, { kind = 3 })
        world:step(8)
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
        equal(c.competitions:join(c.competitions:get(key), 0), "competitionJoined")
        world:step(8)
        local rec = a.competitions:get(key)
        setTime(world, a, rec.event.start + 2)
        b.competitions:hunt(hunter.guid, "Creature-0-1-2-3-77-000000FC")
        local pending = b.competitions:get(key).pending
        local id, operation = next(pending)
        assert(id and operation.actor == hunter.guid)
        local legacyID = string.rep("a", 16)
        pending[legacyID] = {
            frames = {
                Codec.action("N", rec.event, ("%s|77|41|%d"):format(legacyID, a.platform:serverTime())),
            },
        }
        local saved = b.db
        hunter.core = nil
        c = world:connect(alt, saved)
        world:step(20)
        local own, _, _, legacy = c.competitions:submissionStatus(c.competitions:get(key))
        equal(own, 0)
        equal(legacy, 1)
        equal(rec.head, 0)
        b = world:connect(hunter, saved)
        world:step(24)
        equal(rec.head, 1)
        equal(rec.ledger[1].target, hunter.guid)
        local count, accepted = b.competitions:submissionStatus(b.competitions:get(key))
        equal(count, 0)
        equal(accepted, 1)
    end
)

test("competition history shares sealed hidden outcomes and keeps pre-3.0 hidden archives private", function()
    local world = World.new()
    local owner, other = world:player("Owner", 1), world:player("Alt", 6)
    local a, b = world:connect(owner), world:connect(other)
    world:step(8)
    local public = create(a, { title = "Risultato condiviso" })
    local hidden = create(a, { title = "Risultato svelato", hidden = true })
    world:step(8)
    for _, key in ipairs({ public, hidden }) do
        equal(a.competitions:join(a.competitions:get(key), 0), "competitionJoined")
    end
    local event = a.competitions:get(public).event
    setTime(world, a, Model.finish(event))
    equal(a.competitions:finalize(a.competitions:get(public), nil, ""), "competitionReconciling")
    setTime(world, a, Model.finish(event) + Model.reconciliation)
    for _, key in ipairs({ public, hidden }) do
        equal(a.competitions:finalize(a.competitions:get(key), nil, ""), "competitionFinalized")
    end
    -- An outcome a pre-3.0 build kept hidden stays with its organizer.
    local legacy = owner.guid .. ":" .. string.rep("c", 16)
    a.guild.competitionResults[legacy] = {
        id = legacy,
        kind = "competition",
        owner = owner.guid,
        title = "Risultato riservato",
        competitionKind = 5,
        teams = 0,
        hidden = true,
        at = a.platform:serverTime(),
        participants = {},
    }
    a.competitions.history = nil
    world:step(12)
    world.now = world.now + Model.retention + 120
    world:step(14)
    equal(a.competitions:get(public), nil)
    equal(a.competitions:get(hidden), nil)
    equal(#a.competitions:archives(), 3)
    equal(#b.competitions:archives(), 2)
    assert(b.guild.competitionResults[hidden] and b.guild.competitionResults[public])
    b = world:connect(other, a.db)
    world:step(12)
    equal(#b.competitions:archives(), 2)
    for _, row in ipairs(b.competitions:archives()) do
        assert(row.key ~= legacy)
    end
    -- A client that never saw the race gets the sealed hidden outcome from
    -- the archive like a public one.
    local fresh = world:connect(world:player("Fresh client", 6))
    a:rosterChanged()
    world:step(5)
    equal(#fresh.competitions:archives(), 0)
    fresh.competitions:touchArchive()
    world:step(18)
    equal(#fresh.competitions:archives(), 2)
    assert(fresh.guild.competitionResults[hidden])
    equal(fresh.guild.competitionResults[legacy], nil)
end)

test("a competition zone covers its child maps", function()
    local world = World.new()
    local core = world:connect(world:player("Owner", 1))
    world:step(2)
    local parents = { [4101] = 4100, [4100] = 41, [41] = 1414 }
    core.platform.api.C_Map = {
        GetMapInfo = function(id)
            return parents[id] and { mapID = id, parentMapID = parents[id] } or nil
        end,
    }
    local service = core.competitions
    assert(service:within(41, 41))
    assert(service:within(41, 4101))
    assert(service:within(41, 4100))
    equal(service:within(41, 1414), false)
    equal(service:within(42, 4101), false)
end)

test("a moderator cancellation stays final whether the organizer seal arrives before or after it", function()
    local world = World.new()
    local organizer, moderator, participant, observer =
        world:player("Organizer", 1),
        world:player("Moderator", 2),
        world:player("Participant", 6),
        world:player("Observer", 6)
    local a, b, c, d =
        world:connect(organizer),
        world:connect(moderator),
        world:connect(participant),
        world:connect(observer)
    world:step(8)
    local key = create(a)
    world:step(8)
    equal(c.competitions:join(c.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local rec = a.competitions:get(key)
    setTime(world, a, rec.event.start + 1)
    equal(
        a.competitions:score(rec, participant.guid, 77, 1, "Conferma", a.platform:serverTime(), 41),
        "competitionSaved"
    )
    world:step(10)
    local cancelPacket
    world.drop = function(packet)
        if packet.prefix == Codec.prefix and packet.message:match("^X|") then
            cancelPacket = packet.message
            return true
        end
    end
    equal(b.competitions:cancel(b.competitions:get(key)), "competitionCancelled")
    world:step(4)
    assert(cancelPacket)
    equal(a.competitions:get(key).cancelled, nil)
    setTime(world, a, Model.finish(rec.event) + Model.reconciliation)
    equal(a.competitions:finalize(rec, nil, ""), "competitionFinalized")
    world:step(8)
    local cancelled = b.competitions:get(key)
    assert(cancelled.cancelled)
    equal(cancelled.seal, nil)
    equal(b.guild.competitionResults and b.guild.competitionResults[key], nil)
    assert(d.competitions:get(key).seal)
    assert(d.guild.competitionResults[key])
    assert(d.guild.finalizations["competitionWin/" .. key .. "/" .. participant.guid])
    for _, core in ipairs({ a, d }) do
        core:receive(Codec.prefix, core.release:encode(cancelPacket), "GUILD", moderator.name)
        local voided = core.competitions:get(key)
        assert(voided.cancelled)
        equal(voided.seal, nil)
        equal(core.guild.competitionResults[key], nil)
        equal(#core.competitions:archives(), 0)
    end
    local reversal = d.guild.finalizations["competitionWinVoided/" .. key .. "/" .. participant.guid]
    equal(reversal.supersedes, "competitionWin/" .. key .. "/" .. participant.guid)
    equal(reversal.origin, moderator.guid)
    world.drop = nil
    -- A later organizer replay cannot restore the seal anywhere, and a
    -- client that missed the cancellation learns it from the moderator.
    for _, core in ipairs({ b, c, d }) do
        core.competitions:touch()
        world:step(8)
    end
    for _, core in ipairs({ a, b, c, d }) do
        assert(core.competitions:get(key).cancelled)
        equal(core.competitions:get(key).seal, nil)
        equal(core.guild.competitionResults and core.guild.competitionResults[key], nil)
    end
    equal(a.competitions:finalize(a.competitions:get(key), nil, ""), "competitionDenied")
end)

test("a pet's killing blow counts through the character's own count of killing blows", function()
    local world = World.new()
    local owner, hunter = world:player("Owner", 1), world:player("Hunter", 6)
    local a, b = world:connect(owner), world:connect(hunter)
    hunter.zone = 41
    location(b, hunter)
    world:step(8)
    local key = create(a, { kind = 3 })
    world:step(8)
    local service, watched, blows = b.competitions, {}, 5412
    service.watchDeaths = function(on)
        watched[#watched + 1] = on
    end
    b.platform.api.GetStatistic = function(id)
        return id == 1487 and tostring(blows) or nil
    end
    everyCatch(service)
    equal(service:join(service:get(key), 0), "competitionJoined")
    world:step(14)
    -- Long before the start nothing is followed.
    equal(#watched, 0)
    local function creature(index)
        return ("Creature-0-1-2-3-77-%08X"):format(index)
    end
    local function rise(by)
        blows = blows + by
        Evidence.blow(service)
    end
    local row = a.competitions:get(key).event
    setTime(world, a, row.start + 1)
    world:step(14)
    equal(#watched, 1)
    equal(watched[1], true)
    -- The count rises, then the creature dies: the pet's kill.
    rise(1)
    Evidence.died(service, creature(1))
    -- Someone else's creature: no rise, or a rise already used.
    Evidence.died(service, creature(2))
    world:step(1)
    Evidence.died(service, creature(3))
    -- The player's own kill, whichever event comes first, counts once.
    Evidence.kill(service, hunter.guid, creature(4))
    rise(1)
    Evidence.died(service, creature(4))
    Evidence.died(service, creature(5))
    world:step(1)
    rise(1)
    Evidence.died(service, creature(6))
    Evidence.kill(service, hunter.guid, creature(6))
    Evidence.died(service, creature(7))
    world:step(1)
    -- Three at once, told together; the fourth is not ours.
    rise(3)
    for index = 8, 11 do
        Evidence.died(service, creature(index))
    end
    world:step(1)
    -- A death without its criteria event reads the count by itself.
    blows = blows + 1
    Evidence.died(service, creature(12))
    world:step(1)
    -- A rise whose death never came does not wait for a stranger's.
    rise(1)
    world:step(1)
    Evidence.died(service, creature(13))
    -- The statistics arriving late are not kills.
    rise(5000)
    Evidence.died(service, creature(14))
    world:step(14)
    local rec = a.competitions:get(key)
    equal(rec.head, 7)
    for _, entry in pairs(rec.ledger) do
        equal(entry.target, hunter.guid)
        equal(entry.source, "N")
    end
    -- After the end the deaths are no longer followed.
    setTime(world, a, Model.finish(row) + 1)
    world:step(14)
    equal(#watched, 2)
    equal(watched[2], false)
    rise(1)
    Evidence.died(service, creature(15))
    equal(service.blows, nil)
end)

test("without the statistic a hunt still counts the player's own killing blows", function()
    local world = World.new()
    local owner, hunter = world:player("Owner", 1), world:player("Hunter", 6)
    local a, b = world:connect(owner), world:connect(hunter)
    hunter.zone = 41
    location(b, hunter)
    world:step(8)
    local key = create(a, { kind = 3 })
    world:step(8)
    local service = b.competitions
    everyCatch(service)
    equal(service:join(service:get(key), 0), "competitionJoined")
    setTime(world, a, a.competitions:get(key).event.start + 1)
    world:step(14)
    Evidence.blow(service)
    Evidence.died(service, "Creature-0-1-2-3-77-00000001")
    Evidence.kill(service, hunter.guid, "Creature-0-1-2-3-77-00000002")
    world:step(14)
    equal(a.competitions:get(key).head, 1)
end)

-- A guild race of half an hour: forty members, about ninety catches each.
test("a crowded half-hour fishing race keeps every catch within its results and traffic", function()
    local world = World.new()
    local organizer = world:player("Organizer", 1)
    local a = world:connect(organizer)
    local peers = {}
    for index = 1, 39 do
        peers[index] = world:connect(world:player("Angler" .. index, 6))
    end
    world:step(20)
    local items = { 6289, 6308, 6291, 6309, 6645 }
    local rules = {}
    for index, id in ipairs(items) do
        rules[index] = { id = id, points = index }
    end
    local key = create(a, { kind = 1, duration = 30, start = a.platform:serverTime() + 400, rules = rules })
    world:step(40)
    local record = a.competitions:get(key)
    local cores = { a }
    for _, core in ipairs(peers) do
        cores[#cores + 1] = core
    end
    for _, core in ipairs(cores) do
        core.competitions.zone = function()
            return 41
        end
        equal(core.competitions:join(core.competitions:get(key), 0), "competitionJoined")
        world:step(2)
    end
    world:step(60)
    local players = 0
    for _ in pairs(record.players) do
        players = players + 1
    end
    equal(players, 40)
    setTime(world, a, record.event.start + 1)
    local expected = {}
    for round = 1, 88 do
        for index, core in ipairs(cores) do
            local item = round % 40 == index % 40 and 4
                or round == 50 and index == 7 and 5
                or (round * 7 + index) % 3 + 1
            local at = core.platform:serverTime()
            local taken =
                core.competitions:lootScore(1, items[item], 1, 41, at, ("catch:%d:%d"):format(round, index))
            equal(taken, true)
            local me = core.character
            expected[me] = (expected[me] or 0) + item
        end
        world:step(20)
    end
    -- Before the end the standings already hold most of the race.
    local early = 0
    for _, row in ipairs(Model.board(record)) do
        early = early + row.total
    end
    assert(early > 0)
    setTime(world, a, Model.finish(record.event))
    world:step(28)
    local total = 0
    for _, row in ipairs(Model.board(record)) do
        equal(row.total, expected[row.key])
        total = total + row.total
    end
    assert(total > 6000)
    assert(record.head <= 512, "ledger " .. record.head)
    world:step(4)
    equal(a.competitions:finalize(record, nil, ""), "competitionFinalized")
    -- Every client ends with the same complete outcome.
    world:step(900)
    for _, core in ipairs(cores) do
        local own = core.competitions:get(key)
        equal(own.head, record.head)
        local size = 0
        for _ in pairs(own.ledger) do
            size = size + 1
        end
        equal(size, record.head)
    end
end)

-- More kills than the results a race can hold, some of them in one blow.
test("a crowded hunt keeps every kill, and a hunt of an earlier version still works", function()
    local world = World.new()
    local a = world:connect(world:player("Organizer", 1))
    local cores = { a }
    for index = 1, 11 do
        cores[index + 1] = world:connect(world:player("Hunter" .. index, 6))
    end
    world:step(20)
    local rules = { { id = 77, points = 2 }, { id = 78, points = 5 } }
    local key = create(a, { kind = 3, duration = 30, start = a.platform:serverTime() + 200, rules = rules })
    world:step(20)
    local record = a.competitions:get(key)
    equal(record.event.totals, true)
    for _, core in ipairs(cores) do
        core.competitions.zone = function()
            return 41
        end
        equal(core.competitions:join(core.competitions:get(key), 0), "competitionJoined")
        world:step(2)
    end
    world:step(20)
    setTime(world, a, record.event.start + 1)
    local expected, serial = {}, 0
    for round = 1, 30 do
        for index, core in ipairs(cores) do
            for _ = 1, 5 do
                serial = serial + 1
                local npc = (round + index) % 4 == 0 and 78 or 77
                local creature = ("Creature-0-1-2-3-%d-%08X"):format(npc, serial)
                core.competitions:hunt(core.character, creature)
                core.competitions:hunt(core.character, creature)
                expected[core.character] = (expected[core.character] or 0) + (npc == 78 and 5 or 2)
            end
        end
        world:step(50)
    end
    assert(serial > Model.maximumLedger)
    setTime(world, a, Model.finish(record.event))
    world:step(28)
    local board = Model.board(record)
    equal(#board, 12)
    for _, row in ipairs(board) do
        equal(row.total, expected[row.key])
    end
    assert(record.head <= 512, "ledger " .. record.head)
    equal(a.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(300)
    for _, core in ipairs(cores) do
        equal(core.competitions:get(key).head, record.head)
    end

    -- Without the mark each kill is a result of its own, as before 3.12.
    local old = draft(a, { kind = 3 })
    old.owner, old.id, old.created = a.character, ("b"):rep(16), a.platform:serverTime()
    for _, core in ipairs(cores) do
        local copy = { packet = "E" }
        for field, value in pairs(old) do
            copy[field] = value
        end
        local at = core.platform:serverTime()
        assert(core.competitions:acceptSnapshot(copy, a.character, at, "GUILD"))
    end
    key = Model.key(old)
    local hunter = cores[2]
    equal(hunter.competitions:join(hunter.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    setTime(world, a, old.start + 1)
    hunter.competitions:hunt(hunter.character, "Creature-0-1-2-3-77-0000FF01")
    hunter.competitions:hunt(hunter.character, "Creature-0-1-2-3-77-0000FF02")
    world:step(14)
    record = a.competitions:get(key)
    equal(record.event.totals, nil)
    equal(record.head, 2)
    equal(record.ledger[2].amount, 1)
end)

test("catches wait in a run, count at once for their owner and survive a team departure", function()
    local world = World.new()
    local organizer, member = world:player("Organizer", 1), world:player("Participant", 6)
    local a, b = world:connect(organizer), world:connect(member)
    world:step(8)
    local key =
        create(a, { kind = 1, duration = 30, teams = 2, zone = 41, rules = { { id = 77, points = 4 } } })
    world:step(10)
    equal(b.competitions:join(b.competitions:get(key), 1), "competitionJoined")
    world:step(5)
    local record, own = a.competitions:get(key), b.competitions:get(key)
    setTime(world, a, record.event.start + 60)
    local function catch(name)
        return b.competitions:lootScore(1, 77, 2, 41, b.platform:serverTime(), name)
    end
    equal(catch("one"), true)
    equal(catch("one"), false)
    world:step(5)
    equal(record.head, 1)
    equal(b.competitions:waitingPoints(own), 0)
    -- The next ones stay together until the interval has passed.
    equal(catch("two"), true)
    equal(catch("three"), true)
    equal(record.head, 1)
    equal(b.competitions:waitingPoints(own), 16)
    equal(addon.RaceHud.read(b, own, b.platform:serverTime()).points, 24)
    -- Leaving sends them, and the team keeps the points.
    equal(b.competitions:leave(own), "competitionLeft")
    world:step(20)
    equal(record.players[member.guid], nil)
    equal(record.head, 2)
    equal(record.ledger[2].amount, 4)
end)

test("a full outbox delays accepted results instead of dropping them", function()
    local world = World.new()
    local organizer, member = world:player("Organizer", 1), world:player("Participant", 6)
    local a, b = world:connect(organizer), world:connect(member)
    world:step(8)
    local key = create(a, { kind = 5, duration = 30 })
    equal(a.competitions:join(a.competitions:get(key), 0), "competitionJoined")
    world:step(15)
    local record = a.competitions:get(key)
    setTime(world, a, record.event.start + 1)
    for _ = 1, 100 do
        local at = a.platform:serverTime()
        equal(a.competitions:score(record, organizer.guid, 77, 1, "Prova", at, 41), "competitionSaved")
    end
    assert(next(record.unsent))
    world:step(400)
    equal(record.unsent, nil)
    equal(b.competitions:get(key).head, 100)
end)

local fishing = addon.FishingLoot

test("fishing data name real items and never more than a zone's catches", function()
    for zone, data in pairs(addon.FishingData.zones) do
        local total, seen = 0, {}
        for _, row in ipairs(data.forever or {}) do
            total = total + row[2]
        end
        assert(total <= 101, "zone " .. zone)
        assert(not data.catches or data.forever and addon.isInteger(data.catches, 1, 1000000))
        for _, entry in ipairs(fishing.entries({}, zone)) do
            assert(addon.Profile.id(entry.id) and not seen[entry.id])
            seen[entry.id] = true
        end
        local rules = fishing.rules(fishing.entries({}, zone), 30)
        assert(Model.validRules(rules, 1), "rules of zone " .. zone)
    end
end)

test("suggested fishing points grow faster than rarity and mark the rarest as special", function()
    equal(fishing.catches(30), 80)
    local thunderBluff = fishing.entries({}, 1456)
    local points, special = fishing.suggest(thunderBluff, 30)
    equal(points[6289], 1) -- half of the catches
    assert(points[6291] / points[6289] > 50 / 18)
    equal(special[6291], nil)
    equal(points[6311], 150)
    equal(special[6311], true)
    equal(points[8350], 200)
    equal(points[858], nil) -- potions score nothing
    -- A known but very rare catch is special in half an hour, not in a day.
    local rows = { { id = 1, group = "fish", percent = 60 }, { id = 2, group = "fish", percent = 1 } }
    points, special = fishing.suggest(rows, 30)
    equal(special[2], true)
    assert(points[2] >= 100)
    points, special = fishing.suggest(rows, 1440)
    equal(special[2], nil)
    assert(points[2] > 60)
    -- A fish common on the coast is not rare because few fish there.
    points = fishing.suggest(fishing.entries({}, 1420), 30)
    equal(points[6303], 1)
    -- Missing percentages stay missing.
    local hyjal = {}
    for _, entry in ipairs(fishing.entries({}, 2482)) do
        hyjal[entry.id] = entry
    end
    equal(hyjal[13889].percent, 35)
    assert(hyjal[13891] and hyjal[13891].percent == nil)
end)

test("the character's own catches replace the published percentages", function()
    local settings = {}
    equal(fishing.source(settings, 1451), "forever")
    local silithus = addon.FishingData.zones[1451]
    local shares = silithus.forever
    silithus.forever = nil
    equal(fishing.source(settings, 1451), "classic")
    silithus.forever = shares
    equal(fishing.source(settings, 1416), "forever")
    equal(select(2, fishing.source(settings, 1416)), 17690)
    -- A source without the number of catches still counts as Forever.
    equal(fishing.source(settings, 1456), "forever")
    equal(select(2, fishing.source(settings, 1456)), nil)
    for index = 1, 250 do
        fishing.count(settings, 1456, index % 5 == 0 and 6291 or 6289)
    end
    local source, total = fishing.source(settings, 1456)
    equal(source, "mine")
    equal(total, 250)
    for _, entry in ipairs(fishing.entries(settings, 1456)) do
        if entry.id == 6291 then
            equal(entry.percent, 20)
        elseif entry.id == 6289 then
            equal(entry.percent, 80)
        end
    end
end)
