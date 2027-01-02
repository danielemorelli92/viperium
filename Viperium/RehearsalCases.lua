local _, addon = ...
local L, Rehearsal = addon.L, addon.Rehearsal
local texts = L.rehearsalTexts
local Signal, Race = addon.SignalModel, addon.CompetitionModel

-- What the rehearsals share: their order on the page and the records they
-- invent. The cases of each area are in its own file (RehearsalGroups, ...Events,
-- ...Races, ...Dungeons, ...Guild, ...Character), those of the addon itself here.
--
-- `stage` is the sandbox (Rehearsal.lua): stage.core has the real services on an
-- invented guild, stage.guests its members, stage.ui the notices;
-- stage:after(seconds, action) moves the story on.

--- The page shows the rehearsals in this order.
Rehearsal.order = {
    -- Notices
    "dungeon",
    "dungeonNeeded",
    "questHelp",
    "battleground",
    "groupBusy",
    "groupQuick",
    "groupSearch",
    "outsideSearch",
    "gathering",
    "guildLink",
    "whisperLine",
    "whisperAnswer",
    "wheel",
    "gamepadLesson",
    "announcement",
    "eventReminder",
    "eventStart",
    "eventChanged",
    "raidReserves",
    "rosterNew",
    "rosterIn",
    "raidCheck",
    "raidElsewhere",
    "lootReserved",
    "lootFree",
    "lootWatched",
    "lootMaster",
    "masterLootOff",
    "lootRecord",
    "gearBeside",
    "rollHint",
    "recipeWanted",
    "craftReady",
    "specializationNew",
    "order",
    "raceNew",
    "dungeonWalk",
    "entrance",
    "dungeonShare",
    "questTour",
    "dungeonWalkLong",
    "pointer",
    "race",
    "raceLate",
    "stageMoved",
    "scaglie",
    "raceEnrolled",
    "scaglieGiven",
    "scaglieDirect",
    "queue",
    "combat",
    "recruitInvite",
    "recruitTurn",
    "recruitAnswer",
    "recruitWelcome",
    "recruitBox",
    "recruitHelper",
    "recruitLast",
    "suspended",
    "withoutData",
    -- Pages
    "fullGuild",
    "emptyGuild",
    "homeWaiting",
    "homeEmpty",
    "homeFirst",
    "gearAtHand",
    "questPiece",
    "raidAnswer",
    "raidEvent",
    "raidReady",
    "raidReserve",
    "raidRules",
    "raidReport",
    "raidChecks",
    "eventForm",
    "raidRoster",
    "raidRosterNone",
    "raidSquad",
    "accesses",
    "milestones",
    "guildBoard",
    "recruitStyle",
    "recruitPage",
    "outsidePlayers",
    "helpMates",
    "lateRace",
    "awardLog",
    "wishRoad",
    "wishDetail",
    "collection",
    "missingData",
    "worldEvents",
    "firstProfession",
    "specialization",
    "firstDungeon",
    "dungeonPlan",
    "dungeonQuest",
    "questSpace",
    "reputationsLoading",
}
-- Those of "Lo voglio", with their texts, only while the list is shown.
for _, id in ipairs({ "wishSaved", "wishFull", "wishList" }) do
    if addon.Wishes.enabled then
        Rehearsal.order[#Rehearsal.order + 1] = id
    else
        addon.L.rehearsalCases[id] = nil
    end
end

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

-- The answers of the invented members, from the first one: "CT" comes as tank,
-- "UD" is not sure.
local function answer(stage, record, answers)
    local at = clock(stage)
    for index, given in ipairs(answers) do
        record.responses[stage.guests[index]] = {
            actor = stage.guests[index],
            status = given:sub(1, 1),
            role = given:sub(2),
            at = at - 3600 + index,
            revision = 1,
        }
    end
end

-- A raid that still waits for the answer of the player.
local function openRaid(stage, index)
    local start = clock(stage) + 3 * 86400
    local record = calendarEvent(stage, index, start, {
        kind = "raid",
        title = "Onyxia's Lair",
        location = "Onyxia's Lair",
        duration = 180,
        capacity = addon.CalendarEvent.raidSizes[1],
        tanks = 2,
        healers = 3,
        damage = 5,
        cutoff = start - 3600,
    })
    record.responses = {}
    answer(stage, record, { "CT", "CH", "CD", "CD", "CD", "CD", "CD", "UH" })
    return record, addon.CalendarEvent.key(record.current.owner, record.current.id)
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

local function noNeeds()
    return { quests = {}, pickup = {}, items = {}, recipes = {} }
end

-- The guild as its members' profiles show it. The profiles only answer reads:
-- nothing is asked of anybody.
local function profiles(stage, make)
    local held = {}
    for index, member in ipairs(stage.core.roster.namedMembers) do
        held[member.guid] = make(index, member)
    end
    local service = { stale = {}, requestMemberProfile = function() end, requestOld = function() end }
    function service.memberProfile(_, guid)
        return held[guid]
    end
    service.localProfile = service.memberProfile
    function service.scoringProfile(_, _, profile)
        return profile
    end
    stage.core.profiles = service
end

local function add(group, id, run, members)
    Rehearsal.add({ id = id, group = group, run = run, members = members })
end

addon.RehearsalCases = {
    add = add,
    announce = announce,
    answer = answer,
    battlegroundSignal = battlegroundSignal,
    calendarEvent = calendarEvent,
    clock = clock,
    dungeonSignal = dungeonSignal,
    dungeons = dungeons,
    enrol = enrol,
    guestName = guestName,
    identifier = identifier,
    me = me,
    noNeeds = noNeeds,
    openRaid = openRaid,
    points = points,
    profiles = profiles,
    race = race,
    signal = signal,
}

-- The addon itself -----------------------------------------------------------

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

-- The wheel opens nothing here, and closes by itself for who has no joystick.
add("notices", "wheel", function(stage)
    local wheel = addon.GamepadWheel
    wheel.open({
        core = stage.core,
        sample = true,
        pageCounts = { upgrades = 2, calendar = 1 },
        unreadNotices = function()
            return 3
        end,
        onScreen = function()
            return false
        end,
        show = function() end,
    })
    stage:after(12, wheel.release)
end)

add("notices", "withoutData", function(stage)
    stage.withoutData = stage.withoutData or addon.SuspendedView.newWithoutData()
    stage.withoutData:Show()
    stage.message = L.rehearsalShown.popup
end)
