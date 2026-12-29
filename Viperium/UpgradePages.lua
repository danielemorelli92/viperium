local _, addon = ...
-- Equipaggiamento: the pages of UpgradeProjection.lua grouped by source, sorted by
-- a column and made into one list.
local L, Widgets = addon.L, addon.Widgets
local Catalog = addon.NameCatalog
local View = addon.UpgradeView
local ui = View.ui
local entryIdentity, entrySourceGroup, gainValue = ui.entryIdentity, ui.entrySourceGroup, ui.gainValue
local personalText, rowActionCaption = ui.personalText, ui.rowActionCaption

-- What the personal list of `saved` shows, as one string: rows, order and
-- the values as displayed.
function View:listSignature(saved)
    local service, selection = self.core.upgrades, self.manualSelection
    local parts = {}
    for _, page in ipairs(self:personalPilotPages(saved) or {}) do
        for _, entry in ipairs(page) do
            if entry.section then
                parts[#parts + 1] = "#" .. tostring(entry.section)
            else
                local title, detail, replaces, slot, gain = personalText(entry, service, selection)
                parts[#parts + 1] = table.concat({
                    tostring(entryIdentity(entry)),
                    tostring(title),
                    tostring(detail),
                    tostring(replaces),
                    tostring(slot),
                    tostring(gain),
                    tostring(rowActionCaption(entry, true)),
                }, "\030")
            end
        end
        parts[#parts + 1] = "|"
    end
    return table.concat(parts, "\031")
end

-- The catalogue key of a dungeon from the name its group shows.
local dungeonNames

local function dungeonByName(name)
    if not dungeonNames then
        dungeonNames = {}
        for key, instance in pairs(addon.DungeonData and addon.DungeonData.instances or {}) do
            for _, alias in ipairs(instance.names or {}) do
                dungeonNames[Widgets.display(alias)] = key
            end
        end
    end
    return name and dungeonNames[name]
end

local function groupMeta(count)
    return count == 1 and L.upgradeGroupOne or L.upgradeGroupMany:format(count)
end

-- "Per fonte": the rows of the slot pages regrouped by source, best gain
-- first, a group header before each group (and again on a new page).
function View:sourcePages(pages)
    local cached = self.sourceProjection
    if cached and cached.pages == pages then
        return cached.result
    end
    local groups, index, order = {}, {}, 0
    for _, page in ipairs(pages or {}) do
        for _, entry in ipairs(page) do
            if not entry.section then
                local key, caption, kind = entrySourceGroup(entry)
                local group = index[key]
                if not group then
                    group = { key = key, caption = caption, kind = kind, rows = {}, best = -math.huge }
                    index[key], groups[#groups + 1] = group, group
                end
                order = order + 1
                local result = entry.comparisonResult or entry.comparison
                local value = entry.cached and entry.cached.value or gainValue(result)
                group.rows[#group.rows + 1] = { entry = entry, value = value, order = order }
                if value > group.best then
                    group.best, group.bestResult = value, result
                    group.bestGain = entry.cached and entry.cached.gain or nil
                end
                if not group.entry and rowActionCaption(entry, true) then
                    group.entry = entry
                end
            end
        end
    end
    table.sort(groups, function(a, b)
        if a.best ~= b.best then
            return a.best > b.best
        end
        return a.key < b.key
    end)
    local size, result, page = self.pageSize, {}, nil
    local collapsed = self.collapsed or {}
    for position, group in ipairs(groups) do
        table.sort(group.rows, function(a, b)
            if a.value ~= b.value then
                return a.value > b.value
            end
            return a.order < b.order
        end)
        group.count = #group.rows
        -- Only the group with the best item starts open; a click on a
        -- heading opens or folds it from then on.
        if collapsed[group.key] ~= nil then
            group.collapsed = collapsed[group.key]
        else
            group.collapsed = position > 1
        end
        local header = { section = group.caption, group = group }
        if not page or #page >= size - 1 then
            page = {}
            result[#result + 1] = page
        end
        page[#page + 1] = header
        if not group.collapsed then
            for _, row in ipairs(group.rows) do
                if #page == size then
                    page = { header }
                    result[#result + 1] = page
                end
                page[#page + 1] = row.entry
            end
        end
    end
    self.sourceProjection = { pages = pages, result = result }
    return result
end

-- Sort keys of a row: the texts of its columns and its gain.
function View:sortKeys(entry, personal)
    local title, replaces, slot, _
    if personal then
        title, _, replaces, slot = personalText(entry, self.core.upgrades, self.manualSelection)
    else
        title, _, replaces, slot = self:entryText(entry)
    end
    local result = entry.comparisonResult or entry.comparison
    return {
        best = Catalog.key(title or ""),
        slot = Catalog.key(slot or ""),
        replaces = Catalog.key(replaces or ""),
        gain = entry.cached and entry.cached.value or gainValue(result),
    }
end

local function sortRows(rows, keys, sort)
    local field, descending = sort.field, sort.descending
    table.sort(rows, function(a, b)
        local left, right = keys[a].value[field], keys[b].value[field]
        if left ~= right then
            if descending then
                return left > right
            end
            return left < right
        end
        return keys[a].order < keys[b].order
    end)
end

-- The groups of a paged list: each heading once, with all its rows, also
-- where a page break repeated the heading.
local function segmentsOf(pages)
    local segments, current = {}, nil
    for _, page in ipairs(pages) do
        for index, entry in ipairs(page) do
            if entry.section then
                local continued = index == 1
                    and current
                    and current.header
                    and (current.header == entry or current.header.section == entry.section)
                if not continued then
                    current = { header = entry, rows = {} }
                    segments[#segments + 1] = current
                end
            else
                if not current then
                    current = { rows = {} }
                    segments[#segments + 1] = current
                end
                current.rows[#current.rows + 1] = entry
            end
        end
    end
    return segments
end

-- One scrolling list out of the pages.
local function flatten(pages)
    local rows = {}
    for _, segment in ipairs(segmentsOf(pages)) do
        if segment.header then
            rows[#rows + 1] = segment.header
        end
        for _, row in ipairs(segment.rows) do
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- The slot groups in the order of their first row, once sorted: by gain, the
-- slot with the best item comes first. The sources have their own order, by
-- best gain, which only the gain column turns around. A heading without rows
-- (a slot with nothing to suggest) stays last.
local function sortSegments(segments, keys, sort)
    local places = {}
    for index, segment in ipairs(segments) do
        local first, group = segment.rows[1], segment.header and segment.header.group
        local value = first and keys[first].value[sort.field]
        if group then
            value = sort.field == "gain" and group.best or nil
        end
        places[segment] = { value = value, last = not first and not group, order = index }
    end
    table.sort(segments, function(a, b)
        local x, y = places[a], places[b]
        if x.last ~= y.last then
            return y.last
        elseif x.value ~= nil and y.value ~= nil and x.value ~= y.value then
            if sort.descending then
                return x.value > y.value
            end
            return x.value < y.value
        end
        return x.order < y.order
    end)
end

-- The list sorted by the chosen column, inside each of its groups and among
-- them.
function View:sortedPages(pages, personal)
    local sort = self.sort
    if not pages then
        return pages
    end
    local cached = self.sortProjection
    if
        cached
        and cached.pages == pages
        and cached.field == sort.field
        and cached.descending == sort.descending
    then
        return cached.result
    end
    local segments, keys, order = segmentsOf(pages), {}, 0
    for _, segment in ipairs(segments) do
        for _, entry in ipairs(segment.rows) do
            order = order + 1
            keys[entry] = { value = self:sortKeys(entry, personal), order = order }
        end
    end
    for _, segment in ipairs(segments) do
        sortRows(segment.rows, keys, sort)
    end
    sortSegments(segments, keys, sort)
    local size, result, page = self.pageSize, {}, nil
    for _, segment in ipairs(segments) do
        local header = segment.header
        if not page or (header and #page >= size - 1) or #page >= size then
            page = {}
            result[#result + 1] = page
        end
        if header then
            page[#page + 1] = header
        end
        for _, row in ipairs(segment.rows) do
            if #page == size then
                page = header and { header } or {}
                result[#result + 1] = page
            end
            page[#page + 1] = row
        end
    end
    self.sortProjection = { pages = pages, field = sort.field, descending = sort.descending, result = result }
    return result
end

-- The plain lists (offers, gear) sorted the same way.
function View:sortedEntries(entries)
    local sort = self.sort
    local cached = self.entrySort
    if
        cached
        and cached.entries == entries
        and cached.field == sort.field
        and cached.descending == sort.descending
    then
        return cached.rows
    end
    local rows, keys = {}, {}
    for index, entry in ipairs(entries) do
        rows[index] = entry
        keys[entry] = { value = self:sortKeys(entry, false), order = index }
    end
    sortRows(rows, keys, sort)
    self.entrySort = { entries = entries, field = sort.field, descending = sort.descending, rows = rows }
    return rows
end

ui.dungeonByName = dungeonByName
ui.flatten = flatten
ui.groupMeta = groupMeta
