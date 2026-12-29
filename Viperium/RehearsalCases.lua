local _, addon = ...
local L, Rehearsal = addon.L, addon.Rehearsal
local texts = L.rehearsalTexts
local Signal, Race = addon.SignalModel, addon.CompetitionModel

-- The rehearsals. `stage` is the sandbox (Rehearsal.lua): stage.core has the
-- real services on an invented guild, stage.guests its members, stage.ui the
-- notices; stage:after(seconds, action) moves the story on.

local function identifier(index)
    return ("%016x"):format(index)
end

local function clock(stage)
    return stage.core.platform:serverTime()
end

local function me(stage)
    return stage.core.character
end

-- Records --------------------------------------------------------------------

-- A signal as it arrives from its owner.
local function signal(stage, index, fields)
    local at = clock(stage)
    local owner = fields.owner or stage.guests[index]
    local row = {
        owner = owner,
        level = stage.core.roster.members[owner].level,
        id = identifier(index),
        revision = 1,
        created = at,
        changed = at,
        start = 0,
        closed = false,
        activity = 0,
        activityName = "",
        zone = 0,
        minimum = 0,
        low = 0,
        high = 0,
        quests = {},
        questNames = {},
        roles = 0,
        xp = false,
        loot = false,
    }
    for key, value in pairs(fields) do
        row[key] = value
    end
    stage.core.groups:acceptSnapshot(row, owner, at)
    return Signal.key(row)
end

-- The dungeons for the player's level; an invented one when the client lists
-- none.
local function dungeons(stage)
    local level = stage.core.groups:level() or 60
    local rows = addon.SignalReader.dungeons(stage.core.platform, level) or {}
    if #rows == 0 then
        rows[1] = { id = 1, name = texts.dungeon, minimum = level, low = level, high = level }
    end
    return rows
end

local function dungeonSignal(stage, index, dungeon, fields)
    fields = fields or {}
    fields.kind, fields.activity, fields.activityName = "dungeon", dungeon.id, dungeon.name
    fields.minimum, fields.low, fields.high = dungeon.minimum, dungeon.low, dungeon.high
    fields.roles, fields.loot = fields.roles or 1, true
    return signal(stage, index, fields)
end

local function battlegroundSignal(stage, index)
    local owner = stage.guests[index]
    local member = stage.core.roster.members[owner]
    member.level = math.max(10, stage.core.groups:level() or 60)
    local low, high = Signal.bracket(Signal.pvp.warsong, member.level)
    return signal(stage, index, {
        kind = "pvp",
        activity = Signal.pvp.warsong,
        minimum = low,
        low = low,
        high = high,
    })
end

local function calendarEvent(stage, index, start, fields)
    local at = clock(stage)
    local owner = stage.guests[1]
    local event = {
        owner = owner,
        actor = owner,
        id = identifier(index),
        kind = "social",
        title = texts.event,
        description = "",
        location = texts.place,
        revision = 1,
        created = at - 7200,
        changed = at - 7200,
        start = start,
        duration = 60,
        cutoff = start,
        minimum = 0,
        maximum = 0,
        capacity = 10,
        tanks = 0,
        healers = 0,
        damage = 0,
        cancelled = false,
    }
    for key, value in pairs(fields or {}) do
        event[key] = value
    end
    local record = { origin = event, current = event, responses = {}, decisions = {} }
    record.responses[me(stage)] = { status = "C", role = "D", at = at - 3600, revision = 1 }
    stage.core.calendar:data(true)[addon.CalendarEvent.key(event.owner, event.id)] = record
    return record
end

local function race(stage, index, fields)
    local at = clock(stage)
    local event = {
        owner = stage.guests[1],
        id = identifier(index),
        kind = Race.battleground,
        title = texts.race,
        description = "",
        prize = "",
        created = at - 7200,
        start = at + 3,
        duration = 60,
        zone = Race.anyBattleground,
        teams = 0,
        minimum = 0,
        maximum = 0,
        hidden = false,
        prizes = { 100, 50, 25 },
        rules = { { id = 1, points = 1 }, { id = 2, points = 100 } },
    }
    for key, value in pairs(fields or {}) do
        event[key] = value
    end
    local record =
        { event = event, players = {}, ledger = {}, duels = {}, index = {}, head = 0, pending = {} }
    stage.core.competitions:data(true)[Race.key(event)] = record
    return record, Race.key(event)
end

local function enrol(record, guid)
    record.players[guid] = { at = record.event.created + 60, team = 0, revision = 1 }
end

-- A result as the organizer writes it: the service reads all its fields.
local function points(stage, record, guid, amount, match, rule)
    local sequence = record.head + 1
    local id = identifier(sequence)
    local at = math.max(record.event.start, math.min(clock(stage), Race.finish(record.event) - 1))
    record.ledger[sequence] = {
        id = id,
        sequence = sequence,
        target = guid,
        actor = guid,
        zone = record.event.zone,
        delta = amount,
        amount = amount,
        rule = rule or 1,
        match = match,
        source = "N",
        observed = at,
        at = at,
        reason = "",
    }
    record.index[id], record.head = sequence, sequence
end

local function announce(stage, index, text, age)
    local at, owner = clock(stage), stage.guests[1]
    stage.core.announcements:acceptSnapshot({
        owner = owner,
        id = identifier(index),
        revision = 1,
        changed = at - (age or 0),
        expires = at + 86400,
        state = "A",
        text = text,
    }, owner, at)
end

local function guestName(stage, index)
    return stage.core.roster.members[stage.guests[index]].target
end

local function add(group, id, run, members)
    Rehearsal.add({ id = id, group = group, run = run, members = members })
