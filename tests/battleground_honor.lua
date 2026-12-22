local addon, World, equal, test = ...
local Model, Codec, Honor = addon.CompetitionModel, addon.CompetitionWire, addon.BattlegroundHonor

-- Global strings of the 1.60.1 (71139) client, from the runtime dump.
local strings = {
    COMBATLOG_HONORAWARD = "You have been awarded %d Honor.",
    COMBATLOG_HONORGAIN = "%s dies (Honorable Kill: %s). You gain %d Honor.",
    COMBATLOG_HONORGAIN_EXHAUSTION1 = "%s dies (Honorable Kill: %s). You gain %d Honor (%s %s bonus).",
    COMBATLOG_HONORGAIN_NO_RANK = "%s dies (Honorable Kill). You gain %d Honor.",
    COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1 = "%s dies (Honorable Kill). You gain %d Honor (%s %s bonus).",
}

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

-- Mocks the native battleground surface on one client. `player.instance`
-- is the instance type IsInInstance reports; nil means the open world.
-- `player.map` is the instance ID GetInstanceInfo reports; nil leaves it
-- unreadable.
local function battlefield(core, player)
    local api = core.platform.api
    for name, text in pairs(strings) do
        api[name] = text
    end
    api.IsInInstance = function()
        return player.instance ~= nil, player.instance or "none"
    end
    api.UnitFactionGroup = function()
        return "Horde"
    end
    api.GetBattlefieldWinner = function()
        return player.winner
    end
    api.Constants = { CurrencyConsts = { CLASSIC_HONOR_CURRENCY_ID = 1901 } }
    api.GetInstanceInfo = function()
        if player.broken then
            error("instance unavailable")
        end
        return "Campo", player.instance or "none", 0, "", 40, 0, false, player.map
    end
end

local function draft(core, changes)
    local row = {
        title = "Onore in campo",
        description = "",
        prize = "",
        start = core.platform:serverTime() + 90,
        duration = 30,
        kind = Model.battleground,
        zone = Model.anyBattleground,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 1, points = 2 }, { id = 2, points = 50 }, { id = 3, points = 3 } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    return row
end

