-- The calendar, the group searches and the announcements played at random on several
-- clients: who makes, changes, cancels and deletes, who answers and is chosen, while anyone
-- leaves the game and comes back. In the end every client shows the same.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, Random, equal)
local groups = assert(loadfile("tests/groups_world.lua"))(addon, equal)
local Event = addon.CalendarEvent
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local serial

local function online(world)
    local rows = {}
    for _, player in ipairs(world.players) do
        rows[#rows + 1] = player.core and player or nil
    end
    return one(rows)
end

-- An event this client has, sorted so that the seed alone decides.
local function anyEvent(core)
    local keys = {}
    for key in pairs(core.calendar:data() or {}) do
        keys[#keys + 1] = core.calendar:get(key) and key or nil
    end
    table.sort(keys)
    local key = one(keys)
    return key and core.calendar:get(key), key
end

local function create(_, player)
    local core = player.core
    local start = core.platform:serverTime() + 1200 + number(8000)
    local quotas = number(2) == 1
    local input = calendar.draft(core, {
        kind = one({ "dungeon", "dungeon", "social", "raid" }),
        title = "Evento " .. serial,
        start = start,
        cutoff = start - number(2) * 300,
        duration = 20 + number(60),
        capacity = quotas and 3 or number(4) + 1,
        tanks = quotas and 1 or 0,
        healers = quotas and 1 or 0,
        damage = quotas and 1 or 0,
    })
    if input.kind == "raid" then
        input.capacity, input.tanks, input.healers, input.damage = one(Event.raidSizes), 0, 0, 0
    end
    local series = number(5) == 1
    return core.calendar:save(input, nil, series and 3 or 1, nil, series and "daily" or nil)
end

local function respond(_, player)
    local record = anyEvent(player.core)
    return record
        and player.core.calendar:respond(record, one({ "C", "C", "C", "U", "R", "N" }), one(Event.roles))
end

local function decide(_, player)
    local record = anyEvent(player.core)
    local guids = {}
    for guid in pairs(record and record.responses or {}) do
        guids[#guids + 1] = guid
    end
    table.sort(guids)
    return guids[1] and player.core.calendar:decide(record, one(guids), one({ "P", "W", "A" }))
end

local function change(_, player)
    local core = player.core
    local record = anyEvent(core)
    if not record then
        return
    end
    local service, what = core.calendar, number(12)
    if what == 1 then
        return service:cancel(record)
    elseif what == 2 then
        return service:remove(record, number(2) == 1)
    elseif what == 3 then
        return service:endNow(record)
    elseif what == 4 then
        return service:cancelFollowing(record)
    end
    local event = record.current
    local input = calendar.draft(core)
    for field in pairs(input) do
        input[field] = event[field]
    end
    input.assistant = event.assistant
    if what < 8 then
        input.title = "Cambiato " .. serial
    elseif what < 10 then
        input.start, input.cutoff = event.start + 600, event.cutoff + 600
    elseif event.kind ~= "raid" then
        input.capacity = math.max(2, event.tanks + event.healers + event.damage, number(5))
    end
    return service:save(input, record, 1)
end

local function search(_, player)
    local service = player.core.groups
    local own = service:own(player.core.platform:serverTime())
    if #own > 0 and number(2) == 1 then
        return service:withdraw(one(own).key)
    elseif number(2) == 1 then
        return service:publish({ kind = "questing" })
    end
    return service:publish({ kind = "dungeon", activity = 81, xp = true, roles = number(7) })
end

-- "Mi interessa" on a search of somebody else, with other roles each time.
local function answer(_, player)
    local service, found = player.core.groups, {}
    for _, entry in ipairs(service:list(nil, player.core.platform:serverTime())) do
        if entry.row.owner ~= player.guid then
            found[#found + 1] = entry.key
        end
    end
    local key = one(found)
    if not key then
        return "nothing to answer"
    end
    return key, service:setInterest(key, not service:wants(key, player.guid), number(7))
end

-- People from outside the guild enter or leave the party of a search.
local function strangers(_, player)
    local service = player.core.groups
    -- Their party is not played: what the client would count there is not told.
    player.core.outside.announce = function() end
    for _, entry in ipairs(service:own(player.core.platform:serverTime())) do
        local key, row = entry.key, entry.row
        if row.kind == "dungeon" then
            local known, seats = service:outsiders()[key], { T = 0, H = number(2) - 1, D = number(3) - 1 }
            local revision = known and known.revision + 1 or 1
            local packet = addon.SignalWire.outsiders(row.owner, row.id, revision, seats)
            if service.transport:enqueue({ packet }, nil, "X/" .. key) then
                service:acceptOutsiders(key, revision, seats, row.owner)
            end
            return key, seats.H, seats.D
        end
    end
    return "no search for a dungeon"
end

local function announce(_, player)
    local core = player.core
    local service, rows = core.announcements, core.announcements:list(core.platform:serverTime())
    local row, what = one(rows), number(4)
    if not row or what == 1 then
        return service:save("Annuncio " .. serial, number(20))
    elseif what == 2 then
        return service:save("", nil, row, true)
    end
    return service:save("Annuncio cambiato " .. serial, nil, row)
end

local function pass(world)
    world.now = world.now + number(4) * 900
end

local function pause(world, player)
    if number(2) == 1 then
        world:close(player)
        world:setPresence(player, 3)
        return "leaves the game"
    end
    for _, other in ipairs(world.players) do
        if not other.core then
            world:back(other)
            return other.name, "comes back"
        end
    end
end

local plan = {
    { 10, "create", create },
    { 26, "respond", respond },
    { 14, "decide", decide },
    { 15, "change", change },
    { 10, "search", search },
    { 14, "answer", answer },
    { 8, "strangers", strangers },
    { 5, "announce", announce },
    { 4, "pass", pass },
    { 16, "pause", pause },
}
for _, action in ipairs(plan) do
    local name, run = action[2], action[3]
    action[2] = function(world)
        local player = online(world)
        if player then
            serial = serial + 1
            world:tell(player.name, name, run(world, player))
        end
    end
end

-- What a client shows, one line for each fact.
local function shown(core)
    local lines, at = {}, core.platform:serverTime()
    local function say(...)
        lines[#lines + 1] = string.format(...)
    end
    for key, record in pairs(core.calendar:data() or {}) do
        local event, short = record.current, key:sub(-8)
        if Event.live(event, at) then
            say("event %s %s at %d for %d", short, event.title, event.start, event.duration)
            local rows, seated = core.calendar:lineup(record)
            say("event %s has %d seats taken", short, seated)
            for _, row in ipairs(rows) do
                say("event %s: %s is %s as %s", short, row.guid, row.status, tostring(row.role))
            end
        end
    end
    for _, entry in ipairs(core.groups:list(nil, at)) do
        say("search %s", entry.key)
        for guid, interest in pairs(core.groups:interests()[entry.key] or {}) do
            if interest.active then
                say("search %s: %s offers %d", entry.key, guid, interest.roles or 0)
            end
        end
        local seats = core.groups:outsiders()[entry.key]
        if seats and seats.H + seats.D > 0 then
            say("search %s has %d and %d from outside", entry.key, seats.H, seats.D)
        end
    end
    for _, row in ipairs(core.announcements:list(at)) do
        say("announcement %s %s", row.id:sub(-4), row.text)
    end
    table.sort(lines)
    return lines
end

local function difference(own, good)
    local held, rows = {}, {}
    for _, line in ipairs(good) do
        held[line] = true
    end
    for _, line in ipairs(own) do
        if not held[line] then
            rows[#rows + 1] = "  + " .. line
        end
        held[line] = nil
    end
    for line in pairs(held) do
        rows[#rows + 1] = "  - " .. line
    end
    table.sort(rows)
    return table.concat(rows, "\n")
end

-- More members seated than the event takes, all or, while its seats are kept, in a role.
local function crowded(core, wrong)
    local at = core.platform:serverTime()
    for key, record in pairs(core.calendar:data() or {}) do
        local event, seats = record.current, core.calendar:seating(record)
        local quota = { T = event.tanks, H = event.healers, D = event.damage }
        if event.capacity > 0 and seats.seated > event.capacity then
            wrong(("%s seats %d of %d"):format(key, seats.seated, event.capacity))
        end
        for role, count in pairs(seats.counts) do
            if
                Event.reserving(event, at)
                and Event.reserved(event) == event.capacity
                and count > quota[role]
            then
                wrong(("%s seats %d %s of %d"):format(key, count, role, quota[role]))
            end
        end
    end
end

local function back(world, player)
    local level, zone, quests = player.level, player.zone, player.quests
    world:reload(player)
    player.level, player.zone, player.quests = level, zone, quests
    world:setPresence(player, 1)
    player.core.outside.announce = function() end
end

test("events, searches and announcements played at random: every client ends with the same", function()
    Random.play(4, function(wrong)
        serial = 0
        local world = Random.new()
        world.back = back
        -- The game as the groups read it, at each login.
        function world:api(player)
            if not player.game then
                return Random.api(self, player)
            end
            local own = Random.api(self, player)
            for field, value in pairs(player.game) do
                own[field] = value
            end
            return own
        end
        for index = 1, 3 + number(5) do
            local core, player =
                groups.player(world, names[index], index < 3 and index or 3 + number(3), 20, 10, { 7 })
            player.classID = 1
            local api = core.platform.api
            player.game = {
                UnitLevel = api.UnitLevel,
                C_Map = api.C_Map,
                C_QuestLog = api.C_QuestLog,
                C_LFGList = api.C_LFGList,
            }
        end
        world:step(8)
        world.lag = number(5)
        world.bosses = os.getenv("BOSSES") ~= nil
        for _ = 1, 100 do
            Random.act(plan, world)
            world:step(number(25))
        end
        world:calm()
        for _, player in ipairs(world.players) do
            if not player.core then
                world:back(player)
            end
        end
        world:step(400)
        -- Everybody opens the pages, which ask for what is missing.
        for _ = 1, 2 do
            for _, player in ipairs(world.players) do
                for _, name in ipairs({ "calendar", "groups", "announcements" }) do
                    player.core[name]:touch()
                end
            end
            world:step(90)
        end
        local good = shown(world.players[1].core)
        for index, player in ipairs(world.players) do
            local rows = difference(shown(player.core), good)
            if index > 1 and rows ~= "" then
                wrong(("%s differs from %s\n%s"):format(player.name, world.players[1].name, rows))
            end
            crowded(player.core, wrong)
        end
    end)
end)
