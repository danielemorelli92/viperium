local _, addon = ...
local Profile = addon.Profile
-- The dungeons and raids a member finishes. A run counts when its last boss
-- falls. The member shares, with the profile, which dungeon, when and how many
-- guildmates were in the group: never their names, the loot or the attempts.
-- GuildBoard.lua adds the runs of all members up for the officers.
local Runs = {
    -- The runs a member keeps and shares, the newest ones.
    limit = Profile.runLimit,
    days = 30,
    -- A second last boss of the same dungeon within this time is the same run.
    again = 600,
    -- Two members reporting the same dungeon this close were together.
    together = 120,
}
Runs.__index = Runs
addon.GuildRuns = Runs

-- The creatures whose death ends each dungeon. Where the wings end in several
-- ways, any of them does.
Runs.finals = {
    alcazPrison = { 255702 },
    barrowDeeps = { 259913 },
    blackfathomDeeps = { 4829 },
    blackmawHold = { 247234 },
    blackrockDepths = { 9019 },
    cityOfDalaran = { 246020 },
    deadmines = { 639 },
    direMaulEast = { 11492 },
    direMaulNorth = { 11501 },
    direMaulWest = { 11486 },
    drownedCity = { 260243 },
    excavationWetlands = { 260808 },
    gnomeregan = { 7800 },
    hallOfThanes = { 261319 },
    hyjalSummit = { 250078 },
    kroldokStronghold = { 258968 },
    lowerBlackrockSpire = { 9568 },
    maraudon = { 12201 },
    onyxiasLair = { 10184 },
    ragefireChasm = { 11520, 11518, 11519 },
    razorfenDowns = { 7358 },
    razorfenKraul = { 4421 },
    ruinsOfLordaeron = { 255699 },
    scarletArmory = { 3975 },
    scarletCathedral = { 3977 },
    scarletGraveyard = { 4543 },
    scarletLibrary = { 6487 },
    scholomance = { 1853 },
    shadowfangKeep = { 4275 },
    shapersTerrace = { 261993 },
    stockade = { 1716 },
    stratholme = { 10440, 10813 },
    sunkenTemple = { 5709 },
    uldaman = { 2748 },
    upperBlackrockSpire = { 10363 },
    wailingCaverns = { 3654 },
    zulfarrak = { 7267 },
}

local byCreature

--- The dungeon a won fight ends, by the encounter ID of the client.
function Runs.ends(encounter)
    if not byCreature then
        byCreature = {}
        for key, creatures in pairs(Runs.finals) do
            for _, creature in ipairs(creatures) do
                byCreature[creature] = key
            end
        end
    end
    for _, creature in ipairs(addon.EncounterData[encounter] or {}) do
        if byCreature[creature] then
            return byCreature[creature]
        end
    end
end

function Runs.of(core)
    if not core.guildRuns or core.guildRuns.core ~= core then
        core.guildRuns = setmetatable({ core = core }, Runs)
    end
    return core.guildRuns
end

--- Members of the guild in the group, the player included.
function Runs:guildmates()
    local core, api = self.core, self.core.platform.api
    local unit, last = "party", 4
    if core.platform:read(api.IsInRaid) == true then
        unit, last = "raid", 40
    end
    local count = 1
    for index = 1, last do
        local guid = core.platform:read(api.UnitGUID, unit .. index)
        if type(guid) == "string" and guid ~= core.character and core.roster.members[guid] then
            count = count + 1
        end
    end
    return count
end

local function combat(self)
    local profile = self.core.profiles:localProfile(self.core.character)
    local value = profile and profile.combat
    return type(value) == "table" and value.observedAt and value or nil
end

--- A fight won, by its encounter ID.
function Runs:won(encounter)
    local core = self.core
    local key = type(encounter) == "number" and Runs.ends(encounter)
    local at = key and core:verified() and core.platform:serverTime()
    if not at then
        return
    end
    -- The client may hide who is in the group until the fight is over: the
    -- count is taken again when it is written down.
    self.pending = { key = key, at = at, mates = self:guildmates() }
end

function Runs:record(run)
    local held = combat(self)
    if not held then
        return false
    end
    local at = self.core.platform:serverTime()
    local runs = type(held.runs) == "table" and held.runs or { since = run.at }
    local values = {}
    for _, old in ipairs(runs) do
        if old.key == run.key and run.at - old.at < Runs.again then
            return false
        elseif at - old.at < Runs.days * 86400 then
            values[#values + 1] = old
        end
    end
    table.insert(values, 1, { key = run.key, at = run.at, mates = run.mates })
    values[Runs.limit + 1] = nil
    values.since = runs.since
    held.runs = values
    self.core.profiles:publishCombat(held, at)
    return true
end

function Runs:tick(now)
    if now < (self.nextLook or 0) or self.core.platform:inCombat() or not self.core:verified() then
        return
    end
    self.nextLook = now + 3
    local run = self.pending
    if run then
        run.mates = math.max(run.mates, self:guildmates())
        self.pending = nil
        self:record(run)
        return
    end
    -- From when this character's runs are counted: without it an empty list
    -- could also mean an older version.
    local held = not self.started and combat(self)
    if held then
        self.started = true
        if type(held.runs) ~= "table" then
            -- It leaves with the next change of the profile, not on its own.
            held.runs = { since = self.core.platform:serverTime() }
        end
    end
end
