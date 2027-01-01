local _, addon = ...
-- What a search for companions is: kinds, checks, how long it lasts, whom it
-- suits and who takes which place of a dungeon group.
local Model = {
    categories = { "questing", "help", "dungeon", "battleground" },
    maxQuests = 32,
    maxSelected = 8,
}
addon.SignalModel = Model

local maximum, hour = 4294967295, 3600
local kinds = { questing = true, help = true, dungeon = true, pvp = true }

Model.pvp = { battleground = 1, warsong = 2, arathi = 3, darkspear = 4, alterac = 5 }
Model.roles = { { bit = 1, name = "T" }, { bit = 2, name = "H" }, { bit = 4, name = "D" } }
local minimums = { 10, 10, 20, 30, 51 }

Model.battlegrounds =
    { Model.pvp.battleground, Model.pvp.warsong, Model.pvp.arathi, Model.pvp.darkspear, Model.pvp.alterac }

function Model.category(row)
    return row.kind == "pvp" and "battleground" or row.kind
end

--- Whether members can answer "Mi interessa". Quest companions are matched
--- by zone and journal instead, so there is no list to join.
function Model.joinable(row)
    return row.kind ~= "questing"
end

--- Whether a level fits a signal well enough to join it.
function Model.fitsLevel(row, level)
    if not Model.level(level) then
        return false
    end
    if row.kind == "pvp" then
        return (Model.pvpCompatible(row, level))
    end
    return level >= row.minimum
end

-- A dungeon group: one tank, one healer and three damage dealers.
Model.composition = { T = 1, H = 1, D = 3 }

