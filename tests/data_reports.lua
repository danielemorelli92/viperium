local addon, World, equal, test = ...
local Reports, Check, List, Watch = addon.DataReports, addon.DataCheck, addon.ReportList, addon.DataWatch
local Slices = addon.Slices

-- The real pace is slow on purpose and has its own test.
local slow =
    { pace = Reports.pace, settle = Reports.settle, spread = Reports.spread, wanted = Reports.wanted }
Reports.pace, Reports.settle, Reports.spread, Reports.wanted = 1, 0, 0, 12

-- The first player is the addon administrator; `away` leaves it offline.
local function guild(names, away)
    local world, cores, players = World.new(), {}, {}
    for index, name in ipairs(names) do
        players[index] = world:player(name, index == 1 and 1 or 6)
        players[index].presence = index == 1 and away and 3 or 1
    end
    world:administrator(players[1])
    for index, player in ipairs(players) do
        if not (index == 1 and away) then
            cores[index] = world:connect(player)
        end
    end
    world:step(60)
    return world, cores, players
end

-- Puts the player in front of a quest giver.
local function facing(core, quest, name, map, x, y)
    local api = core.platform.api
    local unit, called, maps, id = api.UnitGUID, api.UnitName, api.C_Map, api.GetQuestID
    api.UnitGUID = function(who)
        return who == "npc" and "Creature-0-1-1-1-777-0000000001" or unit(who)
    end
    api.UnitName = function(who)
        return who == "npc" and name or called(who)
    end
    api.C_Map = setmetatable({
        GetBestMapForUnit = function()
            return map
        end,
        GetPlayerMapPosition = function()
            return {
                GetXY = function()
                    return x / 100, y / 100
                end,
            }
        end,
    }, { __index = maps })
    api.GetQuestID = function()
        return quest
    end
    return function()
        api.UnitGUID, api.UnitName, api.C_Map, api.GetQuestID = unit, called, maps, id
    end
end

-- The client of `core` meets the giver of a quest away from its place.
local function meet(core, quest)
    local restore = facing(core, quest or 25, "Mastok Wrilehiss", 1440, 10, 20)
    core.dataReports:quest("start")
    restore()
end

local function packets(world, from, kind)
    return world:count(from, function(packet)
        return packet.prefix == Reports.prefix and (not kind or packet.message:sub(1, 1) == kind)
    end)
end

local function inbox(core)
    return core.dataReports:list()
end

