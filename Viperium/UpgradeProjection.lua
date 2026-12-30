local _, addon = ...
-- Equipaggiamento: from what the reading found to the list by slot: the best
-- pieces of each one, with the ways to get them. UpgradePages.lua then regroups
-- and sorts these pages.
local L, Widgets = addon.L, addon.Widgets
local Suggestions = addon.UpgradeSuggestions
local View = addon.UpgradeView
local ui = View.ui
local gainValue, personalMember, personalSourceKey = ui.gainValue, ui.personalMember, ui.personalSourceKey
local sameDisplayedComparison, sourceChoice, verificationDuplicate =
    ui.sameDisplayedComparison, ui.sourceChoice, ui.verificationDuplicate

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

-- One projection of a complete reading (`saved`) with the pieces of its slots
-- (`pilot`), for the source the page is filtered by (`kind`, nil for all).
local Projection = {}
Projection.__index = Projection

-- A row of the list: current, or kept as updating while it is refreshed, unless
-- its piece has just been put on.
function Projection:listed(result, selection)
    return self.service:currentPersonalResult(result, selection)
        or self.refreshing
            and result.personalOwner == self.character
            and not (result.item and addon.Upgrade.isWorn(result.item, self.worn))
end

-- The copies the player has already, by the comparison they show.
function Projection:readCopies()
    for _, entry in ipairs(self.saved.owned) do
        if not verificationDuplicate(self.pilot, entry) then
            self.kinds[entry.kind] = true
        end
        local result = entry.comparison
        local _, variant = addon.Order.item(entry.input)
        if
            variant
            and result.item
            and variant == result.item.identity
            and self:listed(result, self.selection)
        then
            local key = personalSourceKey(result)
            local copies = self.copies[key] or {}
            copies[entry.kind] = entry
            self.copies[key] = copies
        end
    end
end

