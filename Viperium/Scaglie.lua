local _, addon = ...
-- Scaglie: the guild currency. For now they are won only as place prizes of
-- competitions and tournaments (owner, 2026-12-21). The organizer sets the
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

--- Place prizes from ranked standings. Each row has `rank`, `total` and
--- `members` (the GUIDs credited for the row). Ties share the rank (1, 1, 3)
--- and each tied row receives that rank's prize; a row needs more than 0
--- points. Returns GUID -> { place, amount }.
function Scaglie.award(rows, prizes)
    local awards = {}
    if not prizes then
        return awards
    end
    for _, row in ipairs(rows) do
        local amount = Scaglie.amount(prizes, row.rank)
        if row.rank <= Scaglie.places and row.total > 0 and amount > 0 then
            for _, guid in ipairs(row.members) do
                awards[guid] = { place = row.rank, amount = amount }
            end
        end
    end
    return awards
end

--- Awards of a sealed public competition, from its sealed roster and ledger.
--- A team's place prize goes to each of its members still enrolled at the
--- seal. Cancelled, unsealed and hidden competitions award nothing.
function Scaglie.competitionAwards(record)
    local event = record.event
    if not event.prizes or event.hidden or not record.seal or record.cancelled then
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
    return Scaglie.award(board, event.prizes)
end

--- Awards of a concluded tournament from its stored stages: confirmed stages
--- count their confirmed totals, void stages nothing. Nil until the
--- tournament is closed and every stage of the closing header is held.
function Scaglie.tournamentAwards(record)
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
        return stage.confirmed and stage.scores or {}
    end)
    for _, row in ipairs(board) do
        row.members = { row.guid }
    end
    return Scaglie.award(board, header.prizes)
end

-- Every credited race: { id, kind, key, title, at, awards, prizes }.
local function races(guild)
    local rows = {}
    for key, result in pairs(guild.competitionResults or {}) do
        if type(result.scaglie) == "table" and result.hidden == false then
            rows[#rows + 1] = {
                id = "c:" .. key,
                kind = "competition",
                key = key,
                title = result.title,
                at = result.at,
                awards = result.scaglie,
            }
        end
    end
    for key, record in pairs(guild.tournaments or {}) do
        local awards = Scaglie.tournamentAwards(record)
        if awards then
            rows[#rows + 1] = {
                id = "t:" .. key,
                kind = "tournament",
                key = key,
                title = record.header.title,
                at = record.header.closed,
                awards = awards,
            }
        end
    end
    return rows
end

--- Credits of `guid`, newest first: { id, kind, key, title, at, place, amount }.
function Scaglie.movements(core, guid)
    local rows = {}
    if not core.guild or not addon.isGUID(guid) then
        return rows
    end
    for _, race in ipairs(races(core.guild)) do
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
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.at > b.at or (a.at == b.at and a.id < b.id)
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
            if row.at >= at - Scaglie.recent then
                core:notify(
                    "noticeScaglieWon",
                    false,
                    row.title,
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