end

-- Notices --------------------------------------------------------------------

local function noNeeds()
    return { quests = {}, pickup = {}, items = {}, recipes = {} }
end

add("notices", "dungeon", function(stage)
    stage.needs = noNeeds()
    dungeonSignal(stage, 1, dungeons(stage)[1])
end)

add("notices", "dungeonNeeded", function(stage)
    local rows, at = dungeons(stage), clock(stage)
    local needs = stage.core.groups.needs
    local chosen
    for _, dungeon in ipairs(rows) do
        chosen = chosen or needs:dungeon(dungeon, at).strong and dungeon
    end
    stage.message = chosen and L.rehearsalRealNeeds or L.rehearsalSampleNeeds
    if not chosen then
        chosen = rows[1]
        local sample = noNeeds()
        sample.strong, sample.any = true, true
        sample.quests[1] = { id = 1, name = texts.quest }
        local key = addon.GroupNeeds.dungeonKey(stage.core, chosen)
        local drops = addon.DungeonCatalogue.drops(key) or {}
        for index = 1, math.min(3, #drops) do
            sample.items[index] = { id = drops[index] }
        end
        stage.needs = sample
    end
    dungeonSignal(stage, 1, chosen)
end)

add("notices", "questHelp", function(stage)
    local context = stage.core.groups:questContext(clock(stage))
    local id = context.ids[1]
    if not id then
        stage.message = L.rehearsalNoQuest
        return
    end
    local level = stage.core.groups:level() or 60
    signal(stage, 1, {
        kind = "help",
        quests = { id },
        questNames = { context.names[id] },
        minimum = level,
        low = level,
        high = 100,
    })
end)

add("notices", "battleground", function(stage)
    battlegroundSignal(stage, 1)
end)

add("notices", "groupSearch", function(stage)
    stage.needs = noNeeds()
    -- The last one is already in the player's group.
    stage.grouped = stage.guests[3]
    local key
    -- The window sounds only for a search that starts now.
    stage:after(1, function()
        key = dungeonSignal(stage, 1, dungeons(stage)[1], { owner = me(stage), roles = 4 })
    end)
    for index, roles in ipairs({ 1, 2, 4 }) do
        stage:after(3 + (index - 1) * 7, function()
            local guest = stage.guests[index]
            stage.core.roster.members[guest].level = stage.core.groups:level()
            stage.core.groups:acceptInterest(key, 1, true, guest)
            stage.core.groups:acceptInterestRoles(key, 1, roles, guest)
        end)
    end
end)

-- Who the invented group finder lists around a level, for one dungeon.
local function outsiders(stage, dungeon)
    local notes = texts.outsideNotes
    local level = stage.core.groups:level() or 60
    local zone
    for _, name in pairs(stage.core.outside:nearNames({ activity = dungeon.id, activityName = dungeon.name })) do
        zone = name ~= dungeon.name and name or zone or name
    end
    local function alone(name, class, role, shift, area, note, style)
        return {
            name = name,
            class = class,
            level = math.max(dungeon.low, math.min(60, level - shift)),
            area = area,
            roles = { [role] = true },
            comment = note,
            style = style,
        }
    end
    local function group(name, area, note, counts, members)
        members[1].name, members[1].area = name, area
        for index, person in ipairs(members) do
            person.name, person.level = person.name or ("Prova " .. index), level
        end
        return {
            name = name,
            class = members[1].class,
            level = level,
            area = area,
            comment = note,
            members = members,
            counts = counts,
        }
    end
    return {
        alone("Kaelis Thorne", "MAGE", "dps", 0, zone, notes[1], 2),
        alone("Rokhan Vale", "HUNTER", "dps", 1, "Orgrimmar", notes[2], 3),
        alone("Mirel Ashdown", "WARLOCK", "dps", 0, "Undercity"),
        alone("Tarn Mossmane", "DRUID", "healer", 2, "Thunder Bluff", nil, 1),
        alone("Oren Dusk", "PRIEST", "healer", 0, "Orgrimmar", notes[3]),
        group("Harlan Reed", zone, notes[4], { TANK = 0, HEALER = 1, DAMAGER = 3 }, {
            { class = "PALADIN", role = "HEALER" },
            { class = "MAGE", role = "DAMAGER" },
            { class = "ROGUE", role = "DAMAGER" },
            { class = "HUNTER", role = "DAMAGER" },
        }),
        group("Sefa Windmere", nil, notes[5], { TANK = 0, HEALER = 1, DAMAGER = 2 }, {
            { class = "DRUID", role = "HEALER" },
            { class = "WARLOCK", role = "DAMAGER" },
            { class = "WARRIOR", role = "DAMAGER" },
        }),
        group("Dorn Ashvale", nil, nil, { TANK = 1, HEALER = 0, DAMAGER = 1 }, {
            { class = "SHAMAN", role = "DAMAGER" },
            { class = "WARRIOR", role = "TANK" },
        }),
    }
end

-- The player's own search, started `age` seconds ago, with two members already
-- in the party.
local function ownSearch(stage, age, roles)
    local dungeon = dungeons(stage)[1]
    local key = dungeonSignal(stage, 1, dungeon, {
        owner = me(stage),
        roles = roles,
        created = clock(stage) - age,
        changed = clock(stage) - age,
    })
    local party = {}
    for index, role in ipairs({ "HEALER", "DAMAGER" }) do
        local guest = stage.guests[index]
        party[index] = { guid = guest, name = guestName(stage, index), role = role }
        stage.core.groups:acceptInterest(key, 1, true, guest)
        stage.core.groups:acceptInterestRoles(key, 1, role == "HEALER" and 2 or 4, guest)
    end
    return key, dungeon, party
end

add("notices", "outsideSearch", function(stage)
    stage.needs = noNeeds()
    local _, _, party = ownSearch(stage, 720, 1)
    stage:invent({ party = party, entry = {} })
    -- Two people from outside take the last places: the search closes itself.
    for index, name in ipairs({ "Kaelis Thorne", "Rokhan Vale" }) do
        stage:after(4 + index * 4, function()
            party[#party + 1] = {
                guid = "Player-9-0000000" .. index,
                name = name,
                class = index == 1 and "MAGE" or "HUNTER",
                level = 60,
                role = "DAMAGER",
            }
        end)
    end
end)

-- Herbalism at the character's level, with a few places the guild found.
add("notices", "gathering", function(stage)
    local core = stage.core
    local rank = math.max(1, math.min(290, (core.groups:level() or 60) * 5))
    local profile = { professions = { values = { { id = 182, rank = rank, maximum = 300 } } } }
    core.profiles = {
        localProfile = function()
            return profile
        end,
    }
    local spots = {}
    for index = 1, 12 do
        spots[index] = { item = 2447, x = 0.35 + index % 4 * 0.03, y = 0.4 + index % 3 * 0.04, skin = false }
    end
    core.fieldData = {
        revision = "rehearsal",
        spots = function()
            return spots
        end,
    }
    stage.ui:openGathering({ skill = 182 })
end)

-- The window with an invented invite: nothing can be saved from here.
add("notices", "guildLink", function(stage)
    local ui = stage.ui
    ui.linkWindow = ui.linkWindow or addon.LinkWindow.new(UIParent)
    ui.linkWindow:open("D", addon.GuildLinks.url("D", "esempio"))
end)

add("notices", "announcement", function(stage)
    announce(stage, 1, texts.announcement)
end)

add("notices", "eventReminder", function(stage)
    calendarEvent(stage, 1, clock(stage) + 895)
end)

add("notices", "eventStart", function(stage)
    calendarEvent(stage, 1, clock(stage) + 3)
end)

add("notices", "eventChanged", function(stage)
    local calendar, at = stage.core.calendar, clock(stage)
    local before = calendarEvent(stage, 1, at + 7200).current
    local after = {}
    for key, value in pairs(before) do
        after[key] = value
    end
    after.revision, after.changed, after.start, after.cutoff = 2, at, at + 10800, at + 10800
    calendar:acceptSnapshot(after, after.owner, at)
end)

add("notices", "recipeWanted", function(stage)
    local subject = L.recipeWantedBy:format(guestName(stage, 1), texts.recipe)
    stage.core:notify("noticeRecipeWanted", false, subject, "prova", "recipeExchange")
end)

add("notices", "order", function(stage)
    stage.core:notify("noticeOrder", false, nil, "prova", "crafting")
end)

add("notices", "raceNew", function(stage)
    local record, key = race(stage, 1, { start = clock(stage) + 3600, created = clock(stage) })
    stage.core.competitions:data()[key] = nil
    record.event.packet = "E"
    stage.core.competitions:acceptSnapshot(record.event, record.event.owner, clock(stage), "GUILD")
end)

-- A run of Sunken Temple: rooms, fights and kills as the client tells them.
add("notices", "dungeonWalk", function(stage)
    local walk, key = stage.ui.dungeonWalk, "sunkenTemple"
    local function room(seconds, name)
        stage:after(seconds, function()
            walk:arrive(key, name)
        end)
    end
    local function fight(seconds, encounter)
        stage:after(seconds, function()
            walk:pulled(encounter)
        end)
        stage:after(seconds + 4, function()
            walk:ended(encounter, nil, true)
        end)
    end
    walk:arrive(key, "")
    -- Shown here also by who turned the opening off.
    walk.dismissed = nil
    walk:refresh()
    room(4, "Hall of the Cursed")
    stage:after(8, function()
        walk:finish()
    end)
    room(12, "The Pit of Sacrifice")
    room(16, "Lair of the Chosen")
    fight(20, 3589)
    room(27, "The Pit of Sacrifice")
    fight(30, 3588)
    fight(36, 3587)
    room(41, "")
    stage:after(50, function()
        walk:leave()
    end)
end)

add("notices", "entrance", function(stage)
    local entrance = stage.ui.entrance
    entrance:show("scholomance")
    stage:after(15, function()
        entrance:show("drownedCity")
    end)
    stage:after(30, function()
        entrance.card:close()
    end)
end)

-- Maraudon with two members of the party: one has none of the player's quests,
-- the other only the first. The journal is invented and nothing is shared.
add("notices", "dungeonShare", function(stage)
    local platform = stage.core.platform
    -- Only for this window: the other rehearsals keep the client as it is.
    local api = setmetatable({}, { __index = platform.api })
    local rows = {
        { title = "Maraudon", isHeader = true },
        { title = "The Pariah's Instructions", questID = 7067 },
        { title = "Shadowshard Fragments", questID = 7068 },
    }
    api.C_QuestLog = setmetatable({
        GetNumQuestLogEntries = function()
            return #rows
        end,
        GetInfo = function(index)
            return rows[index]
        end,
        IsOnQuest = function(id)
            return id == 7067 or id == 7068
        end,
        IsPushableQuest = function()
            return true
        end,
        IsUnitOnQuest = function() end,
        SetSelectedQuest = function() end,
        GetSelectedQuest = function() end,
    }, { __index = api.C_QuestLog })
    api.GetInstanceInfo = function()
        return "Maraudon", "party", 1, "", 5, 0, false, 349
    end
    api.IsInGroup = function()
        return true
    end
    local function guest(unit)
        return stage.core.roster.members[stage.guests[unit == "party1" and 1 or 2]]
    end
    -- Only the two of them are invented: the player stays who they are.
    local function invent(name, answer)
        local real = api[name]
        api[name] = function(unit, ...)
            if unit == "party1" or unit == "party2" then
                return answer(guest(unit))
            end
            return real(unit, ...)
        end
    end
    invent("UnitExists", function()
        return true
    end)
    invent("UnitGUID", function(member)
        return member.guid
    end)
    invent("UnitName", function(member)
        return member.target
    end)
    for _, name in ipairs({ "UnitIsConnected", "UnitIsVisible" }) do
        invent(name, function() end)
    end
    local share = stage.ui.dungeonShare
    share.idle = nil
    share.core = setmetatable({
        platform = setmetatable({ api = api }, { __index = platform }),
        questShares = {
            takes = function(_, guid, id)
                return guid == guest("party1").guid or id == 7068
            end,
        },
    }, { __index = stage.core })
    share:look(clock(stage))
    stage:after(30, function()
        share:dismiss()
    end)
end)

-- Blackrock Depths: the choice of the way, the list of the steps, a detour.
add("notices", "dungeonWalkLong", function(stage)
    local walk, key = stage.ui.dungeonWalk, "blackrockDepths"
    local function at(seconds, action)
        stage:after(seconds, action)
    end
    walk:arrive(key, "Detention Block")
    -- Shown here also by who turned the opening off.
    walk.dismissed = nil
    walk:refresh()
    at(6, function()
        walk:choose("emperor")
    end)
    at(12, function()
        walk:arrive(key, "East Garrison")
    end)
    at(18, function()
        walk.listing = true
        walk:refresh()
    end)
    at(24, function()
        walk.listing = nil
        walk:arrive(key, "The Manufactory")
    end)
    at(30, function()
        walk:pulled(237)
    end)
    at(35, function()
        walk:ended(237, nil, true)
        walk:arrive(key, "The Grim Guzzler")
    end)
    -- A wipe: out to the graveyard, back in through the portal.
    at(45, function()
        walk:leave()
    end)
    at(47, function()
        walk:arrive(key, "Detention Block")
    end)
    at(54, function()
        walk:arrive(key, "East Garrison")
    end)
    at(61, function()
        walk:arrive(key, "The Grim Guzzler")
    end)
    at(70, function()
        walk:leave()
    end)
end)

add("notices", "pointer", function(stage)
    stage.message = texts.pointer
    stage.ui.pointer:rehearse(texts.place)
    stage:after(20, function()
        stage.ui.pointer:clear()
    end)
end)

local function raceWindow(stage)
    if stage.core.settings.raceHud == false then
        stage.message = L.rehearsalRaceOff
    end
end

add("notices", "race", function(stage)
    raceWindow(stage)
    local own, rival, third = me(stage), stage.guests[2], stage.guests[3]
    local record = race(stage, 1)
    for _, guid in ipairs({ own, rival, third }) do
        enrol(record, guid)
    end
    for _, step in ipairs({
        { 6, rival, 60 },
        { 7, third, 40 },
        { 9, own, 25 },
        { 13, own, 30 },
        { 18, own, 100, 2 },
        { 24, rival, 110 },
    }) do
        stage:after(step[1], function()
            points(stage, record, step[2], step[3], nil, step[4])
        end)
    end
    -- The clock jumps to the last ten seconds.
    stage:after(28, function()
        record.event.start = clock(stage) + 10 - record.event.duration * 60
    end)
end)

add("notices", "raceLate", function(stage)
    raceWindow(stage)
    local own = me(stage)
    local record = race(stage, 1, {
        start = clock(stage) - 3700,
        matches = 3,
        scoring = Race.scoring.best,
    })
    for index = 1, 3 do
        enrol(record, stage.guests[index + 1])
        for match = 1, 3 do
            points(stage, record, stage.guests[index + 1], 300 + 90 * index + 40 * match, match)
        end
    end
    enrol(record, own)
    points(stage, record, own, 380, 1)
    stage:after(8, function()
        points(stage, record, own, 520, 2)
    end)
end)

add("notices", "stageMoved", function(stage)
    stage.core:notify("noticeTournamentStageMoved", false, texts.stage:format(2), "prova", "tournaments")
end)

add("notices", "scaglie", function(stage)
    stage.core:notify("noticeScaglieWon", false, texts.race, "prova", "treasury", nil, nil, 100)
end)

-- A decision of the guild leader about the player.
local function decide(stage, key, index, fields)
    local row = {
        kind = "C",
        key = key,
        id = identifier(900 + index),
        target = me(stage),
        actor = stage.guests[1],
        at = clock(stage),
        points = 0,
        scaglie = 0,
        title = texts.race,
        reason = texts.handResult,
    }
    for field, value in pairs(fields) do
        row[field] = value
    end
    stage.core.competitions.adjustments:store(row)
    addon.Scaglie.notify(stage.core)
end

add("notices", "raceEnrolled", function(stage)
    local _, key = race(stage, 1)
    decide(stage, key, 1, { op = "J", team = 0, revision = 1 })
    stage:after(10, function()
        decide(stage, key, 2, { op = "Q", team = 0, revision = 2 })
    end)
end)

add("notices", "scaglieGiven", function(stage)
    local record, key = race(stage, 1)
    enrol(record, me(stage))
    decide(stage, key, 1, { points = 20, scaglie = 50 })
end)

add("notices", "scaglieDirect", function(stage)
    decide(stage, stage.guests[1] .. ":" .. ("0"):rep(16), 1, { scaglie = 30, title = L.adjustDirectTitle })
end)

add("notices", "queue", function(stage)
    announce(stage, 1, texts.announcement)
    stage.needs = noNeeds()
    dungeonSignal(stage, 1, dungeons(stage)[1])
    calendarEvent(stage, 1, clock(stage) + 895)
    stage.core:notify("noticeOrder", false, nil, "prova", "crafting")
end)

add("notices", "combat", function(stage)
    stage.combat = true
    stage:after(2, function()
        announce(stage, 1, texts.announcement)
    end)
    stage:after(8, function()
        stage.combat = nil
    end)
end)

add("notices", "suspended", function(stage)
    stage.suspended = stage.suspended or addon.SuspendedView.new(texts.suspended)
    stage.suspended:Show()
    stage.message = L.rehearsalShown.popup
end)

add("notices", "withoutData", function(stage)
    stage.withoutData = stage.withoutData or addon.SuspendedView.newWithoutData()
    stage.withoutData:Show()
    stage.message = L.rehearsalShown.popup
end)

-- Pages -----------------------------------------------------------------------

local function manyRaces(stage)
    local at = clock(stage)
    local record, key = race(stage, 1, {
        title = texts.fullRace,
        start = at - 1800,
    })
    for index = 1, Race.maximumPlayers - 1 do
        enrol(record, stage.guests[index])
        points(stage, record, stage.guests[index], 40 + (index * 37) % 700)
    end
    enrol(record, me(stage))
    points(stage, record, me(stage), 512)
    for index = 2, 14 do
        race(stage, index, {
            title = texts.raceNumber:format(index),
            start = at + index * 5400,
            kind = index % 2 == 0 and Race.battleground or 5,
            zone = index % 2 == 0 and Race.anyBattleground or 1454,
            rules = { { id = 1, points = 10 } },
        })
    end
    return key
end

local function tournament(stage)
    local at, day = clock(stage), 86400
    local owner = stage.guests[1]
    local header = {
        owner = owner,
        id = identifier(1),
        revision = 1,
        first = at - 30 * day,
        finish = at + 30 * day,
        title = texts.tournament,
        stages = {},
        prizes = { 500, 250, 100 },
        placement = true,
    }
    local record = { header = header, stages = {} }
    for index = 1, 12 do
        local scores = {}
        for guest = 1, 40 do
            if (guest + index) % 3 > 0 then
                scores[stage.guests[guest]] = (guest * 31 + index * 17) % 240 + 1
            end
        end
        scores[me(stage)] = 150 + index * 5
        local id = identifier(index)
        header.stages[id] = 1
        record.stages[id] = {
            owner = owner,
            id = id,
            tournament = header.id,
            revision = 1,
            start = header.first + index * 2 * day,
            title = texts.stage:format(index),
            confirmed = true,
            scores = scores,
            double = index == 12 or nil,
        }
    end
    stage.core.competitions.tournaments:data(true)[owner .. ":" .. header.id] = record
end

local sampleNotices = {
    { "noticeOrder" },
    { "noticeRecipeFound", texts.recipe },
    { "noticeCompetitionResult", texts.race },
    { "noticeScaglieWon", texts.race, 100 },
    { "noticeRecipeAvailable", texts.recipe },
    { "noticeOrderShipped" },
}

add("scenes", "fullGuild", function(stage)
    local core, at = stage.core, clock(stage)
    local key = manyRaces(stage)
    tournament(stage)
    local rows = dungeons(stage)
    for index = 1, 24 do
        if index % 4 == 0 then
            battlegroundSignal(stage, index)
        else
            local fields = { roles = 2 ^ (index % 3) }
            local dungeon = dungeonSignal(stage, index, rows[index % #rows + 1], fields)
            for guest = 30, 29 + index % 5 do
                core.groups:acceptInterest(dungeon, 1, true, stage.guests[guest])
            end
        end
        calendarEvent(stage, index, at + index * 14400, { title = texts.eventNumber:format(index) })
        announce(stage, index, texts.announcementLong:format(index), index * 600)
    end
    for index = 1, 60 do
        local sample = sampleNotices[index % #sampleNotices + 1]
        core:notify(sample[1], true, sample[2], "prova" .. index, nil, nil, nil, sample[3])
    end
    for index, entry in ipairs(core.settings.notices[me(stage)] or {}) do
        entry.at, entry.read = at - (90 - index) * 2700, index < 40 or nil
    end
    -- Only the pages matter here, not the notices of what was just added.
    stage.quiet = true
    stage.ui.pendingNotices = nil
    stage.ui:hideNotices()
    core.settings.raceHud = false
    stage:openPage("competitions", key)
end, 63)

add("scenes", "emptyGuild", function(stage)
    stage:openPage("competitions")
end)

-- A raid that fills up: seats by role, a queue and who is not sure.
add("scenes", "raidEvent", function(stage)
    local at = clock(stage)
    local record = calendarEvent(stage, 1, at + 7200, {
        kind = "raid",
        title = "Barrow Deeps",
        duration = 180,
        capacity = addon.CalendarEvent.raidSizes[1],
        tanks = 2,
        healers = 3,
        owner = me(stage),
        actor = me(stage),
    })
    for index = 1, 14 do
        record.responses[stage.guests[index]] = {
            actor = stage.guests[index],
            status = index % 7 == 0 and "U" or "C",
            role = index <= 2 and "T" or index <= 5 and "H" or "D",
            at = at - 3600 + index,
            revision = 1,
        }
    end
    stage:openPage("calendar", addon.CalendarEvent.key(me(stage), record.current.id))
end, 16)

-- The guild as its members' profiles show it. The profiles only answer reads:
-- nothing is asked of anybody.
local function profiles(stage, make)
    local held = {}
    for index, member in ipairs(stage.core.roster.namedMembers) do
        held[member.guid] = make(index, member)
    end
    local service = { stale = {}, requestMemberProfile = function() end }
    function service.memberProfile(_, guid)
        return held[guid]
    end
    service.localProfile = service.memberProfile
    stage.core.profiles = service
end

-- What a member misses from the pre-raid list: `lacks` places of the build, the
-- weapon first.
local missingOrder = { 15, 5, 1, 13, 9, 3, 7, 11, 2, 10, 4 }
local function lacking(build, percent, lacks)
    local gaps = {}
    for index = 1, lacks do
        local slot = addon.PreRaidData.slots[missingOrder[index]]
        local share = (100 - percent) * (lacks - index + 1) * 2 / (lacks * (lacks + 1))
        gaps[index] = {
            slot = slot,
            id = addon.PreRaid.piece(build, slot),
            delta = share * 8,
            percent = share,
        }
    end
    return { state = "read", fit = { build = build, percent = percent, gaps = gaps } }
end

-- A squad seen by an officer: from who has the whole pre-raid list to who
-- misses most of it, one still below 60 and one whose profile never arrived.
add("scenes", "raidSquad", function(stage)
    local at = clock(stage)
    local percents = { 100, 91, 84, 77, 72, 88, 63, 95, 81, 69 }
    local squads = addon.Squads.of(stage.core)
    stage:replace(squads, "advance", function()
        return false
    end)
    squads.fits[stage.core.character] = lacking("warriorFury", 79, 7)
    for index = 1, 12 do
        local percent = percents[index]
        local member = stage.core.roster.members[stage.guests[index]]
        local builds = addon.PreRaidData.roles[member and member.classID] or {}
        local build = builds.physical or builds.caster or "warriorFury"
        squads.fits[stage.guests[index]] = percent
                and lacking(build, percent, percent == 100 and 0 or math.ceil((100 - percent) / 4))
            or { state = index == 11 and "level" or "profile" }
    end
    profiles(stage, function()
        return { combat = { observedAt = at }, equipment = {} }
    end)
    local record = calendarEvent(stage, 1, at + 4 * 86400, {
        kind = "raid",
        title = "Onyxia's Lair",
        location = "Onyxia's Lair",
        duration = 120,
        capacity = addon.CalendarEvent.raidSizes[#addon.CalendarEvent.raidSizes],
        tanks = 2,
        healers = 5,
    })
    for index = 1, 12 do
        record.responses[stage.guests[index]] = {
            actor = stage.guests[index],
            status = "C",
            role = index <= 2 and "T" or index <= 5 and "H" or "D",
            at = at - 3600 + index,
            revision = 1,
        }
    end
    function stage.core.policy.displayModerates()
        return true
    end
    stage:openPage("goals", "onyxiasLair")
end, 16)

add("scenes", "guildBoard", function(stage)
    local core, at = stage.core, clock(stage)
    local keys = { "sunkenTemple", "maraudon", "blackrockDepths", "onyxiasLair" }
    local crafts = { 171, 164, 165, 197, 202 }
    profiles(stage, function(index, member)
        local worn = {}
        for _, slot in ipairs(addon.EquipmentChoices.slots) do
            -- The link stands for the item level: no item is asked of the client.
            worn[slot] = { link = tostring(34 + index * 7 % 23) }
        end
        local runs = { since = at - 40 * 86400 }
        for run = 1, index % 4 do
            -- Even members were there with the one before them.
            local group = math.floor(index / 2)
            runs[run] = {
                key = keys[(group + run) % #keys + 1],
                at = at - run * 86400 - group * 700,
                mates = index % 5 == 0 and 1 or 2,
            }
        end
        member.lastOnline = member.presence == "memberStatusOffline" and { unit = "days", value = index }
            or nil
        return {
            combat = {
                observedAt = at,
                role = ({ "DAMAGER", "HEALER", "DAMAGER", "TANK" })[index % 4 + 1],
                runs = runs,
            },
            equipment = worn,
            professions = {
                observedAt = at,
                values = {
                    {
                        slot = 1,
                        id = crafts[index % #crafts + 1],
                        name = L.professionNames[crafts[index % #crafts + 1]],
                        rank = math.min(300, 220 + index * 9),
                        maximum = 300,
                        observedAt = at,
                    },
                },
            },
        }
    end)
    local shared = {}
    for index = 1, 9 do
        shared[index] = {
            owner = stage.guests[index],
            status = index % 3 == 0 and "open" or "completed",
            quantity = 1,
            sent = 0,
            received = 0,
            method = 1,
            created = at - index * 86400,
            changed = at - index * 43200,
            expires = at + 5 * 86400,
        }
    end
    core.crafting = setmetatable({
        data = function()
            return { shared = shared }
        end,
    }, { __index = stage.real.crafting })
    function core.policy.displayModerates()
        return true
    end
    stage:openPage("guildBoard")
    local view = stage.window.views.guildBoard
    stage:replace(view.board, "itemLevel", function(_, link)
        return tonumber(link)
    end)
    view:draw()
end, 24)

-- The page of the own search, with who the game would list outside the guild.
add("scenes", "outsidePlayers", function(stage)
    stage.needs = noNeeds()
    local key, dungeon, party = ownSearch(stage, 720, 1)
    local third = stage.guests[3]
    stage.core.groups:acceptInterest(key, 1, true, third)
    stage.core.groups:acceptInterestRoles(key, 1, 4, third)
    stage:invent({
        party = party,
        listings = outsiders(stage, dungeon),
        -- Who is written to answers after a moment.
        reply = function(name)
            stage:after(stage.core.platform:time() - stage.startedAt + 2, function()
                stage.finder.answer("CHAT_MSG_WHISPER", texts.outsideReply, name)
            end)
        end,
    })
    stage:openPage("groups", key)
    stage.core.outside:search(key)
    stage.finder.answer("CHAT_MSG_WHISPER", texts.outsideFirst, "Oren Dusk")
end)

-- Who can be helped and who can help, with pieces the client knows.
add("scenes", "helpMates", function(stage)
    stage:openPage("groups")
    local view = stage.window.views.groups
    view:openShellTab("help")
    local help, guests = view.help, stage.guests
    if not help then
        return
    end
    for name, value in pairs({
        advance = function()
            return false
        end,
        done = true,
        recipes = true,
        found = {
            {
                kind = "gear",
                guid = guests[1],
                slot = "WristSlot",
                item = 15077,
                materials = { state = "all" },
            },
            {
                kind = "old",
                guid = guests[2],
                slot = "HandsSlot",
                item = 8347,
                materials = { state = "some", id = 4304, count = 6, others = 2 },
            },
            { kind = "enchant", guid = guests[3], slots = { "ChestSlot", "BackSlot" }, count = 2 },
        },
        offers = {
            {
                guid = guests[4],
                item = 8347,
                comparison = { slot = "HandsSlot", delta = 9.9, item = { link = "item:8347:0" } },
            },
        },
    }) do
        stage:replace(help.service, name, value)
    end
    help:refresh()
end)

add("scenes", "lateRace", function(stage)
    local record, key = race(stage, 1, {
        owner = me(stage),
        title = texts.lateRace,
        start = clock(stage) - 3700,
        matches = 3,
        scoring = Race.scoring.best,
    })
    for index = 1, 9 do
        enrol(record, stage.guests[index])
        for match = 1, index > 5 and index % 3 or 3 do
            points(stage, record, stage.guests[index], 250 + (index * 83 + match * 57) % 600, match)
        end
    end
    stage:openPage("competitions", key)
end)

-- A closed race with one result read by the game and one written by hand for
-- each of the first guests.
local function closedRace(stage, index, title, days, source)
    local core, at = stage.core, clock(stage) - days * 86400
    local record, key = race(stage, index, { title = title, start = at - 3600, duration = 50 })
    for place = 1, 4 do
        local guid = stage.guests[place + 1]
        enrol(record, guid)
        points(stage, record, guid, 500 - place * 90)
        points(stage, record, guid, place == 2 and source == "C" and -40 or 25)
        local entry = record.ledger[record.head]
        entry.actor, entry.source, entry.reason = record.event.owner, source, texts.handResult
    end
    for sequence, entry in pairs(record.ledger) do
        entry.sequence, entry.at = sequence, at - 1200
    end
    record.seal = { actor = stage.guests[6], at = at, reason = "" }
    local guild = core.guild
    guild.competitionResults = guild.competitionResults or {}
    guild.competitionResults[key] = {
        id = key,
        kind = "competition",
        owner = record.event.owner,
        title = title,
        at = at,
        hidden = false,
        participants = {},
        prizes = record.event.prizes,
        standings = addon.Scaglie.competitionStandings(record),
        tournamentScores = addon.TournamentModel.scoreTotals(record),
    }
    return key
end

add("scenes", "awardLog", function(stage)
    local core = stage.core
    core.guild.pointLedger, core.guild.tournaments = {}, {}
    for index = 1, 9 do
        closedRace(stage, index, texts.raceNumber:format(index), 12 - index, index % 3 == 0 and "C" or "M")
    end
    local gone = closedRace(stage, 10, texts.removedRace, 1, "M")
    core.awardLog:sync()
    core.awardLog:keep("C", gone, stage.guests[1], clock(stage) - 300)
    core.guild.competitionResults[gone], core.guild.competitions[gone] = nil, nil
    -- An old race of which only the podium arrived.
    core.guild.competitionResults[stage.guests[1] .. ":" .. identifier(11)] = {
        id = stage.guests[1] .. ":" .. identifier(11),
        kind = "competition",
        owner = stage.guests[1],
        title = texts.raceNumber:format(11),
        at = clock(stage) - 20 * 86400,
        hidden = false,
        participants = {},
        prizes = { 60, 0, 0 },
        standings = { { rank = 1, members = { stage.guests[2] } } },
    }
    stage:openPage("awardLog")
end)

-- One reward per state, with the first catalogue entry of each kind.
add("scenes", "collection", function(stage)
    local rows, entries = {}, {}
    for _, entry in ipairs(addon.SpecialQuestData) do
        entries[entry.key] = entry
    end
    local function reward(key, state, step, fields)
        local entry = entries[key]
        local quest = entry.steps[step] or {}
        local row = {
            kind = "quest",
            id = quest[1],
            name = quest[2] and addon.GameNames.quest(quest[1], quest[2]),
            map = quest[3],
            x = quest[4],
            y = quest[5],
            npc = quest[6],
            state = state,
            step = step,
            special = entry,
            invented = true,
        }
        for name, value in pairs(fields or {}) do
            row[name] = value
        end
        rows[#rows + 1] = row
    end
    reward("cortelloBag", "now", 2, { worn = 6, suited = true })
    -- One to hand in far from where it was taken, one still in progress.
    local finish = addon.QuestPlaces.finish(79007)
    reward("sleepingBag", "now", 1, {
        active = true,
        ready = true,
        suited = true,
        map = finish.map,
        x = finish.x,
        y = finish.y,
    })
    reward("stopwatch", "now", 1, { active = true, suited = true })
    local progress = rows[#rows]
    local work = addon.QuestPlaces.work(progress.id) or {}
    progress.map, progress.x, progress.y, progress.npc = work.map, work.x, work.y, nil
    reward("torch", "now", 1)
    -- The quests are over, the pieces are still to be joined.
    reward("disguise", "now", 4, { held = 1, suited = true })
    reward("talisman", "later", 1)
    reward("symbols", "later", 1)
    reward("compass", "done", 5)
    reward("library", "done", 4)
    stage.core.activities = {
        snapshot = function()
            return { collection = rows }
        end,
    }
    stage:openPage("collection")
end)

add("scenes", "missingData", function(stage)
    local members = stage.core.roster.members
    local record, key = race(stage, 1, {
        title = texts.missingRace,
        kind = 1,
        zone = 1413,
        start = clock(stage) - 600,
        rules = { { id = 4294967000, points = 5 } },
    })
    for index = 1, 9 do
        enrol(record, stage.guests[index + 1])
        points(stage, record, stage.guests[index + 1], index * 5, nil, 4294967000)
    end
    enrol(record, me(stage))
    for index = 2, 4 do
        members[stage.guests[index]] = nil
    end
    for index = 5, 7 do
        local member = members[stage.guests[index]]
        member.level, member.classID, member.className = nil, nil, nil
        member.presence = "memberStatusUnknown"
    end
    stage:openPage("competitions", key)
end)

-- The guides of the game's events, also out of their season.
add("scenes", "worldEvents", function(stage)
    stage:openPage("worldEvents")
end)

-- A character that has just started: no profession, no dungeon to suggest.
local function newcomer(stage)
    local core, level = stage.core, 5
    stage:replace(core.platform.api, "UnitLevel", function()
        return level
    end)
    core.roster.members[me(stage)].level = level
    profiles(stage, function()
        return { professions = { values = {}, observedAt = clock(stage) } }
    end)
    local snapshot = { dungeons = {}, hasDungeons = true }
    core.activities = {
        snapshot = function()
            return snapshot
        end,
    }
end

add("scenes", "firstProfession", function(stage)
    newcomer(stage)
    stage:openPage("rewardRecipeMaterials")
end)

add("scenes", "firstDungeon", function(stage)
    newcomer(stage)
    stage:openPage("activities")
end)

-- A journal with prequests of Maraudon begun, quests to take and quests
-- already taken, whatever the player's own holds.
local function maraudonJournal()
    local done = { [92914] = true, [96010] = true }
    local taken = { [96018] = "ready", [7067] = "active", [7068] = "active", [7066] = "ready" }
    return {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
        IsOnQuest = function(id)
            return taken[id] ~= nil
        end,
        ReadyForTurnIn = function(id)
            return taken[id] == "ready"
        end,
        GetQuestObjectives = function(id)
            return id == 7068
                    and { { text = "Shadowshard Fragment: 4/10", numFulfilled = 4, numRequired = 10 } }
                or { { text = "Amulet of Union: 0/1", numFulfilled = 0, numRequired = 1 } }
        end,
        IsPushableQuest = function()
            return true
        end,
        IsUnitOnQuest = function(unit)
            return unit == "party1"
        end,
    }
end

add("scenes", "dungeonPlan", function(stage)
    local platform, journal = stage.core.platform, maraudonJournal()
    local reader = setmetatable(
        { api = setmetatable({ C_QuestLog = journal }, { __index = platform.api }) },
        { __index = platform }
    )
    local who = { level = 50, faction = "Horde", class = 11, race = 6 }
    local row = {
        id = 0,
        kind = "dungeon",
        name = addon.DungeonCatalogue.name(platform, "maraudon"),
        dungeonKey = "maraudon",
        goal = "level",
        activity = { id = 0, low = 46, high = 55 },
        quests = {},
        preparation = {},
        plan = addon.DungeonPlan.build(reader, "maraudon", who),
    }
    local snapshot = { dungeons = { row }, hasDungeons = true }
    stage.core.activities = {
        snapshot = function()
            return snapshot
        end,
    }
    stage:openPage("activities")
end)

-- One quest of that journal, in a party where one member has it.
add("scenes", "dungeonQuest", function(stage)
    local core = stage.core
    local api = core.platform.api
    for name, value in pairs({
        C_QuestLog = setmetatable(maraudonJournal(), { __index = api.C_QuestLog }),
        UnitLevel = function()
            return 50
        end,
        IsInGroup = function()
            return true
        end,
        IsInRaid = function()
            return false
        end,
        UnitExists = function(unit)
            return unit == "party1" or unit == "party2"
        end,
        UnitName = function(unit)
            local member = core.roster.members[stage.guests[unit == "party1" and 1 or 2]]
            return member and member.target
        end,
    }) do
        stage:replace(api, name, value)
    end
    core.activities = {
        snapshot = function()
            return { dungeons = {}, hasDungeons = true }
        end,
    }
    stage:openPage("dungeonQuests", "maraudon")
    stage.window.views.dungeonQuests:choose(7067)
end)

-- The panel that covers Reputazioni until everything on it has arrived.
add("scenes", "reputationsLoading", function(stage)
    stage:openPage("reputations")
    stage.window.views.reputations:reload(4)
end)