test("honor chat patterns come from the client strings and read one amount", function()
    local patterns = Honor.patterns(strings)
    equal(#patterns, 5)
    local kind, amount = Honor.parse("Grunt dies (Honorable Kill: Sergeant). You gain 21 Honor.", patterns)
    equal(kind, "kill")
    equal(amount, 21)
    kind, amount = Honor.parse("Grunt dies (Honorable Kill). You gain 7 Honor (+3 Rested bonus).", patterns)
    equal(kind, "kill")
    equal(amount, 7)
    kind, amount = Honor.parse("You have been awarded 180 Honor.", patterns)
    equal(kind, "award")
    equal(amount, 180)
    equal(Honor.parse("You have been awarded lots of Honor.", patterns), nil)
    equal(Honor.parse("You receive currency: Honor x5", patterns), nil)
    equal(Honor.parse(("x"):rep(600), patterns), nil)
    -- Positional conversions keep the amount capture; two integers are refused.
    local pattern, index = Honor.pattern("Hai ottenuto %2$s: %1$d Onore (100%%).")
    equal(index, 2)
    equal(("Hai ottenuto Rango: 40 Onore (100%)."):match(pattern), "Rango")
    equal(Honor.pattern("%d dies, %d Honor."), nil)
    equal(Honor.pattern("No amount: %s"), nil)
    equal(Honor.pattern("Broken %q"), nil)
    equal(Honor.pattern(nil), nil)
end)

test("battleground competitions validate their zone marker, rules and wire records", function()
    local world = World.new()
    local a = world:connect(world:player("Organizer", 1))
    world:step(3)
    local at = a.platform:serverTime()
    local row = draft(a)
    row.owner, row.id, row.created = a.character, ("ab"):rep(8), at
    assert(Model.valid(row, at))
    row.zone = 41
    assert(not Model.valid(row, at))
    -- One known battleground instance is valid; an unknown instance is not.
    for _, id in ipairs({ 489, 529, 2997, 30 }) do
        row.zone = id
        assert(Model.valid(row, at), id)
    end
    for _, id in ipairs({ 0, 2107, 3005, 4294967294 }) do
        row.zone = id
        assert(not Model.valid(row, at), id)
    end
    -- Other kinds keep any map, including a number that is also an instance.
    row.kind = 1
    row.rules = { { id = 1, points = 1 } }
    row.zone = 489
    assert(Model.valid(row, at))
    row.zone = Model.anyBattleground
    assert(not Model.valid(row, at))
    row.kind = Model.battleground
    row.rules = { { id = 1, points = 2 }, { id = 2, points = 50 }, { id = 3, points = 3 } }
    assert(not Model.validRules({ { id = 4, points = 1 } }, Model.battleground))
    assert(Model.validRules({ { id = 3, points = 1000 } }, Model.battleground))
    local parts = {}
    for index, frame in ipairs(Codec.event(row)) do
        assert(#frame <= 255)
        parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
    end
    local body = table.concat(parts)
    local copy = assert(Codec.unpack(body, at))
    equal(copy.kind, Model.battleground)
    equal(copy.zone, Model.anyBattleground)
    equal(#copy.rules, 3)
    local lead, action = Codec.decodeAction(
        Codec.action("N", row, ("%s|%d|%d|%d|%d"):format(("cd"):rep(8), 1, row.zone, at, 1000)),
        at
    )
    equal(lead, "N")
    equal(action.amount, 1000)
    equal(action.zone, Model.anyBattleground)
    lead = Codec.decodeAction(
        Codec.action("N", row, ("%s|1|%d|%d|1001"):format(("cd"):rep(8), row.zone, at)),
        at
    )
    equal(lead, nil)

    -- A limited competition keeps its battleground across the wire.
    row.zone = 2997
    parts = {}
    for index, frame in ipairs(Codec.event(row)) do
        assert(#frame <= 255)
        parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
    end
    copy = assert(Codec.unpack(table.concat(parts), at))
    equal(copy.zone, 2997)
    lead, action = Codec.decodeAction(
        Codec.action("N", row, ("%s|%d|%d|%d|%d"):format(("cd"):rep(8), 1, row.zone, at, 7)),
        at
    )
    equal(lead, "N")
    equal(action.zone, 2997)
    -- An event naming an unknown battleground is dropped on receipt.
    row.zone = 1234
    parts = {}
    for index, frame in ipairs(Codec.event(row)) do
        parts[index] = select(4, addon.RecordWire.fragment(frame, Codec.maxParts))
    end
    equal(Codec.unpack(table.concat(parts), at), nil)
end)

test("a competition limited to one battleground scores only in that instance", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Fighter", 6)
    local a, b = world:connect(owner), world:connect(player)
    battlefield(b, player)
    world:step(8)
    local rules = { rules = { { id = 1, points = 1 }, { id = 2, points = 10 } } }
    local _, every = a.competitions:create(draft(a, rules))
    local limited = draft(a, rules)
    limited.zone = 489
    local status, warsong = a.competitions:create(limited)
    equal(status, "competitionSaved")
    world:step(8)
    for _, key in ipairs({ every, warsong }) do
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    end
    world:step(8)
    equal(b.competitions:get(warsong).event.zone, 489)
    setTime(world, a, a.competitions:get(warsong).event.start + 1)

    -- Arathi Basin: only the competition for every battleground takes it.
    player.instance, player.map = "pvp", 529
    assert(Honor.chat(b.competitions, "You have been awarded 30 Honor.", 1))
    equal(b.competitions:get(every).honorRuns[player.guid].honor, 30)
    equal(b.competitions:get(warsong).honorRuns, nil)
    equal(b.competitions.honorState.otherInstance, 1)
    player.instance = nil
    Honor.maintain(b.competitions, b.platform:serverTime())
    -- Each visit starts later, so every run has its own evidence.
    setTime(world, a, a.platform:serverTime() + 60)

    -- Warsong Gulch: both take the Honor and the win.
    player.instance, player.map = "pvp", 489
    assert(Honor.chat(b.competitions, "You have been awarded 40 Honor.", 2))
    assert(Honor.matchComplete(b.competitions, 0))
    equal(b.competitions:get(warsong).honorRuns[player.guid].honor, 40)
    equal(b.competitions:get(warsong).honorRuns[player.guid].wins, 1)
    player.instance = nil
    Honor.maintain(b.competitions, b.platform:serverTime())
    -- Each visit starts later, so every run has its own evidence.
    setTime(world, a, a.platform:serverTime() + 60)

    -- An unreadable instance: the limited competition takes nothing.
    player.instance, player.map = "pvp", nil
    assert(Honor.chat(b.competitions, "You have been awarded 50 Honor.", 3))
    equal(b.competitions:get(warsong).honorRuns, nil)
    player.broken = true
    assert(Honor.chat(b.competitions, "You have been awarded 5 Honor.", 4))
    equal(b.competitions:get(warsong).honorRuns, nil)
    equal(b.competitions.honorState.unknownInstance, 2)
    local lines = Honor.report(b.competitions)
    equal(
        lines[4],
        addon.L.reportBattlegroundInstance:format(addon.L.reportBattlegroundNoInstance, "-", 2, 1)
    )
    player.broken, player.map = false, 2997
    lines = Honor.report(b.competitions)
    equal(lines[4], addon.L.reportBattlegroundInstance:format("2997", "Campo", 2, 1))
    player.instance = nil
    Honor.maintain(b.competitions, b.platform:serverTime())

    world:step(30)
    local totals = {}
    for _, key in ipairs({ every, warsong }) do
        local record = a.competitions:get(key)
        totals[key] = 0
        for _, entry in pairs(record.ledger) do
            equal(entry.zone, record.event.zone)
            totals[key] = totals[key] + entry.delta
        end
    end
    equal(totals[every], 30 + 40 + 10 + 50 + 5)
    equal(totals[warsong], 40 + 10)
end)

test("the organizer may change the battleground before the start only", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Fighter", 6)
    local a, b = world:connect(owner), world:connect(player)
    world:step(8)
    local _, key = a.competitions:create(draft(a))
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local function changes(zone)
        local event = a.competitions:get(key).event
        local row = {}
        for _, name in ipairs(Model.editable) do
            row[name] = event[name]
        end
        row.zone = zone
        return row
    end
    equal(a.competitions:edit(a.competitions:get(key), changes(1234)), "competitionInvalid")
    equal(a.competitions:edit(a.competitions:get(key), changes(30)), "competitionEdited")
    world:step(14)
    equal(a.competitions:get(key).event.zone, 30)
    equal(b.competitions:get(key).event.zone, 30)
    equal(a.competitions:edit(a.competitions:get(key), changes(Model.anyBattleground)), "competitionEdited")
    world:step(14)
    equal(b.competitions:get(key).event.zone, Model.anyBattleground)
    setTime(world, a, a.competitions:get(key).event.start + 1)
    equal(a.competitions:edit(a.competitions:get(key), changes(529)), "competitionEditLocked")
    equal(b.competitions:get(key).event.zone, Model.anyBattleground)
end)

test(
    "battleground honor scores only inside the window and instance, once per chat line, and seals",
    function()
        local world = World.new()
        local owner, player, rival =
            world:player("Organizer", 1), world:player("Fighter", 6), world:player("Rival", 6)
        local a, b, c = world:connect(owner), world:connect(player), world:connect(rival)
        battlefield(b, player)
        battlefield(c, rival)
        world:step(8)
        local status, key = a.competitions:create(draft(a))
        equal(status, "competitionSaved")
        world:step(8)
        equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
        equal(c.competitions:join(c.competitions:get(key), 0), "competitionJoined")
        world:step(8)
        local row = a.competitions:get(key).event

        -- Before the start nothing is taken, even inside a battleground.
        player.instance = "pvp"
        assert(not Honor.chat(b.competitions, "You have been awarded 300 Honor.", 1))
        setTime(world, a, row.start + 1)

        -- Outside a battleground the gain is rejected and counted.
        player.instance = nil
        assert(not Honor.chat(b.competitions, "You have been awarded 300 Honor.", 2))
        equal(b.competitions.honorState.outside, 1)

        player.instance = "pvp"
        local kill = "Grunt dies (Honorable Kill: Sergeant). You gain 20 Honor."
        assert(Honor.chat(b.competitions, kill, 3))
        assert(not Honor.chat(b.competitions, kill, 3))
        assert(Honor.chat(b.competitions, "You have been awarded 1200 Honor.", 4))
        Honor.currency(b.competitions, 1901, 1220)
        Honor.currency(b.competitions, 1792, 50)
        -- The client reads the winner and its side: Horde is 0.
        assert(Honor.matchComplete(b.competitions, 0))
        player.winner = 0
        assert(not Honor.matchComplete(b.competitions, nil))
        -- A lost match scores no win for the rival.
        rival.instance = "pvp"
        assert(not Honor.matchComplete(c.competitions, 1))
        assert(Honor.chat(c.competitions, "You have been awarded 90 Honor.", 9))

        -- Inside the battleground the run stays open.
        world:step(14)
        equal(a.competitions:get(key).head, 0)
        local run = b.competitions:get(key).honorRuns[player.guid]
        equal(run.honor, 1220)
        equal(run.kills, 1)
        equal(run.wins, 1)

        -- Leaving closes the run: 1220 Honor travel as 1000 + 220.
        player.instance, rival.instance = nil, nil
        Honor.maintain(b.competitions, b.platform:serverTime())
        Honor.maintain(c.competitions, c.platform:serverTime())
        equal(b.competitions:get(key).honorRuns, nil)
        world:step(30)
        local record = a.competitions:get(key)
        equal(record.head, 5)
        local totals = {}
        for _, entry in pairs(record.ledger) do
            equal(entry.source, "N")
            equal(entry.zone, Model.anyBattleground)
            totals[entry.target] = (totals[entry.target] or 0) + entry.delta
        end
        equal(totals[player.guid], 1220 * 2 + 50 + 3)
        equal(totals[rival.guid], 180)
        equal(next(b.competitions:get(key).pending), nil)
        for _, frame in ipairs(world.traffic) do
            if frame.prefix == Codec.prefix and frame.message:match("^N|") then
                equal(frame.channel, "WHISPER")
                assert(#frame.message <= 255)
            end
        end

        -- A second maintenance or a replayed line adds nothing.
        Honor.maintain(b.competitions, b.platform:serverTime())
        world:step(14)
        equal(a.competitions:get(key).head, 5)

        -- After the end gains are ignored.
        setTime(world, a, Model.finish(row) + 1)
        player.instance = "pvp"
        assert(not Honor.chat(b.competitions, "You have been awarded 500 Honor.", 10))
        player.instance = nil

        local lines = addon.BattlegroundHonor.report(b.competitions)
        equal(lines[1], addon.L.reportBattlegroundSources:format(addon.L.yes, addon.L.yes))
        equal(lines[2], addon.L.reportBattlegroundHonor:format(5, 2020, 1, 1, 1))
        equal(lines[3], addon.L.reportBattlegroundCurrency:format(1, 1220, 0))

        setTime(world, a, Model.finish(row) + Model.reconciliation)
        equal(a.competitions:finalize(a.competitions:get(key), nil, ""), "competitionFinalized")
        world:step(20)
        local result = b.guild.competitionResults[key]
        assert(result and result.participants[player.guid].won)
        assert(result.participants[rival.guid].attended)
        equal(result.competitionKind, Model.battleground)
        local board = Model.board(b.competitions:get(key))
        equal(board[1].key, player.guid)
        equal(board[1].total, 2493)
    end
)

test("a run that ends with the competition keeps only gains inside the window", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Fighter", 6)
    local a, b = world:connect(owner), world:connect(player)
    battlefield(b, player)
    world:step(8)
    local _, key = a.competitions:create(draft(a, { rules = { { id = 1, points = 1 } } }))
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    local row = a.competitions:get(key).event
    setTime(world, a, Model.finish(row) - 20)
    player.instance = "pvp"
    assert(Honor.chat(b.competitions, "You have been awarded 40 Honor.", 1))
    -- Kills do not score without a kill rule, and wins without a win rule.
    assert(Honor.chat(b.competitions, "Grunt dies (Honorable Kill). You gain 5 Honor.", 2))
    assert(not Honor.matchComplete(b.competitions, 0))
    setTime(world, a, Model.finish(row) + 1)
    assert(not Honor.chat(b.competitions, "You have been awarded 60 Honor.", 3))
    -- The tick closes the run of an ended competition while still inside.
    world:step(30)
    local record = a.competitions:get(key)
    equal(record.head, 1)
    equal(record.ledger[1].delta, 45)
    equal(record.ledger[1].amount, 45)
end)

test("a hidden battleground competition keeps the honor standings with the organizer", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Fighter", 6)
    local a, b = world:connect(owner), world:connect(player)
    battlefield(b, player)
    world:step(8)
    local _, key = a.competitions:create(draft(a, { hidden = true }))
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    setTime(world, a, a.competitions:get(key).event.start + 1)
    player.instance = "pvp"
    assert(Honor.chat(b.competitions, "You have been awarded 10 Honor.", 1))
    player.instance = nil
    Honor.maintain(b.competitions, b.platform:serverTime())
    world:step(30)
    equal(a.competitions:get(key).head, 1)
    equal(a.competitions:get(key).ledger[1].delta, 20)
    equal(b.competitions:get(key).head, 0)
    assert(not b.competitions:canSeeScores(b.competitions:get(key)))
end)

test("missing battleground APIs disable scoring and show in the diagnostics report", function()
    local world = World.new()
    local owner, player = world:player("Organizer", 1), world:player("Fighter", 6)
    local a, b = world:connect(owner), world:connect(player)
    world:step(8)
    local _, key = a.competitions:create(draft(a))
    world:step(8)
    equal(b.competitions:join(b.competitions:get(key), 0), "competitionJoined")
    world:step(8)
    setTime(world, a, a.competitions:get(key).event.start + 1)
    -- No global strings and no IsInInstance: nothing is parsed or scored.
    assert(not Honor.chat(b.competitions, "You have been awarded 10 Honor.", 1))
    assert(not Honor.matchComplete(b.competitions, 0))
    Honor.currency(b.competitions, 1901, 10)
    Honor.maintain(b.competitions, b.platform:serverTime())
    world:step(14)
    equal(a.competitions:get(key).head, 0)
    local lines = Honor.report(b.competitions)
    equal(lines[1], addon.L.reportBattlegroundSources:format(addon.L.no, addon.L.no))
    equal(lines[3], addon.L.reportBattlegroundCurrency:format(0, 0, 1))
    local report = table.concat(b:report(), "\n")
    assert(report:find(lines[1], 1, true))
end)

test("the battleground rule draft offers Honor, wins and honorable kills with Italian names", function()
    local world = World.new()
    local a = world:connect(world:player("Organizer", 1))
    local rules = addon.CompetitionRuleDraft.new(a)
    rules:reset(Model.battleground)
    equal(#rules.drafts[Model.battleground], 1)
    assert(Model.validRules(rules.drafts[Model.battleground], Model.battleground))
    local rows = rules:catalogue(Model.battleground, nil, nil, false, false, "")
    equal(#rows, 3)
    equal(rows[1].name, addon.L.competitionBattlegroundRules[1])
    equal(rows[1].points, 1)
    equal(rules:name(Model.battleground, 2), "Vittoria nel campo di battaglia")
    equal(rules:name(Model.battleground, 3), "Uccisione onorevole")
    equal(addon.L.competitionKinds[Model.battleground], "Campi di battaglia")
end)
