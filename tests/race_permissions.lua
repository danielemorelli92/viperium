local addon, World, equal, test = ...
-- Races and tournaments give points and Scaglie: only Signore, Vicario and the
-- addon administrator organize and manage them (owner, 2026-12-24).
local Codec, Model, Permissions = addon.CompetitionWire, addon.CompetitionModel, addon.Permissions

local function inject(core, frames, sender, channel)
    for _, frame in ipairs(frames) do
        core:receive(Codec.prefix, core.release:encode(frame), channel or "GUILD", sender.name)
    end
end

local function setup()
    local world = World.new()
    local p = {
        leader = world:player("Leader", 1),
        vice = world:player("Vice", 2),
        captain = world:player("Captain", 3),
        knight = world:player("Knight", 4),
        member = world:player("Member", 6),
    }
    local c = {}
    for _, name in ipairs({ "leader", "vice", "captain", "knight", "member" }) do
        c[name] = world:connect(p[name])
    end
    world:step(8)
    return world, p, c
end

-- Runs `action` with the rule of the versions before this one.
local function before(action)
    local definition = Permissions.capabilities[4]
    equal(definition.key, "createRestrictedEvent")
    local ceiling, caps = definition.ceiling, Permissions.defaultCaps
    definition.ceiling, Permissions.defaultCaps = nil, "335453"
    local ok, result = pcall(action)
    definition.ceiling, Permissions.defaultCaps = ceiling, caps
    assert(ok, result)
    return result
end

local function race(core, values)
    local at = core.platform:serverTime()
    local row = {
        title = "Gara",
        description = "",
        prize = "",
        prizes = { 30, 20, 10 },
        start = at + 90,
        duration = 30,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 } },
    }
    for key, value in pairs(values or {}) do
        row[key] = value
    end
    return core.competitions:create(row)
end

local function cup(core)
    local at = core.platform:serverTime()
    return core.competitions.tournaments:create("Torneo", at - 86400, at + 7 * 86400, { 50, 0, 0 })
end

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
end

local function changed(event, values)
    local row = {}
    for _, field in ipairs(Model.editable) do
        row[field] = event[field]
    end
    for field, value in pairs(values) do
        row[field] = value
    end
    return row
end

test("only Signore and Vicario create races and tournaments", function()
    local world, p, c = setup()
    for _, name in ipairs({ "captain", "knight", "member" }) do
        equal(c[name].competitions:canCreate(), false)
        equal(c[name].competitions:canCreate(true), false)
        equal(race(c[name]), "competitionDenied")
        equal((cup(c[name])), "competitionDenied")
    end
    -- A client with the older rule still sends them: nobody takes them.
    local sent = before(function()
        local _, key = race(c.captain)
        local _, tournament = cup(c.knight)
        return {
            key = key,
            tournament = tournament,
            event = c.captain.competitions:get(key).event,
            header = c.knight.competitions.tournaments:get(tournament).header,
        }
    end)
    inject(c.member, Codec.event(sent.event), p.captain)
    inject(c.member, addon.TournamentWire.header(sent.header), p.knight)
    equal(c.member.competitions:get(sent.key), nil)
    equal(c.member.competitions.tournaments:get(sent.tournament), nil)
    local _, key = race(c.vice)
    local _, tournament = cup(c.leader)
    world:step(12)
    assert(c.member.competitions:get(key) and c.member.competitions.tournaments:get(tournament))
    -- A Capitano manages the calendar of the others, not their races.
    assert(c.captain.calendar:moderates(p.captain.guid))
    equal(c.captain.competitions:canEdit(c.captain.competitions:get(key)), false)
    equal(c.captain.competitions:canRecord(c.captain.competitions:get(key)), false)
    equal(c.captain.competitions:cancel(c.captain.competitions:get(key)), "competitionDenied")
    equal(c.captain.competitions:remove(key), "competitionDenied")
    equal(c.captain.competitions.tournaments:remove(tournament), "competitionDenied")
    local tournaments = c.captain.competitions.tournaments
    equal(tournaments:canEdit(tournaments:get(tournament)), false)
end)

