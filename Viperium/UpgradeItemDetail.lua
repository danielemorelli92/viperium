local _, addon = ...
-- One piece of the lists, as the panel beside them shows it (UpgradeItemDetailView):
-- its name and gain, what it is worth for each role, the stats that change and
-- the ways to get it, read from the row into a plain table.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local P = addon.ComparisonPresentation
local Detail = {}
addon.UpgradeItemDetail = Detail

local questionMark = 134400

local function nonempty(value)
    return type(value) == "string" and value ~= ""
end

local function resultOf(entry)
    return entry.comparisonResult or entry.comparison
end

-- The link and the identity of an item whose link says exactly which it is.
local function exact(item)
    if type(item) ~= "table" or not nonempty(item.link) or not nonempty(item.identity) then
        return
    end
    local id, variant = addon.Order.item(item.link)
    local identityID, identity = addon.Order.item(item.identity)
    if id and id == item.id and id == identityID and variant and variant == identity then
        return item.link, identity
    end
end

-- Whether two comparisons are of the same piece in the same slot.
local function matches(a, b)
    if not a or not b or a.slot ~= b.slot or a.comparisonMetric ~= b.comparisonMetric then
        return false
    end
    local _, first = exact(a.item)
    local _, second = exact(b.item)
    return first ~= nil and first == second and a.item.id == b.item.id
end

--- Whether the panel may show `entry`: its comparison, its exact link and
--- whether it is current. One that is being made again shows without actions,
--- when the caller allows it with `canShow`. Nil when it may not.
function Detail.check(entry, saved, callbacks)
    local result = entry and resultOf(entry)
    if type(result) ~= "table" or type(result.item) ~= "table" or type(saved) ~= "table" then
        return nil
    end
    local link, identity = exact(result.item)
    local inputID, inputIdentity = addon.Order.item(entry.input)
    if (inputID and inputID ~= result.item.id) or (inputIdentity and inputIdentity ~= identity) then
        return nil
    end
    local current = callbacks.isCurrent(entry, saved, result) == true
    if not current and not (callbacks.canShow and callbacks.canShow(entry, saved, result) == true) then
        return nil
    end
    return result, link, current
end

local function qualityOf(id)
    local quality = addon.Profile.id(id) and Theme.itemQuality(id)
    return addon.isInteger(quality, 0, 8) and quality or nil
end

