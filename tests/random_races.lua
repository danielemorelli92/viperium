-- The races and tournaments of the guild played at random on several clients: who enrols,
-- catches, leaves, goes out of the game and comes back, while who organizes changes, closes
-- and cancels, corrects by hand and makes tournaments of them. In the end every client shows
-- the same places, points and Scaglie, and no catch is counted twice.
local addon, World, _, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local Model, Scaglie = addon.CompetitionModel, addon.Scaglie
local number, one = Random.number, Random.one
local names = { "Zunji", "Kuro", "Muzio", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local zone = 41
local serial, reopened

local function service(player)
    return player.core.competitions
end

local function clock(player)
    return player.core.platform:serverTime()
end

local function online(world, first, last)
    local rows = {}
    for index = first, math.min(last, #world.players) do
        if world.players[index].core then
            rows[#rows + 1] = world.players[index]
        end
    end
    return one(rows)
end

-- A race this client has, one of those still open more often.
local function race(player)
    local open, all = {}, {}
    for key, record in pairs(service(player):data() or {}) do
        all[#all + 1] = key
        if not record.seal and not record.cancelled then
            open[#open + 1] = key
        end
    end
    table.sort(all)
    table.sort(open)
    local key = number(8) > 1 and one(open) or one(all)
    return key and service(player):get(key), key
end

local function tournament(player)
    local own = service(player).tournaments
    local record = one(own:list())
    return record, own
end

-- The first two and the third, who administers, organize.
local function organizer(world)
    return online(world, 1, 3)
end

local function member(world)
    return online(world, 1, #world.players)
end

local function create(_, player)
    local kind = one({ 1, 1, 2, 3, 4, 5, 6 })
    local teams = number(3) == 1 and number(2) + 1 or 0
    local matches = kind == 6 and number(2) == 1 and number(3) or nil
    return service(player):create({
        title = "Gara " .. serial,
        description = "",
        prize = "",
        prizes = number(4) > 1 and { 100, 50, 25 } or nil,
        start = clock(player) + number(300),
        duration = 5 + number(20),
        kind = kind,
        zone = kind == 6 and Model.anyBattleground or zone,
        matches = matches,
        scoring = matches and number(3) or nil,
        hidden = number(4) == 1,
        teams = teams,
        minimum = 0,
        maximum = 0,
        rules = kind == 4 and { { id = 1, points = 5 } }
            or kind == 6 and { { id = 1, points = 1 }, { id = 2, points = 50 }, { id = 3, points = 5 } }
            or { { id = 77, points = number(5) }, { id = 78, points = 5 + number(5) } },
    })
end

local function join(_, player)
    local record = race(player)
    return record and service(player):join(record, record.event.teams > 0 and number(record.event.teams) or 0)
end

local function leave(_, player)
    local record = race(player)
    return record and service(player):leave(record)
end

local function catch(world, player)
    for _ = 1, number(4) do
        serial = serial + 1
        local item, amount, at = 76 + number(2), number(3), clock(player)
        for kind = 1, 3 do
            service(player):nativeScore(kind, item, amount, zone, at, "catch" .. serial)
        end
        for key, record in pairs(service(player):data() or {}) do
            local run = record.catchRuns and record.catchRuns[player.guid]
            local last = run and run.recent[#run.recent]
            if last and last.evidence == "catch" .. serial then
                world.caught[key] = world.caught[key] or {}
                local own = world.caught[key]
                own[player.guid] = (own[player.guid] or 0) + amount
            end
        end
        world:step(number(20))
        if not player.core then
            return
        end
    end
    return "catches"
end

-- A battleground from the first Honor to the exit, unless the game is closed in it.
local function battle(world, player)
    local own, instance = service(player), 489
    own:maintainBattleground(clock(player), true, instance, true)
    for _ = 1, number(5) do
        own:battlegroundGain("honor", number(200), clock(player), instance)
        if number(2) == 1 then
            own:battlegroundGain("kills", 1, clock(player), instance)
        end
        world:step(number(20))
        own:maintainBattleground(clock(player), true, instance)
    end
    if number(2) == 1 then
        own:battlegroundGain("wins", 1, clock(player), instance)
        own:battlegroundOver(clock(player))
    end
    for _ = 1, 3 do
        world:step(12)
        own:maintainBattleground(clock(player), false)
    end
    return "battleground"
end

local function byHand(_, player)
    local record = race(player)
    if not record or record.event.kind < 4 or record.event.kind == 6 then
        return
    end
    local enrolled = {}
    for guid in pairs(record.players) do
        enrolled[#enrolled + 1] = guid
    end
    table.sort(enrolled)
    local target, opponent = one(enrolled), nil
    if record.event.kind == 4 then
        opponent = one(enrolled)
        if opponent == target then
            return
        end
    end
    return target
        and service(player):score(
            record,
            target,
            record.event.rules[1].id,
            1,
            "A mano",
            clock(player),
            zone,
            opponent
        )
end

local function edit(_, player)
    local record = race(player)
    if not record then
        return
    end
    local row, what = {}, number(5)
    for _, field in ipairs(Model.editable) do
        row[field] = record.event[field]
    end
    if what == 1 then
        row.title = "Cambiata " .. serial
    elseif what == 2 then
        row.start = row.start + number(200)
    elseif what == 3 then
        row.prizes = { 60, 30 }
    elseif what == 4 then
        row.duration = row.duration + number(5)
    else
        return service(player):endNow(record)
    end
    return service(player):edit(record, row)
end

local function finish(_, player)
    for _ = 1, 3 do
        local record = race(player)
        local event = record and record.event
        if event and not record.seal and clock(player) >= Model.finish(event) then
            local status = service(player):finalize(record, nil, "")
            if status == "competitionInvalidTie" then
                local first = service(player):standings(record)[1]
                status = first and service(player):finalize(record, first.key, "Spareggio")
            end
            return status
        end
    end
end

local function cancel(_, player)
    local record, key = race(player)
    if record and number(2) == 1 then
        return service(player):cancel(record)
    end
    return key and number(3) == 1 and service(player):remove(key)
end

local function award(world, player)
    local own, target = service(player).adjustments, one(world.players).guid
    local _, key = race(player)
    local kind = "C"
    local what = number(5)
    if what == 1 then
        kind, key = "C", own:directKey()
        return own:award(kind, key, target, 0, number(60) - 20, "Aiuto")
    elseif what == 2 then
        local record = tournament(player)
        kind, key = "T", record and addon.TournamentModel.key(record.header)
    end
    if not key then
        return
    end
    if what == 3 then
        return own:enrol(number(2) == 1 and "J" or "Q", kind, key, target, number(2) - 1, "Iscritto")
    end
    return own:award(kind, key, target, number(10) - 4, number(3) == 1 and number(30) - 10 or 0, "Corretto")
end

local function reprice(_, player)
    local record, key = race(player)
    if not record or not record.seal then
        return
    end
    local options = service(player):pointRepriceOptions(key)
    local option = type(options) == "table" and one(options)
    return option and tostring(service(player):repricePoints(key, option.rule, number(9)))
end

local function organize(world, player)
    local record, own = tournament(player)
    local at, what = clock(player), number(10)
    if not record or (what == 1 and #own:list() < 3) then
        return own:create(
            "Torneo " .. serial,
            at - 3600,
            at + 86400 * 3,
            number(2) == 1 and { 300, 200 } or nil
        )
    elseif what <= 5 then
        local source = one(own:sources(record))
        return own:addStage(record, "Tappa", at, source and source.key or nil)
    elseif what == 6 then
        return own:close(record, number(2) == 1)
    end
    local stages = {}
    for id, stage in pairs(record.stages) do
        stages[#stages + 1] = { id = id, stage = stage }
    end
    table.sort(stages, function(a, b)
        return a.id < b.id
    end)
    local stage = one(stages)
    if not stage then
        return
    elseif what == 7 then
        return own:setDouble(record, stage.id, not stage.stage.double)
    elseif what == 8 and number(3) == 1 then
        return own:removeStage(record, stage.id)
    elseif what == 9 then
        return own:confirm(record, stage.id)
    end
    return own:setScores(record, stage.id, { [one(world.players).guid] = number(20) })
end

local function pass(world)
    world.now = world.now + 60 + number(600)
    return "time goes by"
end

local function pause(world, player)
    if number(3) == 1 then
        world:close(player)
        world:setPresence(player, 3)
        return "leaves the game"
    end
    local away = {}
    for _, other in ipairs(world.players) do
        away[#away + 1] = not other.core and other or nil
    end
    local back = one(away)
    if back then
        world:reload(back)
        world:setPresence(back, 1)
        return back.name .. " comes back"
    end
    world:reload(player)
    return "reloads"
end

-- { weight, what happens, who does it }
local actions = {
    { 7, create, organizer },
    { 16, join, member },
    { 2, leave, member },
    { 25, catch, member },
    { 5, battle, member },
    { 6, byHand, organizer },
    { 4, edit, organizer },
    { 8, finish, organizer },
    { 1, cancel, organizer },
    { 5, award, organizer },
    { 1, reprice, organizer },
    { 8, organize, organizer },
    { 4, pass, member },
    { 8, pause, member },
}
for _, action in ipairs(actions) do
    local run, who, what = action[2], action[3], nil
    for name, known in pairs({
        create = create,
        join = join,
        leave = leave,
        catch = catch,
        byHand = byHand,
        edit = edit,
        finish = finish,
        cancel = cancel,
        award = award,
        reprice = reprice,
        organize = organize,
        pass = pass,
        pause = pause,
    }) do
        what = known == run and name or what
    end
    action[2] = function(world)
        local player = who(world)
        if player then
            serial = serial + 1
            world:tell(player.name, what, run(world, player))
        end
    end
end

local function sorted(rows)
    table.sort(rows)
    return table.concat(rows, "\n")
end

-- What a client shows of the races, one line for each fact.
local function shown(player)
    local core, own = player.core, service(player)
    local lines = {}
    local function say(...)
        lines[#lines + 1] = string.format(...)
    end
    for key, record in pairs(own:data() or {}) do
        local event, short = record.event, key:sub(-4)
        if record.cancelled then
            -- What its last edit said no longer matters.
            say("race %s cancelled", short)
        else
            say(
                "race %s %s start %d for %d, %s",
                short,
                event.title,
                event.start,
                event.duration,
                record.seal and "closed" or "open"
            )
        end
        for guid, row in pairs(record.cancelled and {} or record.players) do
            say("race %s has %s in team %d", short, guid, row.team)
        end
        if not record.cancelled and (record.seal or not event.hidden) then
            for _, row in ipairs(own:standings(record)) do
                say("race %s: %s has %d, place %d", short, row.key, row.total, row.rank)
            end
        end
    end
    for key, result in pairs(core.guild.competitionResults or {}) do
        for guid, row in pairs(result.participants) do
            say("outcome %s: %s %s", key:sub(-4), guid, row.won and "won" or "lost")
        end
    end
    for _, record in ipairs(own.tournaments:list()) do
        local key = addon.TournamentModel.key(record.header):sub(-4)
        say("tournament %s %s", key, record.header.closed and "closed" or "open")
        for _, row in ipairs(own.tournaments:standings(record)) do
            say("tournament %s: %s has %s", key, row.guid, tostring(row.total))
        end
    end
    local _, balances = Scaglie.ledger(core.guild)
    for guid, amount in pairs(balances) do
        if amount ~= 0 then
            say("%s holds %d Scaglie", guid, amount)
        end
    end
    for index = 1, player.size do
        local guid = ("Player-100-%08X"):format(index)
        say("%s has %s points", guid, tostring(own:pointTotal(guid)))
    end
    return sorted(lines)
end

-- The lines of one text that the other lacks.
local function difference(own, good)
    local held, rows = {}, {}
    for line in good:gmatch("[^\n]+") do
        held[line] = true
    end
    for line in own:gmatch("[^\n]+") do
        if not held[line] then
            rows[#rows + 1] = "  + " .. line
        end
        held[line] = nil
    end
    for line in pairs(held) do
        rows[#rows + 1] = "  - " .. line
    end
    return sorted(rows)
end

-- More of a fish in the standings than its member caught. Battlegrounds count something else.
local function invented(world, wrong)
    for key, record in pairs(service(world.players[1]):data() or {}) do
        local counted = {}
        for _, entry in pairs(record.event.kind ~= 6 and record.ledger or {}) do
            if entry.source == "N" or entry.source == "D" then
                counted[entry.target] = (counted[entry.target] or 0) + entry.amount
            end
        end
        for guid, amount in pairs(counted) do
            local own = (world.caught[key] or {})[guid] or 0
            if amount > own then
                wrong(("%s caught %d and the race %s counts %d"):format(guid, own, key:sub(-4), amount))
            end
        end
    end
end

-- Nobody is told twice of the same outcome, unless it changed: the organizer closed
-- again a race that somebody had closed without its last results.
local function repeated(player, wrong)
    local told, core = {}, player.core
    for _, row in ipairs(addon.Notifications.list(core.settings, core.character, clock(player))) do
        if row.key == "noticeCompetitionResult" or row.key == "noticeScaglieWon" then
            local id = row.key .. " " .. tostring(row.scope)
            if told[id] and not reopened[row.scope] then
                wrong(player.name .. " is told twice " .. id)
            end
            told[id] = true
        end
    end
end

-- Who organized a race closes it at last: what somebody closed without the last results
-- waits for that (CompetitionOutcome.lua, `closedShort`).
local function settle(world)
    world.now = world.now + 1900
    world:step(60)
    for index = 1, 3 do
        local player = world.players[index]
        for key, record in pairs(service(player):data() or {}) do
            if record.event.owner == player.guid and not record.seal and not record.cancelled then
                local status = service(player):finalize(service(player):get(key), nil, "")
                if status == "competitionInvalidTie" then
                    local first = service(player):standings(record)[1]
                    status = first and service(player):finalize(record, first.key, "Spareggio")
                end
                world:tell(player.name, "closes", key:sub(-4), status)
            end
        end
    end
end

local reopen = addon.Competitions.reopen
function addon.Competitions:reopen(record)
    if reopened then
        reopened[Model.key(record.event)] = true
    end
    return reopen(self, record)
end

test("races and tournaments played at random: every client ends with the same", function()
    Random.play(4, function(wrong)
        serial, reopened = 0, {}
        local world = Random.new()
        world.caught = {}
        for index = 1, 3 + number(5) do
            local player = world:player(names[index], index < 3 and index or 6)
            player.level, player.presence = 60, 1
        end
        world:administrator(world.players[3])
        for _, player in ipairs(world.players) do
            player.size = #world.players
            world:connect(player)
        end
        world:step(8)
        world.lag = number(5)
        world.bosses = os.getenv("BOSSES") ~= nil
        create(world, world.players[1])
        world:step(4)
        for _ = 1, 110 do
            Random.act(actions, world)
            world:step(number(20))
        end
        world:calm()
        for _, player in ipairs(world.players) do
            if not player.core then
                world:reload(player)
                world:setPresence(player, 1)
            end
        end
        world:step(300)
        settle(world)
        world:step(600)
        -- Everybody opens the pages of races and tournaments, which ask for what is missing.
        for _ = 1, 3 do
            for _, player in ipairs(world.players) do
                local own = service(player).tournaments
                service(player):touch()
                own:discover(player.core.platform:time())
                for _, record in ipairs(own:list()) do
                    local header = record.header
                    if not select(2, addon.TournamentModel.stages(record, header.first, header.finish)) then
                        own:request(record, player.core.platform:time())
                    end
                end
            end
            world:step(60)
        end
        local first = shown(world.players[1])
        for index = 2, #world.players do
            local own = shown(world.players[index])
            if own ~= first then
                wrong(
                    ("%s differs from %s\n%s"):format(
                        world.players[index].name,
                        world.players[1].name,
                        difference(own, first)
                    )
                )
            end
            repeated(world.players[index], wrong)
        end
        invented(world, wrong)
    end)
end)
