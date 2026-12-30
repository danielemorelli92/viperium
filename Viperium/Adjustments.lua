local _, addon = ...
-- What the addon administrator and the guild leader decide by hand in a race
-- or a tournament (owner, 2026-12-25): points and Scaglie given or taken, and
-- members enrolled or put out without asking them. Each decision is a record
-- of its own, beside the ledger of the race, so it needs neither the organizer
-- nor an open race. It is never changed: the opposite one undoes it.
--
-- Records are taken only from those two, whoever wrote them first, and they
-- alone hand them to who was away. Saved as `guild.adjustments`, id -> row:
--   { id, kind = "C"/"T", key, target, actor, at, points, scaglie, reason,
--     title, op = "J"/"Q" for an enrolment, team, revision }
--
-- Scaglie outside every event (owner, 2026-12-26) are records of kind "C" on
-- a race that never exists: the key of who decides with an id of all zeros.
-- Versions that do not know them count those Scaglie all the same.
local Record, Model = addon.RecordWire, addon.CompetitionModel
local Adjustments = {}
Adjustments.__index = Adjustments
addon.Adjustments = Adjustments

Adjustments.kinds = { C = true, T = true }
Adjustments.limit = 2000
Adjustments.maximumPoints, Adjustments.maximumScaglie = 1000000, 100000
-- Bytes of records in one packet, and seconds before the same member is told
-- again what there is when nothing changed.
Adjustments.packetSize, Adjustments.replyEvery = 2400, 120

-- Where the records are saved, and the letters of the recovery.
Adjustments.field, Adjustments.summaryLead, Adjustments.requestLead = "adjustments", "S", "O"

local int, max = addon.isInteger, 4294967295
local noRace = ("0"):rep(16)

--- Whether a record of `kind` and `key` belongs to no race or tournament.
function Adjustments.direct(kind, key)
    return kind == "C" and type(key) == "string" and key:sub(-17) == ":" .. noRace
end

function Adjustments.new(competitions)
    return setmetatable(
        { competitions = competitions, core = competitions.core, replies = {}, served = {}, pulls = {} },
        Adjustments
    )
end

function Adjustments:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild[self.field]) ~= "table" and create then
        guild[self.field] = {}
    end
    return type(guild[self.field]) == "table" and guild[self.field] or nil
end

--- Whether `actor` may decide by hand: the administrator or the guild leader.
function Adjustments:allows(actor)
    return addon.Permissions.adjusts(self.core.roster, actor)
end

--- The key of what this character gives outside every event.
function Adjustments:directKey()
    return self.core.character .. ":" .. noRace
end

--- Whether the pages show the action; follows the role preview.
function Adjustments:canAdjust()
    return self.competitions:ready() and self.core.policy:displayAdjusts()
end

local function older(a, b)
    return a.at < b.at or (a.at == b.at and a.id < b.id)
end

--- The records of a race or a tournament, the oldest first.
function Adjustments.of(guild, kind, key)
    local rows = {}
    for _, row in pairs(guild and guild.adjustments or {}) do
        if row.kind == kind and row.key == key then
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, older)
    return rows
end

--- Whether the points of a record are in the total of a closed race: always
--- when given after the closing, otherwise only to who was in the race.
function Adjustments.counts(result, row)
    return row.points ~= 0
        and (
            row.at > result.at
            or (type(result.participants) == "table" and result.participants[row.target] ~= nil)
        )
end

-- Adds up the points given until `closed`, which are part of the standings,
-- and those given later, which change the total but neither places nor prizes.
local function sums(rows, closed)
    local before, after
    for _, row in ipairs(rows) do
        if row.points ~= 0 then
            local late = closed and row.at > closed
            local own = late and (after or {}) or before or {}
            own[row.target] = (own[row.target] or 0) + row.points
            if late then
                after = own
            else
                before = own
            end
        end
    end
    return before, after
end

