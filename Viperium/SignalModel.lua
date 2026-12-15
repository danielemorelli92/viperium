local _, addon = ...
local Model = {
    categories = { "questing", "help", "dungeon", "battleground", "world" },
    maxQuests = 32,
    maxSelected = 8,
}
addon.SignalModel = Model

local maximum, hour = 4294967295, 3600
local kinds = { questing = true, help = true, dungeon = true, pvp = true }

Model.pvp = { battleground = 1, warsong = 2, arathi = 3, darkspear = 4, alterac = 5, world = 6 }
Model.roles = { { bit = 1, name = "T" }, { bit = 2, name = "H" }, { bit = 4, name = "D" } }
local minimums = { 10, 10, 20, 30, 51 }

Model.battlegrounds =
    { Model.pvp.battleground, Model.pvp.warsong, Model.pvp.arathi, Model.pvp.darkspear, Model.pvp.alterac }

function Model.category(row)
    if row.kind == "pvp" then
        return row.activity == Model.pvp.world and "world" or "battleground"
    end
    return row.kind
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
    if row.kind == "pvp" and row.activity == Model.pvp.world then
        return row.high == 0 and #row.quests == 0 and not row.xp and not row.loot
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
        local low, high = Model.bracket(row.activity, row.level)
        return row.minimum == low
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
    if row.kind == "pvp" and row.activity == Model.pvp.world then
        return nil, true, true
    end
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
