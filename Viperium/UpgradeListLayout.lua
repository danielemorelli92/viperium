local _, addon = ...
-- Equipaggiamento: the rows of the lists and the place of everything around them.
local Widgets, Theme = addon.Widgets, addon.Theme
local colors = Theme.colors
local View = addon.UpgradeView
local ui = View.ui

-- Compact token buttons: secondary unless told otherwise.
local function styled(control, kind)
    Theme.buttonFont(control, "meta")
    return Theme.styleButton(control, kind or "secondary", true)
end

local function fullTextTooltip(control, caption)
    control:HookScript("OnEnter", function(owner)
        local text = caption()
        if GameTooltip and text and text ~= "" then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:SetText(text, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    local function hide(owner)
        if GameTooltip and GameTooltip:IsOwned(owner) then
            GameTooltip:Hide()
        end
    end
    control:HookScript("OnLeave", hide)
    control:HookScript("OnHide", hide)
end

-- Where the item of a row comes from, under its tooltip.
local function sourceLines(owner)
    if owner.sourceDetails and GameTooltip and GameTooltip.AddLine and GameTooltip:IsOwned(owner) then
        for position, line in ipairs(owner.sourceDetails) do
            if type(line) == "string" then
                GameTooltip:AddLine(line, 1, 1, 1, true)
            else
                -- A source: its name, then how hard it is.
                if position > 1 then
                    GameTooltip:AddLine(" ")
                end
                local gold, muted = colors.gold, colors.muted
                GameTooltip:AddLine(line[1], gold[1], gold[2], gold[3], true)
                GameTooltip:AddLine(line[2], muted[1], muted[2], muted[3], true)
            end
        end
        GameTooltip:Show()
    end
end

-- The rows of the long list, made the first time it is drawn: the page opens on
-- the worn pieces, which do not need them.
function View:buildRows()
    local pane = self.pane
    for index = 1, self.maxRows do
        local control = Theme.tableRow(pane, function()
            self:openEntry(self.visible[index])
        end)
        control:SetHeight(38)
        Widgets.itemIcon(control, 24, 10)
        control.compareTooltip = true
        control:HookScript("OnEnter", sourceLines)
        control.itemIcon:Hide()
        local action = Widgets.button(pane, "", 104, function()
            self:openEntrySource(self.visible[index])
        end)
        styled(action)
        -- Group header: the panel-header tint under a gold line, a chevron,
        -- the caption, one meta line, the best gain and the group action.
        local band = CreateFrame("Frame", nil, pane)
        Theme.rectangle(band, colors.panelHeader):SetAllPoints()
        Theme.line(band, "TOP", colors.frame)
        Theme.line(band, "BOTTOM", colors.frame)
        band:SetHeight(36)
        band:Hide()
        -- A dungeon group shows a strip of the dungeon's picture on the right
        -- of its heading, fading in from the header tint.
        local bandArt = band:CreateTexture(nil, "BORDER")
        bandArt:SetPoint("TOPRIGHT", 0, -1)
        bandArt:SetPoint("BOTTOMRIGHT", 0, 1)
        bandArt:SetWidth(260)
        local chevron = Theme.icon(band, "right", 12, colors.goldTitle)
        chevron:SetPoint("LEFT", 10, 0)
        local headingRow = Theme.font(Theme.label(band, "GameFontNormal", colors.goldTitle), "panel")
        headingRow:SetWordWrap(false)
        headingRow:SetJustifyV("MIDDLE")
        headingRow:SetJustifyH("LEFT")
        local groupMeta = Theme.text(band, "meta", colors.secondary)
        groupMeta:SetWordWrap(false)
        local groupGain = Theme.text(band, "body", colors.mint)
        groupGain:SetJustifyH("RIGHT")
        local groupAction = Widgets.button(pane, "", 112, function()
            local group = self.visible[index] and self.visible[index].group
            if group and group.entry then
                self:openEntrySource(group.entry)
            end
        end)
        styled(groupAction)
        groupAction:Hide()
        -- A plain mouse frame, not a button: the header is not a control of
        -- its own, a click only opens or folds the group.
        local headingHit = CreateFrame("Frame", nil, pane)
        headingHit:SetAllPoints(band)
        headingHit:EnableMouse(true)
        headingHit:Hide()
        headingHit:SetScript("OnMouseUp", function()
            local group = self.visible[index] and self.visible[index].group
            if group then
                self.collapsed = self.collapsed or {}
                self.collapsed[group.key] = not group.collapsed
                self.sourceProjection = nil
                self:refreshList()
            end
        end)
        fullTextTooltip(headingHit, function()
            return headingRow:GetText()
        end)
        groupAction:SetFrameLevel(headingHit:GetFrameLevel() + 2)
        local title = Theme.font(Theme.label(control, "GameFontNormal", colors.text), "body")
        title:SetWordWrap(false)
        local detail = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.muted), "meta")
        detail:SetWordWrap(false)
        local slot = Theme.text(control, "body", colors.secondary)
        slot:SetWordWrap(false)
        local replaces = Theme.font(Theme.label(control, "GameFontHighlightSmall", colors.secondary), "body")
        replaces:SetWordWrap(false)
        local replacesIcon = control:CreateTexture(nil, "ARTWORK")
        replacesIcon:SetSize(16, 16)
        replacesIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        replacesIcon:Hide()
        local gain = Theme.text(control, "body", colors.mint)
        gain:SetJustifyH("RIGHT")
        gain:SetWordWrap(false)
        self.rows[index] = {
            control = control,
            action = action,
            heading = headingRow,
            band = band,
            bandArt = bandArt,
            chevron = chevron,
            groupMeta = groupMeta,
            groupGain = groupGain,
            groupAction = groupAction,
            headingHit = headingHit,
            title = title,
            detail = detail,
            slot = slot,
            replaces = replaces,
            replacesIcon = replacesIcon,
            gain = gain,
        }
    end
