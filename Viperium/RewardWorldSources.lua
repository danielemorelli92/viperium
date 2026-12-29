local _, addon = ...
local Sources = {}
addon.RewardWorldSources = Sources

-- Pass the current character's progression.reputation record produced by
-- Private:observeProgression. A scan can retain older individual faction rows.
-- The caller supplies the freshness floor for its current observation cycle.
function Sources.reputation(input, snapshot, observedSince)
    if
        type(input) ~= "table"
        or not addon.Profile.validText(input.key, 160)
        or not addon.Profile.id(input.factionID)
        or not addon.isInteger(input.minimumRank, 1, 8)
    then
        return nil
    end
    local result = { key = input.key, kind = "reputation", state = "unknown" }
    result.factionID, result.minimumRank = input.factionID, input.minimumRank
    if type(snapshot) ~= "table" or type(snapshot.value) ~= "table" then
        return result
    end
    local row = snapshot.value[input.factionID]
    if
        type(row) ~= "table"
        or not addon.isInteger(snapshot.observedAt, 1, 4294967295)
        or not addon.isInteger(observedSince, 1, 4294967295)
        or snapshot.observedAt < observedSince
        or snapshot.observedAt ~= row.observedAt
        or not addon.isInteger(row.rank, 1, 8)
    then
        return result
    end
    result.rank, result.observedAt = row.rank, row.observedAt
    result.minimumMet = row.rank >= input.minimumRank
    if not result.minimumMet then
        result.state = "locked"
    end
    -- A met reputation requirement is not proof of currency, stock or access.
    return result
end
