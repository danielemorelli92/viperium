local _, addon = ...
-- Scaglie: the guild currency. They are won as place prizes of competitions
-- and tournaments (owner, 2026-12-21) or given by hand (Adjustments.lua). The organizer sets the
-- prize of the first three places; an empty place is worth 0. Every client
-- derives the same ledger from finalized results, so no authority issues or
-- approves balances. The shop (Bottega) is visible but not active.
local Scaglie = { maximum = 10000, places = 3, recent = 7 * 86400 }
addon.Scaglie = Scaglie

local int = addon.isInteger

--- The prizes of the first three places as stored: nil when every place is
--- worth 0, otherwise three integers. `values` may hold nil entries.
function Scaglie.normalize(values)
    if type(values) ~= "table" then
        return nil
    end
    local result, any = {}, false
    for place = 1, Scaglie.places do
        local value = values[place] or 0
        result[place] = value
        any = any or value ~= 0
    end
    return any and result or nil
end

--- Whether a stored prize table is valid: nil, or three integers from 0 to
--- the maximum with at least one place above 0.
function Scaglie.valid(prizes)
    if prizes == nil then
        return true
    end
    if type(prizes) ~= "table" or #prizes ~= Scaglie.places then
        return false
    end
    local any = false
    for place = 1, Scaglie.places do
        if not int(prizes[place], 0, Scaglie.maximum) then
            return false
        end
        any = any or prizes[place] > 0
    end
    return any
end

function Scaglie.same(first, second)
    for place = 1, Scaglie.places do
        if Scaglie.amount(first, place) ~= Scaglie.amount(second, place) then
            return false
        end
    end
    return true
end

function Scaglie.amount(prizes, place)
    return type(prizes) == "table" and prizes[place] or 0
end

function Scaglie.total(prizes)
    local sum = 0
    for place = 1, Scaglie.places do
        sum = sum + Scaglie.amount(prizes, place)
    end
    return sum
end

-- Wire form: an optional trailing field "S<first>,<second>,<third>", sent
-- only when a place is worth something, so races without prizes keep the
-- earlier format.
function Scaglie.encode(prizes)
    if not prizes then
        return nil
    end
    return ("S%d,%d,%d"):format(prizes[1], prizes[2], prizes[3])
end

--- Decodes the trailing field. Returns the prize table, or false when the
--- field is malformed (an all-zero field is malformed: senders omit it).
function Scaglie.decode(text)
    if type(text) ~= "string" then
        return false
    end
    local first, second, third = text:match("^S(%d+),(%d+),(%d+)$")
    if not first or #first > 5 or #second > 5 or #third > 5 then
        return false
    end
    local prizes = { tonumber(first), tonumber(second), tonumber(third) }
    return Scaglie.valid(prizes) and prizes or false
end

