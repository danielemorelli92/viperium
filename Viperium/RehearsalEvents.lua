local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local texts = L.rehearsalTexts
local add, clock, me = Cases.add, Cases.clock, Cases.me
local announce, calendarEvent, profiles = Cases.announce, Cases.calendarEvent, Cases.profiles
local answer = Cases.answer

-- Rehearsals of the calendar: announcements, an event that comes near or
-- changes, a raid with its members and the events of the game.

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

-- A raid that waits for the player's answer; behind it the agenda, with an
-- event for each thing its button may say.
add("scenes", "raidAnswer", function(stage)
    local at = clock(stage)
    local _, key = Cases.openRaid(stage, 1)
    calendarEvent(stage, 2, at - 1800)
    calendarEvent(stage, 3, at + 2 * 86400, { cancelled = true })
    local full = calendarEvent(stage, 4, at + 86400, {
        kind = "dungeon",
        title = "Blackrock Depths",
        capacity = 5,
        tanks = 1,
        healers = 1,
        damage = 3,
    })
    answer(stage, full, { "CT", "CH", "CD", "CD", "CD" })
    full.responses[me(stage)].at = at - 60
    Cases.race(stage, 5, { start = at + 5400 })
    stage:openPage("calendar", key)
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
    answer(stage, record, {
        "CT",
        "CT",
        "CH",
        "CH",
        "CH",
        "CD",
        "UD",
        "CD",
        "CD",
        "CD",
        "CD",
        "CD",
        "CD",
        "UD",
    })
    stage:openPage("calendar", addon.CalendarEvent.key(me(stage), record.current.id))
end, 16)

-- A raid with its loot spoken for: two pieces the guild keeps and the choices of
-- all but the last two of who comes.
local function reservedRaid(stage, start, owner)
    local at, raid = clock(stage), "barrowDeeps"
    local record = calendarEvent(stage, 1, start, {
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        duration = 180,
        capacity = addon.CalendarEvent.raidSizes[1],
        owner = owner,
        actor = owner,
    })
    answer(stage, record, { "CT", "CT", "CH", "CH", "CD", "CD", "CD", "RD" })
    local loot, ids = {}, addon.DungeonCatalogue.equipment(raid)
    record.loot = loot
    local function put(slot, actor, fields)
        fields.slot, fields.actor, fields.at, fields.revision = slot, actor, at - 3000, 1
        loot[slot] = fields
    end
    put("S", owner, { raid = raid })
    for index = 1, 6 do
        local guid = stage.guests[index]
        put("V" .. guid, guid, { target = guid, items = { ids[index % 3 + 1], ids[index * 9] } })
    end
    for index, reason in ipairs({ "L", "T" }) do
        put("H" .. ids[index * 11], owner, { item = ids[index * 11], reason = reason })
    end
    -- The second one has a name.
    put("N" .. ids[22], owner, { piece = ids[22], heir = stage.guests[2] })
    return addon.CalendarEvent.key(owner, record.current.id)
end
Cases.reservedRaid = reservedRaid

add("notices", "raidReserves", function(stage)
    reservedRaid(stage, clock(stage) + 4400, stage.guests[1])
end)

-- At the door of Onyxia with a group of others, three days before the one of the guild.
add("notices", "raidElsewhere", function(stage)
    local at = clock(stage)
    local record = calendarEvent(stage, 1, at + 3 * 86400, {
        kind = "raid",
        title = "Onyxia's Lair",
        location = "Onyxia's Lair",
        duration = 120,
        capacity = addon.CalendarEvent.raidSizes[1],
    })
    record.responses[me(stage)] = { actor = me(stage), status = "C", role = "D", at = at - 60, revision = 1 }
    local event = record.current
    stage.ui.raidElsewhere:show({
        key = addon.CalendarEvent.key(event.owner, event.id),
        event = event,
        record = record,
        raid = "onyxiasLair",
    }, at, true)
end)

-- Half an hour before a raid, with the gear worn and nothing to drink.
local function beforeRaid(stage, owner)
    local at = clock(stage)
    local record = calendarEvent(stage, 1, at + 1700, {
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        duration = 180,
        capacity = addon.CalendarEvent.raidSizes[1],
        tanks = 2,
        healers = 3,
        owner = owner,
        actor = owner,
    })
    answer(stage, record, { "CT", "CT", "CH", "CH", "CH", "CD", "CD", "CD", "CD" })
    record.responses[me(stage)] = { actor = me(stage), status = "C", role = "D", at = at - 60, revision = 1 }
    stage.core.raidCheck.sample = { repair = 34, broken = 0, drinks = 0, food = 12 }
    return addon.CalendarEvent.key(owner, record.current.id)
end

add("notices", "raidCheck", function(stage)
    beforeRaid(stage, stage.guests[1])
end)

