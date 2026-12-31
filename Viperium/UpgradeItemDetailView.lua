local _, addon = ...
-- The panel of one piece, beside the lists of Equipaggiamento or over them: what
-- it gives, how to get it and what changes, as UpgradeItemDetail reads it.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Reading, colors = addon.UpgradeItemDetail, Theme.colors
local worseColor = Theme.hex("#F2A08F")
local Detail = {}
Detail.__index = Detail
addon.UpgradeItemDetailView = Detail

local function text(parent, font, color)
    local label = Theme.label(parent, font, color)
    label:SetJustifyV("TOP")
    label:SetWordWrap(true)
    return label
end

local function hideTooltip(self)
    if GameTooltip and GameTooltip:IsOwned(self.header) then
        GameTooltip:Hide()
    end
end

function Detail.new(platform, parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameLevel(parent:GetFrameLevel() + 10)
    pane:EnableMouse(true)
    Theme.rectangle(pane, colors.content):SetAllPoints()
    local self = setmetatable({ platform = platform, pane = pane, rows = {} }, Detail)
    -- Header band: the item name in its quality color, with the real tooltip.
    local band = CreateFrame("Frame", nil, pane)
    band:SetPoint("TOPLEFT", 1, -1)
    band:SetPoint("TOPRIGHT", -1, -1)
    band:SetHeight(64)
    Theme.line(band, "BOTTOM", colors.divider)
    self.band = band
    self.back = Theme.button(band, L.upgradeDetailBack, 150, 26, function()
        self:backToList()
    end, true)
    Theme.styleButton(self.back, "secondary")
    Theme.buttonFont(self.back, "meta")
    self.back:SetPoint("RIGHT", -8, 0)
    self.header = CreateFrame("Button", nil, band)
    self.header:EnableMouse(true)
    self.header:SetPoint("TOPLEFT", 0, 0)
    self.header:SetPoint("BOTTOMRIGHT", self.back, "BOTTOMLEFT", -6, -7)
    self.iconFrame = CreateFrame("Frame", nil, self.header)
    self.iconFrame:SetSize(42, 42)
    self.iconFrame:SetPoint("LEFT", 10, 0)
    Theme.rectangle(self.iconFrame, colors.frameShadow, "BORDER"):SetAllPoints()
    Theme.outline(self.iconFrame, colors.frame)
    self.icon = self.iconFrame:CreateTexture(nil, "ARTWORK")
    self.icon:SetPoint("TOPLEFT", 1, -1)
    self.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- Name, then slot and item level, then the item it replaces.
    self.name = Theme.text(self.header, "panel", colors.goldTitle)
    self.name:SetPoint("TOPLEFT", 62, -9)
    self.name:SetPoint("RIGHT", 0, 0)
    self.name:SetWordWrap(false)
    self.meta = Theme.text(self.header, "meta", colors.muted)
    self.meta:SetPoint("TOPLEFT", 62, -28)
    self.meta:SetPoint("RIGHT", 0, 0)
    self.meta:SetWordWrap(false)
    self.why = Theme.text(self.header, "meta", colors.secondary)
    self.why:SetPoint("TOPLEFT", 62, -43)
    self.why:SetPoint("RIGHT", 0, 0)
    self.why:SetWordWrap(false)
    self.header:SetScript("OnEnter", function()
        if self:refresh() and self.link and GameTooltip and GameTooltip.SetHyperlink then
            GameTooltip:SetOwner(self.header, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end
    end)
    self.header:SetScript("OnLeave", function()
        hideTooltip(self)
    end)
    Widgets.setItemClick(self.header)
    self.compare = Theme.button(pane, L.upgradeCompare, 120, 34, function()
        self:dispatch()
    end, true)
    Theme.styleButton(self.compare, "primary")
    self.compare:SetPoint("BOTTOMLEFT", 12, 12)
    self.compare:SetPoint("BOTTOMRIGHT", -12, 12)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -76)
    scroll:SetPoint("BOTTOMRIGHT", -30, 56)
    self.scroll = scroll
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(1, 1)
    scroll:SetScrollChild(self.content)
    -- The gain in large type, then one bar for each role of the class.
    self.gain = Theme.text(self.content, "page", colors.mint)
    if self.gain.SetFont then
        self.gain:SetFont(Theme.fonts.body, 25, "")
    end
    self.gainCaption = Theme.text(self.content, "meta", colors.secondary)
    self.status = text(self.content, "GameFontHighlightSmall", colors.muted)
    Theme.font(self.status, "meta")
    self.status:SetText(L.comparisonUpdating)
    self.roleRows, self.statRows = {}, {}
    self.statsTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.statsTitle:SetText(L.upgradeDetailChanges)
    self.howTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.howTitle:SetText(L.upgradeDetailHow)
    scroll:HookScript("OnSizeChanged", function(_, width)
        self:arrange(width)
    end)
    pane:HookScript("OnHide", function()
        self:clear()
        if pane:IsShown() then
            pane:Hide()
        end
    end)
    pane:Hide()
    return self
end

-- Docked in the right column of the list the panel needs no way back.
function Detail:setDocked(docked)
    self.wide = docked
    self.back:SetShown(not docked)
    self.header:ClearAllPoints()
    self.header:SetPoint("TOPLEFT", 0, 0)
    if docked then
        self.header:SetPoint("BOTTOMRIGHT", self.band, "BOTTOMRIGHT", -8, 0)
    else
        self.header:SetPoint("BOTTOMRIGHT", self.back, "BOTTOMLEFT", -6, -7)
    end
end

function Detail:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    local frame = CreateFrame("Frame", nil, self.content)
    row = { frame = frame }
    row.bullet = Theme.rectangle(frame, colors.gold, "ARTWORK")
    row.bullet:SetSize(8, 8)
    row.bullet:SetPoint("TOPLEFT", 0, -5)
    row.heading = Theme.font(text(frame, "GameFontNormal", colors.text), "body")
    row.body = Theme.font(text(frame, "GameFontHighlightSmall", colors.muted), "meta")
    row.action = Theme.button(frame, L.upgradeDetailOpenRoute, 100, 28, function()
        if row.route then
            self:dispatch(row.route)
        end
    end, true)
    Theme.styleButton(row.action, "secondary")
    Theme.buttonFont(row.action, "meta")
    -- How to get a piece found outside the dungeons (ItemSources).
    row.facts = addon.Facts.new(frame)
    local function openPlace()
        if row.places.points and #row.places.points > 1 and row.places.map then
            self:enlarge(row)
        elseif row.how and self.callbacks and self.callbacks.openPlace then
            self.callbacks.openPlace(row.how, row.places.map)
        end
    end
    row.map = Theme.button(frame, L.howToMap, 100, 28, openPlace, true)
    row.places = addon.SourceMapView.new(frame, self.platform, function()
        self:enlarge(row)
    end)
    Theme.styleButton(row.map, "secondary")
    Theme.buttonFont(row.map, "meta")
    row.map:Hide()
    self.rows[index] = row
    return row
end

-- The map of a source in a window of its own.
function Detail:enlarge(row)
    local callbacks = self.callbacks
    if not row.how or not callbacks or not row.places.map then
        return
    end
    self.window = self.window
        or addon.SourceMapView.window(self.platform, function(how, map)
            self.window.openPlace(how, map)
        end)
    -- The panel may be closed by then.
    self.window.openPlace = callbacks.openPlace
    self.window.open(self.name:GetText() or "", row.how, row.places.places, row.places.map)
end

-- A role: its icon, name, a bar and the percentage.
function Detail:roleRow(index)
    local row = self.roleRows[index]
    if row then
        return row
    end
    local frame = CreateFrame("Frame", nil, self.content)
    frame:SetHeight(20)
    row = { frame = frame }
    row.icon = frame:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 0, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.label = Theme.text(frame, "meta", colors.secondary)
    row.label:SetPoint("LEFT", 24, 0)
    row.label:SetWidth(78)
    row.label:SetWordWrap(false)
    row.bar = Theme.progress(frame, 8, colors.success)
    row.bar:SetPoint("LEFT", 106, 0)
    row.value = Theme.text(frame, "meta", colors.mint)
    row.value:SetPoint("RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    self.roleRows[index] = row
    return row
end

-- A stat line: its name on the left, the signed change on the right.
function Detail:statRow(index)
    local row = self.statRows[index]
    if row then
        return row
    end
    local frame = CreateFrame("Frame", nil, self.content)
    frame:SetHeight(20)
    row = { frame = frame }
    Theme.line(frame, "BOTTOM", colors.divider)
    row.label = Theme.text(frame, "body", colors.secondary)
    row.label:SetPoint("LEFT", 0, 0)
    row.value = Theme.text(frame, "body", colors.mint)
    row.value:SetPoint("RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    self.statRows[index] = row
    return row
end

function Detail:arrange(width)
    if type(width) ~= "number" or width < 1 then
        return
    end
    self.content:SetWidth(width)
    local function place(region, parent, x, y, right)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        region:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(right or 0), -y)
        return region:GetStringHeight()
    end
    self.gain:ClearAllPoints()
    self.gain:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, 0)
    self.gainCaption:ClearAllPoints()
    self.gainCaption:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -32)
    self.gainCaption:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    -- "In aggiornamento" takes the caption's place while it shows, so the
    -- marker never moves the rest of the panel.
    self.status:ClearAllPoints()
    self.status:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -32)
    self.status:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    self.status:SetWordWrap(false)
    local top = 38 + math.max(14, self.gainCaption:GetStringHeight() or 0)
    for _, row in ipairs(self.roleRows) do
        if row.frame:IsShown() then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -top)
            row.frame:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, -top)
            local barWidth = math.max(20, width - 24 - 82 - 52)
            row.bar:SetWidth(barWidth)
            Theme.setProgress(row.bar, row.fraction, barWidth)
            top = top + 24
        end
    end
    top = top + 8
    -- How to get it comes before the stats: it is what the panel is opened for.
    if self.howTitle:IsShown() then
        top = top + place(self.howTitle, self.content, 0, top) + 8
    end
    for _, row in ipairs(self.rows) do
        if row.frame:IsShown() then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -top)
            row.frame:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, -top)
            local y = 0
            y = y + place(row.heading, row.frame, 16, y) + 3
            if row.how then
                row.facts:ClearAllPoints()
                row.facts:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 16, -y - 2)
                y = y + 2 + row.facts:arrange(math.max(40, width - 16)) + 8
            else
                y = y + place(row.body, row.frame, 16, y) + 6
            end
            if row.action:IsShown() then
                row.action:ClearAllPoints()
                row.action:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 16, -y)
                row.action:SetWidth(
                    math.min(width - 16, math.ceil(Theme.textWidth(row.action.label, 7)) + 28)
                )
                y = y + 34
            end
            if row.how and row.places.map then
                row.places.frame:ClearAllPoints()
                row.places.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 16, -y)
                y = y + row.places:arrange(math.max(40, width - 16)) + 8
            end
            if row.how and row.map:IsShown() then
                row.map:ClearAllPoints()
                row.map:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 16, -y)
                row.map:SetWidth(math.min(width - 16, math.ceil(Theme.textWidth(row.map.label, 7)) + 28))
                y = y + 34
            end
            row.frame:SetHeight(y)
            top = top + y + 8
        end
    end
    if self.statsTitle:IsShown() then
        top = top + place(self.statsTitle, self.content, 0, top) + 4
        for _, row in ipairs(self.statRows) do
            if row.frame:IsShown() then
                row.frame:ClearAllPoints()
                row.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -top)
                row.frame:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, -top)
                top = top + 22
            end
        end
        top = top + 10
    end
    self.content:SetHeight(math.max(1, top))