-- The slot, the level and the quality, on one line.
local function readMeta(result, quality)
    local parts = { L.equipmentSlots[result.slot] }
    parts[#parts + 1] = P.itemLevel(result)
    parts[#parts + 1] = quality and _G["ITEM_QUALITY" .. quality .. "_DESC"]
    return table.concat(parts, " · ")
end

-- A bar for each role; the player's own is the one closest to the gain shown.
local function readRoles(entry, result, callbacks)
    local roles = callbacks.rolePercents and callbacks.rolePercents(entry, result) or {}
    local rows = {}
    if #roles < 2 then
        return rows
    end
    local largest, own, nearest = 0.1, nil, nil
    for index, role in ipairs(roles) do
        largest = math.max(largest, math.abs(role.percent))
        local distance = math.abs(role.percent - (result.gainPercent or 0))
        if not nearest or distance < nearest then
            own, nearest = index, distance
        end
    end
    for index, role in ipairs(roles) do
        rows[index] = {
            icon = addon.Art.roleIcon(role.mode, role.classID),
            label = Widgets.display(role.label),
            value = P.percent(role.percent),
            worse = role.percent < 0,
            fraction = math.abs(role.percent) / largest,
            own = index == own,
        }
    end
    return rows
end

-- The source of WorldGear or of the dungeon catalogue behind a route, nil for
-- the others.
local function worldSource(route)
    local function known(data)
        return type(data) == "table" and (data.letter or data.dungeon and data.kind == "dungeon")
    end
    if known(route.data) then
        return route.data
    end
    for _, evidence in ipairs(route.evidence or {}) do
        if known(evidence.data) then
            return evidence.data
        end
    end
end

-- What ItemSources says of a way, and its facts as one text.
local function readHow(route, id, callbacks)
    local source = callbacks.describe and worldSource(route)
    local how = source and callbacks.describe(id, source) or nil
    local parts = {}
    for _, fact in ipairs(how and how.facts or {}) do
        parts[#parts + 1] = type(fact) == "table"
                and table.concat(
                    { fact.title or fact[1], fact[2] or "", fact.detail or "", fact.tone or "" },
                    "="
                )
            or fact
    end
    return how, table.concat(parts, ";")
end

-- A way whose action is known: who or what gives the piece, and what else the
-- lists say of it.
local function routeText(route, action)
    local kind = L.upgradePilotSourceKinds[route.kind] or L.upgradeDetailUnknown
    local name = action
        and (
            action.source and nonempty(action.source.name) and action.source.name
            or action.offer and nonempty(action.offer.member) and action.offer.member
            or action.gearListing and nonempty(action.member) and action.member
        )
    local parts = { L.rewardSourceState[route.state] or L.upgradeDetailUnknown }
    for _, evidence in ipairs(route.evidence or {}) do
        if type(evidence.data) == "table" and evidence.data.kind then
            for _, value in ipairs(addon.RewardEquipmentView.sourceLines(evidence)) do
                if nonempty(value) then
                    parts[#parts + 1] = value
                end
            end
        end
    end
    return name and (kind .. " · " .. Widgets.display(name)) or kind, table.concat(parts, " · ")
end

local routeCaptions = {
    dungeon = L.upgradeViewDungeon,
    quest = L.upgradeViewQuest,
    artisan = L.craftPersonalWith,
    guild = L.recipeContact,
}

-- The ways the lists know for this very piece, with the button that opens them.
local function addRoutes(list, seen, saved, result, callbacks)
    for _, group in ipairs(saved.sourceGroups or {}) do
        for _, route in ipairs(matches(group.comparison, result) and group.routes or {}) do
            local action = route.action
            local open = action and matches(resultOf(action), result) and action or nil
            if
                type(route.key) == "string"
                and not seen[route.key]
                and (open or #(route.evidence or {}) > 0)
            then
                seen[route.key] = true
                local heading, body = routeText(route, open)
                local how, facts = readHow(route, result.item.id, callbacks)
                list[#list + 1] = {
                    route = route,
                    heading = heading,
                    body = body,
                    how = how,
                    facts = facts,
                    button = open and (routeCaptions[route.kind] or L.upgradeDetailOpenRoute) or nil,
                    faded = not open,
                }
            end
        end
    end
end

local function owned(kind)
    return kind == "bags" or kind == "bank"
end

-- The ways of the catalogue without an action of the lists: a boss, a quest.
local function addCatalogue(list, seen, entry, result, callbacks)
    for _, route in ipairs(entry.pilotSources or {}) do
        local data = type(route.data) == "table" and route.data or nil
        if data and not owned(route.kind) and type(route.key) == "string" and not seen[route.key] then
            seen[route.key] = true
            local instance = data.dungeon and addon.DungeonData.instances[data.dungeon]
            local how, facts = readHow(route, result.item.id, callbacks)
            list[#list + 1] = {
                heading = instance and Widgets.display(instance.names[1])
                    or L.upgradePilotSourceKinds[route.kind]
                    or L.upgradeDetailUnknown,
                body = nonempty(data.name) and Widgets.display(addon.GameNames.source(data)) or "",
                how = how,
                facts = facts,
            }
        end
    end
end

-- A copy already in the bags or in the bank, with when the bank was read.
local function addCopy(list, seen, kind, observedAt)
    if not seen[kind] then
        seen[kind] = true
        list[#list + 1] = {
            heading = L.upgradePilotSourceKinds[kind],
            body = kind == "bank" and observedAt and L.upgradeBankCopy:format(
                addon.CalendarDate.formatRome(observedAt)
            ) or "",
        }
    end
end

local function addCopies(list, seen, entry)
    local listed = false
    for _, route in ipairs(entry.pilotSources or {}) do
        if owned(route.kind) then
            listed = true
            addCopy(list, seen, route.kind, type(route.data) == "table" and route.data.observedAt)
        end
    end
    if not listed and owned(entry.kind) then
        addCopy(list, seen, entry.kind, entry.observedAt)
    end
end

-- How to get the piece. A row of an activity without a way of its own says at
-- least the dungeon or the quest.
local function readSources(entry, saved, result, link, callbacks)
    local list, seen = {}, {}
    if link and not result.simulation then
        addRoutes(list, seen, saved, result, callbacks)
    end
    addCatalogue(list, seen, entry, result, callbacks)
    addCopies(list, seen, entry)
    local source = entry.source
    if #list == 0 and type(source) == "table" and nonempty(source.name) then
        list[1] = {
            heading = L.upgradePilotSourceKinds[source.kind] or L.upgradeDetailUnknown,
            body = Widgets.display(source.name),
        }
    end
    return list
end

--- What the panel shows of an entry that `check` allows.
function Detail.read(platform, entry, saved, callbacks)
    local result = resultOf(entry)
    local item, link = result.item, (exact(result.item))
    local api, quality = platform.api.C_Item, qualityOf(item.id)
    return {
        id = item.id,
        slot = result.slot,
        link = link,
        icon = link and api and platform:read(api.GetItemIconByID, item.id) or questionMark,
        name = nonempty(item.name) and Widgets.display(addon.GameNames.item(item.name))
            or L.pickerUnknownItem,
        quality = quality,
        meta = readMeta(result, quality),
        why = L.upgradeDetailInstead:format(P.replaced(result)),
        gain = P.percent(result) or (P.gain(result)),
        meaning = P.gainMeaning(result),
        worse = (result.deltaRaw or 0) < 0,
        roles = readRoles(entry, result, callbacks),
        changes = P.statChanges(result),
        sources = readSources(entry, saved, result, link, callbacks),
    }
end

-- Made again with every list: what is seen of them is in the texts beside them.
local remade = { route = true, how = true }

--- Whether two readings show the same.
function Detail.same(a, b)
    if a == b then
        return true
    elseif type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for key, value in pairs(a) do
        if not remade[key] and not Detail.same(value, b[key]) then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil and not remade[key] then
            return false
        end
    end
    return true
end