-- The same hour for who organizes: what each one has said, and one who said nothing.
add("scenes", "raidChecks", function(stage)
    local key, rows = beforeRaid(stage, me(stage)), {}
    for index = 1, 8 do
        rows[stage.guests[index]] = { repair = 100 - index * 2, drinks = true, food = true }
    end
    rows[stage.guests[2]].repair = 18
    rows[stage.guests[5]].drinks, rows[stage.guests[5]].food = false, false
    rows[stage.guests[7]].food = false
    stage.core.raidCheck:data(true)[key] = rows
    function stage.core.policy.displayModerates()
        return true
    end
    stage:openPage("calendar", key)
    stage.window.views.calendar:openLineup()
end, 10)

-- The player comes and has still to choose: the rows before the raid, and the line on
-- Panoramica.
add("scenes", "raidReady", function(stage)
    local at = clock(stage)
    local key = reservedRaid(stage, at + 86400, stage.guests[1])
    stage.core.calendar:get(key).responses[me(stage)] =
        { actor = me(stage), status = "C", role = "D", at = at - 60, revision = 1 }
    stage:openPage("calendar", key)
end)

add("scenes", "raidReserve", function(stage)
    local key = reservedRaid(stage, clock(stage) + 86400, stage.guests[1])
    stage:openPage("calendar", key)
    stage.window.views.calendar:openReserves(key)
end)

add("scenes", "raidRules", function(stage)
    local key = reservedRaid(stage, clock(stage) + 86400, me(stage))
    stage:openPage("calendar", key)
    stage.window.views.calendar:openRaidTab("rules")
end)

-- The bosses of an invented evening: seconds from the first fight to the fall, and the
-- tries. What is after the list was not tried.
local fights = {
    { 480, 1 },
    { 1260, 1 },
    { 3240, 3 },
    { 3960, 1 },
    { 5220, 2 },
    { 7860, 4 },
    { nil, 2 },
}

--- Writes what an evening in `raid` was, for the event `key`: who was there, its bosses
--- and the pieces they left. Also for the previews.
function Cases.raidEvening(core, key, raid, from, people)
    local Report = addon.RaidReport
    local report = { raid = raid, from = from, to = from + 9240, outside = 2, bosses = {}, present = {} }
    for _, guid in ipairs(people) do
        report.present[guid] = true
    end
    local log = { id = from, at = from, raid = raid, pieces = {}, names = {} }
    local hows = { { "O" }, { "N", 87 }, { "S", 64 }, { "N", 71 }, { "B" } }
    for index, boss in ipairs(Report.bosses(raid)) do
        local fight = fights[index]
        if fight then
            report.bosses[boss.id] = { tries = fight[2], killedAt = fight[1] and from + fight[1] }
        end
        local group, how = addon.DungeonCatalogue.group(raid, boss.id), hows[index]
        if fight and fight[1] and how and group then
            log.pieces[index] = {
                id = index,
                boss = index,
                item = group.items[1],
                state = how[1] == "B" and "B" or "G",
                how = how[1],
                value = how[2],
                target = how[1] ~= "B" and people[index] or nil,
                at = from + fight[1] + 60,
            }
        end
    end
    core.raidReport:data(true)[key] = report
    core.guild.lootLog = { log }
    return report
end

-- The evening after a raid, seen by who organized it: one of who was coming was not there.
add("scenes", "raidReport", function(stage)
    local Date, at = addon.CalendarDate, clock(stage)
    local start = Date.fromRome(Date.midnight(Date.toRome(at)) - Date.day + 21 * 3600)
    local record = calendarEvent(stage, 1, start, {
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        duration = 180,
        capacity = addon.CalendarEvent.raidSizes[1],
        tanks = 2,
        healers = 3,
        owner = me(stage),
        actor = me(stage),
    })
    answer(stage, record, { "CT", "CT", "CH", "CH", "CD", "CD", "CD", "CD" })
    for _, response in pairs(record.responses) do
        response.at = start - 7200
    end
    local key, people = addon.CalendarEvent.key(me(stage), record.current.id), { me(stage) }
    for index = 1, 7 do
        people[index + 1] = stage.guests[index]
    end
    Cases.raidEvening(stage.core, key, "barrowDeeps", start + 240, people)
    function stage.core.policy.displayModerates()
        return true
    end
    stage:openPage("calendar", key)
    stage.window.views.calendar:openRaidTab("report")
end, 10)

