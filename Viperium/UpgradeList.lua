local _, addon = ...
-- Equipaggiamento: draws the list on screen and the strip that chooses it.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Picker = addon.NamePicker
local colors = Theme.colors
local View = addon.UpgradeView
local ui = View.ui
local buildLabel, compactGain, dungeonByName, entryIdentity =
    ui.buildLabel, ui.compactGain, ui.dungeonByName, ui.entryIdentity
local flatten, groupMeta, personalRowCurrent, personalText =
    ui.flatten, ui.groupMeta, ui.personalRowCurrent, ui.personalText
local rowActionCaption, sameItem, setChevron, sourceBrief =
    ui.rowActionCaption, ui.sameItem, ui.setChevron, ui.sourceBrief
local sourceKindCaption, sourceLines, updatingPersonalTitle =
    ui.sourceKindCaption, ui.sourceLines, ui.updatingPersonalTitle

-- Draws the list again at once, where it is on screen: not over the first
-- look and not while the window is closed.
function View:redrawList()
    if self.pane:IsVisible() and not self:onBoard() then
        self:refreshList()
    end
end

function View:refreshList()
    if not self.rows[1] then
        self:buildRows()
    end
    local entries, size = self.entries or {}, self:visibleRows()
    local personal = self.screen == "personal"
    local buildPending = personal and self.activeSlotPilot and self.core.profiles.buildTransition
    local pageRows = buildPending and {}
        or personal and (self.snapshotPages or self:personalPilotPages(self.personalProjection))
    -- Only a finished list is saved: a list still filling would replace the
    -- complete one of the last session with a partial one.
    if
        personal
        and pageRows
        and not self.snapshotPages
        and not buildPending
        and (self.pending or 0) == 0
        and not (self.inventory and self.inventory.worker)
    then
        self:saveSnapshot(pageRows)
    end
    local bySource = personal and pageRows and self.grouping == "source"
    -- Every listed row, folded groups included: the detail stays on an item
    -- of a folded group.
    local listedPages = pageRows
    if bySource then
        pageRows = self:sourcePages(pageRows)
    end
    if pageRows then
        pageRows = self:sortedPages(pageRows, personal)
    else
        entries = self:sortedEntries(entries)
    end
    for key, control in pairs(self.columns) do
        local sort = self.sort
        Theme.setSortCaption(control, sort.field == key and (sort.descending and "desc" or "asc") or nil)
    end
    if self.pilotSourceMenu then
        self.pilotSourceMenu:SetShown(
            personal and not buildPending and self.pilotKinds and next(self.pilotKinds) ~= nil or false
        )
        Picker.caption(
            self.pilotSourceMenu,
            L.upgradePilotSources:format(sourceKindCaption(self.pilotKind) or L.rewardEquipmentAllSources)
        )
    end
    self.groupingBar:SetShown(personal)
    self.groupingLabel:SetShown(personal)
    self.groupingBar.select(self.grouping)
    -- One list that scrolls with the mouse wheel; self.page is its top row.
    -- A list made again keeps the row the player scrolled to at the top,
    -- wherever that row went (the top stays the top).
    if pageRows then
        local cached = self.flatProjection
        if not cached or cached.pages ~= pageRows then
            cached = { pages = pageRows, rows = flatten(pageRows) }
            self.flatProjection = cached
        end
        entries = cached.rows
    end
    if personal and pageRows and self.topIdentity and self.page > 1 then
        for index, entry in ipairs(entries) do
            if entryIdentity(entry) == self.topIdentity then
                self.page = index
                break
            end
        end
    end
    if self.initial then
        entries = {}
    end
    self.page = math.max(1, math.min(self.page, #entries - size + 1))
    local offset = self.page - 1
    self.scrollRows, self.scrollSize = #entries, size
    if personal and pageRows then
        self.topIdentity = entryIdentity(entries[self.page])
    end
    self.visible, self.groupEntries = {}, {}
    local loading = (self.pending or 0) > 0
    local caption = ""
    local count = 0
    for index = 1, size do
        local entry = entries[offset + index]
        -- A source group header counts as a row: folded groups are a list.
        if entry and (not entry.section or entry.group) then
            count = count + 1
        end
    end
    -- "Cerco le migliorie…" belongs to a first open with no list at all; a
    -- pass over a list already there (a follow-up, a retry) shows nothing.
    local listed = personal and (self.personalProjection ~= nil or self.snapshotPages ~= nil)
    if buildPending then
        caption = L.upgradeActiveBuildUpdating
    elseif count == 0 and personal and self.provisional and not self.snapshotPages then
        -- The first pass is still reading: what it found so far is nothing.
        local observed = self.inventory and self.inventory.itemObservation
        caption = L.upgradePersonalPartialEmpty:format(observed and observed.read or 0)
    elseif count == 0 and loading then
        caption = not personal and L.upgradeLoading or not listed and L.upgradePersonalReading or ""
    elseif count == 0 then
        caption = personal and (self.activeSlotPilot and L.upgradePilotEmpty or L.upgradePersonalEmpty)
            or L.upgradeEmpty
    end
    if self.screen == "gear" then
        caption = not self.core.gearOffers.outbox and L.gearOffersUnavailable
            or self.gearStatus and L[self.gearStatus]
            or self.gearDraft and L.gearOfferConfirm:format(
                Widgets.display(addon.GameNames.item(self.gearDraft.name))
            )
            or count == 0 and not loading and L.gearOffersEmpty
            or caption
    end
    if personal and self.manualSelection and not buildPending and not loading then
        caption = count == 0 and L.upgradeManualNone or L.upgradeManualCaptionAll
    end
    -- Row actions belong to the rows only while the list is by slot; by
    -- source the group header carries the action.
    local showActions = false
    for index = 1, size do
        local entry = entries[offset + index]
        if entry and not entry.section and not bySource and rowActionCaption(entry, personal) then
            showActions = true
        end
    end
    local layout = self:layoutTable(showActions)
    self.table:SetShown(not self.initial)
    Theme.setText(self.tip, self.initial and "" or caption)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page + size <= #entries)
    self.previous:Hide()
    self.next:Hide()
    self.count:Hide()
    self:placeScrollThumb()
    -- Rows give up a little height before a full page would leave a short
    -- table.
    local tableHeight = self.table:GetHeight()
    local rowHeight = 38
    if type(tableHeight) == "number" and tableHeight > 0 then
        rowHeight = math.max(32, math.min(38, math.floor((tableHeight - 33) / size)))
    end
    local top, tipTop = 31, nil
    local selected = self.itemDetail and self.itemDetail.pane:IsShown() and self.itemDetail.result
    for index, row in ipairs(self.rows) do
        local entry = index <= size and entries[offset + index] or nil
        local updating = personal and not personalRowCurrent(self, entry)
        self.visible[index] = entry
        row.control.sourceDetails = nil
        local isEntry = entry ~= nil and not entry.section
        local item = isEntry and entry.cached and { id = entry.cached.id, link = entry.cached.link }
            or isEntry and (personal and (entry.comparisonResult or entry.comparison).item or self.screen == "gear" and entry.item or self.screen == "offers" and entry.comparison.item)
            or nil
        local shownLink = row.control.itemLink
        if row.iconItem ~= item then
            row.iconItem = item
            Widgets.setItem(row.control, item and item.id, item and item.link)
        end
        local group = entry and not isEntry and entry.group or nil
        local isHeading = entry ~= nil and not isEntry
        local height = isHeading and rowHeight - 2 or rowHeight
        row.heading:SetShown(isHeading)
        row.band:SetShown(isHeading)
        row.headingHit:SetShown(personal and isHeading)
        row.chevron:SetShown(group ~= nil)
        row.groupMeta:SetShown(group ~= nil)
        row.groupGain:SetShown(group ~= nil and (group.bestResult ~= nil or group.bestGain ~= nil))
        row.control:SetShown(isEntry)
        if not isEntry then
            row.replacesIcon:Hide()
        end
        -- Only a dungeon group has a picture behind its name.
        local dungeonKey = group and group.kind == "dungeon" and dungeonByName(group.caption)
        local bandFile = dungeonKey
            and addon.Art.setFirst(
                row.bandArt,
                addon.Art.dungeonFiles(self.core.platform, dungeonKey, nil, "wide")
            )
        if not dungeonKey then
            row.bandArt:SetTexture(nil)
        elseif bandFile then
            addon.Art.coverFile(row.bandArt, bandFile, 260, height)
            -- The picture fades in from the left, behind the gain and the
            -- group action, so the name and its count stay on plain ground.
            if CreateColor then
                row.bandArt:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.5))
            else
                row.bandArt:SetAlpha(0.35)
            end
        end
        row.bandArt:SetShown(bandFile and true or false)
        -- Rows are updated in place: a frame is anchored again only when its
        -- place changes, not at every refresh of a list still filling.
        if isHeading and row.bandAnchor ~= top .. ":" .. tostring(group ~= nil) then
            row.bandAnchor = top .. ":" .. tostring(group ~= nil)
            row.band:ClearAllPoints()
            row.band:SetPoint("TOPLEFT", self.table, "TOPLEFT", 1, -top)
            row.band:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -1, -top)
            row.heading:ClearAllPoints()
            row.heading:SetPoint("LEFT", row.band, "LEFT", group and 28 or 12, 0)
            if not group then
                -- A long slot heading ends inside the table (its tooltip has
                -- the whole text); a group's count follows its name instead.
                row.heading:SetPoint("RIGHT", row.band, "RIGHT", -12, 0)
            end
        end
        local action = isEntry and not bySource and rowActionCaption(entry, personal)
        row.action:SetShown(not not action)
        local groupAction = group and group.entry and rowActionCaption(group.entry, true)
        row.groupAction:SetShown(not not groupAction)
        -- The best gain of a group sits under the gain column, or before the
        -- group's button when it has one.
        if row.groupGainAction ~= (groupAction and true or false) then
            row.groupGainAction = groupAction and true or false
            row.groupGain:ClearAllPoints()
            row.groupGain:SetPoint(
                "RIGHT",
                row.band,
                "RIGHT",
                groupAction and -(12 + 120) or -(layout.actionWidth + layout.gainRight),
                0
            )
        end
        if groupAction then
            self.groupEntries[group.entry] = true
            Theme.setText(row.groupAction, groupAction)
            if not row.groupActionPlaced then
                row.groupActionPlaced = true
                row.groupAction:ClearAllPoints()
                row.groupAction:SetPoint("RIGHT", row.band, "RIGHT", -10, 0)
                row.groupAction:SetHeight(26)
            end
        end
        if isEntry then
            local anchor = top .. ":" .. height .. ":" .. layout.actionWidth
            if row.controlAnchor ~= anchor then
                row.controlAnchor = anchor
                row.control:ClearAllPoints()
                row.control:SetPoint("TOPLEFT", self.table, "TOPLEFT", 1, -top)
                row.control:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -(1 + layout.actionWidth), -top)
                row.control:SetHeight(height)
            end
            Theme.selectRow(
                row.control,
                selected and sameItem(selected, entry.comparisonResult or entry.comparison)
            )
            row.title:SetShown(true)
            row.detail:SetShown(true)
            row.slot:SetShown(layout.slotWidth > 0)
            row.replaces:SetShown(layout.replacesWidth > 0)
            row.gain:SetShown(true)
            local result = entry.comparisonResult or entry.comparison
            local resolved = result and result.item or entry.cached
            local quality = resolved and resolved.id and Theme.itemQuality(resolved.id)
            row.title:SetTextColor(unpack(quality and Theme.qualityColor(quality) or colors.text))
            local title, detail, replaces, slot, gain, sourceDetails
            if personal then
                title, detail, replaces, slot, gain, sourceDetails =
                    personalText(entry, self.core.upgrades, self.manualSelection)
                if not bySource and detail then
                    detail = table.concat({ detail, sourceBrief(self.core, entry) }, " · ")
                end
                -- An estimate says so in its meta line ("stima parziale").
                if updating then
                    title, replaces, gain = updatingPersonalTitle(entry), "", ""
                end
            else
                title, detail, replaces, slot, gain = self:entryText(entry)
            end
            row.control.sourceDetails = sourceDetails
            if shownLink ~= row.control.itemLink then
                sourceLines(row.control)
            end
            if bySource and slot and slot ~= "" then
                local labels = { slot }
                if personal then
                    labels[2] = sourceBrief(self.core, entry)
                end
                if result then
                    buildLabel(labels, result)
                end
                detail = table.concat(labels, " · ")
            end
            local old = personal
                and result
                and result.equipped
                and result.slot
                and result.equipped[result.slot]
            local api = self.core.platform.api.C_Item
            local oldIcon = old
                and old.id
                and layout.replacesWidth > 0
                and api
                and self.core.platform:read(api.GetItemIconByID, old.id)
            row.replacesIcon:SetTexture(oldIcon or nil)
            row.replacesIcon:SetShown(oldIcon ~= nil and oldIcon ~= false)
            Theme.setText(row.title, title or "")
            Theme.setText(row.detail, detail or "")
            Theme.setText(row.slot, slot or "")
            Theme.setText(row.replaces, replaces or "")
            row.replaces:SetTextColor(
                unpack(replaces == L.upgradeEmptySlot and colors.muted or colors.secondary)
            )
            Theme.setText(row.gain, gain or "")
            if action then
                Theme.setText(row.action, action)
                if row.actionAnchor ~= top then
                    row.actionAnchor = top
                    row.action:ClearAllPoints()
                    row.action:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -8, -(top + 7))
                    row.action:SetHeight(24)
                end
            end
        elseif entry then
            if
                row.heading:GetText() ~= entry.section
                and GameTooltip
                and GameTooltip:IsOwned(row.headingHit)
            then
                GameTooltip:Hide()
            end
            Theme.setText(row.heading, entry.section)
            if group then
                setChevron(row.chevron, not group.collapsed)
                Theme.setText(row.groupMeta, groupMeta(group.count))
                Theme.setText(
                    row.groupGain,
                    group.bestGain or group.bestResult and compactGain(group.bestResult) or ""
                )
            end
        end
        if entry then
            top = top + height
        end
        tipTop = top
    end
    self.tip:ClearAllPoints()
    self.tip:SetPoint("TOPLEFT", self.table, "TOPLEFT", 12, -((tipTop or 31) + 12))
    self.tip:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -12, -((tipTop or 31) + 12))
    -- On a short window the caption under a full page would fall outside the
    -- table: leave it out there rather than spill over the window edge.
    local captionRoom = self.table:GetHeight() or 0
    if captionRoom > 0 and (tipTop or 31) + 12 + 16 > captionRoom then
        self.tip:SetShown(false)
    end
    -- With no rows the caption is all there is to read: it moves to the middle.
    -- The slot headings of an empty list are rows too: it stays under them.
    local vacant = count == 0 and #entries == 0 and not self.initial and caption ~= ""
    self.vacant:say(vacant and caption or nil)
    self.tip:SetAlpha(vacant and 0 or 1)
    self:placeDetail()
    local detail = self.itemDetail
    local previous
    if detail and detail.pane:IsShown() and not detail:refresh() and personal and not self.initial then
        -- A detail that went out of date with a new reading stays on the same
        -- item (and slot) wherever the list made again has it, drawn again
        -- only when what it shows changed. An item no longer listed keeps
        -- its panel, as updating, while the pass runs; once the pass is over
        -- a docked panel goes and the first item is picked.
        previous = detail.link
        local chosen = detail.result
        local function keep(entry)
            local result = entry
                and not entry.section
                and not entry.cached
                and (entry.comparisonResult or entry.comparison)
            return result ~= nil and sameItem(result, chosen) and self:openPersonalDetail(entry)
        end
        local kept = false
        for index = 1, size do
            if keep(self.visible[index]) then
                kept = true
                break
            end
        end
        for _, page in ipairs(not kept and listedPages or {}) do
            for _, entry in ipairs(page) do
                if keep(entry) then
                    kept = true
                    break
                end
            end
            if kept then
                break
            end
        end
        local running = self.provisional or self.inventory and self.inventory.worker
        if not kept and self.wide and not running then
            detail:close()
        end
    end
    if personal and self.wide and not self.initial and not (detail and detail.pane:IsShown()) then
        -- A wide pane always shows a selected item: the same item again, or
        -- the first one that opens.
        local candidates = {}
        for index = 1, size do
            local entry = self.visible[index]
            local result = entry and not entry.section and (entry.comparisonResult or entry.comparison)
            if result and result.contractVersion == 1 and personalRowCurrent(self, entry) then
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
                for other, row in ipairs(self.rows) do
                    if row.control:IsShown() then
                        Theme.selectRow(row.control, other == index)
                    end
                end
                break
            end
        end
    end
    if self.detailEmpty then
        self.detailEmpty:SetShown(
            personal
                and self.wide
                and not self.initial
                and not (self.itemDetail and self.itemDetail.pane:IsShown())
        )
    end
    local chosen = self.itemDetail and self.itemDetail.pane:IsShown() and self.itemDetail.result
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
