local _, addon = ...
-- Where to go next: the zones for the level of the character, by what there is to do
-- there. The facts are in ViperiumDB/QuestZonesData.lua.
local Zones = {}
addon.QuestZones = Zones

local Data = addon.QuestZonesData
local ranges = Data.ranges
-- Quests of the catalogue proposed for each zone.
local pickupLimit = 6
local byQuest = {}
for _, quests in pairs(addon.ZoneQuestData) do
    for _, quest in ipairs(quests) do
        byQuest[quest.id] = quest
    end
end

-- The zones of a level with what the character has to do there.
local Survey = {}
Survey.__index = Survey

function Survey.new(platform, level, current)
    local self = setmetatable({
        platform = platform,
        level = level,
        current = current,
        rows = {},
        byID = {},
        byName = {},
        -- The quests counted so far, and the zone of each map asked for.
        seen = {},
        zones = {},
    }, Survey)
    for _, range in ipairs(ranges) do
        local id, low, high = unpack(range)
        if level >= low and level <= high then
            local name = addon.NameCatalog.zoneName(platform, id)
                or (id == current and addon.L.rewardProfessionZones[id])
            if name then
                local row = {
                    id = id,
                    map = id,
                    name = name,
                    kind = "zone",
                    goal = "level",
                    low = low,
                    high = high,
                    active = 0,
                    readyCount = 0,
                    available = 0,
                    potential = 0,
                    potentialWork = 0,
                    pickups = {},
                    remoteStarts = {},
                    examples = {},
                    fit = (id == current and 4 or 0) - math.abs(level - (low + high) / 2) / 2,
                }
                self.byID[id], self.byName[addon.NameCatalog.key(name)] = row, row
                self.rows[#self.rows + 1] = row
            end
        end
    end
    return self
end

-- The zone a map belongs to: itself or the first of those above it.
function Survey:zoneOf(id)
    if not addon.Profile.id(id) then
        return nil
    end
    local platform, zones = self.platform, self.zones
    local map = platform.api.C_Map
    if zones[id] == nil then
        local parent = id
        for _ = 1, 5 do
            if self.byID[parent] then
                zones[id] = self.byID[parent]
                break
            end
            local info = map and platform:read(map.GetMapInfo, parent)
            local nextParent = type(info) == "table" and platform:plain(info.parentMapID)
            if not addon.Profile.id(nextParent) or nextParent == parent then
                break
            end
            parent = nextParent
        end
        zones[id] = zones[id] or false
    end
    return zones[id] or nil
end

function Survey:appropriate(quest)
    if quest.trivial or quest.daily or quest.meta then
        return false
    end
    local log = self.platform.api.C_QuestLog
    local suggested = quest.level or (log and self.platform:read(log.GetQuestDifficultyLevel, quest.id))
    return not addon.isInteger(suggested, 1, 100) or math.abs(suggested - self.level) <= 6
end

-- Keeps the first quests of the catalogue to take in a zone.
function Survey:addPickup(row, fact)
    local level, pickups = self.level, row.pickups
    local slot = #pickups + 1
    -- The starter catalog is ordered from the earliest quest.
    -- In the player's own starter zone, keep the closest examples.
    if row.id == self.current and row.low == 1 then
        local distance = math.abs(fact.level - level)
        for index, previous in ipairs(pickups) do
            if distance < math.abs(previous.level - level) then
                slot = index
                break
            end
        end
    end
    if slot <= pickupLimit then
        table.insert(pickups, slot, fact)
        pickups[pickupLimit + 1] = nil
    end
end

-- Counts a quest in a zone, once: ready to hand in, of the catalogue (zoneFact), on
-- offer (source) or in the journal.
function Survey:record(row, quest)
    if not row or self.seen[quest.id] or quest.dungeon then
        return
    end
    self.seen[quest.id] = true
    if quest.ready then
        row.readyCount = row.readyCount + 1
        row.xp = (row.xp or 0) + (quest.xp or 0)
        if not quest.source then
            row.turnIns = row.turnIns or {}
            row.turnIns[quest.id] = true
        end
        return
    end
    if quest.zoneFact then
        row.potential = row.potential + 1
        if quest.zoneFact.work then
            row.potentialWork = row.potentialWork + 1
        end
        self:addPickup(row, quest.zoneFact)
    elseif quest.source then
        row.available = row.available + 1
    else
        row.active = row.active + 1
    end
    local fact = quest.zoneFact or byQuest[quest.id]
    local started = quest.source and (fact and fact.start or quest.map)
    if started and started ~= row.id then
        row.remoteStarts[started] = true
    end
    if not quest.zoneFact and #row.examples < 4 then
        row.examples[#row.examples + 1] =
            { name = quest.name, start = started, id = quest.id, offered = quest.source ~= nil }
    end
end

-- The zone where a quest is done, when the catalogue knows it; else the one where
-- it was found.
function Survey:destination(quest, fallback)
    local fact = quest.zoneFact or byQuest[quest.id]
    if not quest.ready and fact and fact.work then
        return self.byID[fact.work]
    end
    return fallback
end

-- The quests of the journal and those on offer here.
function Survey:readQuests(quests, step)
    local platform = self.platform
    for _, quest in ipairs(quests) do
        if self:appropriate(quest) then
            local row = quest.source and self:zoneOf(quest.map)
                or self.byName[addon.NameCatalog.key(quest.area)]
            if not row and not quest.source and quest.area then
                local nativeMap = platform:read(platform.api.GetQuestUiMapID, quest.id, true)
                row = self:zoneOf(nativeMap)
            end
            self:record(self:destination(quest, row), quest)
        end
        step()
    end
end

local function busier(a, b)
    if a.active + a.readyCount ~= b.active + b.readyCount then
        return a.active + a.readyCount > b.active + b.readyCount
    end
    if a.fit ~= b.fit then
        return a.fit > b.fit
    end
    return a.id < b.id
end

-- What the client offers on the maps of the five zones with most to do.
function Survey:readOffers(offersOf, step)
    local rows = self.rows
    table.sort(rows, busier)
    for index = 1, math.min(5, #rows) do
        local row = rows[index]
        for i, offer in ipairs(offersOf(row.id) or {}) do
            if self:zoneOf(offer.map) == row and self:appropriate(offer) then
                self:record(self:destination(offer, row), offer)
            end
            if i % 8 == 0 then
                step()
            end
        end
    end
end

-- The quests of the catalogue for this level, then how much each zone is worth.
function Survey:readCatalogue(eligible, step)
    local level = self.level
    for _, row in ipairs(self.rows) do
        for index, quest in ipairs(addon.ZoneQuestData[row.id] or {}) do
            if quest.level > level + 6 then
                break
            end
            if quest.level >= level - 6 and not self.seen[quest.id] and eligible(quest) then
                self:record(row, { id = quest.id, source = "zone", zoneFact = quest })
            end
            if index % 20 == 0 then
                step()
            end
        end
        local xp = row.xp or 0
        row.xp = xp > 0 and xp or nil
        local content = row.active * 3 + row.available * 3 + row.potential + row.potentialWork
        row.priority = (content > 0 and 80 or row.readyCount > 0 and 40 or 20)
            + row.fit
            + math.min(30, math.sqrt(content) * 5 + row.readyCount)
    end
end

local function first(a, b)
    return a.priority == b.priority and a.id < b.id or a.priority > b.priority
end

-- The three best zones with something to do, their quests by name.
function Survey:suggested(loadTitle)
    local suggested = {}
    table.sort(self.rows, first)
    for _, row in ipairs(self.rows) do
        if row.active + row.available + row.readyCount + row.potential > 0 then
            suggested[#suggested + 1] = row
            for _, quest in ipairs(row.pickups) do
                local name = loadTitle(quest.id)
                if name then
                    row.examples[#row.examples + 1] = {
                        id = quest.id,
                        name = name,
                        start = quest.start,
                        catalogued = true,
                        elite = quest.elite,
                    }
                end
            end
            if #suggested == 3 then
                break
            end
        end
    end
    -- One range-only suggestion is enough when the journal and map reveal no quests.
    return #suggested > 0 and suggested or { self.rows[1] }
end

--- The zones to suggest at a level, at most three, the best first. quests: those the
--- scan of the advice found outside the dungeons; offersOf(map): what the client offers
--- there; eligible(fact): whether the character can take a quest of the catalogue;
--- loadTitle(id): its name, nil while it loads; step() lets the game draw.
function Zones.plan(platform, level, current, faction, quests, offersOf, eligible, loadTitle, step)
    if level >= 60 or faction ~= "Horde" then
        return {}
    end
    local survey = Survey.new(platform, level, current)
    survey:readQuests(quests, step)
    survey:readOffers(offersOf, step)
    survey:readCatalogue(eligible, step)
    return survey:suggested(loadTitle)
end
