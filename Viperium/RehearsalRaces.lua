local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local texts, Race = L.rehearsalTexts, addon.CompetitionModel
local add, clock, me, identifier = Cases.add, Cases.clock, Cases.me, Cases.identifier
local race, enrol, points = Cases.race, Cases.enrol, Cases.points

-- Rehearsals of races and tournaments: the race window, the notices of results,
-- decisions and Scaglie, and the pages of single races and of Registro.

add("notices", "raceNew", function(stage)
    local record, key = race(stage, 1, { start = clock(stage) + 3600, created = clock(stage) })
    stage.core.competitions:data()[key] = nil
    record.event.packet = "E"
    stage.core.competitions:acceptSnapshot(record.event, record.event.owner, clock(stage), "GUILD")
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
