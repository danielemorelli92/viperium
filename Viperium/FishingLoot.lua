local _, addon = ...
local Data = addon.FishingData

-- What a fishing race can score in a zone: how often each item is caught,
-- how many times it comes up while the race lasts and the points suggested
-- for it. Pure logic: the page is FishingLootView.lua.
local Loot = {}
addon.FishingLoot = Loot

-- A cast with its bite takes about 22 seconds: 160 catches an hour, between
-- the 120 and the 200 that players report on Forever.
Loot.secondsPerCatch = 22.5
-- The character's own catches replace the published figures of a zone from
-- this many on; an item needs a few of its own to be measured.
Loot.measuredCatches, Loot.measuredItem = 200, 5
-- The guild's catches replace a published Forever sample of the same size, and
-- any sample from this many on.
Loot.guildCatches = 1000
-- Published figures from fewer catches than this are marked as uncertain.
Loot.fewCatches = 300
-- Points grow faster than rarity: twice as rare is worth 2.5 times as much.
Loot.exponent = 1.3
-- Special scores, from the smallest trophy of a family to the largest.
Loot.special = { 100, 125, 150 }
Loot.ringPoints, Loot.trunkPoints, Loot.unknownPoints = 200, 25, 3
local maxZones, maxItems = 48, 64

function Loot.catches(minutes)
    return math.floor((tonumber(minutes) or 0) * 60 / Loot.secondsPerCatch)
end

local function counts(settings, zone)
    local zones = settings and settings.fishingCounts
    if type(zones) ~= "table" then
        return nil
    end
    for _, row in ipairs(zones) do
        if type(row) == "table" and row.zone == zone and type(row.items) == "table" then
            return row
        end
    end
end

--- Counts one item the character fished in `zone`.
function Loot.count(settings, zone, id)
    if not settings or not addon.Profile.id(zone) or not addon.Profile.id(id) then
        return
    end
    if type(settings.fishingCounts) ~= "table" then
        settings.fishingCounts = {}
    end
    local row = counts(settings, zone)
    if not row then
        if #settings.fishingCounts >= maxZones then
            table.remove(settings.fishingCounts, 1)
        end
        row = { zone = zone, total = 0, items = {} }
        table.insert(settings.fishingCounts, row)
    end
    row.total = (tonumber(row.total) or 0) + 1
    if not row.items[id] then
        local size = 0
        for _ in pairs(row.items) do
            size = size + 1
        end
        if size >= maxItems then
            return
        end
    end
    row.items[id] = (tonumber(row.items[id]) or 0) + 1
end

-- The catches that replace the published figures of a zone, and whose they
-- are: the guild's together (`guild`, FieldData.fishing) as soon as they weigh
-- as much as the published ones, else the character's own.
local function measured(settings, zone, guild)
    local own, data = counts(settings, zone), Data.zones[zone]
    local needed = Loot.measuredCatches
    if data and data.forever then
        needed = math.max(needed, math.min(data.catches or 0, Loot.guildCatches))
    end
    if guild and guild.others and guild.total >= needed then
        return guild, "guild"
    elseif own and own.total >= Loot.measuredCatches then
        return own, "mine"
    end
end

--- The share of a fish in the zone by the catches made in game, nil while
--- they are too few to replace the published ones.
function Loot.measuredShare(zone, id, guild)
    local row = measured(nil, zone, guild)
    return row and (row.items[id] or 0) * 100 / row.total or nil
end

--- Where the percentages of a zone come from: "guild", "mine", "forever",
--- "classic" or "none", and the catches behind them when known.
function Loot.source(settings, zone, guild)
    local own, data = counts(settings, zone), Data.zones[zone]
    local best, source = measured(settings, zone, guild)
    if best then
        return source, best.total
    elseif data and data.forever then
        return "forever", data.catches
    elseif data and data.waters then
        return "classic"
    end
    return "none", own and own.total or nil
end