--- Seats people in a dungeon group by the roles they can play. `people` are
--- { roles = mask, ... } in order of arrival. Who plays a single role is
--- seated first, so a flexible member takes what is still missing. Who is
--- `present`, already in the party, comes before who only would like to join and
--- always holds a place, whatever the role. Returns the seats by role, who has
--- no seat (no role told, or role already full) and the seats still free by
--- role.
function Model.seat(people)
    local seats, others, free = {}, {}, {}
    local order = {}
    for role, count in pairs(Model.composition) do
        seats[role], free[role] = {}, count
    end
    for index, person in ipairs(people) do
        local options = 0
        for _, role in ipairs(Model.roles) do
            options = options + (Model.hasRole(person.roles or 0, role.bit) and 1 or 0)
        end
        order[index] = { person = person, options = options, index = index }
    end
    table.sort(order, function(a, b)
        if a.person.present ~= b.person.present then
            return a.person.present == true
        elseif a.options ~= b.options then
            return a.options < b.options
        end
        return a.index < b.index
    end)
    -- With no free place left for a person, who already sits in one of theirs
    -- moves to another role, when that makes room.
    local function settle(person, tried)
        for _, role in ipairs(Model.roles) do
            if free[role.name] > 0 and Model.hasRole(person.roles or 0, role.bit) then
                free[role.name] = free[role.name] - 1
                table.insert(seats[role.name], person)
                return true
            end
        end
        for _, role in ipairs(Model.roles) do
            if not tried[role.name] and Model.hasRole(person.roles or 0, role.bit) then
                tried[role.name] = true
                for index, seated in ipairs(seats[role.name]) do
                    if settle(seated, tried) then
                        seats[role.name][index] = person
                        return true
                    end
                end
            end
        end
        return false
    end
    -- The party is made: who is in it with a role already taken, or with none
    -- told, holds one of the places left, a damage dealer's first.
    local function sit(person)
        for index = #Model.roles, 1, -1 do
            local role = Model.roles[index].name
            if free[role] > 0 then
                free[role] = free[role] - 1
                table.insert(seats[role], person)
                return true
            end
        end
        return false
    end
    local standing, seated = {}, false
    local function seatStanding()
        for _, person in ipairs(standing) do
            if not sit(person) then
                others[#others + 1] = person
            end
        end
        seated = true
    end
    for _, entry in ipairs(order) do
        local person = entry.person
        if not person.present and not seated then
            seatStanding()
        end
        if not settle(person, {}) then
            local list = person.present and standing or others
            list[#list + 1] = person
        end
    end
    if not seated then
        seatStanding()
    end
    return seats, others, free
end

function Model.battlegroundMinimum(activity)
    return minimums[activity]
end

function Model.bracket(activity, level)
    local minimum = Model.battlegroundMinimum(activity)
    if not minimum or not addon.isInteger(level, minimum, 60) then
        return
    elseif activity == Model.pvp.alterac then
        return 51, 60
    elseif level == 60 then
        return 60, 60
    end
    local low = math.floor(level / 10) * 10
    return low, low + 9
end

function Model.pvpCompatible(row, level)
    if not Model.level(level) then
        return false, false
    end
    if row.low <= level and level <= row.high then
        return true, false
    end
    local alterac = row.activity == Model.pvp.battleground and row.level >= 51 and level >= 51 and level <= 60
    return alterac, alterac
end

function Model.hasRole(mask, flag)
    return math.floor(mask / flag) % 2 == 1
end

function Model.key(row)
    return row.owner .. ":" .. row.id
end

function Model.duration(row)
    return row.kind == "questing" and hour or 2 * hour
end

function Model.expires(row)
    return (row.start > 0 and row.start or row.created) + Model.duration(row)
end

function Model.active(row, at)
    return row and type(at) == "number" and not row.closed and at < Model.expires(row)
end

function Model.level(value)
    return addon.isInteger(value, 1, 100)
end

function Model.valid(row, at)
    if
        not kinds[row.kind]
        or not addon.isGUID(row.owner)
        or not addon.isHex(row.id, 16)
        or not addon.isInteger(row.revision, 1, 256)
        or not addon.isInteger(row.created, 1, math.min(maximum, at + 60))
        or not addon.isInteger(row.changed, row.created, math.min(maximum, at + 60))
        or not (row.start == 0 or addon.isInteger(row.start, row.created + 1, row.created + 7 * 86400))
        or type(row.closed) ~= "boolean"
        or not Model.level(row.level)
        or not addon.isInteger(row.activity, 0, maximum)
        or not addon.isInteger(row.zone, 0, maximum)
        or not addon.isInteger(row.minimum, 0, 100)
        or not addon.isInteger(row.low, row.minimum, 100)
        or not addon.isInteger(row.high, row.low, 100)
        or not addon.isInteger(row.roles, 0, row.kind == "dungeon" and 7 or 0)
        or type(row.xp) ~= "boolean"
        or type(row.loot) ~= "boolean"
        or (row.kind == "dungeon" and not addon.Profile.validText(row.activityName, 70))
        or (row.kind ~= "dungeon" and row.activityName ~= "")
        or type(row.questNames) ~= "table"
        or type(row.quests) ~= "table"
        or #row.quests > Model.maxQuests
    then
        return false
    end
    local previous = 0
    for _, id in ipairs(row.quests) do
        if not addon.isInteger(id, previous + 1, maximum) then
            return false
        end
        previous = id
    end
    if row.kind ~= "questing" then
        if #row.questNames ~= #row.quests or #row.questNames > Model.maxSelected then
            return false
        end
        for _, name in ipairs(row.questNames) do
            if not addon.Profile.validText(name, 160) then
                return false
            end
        end
    elseif #row.questNames > 0 then
        return false
    end
    if row.kind == "questing" then
        return row.start == 0
            and row.activity == 0
            and row.zone > 0
            and row.minimum == 0
            and row.high == 0
            and not row.xp
            and not row.loot
    end
    if row.zone ~= 0 then
        return false
    end
    if row.kind == "help" then
        return row.activity == 0
            and #row.quests == 1
            and row.low == row.minimum
            and row.high == 100
            and not row.xp
            and not row.loot
    end
    if row.activity == 0 then
        return false
    end
    if row.kind == "pvp" then
        -- Open world PvP (activity 6 of older versions) has no bracket.
        local low, high = Model.bracket(row.activity, row.level)
        return low ~= nil
            and row.minimum == low
            and row.low == low
            and row.high == high
            and #row.quests == 0
            and not row.loot
            and not row.xp
    end
    return row.xp or row.loot or #row.quests > 0
end

-- Returns the board status, dashboard eligibility, and toast eligibility.
function Model.relevance(row, level, context)
    if not Model.level(level) then
        return "signalUnknownLevel", false, false
    end
    if row.kind == "questing" then
        for _, id in ipairs(row.quests) do
            if context.quests[id] then
                return "signalSharedQuest", true, true
            end
        end
        if row.zone == context.zone and context.questing then
            return "signalSharedZone", true, true
        end
        local similar = math.abs(row.level - level) <= 5
        return similar and "signalSimilarLevel" or "signalLevelDifferent", similar, false
    elseif row.kind == "pvp" then
        local same, alterac = Model.pvpCompatible(row, level)
        return not same and "signalPvpMismatch" or alterac and "signalPvpAlteracOnly" or nil, same, same
    elseif level < row.minimum then
        return "signalLevelLow", false, false
    elseif row.kind == "help" then
        return nil, true, row.minimum > 0
    elseif level > row.high and row.xp then
        return "signalXpMismatch", true, false
    end
    local hasRange = row.low > 0 or row.high < 100
    return nil, true, hasRange and level >= row.low and level <= row.high
end
