local _, addon = ...
-- How every character got their points and Scaglie, for the addon
-- administrator (owner, 2026-12-24). Results and prizes stay derived from the
-- races, so a deleted race takes them away without a trace; this log keeps one
-- line for each credit, correction and withdrawal, with what the race said
-- about them. The sum of a character's lines is always their balance.
--
-- It is written only on an installation where the administrator has signed in,
-- and nothing of it is ever sent. Saved as `guild.awardLog`:
--   names  GUID -> name, kept for who leaves the guild
--   races  "c:<key>" or "t:<key>" -> { kind, key, title, owner, at, by, late,
--          reason, tie, steps, kept, removed }
--   steps  { what, at, by, late, cause, rows = GUID -> { points, Scaglie, place } }
--          where points and Scaglie are what the step added or took away.
--          What was decided by hand has `hand` = the record of Adjustments.lua;
--          its `rows` leave out points that count only once the race is closed
--          or that are of a tournament, and `uncounted` says so.
local AwardLog = {}
AwardLog.__index = AwardLog
addon.AwardLog = AwardLog

local Scaglie = addon.Scaglie

-- Seconds after a change, and after signing in, before the log is updated.
AwardLog.delay, AwardLog.firstDelay = 3, 15
-- A record that arrives later than this after it was made may come from a
-- member who only passed it on, so its sender is not named as its author.
AwardLog.lateAfter = 600

-- The invented guild of a rehearsal shows the page to who runs it.
local function administers(core)
    return core.rehearsal == true or addon.Permissions.isAdministrator(core.roster, core.character)
end

function AwardLog.new(core)
    return setmetatable({ core = core, serial = 0 }, AwardLog)
end

function AwardLog:reset()
    self.guild, self.due, self.synced = nil, nil, nil
    self.serial = self.serial + 1
end

--- Whether this character may read the log.
function AwardLog:canView()
    local core = self.core
    return core:verified() and administers(core)
end

--- The saved log; nil on an installation that does not keep one.
function AwardLog:data()
    local core = self.core
    local guild = core.guild
    if not guild then
        return nil
    end
    local log = guild.awardLog
    if type(log) ~= "table" or type(log.races) ~= "table" or type(log.names) ~= "table" then
        if not administers(core) then
            return nil
        end
        log = { names = {}, races = {} }
        guild.awardLog = log
    end
    return log
end

--- Something that gives or takes points or Scaglie changed.
function AwardLog.touch(core)
    local self = core.awardLog
    local now = self and core.platform:time()
    if now then
        self.due = math.min(self.due or math.huge, now + AwardLog.delay)
    end
end

function AwardLog:tick(now)
    local guild = self.core.guild
    if self.guild ~= guild then
        self.guild, self.due, self.synced = guild, now + AwardLog.firstDelay, nil
    end
    if self.due and now >= self.due then
        self:sync()
    end
end

--- Brings the log up to date for the page, only when something changed.
function AwardLog:update()
    if self.due or not self.synced then
        self:sync()
    end
end

function AwardLog:remember(log, guid)
    local member = guid and self.core.roster and self.core.roster.members[guid]
    if member then
        log.names[guid] = member.target or member.name
    end
end

--- The name of a character, also after they left the guild, or nil.
function AwardLog:name(guid)
    local member = self.core.roster and self.core.roster.members[guid]
    local log = self:data()
    return member and (member.target or member.name) or (log and log.names[guid]) or nil
end

