local addon, World, equal, test = ...
local Reports, Check, List = addon.DataReports, addon.DataCheck, addon.ReportList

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

local function report(text, reason)
    return { page = "dungeonGuide", subject = "dungeon:maraudon", reason = reason or "missing", text = text }
end

local function packets(world, from, kind)
    return world:count(from, function(packet)
        return packet.prefix == Reports.prefix and (not kind or packet.message:sub(1, 1) == kind)
    end)
end

local function inbox(core)
    return core.dataReports:list("hand")
end

test("a report reaches the administrator alone, once, and leaves the member", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local at = world.now
    equal(
        cores[2].dataReports:submit(
            report("Il boss è più a nord.\nDavvero |cffff0000qui|r", "place"),
            { map = 1411, x = 541, y = 684, npc = 0 }
        ),
        "reportSaved"
    )
    world:step(60)
    local rows = inbox(cores[1])
    equal(#rows, 1)
    equal(rows[1].row.author, cores[2].character)
    equal(rows[1].row.text:find("|", 1, true), nil)
    equal(rows[1].row.text:find("\n", 1, true), nil)
    equal(rows[1].row.map, 1411)
    equal(cores[1].dataReports:unread(), 1)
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
    equal(cores[2].dataReports:submit(report("Manca la chiave")), "reportSaved")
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
        return packet.prefix == Reports.prefix and packet.message:sub(1, 2) == "A|"
    end
    cores[2].dataReports:submit(report("Due volte"))
    world:step(40)
    equal(#inbox(cores[1]), 1)
    equal(#cores[2].dataReports:own().rows, 1)
    cores[1].dataReports:remove({ inbox(cores[1])[1].key })
    world.drop = nil
    world:step(120)
    equal(#cores[2].dataReports:own().rows, 0)
    equal(#inbox(cores[1]), 0)
end)

test("the form says what is missing and a full queue keeps what it has", function()
    local world, cores = guild({ "Muzio", "Beta" }, true)
    local reports = cores[2].dataReports
    equal(reports:submit(report("  a ")), "reportShort")
    equal(reports:submit(report(("x"):rep(241))), "reportLong")
    equal(reports:submit(report("Bene", "start")), "reportInvalid")
    equal(reports:submit({ page = "treasury", reason = "other", text = "Bene" }), "reportInvalid")
    for index = 1, Reports.waiting.hand do
        equal(reports:submit(report("Numero " .. index)), "reportSaved")
    end
    equal(reports:submit(report("Uno di troppo")), "reportFull")
    equal(#reports:own().rows, Reports.waiting.hand)
    world:step(1)
    -- The longest text still fits its packets.
    local row = reports:own().rows[1]
    row.text = ("è"):rep(120)
    local frames = Reports.pack(row)
    for _, frame in ipairs(frames) do
        assert(addon.RecordWire.packet(frame))
    end
end)

test("the administrator's own reports and those of its other characters need no message", function()
    local world, cores, players = guild({ "Muzio", "Beta" })
    equal(cores[1].dataReports:submit(report("Mia")), "reportKept")
    equal(#inbox(cores[1]), 1)
    players[1].presence = 3
    cores[2]:rosterChanged()
    world:step(30)
    equal(cores[2].dataReports:submit(report("Dell'altro")), "reportSaved")
    -- The same saved data, opened by the administrator.
    players[1].presence = 1
    local core = world:connect(players[1], cores[2].db)
    world:step(60)
    equal(#inbox(core), 1)
    equal(inbox(core)[1].row.author, cores[2].character)
end)

test("a malformed, forged or excessive report changes nothing for the others", function()
    local world, cores = guild({ "Muzio", "Beta", "Gamma" })
    local admin, at = cores[1].dataReports, cores[1].platform:serverTime()
    local beta, gamma = cores[2].character, cores[3].character
    local function row(changes)
        local result = {
            id = ("%016x"):format(1),
            at = at,
            version = "3.16.0",
            page = "dungeonGuide",
            reason = "missing",
            subject = "dungeon:maraudon",
            map = 0,
            x = 0,
            y = 0,
            npc = 0,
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
        { id = "xyz" },
        { at = at + 121 },
        { at = at - Reports.lifetime - 1 },
        { version = "3 16" },
        { page = "treasury" },
        { reason = "boh" },
        { subject = "dungeon:|cff" },
        { subject = ("dungeon:"):rep(9) },
        { reason = "start", subject = "item:5", map = 1411 },
        { reason = "start", subject = "quest:5" },
        { map = 1000001 },
        { x = 1001 },
        { npc = 100000001 },
        { text = "a" },
        { text = ("x"):rep(241) },
        { text = "a\nbc" },
    }) do
        deliver(changes)
    end
    deliver(nil, beta, "GUILD")
    admin:receive("D|0123456789abcdef|1|9|x", "WHISPER", beta, world.now)
    equal(addon.count(admin:inbox().rows), 0)
    -- A mark of the client is taken out of the text.
    deliver({ text = "|cffff0000Rosso|r" })
    equal(inbox(cores[1])[1].row.text:find("|", 1, true), nil)
    -- Only the administrator's answer takes a report off the member.
    world.drop = function(packet)
        return packet.prefix == Reports.prefix
    end
    cores[2].dataReports:submit(report("Mia"))
    local id = cores[2].dataReports:own().rows[1].id
    cores[2].dataReports:receive("A|" .. id, "WHISPER", gamma, world.now)
    equal(#cores[2].dataReports:own().rows, 1)
    cores[2].dataReports:receive("A|" .. id, "WHISPER", cores[1].character, world.now)
    equal(#cores[2].dataReports:own().rows, 0)
    -- Another member keeps nothing.
    cores[3].dataReports:receive(Reports.pack(row())[1], "WHISPER", beta, world.now)
    equal(cores[3].guild.reportInbox, nil)
    -- One member fills only its own room.
    deliver({ id = ("%016x"):format(2) }, gamma)
    for index = 10, 10 + Reports.member.hand * 2 do
        deliver({ id = ("%016x"):format(index), at = at - 100 + index })
    end
    local mine, others = 0, 0
    for _, entry in ipairs(inbox(cores[1])) do
        mine = mine + (entry.row.author == beta and 1 or 0)
        others = others + (entry.row.author == gamma and 1 or 0)
    end
    equal(mine, Reports.member.hand)
    equal(others, 1)
    -- A full list refuses, without an answer: the member keeps its report.
    local rows, total = admin:inbox().rows, Reports.total.hand
    for index = addon.count(rows) + 1, total do
        rows["other" .. index] = row({ author = "other" .. index })
    end
    admin.queue = {}
    deliver({ id = ("%016x"):format(999) }, "Player-1-00000009")
    equal(addon.count(rows), total)
    equal(#admin.queue, 0)
end)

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
    world:step(60)
    equal(#cores[1].dataReports:list("seen"), 2)
    equal(cores[1].dataReports:unread(), 0)
    local found = List.found(cores[1])
    equal(#found, 1)
    equal(#found[1].keys, 2)
    assert(found[1].line:find("quest:25", 1, true) and found[1].line:find("seen=1440 10.0 20.0", 1, true))
    assert(found[1].line:find("members=2", 1, true))
    -- The next version has the right place: the reports go by themselves.
    local before = { place.x, place.y }
    place.x, place.y = 10, 20
    equal(#List.found(cores[1]), 0)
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
    local before = List.found(core)
    for _, row in ipairs(before) do
        if row.line:find("price", 1, true) then
            core.dataReports:remove(row.keys)
        end
    end
    equal(#List.found(core), #before - 1)
    field:price("P", 2320, 30, { npc = 50, reaction = 4 })
    equal(#List.found(core), #before)
end)

test("the exported text has every row, no names of members and parts of a size to paste", function()
    local world, cores = guild({ "Muzio", "Beta" })
    for index = 1, 30 do
        cores[2].dataReports:submit(report(("Numero %d "):format(index) .. ("x"):rep(200)))
    end
    world:step(400)
    local written = List.written(cores[1])
    equal(#written, 30)
    local size = List.partSize
    List.partSize = 3000
    local parts = List.export(cores[1], written, List.found(cores[1]))
    List.partSize = size
    assert(#parts > 1)
    local text, rows = table.concat(parts, "\n"), 0
    for line in text:gmatch("[^\n]+") do
        rows = rows + (line:sub(1, 2) == "M " and 1 or 0)
    end
    for _, part in ipairs(parts) do
        assert(#part < 3000 + 500)
        assert(part:find("^VIPERIUM DATA 1 ~ "))
    end
    equal(rows, 30)
    equal(text:find("Beta", 1, true), nil)
    equal(text:find("Player-", 1, true), nil)
    equal(text:find("|", 1, true), nil)
end)

test("every subject of a page is short, valid and has a name", function()
    local _, cores = guild({ "Muzio" })
    local core, Subjects = cores[1], addon.DataSubjects
    local group = addon.DungeonCatalogue.lootGroups("maraudon").groups[1]
    for page, view in pairs({
        dungeonGuide = { key = "maraudon", chosen = { kind = "boss", group = group } },
        dungeonLoot = { key = "maraudon", source = group },
        reputations = { selected = addon.ReputationGuide.factions[1].id },
        collection = { selected = addon.SpecialQuestData[1].key },
        rewardAccess = { target = "ubrs" },
        rewardRecipeMaterials = { selectedSkill = 165 },
        rewardExperience = { selectedQuest = { id = 25 } },
    }) do
        local subject = Subjects.of(page, view)
        assert(subject ~= "" and Subjects.valid(subject), page)
        assert(Subjects.label(core, subject) ~= subject, page .. " " .. Subjects.label(core, subject))
    end
    equal(Subjects.of("dungeonGuide", {}), "")
    equal(Subjects.of("rewardRecipeMaterials", { selectedSkill = "combined" }), "")
    equal(Subjects.reportable("treasury"), false)
    for key, entry in pairs(addon.DungeonData.instances) do
        assert(entry and Subjects.valid("dungeon:" .. key), key)
        for _, source in ipairs(addon.DungeonCatalogue.lootGroups(key).groups) do
            local subject = Subjects.of("dungeonLoot", { key = key, source = source })
            assert(Subjects.label(core, subject) ~= subject, subject)
        end
    end
end)
