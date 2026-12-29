local addon, World, equal, test = ...
local Model, Codec, Evidence = addon.CompetitionModel, addon.CompetitionWire, addon.CompetitionEvidence

-- Which kills, catches and gathered items of the player become points, and
-- which are only suggested to the organizer.

local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)
local draft, create, setTime, location = tools.draft, tools.publish, tools.setTime, tools.location
local everyCatch, scoreNotices = tools.everyCatch, tools.scoreNotices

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
