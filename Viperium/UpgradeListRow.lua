local _, addon = ...
-- Equipaggiamento: draws one row of the list, the heading of a slot or of a
-- source, or an item. The rows are updated in place: a frame is anchored again
-- only when its place changes, not at every refresh of a list still filling.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors = Theme.colors
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local ui = View.ui
local buildLabel, dungeonByName, groupMeta = ui.buildLabel, ui.dungeonByName, ui.groupMeta
local personalRowCurrent, personalText, rowActionCaption =
    ui.personalRowCurrent, ui.personalText, ui.rowActionCaption
local sameItem, setChevron, sourceBrief, sourceLines, updatingPersonalTitle =
    ui.sameItem, ui.setChevron, ui.sourceBrief, ui.sourceLines, ui.updatingPersonalTitle

-- The item an entry is about, for the icon of its row.
local function entryItem(view, entry, personal)
    if entry.cached then
        return { id = entry.cached.id, link = entry.cached.link }
    elseif personal then
        return (entry.comparisonResult or entry.comparison).item
    elseif view.screen == "gear" then
        return entry.item
    end
    return view.screen == "offers" and entry.comparison.item or nil
end

-- Where the gain of a group ends: before the button of the group, or in the
-- column of the gains.
local function gainEnd(list, action)
    return action and 12 + 120 or list.layout.actionWidth + list.layout.gainRight
end

-- Only a dungeon group has a picture behind its name. It fades in from the left
-- and ends before the gain, so the name, its count and the number stay on plain
-- ground. A narrow list has no room for it.
local nameRoom, widestArt, narrowestArt = 250, 260, 90

local function drawBandPicture(view, list, row, group, height, action)
    local dungeon = group and group.kind == "dungeon" and dungeonByName(group.caption)
    local right = gainEnd(list, action) + list.layout.gainWidth + 8
    local width = math.min(widestArt, (view.table:GetWidth() or 0) - right - nameRoom)
    dungeon = width >= narrowestArt and dungeon or nil
    local file = dungeon
        and addon.Art.setFirst(row.bandArt, addon.Art.dungeonFiles(view.core.platform, dungeon, nil, "wide"))
    if not dungeon then
        row.bandArt:SetTexture(nil)
    elseif file then
        local place = right .. ":" .. width
        if row.artPlace ~= place then
            row.artPlace = place
            row.bandArt:ClearAllPoints()
            row.bandArt:SetPoint("TOPRIGHT", -right, -1)
            row.bandArt:SetPoint("BOTTOMRIGHT", -right, 1)
            row.bandArt:SetWidth(width)
        end
        addon.Art.coverFile(row.bandArt, file, width, height)
        if CreateColor then
            row.bandArt:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.5))
        else
            row.bandArt:SetAlpha(0.35)
        end
    end
    row.bandArt:SetShown(file and true or false)
end

local function placeHeading(view, row, group, top)
    local anchor = top .. ":" .. tostring(group ~= nil)
    if row.bandAnchor == anchor then
        return
    end
    row.bandAnchor = anchor
    row.band:ClearAllPoints()
    row.band:SetPoint("TOPLEFT", view.table, "TOPLEFT", 1, -top)
    row.band:SetPoint("TOPRIGHT", view.table, "TOPRIGHT", -1, -top)
    row.heading:ClearAllPoints()
    row.heading:SetPoint("LEFT", row.band, "LEFT", group and 28 or 12, 0)
    if not group then
        -- A long slot heading ends inside the table (its tooltip has the whole
        -- text); a group's count follows its name instead.
        row.heading:SetPoint("RIGHT", row.band, "RIGHT", -12, 0)
    end
end

-- The button of a source group, for its best item, and the best gain: under the
-- gain column, or before the button when there is one.
local function drawGroupAction(view, list, row, group, action)
    row.groupAction:SetShown(not not action)
    if row.groupGainAction ~= (action and true or false) then
        row.groupGainAction = action and true or false
        row.groupGain:ClearAllPoints()
        row.groupGain:SetPoint("RIGHT", row.band, "RIGHT", -gainEnd(list, action), 0)
    end
    if not action then
        return
    end
    view.groupEntries[group.entry] = true
    Theme.setText(row.groupAction, action)
    if not row.groupActionPlaced then
        row.groupActionPlaced = true
        row.groupAction:ClearAllPoints()
        row.groupAction:SetPoint("RIGHT", row.band, "RIGHT", -10, 0)
        row.groupAction:SetHeight(26)
    end
end

local function drawHeading(row, entry, group)
    if row.heading:GetText() ~= entry.section and GameTooltip and GameTooltip:IsOwned(row.headingHit) then
        GameTooltip:Hide()
    end
    Theme.setText(row.heading, entry.section)
    if group then
        setChevron(row.chevron, not group.collapsed)
        Theme.setText(row.groupMeta, groupMeta(group.count))
        Theme.setText(row.groupGain, group.bestGain or group.bestResult and P.brief(group.bestResult) or "")
    end
end

