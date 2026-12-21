local _, addon = ...
local Sources = {}
addon.RewardWorldSources = Sources

local function source(kind, input)
    if type(input) == "table" and addon.Profile.validText(input.key, 160) then
        return { key = input.key, kind = kind, state = "unknown" }
    end
end

-- Pass the current character's progression.reputation record produced by
-- Private:observeProgression. A scan can retain older individual faction rows.
-- The caller supplies the freshness floor for its current observation cycle.
function Sources.reputation(input, snapshot, observedSince)
    local result = source("reputation", input)
    if
        not result
        or not addon.Profile.id(input.factionID)
        or not addon.isInteger(input.minimumRank, 1, 8)
    then
        return nil
    end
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

-- CalendarNative.day intentionally exposes only titles and clock times.
-- A title match is a calendar hint, never a proof of identity or activity.
function Sources.calendar(platform, input, civilDay)
    local result = source("event", input)
    if
        not result
        or not addon.Profile.validText(input.calendarTitle, 180)
        or not addon.isInteger(civilDay, 0, 4294967295)
        or civilDay % addon.CalendarDate.day ~= 0
    then
        return nil
    end
    local rows, partial, loading = addon.CalendarNative.day(platform, civilDay)
    result.listing = loading and "loading" or partial and "partial" or "unavailable"
    if not rows or partial or loading then
        return result
    end
    result.listing = "notListed"
    for _, row in ipairs(rows) do
        if row.title == input.calendarTitle then
            if result.listing == "listed" then
                result.listing, result.clock = "ambiguous", nil
                return result
            end
            result.listing = "listed"
            result.clock = { day = civilDay, hour = row.hour, minute = row.minute }
        end
    end
    return result
end