-- Applies the last enrolment decided for a member of a race. It has the same
-- time and revision for everybody, because the seal carries a digest of them.
local function enrol(record, rows)
    local event, latest = record.event, {}
    for _, row in ipairs(rows) do
        if row.op then
            latest[row.target] = row
        end
    end
    for target, row in pairs(latest) do
        local player = record.players[target]
        record.departed = record.departed or {}
        local departed = record.departed[target]
        if row.op == "Q" then
            if player or not (departed and departed.forced) then
                record.players[target] = nil
                record.departed[target] = {
                    at = row.at,
                    revision = math.max(
                        row.revision,
                        player and player.revision or 0,
                        departed and departed.revision or 0
                    ),
                    team = player and player.team or (departed and departed.team),
                    forced = true,
                }
            end
        elseif
            (player == nil or player.revision <= row.revision)
            and not (departed and not departed.forced and departed.revision > row.revision)
            and row.at < Model.finish(event)
            and int(row.team, event.teams > 0 and 1 or 0, event.teams)
            and (player or addon.count(record.players) < Model.maximumPlayers)
        then
            record.players[target] = { team = row.team, at = row.at, revision = row.revision }
            record.departed[target] = nil
        end
    end
end

--- Brings a race or a tournament this client holds up to date with its
--- records. `enrolments` also applies who was enrolled or put out.
function Adjustments:apply(kind, key, enrolments)
    local guild = self.core.guild
    local record = guild
        and (kind == "C" and guild.competitions or kind == "T" and guild.tournaments or {})[key]
    if not record then
        return
    end
    local rows = guild.adjustments and next(guild.adjustments) and Adjustments.of(guild, kind, key) or {}
    if kind == "C" then
        record.adjusted, record.adjustedLater = sums(rows, record.seal and record.seal.at)
        if enrolments and not record.seal and not record.cancelled then
            enrol(record, rows)
        end
        return
    end
    local closed = record.header.closed
    local points, later = sums(rows, closed)
    local out, enrolled
    for _, row in ipairs(rows) do
        if row.op and not (closed and row.at > closed) then
            out, enrolled = out or {}, enrolled or {}
            out[row.target] = row.op == "Q" or nil
            enrolled[row.target] = row.op == "J" or nil
        end
    end
    record.adjusted = #rows > 0 and { points = points, later = later, out = out, enrolled = enrolled } or nil
end

-- Wire: "B" and 13 fields for each record; "-" for what a record has not.
local fieldCount = 13

function Adjustments.encodeRow(row)
    return table.concat({
        row.kind,
        row.key,
        row.id,
        row.target,
        row.actor,
        row.at,
        row.points,
        row.scaglie,
        row.op or "-",
        row.team or "-",
        row.revision or "-",
        Record.escape(row.title),
        Record.escape(row.reason),
    }, "|")
end

function Adjustments.encode(rows)
    local parts = { "B" }
    for index, row in ipairs(rows) do
        parts[index + 1] = Adjustments.encodeRow(row)
    end
    return Record.frames(table.concat(parts, "|"), addon.CompetitionWire.maxParts)
end

local function signed(text, limit)
    local value = #text <= 9 and text:match("^%-?%d+$") and tonumber(text)
    return int(value, -limit, limit) and value or nil
end

