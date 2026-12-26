local _, addon = ...
local Data = addon.DungeonData
local Catalogue = {}
addon.DungeonCatalogue = Catalogue

local questsByDungeon, chainSteps = {}, {}
for id, quest in pairs(Data.quests) do
    for _, key in ipairs(quest.dungeons) do
        local ids = questsByDungeon[key] or {}
        questsByDungeon[key] = ids
        ids[#ids + 1] = id
        local steps = chainSteps[key] or {}
        chainSteps[key] = steps
        for _, prerequisites in ipairs({ quest.all or {}, quest.any or {} }) do
            for _, prerequisite in ipairs(prerequisites) do
                local nextSteps = steps[prerequisite] or {}
                steps[prerequisite] = nextSteps
                nextSteps[#nextSteps + 1] = id
            end
        end
    end
end
for _, steps in pairs(chainSteps) do
    for _, ids in pairs(steps) do
        table.sort(ids)
    end
end

function Catalogue.nextQuests(key, id)
    return chainSteps[key] and chainSteps[key][id] or {}
end

function Catalogue.quest(id)
    return Data.quests[id]
end

function Catalogue.names(key)
    return Data.instances[key].names
end

function Catalogue.bosses(key)
    return key and Data.instances[key].bosses or nil
end

function Catalogue.equipment(key)
    return key and Data.instances[key].equipment or nil
end

-- The name in the client's language where the client knows the area.
function Catalogue.name(platform, key)
    local entry = Data.instances[key]
    local map = platform.api.C_Map
    local name = entry.area and map and platform:read(map.GetAreaInfo, entry.area)
    return addon.Profile.validText(name, 160) and name or entry.names[1]
end

-- Every dungeon by level, then the raids.
local journal
function Catalogue.journal()
    if not journal then
        journal = {}
        for key, entry in pairs(Data.instances) do
            journal[#journal + 1] = {
                key = key,
                name = entry.names[1],
                raid = entry.raid == true,
                low = entry.level and entry.level[1] or 0,
                high = entry.level and entry.level[2] or 0,
                zone = entry.zone,
                map = entry.map,
            }
        end
        table.sort(journal, function(a, b)
            if a.raid ~= b.raid then
                return b.raid
            elseif a.low ~= b.low then
                return a.low < b.low
            elseif a.high ~= b.high then
                return a.high < b.high
            end
            return a.name < b.name
        end)
    end
    return journal
end

-- Drop groups of a dungeon: the encounters in the order they are met, the
-- containers, the other named creatures (common) and the shared drops.
local dropLists = {}
function Catalogue.lootGroups(key)
    if not key or not Data.instances[key] then
        return nil
    end
    if not dropLists[key] then
        local entry, groups, sources = Data.instances[key], {}, {}
        local position, rares = {}, {}
        for index, id in ipairs(entry.encounters or {}) do
            position[id] = index
        end
        for _, id in ipairs(entry.rares or {}) do
            rares[id] = true
        end
        local function collect(kind, list, names, common)
            local ordered = {}
            for id, items in pairs(list or {}) do
                local index = kind == "boss" and position[id] or nil
                if kind ~= "boss" or (index == nil) == common then
                    ordered[#ordered + 1] = {
                        id = id,
                        kind = kind,
                        items = items,
                        name = names and names[id],
                        portrait = kind == "boss" and Data.bossPortraits[id] or nil,
                        -- The game shows "??" for a raid boss.
                        level = kind == "boss" and (Data.bossLevels[id] or index and entry.raid and "??")
                            or nil,
                        index = index,
                        rare = index and rares[id] or nil,
                        common = common or nil,
                    }
                end
            end
            table.sort(ordered, function(a, b)
                if a.index ~= b.index then
                    return a.index < b.index
                end
                return (a.name or "") == (b.name or "") and a.id < b.id or (a.name or "") < (b.name or "")
            end)
            for _, group in ipairs(ordered) do
                groups[#groups + 1] = group
                for _, item in ipairs(group.items) do
                    local itemSources = sources[item] or {}
                    itemSources[#itemSources + 1] = group
                    sources[item] = itemSources
                end
            end
        end
        collect("boss", entry.bosses, Data.bossNames, false)
        collect("container", entry.containers, Data.containerNames)
        collect("boss", entry.bosses, Data.bossNames, true)
        collect("zone", entry.zoneDrops and { [1] = entry.zoneDrops })
        local items = {}
        for id in pairs(sources) do
            items[#items + 1] = id
        end
        table.sort(items)
        dropLists[key] = { groups = groups, sources = sources, items = items }
    end
    return dropLists[key]
end

function Catalogue.drops(key)
    local list = Catalogue.lootGroups(key)
    return list and list.items
end

function Catalogue.sources(key, id)
    local list = Catalogue.lootGroups(key)
    return list and list.sources[id] or {}
end

function Catalogue.sourceName(group)
    return addon.GameNames.npc(group.name, true) or addon.L.activityLootSources[group.kind]
end

function Catalogue.questIDs(byKey)
    local ids, seen = {}, {}
    for key in pairs(byKey) do
        for _, id in ipairs(questsByDungeon[key] or {}) do
            if not seen[id] then
                ids[#ids + 1], seen[id] = id, true
            end
        end
    end
    table.sort(ids)
    return ids
end

function Catalogue.forActivities(platform, activities)
    local names, maps, byActivity, byKey = {}, {}, {}, {}
    if #activities == 0 then
        return byActivity, byKey
    end
    local normalize = addon.NameCatalog.key
    local map = platform.api.C_Map
    local function add(name, key)
        if addon.Profile.validText(name, 160) then
            name = normalize(name)
            local previous = names[name]
            names[name] = (previous == nil or previous == key) and key or false
        end
    end
    for key, entry in pairs(Data.instances) do
        if entry.map then
            maps[entry.map] = key
        end
        if entry.area and map then
            add(platform:read(map.GetAreaInfo, entry.area), key)
        end
        for _, name in ipairs(entry.names) do
            add(name, key)
        end
    end
    for _, activity in ipairs(activities) do
        local key = maps[activity.mapID]
            or names[normalize(activity.name)]
            or names[normalize(activity.fullName)]
        if key then
            byActivity[activity.id] = key
            byKey[key] = byKey[key] or activity
        end
    end
    return byActivity, byKey
end

-- Dungeons in the middle of Alliance lands, never a first advice for the Horde.
local farFromHorde = { hallOfThanes = true, deadmines = true, stockade = true, gnomeregan = true }

--- The dungeon to aim at when no quest or reward points to one: the last one
--- opened to `level`, else the first to come. Returns its key and level range.
function Catalogue.forLevel(level)
    local choice, range
    for key, entry in pairs(Data.instances) do
        local own = entry.level
        if own and not entry.raid and not farFromHorde[key] and own[2] >= level then
            local better = not range
            if range then
                local open, chosen = own[1] <= level, range[1] <= level
                if open ~= chosen then
                    better = open
                elseif own[1] ~= range[1] then
                    better = (own[1] > range[1]) == open
                else
                    better = key < choice
                end
            end
            if better then
                choice, range = key, own
            end
        end
    end
    return choice, range
end

--- The Horde quests of a dungeon still to hand in, by level then name: what
--- to prepare before the client lists the dungeon for this character. The
--- second list holds those already in the log.
function Catalogue.ahead(platform, key)
    local rows, taken, seen = {}, {}, {}
    local log = platform.api.C_QuestLog
    for _, id in ipairs(questsByDungeon[key] or {}) do
        local quest = Data.quests[id]
        if
            quest.npc
            and not seen[quest.name]
            and quest.faction ~= "Alliance"
            and not quest.class
            and not (log and platform:read(log.IsQuestFlaggedCompleted, id) == true)
        then
            seen[quest.name] = true
            local list = log and platform:read(log.IsOnQuest, id) == true and taken or rows
            list[#list + 1] = {
                id = id,
                name = addon.GameNames.quest(id, quest.name),
                npc = quest.npc,
                map = quest.map,
                minimum = quest.minimum or 1,
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.minimum ~= b.minimum then
            return a.minimum < b.minimum
        end
        return a.id < b.id
    end)
    return rows, taken
end

function Catalogue.destination(quest, byKey)
    for _, key in ipairs(quest.dungeons) do
        if byKey[key] then
            return byKey[key]
        end
    end
end

local slotNames = {
    INVTYPE_HEAD = { "HeadSlot" },
    INVTYPE_NECK = { "NeckSlot" },
    INVTYPE_SHOULDER = { "ShoulderSlot" },
    INVTYPE_CLOAK = { "BackSlot" },
    INVTYPE_CHEST = { "ChestSlot" },
    INVTYPE_ROBE = { "ChestSlot" },
    INVTYPE_WRIST = { "WristSlot" },
    INVTYPE_HAND = { "HandsSlot" },
    INVTYPE_WAIST = { "WaistSlot" },
    INVTYPE_LEGS = { "LegsSlot" },
    INVTYPE_FEET = { "FeetSlot" },
    INVTYPE_FINGER = { "Finger0Slot", "Finger1Slot" },
    INVTYPE_TRINKET = { "Trinket0Slot", "Trinket1Slot" },
    INVTYPE_WEAPON = { "MainHandSlot", "SecondaryHandSlot" },
    INVTYPE_2HWEAPON = { "MainHandSlot" },
    INVTYPE_WEAPONMAINHAND = { "MainHandSlot" },
    INVTYPE_WEAPONOFFHAND = { "SecondaryHandSlot" },
    INVTYPE_SHIELD = { "SecondaryHandSlot" },
    INVTYPE_HOLDABLE = { "SecondaryHandSlot" },
    INVTYPE_RANGED = { "RangedSlot" },
    INVTYPE_RANGEDRIGHT = { "RangedSlot" },
    INVTYPE_THROWN = { "RangedSlot" },
    INVTYPE_RELIC = { "RangedSlot" },
}

-- Slot, class and subclass from the client's static item table. The read
-- needs no server request; an ID the client does not know returns nil.
local facts = {}
function Catalogue.itemFacts(platform, id)
    local known = facts[id]
    if known then
        return known
    end
    local native = platform.api.C_Item and platform.api.C_Item.GetItemInfoInstant
    if type(native) ~= "function" then
        return nil
    end
    local ok, item, _, subtype, slot, _, class, subclass = pcall(native, id)
    class, subclass = platform:plain(class), platform:plain(subclass)
    if not ok or platform:plain(item) ~= id or type(class) ~= "number" then
        return nil
    end
    slot, subtype = platform:plain(slot), platform:plain(subtype)
    known = {
        invType = type(slot) == "string" and slotNames[slot] and slot or nil,
        class = class,
        subclass = type(subclass) == "number" and subclass or nil,
        subtype = addon.Profile.validText(subtype, 80) and subtype or nil,
    }
    facts[id] = known
    return known
end

-- Catalogue equipment for an inventory slot ("HeadSlot", ...), as rows of
-- { id, dungeons = { key, ... } }. The index is built once per session, when
-- the client can read its static item table.
local slotIndex
-- Builds the slot index; `step` (optional) is called once per catalogue
-- item so a caller can spread the build over frames (the login preload).
local function buildSlotIndex(platform, step)
    local index, rows, found = {}, {}, false
    for _, dungeon in ipairs(Catalogue.journal()) do
        for _, id in ipairs(Data.instances[dungeon.key].equipment or {}) do
            if step then
                step()
            end
            if rows[id] then
                rows[id].dungeons[#rows[id].dungeons + 1] = dungeon.key
            else
                local fact = Catalogue.itemFacts(platform, id)
                if fact and fact.invType then
                    found = true
                    rows[id] = { id = id, dungeons = { dungeon.key } }
                    for _, name in ipairs(slotNames[fact.invType]) do
                        index[name] = index[name] or {}
                        index[name][#index[name] + 1] = rows[id]
                    end
                end
            end
        end
    end
    return found and index or nil
end

--- Prepares the slot index ahead of the first Per me scan. True when the
--- index is ready (or the client cannot read its item table yet).
function Catalogue.prepareSlots(platform, step)
    if not slotIndex then
        slotIndex = buildSlotIndex(platform, step)
    end
    return slotIndex ~= nil
end

function Catalogue.slotItems(platform, slot)
    if not slotIndex then
        slotIndex = buildSlotIndex(platform)
        if not slotIndex then
            return {}
        end
    end
    return slotIndex[slot] or {}
end