end

function Detail:clear()
    hideTooltip(self)
    self.entry, self.saved, self.result, self.callbacks, self.link, self.stale = nil, nil, nil, nil, nil, nil
    self.header.itemLink = nil
    self.shown = nil
    for _, row in ipairs(self.rows) do
        row.route, row.how = nil, nil
        row.action:SetEnabled(false)
        row.frame:Hide()
    end
    self.compare:SetEnabled(false)
end

function Detail:close()
    self:clear()
    self.pane:Hide()
end

function Detail:backToList()
    local callbacks, entry, saved = self.callbacks, self.entry, self.saved
    self:close()
    if callbacks and callbacks.onBack then
        callbacks.onBack(entry, saved)
    end
end

function Detail:refresh()
    if not self.entry then
        return false
    end
    local cb = self.callbacks
    local visible = self.pane:IsShown() and (not self.pane.IsVisible or self.pane:IsVisible())
    if not visible or self.stale or cb.isCurrent(self.entry, self.saved, self.result) ~= true then
        self.stale = true
        hideTooltip(self)
    end
    -- "In aggiornamento" takes the line of the caption (no layout change).
    local current = not self.stale
    self.status:SetShown(not current)
    self.gainCaption:SetShown(current)
    Theme.allow(self.compare, current and self.link ~= nil and cb.onCompare ~= nil, L.why.updating)
    for _, row in ipairs(self.rows) do
        if row.route then
            Theme.allow(
                row.action,
                row.action:IsShown()
                    and current
                    and cb.onRoute ~= nil
                    and cb.canRoute ~= nil
                    and cb.canRoute(row.route, self.entry, self.saved, self.result) == true,
                current and L.why.unknownWay or L.why.updating
            )
        end
    end
    return current
