local _, addon = ...
local Reader = {}
addon.ReputationReader = Reader

-- A validated row and its faction ID, or nil for a header or unreadable data.
local function parse(platform, native, at)
    if type(native) ~= "table" then
        return nil
    end
    local id, name = platform:plain(native.factionID), platform:plain(native.name)
    local rank = platform:plain(native.reaction)
    local low, high, current =
        platform:plain(native.currentReactionThreshold),
        platform:plain(native.nextReactionThreshold),
        platform:plain(native.currentStanding)
    if
        (platform:plain(native.isHeader) ~= true or platform:plain(native.isHeaderWithRep) == true)
        and addon.Profile.id(id)
        and addon.Profile.validText(name, 128)
        and addon.isInteger(rank, 1, 8)
        and addon.isInteger(low, -10000000, 10000000)
        and addon.isInteger(high, -10000000, 10000000)
        and addon.isInteger(current, -10000000, 10000000)
    then
        return { name = name, rank = rank, low = low, high = high, standing = current, observedAt = at }, id
    end
end

--- The current standing with one faction, also when its header is collapsed.
function Reader.faction(platform, wanted, at)
    local api = platform.api.C_Reputation
    local row, id = parse(platform, api and platform:read(api.GetFactionDataByID, wanted), at)
    return id == wanted and row or nil
end

function Reader.read(platform, at, previous)
    local api = platform.api.C_Reputation
    if not api then
        return nil
    end
    local rows, refreshed = {}, {}
    local function collect(native)
        local row, id = parse(platform, native, at)
        if row then
            rows[id], refreshed[id] = row, true
        end
    end
    local size = platform:read(api.GetNumFactions)
    if addon.isInteger(size, 0, 512) then
        for index = 1, size do
            collect(platform:read(api.GetFactionDataByIndex, index))
        end
    end
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local trade = faction == "Horde" and 2587 or faction == "Alliance" and 2586
    if trade and not refreshed[trade] then
        collect(platform:read(api.GetFactionDataByID, trade))
    end
    for id, row in pairs(type(previous) == "table" and previous or {}) do
        if addon.Profile.id(id) and type(row) == "table" and not refreshed[id] then
            collect(platform:read(api.GetFactionDataByID, id))
            rows[id] = rows[id] or row
        end
    end
    return next(refreshed) and rows or nil
end
