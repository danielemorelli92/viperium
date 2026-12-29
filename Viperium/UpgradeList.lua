local _, addon = ...
-- Equipaggiamento: the list on screen, its caption and the detail beside it, and
-- the strip that chooses the list. A row is drawn in UpgradeListRow.lua.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Picker = addon.NamePicker
local View = addon.UpgradeView
local ui = View.ui
local entryIdentity, flatten, personalRowCurrent = ui.entryIdentity, ui.flatten, ui.personalRowCurrent
local rowActionCaption, sameItem, sourceKindCaption = ui.rowActionCaption, ui.sameItem, ui.sourceKindCaption

-- Draws the list again at once, where it is on screen: not over the first
-- look and not while the window is closed.
function View:redrawList()
    if self.pane:IsVisible() and not self:onBoard() then
        self:refreshList()
    end
end

-- Which rows the list has now, in the order the player chose. `all` keeps every
-- listed row, folded groups included: the detail stays on an item of a folded
-- group.
local function listNow(self)
    local list = { size = self:visibleRows(), personal = self.screen == "personal" }
    local personal = list.personal
    list.loading = (self.pending or 0) > 0
    list.building = personal and self.activeSlotPilot and self.core.profiles.buildTransition
    local pages = list.building and {}
        or personal and (self.snapshotPages or self:personalPilotPages(self.personalProjection))
    -- Only a finished list is saved: a list still filling would replace the
    -- complete one of the last session with a partial one.
    if
        personal
        and pages
        and not self.snapshotPages
        and not list.building
        and not list.loading
        and not (self.inventory and self.inventory.worker)
    then
        self:saveSnapshot(pages)
    end
    list.all = pages
    list.bySource = personal and pages and self.grouping == "source"
    if list.bySource then
        pages = self:sourcePages(pages)
    end
    if pages then
        pages = self:sortedPages(pages, personal)
        local cached = self.flatProjection
        if not cached or cached.pages ~= pages then
            cached = { pages = pages, rows = flatten(pages) }
            self.flatProjection = cached
        end
        list.entries = cached.rows
    else
        list.entries = self:sortedEntries(self.entries or {})
    end
    list.paged = pages and true or false
    return list
end

-- The captions of the columns, the menu of the sources and the grouping.
local function refreshHeads(self, list)
    for key, control in pairs(self.columns) do
        local sort = self.sort
        Theme.setSortCaption(control, sort.field == key and (sort.descending and "desc" or "asc") or nil)
    end
    if self.pilotSourceMenu then
        self.pilotSourceMenu:SetShown(
            list.personal and not list.building and self.pilotKinds and next(self.pilotKinds) ~= nil or false
        )
        Picker.caption(
            self.pilotSourceMenu,
            L.upgradePilotSources:format(sourceKindCaption(self.pilotKind) or L.rewardEquipmentAllSources)
        )
    end
    self.groupingBar:SetShown(list.personal)
    self.groupingLabel:SetShown(list.personal)
    self.groupingBar.select(self.grouping)
end

