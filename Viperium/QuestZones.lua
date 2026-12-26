local _, addon = ...
local Zones = {}
addon.QuestZones = Zones
-- Quests of the catalogue proposed for each zone.
local pickupLimit = 6
local byQuest = {}
for _, quests in pairs(addon.ZoneQuestData) do
    for _, quest in ipairs(quests) do
        byQuest[quest.id] = quest
    end
end

-- UI map IDs and approximate outdoor questing ranges for the Horde.
local ranges = {
    { 1411, 1, 12 },
    { 1412, 1, 12 },
    { 1420, 1, 12 },
    { 2521, 1, 15 },
    { 1413, 10, 25 },
    { 1421, 10, 20 },
    { 1442, 15, 27 },
    { 1440, 19, 30 },
    { 1424, 20, 32 },
    { 1441, 24, 35 },
    { 1417, 30, 40 },
    { 1443, 30, 40 },
    { 1434, 30, 47 },
    { 1418, 35, 45 },
    { 1445, 35, 45 },
    { 1444, 40, 50 },
    { 1446, 40, 50 },
    { 1425, 42, 52 },
    { 1427, 43, 53 },
    { 1435, 38, 48 },
    { 2548, 36, 46 },
    { 2652, 38, 46 },
    { 1448, 48, 57 },
    { 1449, 48, 57 },
    { 1428, 50, 58 },
    { 1422, 51, 60 },
    { 1452, 53, 60 },
    { 1423, 54, 60 },
    { 2482, 54, 60 },
    { 1451, 56, 60 },
}

function Zones.plan(platform, level, current, faction, quests, readOffers, eligible, loadTitle, step)
    if level >= 60 or faction ~= "Horde" then
        return {}
    end
    local byID, byName, rows = {}, {}, {}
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
                byID[id], byName[addon.NameCatalog.key(name)] = row, row
                rows[#rows + 1] = row
            end
        end
    end
    local seen, parentZones = {}, {}
    local log = platform.api.C_QuestLog
    local map = platform.api.C_Map
    local function matchingZone(id)
        if not addon.Profile.id(id) then
            return nil
        end
        if parentZones[id] == nil then
            local parent = id
            for _ = 1, 5 do
                if byID[parent] then
                    parentZones[id] = byID[parent]
                    break
                end
                local info = map and platform:read(map.GetMapInfo, parent)
                local nextParent = type(info) == "table" and platform:plain(info.parentMapID)
                if not addon.Profile.id(nextParent) or nextParent == parent then
                    break
                end
                parent = nextParent
            end
            parentZones[id] = parentZones[id] or false
        end
        return parentZones[id] or nil
    end
    local function appropriate(quest)
        if quest.trivial or quest.daily or quest.meta then
            return false
        end
        local suggested = quest.level or (log and platform:read(log.GetQuestDifficultyLevel, quest.id))
        return not addon.isInteger(suggested, 1, 100) or math.abs(suggested - level) <= 6
    end
    local function record(row, quest)
        if row and not seen[quest.id] and not quest.dungeon then
            seen[quest.id] = true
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
                local fact = quest.zoneFact
                local pickups = row.pickups
                local slot = #pickups + 1
                -- The starter catalog is ordered from the earliest quest.
                -- In the player's own starter zone, keep the closest examples.
                if row.id == current and row.low == 1 then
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
    end
    local function destination(quest, fallback)
        local fact = quest.zoneFact or byQuest[quest.id]
        if not quest.ready and fact and fact.work then
            return byID[fact.work]
        end
        return fallback
    end
    for _, quest in ipairs(quests) do
        if appropriate(quest) then
            local row = quest.source and matchingZone(quest.map) or byName[addon.NameCatalog.key(quest.area)]
            if not row and not quest.source and quest.area then
                local nativeMap = platform:read(platform.api.GetQuestUiMapID, quest.id, true)
                row = matchingZone(nativeMap)
            end
            record(destination(quest, row), quest)
        end
        step()
    end
    table.sort(rows, function(a, b)
        if a.active + a.readyCount ~= b.active + b.readyCount then
            return a.active + a.readyCount > b.active + b.readyCount
        end
        if a.fit ~= b.fit then
            return a.fit > b.fit
        end
        return a.id < b.id
    end)
    for index = 1, math.min(5, #rows) do
        local row = rows[index]
        for i, offer in ipairs(readOffers(row.id) or {}) do
            if matchingZone(offer.map) == row and appropriate(offer) then
                record(destination(offer, row), offer)
            end
            if i % 8 == 0 then
                step()
            end
        end
    end
    for _, row in ipairs(rows) do
        for index, quest in ipairs(addon.ZoneQuestData[row.id] or {}) do
            if quest.level > level + 6 then
                break
            end
            if quest.level >= level - 6 and not seen[quest.id] and eligible(quest) then
                record(row, { id = quest.id, source = "zone", zoneFact = quest })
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
    table.sort(rows, function(a, b)
        return a.priority == b.priority and a.id < b.id or a.priority > b.priority
    end)
    local suggested = {}
    for _, row in ipairs(rows) do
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
    return #suggested > 0 and suggested or { rows[1] }
end
