local _, addon = ...
-- What leaves the saved data with a character of this player that is no longer in
-- a guild: each part gives up what was that character's. What it did for everybody
-- stays, as it does on the other clients: a tournament that was closed, the prices
-- and the places it told the guild.
local Store = addon.Store

local function part(value)
    return type(value) == "table" and value or {}
end

-- Takes out the rows for which `gone` is true.
local function remove(rows, gone)
    for key, row in pairs(rows) do
        if gone(row) then
            rows[key] = nil
        end
    end
end

-- The rows that a character published.
local function removeOwned(rows, guid)
    remove(part(rows), function(row)
        return row.owner == guid
    end)
end

-- What a character did in something of another one.
local function removeActions(rows, guid)
    remove(part(rows), function(row)
        return row.actor == guid
    end)
end

-- Tables with one entry for each character.
local function removeKeys(container, names, guid)
    for _, name in ipairs(names) do
        part(container[name])[guid] = nil
    end
end

local function crafting(guild, guid)
    local data = part(guild.crafting)
    removeKeys(data, {
        "personal",
        "artisans",
        "prepared",
        "intents",
        "observations",
        "closedPersonal",
        "incompatible",
    }, guid)
    removeOwned(data.closed, guid)
    removeOwned(data.shared, guid)
end

local function calendar(guild, guid)
    for key, event in pairs(part(guild.calendar)) do
        if event.current.owner == guid then
            guild.calendar[key] = nil
        else
            event.responses[guid], event.decisions[guid] = nil, nil
            removeActions(event.decisions, guid)
        end
    end
end

local function groups(guild, guid)
    for key, record in pairs(part(guild.groups)) do
        if record.current.owner == guid then
            guild.groups[key] = nil
        else
            record.applications[guid], record.decisions[guid] = nil, nil
        end
    end
end

local function competitions(guild, guid)
    for key, competition in pairs(part(guild.competitions)) do
        if competition.event.owner == guid then
            guild.competitions[key] = nil
        else
            removeKeys(
                competition,
                { "personalGains", "honorRuns", "personalMatches", "matchesPlayed" },
                guid
            )
            removeActions(competition.pending, guid)
            removeActions(competition.receipts, guid)
        end
    end
end

-- A closed tournament stays: its Scaglie are read from it.
local function tournaments(guild, guid)
    remove(part(guild.tournaments), function(row)
        return row.header.owner == guid and not row.header.closed
    end)
end

local function published(guild, guid)
    removeKeys(
        guild,
        { "outbound", "recipeExchange", "recipeArchive", "privateFinalizations", "finalizationBackfill" },
        guid
    )
    removeOwned(guild.signals, guid)
    removeOwned(guild.announcements, guid)
    removeKeys(part(guild.discord), { "identities", "alts" }, guid)
end

local function characterLinks(guild, guid)
    local links = part(guild.characterLinks)
    if links.main == guid then
        guild.characterLinks = nil
    else
        part(links.alts)[guid] = nil
    end
end

local function audit(guild, guid)
    local entries = part(guild.audit)
    for i = #entries, 1, -1 do
        if type(entries[i]) == "table" and entries[i].actor == guid then
            table.remove(entries, i)
        end
    end
end

-- The private side: the notices about that guild and the saved profile.
local function private(settings, guid, key)
    for _, name in ipairs({ "noticeSessions", "eventBoundaries" }) do
        part(part(settings[name])[guid])[key] = nil
    end
    local entries = part(part(settings.notices)[guid])
    for i = #entries, 1, -1 do
        local entry = entries[i]
        if
            type(entry) == "table"
            and (entry.guild == key or not entry.guild and addon.Notifications.isCalendar(entry.key))
        then
            table.remove(entries, i)
        end
    end
    local profiles = part(settings.profiles)
    local own = profiles[key]
    if type(own) == "table" then
        own[guid] = nil
        if next(own) == nil then
            profiles[key] = nil
        end
    end
end

local departures = { published, crafting, calendar, groups, competitions, tournaments, characterLinks, audit }

--- Takes a character out of the guilds of its realm that it is not in now:
--- all of them, or all but `currentGuildKey`. With its last character of this
--- player a guild goes altogether.
function Store.retire(db, guid, currentGuildKey, region)
    local prefix = string.format("%d:%d:", addon.project, region)
    for key, guild in pairs(db.guilds) do
        if
            type(key) == "string"
            and key:sub(1, #prefix) == prefix
            and key ~= currentGuildKey
            and guild.members[guid]
        then
            guild.members[guid] = nil
            for _, leave in ipairs(departures) do
                leave(guild, guid)
            end
            private(db["local"], guid, key)
            if next(guild.members) == nil then
                db.guilds[key] = nil
            end
        end
    end
end
