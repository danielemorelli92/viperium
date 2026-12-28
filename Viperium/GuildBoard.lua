local _, addon = ...
local Profile, Order, Date = addon.Profile, addon.Order, addon.CalendarDate
local Runs, Squads = addon.GuildRuns, addon.Squads
-- The state of the guild for who leads it: who is active, dungeons finished
-- together, the raids of the week, orders, gear against members of a close
-- level, roles, professions and what deserves a look. It only reads what the
-- members already share; personal orders are never part of it.
local Board = {}
Board.__index = Board
addon.GuildBoard = Board

local DAY = 86400
-- Members this many levels apart are compared with each other.
Board.levelRange = 3
Board.bands = { { 1, 39 }, { 40, 49 }, { 50, 59 }, { 60, 60 } }
Board.crafts = { 333, 171, 164, 165, 197, 202 }
Board.top = 300
-- Days before a missing member, a waiting order or a lone player is listed.
Board.away, Board.waiting, Board.alone = 7, 3, 14
-- Below this level few dungeons are open.
Board.dungeonLevel = 15

local wornSlots = {}
for _, slot in ipairs(addon.EquipmentChoices.slots) do
    wornSlots[#wornSlots + 1] = slot
end

function Board.new(core)
    return setmetatable({ core = core, levels = {}, asked = {} }, Board)
end

local ageDays = { recent = 0, hours = 0, days = 1, months = 30, years = 365 }

--- Days since the member was last online; nil when the client does not say.
function Board.absence(member)
    if member.presence and member.presence ~= "memberStatusOffline" then
        return member.presence ~= "memberStatusUnknown" and 0 or nil
    end
    local age = member.lastOnline
    return age and ageDays[age.unit] and ageDays[age.unit] * (age.value or 0) or nil
end

--- The runs of several members as runs of the guild: two members who report
--- the same dungeon at the same moment, both with a guildmate, were together.
function Board.merge(reports)
    table.sort(reports, function(a, b)
        if a.at ~= b.at then
            return a.at < b.at
        end
        return a.guid < b.guid
    end)
    local merged = {}
    for _, report in ipairs(reports) do
        local same
        for index = #merged, 1, -1 do
            local run = merged[index]
            if report.at - run.at > Runs.together then
                break
            elseif run.key == report.key and run.mates > 1 and report.mates > 1 then
                same = run
                break
            end
        end
        if same then
            same.mates = math.max(same.mates, report.mates)
        else
            merged[#merged + 1] = { key = report.key, at = report.at, mates = report.mates }
        end
    end
    return merged
end

--- The item level of a worn piece: a light read, no comparison of effects.
function Board:itemLevel(link)
    local held = self.levels[link]
    if held then
        return held
    end
    local platform = self.core.platform
    local items = platform.api.C_Item
    local level = items and platform:read(items.GetDetailedItemLevelInfo, link)
    if addon.isInteger(level, 1, 100000) then
        self.levels[link] = level
        return level
    end
    local id = Order.item(link)
    if items and id and not self.asked[id] then
        self.asked[id] = true
        platform:read(items.RequestLoadItemDataByID, id)
    end
    self.missing = true
end

--- The average item level of what a member wears; an empty slot counts zero.
function Board:gear(profile)
    local sum, worn = 0, 0
    for _, slot in ipairs(wornSlots) do
        local row = profile.equipment and profile.equipment[slot]
        if type(row) == "table" and row.link then
            local level = self:itemLevel(row.link)
            if not level then
                return nil
            end
            sum, worn = sum + level, worn + 1
        end
    end
    -- A two-handed weapon leaves a slot empty: one is always forgiven.
    return worn > 0 and sum / math.max(worn, #wornSlots - 1) or nil
end

--- Each member against the average of the others at a close level.
function Board.compare(rows)
    local result = {}
    for _, row in ipairs(rows) do
        local sum, count = 0, 0
        for _, other in ipairs(rows) do
            if other ~= row and math.abs(other.level - row.level) <= Board.levelRange then
                sum, count = sum + other.gear, count + 1
            end
        end
        if count >= 2 and sum > 0 then
            result[#result + 1] = {
                member = row.member,
                level = row.level,
                share = math.floor((row.gear / (sum / count) - 1) * 100 + 0.5),
                others = count,
            }
        end
    end
    table.sort(result, function(a, b)
        if a.share ~= b.share then
            return a.share < b.share
        end
        return a.member.guid < b.member.guid
    end)
    return result
end

--- When the raids of this week open and close, and whether the client said it.
function Board:week(at)
    local clock = self.core.platform.api.C_DateAndTime
    local left = clock and self.core.platform:read(clock.GetSecondsUntilWeeklyReset)
    if type(left) == "number" and left > 0 and left <= 7 * DAY then
        return at + left - 7 * DAY, at + left, true
    end
    local start = Date.week(at)
    return start, start + 7 * DAY, false
end

local function raids(self, runs, at, days)
    local start, finish, known = self:week(at)
    if days > 7 then
        start, finish, known = at - days * DAY, at, false
    end
    local result = { done = 0, planned = 0, reset = known and finish or nil }
    for _, run in ipairs(runs) do
        if Squads.raids[run.key] and run.at >= start then
            result.done = result.done + 1
        end
    end
    for _, record in pairs(self.core.calendar:data() or {}) do
        local event = record.current
        if event.kind == "raid" and not event.cancelled and event.start >= start and event.start < finish then
            result.planned = result.planned + 1
        end
    end
    result.planned = math.max(result.planned, result.done)
    return result
end

local function orders(self, at, days)
    local core = self.core
    local data = core.crafting:data(false) or {}
    local result = { delivered = 0, unassigned = 0, waiting = 0 }
    local since = at - days * DAY
    for _, order in pairs(data.shared or {}) do
        if core.roster.members[order.owner] then
            local state = Order.state(order, at)
            if state == "completed" then
                result.delivered = result.delivered + (order.changed >= since and 1 or 0)
            elseif Order.open(order, at) and not order.assignee then
                result.unassigned = result.unassigned + 1
                if at - order.created > Board.waiting * DAY then
                    result.waiting = result.waiting + 1
                end
            end
        end
    end
    for _, order in pairs(data.closed or {}) do
        if order.state == "completed" and order.at >= since then
            result.delivered = result.delivered + 1
        end
    end
    return result
end

local function watch(self, board, at)
    local rows, away, alone = {}, {}, {}
    local entry = Squads.of(self.core):upcoming(at)[1]
    if entry then
        local team, worst = Squads.of(self.core):team(entry, at), nil
        for _, check in ipairs(Squads.checks) do
            local count = team.checks[check]
            if
                #team.rows > 0
                and count < #team.rows
                and (check ~= "access" or Squads.raids[entry.raid].access)
                and (not worst or count < team.checks[worst])
            then
                worst = check
            end
        end
        if worst then
            rows[1] = {
                key = "squad",
                raid = entry.raid,
                check = worst,
                count = team.checks[worst],
                total = #team.rows,
            }
        end
    end
    if board.orders.waiting > 0 then
        rows[#rows + 1] = { key = "orders", count = board.orders.waiting }
    end
    for _, row in ipairs(board.members) do
        local days, runs = row.away, row.runs
        if days and days >= Board.away and days <= 60 then
            away[#away + 1] = { key = "away", member = row.member, days = days }
        elseif
            days
            and days < Board.away
            and row.member.level
            and row.member.level >= Board.dungeonLevel
            and runs
            and runs.since <= at - Board.alone * DAY
        then
            local together = false
            for _, run in ipairs(runs) do
                together = together or run.mates > 1 and run.at > at - Runs.days * DAY
            end
            if not together then
                alone[#alone + 1] = { key = "alone", member = row.member }
            end
        end
    end
    table.sort(away, function(a, b)
        return a.days < b.days or a.days == b.days and a.member.guid < b.member.guid
    end)
    for index = 1, math.max(#alone, #away) do
        for _, list in ipairs({ alone, away }) do
            if list[index] and #rows < 6 then
                rows[#rows + 1] = list[index]
            end
        end
    end
    return rows
end

--- The whole board for the last `days`.
function Board:read(at, days)
    local core = self.core
    local since = at - days * DAY
    local board = { days = days, active = 0, total = 0, known = 0, members = {} }
    local reports, gear, best = {}, {}, {}
    local bands = {}
    for index, band in ipairs(Board.bands) do
        bands[index] = { low = band[1], high = band[2], TANK = 0, HEALER = 0, DAMAGER = 0 }
    end
    self.missing = nil
    for _, member in ipairs(core.roster.namedMembers) do
        local away = Board.absence(member)
        board.total = board.total + 1
        board.active = board.active + (away and away < days and 1 or 0)
        local profile = core.profiles:memberProfile(member.guid)
        if profile then
            board.known = board.known + 1
            local combat = type(profile.combat) == "table" and profile.combat or {}
            local runs = type(combat.runs) == "table" and combat.runs or nil
            board.members[#board.members + 1] = { member = member, away = away, runs = runs }
            for _, run in ipairs(runs or {}) do
                if run.at >= since and run.at <= at + 300 and Runs.finals[run.key] then
                    reports[#reports + 1] =
                        { guid = member.guid, key = run.key, at = run.at, mates = run.mates }
                end
            end
            local level = member.level
            local worn = level and self:gear(profile)
            if worn then
                gear[#gear + 1] = { member = member, level = level, gear = worn }
            end
            local role = Profile.playedRole(combat) or combat.role
            for _, band in ipairs(bands) do
                if role and level and level >= band.low and level <= band.high then
                    band[role] = band[role] + 1
                end
            end
            for _, skill in ipairs(profile.professions and profile.professions.values or {}) do
                local craft = best[skill.id] or { rank = 0, count = 0 }
                best[skill.id] = craft
                local rank = skill.rank or 0
                craft.count = craft.count + (rank >= Board.top and 1 or 0)
                if rank > craft.rank then
                    craft.rank, craft.member = rank, member
                end
            end
        end
    end
    local runs = Board.merge(reports)
    board.runs = { count = #runs, together = 0 }
    for _, run in ipairs(runs) do
        board.runs.together = board.runs.together + (run.mates > 1 and 1 or 0)
    end
    board.raids = raids(self, runs, at, days)
    board.orders = orders(self, at, days)
    board.gear = Board.compare(gear)
    board.roles = bands
    board.crafts = {}
    for index, id in ipairs(Board.crafts) do
        local craft = best[id] or { rank = 0, count = 0 }
        board.crafts[index] =
            { id = id, count = craft.count, rank = craft.rank, member = craft.member, place = index }
    end
    table.sort(board.crafts, function(a, b)
        if a.count ~= b.count then
            return a.count < b.count
        end
        return a.place < b.place
    end)
    board.watch = watch(self, board, at)
    board.pending = self.missing
    return board
end