test("a permission saved by an earlier version does not open races to other ranks", function()
    local world, p, c = setup()
    local native = world:administrator(world:player("Muzio Visconti", 6))
    c.muzio = world:connect(native)
    for _, core in pairs(c) do
        core:rosterChanged()
    end
    world:step(10)
    equal(c.muzio.policy:defaultRanks(), "policySaved")
    local record = c.muzio.policy.record
    local wide = assert(addon.Wire.packPolicy({
        kind = "A",
        revision = record.revision + 1,
        at = record.at,
        ranks = record.ranks,
        caps = "036663",
    }))
    for _, core in pairs(c) do
        equal(core.policy:apply(native.guid, wide), "applied")
        equal(core.policy.record.caps, "036663")
        equal(core.policy:caps(), "036263")
    end
    assert(c.member.policy:can("createEvent"))
    equal(c.captain.policy:can("createRestrictedEvent"), false)
    assert(c.vice.policy:can("createRestrictedEvent"))
    equal(race(c.knight), "competitionDenied")
    -- The administrator can narrow it, never widen it past Vicario.
    for level = 3, 6 do
        equal(c.muzio.policy:changeCapability("createRestrictedEvent", level), "policyRacesReserved")
    end
    equal(c.muzio.policy.record.raw, wide.raw)
    equal(c.muzio.policy:changeCapability("createEvent", 5), "policySaved")
    equal(c.muzio.policy.record.caps, "035263")
    equal(c.muzio.policy:changeCapability("createRestrictedEvent", 1), "policySaved")
    world:step(10)
    equal(c.vice.policy:can("createRestrictedEvent"), false)
    assert(c.leader.policy:can("createRestrictedEvent"))
    -- The administrator manages the races whatever the rank.
    local _, key = race(c.leader)
    world:step(10)
    equal(c.vice.competitions:remove(key), "competitionDenied")
    equal(c.muzio.competitions:remove(key), "competitionRemoved")
    world:step(10)
    equal(c.member.competitions:get(key), nil)
    assert(p)
end)

test("a race of a Capitano stored before the rule ends and gives its Scaglie", function()
    local world, p, c = setup()
    local key = before(function()
        local status, created = race(c.captain)
        equal(status, "competitionSaved")
        world:step(8)
        equal(c.member.competitions:join(c.member.competitions:get(created), 0), "competitionJoined")
        world:step(8)
        return created
    end)
    local record = c.captain.competitions:get(key)
    setTime(world, c.captain, record.event.start + 1)
    local at = c.captain.platform:serverTime()
    -- Its organizer adds no points by hand and changes nothing.
    equal(c.captain.competitions:score(record, p.member.guid, 77, 3, "Conferma", at, 41), "competitionDenied")
    equal(c.captain.competitions:endNow(record), "competitionDenied")
    equal(
        c.captain.competitions:edit(record, changed(record.event, { title = "Altro" })),
        "competitionDenied"
    )
    equal(c.captain.competitions:remove(key), "competitionDenied")
    -- Higher prizes from a client with the older rule are refused; an earlier
    -- end is taken, or the seal that follows would be refused.
    local raised = Model.revise(record.event, changed(record.event, { prizes = { 10000, 0, 0 } }))
    raised.revision, raised.edited = 1, at
    inject(c.member, Codec.revision(raised), p.captain)
    equal(c.member.competitions:get(key).event.prizes[1], 30)
    local shorter = Model.revise(record.event, changed(record.event, { duration = 20 }))
    shorter.revision, shorter.edited = 1, at
    inject(c.member, Codec.revision(shorter), p.captain)
    equal(c.member.competitions:get(key).event.duration, 20)
    -- Results still arrive, here from a Vicario, and the organizer seals.
    equal(
        c.vice.competitions:score(c.vice.competitions:get(key), p.member.guid, 77, 3, "Conferma", at, 41),
        "competitionSubmitted"
    )
    world:step(12)
    equal(record.head, 1)
    setTime(world, c.captain, Model.finish(record.event) + Model.reconciliation)
    equal(c.captain.competitions:finalize(record, nil, ""), "competitionFinalized")
    world:step(12)
    for _, core in pairs(c) do
        equal(addon.Scaglie.balance(core, p.member.guid), 30)
    end
    -- Only who manages the races corrects or deletes the result.
    equal(c.captain.competitions:pointRepriceOptions(key), nil)
    equal(c.captain.competitions:remove(key), "competitionDenied")
    equal(c.vice.competitions:remove(key), "competitionRemoved")
    world:step(12)
    equal(addon.Scaglie.balance(c.member, p.member.guid), 0)
end)

