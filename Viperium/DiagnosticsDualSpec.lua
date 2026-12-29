local _, addon = ...
-- For the report of the tests: whether the client lets the talents of the other
-- build be read without changing build. Debug builds only: these observations
-- never go into Profile or into the scores.
-- At most 46 native reads: 2 x 6 identity, 2 configs, 8 trees, 24 nodes.
local ProfileReader = addon.ProfileReader
local traitID = addon.Profile.id

local function staged(value)
    return value == true and "staged" or value == false and "clear" or "unknown"
end

-- The two builds as the client names them, and whether changes wait in them.
local function readIdentity(client)
    local read, specs, traits = client.read, client.specs, client.traits
    local count = read(specs.GetNumSpecGroups or client.api.GetNumSpecGroups)
    local group = read(specs.GetActiveSpecGroup)
    local state = {
        count = addon.isInteger(count, 0, 32) and count or nil,
        group = addon.isInteger(group, 1, 2) and group or nil,
    }
    if (state.count ~= 1 and state.count ~= 2) or not state.group or state.group > state.count then
        return state
    end
    state.active = traitID(read(specs.GetCombatConfigIDForSpecGroup, state.group))
    if state.count == 2 then
        state.inactive = traitID(read(specs.GetCombatConfigIDForSpecGroup, 3 - state.group))
    end
    if state.active then
        state.activeStaged = read(traits.ConfigHasStagedChanges, state.active)
    end
    if state.inactive and state.inactive ~= state.active then
        state.inactiveStaged = read(traits.ConfigHasStagedChanges, state.inactive)
    end
    return state
end

