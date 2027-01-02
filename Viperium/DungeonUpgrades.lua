local _, addon = ...
local Catalogue, Loot = addon.DungeonCatalogue, addon.DungeonLoot
-- What the loot of the dungeons is worth for this character. One set of
-- answers for every dungeon page, compared a few items per refresh and kept
-- until the equipment, the statistics or the chosen profile change.
local Upgrades = {}
Upgrades.__index = Upgrades
addon.DungeonUpgrades = Upgrades

-- Work per refresh (0.5 s), and how often an item the client cannot load is
-- tried again.
local measuresPerRefresh, maximumTries = 12, 20
local budget = 4 -- milliseconds

function Upgrades.of(core)
    if not core.dungeonUpgrades then
        core.dungeonUpgrades = setmetatable({ core = core, values = {}, tries = {}, cursor = 1 }, Upgrades)
    end
    return core.dungeonUpgrades
end

function Upgrades:member()
    local roster = self.core.roster
    return roster and roster.members and roster.members[self.core.character]
end

--- The character's level now; the roster may still have the last one.
function Upgrades:level()
    local platform, member = self.core.platform, self:member()
    local level = platform:read(platform.api.UnitLevel, "player")
    return addon.isInteger(level, 1, 1000) and level or member and member.level
end

function Upgrades:currentBuilds(service, member)
    if not self.builds then
        local builds = Loot.builds(service, member)
        if builds.loadout or builds.active then
            self.builds = builds
        end
    end
    return self.builds
end

--- The contexts of the builds the loot is compared for, once they are known.
function Upgrades:contexts()
    local builds, list = self.builds or {}, {}
    for _, loadout in pairs({
        builds.loadout or builds.active or false,
        builds.second and builds.second.loadout or false,
        builds.other and builds.other.loadout or false,
    }) do
        list[#list + 1] = loadout and loadout.context or nil
    end
    return list
end

--- The upgrades known so far among some items.
function Upgrades:count(items)
    local count = 0
    for _, id in ipairs(items or {}) do
        count = count + (self.values[id] and 1 or 0)
    end
    return count
end

--- The items of a dungeon worth getting, the largest gain first and few per
--- slot: those its advice (a row of Activities) already lists, or the ones
--- known so far.
function Upgrades:best(key, row)
    if row and row.loot then
        return row.loot.useful or row.loot.upgrades
    end
    local rows = {}
    for _, id in ipairs(Catalogue.equipment(key) or {}) do
        rows[#rows + 1] = self.values[id] or nil
    end
    return Loot.fewPerSlot(rows)
end

-- Forgets the answers given for another equipment or character.
function Upgrades:follow(service, member)
    if
        self.service ~= service
        or self.revision ~= service.personalRevision
        or self.profile ~= service.chosenProfile
        or self.owner ~= self.core.character
        or self.measuredLevel ~= member.level
    then
        self.service, self.revision = service, service.personalRevision
        self.profile = service.chosenProfile
        self.owner, self.measuredLevel = self.core.character, member.level
        self.values, self.tries, self.builds, self.cursor = {}, {}, nil, 1
    end
end

--- True once every item of the list has its answer.
function Upgrades:done(items)
    for _, id in ipairs(items or {}) do
        if self.values[id] == nil then
            return false
        end
    end
    return true
end

--- Compares a few of the items; true when a new upgrade is known.
function Upgrades:measure(items)
    local core = self.core
    local service, member = core.upgrades, self:member()
    if not service or not member or (core.profiles and core.profiles.equipmentComparisonPending) then
        return false
    end
    self:follow(service, member)
    local changed, left = false, measuresPerRefresh
    local platform = core.platform
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    for _ = 1, #items do
        local id = items[self.cursor]
        if not id then
            id, self.cursor = items[1], 1
        end
        self.cursor = self.cursor % #items + 1
        if self.values[id] == nil then
            local builds = self:currentBuilds(service, member)
            if not builds then
                return changed
            end
            local value, pending = Loot.value(id, service, builds)
            local tries = (self.tries[id] or 0) + 1
            self.tries[id] = tries
            if value then
                self.values[id], changed = value, true
            elseif not pending or tries >= maximumTries then
                self.values[id] = false
            end
            left = left - 1
            local elapsed = started and platform:read(timer)
            if left == 0 or (elapsed and elapsed - started >= budget) then
                break
            end
        end
    end
    return changed
end