end

function Detail:dispatch(route)
    if not self:refresh() then
        return
    end
    local cb, entry, saved, result = self.callbacks, self.entry, self.saved, self.result
    if route then
        for _, row in ipairs(self.rows) do
            if row.route == route and row.action:IsShown() and row.action:IsEnabled() then
                return cb.onRoute(route, entry, saved, result)
            end
        end
    elseif self.compare:IsEnabled() then
        return cb.onCompare(entry, saved, result)
    end
end

-- What ItemSources says of a way, in place of its line of text.
function Detail:showHow(row, how)
    local places = how and self.callbacks.places and self.callbacks.places(how)
    row.how = how
    row.places:set(places, how and how.rare)
    row.body:SetShown(not how)
    row.facts:setFacts(how and how.facts or {})
    row.map:SetShown(how ~= nil and (how.place ~= nil or row.places.map ~= nil))
    if how then
        Theme.setText(row.map, how.mapCaption or L.howToMap)
    end
end

function Detail:showItem(shown)
    self.icon:SetTexture(shown.icon)
    self.name:SetText(shown.name)
    self.name:SetTextColor(unpack(shown.quality and Theme.qualityColor(shown.quality) or colors.goldTitle))
    Theme.setText(self.meta, shown.meta)
    Theme.setText(self.why, shown.why)
    Theme.setText(self.gain, shown.gain)
    self.gain:SetTextColor(unpack(shown.worse and worseColor or colors.mint))
    Theme.setText(self.gainCaption, shown.meaning)
