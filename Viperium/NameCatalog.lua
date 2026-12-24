local _, addon = ...
local Catalog = {}
addon.NameCatalog = Catalog

local accents = {
    ["à"] = "a",
    ["è"] = "e",
    ["é"] = "e",
    ["ì"] = "i",
    ["ò"] = "o",
    ["ù"] = "u",
    ["À"] = "a",
    ["È"] = "e",
    ["É"] = "e",
    ["Ì"] = "i",
    ["Ò"] = "o",
    ["Ù"] = "u",
}

function Catalog.key(text)
    return addon.asciiLower(addon.trim(text or ""):gsub("\195[\128-\191]", accents))
end

function Catalog.results(rows, query)
    local key, matches = Catalog.key(query), {}
    for _, row in ipairs(rows) do
        if
            Catalog.key(row.name):find(key, 1, true)
            or Catalog.key(row.detail):find(key, 1, true)
            or (row.original and Catalog.key(row.original):find(key, 1, true))
        then
            matches[#matches + 1] = row
        end
    end
    table.sort(matches, function(a, b)
        local left, right = Catalog.key(a.name), Catalog.key(b.name)
        if (left == key) ~= (right == key) then
            return left == key
        end
        if left ~= right then
            return left < right
        end
        if (a.detail or "") ~= (b.detail or "") then
            return (a.detail or "") < (b.detail or "")
        end
        return a.id < b.id
    end)
    return matches
end

-- The name to show and, when it is a translation, the original one.
local function shown(name, original)
    return name, name ~= original and original or nil
end

function Catalog.itemName(platform, id)
    local items = platform.api.C_Item
    local name = items and platform:read(items.GetItemNameByID, id)
    if not name and items then
        name = platform:read(items.GetItemInfo, id)
    end
    local cache = addon.ReadCache
    if addon.Profile.validText(name, 180) then
        if cache then
            cache.rememberName("item", id, name)
        end
    else
        -- Loaded in an earlier session: the caller does not request it again.
        name = cache and cache.name("item", id)
    end
    if name then
        return shown(addon.GameNames.item(name), name)
    end
end

function Catalog.isRecipe(platform, id)
    local api = platform.api
    local classes = api.Enum and api.Enum.ItemClass
    local native = api.C_Item and api.C_Item.GetItemInfoInstant
    if classes and type(native) == "function" then
        local ok, _, _, _, _, _, class = pcall(native, id)
        class = ok and platform:plain(class)
        if type(class) == "number" and type(classes.Recipe) == "number" then
            return class == classes.Recipe
        end
    end
end

function Catalog.items(core, query, seeds)
    local platform, rows, seen = core.platform, {}, {}
    local native = platform.api.C_Item
    local key = Catalog.key(query)
    local function add(id, cachedLink)
        if not addon.Profile.id(id) or seen[id] then
            return
        end
        seen[id] = true
        local name, link = addon.DeliveryReader.itemInfo(platform, cachedLink or id)
        local original
        if name then
            name, original = shown(addon.GameNames.item(name), name)
        else
            name, original = Catalog.itemName(platform, id)
        end
        if not name and type(cachedLink) == "string" then
            name = cachedLink:match("|h%[([^|]+)%]|h")
            name, original = shown(addon.GameNames.item(name), name)
        end
        if
            addon.Profile.validText(name, 180)
            and addon.GameNames.searchKey(name, original):find(key, 1, true)
        then
            local level = native and platform:read(native.GetDetailedItemLevelInfo, cachedLink or link or id)
            local detail
            if addon.isInteger(level, 1, 100000) then
                detail = addon.L.pickerItemLevel:format(level)
            end
            rows[#rows + 1] = {
                id = id,
                name = name,
                original = original,
                detail = detail,
                link = cachedLink or link,
                item = true,
            }
        end
    end
    if native and #query > 1 and not query:match("^%d+$") and not query:find("|", 1, true) then
        -- The client finds an item only by its original name.
        local wanted = addon.GameNames.originalItem(query) or query
        local id = platform:read(native.GetItemIDForItemInfo, wanted)
        if not addon.Profile.id(id) then
            local _, link = addon.DeliveryReader.itemInfo(platform, wanted)
            id = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
        end
        add(id)
    end
    for _, id in ipairs(seeds or {}) do
        add(id)
    end
    local private = core.private and core.private:record()
    for _, category in ipairs({ "bags", "bank" }) do
        local snapshot = private and private[category]
        for _, container in pairs(snapshot and snapshot.containers or {}) do
            for _, item in pairs(container.slots or {}) do
                add(item.id, item.link)
            end
        end
    end
    local bags = addon.ContainerReader.indices(platform, "bags") or {}
    local container = platform.api.C_Container
    for _, bag in ipairs(bags) do
        local size = platform:read(container and container.GetContainerNumSlots, bag)
        if addon.isInteger(size, 0, 128) then
            for slot = 1, size do
                local entry = platform:read(container.GetContainerItemInfo, bag, slot)
                if type(entry) == "table" then
                    add(platform:plain(entry.itemID), platform:plain(entry.hyperlink))
                end
            end
        end
    end
    if #rows == 0 and (not native or (not native.GetItemInfo and not native.GetItemNameByID)) then
        return nil, addon.L.pickerItemsUnavailable
    end
    return Catalog.results(rows, query)
end

-- Map names are static client data: read once per session (per client
-- interface and map reader, so test clients do not share them). Unknown
-- maps are read again, the map table may not be loaded yet.
local zoneNames = setmetatable({}, { __mode = "k" })
function Catalog.zoneName(platform, id)
    local map = platform.api.C_Map
    local read = map and map.GetMapInfo
    local known = zoneNames[platform]
    if known and known.read ~= read then
        known = nil
    end
    local name = known and id and known.names[id]
    if name then
        return name
    end
    local info = map and id and platform:read(read, id)
    name = type(info) == "table" and platform:plain(info.name)
    if not addon.Profile.validText(name, 110) then
        return nil
    end
    if not known then
        known = { read = read, names = {} }
        zoneNames[platform] = known
    end
    known.names[id] = name
    return name
end

function Catalog.zones(platform, current)
    local map, rows, seen = platform.api.C_Map, {}, {}
    if not map or (not map.GetMapInfo and not map.GetMapChildrenInfo) then
        return nil, addon.L.pickerZonesUnavailable
    end
    local function add(id, name, parent)
        if addon.Profile.id(id) and not seen[id] and addon.Profile.validText(name, 110) then
            seen[id] = true
            rows[#rows + 1] = { id = id, name = name, detail = parent }
        end
    end
    local roots = { 947, 946, 1414, 1415 }
    local id = current
    for _ = 1, 10 do
        local info = id and platform:read(map.GetMapInfo, id)
        if type(info) ~= "table" then
            break
        end
        local parent = platform:plain(info.parentMapID)
        add(id, platform:plain(info.name), Catalog.zoneName(platform, parent))
        if not addon.Profile.id(parent) or parent == id then
            break
        end
        roots[#roots + 1], id = parent, parent
    end
    local enum = platform.api.Enum and platform.api.Enum.UIMapType
    local visited, parents = {}, {}
    for _, root in ipairs(roots) do
        if not visited[root] then
            visited[root] = true
            local children = platform:read(map.GetMapChildrenInfo, root, enum and enum.Zone or nil, true)
            for i = 1, math.min(type(children) == "table" and #children or 0, 1000) do
                local info = platform:plain(children[i])
                if type(info) == "table" then
                    local child, parent = platform:plain(info.mapID), platform:plain(info.parentMapID)
                    if addon.Profile.id(child) and not seen[child] then
                        if addon.Profile.id(parent) and parents[parent] == nil then
                            parents[parent] = Catalog.zoneName(platform, parent) or false
                        end
                        add(child, platform:plain(info.name), parents[parent] or nil)
                    end
                end
            end
        end
    end
    add(current, Catalog.zoneName(platform, current))
    return rows
end

function Catalog.quests(platform)
    local api, rows = platform.api.C_QuestLog, {}
    local count = api and platform:read(api.GetNumQuestLogEntries)
    if not addon.isInteger(count, 0, 500) or not api.GetInfo or not api.IsOnQuest then
        return nil, addon.L.groupQuestsUnavailable
    end
    local header
    for index = 1, count do
        local info = platform:read(api.GetInfo, index)
        if type(info) == "table" then
            local name, id = platform:plain(info.title), platform:plain(info.questID)
            local named = addon.Profile.validText(name, 160)
            if platform:plain(info.isHeader) == true then
                header = named and name or nil
            elseif named and addon.Profile.id(id) and platform:read(api.IsOnQuest, id) == true then
                local title, original = shown(addon.GameNames.quest(id, name), name)
                rows[#rows + 1] = {
                    id = id,
                    name = title,
                    original = original,
                    detail = header,
                    difficultyLevel = platform:plain(info.difficultyLevel),
                    level = platform:plain(info.level),
                    group = tonumber(platform:plain(info.suggestedGroup)),
                }
            end
        end
    end
    return rows
end

function Catalog.questName(platform, id)
    local api = platform.api.C_QuestLog
    local name = api and platform:read(api.GetTitleForQuestID, id)
    if api and not addon.Profile.validText(name, 160) then
        local index = platform:read(api.GetLogIndexForQuestID, id)
        local info = addon.isInteger(index, 1, 500) and platform:read(api.GetInfo, index)
        name = type(info) == "table" and platform:plain(info.title)
    end
    local cache = addon.ReadCache
    if addon.Profile.validText(name, 160) then
        if cache then
            cache.rememberName("quest", id, name)
        end
    else
        name = cache and cache.name("quest", id)
    end
    if name then
        return shown(addon.GameNames.quest(id, name), name)
    end
end