function Adjustments.decode(body, now)
    local f, rows = addon.fields(body, "|"), {}
    if #f == 1 or (#f - 1) % fieldCount ~= 0 then
        return nil
    end
    local text = addon.CalendarEvent.validText
    for first = 1, #f - 1, fieldCount do
        local op = f[first + 9]
        local row = {
            kind = f[first + 1],
            key = f[first + 2],
            id = f[first + 3],
            target = f[first + 4],
            actor = f[first + 5],
            at = Record.number(f[first + 6]),
            points = signed(f[first + 7], Adjustments.maximumPoints),
            scaglie = signed(f[first + 8], Adjustments.maximumScaglie),
            op = op ~= "-" and op or nil,
            team = Record.number(f[first + 10]),
            revision = Record.number(f[first + 11]),
            title = Record.unescape(f[first + 12]),
            reason = Record.unescape(f[first + 13]),
        }
        if
            not Adjustments.kinds[row.kind]
            or not addon.TournamentModel.source(row.key)
            or not addon.isHex(row.id, 16)
            or not addon.isGUID(row.target)
            or not addon.isGUID(row.actor)
            or not int(row.at, 1, now + 120)
            or not row.points
            or not row.scaglie
            or not text(row.title, 1, 60)
            or not text(row.reason, 1, 120)
            or (row.op and row.op ~= "J" and row.op ~= "Q")
            or (row.op ~= nil) ~= (row.revision ~= nil)
            or (row.op ~= nil) ~= (row.team ~= nil)
            or (row.op and (row.points ~= 0 or row.scaglie ~= 0))
            or (row.op and (not int(row.team, 0, 4) or not int(row.revision, 1, max)))
            or (not row.op and row.points == 0 and row.scaglie == 0)
            or (Adjustments.direct(row.kind, row.key) and (row.op ~= nil or row.points ~= 0))
        then
            return nil
        end
        rows[#rows + 1] = row
    end
    return { packet = "B", rows = rows }
end

-- A cancelled race gives nothing, and a deleted one is gone.
function Adjustments:refuses(row)
    if Adjustments.direct(row.kind, row.key) then
        return false
    end
    local record = row.kind == "C" and (self.core.guild.competitions or {})[row.key]
    return self.competitions.removals:has(row.kind, row.key) or (record and record.cancelled ~= nil) or false
end

-- Tells the member what was decided for them.
function Adjustments:notify(row)
    local core = self.core
    local at = core.platform:serverTime() or row.at
    if row.at < at - addon.Scaglie.recent then
        return
    end
    local function concerns(guid)
        return guid == row.target
    end
    local page = row.kind == "T" and "tournaments" or "competitions"
    if row.op then
        local key = row.op == "J" and "noticeCompetitionEnrolled" or "noticeCompetitionExpelled"
        core:notifyCharacters(row.actor, concerns, key, row.title, row.id, page, row.key, row.at)
    elseif row.points > 0 then
        local key = "noticeCompetitionPoints"
        core:notifyCharacters(row.actor, concerns, key, row.title, row.id, page, row.key, row.at, row.points)
    end
end

-- An organizer passes an enrolment on in its own name: versions before 3.10
-- take it only from the organizer.
function Adjustments:relayEnrolment(row)
    local record = row.op and row.kind == "C" and self.competitions:get(row.key)
    if not record or record.event.owner ~= self.core.character or record.seal then
        return
    end
    local Codec, frame = addon.CompetitionWire, nil
    local player, departed = record.players[row.target], (record.departed or {})[row.target]
    if row.op == "J" and player then
        frame = Codec.action(
            "P",
            record.event,
            ("%s|%d|%d|%d"):format(row.target, player.team, player.at, player.revision)
        )
    elseif row.op == "Q" and departed then
        frame =
            Codec.action("Q", record.event, ("%s|%d|%d"):format(row.target, departed.at, departed.revision))
    end
    if frame then
        self.competitions.transport:enqueue({ frame })
    end
end

function Adjustments:store(row)
    local core, competitions = self.core, self.competitions
    self:data(true)[row.id] = row
    self:apply(row.kind, row.key, row.op ~= nil)
    core.guild.pointTotals = nil
    if row.kind == "C" then
        local record = (core.guild.competitions or {})[row.key]
        if record and record.seal and row.points ~= 0 and row.at <= record.seal.at then
            competitions:restoreOutcome(record)
        end
        competitions.history = nil
    end
    self:relayEnrolment(row)
    self:notify(row)
end

--- Takes the records sent by `actor`, live or in answer to a request.
function Adjustments:accept(packet, actor, channel)
    if not self.competitions:ready() or not self:allows(actor) then
        return false
    end
    local rows, accepted, scaglie = self:data(true), false, false
    local size = addon.count(rows)
    for _, row in ipairs(packet.rows) do
        if not rows[row.id] and size < Adjustments.limit and not self:refuses(row) then
            self:store(row)
            size, accepted = size + 1, true
            scaglie = scaglie or row.scaglie ~= 0
        end
    end
    if accepted then
        self.sum = nil
        if scaglie then
            addon.Scaglie.notify(self.core)
        end
        addon.AwardLog.touch(self.core)
    end
    if channel == "WHISPER" then
        self:pulled(actor, #packet.rows)
    end
    return accepted
end

--- Drops the records of a race that was cancelled or deleted.
function Adjustments:erase(kind, key)
    local rows = self:data() or {}
    for id, row in pairs(rows) do
        if row.kind == kind and row.key == key then
            rows[id], self.sum = nil, nil
        end
    end
end

-- Recovery. Who may adjust tells a member that comes back how many records
-- there are and a sum of their ids; a member with a different sum asks for
-- them, the newest first, one packet at a time.

--- "<count>|<sum>" of the records held.
function Adjustments:summary()
    if not self.sum or self.sumOf ~= self.core.guild then
        local total, first, second = 0, 0, 0
        for id in pairs(self:data() or {}) do
            total = total + 1
            first = (first + tonumber(id:sub(1, 8), 16)) % 4294967296
            second = (second + tonumber(id:sub(9), 16)) % 4294967296
        end
        self.sum, self.sumOf = ("%d|%08x%08x"):format(total, first, second), self.core.guild
    end
    return self.sum
end

--- Tells `recipient`, who just came back, what there is.
function Adjustments:recover(recipient, now)
    local core, transport = self.core, self.competitions.transport
    if not next(self:data() or {}) or not self:allows(core.character) or #transport.queue >= 60 then
        return
    end
    local summary, last = self:summary(), self.replies[recipient]
    if last and last.summary == summary and now < last.untilAt then
        return
    end
    if transport:enqueue({ self.summaryLead .. "|" .. summary }, recipient) then
        self.replies[recipient] = { summary = summary, untilAt = now + Adjustments.replyEvery }
    end
end

function Adjustments:request(actor)
    local pull = self.pulls[actor]
    self.competitions.transport:enqueue({ self.requestLead .. "|" .. pull.offset }, actor)
end

--- A summary ("S") from who may adjust, or a request ("O") for the records.
function Adjustments:exchange(lead, row, actor, now, channel)
    if channel ~= "WHISPER" or not now or not self.competitions:ready() then
        return false
    end
    if lead == self.summaryLead then
        if not self:allows(actor) or row.count == 0 or row.summary == self:summary() then
            return false
        end
        self.pulls[actor] = { offset = 0, count = row.count, summary = row.summary }
        self:request(actor)
        return true
    end
    local transport, served = self.competitions.transport, self.served[actor]
    if
        not self:allows(self.core.character)
        or #transport.queue >= 60
        or (served and now < served.untilAt and row.offset <= served.offset)
    then
        return false
    end
    local rows, part, bytes = {}, {}, 0
    for _, own in pairs(self:data() or {}) do
        rows[#rows + 1] = own
    end
    table.sort(rows, function(a, b)
        return older(b, a)
    end)
    for index = row.offset + 1, #rows do
        bytes = bytes + #self.encodeRow(rows[index]) + 1
        if part[1] and bytes > Adjustments.packetSize then
            break
        end
        part[#part + 1] = rows[index]
    end
    if #part == 0 or not transport:enqueue(self.encode(part), actor) then
        return false
    end
    -- The same part is not sent again at once.
    self.served[actor] = { offset = row.offset, untilAt = now + 30 }
    return true
end

function Adjustments:pulled(actor, received)
    local pull = self.pulls[actor]
    if not pull then
        return
    end
    pull.offset = pull.offset + received
    if pull.offset >= pull.count or pull.summary == self:summary() then
        self.pulls[actor] = nil
    else
        self:request(actor)
    end
end

-- Decisions -----------------------------------------------------------------

--- The race or the tournament: { title, record, result, closed }, or nil.
--- Outside every event it has only the title and `direct`.
function Adjustments:subject(kind, key)
    local competitions, guild = self.competitions, self.core.guild
    if not competitions:ready() or not guild then
        return nil
    end
    if Adjustments.direct(kind, key) then
        return { title = addon.L.adjustDirectTitle, direct = true }
    end
    if kind == "T" then
        local record = competitions.tournaments:get(key)
        return record and { title = record.header.title, record = record, closed = record.header.closed }
    end
    local record, result = (guild.competitions or {})[key], (guild.competitionResults or {})[key]
    if (record and record.cancelled) or (result and result.hidden ~= false) or not (record or result) then
        return nil
    end
    return {
        title = record and record.event.title or result.title or addon.L.competitionHistoricTitle,
        record = record,
        result = result,
        closed = record and record.seal and record.seal.at or (result and result.at),
    }
end

--- Points of the members in a closed race, and whether they come from the
--- entries; nil when this client never had them.
function Adjustments.racePoints(guild, key, result)
    local prices, change = addon.CompetitionPrices.of(guild, key)
    local rows, points = (guild.pointLedger or {})[key], nil
    local entries = type(rows) == "table" and (change or not result.tournamentScores)
    if entries then
        points = Model.tally(result, rows, function(_, entry)
            return addon.CompetitionPrices.worth(prices, entry)
        end)
    else
        change = nil
        if result.tournamentScores then
            points = addon.copy(result.tournamentScores)
        end
    end
    local known = points ~= nil
    for _, row in ipairs(guild.adjustments and Adjustments.of(guild, "C", key) or {}) do
        -- The sealed totals already have what was given before the closing.
        if Adjustments.counts(result, row) and (entries or not known or row.at > result.at) then
            points = points or {}
            points[row.target] = (points[row.target] or 0) + row.points
        end
    end
    return points, change, known
end

--- What a member has: points in the race or tournament, nil when this client
--- cannot see them, and Scaglie in all (`balances` of Scaglie.ledger, from who
--- has just read them).
function Adjustments:held(kind, key, target, balances)
    local guild, subject = self.core.guild, self:subject(kind, key)
    balances = balances or select(2, addon.Scaglie.ledger(guild))
    local points
    if subject and kind == "T" then
        points = 0
        for _, row in ipairs(self.competitions.tournaments:standings(subject.record)) do
            points = row.guid == target and row.total or points
        end
    elseif subject and subject.result then
        local totals = Adjustments.racePoints(guild, key, subject.result)
        points = totals and (totals[target] or 0)
    elseif subject and subject.record and self.competitions:canSeeScores(subject.record) then
        points = Model.totals(subject.record)[target] or 0
    end
    return points, balances[target] or 0
end

function Adjustments:send(rows)
    local transport = self.competitions.transport
    if not transport.outbox:canEnqueue(#rows) then
        return "syncQueueFull"
    end
    if addon.count(self:data() or {}) + #rows > Adjustments.limit then
        return "adjustLimit"
    end
    self:accept({ rows = rows }, self.core.character, "GUILD")
    for _, row in ipairs(rows) do
        transport:enqueue(Adjustments.encode({ row }))
    end
    if addon.DebugLog then
        addon.DebugLog.event("competition_adjusted")
    end
    return "adjustSaved"
end

function Adjustments:row(kind, key, title, target, reason, at)
    return {
        kind = kind,
        key = key,
        id = self.competitions:id(),
        target = target,
        actor = self.core.character,
        at = at,
        points = 0,
        scaglie = 0,
        title = title,
        reason = reason,
    }
end

-- What every decision needs; returns the subject and the time, or a refusal.
function Adjustments:prepare(kind, key, target, reason)
    local at, subject = self.core.platform:serverTime(), self:subject(kind, key)
    if not at or not subject or not self:allows(self.core.character) then
        return nil, "competitionDenied"
    elseif not self.core.roster.members[target] then
        return nil, "adjustMember"
    elseif not addon.CalendarEvent.validText(reason, 1, 120) then
        return nil, "adjustReason"
    end
    return subject, at
end

--- Gives (or, with negative numbers, takes) points and Scaglie. Nobody can be
--- left with less than nothing.
function Adjustments:award(kind, key, target, points, scaglie, reason)
    local subject, at = self:prepare(kind, key, target, reason)
    if not subject then
        return at
    end
    if
        not int(points, -Adjustments.maximumPoints, Adjustments.maximumPoints)
        or not int(scaglie, -Adjustments.maximumScaglie, Adjustments.maximumScaglie)
        or (points == 0 and scaglie == 0)
        or (subject.direct and points ~= 0)
    then
        return subject.direct and "adjustScaglieAmount" or "adjustAmount"
    end
    if points ~= 0 and kind == "C" and not subject.closed and not subject.record.players[target] then
        return "adjustNotEnrolled"
    end
    if points ~= 0 and kind == "T" and ((subject.record.adjusted or {}).out or {})[target] then
        return "adjustNotEnrolled"
    end
    if points < 0 or scaglie < 0 then
        local ownPoints, ownScaglie = self:held(kind, key, target)
        if points < 0 and not ownPoints then
            return "adjustHidden"
        elseif (points < 0 and -points > ownPoints) or (scaglie < 0 and -scaglie > ownScaglie) then
            return "adjustTooMuch"
        end
    end
    local row = self:row(kind, key, subject.title, target, reason, at)
    row.points, row.scaglie = points, scaglie
    return self:send({ row })
end

-- Why a member cannot be enrolled or put out, or nil. A member is in a
-- tournament with an enrolment or points in one of its races.
function Adjustments:enrolmentRefusal(op, kind, record, target)
    local inside, missing
    if kind == "C" then
        inside = record.players[target] ~= nil
        missing = not inside
    else
        local tournaments, adjusted = self.competitions.tournaments, record.adjusted or {}
        if not (adjusted.out or {})[target] then
            inside = (adjusted.enrolled or {})[target] or tournaments:enlists(record, target)
        end
        missing = not inside
        for _, live in pairs(tournaments:openRaces(record)) do
            missing = missing or live.players[target] == nil
        end
    end
    if op == "J" then
        return not missing and "adjustAlreadyIn" or nil
    end
    return not inside and "adjustAlreadyOut" or nil
end

local function smallestTeam(record)
    local sizes, best = {}, 1
    for _, player in pairs(record.players) do
        sizes[player.team] = (sizes[player.team] or 0) + 1
    end
    for team = 2, record.event.teams do
        if (sizes[team] or 0) < (sizes[best] or 0) then
            best = team
        end
    end
    return record.event.teams > 0 and best or 0
end

--- Whether members can still be enrolled ("J") or put out ("Q"): of a race
--- until its end, and out of it until it is closed.
function Adjustments.open(subject, kind, op, at)
    if not subject or subject.closed or subject.direct then
        return false
    end
    return kind == "T" or op == "Q" or at < Model.finish(subject.record.event)
end

function Adjustments:enrolment(op, kind, key, title, target, reason, at, record, team)
    local row = self:row(kind, key, title, target, reason, at)
    local player = kind == "C" and record.players[target]
    local departed = kind == "C" and (record.departed or {})[target]
    row.op, row.team = op, team or 0
    row.revision = math.max(player and player.revision or 0, departed and departed.revision or 0) + 1
    return row
end

--- Enrols a member, or puts one out, without their consent. For a tournament
--- it does so in each of its races still open too.
function Adjustments:enrol(op, kind, key, target, team, reason)
    local subject, at = self:prepare(kind, key, target, reason)
    if not subject then
        return at
    end
    if not Adjustments.open(subject, kind, op, at) then
        return "adjustEnrolmentClosed"
    end
    local record = subject.record
    local refusal = self:enrolmentRefusal(op, kind, record, target)
    if refusal then
        return refusal
    end
    if kind == "C" then
        if op == "J" and not int(team, record.event.teams > 0 and 1 or 0, record.event.teams) then
            return "adjustTeam"
        elseif op == "J" and addon.count(record.players) >= Model.maximumPlayers then
            return "adjustLimit"
        end
        return self:send({
            self:enrolment(op, kind, key, subject.title, target, reason, at, record, op == "J" and team or 0),
        })
    end
    local rows = { self:enrolment(op, kind, key, subject.title, target, reason, at) }
    for source, live in pairs(self.competitions.tournaments:openRaces(record)) do
        local race = self:subject("C", source)
        if
            race
            and Adjustments.open(race, "C", op, at)
            and (live.players[target] ~= nil) ~= (op == "J")
            and (op == "Q" or addon.count(live.players) < Model.maximumPlayers)
        then
            local place = op == "J" and smallestTeam(live) or 0
            rows[#rows + 1] = self:enrolment(op, "C", source, race.title, target, reason, at, live, place)
        end
    end
    return self:send(rows)
end
