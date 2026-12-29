local _, addon = ...
-- Equipaggiamento: from what the reading found to the rows of a list, by slot or
-- by source, filtered and sorted.
local L, Widgets = addon.L, addon.Widgets
local Catalog, Suggestions = addon.NameCatalog, addon.UpgradeSuggestions
local View = addon.UpgradeView
local ui = View.ui
local entryIdentity, entrySourceGroup, gainValue, personalMember =
    ui.entryIdentity, ui.entrySourceGroup, ui.gainValue, ui.personalMember
local personalSourceKey, personalText, rowActionCaption, sameDisplayedComparison =
    ui.personalSourceKey, ui.personalText, ui.rowActionCaption, ui.sameDisplayedComparison
local sourceChoice, verificationDuplicate = ui.sourceChoice, ui.verificationDuplicate

local function personalPages(owned, acquire, size, pilotRows, pilotNotes)
    local pages, page = {}, {}
    local function append(caption, rows)
        if #rows == 0 then
            return
        end
        if #page >= size - 1 then
            page = {}
        end
        for index, row in ipairs(rows) do
            if #page == size then
                page = {}
            end
            if index == 1 or #page == 0 then
                if #page == 0 then
                    pages[#pages + 1] = page
                end
                page[#page + 1] = { section = caption }
            end
            page[#page + 1] = row
        end
    end
    for _, pilotRow in ipairs(pilotRows or {}) do
        append(pilotRow.heading, pilotRow.rows)
    end
    append(L.upgradeAvailableNow, owned)
    append(L.upgradeToAcquire, acquire)
    for _, note in ipairs(pilotNotes or {}) do
        if #page == size then
            page = {}
        end
        if #page == 0 then
            pages[#pages + 1] = page
        end
        page[#page + 1] = { section = note }
    end
    return pages
end

local function projectedLegacy(rows, kind, covered, pilot)
    local projected = {}
    for _, entry in ipairs(rows) do
        if
            (not kind or entry.kind == kind)
            and not (covered and covered[entry])
            and not (pilot and verificationDuplicate(pilot, entry))
        then
            projected[#projected + 1] = entry
        end
    end
    return #projected == #rows and rows or projected
end

-- The source the page on screen is filtered by. The one chosen in the lists is
-- not for the first look, which has no control to show it.
function View:sourceFilter()
    return not self:onBoard() and self.pilotKind or nil
end

-- The list on screen comes from the character's last complete pass. When
-- that pass is no longer current (new bags, gear, build or level), the next
-- read makes it again: until the new list replaces it, its rows stay, those
-- whose comparison is out of date marked as updating, so the list never
-- empties for an ordinary change. Retired catalogue sources (a quest turned
-- in, a reputation) still hide the catalogue rows until the next pass.
function View:refreshingList(saved)
    local scan = self.inventory
    return scan ~= nil
        and saved ~= nil
        and saved.inventory ~= nil
        and saved.inventory == scan.rows
        and saved.selection == self.manualSelection
        and scan.selection == self.manualSelection
        and scan.owner == self.core.character
        and not scan.pilotSourcesStale
        and not (scan.itemObservation and scan.itemObservation.stale)
end

function View:personalPilotPages(saved)
    local service = self.core.upgrades
    local refreshing = self:refreshingList(saved)
    local character = self.core.character
    -- A row of the list: current, or kept as updating while it is refreshed.
    local function listed(result, selection)
        return service:currentPersonalResult(result, selection)
            or refreshing and result.personalOwner == character
    end
    if
        self.manualSelection
        and (
            not saved
            or saved.selection ~= self.manualSelection
            or not self.inventory
            or self.inventory.selection ~= self.manualSelection
            or not (refreshing or Suggestions.activePilotCurrent(service, self.inventory))
        )
    then
        self.pilotKinds, self.pilotKind, self.pilotProjection = nil, nil, nil
        return {}
    end
    local pilot = saved and saved.pilot
    if
        not pilot
        and saved
        and self.activeSlotPilot
        and (refreshing or Suggestions.activePilotCurrent(service, self.inventory))
    then
        -- Offers need not have an entry in the indexed catalogue.
        for _, group in ipairs(saved.sourceGroups or {}) do
            for _, route in ipairs(group.routes) do
                if route.kind == "artisan" then
                    pilot = {}
                    break
                end
            end
            if pilot then
                break
            end
        end
    end
    if not pilot or not (refreshing or Suggestions.activePilotCurrent(service, self.inventory)) then
        self.pilotKinds, self.pilotProjection = nil, nil
        if not pilot then
            return saved and saved.pages
        end
        -- Do not let inventory copies derived from a retired catalogue
        -- comparison reappear while the personal worker catches up.
        if not saved.stalePages then
            local owned = {}
            for _, entry in ipairs(saved.owned) do
                if not entry.catalogueCopy and not verificationDuplicate(pilot, entry) then
                    owned[#owned + 1] = entry
                end
            end
            saved.stalePages =
                personalPages(owned, projectedLegacy(saved.acquire, nil, nil, pilot), self.pageSize - 1)
        end
        return saved.stalePages
    end
    local scan = self.inventory
    local member = personalMember(self.core)
    -- The estimates of the last complete pass stay while a new pass runs.
    local verificationCurrent = saved.inventory
        and saved.inventory.hasVerification
        and (
            self.core:ready()
            and not self.manualSelection
            and saved.inventory == scan.rows
            and member ~= nil
            and scan.level == member.level
        )
    if
        not self.pilotProjection
        or self.pilotProjection.saved ~= saved
        or self.pilotProjection.kind ~= self:sourceFilter()
        or (self.pilotProjection.pooled or false) ~= self:onBoard()
        or self.pilotProjection.verificationCurrent ~= verificationCurrent
    then
        local kinds, inventoryIndex, sourceIndex = {}, {}, {}
        if self.manualSelection then
            -- A profile chosen by hand has no source groups: its quest,
            -- offer and guild rows give their kinds to the source menu.
            for _, entry in ipairs(saved.acquire) do
                kinds[entry.kind] = true
            end
        end
        for _, entry in ipairs(saved.owned) do
            if not verificationDuplicate(pilot, entry) then
                kinds[entry.kind] = true
            end
            local result = entry.comparison
            local _, variant = addon.Order.item(entry.input)
            if
                variant
                and result.item
                and variant == result.item.identity
                and listed(result, self.manualSelection)
            then
                local key = personalSourceKey(result)
                local copies = inventoryIndex[key] or {}
                copies[entry.kind] = entry
                inventoryIndex[key] = copies
            end
        end
        for _, group in ipairs(saved.sourceGroups or {}) do
            local choices = {}
            for _, route in ipairs(group.routes) do
                local choice = sourceChoice(route)
                if choice then
                    choice.route = route
                    choices[#choices + 1] = choice
                    if route.kind == "artisan" then
                        kinds.artisan = true
                    end
                end
            end
            sourceIndex[group.key] = choices
        end
        for _, slot in ipairs(Suggestions.pilotSlots) do
            if verificationCurrent then
                for _, option in ipairs(pilot[slot] and pilot[slot].verificationOptions or {}) do
                    for _, source in ipairs(option.sources) do
                        kinds[source.kind] = true
                    end
                end
            end
            for _, variant in ipairs(pilot[slot] and pilot[slot].cache or {}) do
                local result = variant.comparison
                if result and listed(result, self.manualSelection) then
                    for _, route in ipairs(variant.sources) do
                        kinds[route.kind] = true
                    end
                    for _, choice in ipairs(sourceIndex[personalSourceKey(result)] or {}) do
                        kinds[choice.route.kind] = true
                    end
                end
            end
        end
        self.pilotKinds = kinds
        if self.pilotKind and not kinds[self.pilotKind] then
            self.pilotKind = nil
        end
        local kind = self:sourceFilter()
        -- A list shows the best three; the board weighs how easy each is to get.
        local limit = not self:onBoard() and 3 or math.huge
        local pieces = self:onBoard() and self:preRaidPieces() or nil
        local entries, notes, covered, artisanEmitted = {}, {}, {}, {}
        local diagnostic = addon.debugBuild and saved.inventory and saved.inventory.pilotDiagnostic and {}
        for _, slot in ipairs(Suggestions.pilotSlots) do
            local group = pilot[slot]
            if group then
                local options, emitted = {}, {}
                local sifted = self:onBoard() and addon.EquipmentChoices.sifter(self.core)
                -- Every candidate of the slot first, then the best gains of
                -- them all, however each was read or reached.
                local candidates = {}
                local function gather(rows, additional, estimate)
                    for _, row in ipairs(rows) do
                        candidates[#candidates + 1] = {
                            row = row,
                            additional = additional,
                            estimate = estimate,
                            value = gainValue(row.comparison),
                            order = #candidates,
                        }
                    end
                end
                local function emit(row, additional)
                    local result = row.comparison
                    if result and listed(result, self.manualSelection) then
                        local key = personalSourceKey(result)
                        local choices, source = {}, nil
                        for _, choice in ipairs(sourceIndex[key] or {}) do
                            if not kind or choice.route.kind == kind then
                                choices[#choices + 1] = choice
                                source = source or choice.action.source
                            end
                        end
                        if
                            not emitted[key]
                            and (not additional or #choices > 0)
                            and (not sifted or sifted(result.item.id, row.sources, choices))
                        then
                            emitted[key] = true
                            if kind == "artisan" then
                                artisanEmitted[key] = true
                            end
                            for _, choice in ipairs(choices) do
                                local action = choice.action
                                local existing = action.comparisonResult or action.comparison
                                if sameDisplayedComparison(existing, result) then
                                    covered[action] = true
                                end
                            end
                            local pilotSources = additional and {} or row.sources
                            local copies = inventoryIndex[key]
                            for _, route in ipairs(pilotSources) do
                                local copy = copies and copies[route.kind]
                                if
                                    copy
                                    and sameDisplayedComparison(copy.comparison, result)
                                    and (route.kind ~= "bank" or copy.observedAt == route.data.observedAt)
                                then
                                    covered[copy] = true
                                end
                            end
                            options[#options + 1] = {
                                input = result.item.link,
                                comparisonResult = result,
                                pilotSources = pilotSources,
                                source = source,
                                sourceChoices = #choices > 0 and choices or nil,
                            }
                        end
                    end
                end
                -- A likely gain whose comparison is incomplete: a row with the
                -- item, the replaced item and the gain.
                local function emitEstimate(option)
                    local result = option.comparison
                    local routes = {}
                    for _, route in ipairs(option.routes or {}) do
                        if not kind or route.kind == kind then
                            routes[#routes + 1] = route
                        end
                    end
                    if
                        #routes > 0
                        and result
                        and result.item
                        and not emitted[personalSourceKey(result)]
                        and listed(result)
                        and (not sifted or sifted(result.item.id, routes))
                    then
                        emitted[personalSourceKey(result)] = true
                        options[#options + 1] = {
                            input = result.item.link,
                            comparisonResult = result,
                            pilotSources = routes,
                            estimate = true,
                        }
                    end
                end
                local projected = addon.RewardEquipment.project(group.cache, kind, true)
                gather(projected.slots[slot] or {})
                gather(projected.verify)
                if kind then
                    -- An actionable route from Attività, Gilda or Artigiani
                    -- may not have an equivalent route in the catalogue.
                    local all = addon.RewardEquipment.project(group.cache, nil, true)
                    gather(all.slots[slot] or {}, true)
                    gather(all.verify, true)
                end
                if verificationCurrent then
                    gather(group.verificationOptions or {}, nil, true)
                end
                table.sort(candidates, function(a, b)
                    if a.value ~= b.value then
                        return a.value > b.value
                    end
                    return a.order < b.order
                end)
                -- The board has room for the pre-raid list: those pieces first.
                if pieces then
                    local first, others = {}, {}
                    for _, candidate in ipairs(candidates) do
                        local item = candidate.row.comparison and candidate.row.comparison.item
                        table.insert(item and pieces[item.id] and first or others, candidate)
                    end
                    for _, candidate in ipairs(others) do
                        first[#first + 1] = candidate
                    end
                    candidates = first
                end
                for _, candidate in ipairs(candidates) do
                    if #options == limit then
                        break
                    elseif candidate.estimate then
                        emitEstimate(candidate.row)
                    else
                        emit(candidate.row, candidate.additional)
                    end
                end
                local equipped = group.equipped
                local current
                if equipped == false then
                    current = L.rewardEmptySlot
                elseif type(equipped) == "table" and equipped.name then
                    current = equipped.name
                end
                -- A worn item the game is still loading has no name to show.
                local heading = current
                        and L.upgradePilotCurrent:format(L.equipmentSlots[slot], Widgets.display(current))
                    or L.equipmentSlots[slot]
                if diagnostic then
                    diagnostic[slot] = {
                        options = #options,
                        current = #options > 0 and "shown" or "shown_no_options",
                    }
                end
                if #options > 0 then
                    entries[#entries + 1] = { heading = heading, rows = options }
                else
                    -- A slot with nothing better says so in full. One still
                    -- being read, or without items of the chosen source,
                    -- would look like an empty heading: it stays out.
                    local state = not kind and group.state
                    if state and state ~= "rewardComparisonIncomplete" then
                        notes[#notes + 1] = L.equipmentSlots[slot] .. " · " .. L[state]
                    end
                end
            end
        end
        local owned = projectedLegacy(saved.owned, kind, covered, pilot)
        local acquire = projectedLegacy(saved.acquire, kind, covered, pilot)
        if kind == "artisan" and not self.manualSelection then
            -- Project already measured offers even without a catalogue match or
            -- when another source won the legacy per-ID acquisition list.
            acquire = {}
            for _, group in ipairs(Suggestions.projectSources(saved.sourceGroups or {}, kind)) do
                if not artisanEmitted[group.key] and listed(group.comparison) then
                    local choices = {}
                    for _, choice in ipairs(sourceIndex[group.key] or {}) do
                        if choice.route.kind == kind then
                            choices[#choices + 1] = choice
                        end
                    end
                    if #choices > 0 then
                        acquire[#acquire + 1] = {
                            input = group.comparison.item.link,
                            comparisonResult = group.comparison,
                            pilotSources = {},
                            sourceChoices = choices,
                        }
                    end
                end
            end
        end
        self.pilotProjection = {
            saved = saved,
            kind = kind,
            pooled = self:onBoard(),
            diagnostic = diagnostic,
            verificationCurrent = verificationCurrent,
            pages = (#entries > 0 or #notes > 0 or owned ~= saved.owned or acquire ~= saved.acquire)
                    and personalPages(owned, acquire, self.pageSize - 1, entries, notes)
                or saved.pages,
        }
    end
    return self.pilotProjection.pages
end

-- The saved list as pages of read-only rows when its key still matches.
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
ui.personalPages = personalPages