local function racePlaces(result, points)
    if result.tournamentPlaces then
        return result.tournamentPlaces
    end
    local order, places = {}, {}
    for guid, total in pairs(points) do
        if total > 0 then
            order[#order + 1] = guid
        end
    end
    table.sort(order, function(a, b)
        return points[a] > points[b]
    end)
    for index, guid in ipairs(order) do
        local above = order[index - 1]
        places[guid] = above and points[above] == points[guid] and places[above] or index
    end
    return places
end

-- What every race gives now: id -> { source, rows, change }. A closed
-- tournament whose stages are still on their way is only `pending`; a race
-- not closed yet is here, `open`, only for what was decided by hand.
local function current(guild)
    local races = {}
    for key, result in pairs(guild.competitionResults or {}) do
        if result.hidden == false then
            local points, change, known = addon.Adjustments.racePoints(guild, key, result)
            local rows = {}
            for guid, total in pairs(points or {}) do
                if total ~= 0 then
                    rows[guid] = { total, 0 }
                end
            end
            races["c:" .. key] = {
                kind = "competition",
                key = key,
                result = result,
                rows = rows,
                change = change,
                points = points,
                pointless = not known or nil,
            }
        end
    end
    for key, record in pairs(guild.tournaments or {}) do
        local header = record.header
        if header.closed then
            local _, complete = addon.TournamentModel.stages(record, header.first, header.finish)
            races["t:" .. key] =
                { kind = "tournament", key = key, record = record, rows = {}, pending = not complete }
        end
    end
    for _, race in ipairs((Scaglie.ledger(guild))) do
        local row = races[race.id]
        if not race.adjustment then
            for guid, award in pairs(race.awards) do
                local own = row.rows[guid] or { 0, 0 }
                own[2], own[3] = award.amount, award.place
                row.rows[guid] = own
            end
        end
    end
    for _, hand in pairs(guild.adjustments or {}) do
        local id = (hand.kind == "C" and "c:" or "t:") .. hand.key
        local race = races[id]
        if not race then
            race = {
                kind = hand.kind == "C" and "competition" or "tournament",
                key = hand.key,
                rows = {},
                open = true,
            }
            races[id] = race
        end
        race.hands = race.hands or {}
        race.hands[#race.hands + 1] = hand
        if hand.scaglie ~= 0 then
            local own = race.rows[hand.target] or { 0, 0 }
            own[2] = own[2] + hand.scaglie
            race.rows[hand.target] = own
        end
    end
    return races
end

--- What the steps of a race add up to: GUID -> { points, Scaglie }.
local function logged(race)
    local sums = {}
    for _, step in ipairs(race.steps) do
        for guid, row in pairs(step.rows) do
            local own = sums[guid] or { 0, 0 }
            own[1], own[2] = own[1] + row[1], own[2] + row[2]
            sums[guid] = own
        end
    end
    return sums
end

local function difference(before, after)
    local rows, any, empty = {}, false, true
    for guid, own in pairs(after) do
        local old = before[guid]
        local points, amount = own[1] - (old and old[1] or 0), own[2] - (old and old[2] or 0)
        if points ~= 0 or amount ~= 0 then
            rows[guid], any = { points, amount, own[3] }, true
        end
    end
    for guid, old in pairs(before) do
        if old[1] ~= 0 or old[2] ~= 0 then
            empty = false
            if not after[guid] then
                rows[guid], any = { -old[1], -old[2] }, true
            end
        end
    end
    return any and rows or nil, empty
end

-- The lines of what was decided by hand and is not in the log yet.
local function hands(race, seen, added)
    local logs, awarded = {}, false
    for _, step in ipairs(race.steps) do
        if step.hand then
            logs[step.hand.id] = true
        else
            awarded = true
        end
    end
    table.sort(seen.hands, function(a, b)
        return a.at < b.at or (a.at == b.at and a.id < b.id)
    end)
    for _, hand in ipairs(seen.hands) do
        if not logs[hand.id] then
            local result = seen.result
            -- Before the closing they are part of the result, and in its line.
            local counted = result
                and addon.Adjustments.counts(result, hand)
                and (awarded or hand.at > result.at)
            local step = {
                what = hand.op == "J" and "enrolled"
                    or hand.op == "Q" and "expelled"
                    or (hand.points < 0 or hand.scaglie < 0) and (hand.points > 0 or hand.scaglie > 0) and "adjusted"
                    or (hand.points < 0 or hand.scaglie < 0) and "taken"
                    or "given",
                at = hand.at,
                by = hand.actor,
                hand = addon.copy(hand),
                uncounted = hand.points ~= 0 and not counted or nil,
                rows = { [hand.target] = { counted and hand.points or 0, hand.scaglie } },
            }
            race.title = race.title or hand.title
            race.steps[#race.steps + 1] = step
            added[#added + 1] = { race = race, step = step, written = true }
        end
    end
    return awarded
end

-- Fills in who made and closed the race; what is already known stays.
function AwardLog:describe(guild, race, now, seen)
    if seen.open then
        race.owner = race.owner or addon.TournamentModel.source(race.key)
        return
    end
    local function late(at)
        return race.by == race.owner and race.by ~= self.core.character and now - at > AwardLog.lateAfter
            or nil
    end
    if race.kind == "competition" then
        local result, record = seen.result, (guild.competitions or {})[race.key]
        race.title = race.title or result.title
        race.owner = race.owner or result.owner
        race.at = race.at or result.at
        race.pointless = seen.pointless
        local seal = record and record.seal
        if seal and not race.by then
            race.by, race.tie = seal.actor or race.owner, seal.winner
            race.reason = seal.reason ~= "" and seal.reason or nil
            race.late = late(seal.at)
        end
    else
        local header = seen.record.header
        race.title, race.owner, race.at = header.title, header.owner, race.at or header.closed
        if not race.by then
            race.by = seen.record.editor or header.owner
            race.late = late(header.closed)
        end
    end
end

-- Why a race already in the log gives something else now.
local function explain(guild, race, seen, now, restored)
    if not seen then
        local record = race.kind == "competition" and (guild.competitions or {})[race.key]
        local cancelled = record and record.cancelled
        if race.removed then
            return { what = "removed", at = race.removed.at, by = race.removed.by, late = race.removed.late }
        elseif cancelled then
            return { what = "cancelled", at = cancelled.at, by = cancelled.actor }
        end
        return { what = "withdrawn", at = now }
    elseif restored then
        return { what = "restored", at = now }
    elseif seen.change and seen.change.revision ~= race.revision then
        return { what = "repriced", at = seen.change.at, by = seen.change.actor }
    elseif seen.record and seen.record.header.revision ~= race.revision then
        return { what = "changed", at = now, by = seen.record.editor or seen.record.header.owner }
    end
    return { what = "recount", at = now }
end

--- Compares what the races give now with the log and writes the differences.
function AwardLog:sync()
    local guild, now = self.core.guild, self.core.platform:serverTime()
    local log = now and self:data()
    self.due = nil
    if not log then
        return false
    end
    self.synced = true
    local races, added, cause = current(guild), {}, nil
    for id, seen in pairs(races) do
        local race = log.races[id]
        if seen.hands or (not seen.pending and (race or next(seen.rows))) then
            local step
            local awarded = race ~= nil
            if not race then
                race = { kind = seen.kind, key = seen.key, steps = {} }
                log.races[id] = race
            end
            self:describe(guild, race, now, seen)
            if seen.hands then
                awarded = hands(race, seen, added)
            end
            local rows, empty
            if not seen.pending then
                rows, empty = difference(logged(race), seen.rows)
            end
            if rows and not awarded and not seen.open then
                step = { what = "award", at = race.at, rows = rows }
                cause = race.title
            elseif rows then
                step = explain(guild, race, seen, now, empty)
                step.rows = rows
            end
            race.revision = seen.change and seen.change.revision
                or seen.record and seen.record.header.revision
            if step then
                -- The places without a prize, read only for a new line.
                local places = seen.points and racePlaces(seen.result, seen.points) or {}
                for guid, row in pairs(step.rows) do
                    row[3] = row[3] or places[guid]
                end
                added[#added + 1] = { race = race, step = step }
            end
        end
    end
    for id, race in pairs(log.races) do
        if not races[id] then
            local rows = difference(logged(race), {})
            if rows then
                local step = explain(guild, race, nil, now)
                step.rows, cause = rows, race.title
                added[#added + 1] = { race = race, step = step }
            end
        end
    end
    for _, entry in ipairs(added) do
        local race, step = entry.race, entry.step
        if step.what == "recount" then
            -- A tie is broken by the Scaglie held before the race, so an
            -- earlier race that arrives or goes moves the later ones.
            step.cause = cause
        end
        if not entry.written then
            race.steps[#race.steps + 1] = step
        end
        self:remember(log, race.owner)
        self:remember(log, race.by)
        self:remember(log, step.by)
        for guid in pairs(step.rows) do
            self:remember(log, guid)
        end
    end
    if #added > 0 then
        self.serial = self.serial + 1
    end
    return #added > 0
end

-- Results that a person wrote, and how many the game reported by itself.
local function gatherCompetition(guild, key)
    local rows = (guild.pointLedger or {})[key]
    if type(rows) ~= "table" then
        local record = (guild.competitions or {})[key]
        rows = record and record.seal and record.ledger
    end
    if type(rows) ~= "table" then
        return nil
    end
    local auto, entries = {}, {}
    for _, entry in pairs(rows) do
        if entry.source == "M" or entry.source == "C" then
            entries[#entries + 1] = {
                source = entry.source,
                target = entry.target,
                actor = entry.actor,
                delta = entry.delta,
                at = entry.at,
                sequence = entry.sequence,
                reason = entry.reason,
                opponent = entry.opponent,
            }
        else
            local own = auto[entry.target] or { 0, 0 }
            own[1], own[2] = own[1] + (entry.count or 1), own[2] + entry.delta
            auto[entry.target] = own
        end
    end
    table.sort(entries, function(a, b)
        return a.sequence < b.sequence
    end)
    return { auto = auto, entries = entries }
end

local function gatherTournament(guild, key)
    local record = (guild.tournaments or {})[key]
    if not record then
        return nil
    end
    local Model, stages = addon.TournamentModel, {}
    local header = record.header
    for _, stage in ipairs((Model.stages(record, header.first, header.finish))) do
        if stage.confirmed then
            local points = {}
            for guid, total in pairs((Model.award(header, stage, stage.scores, stage.places))) do
                points[guid] = total ~= 0 and total or nil
            end
            stages[#stages + 1] = { title = stage.title, manual = not stage.source or nil, points = points }
        end
    end
    return { stages = stages }
end

local function gather(guild, race)
    if race.kind == "competition" then
        return gatherCompetition(guild, race.key)
    end
    return gatherTournament(guild, race.key)
end

--- Called just before a race is deleted from the guild: keeps what explains
--- the points it gave, and who deleted it.
function AwardLog:keep(kind, key, actor, at)
    local log = self:data()
    local id = (kind == "C" and "c:" or "t:") .. key
    if not log or (kind ~= "C" and kind ~= "T") then
        return
    end
    if self.due or not log.races[id] then
        self:sync()
    end
    local race = log.races[id]
    if race then
        local now = self.core.platform:serverTime() or at
        race.kept = gather(self.core.guild, race) or race.kept
        for _, entry in ipairs(race.kept and race.kept.entries or {}) do
            self:remember(log, entry.actor)
            self:remember(log, entry.opponent)
        end
        race.removed = {
            at = at,
            by = actor,
            late = actor ~= self.core.character and now - at > AwardLog.lateAfter or nil,
        }
        self:remember(log, actor)
        AwardLog.touch(self.core)
    end
end

--- Every character in the log with what they hold, the richest first:
--- { guid, name, points, scaglie, count }.
function AwardLog:characters()
    local log = self:data()
    if self.list and self.listSerial == self.serial and self.listLog == log then
        return self.list
    end
    local byGuid, list = {}, {}
    for _, race in pairs(log and log.races or {}) do
        for _, step in ipairs(race.steps) do
            for guid, row in pairs(step.rows) do
                local own = byGuid[guid]
                if not own then
                    own = { guid = guid, name = self:name(guid), points = 0, scaglie = 0, count = 0 }
                    byGuid[guid], list[#list + 1] = own, own
                end
                own.points, own.scaglie = own.points + row[1], own.scaglie + row[2]
                own.count = own.count + 1
            end
        end
    end
    table.sort(list, function(a, b)
        if a.scaglie ~= b.scaglie then
            return a.scaglie > b.scaglie
        elseif a.points ~= b.points then
            return a.points > b.points
        end
        return a.guid < b.guid
    end)
    self.list, self.listSerial, self.listLog = list, self.serial, log
    return list
end

--- The lines of a character, newest first, each with the balance after it:
--- { id, race, step, at, points, scaglie, place, totalPoints, totalScaglie }.
function AwardLog:movements(guid)
    local log, rows = self:data(), {}
    for id, race in pairs(log and log.races or {}) do
        for index, step in ipairs(race.steps) do
            local own = step.rows[guid]
            if own then
                rows[#rows + 1] = {
                    id = id,
                    index = index,
                    race = race,
                    step = step,
                    at = step.at,
                    points = own[1],
                    scaglie = own[2],
                    place = own[3],
                }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.at ~= b.at then
            return a.at > b.at
        elseif a.id ~= b.id then
            return a.id > b.id
        end
        return a.index > b.index
    end)
    local points, scaglie = 0, 0
    for index = #rows, 1, -1 do
        local row = rows[index]
        points, scaglie = points + row.points, scaglie + row.scaglie
        row.totalPoints, row.totalScaglie = points, scaglie
    end
    return rows
end

--- Where the result of a character in a race comes from: `auto` { count, sum }
--- read by the game, `entries` written by hand, `stages` of a tournament. Nil
--- when this client never had the results.
function AwardLog:evidence(race, guid)
    local found = race.kept or gather(self.core.guild, race)
    if not found then
        return nil
    end
    local result = { auto = found.auto and found.auto[guid], entries = {}, stages = {}, hands = {} }
    for _, step in ipairs(race.steps) do
        if step.hand and step.uncounted and step.hand.target == guid then
            result.hands[#result.hands + 1] = step.hand
        end
    end
    for _, entry in ipairs(found.entries or {}) do
        if entry.target == guid then
            result.entries[#result.entries + 1] = entry
        end
    end
    for _, stage in ipairs(found.stages or {}) do
        if stage.points[guid] then
            result.stages[#result.stages + 1] =
                { title = stage.title, manual = stage.manual, points = stage.points[guid] }
        end
    end
    return result
end