--- Prize standings from ranked rows: the entries that can win a place
--- (rank 1 to 3 with more than 0 points) as { rank, members }, where
--- `members` are the GUIDs credited for the entry (possibly none). Entries
--- tied on points share the rank. Nil when no entry qualifies.
function Scaglie.standings(rows)
    local result = {}
    for _, row in ipairs(rows) do
        if row.rank <= Scaglie.places and row.total > 0 then
            result[#result + 1] = { rank = row.rank, members = row.members }
        end
    end
    return result[1] and result or nil
end

--- Whether prize standings are well formed: entries with a rank from 1 to
--- 3 that follows the competition ranking (1 plus the entries ranked
--- above), members accepted by `member` and no GUID twice.
function Scaglie.validStandings(standings, member)
    if
        type(standings) ~= "table"
        or not standings[1]
        or #standings > addon.CompetitionModel.maximumPlayers
    then
        return false
    end
    local seen = {}
    for _, entry in ipairs(standings) do
        if
            type(entry) ~= "table"
            or not int(entry.rank, 1, Scaglie.places)
            or type(entry.members) ~= "table"
        then
            return false
        end
        local above = 0
        for _, other in ipairs(standings) do
            if type(other) == "table" and type(other.rank) == "number" and other.rank < entry.rank then
                above = above + 1
            end
        end
        if entry.rank ~= above + 1 then
            return false
        end
        for _, guid in ipairs(entry.members) do
            if seen[guid] or not member(guid) then
                return false
            end
            seen[guid] = true
        end
    end
    return true
end

--- Places and prizes from prize standings. Entries tied on points are
--- ordered by the Scaglie their members held before the race (`balances`,
--- GUID -> amount; a team counts the sum of its members): more Scaglie rank
--- higher, equal Scaglie share the place (1, 1, 3) and each receives that
--- place's prize. Returns GUID -> { place, amount } for amounts above 0.
function Scaglie.award(standings, prizes, balances)
    local awards = {}
    if not prizes or not standings then
        return awards
    end
    balances = balances or {}
    local held = {}
    for index, entry in ipairs(standings) do
        local sum = 0
        for _, guid in ipairs(entry.members) do
            sum = sum + (balances[guid] or 0)
        end
        held[index] = sum
    end
    for index, entry in ipairs(standings) do
        local place = entry.rank
        for other, rival in ipairs(standings) do
            if rival.rank == entry.rank and held[other] > held[index] then
                place = place + 1
            end
        end
        local amount = place <= Scaglie.places and Scaglie.amount(prizes, place) or 0
        if amount > 0 then
            for _, guid in ipairs(entry.members) do
                awards[guid] = { place = place, amount = amount }
            end
        end
    end
    return awards
end

--- Prize standings of a sealed competition, from its sealed roster and
--- ledger (a hidden competition's ledger is public once sealed). A team entry
--- lists its members still enrolled at the seal. Cancelled and unsealed
--- competitions have none.
function Scaglie.competitionStandings(record)
    local event = record.event
    if not event.prizes or not record.seal or record.cancelled then
        return nil
    end
    local board = addon.CompetitionModel.board(record)
    local team = event.teams > 0
    for _, row in ipairs(board) do
        row.members = {}
        for guid, player in pairs(record.players) do
            if (team and player.team == row.key) or (not team and guid == row.key) then
                row.members[#row.members + 1] = guid
            end
        end
        table.sort(row.members)
    end
    return Scaglie.standings(board)
end

--- Prize standings of a concluded tournament from its stored stages:
--- confirmed stages count their confirmed totals, void stages nothing. Nil
--- until the tournament is closed and every stage of the closing header is
--- held.
function Scaglie.tournamentStandings(record)
    local header = record.header
    if not header.closed or not header.prizes then
        return nil
    end
    local Model = addon.TournamentModel
    local stages, complete = Model.stages(record, header.first, header.finish)
    if not complete then
        return nil
    end
    local board = Model.board(stages, function(stage)
        return (Model.award(header, stage, stage.confirmed and stage.scores or {}, stage.places))
    end, record.adjusted)
    for _, row in ipairs(board) do
        row.members = { row.guid }
    end
    return Scaglie.standings(board)
end

-- Every finalized race with prizes: { id, kind, key, title, at, prizes,
-- standings }.
local function races(guild)
    local rows = {}
    for key, result in pairs(guild.competitionResults or {}) do
        if
            type(result.prizes) == "table"
            and type(result.standings) == "table"
            and result.hidden == false
        then
            rows[#rows + 1] = {
                id = "c:" .. key,
                kind = "competition",
                key = key,
                title = result.title,
                at = result.at,
                prizes = result.prizes,
                standings = result.standings,
            }
        end
    end
    for key, record in pairs(guild.tournaments or {}) do
        local standings = Scaglie.tournamentStandings(record)
        if standings then
            rows[#rows + 1] = {
                id = "t:" .. key,
                kind = "tournament",
                key = key,
                title = record.header.title,
                at = record.header.closed,
                prizes = record.header.prizes,
                standings = standings,
            }
        end
    end
    return rows
end

--- The ledger: every finalized race with prizes and every amount given or
--- taken by hand (`adjustment`, Adjustments.lua) in chronological order
--- (finalization time, then race id for equal times), each with its
--- `awards`, and the resulting balances (GUID -> amount). One pass with a
--- running balance, so each race sees only the credits of earlier races.
function Scaglie.ledger(guild)
    local list = races(guild)
    for id, row in pairs(guild.adjustments or {}) do
        if row.scaglie ~= 0 then
            list[#list + 1] = {
                id = "a:" .. id,
                kind = row.kind == "T" and "tournament" or "competition",
                key = row.key,
                title = row.title,
                at = row.at,
                adjustment = row,
            }
        end
    end
    table.sort(list, function(a, b)
        return a.at < b.at or (a.at == b.at and a.id < b.id)
    end)
    local balances = {}
    for _, race in ipairs(list) do
        local given = race.adjustment
        race.awards = given and { [given.target] = { amount = given.scaglie } }
            or Scaglie.award(race.standings, race.prizes, balances)
        for guid, award in pairs(race.awards) do
            balances[guid] = (balances[guid] or 0) + award.amount
        end
    end
    return list, balances
end

--- Awards of one finalized race (`c:<key>` or `t:<key>`), or nil.
function Scaglie.raceAwards(core, id)
    if not core.guild then
        return nil
    end
    for _, race in ipairs((Scaglie.ledger(core.guild))) do
        if race.id == id then
            return race.awards
        end
    end
    return nil
end

--- Credits and withdrawals of `guid`, newest first: { id, kind, key, title,
--- at, place, amount, reason, direct }. By hand they have a reason and no
--- place; `direct` ones belong to no race or tournament.
function Scaglie.movements(core, guid)
    local rows = {}
    if not core.guild or not addon.isGUID(guid) then
        return rows
    end
    for _, race in ipairs((Scaglie.ledger(core.guild))) do
        local award = race.awards[guid]
        if award then
            rows[#rows + 1] = {
                id = race.id,
                kind = race.kind,
                key = race.key,
                title = race.title,
                at = race.at,
                place = award.place,
                amount = award.amount,
                reason = race.adjustment and race.adjustment.reason,
                direct = race.adjustment and addon.Adjustments.direct(race.adjustment.kind, race.key) or nil,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.at > b.at or (a.at == b.at and a.id > b.id)
    end)
    return rows
end

function Scaglie.balance(core, guid, since)
    local sum = 0
    for _, row in ipairs(Scaglie.movements(core, guid)) do
        if not since or row.at >= since then
            sum = sum + row.amount
        end
    end
    return sum
end

--- Tells the local player once about each new credit. Credits older than a
--- week (a client that was away) are marked without a notice.
function Scaglie.notify(core)
    local guild, me = core.guild, core.character
    local at = core.platform and core.platform:serverTime()
    if not guild or not addon.isGUID(me) or not at then
        return
    end
    guild.scaglieNoticed = guild.scaglieNoticed or {}
    local seen = guild.scaglieNoticed[me] or {}
    guild.scaglieNoticed[me] = seen
    for _, row in ipairs(Scaglie.movements(core, me)) do
        if not seen[row.id] then
            seen[row.id] = true
            if row.at >= at - Scaglie.recent and row.amount > 0 then
                core:notify(
                    row.place and "noticeScaglieWon" or "noticeScaglieGiven",
                    false,
                    row.direct and row.reason or row.title,
                    row.id,
                    "treasury",
                    row.id,
                    row.at,
                    row.amount
                )
            end
        end
    end
end