end

function Detail:showRoles(roles)
    for index, role in ipairs(roles) do
        local row = self:roleRow(index)
        row.icon:SetTexture(role.icon)
        Theme.setText(row.label, role.label)
        row.label:SetTextColor(unpack(role.own and colors.text or colors.muted))
        row.value:SetText(role.value)
        row.value:SetTextColor(unpack(role.worse and worseColor or colors.mint))
        row.fraction = role.fraction
        row.bar.fill:SetColorTexture(unpack(role.worse and colors.danger or colors.success))
        row.frame:SetAlpha(role.own and 1 or 0.8)
        row.frame:Show()
    end
    for index = #roles + 1, #self.roleRows do
        self.roleRows[index].frame:Hide()
    end
end

function Detail:showChanges(changes)
    for index, change in ipairs(changes) do
        local row = self:statRow(index)
        Theme.setText(row.label, change.label)
        row.value:SetText(addon.ComparisonPresentation.amount(change.value))
        row.value:SetTextColor(unpack(change.value < 0 and worseColor or colors.mint))
        row.frame:Show()
    end
    for index = #changes + 1, #self.statRows do
        self.statRows[index].frame:Hide()
    end
    self.statsTitle:SetShown(#changes > 0)
end

function Detail:showSources(sources)
    for index, source in ipairs(sources) do
        local row = self:row(index)
        row.route = source.route
        row.heading:SetText(source.heading)
        row.body:SetText(source.body)
        self:showHow(row, source.how)
        row.action:SetShown(source.button ~= nil)
        Theme.setText(row.action, source.button or "")
        row.bullet:SetColorTexture(unpack(source.faded and Theme.chipStyles.grey[2] or colors.gold))
        row.frame:Show()
    end
    self.howTitle:SetShown(#sources > 0)
end

--- Shows an entry of the lists. The same piece from a list made again is drawn
--- again only when something the panel shows has changed: otherwise the panel
--- just takes the new entry and its routes. Closes the panel, and returns
--- false, when the entry cannot be shown.
function Detail:open(entry, saved, callbacks)
    local result, link, current = Reading.check(entry, saved, callbacks)
    if not result then
        self:close()
        return false
    end
    local shown = Reading.read(self.platform, entry, saved, callbacks)
    local open = self.pane:IsShown()
    local same = open and Reading.same(shown, self.shown)
    -- The same piece keeps its place in the panel, and the pane is not hidden
    -- in between.
    local scroll = open and link and self.link == link and self.scroll:GetVerticalScroll() or 0
    if not same then
        self:clear()
    end
    self.entry, self.saved, self.result, self.callbacks, self.link = entry, saved, result, callbacks, link
    self.header.itemLink = link
    self.stale = not current or nil
    if same then
        for index, source in ipairs(shown.sources) do
            self.rows[index].route = source.route
        end
        self:refresh()
        return true
    end
    self.shown = shown
    self:showItem(shown)
    self:showRoles(shown.roles)
    self:showChanges(shown.changes)
    self:showSources(shown.sources)
    self.pane:Show()
    self:refresh()
    self:arrange(self.scroll:GetWidth())
    self.scroll:SetVerticalScroll(scroll)
    return true
end
