local _, addon = ...
local Profile, Order, Date = addon.Profile, addon.Order, addon.CalendarDate
local Runs, Squads, Share = addon.GuildRuns, addon.Squads, addon.GearShare
-- The state of the guild for who leads it: who is active, dungeons finished
-- together, the raids of the week, orders, the equipment at the last level
-- against the pre-raid list and below it by its age, where the missing pieces
-- come from, roles, professions and what deserves a look. It only reads what
-- the members already share; personal orders are never part of it.
local Board = {}
Board.__index = Board
addon.GuildBoard = Board

local DAY = 86400
-- Days after which an equipment is too old to say how its owner is now.
Board.fresh = 14
-- The places to get the missing pieces from that are listed.
Board.places = 5
Board.bands = { { 1, 39 }, { 40, 49 }, { 50, 59 }, { 60, 60 } }
Board.top = 300
-- Days before a missing member, a waiting order or a lone player is listed.
Board.away, Board.waiting, Board.alone = 7, 3, 14
-- Below this level few dungeons are open.
Board.dungeonLevel = 15

function Board.new(core)
    return setmetatable({ core = core, levels = {}, asked = {}, origins = {} }, Board)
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

-- A member below the last level whose version does not share its equipment yet:
-- the same count on the worn pieces.
local function worn(self, member, profile)
    local levels, any = {}, false
    for _, slot in ipairs(addon.EquipmentChoices.slots) do
        local row = profile.equipment and profile.equipment[slot]
        if type(row) == "table" then
            if row.link then
                levels[slot], any = self:itemLevel(row.link), true
            elseif not row.id then
                levels[slot] = false
            end
        end
    end
    if not any then
        return nil
    end
    -- Whether the weapon takes both hands is not known: the empty hand is forgiven.
    local empty, old = Share.dated(member.level, member.classID, levels, true)
    return { state = "under", empty = empty, old = old }
end