-- One list that scrolls with the mouse wheel; self.page is its top row. A list
-- made again keeps the row the player scrolled to at the top, wherever that row
-- went (the top stays the top).
local function keepScroll(self, list)
    local kept = list.personal and list.paged
    if kept and self.topIdentity and self.page > 1 then
        for index, entry in ipairs(list.entries) do
            if entryIdentity(entry) == self.topIdentity then
                self.page = index
                break
            end
        end
    end
    if self.initial then
        list.entries = {}
    end
    self.page = math.max(1, math.min(self.page, #list.entries - list.size + 1))
    list.offset = self.page - 1
    self.scrollRows, self.scrollSize = #list.entries, list.size
    if kept then
        self.topIdentity = entryIdentity(list.entries[self.page])
    end
end

-- The line under the rows: what is being read, or why there is nothing.
local function listCaption(self, list)
    local personal, empty = list.personal, list.count == 0
    if personal and self.manualSelection and not list.building and not list.loading then
        return empty and L.upgradeManualNone or L.upgradeManualCaptionAll
    end
    local caption = ""
    -- "Cerco le migliorie…" belongs to a first open with no list at all; a
    -- pass over a list already there (a follow-up, a retry) shows nothing.
    local listed = personal and (self.personalProjection ~= nil or self.snapshotPages ~= nil)
    if list.building then
        caption = L.upgradeActiveBuildUpdating
    elseif empty and personal and self.provisional and not self.snapshotPages then
        -- The first pass is still reading: what it found so far is nothing.
        local observed = self.inventory and self.inventory.itemObservation
        caption = L.upgradePersonalPartialEmpty:format(observed and observed.read or 0)
    elseif empty and list.loading then
        caption = not personal and L.upgradeLoading or not listed and L.upgradePersonalReading or ""
    elseif empty then
        caption = personal and (self.activeSlotPilot and L.upgradePilotEmpty or L.upgradePersonalEmpty)
            or L.upgradeEmpty
    end
    if self.screen == "gear" then
        caption = not self.core.gearOffers.outbox and L.gearOffersUnavailable
            or self.gearStatus and L[self.gearStatus]
            or self.gearDraft and L.gearOfferConfirm:format(
                Widgets.display(addon.GameNames.item(self.gearDraft.name))
            )
            or empty and not list.loading and L.gearOffersEmpty
            or caption
    end
    return caption
end

-- Draws the rows on screen and says where the last one ends.
local function drawRows(self, list)
    self.visible, self.groupEntries, list.count = {}, {}, 0
    -- Row actions belong to the rows only while the list is by slot; by source
    -- the group header carries the action.
    local showActions = false
    for index = 1, list.size do
        local entry = list.entries[list.offset + index]
        -- A source group header counts as a row: folded groups are a list.
        if entry and (not entry.section or entry.group) then
            list.count = list.count + 1
        end
        if entry and not entry.section and not list.bySource and rowActionCaption(entry, list.personal) then
            showActions = true
        end
    end
    list.caption = listCaption(self, list)
    list.layout = self:layoutTable(showActions)
    self.table:SetShown(not self.initial)
    Theme.setText(self.tip, self.initial and "" or list.caption)
    self:placeScrollThumb()
    -- Rows give up a little height before a full page would leave a short table.
    local tableHeight = self.table:GetHeight()
    list.rowHeight = 38
    if type(tableHeight) == "number" and tableHeight > 0 then
        list.rowHeight = math.max(32, math.min(38, math.floor((tableHeight - 33) / list.size)))
    end
    list.selected = self.itemDetail and self.itemDetail.pane:IsShown() and self.itemDetail.result
    local top = 31
    for index, row in ipairs(self.rows) do
        local entry = index <= list.size and list.entries[list.offset + index] or nil
        self.visible[index] = entry
        top = self:drawListRow(list, row, entry, top)
    end
    return top
end

local function placeCaption(self, list, bottom)
    self.tip:ClearAllPoints()
    self.tip:SetPoint("TOPLEFT", self.table, "TOPLEFT", 12, -(bottom + 12))
    self.tip:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -12, -(bottom + 12))
    -- On a short window the caption under a full page would fall outside the
    -- table: leave it out there rather than spill over the window edge.
    local room = self.table:GetHeight() or 0
    if room > 0 and bottom + 12 + 16 > room then
        self.tip:SetShown(false)
    end
    -- With no rows the caption is all there is to read: it moves to the middle.
    -- The slot headings of an empty list are rows too: it stays under them.
    local vacant = list.count == 0 and #list.entries == 0 and not self.initial and list.caption ~= ""
    self.vacant:say(vacant and list.caption or nil)
    self.tip:SetAlpha(vacant and 0 or 1)
end

-- Draws the open detail again if it is of the item it shows, listed here.
local function keepDetailOn(self, entry, chosen)
    local result = entry
        and not entry.section
        and not entry.cached
        and (entry.comparisonResult or entry.comparison)
    return result ~= nil and sameItem(result, chosen) and self:openPersonalDetail(entry)
end

local function keepListedDetail(self, list, chosen)
    for index = 1, list.size do
        if keepDetailOn(self, self.visible[index], chosen) then
            return true
        end
    end
    for _, page in ipairs(list.all or {}) do
        for _, entry in ipairs(page) do
            if keepDetailOn(self, entry, chosen) then
                return true
            end
        end
    end
    return false
end

-- A detail that went out of date with a new reading stays on the same item (and
-- slot) wherever the list made again has it, drawn again only when what it shows
-- changed. An item no longer listed keeps its panel, as updating, while the pass
-- runs; once the pass is over a docked panel goes and the first item is picked.
-- Returns the link of the item that went out of date.
local function keepDetail(self, list)
    local detail = self.itemDetail
    if not (detail and detail.pane:IsShown()) or detail:refresh() or not list.personal or self.initial then
        return nil
    end
    local previous = detail.link
    local kept = keepListedDetail(self, list, detail.result)
    local running = self.provisional or self.inventory and self.inventory.worker
    if not kept and self.wide and not running then
        detail:close()
    end
    return previous
end

-- A wide pane always shows a selected item: the same item again, or the first
-- one that opens.
local function openFirstDetail(self, list, previous)
    if not (list.personal and self.wide) or self.initial or self:detailShown() then
        return
    end
    local candidates = {}
    for index = 1, list.size do
        local entry = self.visible[index]
        local result = entry and not entry.section and (entry.comparisonResult or entry.comparison)
        if result and personalRowCurrent(self, entry) then
            local same = previous and result.item and result.item.link == previous
            table.insert(candidates, same and 1 or #candidates + 1, index)
        end
    end
    for _, index in ipairs(candidates) do
        if
            self.activeSlotPilot
            and self.personalProjection
            and self:openPersonalDetail(self.visible[index], true)
        then
            self:placeDetail()
            return
        end
    end
end

-- The row of the item in the detail is the selected one.
local function selectRows(self)
    local chosen = self:detailShown() and self.itemDetail.result
    for index, row in ipairs(self.rows) do
        if row.control:IsShown() then
            local entry = self.visible[index]
            Theme.selectRow(
                row.control,
                chosen and entry ~= nil and sameItem(chosen, entry.comparisonResult or entry.comparison)
                    or false
            )
        end
    end
end

function View:detailShown()
    return self.itemDetail ~= nil and self.itemDetail.pane:IsShown()
end

function View:refreshList()
    if not self.rows[1] then
        self:buildRows()
    end
    local list = listNow(self)
    refreshHeads(self, list)
    keepScroll(self, list)
    local bottom = drawRows(self, list)
    placeCaption(self, list, bottom)
    self:placeDetail()
    openFirstDetail(self, list, keepDetail(self, list))
    if self.detailEmpty then
        self.detailEmpty:SetShown(list.personal and self.wide and not self.initial and not self:detailShown())
    end
    selectRows(self)
    self:coverList()
end

-- The strip over the lists: every upgrade, In gilda (with a guild gear outbox)
-- and Dagli artigiani.
function View:openChip(key)
    if not self.core:verified() then
        return
    end
    if key == "gear" then
        if self.core.gearOffers.outbox and self.screen ~= "gear" then
            self:load("gear")
        end
    elseif self.screen ~= key then
        if self.board and key == "personal" then
            self.listOpen = true
        end
        self:load(key)
    end
    self:changed()
end

function View:refreshChips(ready)
    local chips = self.chips
    chips:SetShown(ready and self.screen ~= "compare" and not self:onBoard() or false)
    local guild = ready and self.core.gearOffers.outbox ~= nil or false
    if chips.buttons.gear:IsShown() ~= guild then
        chips.buttons.gear:SetShown(guild)
        chips.layout()
    end
    local screen = self.screen
    chips.select((screen == "recipients" or screen == "crafts") and "offers" or screen)
end