end

-- A group chevron: right when collapsed, down when open.
local function setChevron(texture, open)
    Theme.setIcon(texture, open and "down" or "right", colors.goldTitle)
end

-- Column offsets from the right edge of a row; columns drop out as the
-- table narrows.
local function columnLayout(width, slotInDetail)
    local layout = { gainWidth = 64, gainRight = 12 }
    local right = layout.gainRight + layout.gainWidth + 14
    layout.replacesWidth = width >= 560 and 150 or width >= 430 and 112 or 0
    layout.replacesRight = right
    if layout.replacesWidth > 0 then
        right = right + layout.replacesWidth + 10
    end
    layout.slotWidth = not slotInDetail and width >= 500 and 76 or 0
    layout.slotRight = right
    if layout.slotWidth > 0 then
        right = right + layout.slotWidth + 10
    end
    layout.nameRight = right
    return layout
end

local function placeColumn(region, owner, right, width, top, height)
    region:ClearAllPoints()
    if width <= 0 then
        region:Hide()
        return
    end
    region:SetPoint("TOPLEFT", owner, "TOPRIGHT", -right - width, top)
    region:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -right, top)
    region:SetHeight(height)
end

-- The toolbar under the sub-view strip. A narrow pane moves the grouping
-- switch next to the profile menus and the pager into the table header.
function View:layoutToolbar()
    local width = self.pane:GetWidth()
    local narrow = type(width) == "number" and width > 0 and width < 700
    if self.narrow == narrow then
        return
    end
    self.narrow = narrow
    local bar = self.groupingBar
    for _, option in pairs(bar.buttons) do
        Theme.buttonFont(option, narrow and "meta" or "body")
        option:SetHeight(narrow and 24 or 30)
    end
    bar:SetHeight(narrow and 26 or 32)
    bar.layout()
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", 0, narrow and -42 or 0)
    self.groupingLabel:SetAlpha(narrow and 0 or 1)
    if self.pilotBuildMenu then
        self.pilotBuildMenu:SetWidth(narrow and 168 or 250)
        self.menuPlace = nil
        if self.board then
            self:placeBuildMenu()
        end
        self.pilotSourceMenu:ClearAllPoints()
        self.pilotSourceMenu:SetPoint("TOPLEFT", narrow and 174 or 258, -44)
        self.pilotSourceMenu:SetWidth(narrow and 112 or 180)
    end
    self.next:ClearAllPoints()
    if narrow then
        self.next:SetPoint("RIGHT", self.tableHeader, "RIGHT", -6, 0)
    else
        self.next:SetPoint("TOPRIGHT", 0, -43)
    end
    self.next:SetSize(narrow and 22 or 26, narrow and 22 or 26)
    self.previous:SetSize(narrow and 22 or 26, narrow and 22 or 26)