local function tier(position, size)
    return Loot.special[size == 1 and 1 or math.ceil(position * #Loot.special / size)]
end

local function group(id)
    if Data.junk[id] then
        return "junk"
    elseif Data.singles[id] or Data.trunks[id] or Data.contest[id] then
        return "rare"
    end
    return "fish"
end

--- Everything known for a zone. Each entry has `id`, `group` ("fish", "rare"
--- or "junk") and, when known, `percent` of the zone's catches, `place` and
--- `placePercent` for the water where it is caught most, and `tier` for a
--- trophy. `guild` holds the catches of the whole guild there, if known.
function Loot.entries(settings, zone, guild)
    local data = Data.zones[zone] or {}
    local entries, byID = {}, {}
    local function add(id)
        local entry = byID[id]
        if not entry then
            entry = { id = id, group = group(id) }
            byID[id], entries[#entries + 1] = entry, entry
        end
        return entry
    end
    for _, row in ipairs(data.forever or {}) do
        add(row[1]).percent = row[2]
    end
    local waters = data.waters or {}
    for _, water in ipairs(waters) do
        for index = 2, #water do
            local id, percent = water[index][1], water[index][2]
            local entry = add(id)
            if not data.forever and #waters == 1 then
                entry.percent = percent
            elseif percent > (entry.placePercent or 0) then
                entry.place, entry.placePercent = water[1], percent
            end
        end
    end
    for _, id in ipairs(data.pools or {}) do
        add(id).pool = true
    end
    for _, id in ipairs(data.others or {}) do
        add(id)
    end
    for _, id in ipairs(data.rare or {}) do
        local family = Data.trophies[id]
        if family then
            for position, trophy in ipairs(family) do
                local entry = add(trophy)
                entry.group, entry.tier = "rare", tier(position, #family)
            end
        else
            local entry = add(id)
            entry.pool = Data.trunks[id]
            entry.tier = Data.singles[id] and Loot.special[1] or nil
            if id == Data.ring then
                entry.tier = Loot.ringPoints
            end
        end
    end
    for _, id in ipairs(data.junk or {}) do
        add(id)
    end
    local best = measured(settings, zone, guild)
    local caught = best or guild or counts(settings, zone)
    if caught then
        for id, amount in pairs(caught.items) do
            local entry = add(id)
            if best and amount >= Loot.measuredItem then
                entry.percent, entry.place, entry.placePercent = amount * 100 / best.total, nil, nil
            end
            -- An unlisted item seen a few times is a chance find.
            if not entry.percent and not entry.placePercent and entry.group == "fish" then
                entry.seen = amount
            end
        end
    end
    for _, id in ipairs(addon.CompetitionLoot.observed(settings, 1, zone)) do
        if not byID[id] then
            add(id).seen = 1
        end
    end
    for _, entry in ipairs(entries) do
        -- Named only when the water makes a real difference.
        if entry.percent and (entry.placePercent or 0) < entry.percent * 1.5 then
            entry.place, entry.placePercent = nil, nil
        end
    end
    return entries
end

--- The share a fish has where it is caught best: an angler goes there.
function Loot.share(entry)
    if entry.percent or entry.placePercent then
        return math.max(entry.percent or 0, entry.placePercent or 0)
    end
end

local function round(points)
    if points >= 100 then
        return math.floor(points / 25 + 0.5) * 25
    elseif points >= 20 then
        return math.floor(points / 5 + 0.5) * 5
    end
    return math.max(1, math.floor(points + 0.5))
end

--- Suggested points by item for a race of `minutes`, and the items among
--- them with a special score: trophies, and whatever an angler catches less
--- than once on average in the whole race. Junk and unlisted finds get none.
function Loot.suggest(entries, minutes)
    local catches, best, known = Loot.catches(minutes), 0, false
    for _, entry in ipairs(entries) do
        if entry.group == "fish" and Loot.share(entry) then
            best, known = math.max(best, Loot.share(entry)), true
        end
    end
    best = math.min(best, 60)
    local points, special = {}, {}
    for _, entry in ipairs(entries) do
        local share, id = Loot.share(entry), entry.id
        local value = share and best > 0 and round(math.max(1, best / share) ^ Loot.exponent)
        if entry.group == "junk" or Data.contest[id] or entry.seen then
            value = nil
        elseif entry.tier then
            special[id], value = true, math.max(entry.tier, value or 0)
        elseif Data.trunks[id] then
            value = value or Loot.trunkPoints
        elseif not share then
            value = known and Loot.unknownPoints or 1
        elseif catches * share / 100 < 1 then
            special[id], value = true, math.max(Loot.special[1], value)
        end
        points[id] = value and math.min(value, addon.CompetitionModel.maximumRulePoints) or nil
    end
    return points, special
end

--- Rules for a race from the suggestions, the most common catches first, and
--- at most as many as a race can hold.
function Loot.rules(entries, minutes)
    local points = Loot.suggest(entries, minutes)
    local rules = {}
    for _, entry in ipairs(entries) do
        if points[entry.id] then
            rules[#rules + 1] = { id = entry.id, points = points[entry.id] }
        end
    end
    table.sort(rules, function(a, b)
        return a.points < b.points or (a.points == b.points and a.id < b.id)
    end)
    for index = #rules, addon.CompetitionModel.maximumRules + 1, -1 do
        rules[index] = nil
    end
    return rules
end

--- What one angler makes on average in the race with these rules: catches,
--- points from the items with a known percentage and how many scored items
--- have none.
function Loot.preview(entries, rules, minutes)
    local catches, total, unknown, scored = Loot.catches(minutes), 0, 0, 0
    local byID = {}
    for _, entry in ipairs(entries) do
        byID[entry.id] = entry
        total = total + (entry.percent or entry.placePercent or 0)
    end
    -- The best waters of a zone add up to more than one catch per cast.
    local scale = total > 100 and 100 / total or 1
    for _, rule in ipairs(rules) do
        local entry = byID[rule.id]
        local percent = entry and (entry.percent or entry.placePercent)
        if percent then
            scored = scored + catches * percent * scale / 100 * rule.points
        else
            unknown = unknown + 1
        end
    end
    return catches, math.floor(scored + 0.5), unknown
end