-- What a row says: title, detail, replaced item, slot, gain and the lines of
-- its tooltip.
local function rowText(view, list, entry, result)
    local title, detail, replaces, slot, gain, sources
    if list.personal then
        title, detail, replaces, slot, gain, sources =
            personalText(entry, view.core.upgrades, view.manualSelection)
        if not list.bySource and detail then
            detail = table.concat({ detail, sourceBrief(view.core, entry) }, " · ")
        end
        if not personalRowCurrent(view, entry) then
            title, replaces, gain = updatingPersonalTitle(entry), "", ""
        end
    else
        title, detail, replaces, slot, gain = view:entryText(entry)
    end
    if list.bySource and slot and slot ~= "" then
        local labels = { slot, sourceBrief(view.core, entry) }
        if result then
            buildLabel(labels, result)
        end
        detail = table.concat(labels, " · ")
    end
    return title, detail, replaces, slot, gain, sources
end

-- The icon of the worn piece a row would replace.
local function drawReplaced(view, list, row, result)
    local worn = list.personal and result and result.equipped and result.slot and result.equipped[result.slot]
    local api = view.core.platform.api.C_Item
    local icon = worn
        and worn.id
        and list.layout.replacesWidth > 0
        and api
        and view.core.platform:read(api.GetItemIconByID, worn.id)
    row.replacesIcon:SetTexture(icon or nil)
    row.replacesIcon:SetShown(icon ~= nil and icon ~= false)
end

local function placeEntry(view, list, row, top, height)
    local anchor = top .. ":" .. height .. ":" .. list.layout.actionWidth
    if row.controlAnchor == anchor then
        return
    end
    row.controlAnchor = anchor
    row.control:ClearAllPoints()
    row.control:SetPoint("TOPLEFT", view.table, "TOPLEFT", 1, -top)
    row.control:SetPoint("TOPRIGHT", view.table, "TOPRIGHT", -(1 + list.layout.actionWidth), -top)
    row.control:SetHeight(height)
end

local function drawEntry(view, list, row, entry, action, top, shownLink)
    local layout = list.layout
    local result = entry.comparisonResult or entry.comparison
    Theme.selectRow(row.control, list.selected and sameItem(list.selected, result))
    row.title:SetShown(true)
    row.detail:SetShown(true)
    row.slot:SetShown(layout.slotWidth > 0)
    row.replaces:SetShown(layout.replacesWidth > 0)
    row.gain:SetShown(true)
    local resolved = result and result.item or entry.cached
    local quality = resolved and resolved.id and Theme.itemQuality(resolved.id)
    row.title:SetTextColor(unpack(quality and Theme.qualityColor(quality) or colors.text))
    local title, detail, replaces, slot, gain, sources = rowText(view, list, entry, result)
    row.control.sourceDetails = sources
    if shownLink ~= row.control.itemLink then
        sourceLines(row.control)
    end
    drawReplaced(view, list, row, result)
    Theme.setText(row.title, title or "")
    Theme.setText(row.detail, detail or "")
    Theme.setText(row.slot, slot or "")
    Theme.setText(row.replaces, replaces or "")
    row.replaces:SetTextColor(unpack(replaces == L.upgradeEmptySlot and colors.muted or colors.secondary))
    Theme.setText(row.gain, gain or "")
    if action then
        Theme.setText(row.action, action)
        if row.actionAnchor ~= top then
            row.actionAnchor = top
            row.action:ClearAllPoints()
            row.action:SetPoint("TOPRIGHT", view.table, "TOPRIGHT", -8, -(top + 7))
            row.action:SetHeight(24)
        end
    end
end

--- Draws an entry of the list in a row, `top` pixels under the edge of the
--- table, or empties the row. Returns where the next one starts.
function View:drawListRow(list, row, entry, top)
    local isEntry = entry ~= nil and not entry.section
    local isHeading = entry ~= nil and not isEntry
    local group = isHeading and entry.group or nil
    local height = isHeading and list.rowHeight - 2 or list.rowHeight
    local shownLink = row.control.itemLink
    local item = isEntry and entryItem(self, entry, list.personal) or nil
    row.control.sourceDetails = nil
    if row.iconItem ~= item then
        row.iconItem = item
        Widgets.setItem(row.control, item and item.id, item and item.link)
    end
    row.heading:SetShown(isHeading)
    row.band:SetShown(isHeading)
    row.headingHit:SetShown(list.personal and isHeading)
    row.chevron:SetShown(group ~= nil)
    row.groupMeta:SetShown(group ~= nil)
    row.groupGain:SetShown(group ~= nil and (group.bestResult ~= nil or group.bestGain ~= nil))
    row.control:SetShown(isEntry)
    if not isEntry then
        row.replacesIcon:Hide()
    end
    local groupAction = group and group.entry and rowActionCaption(group.entry, true)
    drawBandPicture(self, list, row, group, height, groupAction)
    if isHeading then
        placeHeading(self, row, group, top)
    end
    local action = isEntry and not list.bySource and rowActionCaption(entry, list.personal)
    row.action:SetShown(not not action)
    drawGroupAction(self, list, row, group, groupAction)
    if isEntry then
        placeEntry(self, list, row, top, height)
        drawEntry(self, list, row, entry, action, top, shownLink)
    elseif isHeading then
        drawHeading(row, entry, group)
    end
    return entry and top + height or top
end