end

function View:wideLayout()
    local width = self.pane:GetWidth()
    return type(width) == "number" and width >= 760
end

-- The table sits under the toolbar; on a wide pane the personal list leaves
-- the right column to the item detail panel.
function View:layoutTable(showActions)
    local personal = self.screen == "personal"
    local wide = personal and self:wideLayout()
    local detailWidth = wide and 292 or 0
    -- Grouped by source, the slot moves under the item name and its column
    -- goes, since the group header already names the source.
    local slotInDetail = personal and self.grouping == "source"
    local key = tostring(wide)
        .. ":"
        .. tostring(showActions)
        .. ":"
        .. tostring(self.pane:GetWidth())
        .. ":"
        .. tostring(slotInDetail)
        .. ":"
        .. tostring(self.screen == "offers")
    self.wide = wide
    if self.board then
        self:placeBuildMenu()
    end
    if self.layoutKey == key then
        return self.layout
    end
    self.layoutKey = key
    self:layoutToolbar()
    self.table:ClearAllPoints()
    -- The offers of the artisans have no controls over the list.
    self.table:SetPoint("TOPLEFT", 0, self.screen == "offers" and -44 or -76)
    self.table:SetPoint("BOTTOMRIGHT", wide and -(detailWidth + 14) or 0, 0)
    local paneWidth = self.pane:GetWidth()
    local width = (type(paneWidth) == "number" and paneWidth > 0 and paneWidth or 560)
        - detailWidth
        - (wide and 14 or 0)
    local rowWidth = width - 2 - (showActions and 112 or 0)
    local layout = columnLayout(rowWidth, slotInDetail)
    layout.actionWidth = showActions and 112 or 0
    self.layout = layout
    local header = self.tableHeader
    local offset = layout.actionWidth
    local best = self.columns.best
    best:ClearAllPoints()
    best:SetPoint("LEFT", header, "LEFT", 12, 0)
    best:SetPoint("RIGHT", header, "RIGHT", -(offset + layout.nameRight), 0)
    for _, column in ipairs({ "slot", "replaces", "gain" }) do
        local region = self.columns[column]
        local columnWidth = layout[column .. "Width"]
        placeColumn(region, header, offset + layout[column .. "Right"], columnWidth, -9, 12)
        region:SetShown(columnWidth > 0)
        if columnWidth > 0 and column ~= "gain" then
            -- The clickable caption ends with its text, so the pager a narrow
            -- pane puts in the header stays clear of it.
            local captionWidth = math.min(columnWidth, math.ceil(Theme.textWidth(region.label, 7)) + 18)
            region:ClearAllPoints()
            region:SetPoint(
                "TOPLEFT",
                header,
                "TOPRIGHT",
                -(offset + layout[column .. "Right"]) - columnWidth,
                -9
            )
            region:SetSize(captionWidth, 12)
        end
    end
    for _, row in ipairs(self.rows) do
        local control = row.control
        row.title:ClearAllPoints()
        row.title:SetPoint("BOTTOMLEFT", control, "LEFT", 44, 0)
        row.title:SetPoint("BOTTOMRIGHT", control, "RIGHT", -layout.nameRight, 0)
        row.detail:ClearAllPoints()
        row.detail:SetPoint("TOPLEFT", control, "LEFT", 44, -2)
        row.detail:SetPoint("TOPRIGHT", control, "RIGHT", -layout.nameRight, -2)
        for _, column in ipairs({ "slot", "replaces", "gain" }) do
            local region, columnWidth = row[column], layout[column .. "Width"]
            region:ClearAllPoints()
            if columnWidth > 0 then
                local right = layout[column .. "Right"]
                -- The replaced item's icon sits before its name.
                local indent = column == "replaces" and 20 or 0
                region:SetPoint("LEFT", control, "RIGHT", -right - columnWidth + indent, 0)
                region:SetPoint("RIGHT", control, "RIGHT", -right, 0)
            end
        end
        row.replacesIcon:ClearAllPoints()
        row.replacesIcon:SetPoint("LEFT", control, "RIGHT", -layout.replacesRight - layout.replacesWidth, 0)
        local band = row.band
        row.heading:ClearAllPoints()
        row.heading:SetPoint("LEFT", band, "LEFT", 28, 0)
        -- The list sets the indent of each heading again (a slot has none).
        row.bandAnchor = nil
        row.groupGain:ClearAllPoints()
        row.groupGain:SetPoint("RIGHT", band, "RIGHT", -(layout.actionWidth + layout.gainRight), 0)
        row.groupGain:SetWidth(layout.gainWidth)
        row.groupGainAction = nil
        row.groupMeta:ClearAllPoints()
        row.groupMeta:SetPoint("LEFT", row.heading, "RIGHT", 10, 0)
        row.groupMeta:SetPoint("RIGHT", row.groupGain, "LEFT", -8, 0)
    end
    return layout
