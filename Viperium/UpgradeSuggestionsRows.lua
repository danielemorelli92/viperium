local _, addon = ...
-- Equipaggiamento, the suggestions: the rows of the page, one per piece with all
-- its sources, from what the scan and the other lists have found.
local Suggestions = addon.UpgradeSuggestions
local positive = Suggestions.positive

local priority = { bags = 1, bank = 2, guild = 3, quest = 4, dungeon = 5, artisan = 6 }

local function better(a, b)
    if (a.comparison.metric == "capacity") ~= (b.comparison.metric == "capacity") then
        return a.comparison.metric ~= "capacity"
    elseif a.comparison.delta ~= b.comparison.delta then
        return a.comparison.delta > b.comparison.delta
    elseif a.kind ~= b.kind then
        return priority[a.kind] < priority[b.kind]
    end
    if a.id ~= b.id then
        return a.id < b.id
    end
    if a.input ~= b.input then
        return tostring(a.input) < tostring(b.input)
    end
    return (a.dungeonKey or "") < (b.dungeonKey or "")
end

local function project(options, row, owned, key)
    if not addon.Upgrade.isRecommendation(row.comparison) or (owned and owned[row.id]) then
        return
    end
    key = key or row.id
    local existing = options[key]
    if not existing or better(row, existing) then
        options[key] = row
    end
end