-- The equipment of a member at the last level: what its addon shares, else the
-- worn pieces compared here (Squads). Nil and the reason when it is not known.
local function measured(self, member, profile, at)
    local combat = profile and type(profile.combat) == "table" and profile.combat or nil
    if not combat or not combat.observedAt then
        return nil, "profile"
    elseif combat.observedAt < at - Board.fresh * DAY then
        return nil, "old"
    end
    local gear = type(combat.gear) == "table" and combat.gear or nil
    if gear and gear.state == "pvp" then
        return nil, "pvp"
    elseif gear and gear.state == "full" then
        return { percent = gear.percent, build = gear.build, gaps = gear.gaps }
    end
    self.compared[#self.compared + 1] = member.guid
    local known = Squads.of(self.core):fit(member.guid)
    if known.state == "read" and known.fit then
        return { percent = known.fit.percent, build = known.fit.build, gaps = Share.gaps(known.fit) }
    end
    return nil, known.state == "reading" and "reading" or known.state == "build" and "build" or "profile"
end

--- Where a piece of the list comes from, for who organizes: a dungeon or a
--- profession, false for what each one gets alone.
function Board:origin(id)
    if self.origins[id] == nil then
        local place = addon.GearRoad.where(self.core, id)
        local way = place.way
        local data = way and type(way.data) == "table" and way.data or {}
        if place.dungeon and not place.raid then
            self.origins[id] = { kind = "dungeon", key = place.dungeon }
        elseif
            way
            and (way.kind == "recipe" or way.kind == "craft")
            and addon.isInteger(data.number, 1, 1e5)
        then
            self.origins[id] = { kind = "craft", key = data.number }
        else
            self.origins[id] = false
        end
    end
    return self.origins[id]
end

--- The dungeons and the professions that give most of the missing pieces:
--- { kind, key, members, pieces = { { id, member } } }.
function Board:help(rows)
    local places, byKey = {}, {}
    for _, row in ipairs(rows) do
        for _, gap in ipairs(row.gaps) do
            for _, id in pairs({ gap.id, gap.second }) do
                local origin = self:origin(id)
                local key = origin and origin.kind .. ":" .. origin.key
                if key then
                    local place = byKey[key]
                    if not place then
                        place = { kind = origin.kind, key = origin.key, members = 0, pieces = {} }
                        byKey[key], places[#places + 1] = place, place
                    end
                    if place.last ~= row.member then
                        place.last, place.members = row.member, place.members + 1
                    end
                    place.pieces[#place.pieces + 1] = { id = id, member = row.member }
                end
            end
        end
    end
    table.sort(places, function(a, b)
        if #a.pieces ~= #b.pieces then
            return #a.pieces > #b.pieces
        elseif a.members ~= b.members then
            return a.members > b.members
        end
        return tostring(a.key) < tostring(b.key)
    end)
    for index = #places, Board.places + 1, -1 do
        places[index] = nil
    end
    return places
end

local function byNeed(a, b)
    if a.need ~= b.need then
        return a.need > b.need
    elseif (a.percent or 0) ~= (b.percent or 0) then
        return (a.percent or 0) < (b.percent or 0)
    end
    return a.member.guid < b.member.guid
end

-- The equipment of the guild: `gear` at the last level with who could not be
-- measured, `under` below it, `help` for where to find the missing pieces.
local function equipment(self, board, at)
    local core = self.core
    board.gear, board.under = { rows = {}, unknown = {}, total = 0 }, {}
    self.compared = {}
    for _, member in ipairs(core.roster.namedMembers) do
        local level, profile = member.level, core.profiles:memberProfile(member.guid)
        if level and level >= Squads.level then
            board.gear.total = board.gear.total + 1
            local row, reason = measured(self, member, profile, at)
            if row then
                row.member, row.need, row.at = member, #row.gaps, profile.combat.observedAt
                row.role = Profile.playedRole(profile.combat) or profile.combat.role
                board.gear.rows[#board.gear.rows + 1] = row
            else
                board.gear.unknown[#board.gear.unknown + 1] = { member = member, reason = reason }
            end
        elseif level and level >= Board.dungeonLevel and profile then
            local combat = type(profile.combat) == "table" and profile.combat or {}
            local gear = type(combat.gear) == "table" and combat.gear.state == "under" and combat.gear
                or worn(self, member, profile)
            if gear then
                board.under[#board.under + 1] = {
                    member = member,
                    level = level,
                    empty = gear.empty,
                    old = gear.old,
                    taken = level >= Share.near and gear.taken or nil,
                    need = gear.empty + gear.old,
                }
            end
        end
    end
    table.sort(board.gear.rows, byNeed)
    table.sort(board.under, byNeed)
    board.help = self:help(board.gear.rows)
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
    for _, row in ipairs(self.core.calendar:list(start, finish)) do
        local event = row.record.current
        if event.kind == "raid" and not event.cancelled then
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
    local squads = Squads.of(self.core)
    local entry = squads:upcoming(at)[1]
    -- The members the page has to compare, one at a time (Squads.advance).
    self.squad = self.compared[1] and self.compared or nil
    if entry then
        local team = squads:team(entry, at)
        if team.average and team.average < 100 then
            rows[1] = { key = "squad", raid = entry.raid, count = team.average }
        end
        self.squad = {}
        for _, guids in ipairs({ team.guids, self.compared }) do
            for _, guid in ipairs(guids) do
                self.squad[#self.squad + 1] = guid
            end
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

--- Asks who is in the game for the profiles that this client never had or has old,
--- the missing ones first. They come one at a time, while the page is open.
function Board:request()
    local core, rows = self.core, {}
    local profiles = core.profiles
    for _, member in ipairs(core.roster.namedMembers) do
        local guid = member.guid
        if guid ~= core.character and core.sync and core.sync.peers[guid] and profiles:isOld(guid) then
            local profile = profiles:memberProfile(guid)
            rows[#rows + 1] = { guid = guid, at = profile and (profile.readAt or 0) or -1 }
        end
    end
    table.sort(rows, function(a, b)
        return a.at < b.at or a.at == b.at and a.guid < b.guid
    end)
    for _, row in ipairs(rows) do
        profiles:requestMemberProfile(row.guid, true)
    end
end

--- The whole board for the last `days`.
function Board:read(at, days)
    local core = self.core
    local since = at - days * DAY
    local board = { days = days, active = 0, total = 0, known = 0, members = {} }
    local reports, best = {}, {}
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
    equipment(self, board, at)
    board.roles = bands
    board.crafts = {}
    for index, id in ipairs(Squads.crafts) do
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