end

-- The item detail: the right column of a wide pane, or over the list.
function View:placeDetail()
    local detail = self.itemDetail
    if not detail then
        return
    end
    local wide = self.screen == "personal" and self.wide
    if detail.wide ~= wide then
        detail.pane:ClearAllPoints()
        if wide then
            detail.pane:SetPoint("TOPLEFT", self.pane, "TOPRIGHT", -292, -76)
            detail.pane:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOMRIGHT", 0, 0)
        else
            detail.pane:SetAllPoints(self.pane)
        end
        detail:setDocked(wide)
    end
end

function View:placeScrollThumb()
    local thumb, total, shown = self.scrollThumb, self.scrollRows or 0, self.scrollSize or 0
    local height = self.table:GetHeight()
    if self.initial or total <= shown or type(height) ~= "number" or height <= 40 then
        thumb:Hide()
        return
    end
    local track = height - 33
    local size = math.max(16, track * shown / total)
    local y = 31 + (track - size) * (self.page - 1) / math.max(1, total - shown)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", self.table, "TOPRIGHT", -2, -y)
    thumb:SetHeight(size)
    thumb:Show()
end

-- Rows that fit in the table: the list scrolls under them.
function View:visibleRows()
    local height = self.table:GetHeight()
    if type(height) ~= "number" or height <= 0 then
        return self.pageSize
    end
    return math.max(1, math.min(self.maxRows, math.floor((height - 33) / 38)))
end

-- On a narrow pane the item detail is a screen of its own: the list and its
-- controls hide under it and come back with "Torna alle migliorie".
function View:coverList()
    local detail = self.itemDetail
    local covered = not self.wide and self.screen == "personal" and detail ~= nil and detail.pane:IsShown()
    if covered then
        self:hideList()
    end
    self.covered = covered or nil
end

function View:hideList()
    self.chips:Hide()
    self.groupingBar:Hide()
    self.groupingLabel:Hide()
    self.table:Hide()
    if self.pilotBuildMenu then
        if not self:onBoard() then
            self.pilotBuildMenu:Hide()
        end
        self.pilotSourceMenu:Hide()
    end
    self.previous:Hide()
    self.next:Hide()
    self.count:Hide()
    for _, row in ipairs(self.rows) do
        row.control:Hide()
        row.action:Hide()
        row.band:Hide()
        row.heading:Hide()
        row.headingHit:Hide()
        row.groupAction:Hide()
    end
end

-- The build stands on the right of the title of the board, and over the list
-- on the left as before.
function View:placeBuildMenu()
    local menu, board = self.pilotBuildMenu, self:onBoard()
    local width = board and math.min(230, math.max(150, math.floor((self.pane:GetWidth() or 700) * 0.24)))
        or self.narrow and 168
        or 250
    if self.menuPlace == tostring(board) .. width then
        return
    end
    self.menuPlace = tostring(board) .. width
    menu:ClearAllPoints()
    if board then
        menu:SetPoint("TOPRIGHT", 0, -4)
        self.board.lists:ClearAllPoints()
        self.board.lists:SetPoint("TOPRIGHT", -(width + 10), -2)
        self.board.reserved = width + 10
    else
        menu:SetPoint("TOPLEFT", 0, -44)
    end
    menu:SetWidth(width)
end

ui.fullTextTooltip = fullTextTooltip
ui.setChevron = setChevron
ui.sourceLines = sourceLines
ui.styled = styled