test("a Vicario closes the tournament a Capitano opened before the rule", function()
    local world, p, c = setup()
    local key = before(function()
        local _, created = cup(c.captain)
        local service = c.captain.competitions.tournaments
        local at = c.captain.platform:serverTime()
        local _, id = service:addStage(service:get(created), "Tappa", at - 100)
        equal(service:setScores(service:get(created), id, { [p.member.guid] = 5 }), "tournamentSaved")
        equal(service:confirm(service:get(created), id), "tournamentSaved")
        world:step(30)
        return created
    end)
    local own, service = c.captain.competitions.tournaments, c.vice.competitions.tournaments
    equal(own:close(own:get(key)), "competitionDenied")
    equal(service:close(service:get(key)), "tournamentClosed")
    world:step(20)
    for _, core in pairs(c) do
        assert(core.competitions.tournaments:get(key).header.closed)
        equal(addon.Scaglie.balance(core, p.member.guid), 50)
    end
end)

test("a result seen before the enrolment is refused where it is written and never waits", function()
    local world, p, c = setup()
    local function begin(values)
        local status, key = race(c.leader, values)
        equal(status, "competitionSaved")
        world:step(10)
        return key, c.leader.competitions:get(key)
    end
    local function enrol(name, key)
        equal(c[name].competitions:join(c[name].competitions:get(key), 0), "competitionJoined")
        world:step(12)
        return c.vice.competitions:get(key).players[p[name].guid].at
    end
    local function score(name, key, rule, observed, opponent)
        local service = c[name].competitions
        local record, target = service:get(key), p.member.guid
        return service:score(
            record,
            target,
            rule,
            1,
            "Visto dal vivo",
            observed,
            record.event.zone,
            opponent and p[opponent].guid
        ),
            next(record.pending)
    end
    local key, record = begin()
    setTime(world, c.leader, record.event.start + 300)
    local at = enrol("member", key)
    -- From the Vicario, who sends it to the organizer, and from the organizer.
    for _, name in ipairs({ "vice", "leader" }) do
        local status, waiting = score(name, key, 77, at - 60)
        equal(status, "competitionBeforeEnrolment")
        equal(waiting, nil)
    end
    equal(score("vice", key, 77, at + 1), "competitionSubmitted")
    world:step(12)
    equal(record.head, 1)
    equal(next(c.vice.competitions:get(key).pending), nil)
    -- A duel counts for both: the other one may have enrolled later.
    key, record = begin({ kind = 4, rules = { { id = 1, points = 5 } } })
    setTime(world, c.leader, record.event.start + 300)
    enrol("member", key)
    at = enrol("knight", key)
    for _, name in ipairs({ "vice", "leader" }) do
        local status, waiting = score(name, key, 1, at - 2, "knight")
        equal(status, "competitionBeforeEnrolment")
        equal(waiting, nil)
    end
    equal(score("vice", key, 1, at + 1, "knight"), "competitionSubmitted")
    world:step(12)
    equal(record.head, 1)
    equal(next(c.vice.competitions:get(key).pending), nil)
    -- Nobody scores against a member of the same team.
    key, record = begin({ kind = 4, teams = 2, rules = { { id = 1, points = 5 } } })
    for _, name in ipairs({ "member", "knight" }) do
        equal(c[name].competitions:join(c[name].competitions:get(key), 1), "competitionJoined")
    end
    setTime(world, c.leader, record.event.start + 300)
    world:step(12)
    for _, name in ipairs({ "vice", "leader" }) do
        local status, waiting = score(name, key, 1, record.event.start + 60, "knight")
        equal(status, "competitionInvalidScore")
        equal(waiting, nil)
    end
end)