local function sorted(options)
    local rows = {}
    for _, row in pairs(options) do
        rows[#rows + 1] = row
    end
    table.sort(rows, better)
    return rows
end

local function sourceGroup(groups, result, current)
    if
        not result
        or result.contractVersion ~= 1
        or result.simulation
        or result.partial
        or result.dataConfidence ~= "observed"
        or not addon.Upgrade.isRecommendation(result)
        or not current(result)
    then
        return
    end
    local item, slot, metric = result.item, result.slot, result.comparisonMetric
    local _, identity = addon.Order.item(item and item.identity)
    if not identity or type(slot) ~= "string" or (metric ~= "score" and metric ~= "capacity") then
        return
    end
    local key = ("%s/%s/%s"):format(identity, slot, metric)
    local group = groups[key]
    if not group then
        group = { key = key, comparison = result, routes = {} }
        groups[key] = group
    end
    return group
end

local function addRoute(group, kind, key, evidence, action)
    local route = group.routes[key]
    if not route then
        route = { key = key, kind = kind, state = "unknown", evidence = {} }
        group.routes[key] = route
    end
    if evidence then
        route.evidence[#route.evidence + 1] = evidence
        if #route.evidence == 1 then
            route.state = evidence.state
        elseif route.state ~= evidence.state then
            route.state = "unknown"
        end
    end
    route.action = route.action or action
end

local function catalogueRoutes(inventory, groups, current)
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local group = inventory and inventory.pilot and inventory.pilot[slot]
        for _, variant in ipairs(group and group.cache or {}) do
            local sources = sourceGroup(groups, variant.comparison, current)
            if sources then
                for _, route in ipairs(variant.sources) do
                    local key = route.kind == "dungeon"
                            and route.data.dungeon
                            and "dungeon:" .. route.data.dungeon
                        or route.key
                    if route.kind and route.kind ~= "craft" then
                        addRoute(sources, route.kind, key, route)
                    end
                end
            end
        end
    end
end

local function acquisitionRoute(entry)
    local kind, source = entry.kind, entry.source
    if kind == "quest" and addon.Profile.id(source.id) then
        return ("quest:%d:%d"):format(source.id, entry.id)
    elseif kind == "dungeon" and type(source.dungeonKey) == "string" and source.dungeonKey ~= "" then
        return "dungeon:" .. source.dungeonKey
    elseif kind == "guild" then
        local listing = entry.gearListing
        if type(listing.owner) == "string" and addon.Profile.id(listing.id) then
            return ("guild:%s/%d"):format(listing.owner, listing.id)
        end
    elseif kind == "artisan" then
        local offer = entry.offer
        if
            type(offer.guid) == "string"
            and addon.Profile.id(offer.profession)
            and addon.Profile.id(offer.recipe)
        then
            return ("artisan:%s/%d/%d/%d"):format(offer.guid, offer.profession, offer.recipe, entry.id)
        end
    end
end

local function orderedRoutes(groups)
    local rows = {}
    for _, group in pairs(groups) do
        local routes = {}
        for _, route in pairs(group.routes) do
            routes[#routes + 1] = route
        end
        table.sort(routes, function(a, b)
            return a.key < b.key
        end)
        if #routes > 0 then
            rows[#rows + 1] = { key = group.key, comparison = group.comparison, routes = routes }
        end
    end
    table.sort(rows, function(a, b)
        return a.key < b.key
    end)
    return rows
end

function Suggestions.projectSources(groups, kind)
    if not kind then
        return groups
    end
    local rows = {}
    for _, group in ipairs(groups) do
        local routes = {}
        for _, route in ipairs(group.routes) do
            if route.kind == kind then
                routes[#routes + 1] = route
            end
        end
        if #routes > 0 then
            rows[#rows + 1] = { key = group.key, comparison = group.comparison, routes = routes }
        end
    end
    return rows
end

-- The pieces the catalogue already lists in their slots, by `field` of the item.
local function catalogueItems(inventory, field)
    local listed = {}
    for _, group in pairs(inventory and inventory.pilot or {}) do
        for _, variant in ipairs(group.cache) do
            local item = variant.comparison and variant.comparison.item
            if item then
                listed[item[field]] = true
            end
        end
    end
    return listed
end

-- The rows of a profile chosen by hand: the copies owned, and the items to
-- get (quest rewards, artisan offers, guild listings), one per item as in
-- the automatic list and none for an item already owned.
function Suggestions.manualRows(service, inventory, selection)
    if not selection then
        return {}, {}
    end
    local options, ownedIDs = {}, {}
    for _, row in ipairs(inventory and inventory.manualEstimates or {}) do
        if positive(service, row.comparison, selection) then
            local key = row.kind .. ":" .. tostring(row.input)
            if not options[key] or better(row, options[key]) then
                options[key] = row
            end
            ownedIDs[row.id] = true
        end
    end
    -- An item the catalogue already lists in its slot keeps that row.
    local catalogue = catalogueItems(inventory, "identity")
    local acquire = {}
    for _, row in ipairs(inventory and inventory.manualAcquire or {}) do
        local result = row.comparisonResult or row.comparison
        if
            not ownedIDs[row.id]
            and positive(service, result, selection)
            and not catalogue[result.item.identity]
        then
            local existing = acquire[row.id]
            if not existing or better(row, existing) then
                acquire[row.id] = row
            end
        end
    end
    return sorted(options), sorted(acquire)
end

-- The copies in the bags and in the bank.
local function addOwned(list, inventory)
    for _, row in ipairs(inventory or {}) do
        local _, variant = addon.Order.item(row.input)
        local key = row.pilotObservation and ("%d/%s/%s"):format(row.id, row.kind, variant or "")
        project(list.owned, row, nil, key)
        if not row.catalogueCopy and addon.Upgrade.isRecommendation(row.comparison) then
            list.ownedIDs[row.id] = true
        end
        if list.current and variant and variant == row.comparison.item.identity then
            local group = sourceGroup(list.groups, row.comparison, list.current)
            if group then
                local evidence =
                    { state = row.kind == "bags" and "ready" or "unknown", observedAt = row.observedAt }
                addRoute(group, row.kind, row.kind, evidence)
            end
        end
    end
end

-- A piece to get: its way joins the group of the piece, and its row the list
-- unless `sourcesOnly`. A row without a key of its own is left out when the
-- piece is already owned.
local function addAcquisition(list, entry, key, sourcesOnly)
    local result = entry.comparisonResult or entry.comparison
    if list.admits and not list.admits(result) then
        return
    end
    if list.current then
        local route = acquisitionRoute(entry)
        local group = route and sourceGroup(list.groups, result, list.current)
        if group then
            addRoute(group, entry.kind, route, nil, entry)
        end
    end
    if not sourcesOnly then
        project(list.acquire, entry, not key and list.ownedIDs or nil, key)
    end
end

-- A reward of a quest or a piece of a dungeon. `use` says when it is not a row
-- like the others: "sourcesOnly", or "journalAlternative" for a second reward.
local function addActivity(list, kind, source, item, use)
    if not item or not item.id then
        return
    end
    local result = item.comparisonResult
    local identity = result and result.item.identity
    local dungeonKey = kind == "dungeon"
        and list.catalogue[item.id]
        and type(source.dungeonKey) == "string"
        and type(identity) == "string"
        and source.dungeonKey
    -- Retain alternative dungeon actions until the view can match an exact
    -- route, including when a copy is already in the bags.
    local key = dungeonKey and (dungeonKey .. ":" .. identity) or nil
    addAcquisition(list, {
        id = item.id,
        input = result and result.item.link or item.id,
        kind = kind,
        source = source,
        journalAlternative = use == "journalAlternative" or nil,
        dungeonKey = dungeonKey or nil,
        comparisonResult = result,
        comparison = {
            item = item,
            slot = item.slot,
            delta = item.delta,
            partial = item.partial,
            deltaPartial = item.deltaPartial,
            metric = item.metric,
            previous = item.previous,
        },
    }, key, use == "sourcesOnly")
end

local function addQuests(list, quests, questCurrent)
    local current = list.current
    for _, row in ipairs(quests) do
        addActivity(list, "quest", row, row.reward)
        if current and row.alternateReward and list.catalogue[row.alternateReward.id] then
            addActivity(list, "quest", row, row.alternateReward, "sourcesOnly")
        end
        if current and questCurrent and row.positiveRewards and questCurrent(row) then
            for _, item in ipairs(row.positiveRewards) do
                local result = item.comparisonResult
                if
                    (not row.reward or item.id ~= row.reward.id)
                    and result
                    and current(result)
                    and addon.Upgrade.isRecommendation(result)
                then
                    addActivity(list, "quest", row, item, "journalAlternative")
                end
            end
        end
    end
end

local function addDungeons(list, dungeons)
    for _, row in ipairs(dungeons) do
        for _, item in ipairs(row.loot and row.loot.upgrades or {}) do
            addActivity(list, "dungeon", row, item)
        end
        for _, item in ipairs(list.current and row.loot and row.loot.alternatives or {}) do
            if list.catalogue[item.id] then
                addActivity(list, "dungeon", row, item, "sourcesOnly")
            end
        end
    end
end

local function addOffers(list, offers)
    for _, row in ipairs(offers or {}) do
        local item = row.comparison and row.comparison.item
        if
            item
            and item.id == row.item
            and item.transferable == true
            and type(row.guid) == "string"
            and row.guid ~= ""
            and addon.Profile.id(row.profession)
            and addon.Profile.id(row.recipe)
        then
            addAcquisition(list, {
                id = row.item,
                input = item.link or row.item,
                kind = "artisan",
                offer = row,
                comparison = row.comparison,
            })
        end
    end
end

local function addListings(list, gear)
    for _, row in ipairs(gear or {}) do
        if row.comparison then
            local listing = row.listing
            addAcquisition(list, {
                id = listing.id,
                input = listing.variant,
                kind = "guild",
                member = row.member,
                gearListing = listing,
                comparison = row.comparison,
            })
        end
    end
end

--- The rows of the active build: the copies owned, the pieces to get and, with
--- `current` (whether a comparison is still valid), every piece with its ways.
--- `listed`, when given, admits an acquisition row whose comparison is being
--- made again: it stays on the list, marked as updating, instead of `current`.
function Suggestions.merge(inventory, activities, offers, gear, current, freshBuild, questCurrent, listed)
    local list = {
        owned = {},
        ownedIDs = {},
        acquire = {},
        groups = {},
        catalogue = catalogueItems(inventory, "id"),
        current = current,
        admits = freshBuild and (listed or current) or nil,
    }
    if current then
        catalogueRoutes(inventory, list.groups, current)
    end
    addOwned(list, inventory)
    if activities then
        addQuests(list, activities.quests, questCurrent)
        addDungeons(list, activities.dungeons)
    end
    addOffers(list, offers)
    addListings(list, gear)
    return sorted(list.owned), sorted(list.acquire), current and orderedRoutes(list.groups) or nil
end