test("a report reaches the administrator alone, once, and leaves the member", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local at = world.now
    meet(cores[2])
    world:step(60)
    local rows = inbox(cores[1])
    equal(#rows, 1)
    equal(rows[1].author, cores[2].character)
    equal(rows[1].text, "Mastok Wrilehiss")
    equal(rows[1].x, 100)
    equal(#cores[2].dataReports:own().rows, 0)
    equal(inbox(cores[3])[1], nil)
    equal(cores[3].guild.reportInbox, nil)
    equal(
        world:count(at, function(packet)
            return packet.prefix == Reports.prefix and packet.channel ~= "WHISPER"
        end),
        0
    )
    -- Nothing else is ever said.
    at = world.now
    world:step(600)
    equal(packets(world, at), 0)
end)

test("a report waits for the administrator, also through a reload", function()
    local world, cores, players = guild({ "Muzio", "Beta" }, true)
    meet(cores[2])
    local at = world.now
    world:step(300)
    equal(packets(world, at), 0)
    cores[2] = world:connect(players[2], cores[2].db)
    players[1].presence = 1
    cores[1] = world:connect(players[1])
    cores[2]:rosterChanged()
    world:step(120)
    equal(#inbox(cores[1]), 1)
    equal(#cores[2].dataReports:own().rows, 0)
end)

test("a lost answer sends the report again and it is kept once, also when taken out", function()
    local world, cores = guild({ "Muzio", "Beta" })
    world.drop = function(packet)
        return packet.prefix == Reports.prefix and packet.message:sub(1, 2) == "K|"
    end
    meet(cores[2])
    world:step(40)
    equal(#inbox(cores[1]), 1)
    equal(#cores[2].dataReports:own().rows, 1)
    cores[1].dataReports:remove({ inbox(cores[1])[1].id })
    world.drop = nil
    world:step(400)
    equal(#cores[2].dataReports:own().rows, 0)
    equal(#inbox(cores[1]), 0)
end)

test("a client that waits long keeps its newest reports, in packets of the right size", function()
    local _, cores = guild({ "Muzio", "Beta" }, true)
    local reports = cores[2].dataReports
    for quest = 1000001, 1000001 + Reports.waiting do
        meet(cores[2], quest)
    end
    local rows = reports:own().rows
    equal(#rows, Reports.waiting)
    equal(rows[#rows].subject, "quest:" .. 1000001 + Reports.waiting)
    rows[1].text = ("è"):rep(30)
    for _, frame in ipairs(Reports.pack(rows[1])) do
        assert(addon.RecordWire.packet(frame))
    end
end)

test("the administrator's own reports and those of its other characters need no message", function()
    local world, cores, players = guild({ "Muzio", "Beta" })
    meet(cores[1])
    equal(#inbox(cores[1]), 1)
    players[1].presence = 3
    cores[2]:rosterChanged()
    world:step(30)
    meet(cores[2])
    -- The same saved data, opened by the administrator.
    players[1].presence = 1
    local core = world:connect(players[1], cores[2].db)
    world:step(60)
    equal(#inbox(core), 1)
    equal(inbox(core)[1].author, core.character)
end)

test("a malformed, forged or excessive report changes nothing for the others", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local admin, at = cores[1].dataReports, cores[1].platform:serverTime()
    local beta, gamma = cores[2].character, cores[3].character
    local function row(changes)
        local result = {
            mark = "00000001",
            at = at,
            version = "3.16.0",
            kind = "start",
            subject = "quest:25",
            map = 1440,
            x = 100,
            y = 200,
            npc = 777,
            amount = 0,
            text = "Testo",
        }
        for key, value in pairs(changes or {}) do
            result[key] = value
        end
        return result
    end
    local function deliver(changes, sender, channel)
        for _, frame in ipairs(Reports.pack(row(changes)) or {}) do
            admin:receive(frame, channel or "WHISPER", sender or beta, world.now)
        end
    end
    for _, changes in ipairs({
        { mark = "xyz" },
        { at = at + 121 },
        { at = at - Reports.lifetime - 1 },
        { version = "3 16" },
        { kind = "boh" },
        { subject = "quest:|cff" },
        { subject = "quest:123456789" },
        { subject = "item:5" },
        { map = 0 },
        { map = 1000001 },
        { x = 1001 },
        { npc = 0 },
        { amount = 1 },
        { kind = "loot", subject = "item:5" },
        { kind = "loot", map = 0, x = 0, y = 0 },
        { kind = "gain", map = 0, x = 0, y = 0, amount = 100001 },
        { npc = 100000001 },
        { text = "" },
        { text = ("x"):rep(61) },
        { text = "a\nbc" },
    }) do
        deliver(changes)
    end
    deliver(nil, beta, "GUILD")
    admin:receive("D|0123456789abcdef|1|9|x", "WHISPER", beta, world.now)
    equal(addon.count(admin:inbox().rows), 0)
    -- A mark of the client is taken out of the text.
    deliver({ text = "|cffff0000Rosso|r" })
    equal(inbox(cores[1])[1].text:find("|", 1, true), nil)
    -- Only the administrator's answer takes a report off the member.
    world.drop = function(packet)
        return packet.prefix == Reports.prefix
    end
    meet(cores[2])
    local id = cores[2].dataReports:own().rows[1].id
    cores[2].dataReports:receive("K|" .. id, "WHISPER", gamma, world.now)
    cores[2].dataReports:receive("K|" .. id .. ",x", "WHISPER", cores[1].character, world.now)
    equal(#cores[2].dataReports:own().rows, 1)
    cores[2].dataReports:receive("K|" .. id, "WHISPER", cores[1].character, world.now)
    equal(#cores[2].dataReports:own().rows, 0)
    -- Another member keeps nothing and answers nothing.
    cores[3].dataReports.queue = {}
    cores[3].dataReports:receive(Reports.pack(row())[1], "WHISPER", beta, world.now)
    cores[3].dataReports:receive("Q|" .. id, "WHISPER", beta, world.now)
    equal(cores[3].guild.reportInbox, nil)
    equal(#cores[3].dataReports.queue, 0)
    -- One member fills only its own room, and what is there stays.
    deliver({ mark = "00000002" }, gamma)
    for index = 10, 10 + Reports.member * 2 do
        deliver({ subject = "quest:" .. 1000000 + index })
    end
    local mine, others = 0, 0
    for _, entry in ipairs(inbox(cores[1])) do
        mine = mine + (entry.author == beta and 1 or 0)
        others = others + (entry.author == gamma and 1 or 0)
    end
    equal(mine, Reports.member)
    equal(others, 1)
    -- A full list refuses, without an answer: the member keeps its report.
    local rows, total = admin:inbox().rows, Reports.total
    for index = addon.count(rows) + 1, total do
        rows["other" .. index] = row({ author = "other" .. index, seen = {} })
    end
    admin.queue = {}
    deliver({ mark = "00000999" }, "Player-1-00000009")
    admin:receive("Q|" .. ("%016x"):format(999), "WHISPER", gamma, world.now)
    equal(addon.count(rows), total)
    equal(#admin.queue, 0)
end)

test("a difference the administrator knows is never sent again, by anybody", function()
    local world, cores, players = guild({ "Muzio", "Beta", "Gamma", "Delta" })
    local function quiet(from)
        equal(packets(world, from, "D"), 0)
    end
    meet(cores[2])
    world:step(60)
    -- The same member again, also after a reload.
    local at = world.now
    meet(cores[2])
    cores[2] = world:connect(players[2], cores[2].db)
    world:step(60)
    meet(cores[2])
    world:step(60)
    equal(packets(world, at), 0)
    -- Another member asks in a few letters and sends nothing.
    meet(cores[3])
    world:step(60)
    quiet(at)
    equal(packets(world, at, "Q"), 1)
    equal(#cores[3].dataReports:own().rows, 0)
    equal(#inbox(cores[1]), 1)
    equal(addon.count(inbox(cores[1])[1].seen), 2)
    -- Also when the administrator has taken it out.
    cores[1].dataReports:remove({ inbox(cores[1])[1].id })
    meet(cores[4])
    world:step(60)
    quiet(at)
    equal(#cores[4].dataReports:own().rows, 0)
    equal(#inbox(cores[1]), 0)
    -- Published again, and still wrong: a new difference, sent once.
    local place = addon.QuestPlaces.start(25)
    local before = { place.x, place.y }
    place.x, place.y = 80, 80
    at = world.now
    meet(cores[2])
    meet(cores[3])
    world:step(60)
    equal(packets(world, at, "D"), #Reports.pack(inbox(cores[1])[1]))
    equal(#inbox(cores[1]), 1)
    -- Corrected: gone, and what waited on a member leaves without a word.
    world.drop = function(packet)
        return packet.prefix == Reports.prefix
    end
    meet(cores[2], 26)
    place.x, place.y = 10, 20
    equal(#inbox(cores[1]), 0)
    place.x, place.y = before[1], before[2]
end)

test("a difference that waited too long is told again by whoever meets it again", function()
    local world, cores, players = guild({ "Muzio", "Beta" }, true)
    local reports = cores[2].dataReports
    meet(cores[2])
    reports:own().rows[1].at = cores[2].platform:serverTime() - Reports.lifetime - 10
    players[1].presence = 1
    local admin = world:connect(players[1])
    cores[2]:rosterChanged()
    world:step(60)
    equal(#reports:own().rows, 0)
    equal(#inbox(admin), 0)
    meet(cores[2])
    world:step(60)
    equal(#inbox(admin), 1)
end)

test("the administrator back after a long absence receives everything from a full guild", function()
    local _, cores = guild({ "Muzio" })
    local core, members = cores[1], {}
    local now, wire, longest = core.platform:time(), {}, 0
    local function client(host, guid)
        host.sendAddon = function(_, message, recipient)
            wire[#wire + 1] = { message, recipient, guid }
            return "sent"
        end
        local reports = Reports.new(host)
        reports:start(now)
        return reports
    end
    local admin = client(core, core.character)
    -- 60 members with 25 differences each: more than the list can hold.
    for index = 1, 60 do
        local guid = ("Player-1-%08X"):format(4096 + index)
        local reports = client({
            guild = {},
            character = guid,
            roster = core.roster,
            platform = core.platform,
            sync = { peers = { [core.character] = true } },
            localAdministrator = function()
                return false
            end,
            ready = function()
                return true
            end,
        }, guid)
        for quest = 1, 25 do
            reports:file({
                kind = "start",
                subject = "quest:" .. 1000000 + index * 100 + quest,
                map = 1440,
                x = 1,
                y = 2,
                npc = 777,
                text = "Mastok Wrilehiss",
            })
        end
        members[guid] = reports
    end
    local function run(seconds)
        for _ = 1, seconds do
            now = now + 1
            admin:tick(now, true)
            longest = math.max(longest, #admin.queue)
            for _, reports in pairs(members) do
                reports:tick(now, true)
            end
            local sent = wire
            wire = {}
            for _, packet in ipairs(sent) do
                local to = packet[2] == core.character and admin or members[packet[2]]
                to:receive(packet[1], "WHISPER", packet[3], now)
            end
        end
        local waiting = 0
        for _, reports in pairs(members) do
            waiting = waiting + #reports:own().rows
        end
        return waiting
    end
    equal(run(900), 500)
    equal(addon.count(admin:inbox().rows), Reports.total)
    -- Taken out, the rest arrives.
    local keys = {}
    for _, row in ipairs(admin:list()) do
        keys[#keys + 1] = row.id
    end
    admin:remove(keys)
    equal(run(3600), 0)
    equal(addon.count(admin:inbox().rows), 500)
    assert(longest <= 60)
end)

test("the differences give way to everything else, and stop in a fight and in an instance", function()
    local world, cores, players = guild({ "Muzio", "Beta" })
    local api = cores[2].platform.api
    local busy, inside = true, false
    api.IsInInstance = function()
        return inside
    end
    -- Another part of the addon always has something to say.
    local profiles = cores[2].profiles
    local tick = profiles.tick
    profiles.tick = function(self, now, allowed)
        if busy then
            return allowed
        end
        return tick(self, now, allowed)
    end
    local at = world.now
    meet(cores[2])
    world:step(60)
    equal(packets(world, at), 0)
    busy, players[2].combat = false, true
    world:step(60)
    equal(packets(world, at), 0)
    players[2].combat, inside = false, true
    world:step(60)
    equal(packets(world, at), 0)
    inside = false
    world:step(60)
    equal(#inbox(cores[1]), 1)
end)

test("the real pace asks once about many things and sends one message every few seconds", function()
    local quick = {}
    for name, value in pairs(slow) do
        quick[name], Reports[name] = Reports[name], value
    end
    local world, cores = guild({ "Muzio", "Beta" })
    world:step(400)
    local at = world.now
    for quest = 1000001, 1000004 do
        meet(cores[2], quest)
    end
    world:step(240)
    for name, value in pairs(quick) do
        Reports[name] = value
    end
    equal(#inbox(cores[1]), 4)
    equal(packets(world, at, "Q"), 1)
    equal(packets(world, at, "D"), 4)
    local last = {}
    for _, packet in ipairs(world.traffic) do
        if packet.at > at and packet.prefix == Reports.prefix then
            assert(not last[packet.from] or packet.at - last[packet.from] >= slow.pace)
            last[packet.from] = packet.at
        end
    end
end)

test("a waiting difference that a new version corrects is not sent", function()
    local world, cores, players = guild({ "Muzio", "Beta" }, true)
    meet(cores[2])
    local place = addon.QuestPlaces.start(25)
    local before = { place.x, place.y, place.map }
    place.x, place.y, place.map = 10, 20, 1440
    local at = world.now
    players[1].presence = 1
    local admin = world:connect(players[1])
    cores[2]:rosterChanged()
    world:step(120)
    place.x, place.y, place.map = unpack(before)
    equal(#cores[2].dataReports:own().rows, 0)
    equal(packets(world, at), 0)
    equal(#inbox(admin), 0)
end)

test("a quest giver found elsewhere is told once, until the data is corrected", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local place = addon.QuestPlaces.start(25)
    for index = 2, 3 do
        local core = cores[index]
        local restore = facing(core, 25, place.npc, place.map, place.x + 1, place.y - 1)
        core.dataReports:quest("start")
        equal(core.dataReports:own(), nil)
        restore()
        restore = facing(core, 25, place.npc, place.map, 10, 20)
        core.dataReports:quest("start")
        core.dataReports:quest("start")
        restore()
        equal(#core.dataReports:own().rows, 1)
    end
    world:step(700)
    equal(#cores[1].dataReports:list(), 1)
    local found = List.rows(cores[1])
    equal(#found, 1)
    assert(found[1].line:find("quest:25", 1, true) and found[1].line:find("seen=1440 10.0 20.0", 1, true))
    assert(found[1].line:find("members=2", 1, true))
    -- The next version has the right place: the reports go by themselves.
    local before = { place.x, place.y }
    place.x, place.y = 10, 20
    equal(#List.rows(cores[1]), 0)
    equal(addon.count(cores[1].dataReports:inbox().rows), 0)
    place.x, place.y = before[1], before[2]
end)

test("a price differs when most members say so, and a discount is no difference", function()
    local function rows(...)
        local result = {}
        for index, price in ipairs({ ... }) do
            result[index] = { price = price, reaction = 4, npc = 0 }
        end
        return result
    end
    equal(Check.price(100, rows(100)), nil)
    equal(Check.price(100, rows(90, 80)), nil)
    equal(Check.price(100, rows(101)), nil)
    equal(Check.price(100, rows(150, 100)), nil)
    local row, members = Check.price(100, rows(150, 150, 170, 100))
    equal(row.price, 150)
    equal(members, 3)
    equal(Check.price(100, rows(60)).price, 60)
end)

test("the list compares prices, fish, creatures, sellers and new places with the data", function()
    local _, cores = guild({ "Muzio", "Beta" })
    local core, field = cores[1], cores[1].fieldData
    local vendor = addon.ReputationGuide.factions[1].vendor
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        vendor = vendor and vendor.map and vendor or faction.vendor
    end
    field:price("P", 2320, 10, { npc = 0, reaction = 4 })
    field:write("F", { 1411, 6303, 52 })
    field:write("F", { 1411, 6291, 29 })
    field:write("N", { 50, vendor.map, vendor.x * 10, vendor.y * 10, vendor.npc })
    equal(#Check.rows(core), 0)
    field:price("P", 2320, 25, { npc = 50, reaction = 4 })
    field:write("N", { 50, vendor.map, (vendor.x + 9) * 10, vendor.y * 10, vendor.npc })
    field:write("F", { 1411, 6303, 60 })
    field:write("F", { 1411, 6291, 240 })
    field:write("N", { 60, 0, 0, 0, "Dire Mottled Boar" })
    field:write("M", { 2318, 1411, 60, 5, 4, 9, 1 })
    field:write("M", { 2447, 1411, 90000000 + 5000, 1, 0, 0, 0 })
    local byKind = {}
    for _, row in ipairs(Check.rows(core)) do
        byKind[row.kind] = (byKind[row.kind] or 0) + 1
    end
    equal(byKind.price, 1)
    equal(byKind.npc, 1)
    equal(byKind.levels, 1)
    equal(byKind.spots, 1)
    -- Two shares moved, and the third fish of the zone was never caught.
    equal(byKind.fish, 3)
    -- Taken off the list, a difference comes back only with other values.
    local before = List.rows(core)
    for _, row in ipairs(before) do
        if row.line:find("price", 1, true) then
            core.dataReports:remove(row.keys)
        end
    end
    equal(#List.rows(core), #before - 1)
    field:price("P", 2320, 30, { npc = 50, reaction = 4 })
    equal(#List.rows(core), #before)
    -- Of a zone only the places not yet taken out come back.
    local spots
    for _, row in ipairs(List.rows(core)) do
        spots = row.line:find("~ spots ~", 1, true) and row or spots
    end
    core.dataReports:remove(spots.keys)
    equal(#List.rows(core), #before - 1)
    field:write("M", { 2447, 1411, 90000000 + 5003, 1, 0, 0, 0 })
    local again
    for _, row in ipairs(List.rows(core)) do
        again = row.line:find("~ spots ~", 1, true) and row or again
    end
    assert(again.line:find("count=1", 1, true))
    -- A merchant read again from the other side of the counter is no news.
    local merchant
    for _, row in ipairs(List.rows(core)) do
        merchant = row.line:find("~ npc ~", 1, true) and row or merchant
    end
    core.dataReports:remove(merchant.keys)
    local left = #List.rows(core)
    field:write("N", { 50, vendor.map, (vendor.x + 10) * 10, vendor.y * 10, vendor.npc })
    equal(#List.rows(core), left)
end)

test("the open list is compared again in the background, and a row taken off costs no comparison", function()
    local world, cores = guild({ "Muzio", "Beta" })
    local core, field, clock = cores[1], cores[1].fieldData, 0
    -- Every breath of a job uses up its frame.
    core.platform.api.debugprofilestop = function()
        clock = clock + Slices.budget
        return clock
    end
    local frame
    core.slices = Slices.new(core.platform, {
        SetScript = function(_, _, run)
            frame = run
        end,
    })
    local drawn, compared, rows = 0, 0, List.rows
    List.rows = function(...)
        local result = rows(...)
        compared = compared + 1
        addon.breathe()
        return result
    end
    local view = setmetatable({
        core = core,
        frame = {
            IsVisible = function()
                return true
            end,
        },
        refresh = function(self)
            drawn = drawn + 1
            self:read()
        end,
    }, addon.ReportListView)
    local function settle()
        while frame do
            frame()
        end
    end
    local function find(text)
        for _, row in ipairs(view.list) do
            if row.line:find(text, 1, true) then
                return row
            end
        end
    end
    for item, price in pairs({ [2320] = 25, [2321] = 900, [2678] = 900 }) do
        field:price("P", item, price, { npc = 50, reaction = 4 })
    end
    field:write("M", { 2447, 1411, 90000000 + 5000, 1, 0, 0, 0 })
    field:write("M", { 2447, 1411, 90000000 + 5003, 1, 0, 0, 0 })

    -- Another tab is open: made ready without a long frame.
    view:prepare()
    view:prepare()
    frame()
    equal(view.list, nil)
    settle()
    equal(compared, 1)
    equal(drawn, 1)
    local size = #view.list
    equal(size, #rows(core))
    assert(size >= 4 and find("item:2320") and find("~ spots ~"))

    view:remove(find("item:2320").keys)
    view:refresh()
    equal(find("item:2320"), nil)
    equal(#view.list, size - 1)
    equal(compared, 1)

    -- What arrives waits some seconds; then the old list stays until the new one is ready.
    field:price("P", 2324, 900, { npc = 50, reaction = 4 })
    view:refresh()
    equal(frame, nil)
    world.now = world.now + 40
    view:refresh()
    while compared < 2 do
        frame()
    end
    equal(#view.list, size - 1)
    -- Taken off when the new one, already made, still has it.
    view:remove(find("item:2321").keys)
    settle()
    equal(find("item:2321"), nil)
    assert(find("item:2324"))
    equal(#view.list, size - 1)

    -- Of a zone only some places were copied out: its row is written again.
    view:remove({ find("~ spots ~").keys[1] })
    view:refresh()
    assert(find("~ spots ~").line:find("count=1", 1, true))
    List.rows = rows
end)

test("the exported text has every row, no names of members and parts of a size to paste", function()
    local world, cores = guild({ "Muzio", "Beta" })
    for quest = 1000001, 1000030 do
        meet(cores[2], quest)
    end
    world:step(400)
    local rows = List.rows(cores[1])
    equal(#rows, 30)
    local size = List.partSize
    List.partSize = 1000
    local parts = List.export(cores[1], rows)
    List.partSize = size
    assert(#parts > 1)
    local text, lines = table.concat(parts, "\n"), 0
    for line in text:gmatch("[^\n]+") do
        lines = lines + (line:sub(1, 2) == "S " and 1 or 0)
    end
    for _, part in ipairs(parts) do
        assert(#part < 1000 + 500)
        assert(part:find("^VIPERIUM DATA 2 ~ "))
    end
    equal(lines, 30)
    equal(text:find("Beta", 1, true), nil)
    equal(text:find("Player-", 1, true), nil)
    equal(text:find("|", 1, true), nil)
end)

-- A boss with loot, another one of the same dungeon and an item of each.
local function twoBosses()
    for _, dungeon in ipairs(addon.DungeonCatalogue.journal()) do
        local found = {}
        for _, group in ipairs(addon.DungeonCatalogue.lootGroups(dungeon.key).groups) do
            if group.kind == "boss" then
                for _, item in ipairs(group.items) do
                    if
                        #Watch.droppedBy(item) == 1
                        and #addon.DungeonCatalogue.sources(dungeon.key, item) == 1
                    then
                        found[#found + 1] = { creature = group.id, item = item, name = group.name }
                        break
                    end
                end
            end
            if #found == 2 then
                return found[1], found[2]
            end
        end
    end
end

-- The loot window of a body with these items.
local function window(core, creature, items)
    local api = core.platform.api
    api.IsInInstance = function()
        return true
    end
    api.GetNumLootItems = function()
        return #items
    end
    api.GetLootSourceInfo = function()
        return "Creature-0-1-1-1-" .. creature .. "-0000000001", 1
    end
    api.GetLootSlotLink = function(slot)
        return "|cff0070dd|Hitem:" .. items[slot] .. "::::::::60:::::|h[Oggetto]|h|r"
    end
    Watch.window(core.dataReports, false)
    api.IsInInstance = nil
end

test("the loot of a boss that the data gives to another, or to none, reaches the administrator", function()
    local world, cores = guild({ "Muzio", "Beta" })
    local first, second = twoBosses()
    local core = cores[2]
    window(core, first.creature, { first.item })
    -- An item nobody has in the data counts only when it is a boss's.
    core.platform.api.C_Item = setmetatable({
        GetItemInfo = function(item)
            local rare = item == 9000001
            return "Oggetto", nil, rare and 3 or 2, 60, 55, "", "", 1, "", 1, 1, 4, 1, rare and 1 or 2
        end,
    }, { __index = core.platform.api.C_Item })
    window(core, first.creature, { 9000002 })
    -- Not a boss.
    window(core, 99999999, { second.item })
    equal(core.dataReports:own(), nil)
    window(core, first.creature, { second.item, 9000001 })
    window(core, first.creature, { second.item })
    equal(#core.dataReports:own().rows, 2)
    world:step(60)
    local rows = List.rows(cores[1])
    equal(#rows, 2)
    local text = rows[1].line .. rows[2].line
    assert(
        text:find(
            "item:"
                .. second.item
                .. " ~ why=another ~ published="
                .. second.creature
                .. " "
                .. second.name
                .. " ~ seen="
                .. first.creature,
            1,
            true
        )
    )
    assert(text:find("item:9000001 ~ why=unlisted ~ published=none", 1, true))
end)

-- Opens the window of a merchant that stands in Thunder Bluff; false is an item
-- that the client does not know yet.
local function shop(core, creature, name, items)
    local api = core.platform.api
    api.UnitGUID = function(unit)
        return unit == "npc" and "Creature-0-1-1-1-" .. creature .. "-0000000001" or core.character
    end
    api.UnitName = function()
        return name
    end
    api.GetMerchantNumItems = function()
        return #items
    end
    api.GetMerchantItemID = function(index)
        return items[index] or nil
    end
    core.prices:merchant()
end

test("a merchant seen without a supply is no longer advised for it, and the administrator knows", function()
    local world, cores = guild({ "Muzio", "Beta" })
    local core, model = cores[2], addon.RewardRecipeMaterials
    local guid, called = core.platform.api.UnitGUID, core.platform.api.UnitName
    core.platform.api.C_Map = {
        GetBestMapForUnit = function()
            return 1456
        end,
    }
    core.platform.api.UnitFactionGroup = function()
        return "Horde"
    end
    local function seller(item)
        return model.guidamiMerchantSource(core, item).name
    end
    -- On Forever the merchants of trade goods have no Rune Thread.
    equal(seller(14341), "Mahu")
    equal(seller(8343), "Shadi Mistrunner")
    -- Not read whole, or none of the supplies: it proves nothing.
    shop(core, 8363, "Shadi Mistrunner", { 2320, false })
    shop(core, 8363, "Shadi Mistrunner", { 999999 })
    equal(seller(8343), "Shadi Mistrunner")
    local stock = {}
    for _, item in ipairs(model.merchantStock(8363)) do
        stock[#stock + 1] = item ~= 8343 and item or nil
    end
    local revision = core.prices.revision
    shop(core, 8363, "Shadi Mistrunner", stock)
    assert(core.prices.revision > revision)
    equal(seller(8343), "Mahu")
    equal(seller(2320), "Shadi Mistrunner")
    core.platform.api.UnitGUID, core.platform.api.UnitName = guid, called
    equal(#core.dataReports:own().rows, 1)
    world:step(400)
    local rows = List.rows(cores[1])
    equal(#rows, 1)
    assert(rows[1].detail:find("lo vende Shadi Mistrunner", 1, true), rows[1].detail)
    assert(
        rows[1].line:find("stock ~ item:8343 ~ why=value ~ published=sold ~ seen=missing ~ npc=8363", 1, true)
    )
    -- It has it again.
    stock[#stock + 1] = 8343
    shop(core, 8363, "Shadi Mistrunner", stock)
    equal(seller(8343), "Shadi Mistrunner")
    equal(next(core.prices:absentSupplies()), nil)
end)

test("the loot history names the fight, whose creatures the addon knows", function()
    local _, cores = guild({ "Muzio", "Beta" })
    local core, api = cores[2], cores[2].platform.api
    for _, creatures in pairs(addon.EncounterData) do
        for _, creature in ipairs(creatures) do
            assert(Watch.boss(creature), creature)
        end
    end
    -- Herod, then an item of Arcanist Doan.
    local herod, doan = next(Watch.boss(3975).items), nil
    for item in pairs(Watch.boss(6487).items) do
        doan = Watch.drops({ 3975 }, item) == false and item or doan
    end
    Watch.encounter(core.dataReports, 448, herod)
    Watch.encounter(core.dataReports, 9999, doan)
    equal(core.dataReports:own(), nil)
    api.C_LootHistory = {
        GetSortedInfoForDrop = function()
            return { itemHyperlink = "|cff0070dd|Hitem:" .. doan .. "::::::::60:::::|h[Oggetto]|h|r" }
        end,
    }
    Watch.rolled(core.dataReports, 448, 1)
    Watch.encounter(core.dataReports, 448, doan)
    local rows = core.dataReports:own().rows
    equal(#rows, 1)
    equal(rows[1].subject, "item:" .. doan)
    equal(rows[1].npc, 3975)
end)

test("the reputation of a quest is compared with the points it gave", function()
    local world, cores = guild({ "Muzio", "Beta" })
    local core, api = cores[2], cores[2].platform.api
    local quest, faction, gain, level
    for id, journey in pairs(addon.ReputationJourney.all) do
        for _, row in ipairs(journey.quests or {}) do
            if
                row.id
                and row.gain
                and (not quest or row.id < quest)
                and addon.count(Watch.gains(row.id)) == 1
            then
                quest, faction, gain, level = row.id, id, row.gain, row.level or 1
            end
        end
    end
    local standing, mine = 100, level
    api.GetQuestID = function()
        return quest
    end
    api.UnitLevel = function()
        return mine
    end
    api.C_Reputation = {
        GetFactionDataByID = function(id)
            return {
                factionID = id,
                name = "Fazione",
                reaction = 5,
                currentReactionThreshold = 0,
                nextReactionThreshold = 90000,
                currentStanding = standing,
            }
        end,
    }
    local function hand(points, also)
        Watch.finishing(core.dataReports)
        Watch.finished(core.dataReports, quest)
        if also then
            Watch.finished(core.dataReports, also)
        end
        standing = standing + points
        world:step(5)
        local own = core.dataReports:own()
        return own and #own.rows or 0
    end
    world.drop = function(packet)
        return packet.prefix == Reports.prefix
    end
    equal(hand(gain), 0)
    equal(hand(math.floor(gain * 1.1)), 0)
    -- Two quests at once, and a quest too easy for the character.
    equal(hand(gain * 3, quest + 1), 0)
    mine = level + 20
    equal(hand(math.floor(gain / 2)), 0)
    mine = level
    equal(hand(gain * 3), 1)
    equal(hand(gain * 3), 1)
    world.drop = nil
    world:step(700)
    local rows = List.rows(cores[1])
    equal(#rows, 1)
    assert(
        rows[1].line:find("published=" .. gain .. " ~ seen=" .. gain * 3 .. " ~ faction=" .. faction, 1, true)
    )
end)

test("a merchant the data does not name for a recipe is a difference", function()
    local _, cores = guild({ "Muzio" })
    local core, field = cores[1], cores[1].fieldData
    -- Sold by two merchants in the data.
    local sellers = addon.RecipeSources.sellers(3682)
    equal(#sellers.names, 2)
    field:write("N", { 1148, 1434, 0, 0, sellers.names[1] })
    field:write("N", { 60, 1411, 100, 200, "Altro mercante" })
    field:price("R", 3682, 400, { npc = 1148, reaction = 4 })
    local function count()
        local found = 0
        for _, row in ipairs(Check.rows(core)) do
            found = found + (row.kind == "seller" and 1 or 0)
        end
        return found
    end
    equal(count(), 0)
    field:price("R", 3734, 400, { npc = 60, reaction = 4 })
    equal(count(), 1)
    assert(#List.rows(core) >= 1)
end)

-- The fifteen rows Muzio exported on 2026-12-28: what was wrong was corrected in
-- the data, what was not is no longer told.
test("a quest given by several people agrees with each of them", function()
    local _, cores = guild({ "Muzio", "Beta" })
    local core = cores[2]
    for _, row in ipairs({
        { 7492, "Harbinger Balthazad", 1458, 63.9, 44.1 },
        { 7492, "Warcaller Gorlach", 1454, 37.7, 75.2 },
        { 97022, "Garen Largo", 1458, 47.5, 15.1 },
        { 97022, "Alodan the Hopeful", 1456, 25.4, 14.7 },
    }) do
        local restore = facing(core, unpack(row))
        core.dataReports:quest("start")
        restore()
        equal(core.dataReports:own(), nil)
    end
    -- The way leads to the one in the zone where the player is.
    local restore = facing(core, 7492, "Nessuno", 1458, 60, 60)
    equal(addon.Navigation.questPlace(core.platform, 7492).npc, "Harbinger Balthazad")
    restore()
    restore = facing(core, 7492, "Nessuno", 1411, 60, 60)
    equal(addon.Navigation.questPlace(core.platform, 7492).npc, "Warcaller Gorlach")
    restore()
    -- Somebody else is a difference, with everybody the data has.
    restore = facing(cores[1], 7492, "Un altro", 1458, 10, 10)
    cores[1].dataReports:quest("start")
    restore()
    local line = List.rows(cores[1])[1].line
    assert(line:find("why=another", 1, true), line)
    assert(line:find("1458 63.9 44.1 Harbinger Balthazad", 1, true), line)
    assert(line:find("1454 37.7 75.2 Warcaller Gorlach", 1, true), line)
end)

test("who walks may be met along the way, but not beyond it", function()
    local _, cores = guild({ "Muzio" })
    local platform = cores[1].platform
    local met = { map = 1456, x = 414, y = 547, npc = 10881 }
    equal(Reports.matches(platform, 1000, "start", met), true)
    met.npc = 777
    equal(Reports.matches(platform, 1000, "start", met), false)
    met.npc, met.x = 10881, 900
    equal(Reports.matches(platform, 1000, "start", met), false)
end)

-- The corners of Kalimdor and Desolace in yards: north, west, height, width.
local corners = {
    [1414] = { 12799.9, 17066.6, 24533.2, 36799.8 },
    [1443] = { 452.08, 4233.33, 2997.9, 4495.8 },
}

test("in a cave where the client names the continent the place is still found", function()
    local _, cores = guild({ "Muzio" })
    local core = cores[1]
    local restore = facing(core, 7044, "Cavindra", 1414, 38.8, 58.1)
    local api, maps = core.platform.api, core.platform.api.C_Map
    local vector = api.CreateVector2D
    api.CreateVector2D = function(x, y)
        return { x = x, y = y }
    end
    local zone
    api.C_Map = setmetatable({
        GetWorldPosFromMapPos = function(map, point)
            local corner = corners[map]
            return 1,
                {
                    GetXY = function()
                        return corner[1] - point.y * corner[3], corner[2] - point.x * corner[4]
                    end,
                }
        end,
        GetMapInfo = function(map)
            return { mapID = map, mapType = map == 1414 and 2 or 3, name = "Zona" }
        end,
        GetMapInfoAtPosition = function()
            return zone and { mapID = zone, mapType = 3 }
        end,
    }, { __index = maps })
    core.dataReports:quest("start")
    equal(#inbox(core), 0)
    -- Also a report already kept, and the zone when the client tells it.
    equal(Reports.matches(core.platform, 7044, "start", { map = 1414, x = 388, y = 581, npc = 13697 }), true)
    zone = 1443
    local map, x, y = addon.FieldData.whereabouts(core.platform)
    equal(map, 1443)
    assert(math.abs(x - 0.319) < 0.01 and math.abs(y - 0.638) < 0.01, x .. " " .. y)
    api.CreateVector2D = vector
    restore()
end)

test("loot shared in a fight, or by bosses everywhere, is no difference", function()
    -- Ogom falls with Jammal'an; the plans fall from most bosses of the level.
    equal(Watch.drops({ 5710 }, 10804), true)
    equal(Watch.drops({ 5710 }, 10805), true)
    equal(Watch.drops({ 13601 }, 251405), true)
    equal(Watch.drops({ 13596 }, 251405), true)
    equal(Watch.drops({ 5709 }, 10804), false)
end)

test("a merchant the pages do not name is still known", function()
    for item, creature in pairs({
        [21099] = 4553,
        [21219] = 4553,
        [253665] = 6567,
        [253668] = 6567,
        [6330] = 4553,
    }) do
        equal(addon.RecipeSources.sellers(item).ids[creature], true)
    end
end)

test("a gathering place the lists have by now is no longer told, a new one says from whom", function()
    local _, cores = guild({ "Muzio" })
    local core, field = cores[1], cores[1].fieldData
    local function spot(item, map, x, y, level, skinned)
        local cell = math.floor(x * 1.28) * 128 + math.floor(y * 1.28)
        field:write("M", { item, map, 90000000 + cell, 1, level, level, skinned })
    end
    local function rows()
        local found = {}
        for _, row in ipairs(List.rows(core)) do
            found[#found + 1] = row.line:find(" spots ", 1, true) and row or nil
        end
        return found
    end
    spot(4304, 1425, 78.5, 61.3, 50, 1)
    spot(2776, 1444, 69.1, 55.9, 0, 0)
    spot(4304, 1449, 71.5, 40.2, 50, 1)
    equal(#rows(), 0)
    field:write("N", { 999, 0, 0, 0, "Bestia" })
    field:write("M", { 4304, 1449, 999, 2, 50, 51, 1 })
    spot(4304, 1449, 1, 1, 50, 1)
    equal(#rows(), 1)
    local line = rows()[1].line
    assert(line:find("skinned level 50 from 999 Bestia", 1, true), line)
end)

for name, value in pairs(slow) do
    Reports[name] = value
end