-- The form of a new event with a dungeon chosen, also for who cannot create one
-- in the guild.
add("scenes", "eventForm", function(stage)
    function stage.core.calendar.canCreate()
        return true
    end
    stage:openPage("calendar")
    stage.window.views.calendar:plan("maraudon")
end)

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
-- A roster of `content` with the invented members in it, four who ask to come in and, when
-- `inside`, the player too. Each one with some evenings; the third one has said nothing.
local function fillRoster(stage, at, content, inside, back)
    local Week, Codec = addon.RosterWeek, addon.RosterWire
    local data, roles = stage.core.raidRoster:data(true), { "T", "H", "D", "DT", "D", "H", "D" }
    local today = Week.today(at)
    local id = Codec.id(at - back * 3600, stage.guests[1])
    local roster = {
        id = id,
        changed = at - 3600,
        content = content,
        name = addon.RosterPage.contentName(stage.core, content),
        seats = addon.RaidRoster.usualSeats(content),
        leads = { stage.guests[1], stage.guests[2] },
        state = "o",
        decisions = {},
        asks = {},
        gone = {},
    }
    data.rosters[id] = roster
    for index = 1, 12 do
        local guid = stage.guests[index]
        local word = data.words[guid]
        if not word then
            word = Week.new()
            word.changed, word.week, word.roles = at - index, 0, roles[index % #roles + 1]
            word.rosters = {}
            if index % 3 ~= 0 then
                word.usual = index % 2 == 0 and 112 or 48
                if index % 5 ~= 0 then
                    Week.confirm(word, today)
                end
            end
            data.words[guid] = word
        end
        if index > 8 then
            word.rosters[id] = { left = 0, asked = at - 1800 }
        else
            roster.decisions[guid] = { at = at - 1800, inside = true, role = word.roles:sub(1, 1) }
        end
    end
    if inside then
        roster.decisions[me(stage)] = { at = at - 1800, inside = true }
    end
    return roster
end

-- What an invented member says of its accesses and of its raids of the week: some have
-- the amulet, some are on the way and every fifth one has already been to Onyxia.
local function entryOf(stage, index, at)
    local access = {}
    for place, key in ipairs(addon.Guides.accesses) do
        local guide = addon.Guides.of(stage.core):read(addon.Guides.id("access", key))
        local total = guide and guide.total or 0
        if total > 0 then
            local has = (index + place) % 3 == 0
            local done = has and total or (index + place) % math.min(4, total)
            access[key] = { done = done, total = total, step = has and 0 or done + 1, has = has }
        end
    end
    local weeks = {}
    if index % 5 == 0 then
        weeks.onyxiasLair = { til = at + 6 * 86400, down = 1 }
    end
    return { access = access, weeks = weeks }
end

-- The profiles of the invented guild with their accesses; the player's is read from the
-- real character. The last ones have an earlier version: nothing is known of them.
local function entries(stage, silent)
    local at, own = clock(stage), me(stage)
    profiles(stage, function(index, member)
        local entry = member.guid == own and addon.EntryShare.read(stage.core, nil, at)
            or index <= #stage.guests - (silent or 0) and entryOf(stage, index, at)
            or nil
        return { combat = { observedAt = at, entry = entry }, equipment = {} }
    end)
end

-- The accesses with who else is on the way to each and who has the key.
add("scenes", "accesses", function(stage)
    entries(stage)
    stage:openPage("rewardAccess", "onyxia")
end, 16)

-- No raid in the calendar: two rosters, who asks to come in and the best evenings.
add("scenes", "raidRoster", function(stage)
    local at = clock(stage)
    entries(stage)
    local first = fillRoster(stage, at, "barrowDeeps", false, 48)
    fillRoster(stage, at, "onyxiasLair", false, 24)
    stage:openPage("goals", first.id)
end, 12)

-- No roster yet: the page of who makes the first one.
add("scenes", "raidRosterNone", function(stage)
    stage:openPage("goals")
end, 12)

-- A new roster, and the word that one is in it.
add("notices", "rosterNew", function(stage)
    local roster = fillRoster(stage, clock(stage), "barrowDeeps", false, 0)
    stage.core:notify("noticeRosterNew", false, roster.name, roster.id, "goals", roster.id)
end, 12)

add("notices", "rosterIn", function(stage)
    local roster = fillRoster(stage, clock(stage), "barrowDeeps", true, 1)
    stage.core:notify("noticeRosterIn", false, roster.name, roster.id, "goals", roster.id)
end, 12)

add("scenes", "raidSquad", function(stage)
    local at = clock(stage)
    fillRoster(stage, at, "onyxiasLair", true, 24)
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
    -- Who can enter: some without the amulet, two already in with others.
    entries(stage, 2)
    local record = calendarEvent(stage, 1, at + 4 * 86400, {
        kind = "raid",
        title = "Onyxia's Lair",
        location = "Onyxia's Lair",
        duration = 120,
        capacity = addon.CalendarEvent.raidSizes[#addon.CalendarEvent.raidSizes],
        tanks = 2,
        healers = 5,
    })
    answer(stage, record, { "CT", "CT", "CH", "CH", "CH", "CD", "CD", "CD", "CD", "CD", "CD", "CD" })
    function stage.core.policy.displayModerates()
        return true
    end
    stage:openPage("goals", "onyxiasLair")
end, 16)

-- The guides of the game's events, also out of their season.
add("scenes", "worldEvents", function(stage)
    stage:openPage("worldEvents")
end)