-- What the player can do about a piece (a quest, an offer), by the same key.
function Projection:readChoices()
    for _, group in ipairs(self.saved.sourceGroups or {}) do
        local choices = {}
        for _, route in ipairs(group.routes) do
            local choice = sourceChoice(route)
            if choice then
                choice.route = route
                choices[#choices + 1] = choice
                if route.kind == "artisan" then
                    self.kinds.artisan = true
                end
            end
        end
        self.choices[group.key] = choices
    end
end

function Projection:addKinds(sources)
    for _, source in ipairs(sources) do
        self.kinds[source.kind] = true
    end
end

-- The kinds of source the slots have, for the menu of the sources.
function Projection:readSlotKinds()
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local group = self.pilot[slot]
        if self.verified then
            for _, option in ipairs(group and group.verificationOptions or {}) do
                self:addKinds(option.sources)
            end
        end
        for _, variant in ipairs(group and group.cache or {}) do
            local result = variant.comparison
            if result and self:listed(result, self.selection) then
                self:addKinds(variant.sources)
                for _, choice in ipairs(self.choices[personalSourceKey(result)] or {}) do
                    self.kinds[choice.route.kind] = true
                end
            end
        end
    end
end

-- Every candidate of a slot, the best gain first, however each was read or
-- reached.
function Projection:candidates(slot, group)
    local found = {}
    local function gather(rows, additional, estimate)
        for _, row in ipairs(rows) do
            found[#found + 1] = {
                row = row,
                additional = additional,
                estimate = estimate,
                value = gainValue(row.comparison),
                order = #found,
            }
        end
    end
    local projected = addon.RewardEquipment.project(group.cache, self.kind)
    gather(projected.slots[slot] or {})
    gather(projected.verify)
    if self.kind then
        -- An actionable route from Attività, Gilda or Artigiani may not have an
        -- equivalent route in the catalogue.
        local all = addon.RewardEquipment.project(group.cache)
        gather(all.slots[slot] or {}, true)
        gather(all.verify, true)
    end
    if self.verified then
        gather(group.verificationOptions or {}, nil, true)
    end
    table.sort(found, function(a, b)
        if a.value ~= b.value then
            return a.value > b.value
        end
        return a.order < b.order
    end)
    if not self.pieces then
        return found
    end
    -- The board has room for the pre-raid list: those pieces first.
    local first, others = {}, {}
    for _, candidate in ipairs(found) do
        local item = candidate.row.comparison and candidate.row.comparison.item
        table.insert(item and self.pieces[item.id] and first or others, candidate)
    end
    for _, candidate in ipairs(others) do
        first[#first + 1] = candidate
    end
    return first
end

-- The ways to get a piece that the chosen source lets through.
function Projection:choicesFor(key)
    local choices = {}
    for _, choice in ipairs(self.choices[key] or {}) do
        if not self.kind or choice.route.kind == self.kind then
            choices[#choices + 1] = choice
        end
    end
    return choices
end

-- A piece listed in its slot is not repeated among the offers and the copies
-- that show the same comparison.
function Projection:cover(key, result, choices, sources)
    for _, choice in ipairs(choices) do
        local action = choice.action
        if sameDisplayedComparison(action.comparisonResult or action.comparison, result) then
            self.covered[action] = true
        end
    end
    local copies = self.copies[key]
    for _, route in ipairs(sources) do
        local copy = copies and copies[route.kind]
        if
            copy
            and sameDisplayedComparison(copy.comparison, result)
            and (route.kind ~= "bank" or copy.observedAt == route.data.observedAt)
        then
            self.covered[copy] = true
        end
    end
end

function Projection:addPiece(rows, row, additional)
    local result = row.comparison
    if not (result and self:listed(result, self.selection)) then
        return
    end
    local key = personalSourceKey(result)
    local choices = self:choicesFor(key)
    if
        rows.emitted[key]
        or (additional and #choices == 0)
        or (rows.sifted and not rows.sifted(result.item.id, row.sources, choices))
    then
        return
    end
    rows.emitted[key] = true
    if self.kind == "artisan" then
        self.artisans[key] = true
    end
    local sources = additional and {} or row.sources
    self:cover(key, result, choices, sources)
    local source
    for _, choice in ipairs(choices) do
        source = source or choice.action.source
    end
    rows.list[#rows.list + 1] = {
        input = result.item.link,
        comparisonResult = result,
        pilotSources = sources,
        source = source,
        sourceChoices = #choices > 0 and choices or nil,
    }
end

-- A likely gain whose comparison is incomplete: a row with the item, the
-- replaced item and the gain.
function Projection:addEstimate(rows, option)
    local result = option.comparison
    local routes = {}
    for _, route in ipairs(option.routes or {}) do
        if not self.kind or route.kind == self.kind then
            routes[#routes + 1] = route
        end
    end
    if
        #routes == 0
        or not (result and result.item)
        or rows.emitted[personalSourceKey(result)]
        or not self:listed(result)
        or (rows.sifted and not rows.sifted(result.item.id, routes))
    then
        return
    end
    rows.emitted[personalSourceKey(result)] = true
    rows.list[#rows.list + 1] = {
        input = result.item.link,
        comparisonResult = result,
        pilotSources = routes,
        estimate = true,
    }
end

function Projection:slotRows(slot, group)
    local rows = {
        list = {},
        emitted = {},
        sifted = self.board and addon.EquipmentChoices.sifter(self.core),
    }
    for _, candidate in ipairs(self:candidates(slot, group)) do
        if #rows.list == self.limit then
            break
        elseif candidate.estimate then
            self:addEstimate(rows, candidate.row)
        else
            self:addPiece(rows, candidate.row, candidate.additional)
        end
    end
    return rows.list
end

local function slotHeading(slot, equipped)
    local current
    if equipped == false then
        current = L.rewardEmptySlot
    elseif type(equipped) == "table" and equipped.name then
        current = equipped.name
    end
    -- A worn item the game is still loading has no name to show.
    return current and L.upgradePilotCurrent:format(L.equipmentSlots[slot], Widgets.display(current))
        or L.equipmentSlots[slot]
end

-- The slots with something to suggest, and a note for each of the others.
function Projection:slots()
    local entries, notes = {}, {}
    for _, slot in ipairs(Suggestions.pilotSlots) do
        local group = self.pilot[slot]
        local rows = group and self:slotRows(slot, group)
        if rows and self.diagnostic then
            self.diagnostic[slot] = { options = #rows, current = #rows > 0 and "shown" or "shown_no_options" }
        end
        if rows and #rows > 0 then
            entries[#entries + 1] = { heading = slotHeading(slot, group.equipped), rows = rows }
        elseif rows then
            -- A slot with nothing better says so in full. One still being read,
            -- or without items of the chosen source, would look like an empty
            -- heading: it stays out.
            local state = not self.kind and group.state
            if state and state ~= "rewardComparisonIncomplete" then
                notes[#notes + 1] = L.equipmentSlots[slot] .. " · " .. L[state]
            end
        end
    end
    return entries, notes
end

-- What there is to get outside the slots. Of the artisans, the offers already
-- measured, even without a match in the catalogue or when another source won
-- the acquisition list of that item.
function Projection:toAcquire()
    if self.kind ~= "artisan" or self.selection then
        return projectedLegacy(self.saved.acquire, self.kind, self.covered, self.pilot)
    end
    local acquire = {}
    for _, group in ipairs(Suggestions.projectSources(self.saved.sourceGroups or {}, self.kind)) do
        if not self.artisans[group.key] and self:listed(group.comparison) then
            local choices = self:choicesFor(group.key)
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
    return acquire
end

-- Projects the reading again and keeps the result until something changes.
function View:projectPilot(saved, pilot, refreshing, verified)
    local board = self:onBoard()
    local pass = setmetatable({
        core = self.core,
        service = self.core.upgrades,
        character = self.core.character,
        selection = self.manualSelection,
        saved = saved,
        pilot = pilot,
        refreshing = refreshing,
        verified = verified,
        board = board,
        worn = self:wornPieces(),
        kinds = {},
        copies = {},
        choices = {},
        covered = {},
        artisans = {},
    }, Projection)
    if pass.selection then
        -- A profile chosen by hand has no source groups: its quest, offer and
        -- guild rows give their kinds to the source menu.
        pass:addKinds(saved.acquire)
    end
    pass:readCopies()
    pass:readChoices()
    pass:readSlotKinds()
    self.pilotKinds = pass.kinds
    if self.pilotKind and not pass.kinds[self.pilotKind] then
        self.pilotKind = nil
    end
    pass.kind = self:sourceFilter()
    -- A list shows the best three; the board weighs how easy each is to get.
    pass.limit = board and math.huge or 3
    pass.pieces = board and self:preRaidPieces() or nil
    pass.diagnostic = addon.debugBuild and saved.inventory and saved.inventory.pilotDiagnostic and {}
    local entries, notes = pass:slots()
    local owned = projectedLegacy(saved.owned, pass.kind, pass.covered, pilot)
    local acquire = pass:toAcquire()
    local own = #entries > 0 or #notes > 0 or owned ~= saved.owned or acquire ~= saved.acquire
    self.pilotProjection = {
        saved = saved,
        kind = pass.kind,
        pooled = board,
        diagnostic = pass.diagnostic,
        verificationCurrent = verified,
        pages = own and personalPages(owned, acquire, self.pageSize - 1, entries, notes) or saved.pages,
    }
end

-- Offers need not have an entry in the indexed catalogue.
local function offersOnly(saved)
    for _, group in ipairs(saved.sourceGroups or {}) do
        for _, route in ipairs(group.routes) do
            if route.kind == "artisan" then
                return {}
            end
        end
    end
    return nil
end

-- The pages without what came from a catalogue that no longer holds: inventory
-- copies derived from a retired comparison do not reappear while the personal
-- worker catches up.
function View:stalePages(saved, pilot)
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

-- The pages of the list by slot, from the last complete reading.
function View:personalPilotPages(saved)
    local service, scan = self.core.upgrades, self.inventory
    local refreshing = self:refreshingList(saved)
    local selection, pilot = self.manualSelection, saved and saved.pilot
    local current = saved
        and (pilot or selection or self.activeSlotPilot)
        and (refreshing or Suggestions.activePilotCurrent(service, scan))
    if
        selection
        and not (current and saved.selection == selection and scan and scan.selection == selection)
    then
        self.pilotKinds, self.pilotKind, self.pilotProjection = nil, nil, nil
        return {}
    end
    if not pilot and current and self.activeSlotPilot then
        pilot = offersOnly(saved)
    end
    if not pilot or not current then
        self.pilotKinds, self.pilotProjection = nil, nil
        return pilot and self:stalePages(saved, pilot) or saved and saved.pages
    end
    local member = personalMember(self.core)
    -- The estimates of the last complete pass stay while a new pass runs.
    local verified = saved.inventory
        and saved.inventory.hasVerification
        and (
            self.core:ready()
            and not selection
            and saved.inventory == scan.rows
            and member ~= nil
            and scan.level == member.level
        )
    local made = self.pilotProjection
    if
        not made
        or made.saved ~= saved
        or made.kind ~= self:sourceFilter()
        or (made.pooled or false) ~= self:onBoard()
        or made.verificationCurrent ~= verified
    then
        self:projectPilot(saved, pilot, refreshing, verified)
    end
    return self.pilotProjection.pages
end

ui.personalPages = personalPages
