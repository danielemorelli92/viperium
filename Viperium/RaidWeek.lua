local _, addon = ...
-- The raids a character has already begun this week, as the client lists them
-- (GetSavedInstanceInfo), and whether it began them with the guild: then the
-- evening after is the same one going on, and nobody is busy elsewhere.
-- The list comes from the server: until it has answered once, nothing is known.
-- Read online, not yet seen in Forever. Each character reads only its own.
local Squads = addon.Squads
local Week = {}
addon.RaidWeek = Week

local day = 86400
-- No raid holds longer than this, and the largest number of one.
Week.longest = 15 * day
Week.locks = 2 ^ 32
-- Two readings of the same end differ by a few seconds.
local slack = 180

local function state(core)
    local known = core.raidWeek
    if not known or known.owner ~= core.character then
        known = { owner = core.character }
        core.raidWeek = known
    end
    return known
end

--- Asks the server for the list; the answer is UPDATE_INSTANCE_INFO.
function Week.ask(core)
    core.platform:read(core.platform.api.RequestRaidInfo)
end

--- The list has arrived.
function Week.arrived(core)
    state(core).heard = true
end

function Week.heard(core)
    return state(core).heard == true
end

local function plain(text)
    return (addon.asciiLower(text or ""):gsub("[^%w]", ""))
end

--- The raid of ours with this name, in English or as the client writes it.
function Week.raidNamed(platform, name)
    local wanted = type(name) == "string" and plain(name) or ""
    for _, key in ipairs(wanted ~= "" and Squads.order or {}) do
        for _, known in ipairs(addon.DungeonCatalogue.names(key)) do
            if plain(known) == wanted then
                return key
            end
        end
        if plain(addon.DungeonCatalogue.name(platform, key)) == wanted then
            return key
        end
    end
end

-- One line of the client's list: the raid, when it is free again, how many of its bosses
-- are down and the number of the raid begun: who has the same one can go on together.
-- Nil for another place, or for one that no longer holds.
local function line(platform, index, at)
    local method = platform.api.GetSavedInstanceInfo
    local packed = { pcall(method, index) }
    local function value(place)
        return platform:plain(packed[place + 1])
    end
    local left, down, lock = value(3), value(12), value(2)
    if
        packed[1] ~= true
        or value(5) ~= true
        or value(8) == false
        or not addon.isInteger(left, 1, Week.longest)
    then
        return nil
    end
    return Week.raidNamed(platform, value(1)),
        at + left,
        addon.isInteger(down, 0, 40) and down or 0,
        addon.isInteger(lock, 1, Week.locks) and lock or nil
end

--- The raids already begun: { [raid] = { til, down, lock } }; nil when the client does
--- not say.
function Week.read(platform, at)
    local count = platform:read(platform.api.GetNumSavedInstances)
    if not at or not addon.isInteger(count, 0, 200) or not platform.api.GetSavedInstanceInfo then
        return nil
    end
    local weeks = {}
    for index = 1, count do
        local raid, til, down, lock = line(platform, index, at)
        if raid and (not weeks[raid] or til > weeks[raid].til) then
            weeks[raid] = { til = til, down = down, lock = lock }
        end
    end
    return weeks
end

-- With whom ---------------------------------------------------------------------

local function record(core)
    local private = core.private
    return private and type(private.record) == "function" and private:record() or nil
end

--- A boss has fallen in a raid with at least half of the group of the guild: the
--- raid of this week is then the one of the guild, whoever began it.
function Week.mark(core, raid, at)
    local kept = record(core)
    if kept and at then
        kept.raidMarks = type(kept.raidMarks) == "table" and kept.raidMarks or {}
        kept.raidMarks[raid] = at
    end
end

-- Whether a boss of the raid that holds until `til` fell with the guild.
local function together(core, raid, til)
    local kept = record(core)
    local mark = kept and type(kept.raidMarks) == "table" and kept.raidMarks[raid]
    return type(mark) == "number" and mark < til and mark >= til - 7 * day
end

--- What the character says of its raids: { [raid] = { til, down, lock, guild } }. Until
--- the client has answered, what it said the last time (`known`); nil when it never did.
function Week.own(core, known, at)
    local weeks = Week.heard(core) and Week.read(core.platform, at) or nil
    if not weeks then
        if type(known) ~= "table" then
            return nil
        end
        weeks = {}
        for raid, row in pairs(known) do
            if row.til > at then
                weeks[raid] = { til = row.til, down = row.down, lock = row.lock }
            end
        end
    end
    for raid, row in pairs(weeks) do
        local before = type(known) == "table" and known[raid]
        if before and math.abs(before.til - row.til) <= slack then
            row.til = before.til
        end
        row.guild = together(core, raid, row.til) or nil
    end
    return weeks
end

--- Until when a raid begun now would hold: the next Wednesday morning unless the
--- client says it.
function Week.ends(platform, at)
    local clock = platform.api.C_DateAndTime
    local left = clock and platform:read(clock.GetSecondsUntilWeeklyReset)
    if addon.isInteger(left, 1, 7 * day) then
        return at + left
    end
    local Date = addon.CalendarDate
    local civil = Date.toRome(at)
    local weekday = select(6, Date.parts(civil))
    local morning = Date.midnight(civil) + (3 - weekday) % 7 * day + 5 * 3600
    if morning <= civil then
        morning = morning + 7 * day
    end
    return Date.fromRome(morning)
end