-- Native arrays are sampled by index, never sorted or exhaustively walked.
-- For completeness, also reject holes/extra keys in small arrays (bounded next).
local function dense(array, limit)
    if type(array) ~= "table" or #array < 1 or #array > limit then
        return false
    end
    local key, count = nil, 0
    repeat
        key = next(array, key)
        if key ~= nil then
            count = count + 1
            if count > limit or not addon.isInteger(key, 1, #array) then
                return false
            end
        end
    until key == nil
    return count == #array
end

-- The talent trees of a build, in a list and by ID; nil when unreadable.
local function readTrees(client, configID)
    local platform = client.platform
    local config = client.read(client.traits.GetConfigInfo, configID)
    local ids = type(config) == "table" and platform:plain(config.treeIDs)
    if not dense(ids, 4) then
        return nil
    end
    local result, seen = {}, {}
    for i = 1, #ids do
        local id = traitID(platform:plain(ids[i]))
        if not id or seen[id] then
            return nil
        end
        result[i], seen[id] = id, true
    end
    return result, seen
end

-- Shared trees first, so even a truncated sample can compare nodes.
local function sharedFirst(ownTrees, otherTrees)
    local order = {}
    for _, shared in ipairs({ true, false }) do
        for _, treeID in ipairs(ownTrees) do
            if (otherTrees[treeID] == true) == shared then
                order[#order + 1] = treeID
            end
        end
    end
    return order
end

local function readRank(client, configID, id)
    local platform = client.platform
    local node = client.read(client.traits.GetNodeInfo, configID, id)
    local rank = type(node) == "table" and platform:plain(node.ranksPurchased)
    if type(node) == "table" and platform:plain(node.ID) == id and addon.isInteger(rank, 0, 255) then
        return rank
    end
end

-- The ranks of a dozen talents of a build at most, how well they could be read
-- and whether the build is empty.
local function sample(client, configID, ownTrees, otherTrees)
    local ranks, budget, complete, positive, valid = {}, 12, true, false, 0
    for _, treeID in ipairs(sharedFirst(ownTrees, otherTrees)) do
        if budget == 0 then
            complete = false
            break
        end
        local nodes = client.read(client.traits.GetTreeNodes, treeID)
        if type(nodes) ~= "table" or #nodes == 0 then
            complete = false
        else
            complete = dense(nodes, budget) and complete
            for i = 1, math.min(#nodes, budget) do
                budget = budget - 1
                local id = traitID(client.platform:plain(nodes[i]))
                if not id then
                    complete = false
                elseif ranks[id] == nil then
                    local rank = readRank(client, configID, id)
                    if rank then
                        ranks[id], valid = rank, valid + 1
                        positive = positive or rank > 0
                    else
                        complete = false
                    end
                end
            end
        end
    end
    local readState = valid == 0 and "not_read" or complete and "readable" or "partial"
    local empty = positive and "no" or complete and valid > 0 and "yes" or "unknown"
    return ranks, readState, empty
end

local function compareRanks(a, b)
    local result = "indeterminate"
    for id, rank in pairs(a) do
        if b[id] ~= nil then
            if rank ~= b[id] then
                return "different"
            end
            result = "equal_sample"
        end
    end
    return result
end

local function unread()
    return {
        activeRead = "not_read",
        inactiveRead = "not_read",
        activeEmpty = "unknown",
        inactiveEmpty = "unknown",
        ranks = "indeterminate",
    }
end

-- Reads both builds when they are two and nothing waits in them.
local function readBuilds(client, identity, distinct)
    local result, traits = unread(), client.traits
    if identity.count == 1 then
        result.inactiveRead, result.inactiveEmpty = "na", "na"
    end
    if
        distinct ~= "yes"
        or identity.activeStaged ~= false
        or identity.inactiveStaged ~= false
        or type(traits.GetConfigInfo) ~= "function"
        or type(traits.GetTreeNodes) ~= "function"
        or type(traits.GetNodeInfo) ~= "function"
    then
        return result
    end
    local aTrees, aSet = readTrees(client, identity.active)
    local bTrees, bSet = readTrees(client, identity.inactive)
    if aTrees and bTrees then
        local a, b
        a, result.activeRead, result.activeEmpty = sample(client, identity.active, aTrees, bSet)
        b, result.inactiveRead, result.inactiveEmpty = sample(client, identity.inactive, bTrees, aSet)
        result.ranks = compareRanks(a, b)
    end
    return result
end

--- One line for the report. What changed during the reading counts as unread.
function ProfileReader.dualSpecDiagnostic(platform)
    local api = platform.api
    local client = {
        platform = platform,
        api = api,
        specs = api.C_SpecializationInfo or {},
        traits = api.C_Traits or {},
        read = function(fn, ...)
            if type(fn) == "function" then
                return platform:read(fn, ...)
            end
        end,
    }
    local before = readIdentity(client)
    local distinct = "unknown"
    if before.count == 1 then
        distinct = "na"
    elseif before.active and before.inactive then
        distinct = before.active ~= before.inactive and "yes" or "no"
    end
    local builds = readBuilds(client, before, distinct)
    local after = readIdentity(client)
    local unchanged = "unknown"
    if before.group and after.group then
        unchanged = before.group == after.group and "yes" or "no"
    end
    local stableIdentity = unchanged == "yes"
        and before.count == after.count
        and before.active == after.active
        and before.inactive == after.inactive
    local stable = stableIdentity
        and before.activeStaged == after.activeStaged
        and before.inactiveStaged == after.inactiveStaged
    if not stable then
        builds = unread()
        distinct = stableIdentity and distinct or "unknown"
    end
    local function stagedResult(first, last)
        if first == true or last == true then
            return "staged"
        end
        return stable and staged(first) or "unknown"
    end
    return (
        "DUAL_SPEC | groups=%s distinct=%s active_read=%s inactive_read=%s "
        .. "active_empty=%s inactive_empty=%s ranks=%s active_unchanged=%s active_staged=%s inactive_staged=%s"
    ):format(
        tostring(before.count == after.count and before.count or "unknown"),
        distinct,
        builds.activeRead,
        builds.inactiveRead,
        builds.activeEmpty,
        builds.inactiveEmpty,
        builds.ranks,
        unchanged,
        stagedResult(before.activeStaged, after.activeStaged),
        stagedResult(before.inactiveStaged, after.inactiveStaged)
    )
end
