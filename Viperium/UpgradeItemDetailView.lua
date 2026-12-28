local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local P, colors = addon.ComparisonPresentation, Theme.colors
local Detail = {}
Detail.__index = Detail
addon.UpgradeItemDetailView = Detail

local function text(parent, font, color)
    local label = Theme.label(parent, font, color)
    label:SetJustifyV("TOP")
    label:SetWordWrap(true)
    return label
end

local function nonempty(value)
    return type(value) == "string" and value ~= ""
end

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

local function matches(a, b)
    if not a or not b or a.slot ~= b.slot or a.comparisonMetric ~= b.comparisonMetric then
        return false
    end
    local _, ai = exact(a.item)
    local _, bi = exact(b.item)
    return ai ~= nil and ai == bi and a.item.id == b.item.id
end

local function hideTooltip(self)
    if GameTooltip and GameTooltip:IsOwned(self.header) then
        GameTooltip:Hide()
    end
end

local function line(lines, value)
    if nonempty(value) then
        lines[#lines + 1] = value
    end
end

-- A stat delta without trailing zeros: +7, +0.5.
function Detail.delta(value)
    local formatted = P.number(value, 2, true)
    if formatted:find("%.") then
        formatted = formatted:gsub("0+$", ""):gsub("%.$", "")
    end
    return formatted
end

-- What changes: the stat deltas, largest first.
function Detail.statChanges(result)
    local rows = {}
    for key, change in pairs(result.changes or {}) do
        if L.upgradeStats[key] and type(change.delta) == "number" and change.delta ~= 0 then
            rows[#rows + 1] = { label = L.upgradeStats[key], value = change.delta }
        end
    end
    table.sort(rows, function(a, b)
        if math.abs(a.value) ~= math.abs(b.value) then
            return math.abs(a.value) > math.abs(b.value)
        end
        return a.label < b.label
    end)
    return rows
end

-- A source: its kind and name, and one meta line with its state and the
-- facts that are known.
local function routeText(route, facts, actionMatches)
    local kind = L.upgradePilotSourceKinds[route.kind] or L.upgradeDetailUnknown
    local action = route.action
    local name
    if action and actionMatches then
        name = action.source and nonempty(action.source.name) and action.source.name
            or action.offer and nonempty(action.offer.member) and action.offer.member
            or action.gearListing and nonempty(action.member) and action.member
            or nil
    end
    local heading = name and (kind .. " · " .. Widgets.display(name)) or kind
    local parts = { L.rewardSourceState[route.state] or L.upgradeDetailUnknown }
    for _, evidence in ipairs(route.evidence or {}) do
        if type(evidence.data) == "table" and evidence.data.kind then
            for _, value in ipairs(addon.RewardEquipmentView.sourceLines(evidence)) do
                line(parts, value)
            end
        end
    end
    facts = type(facts) == "table" and facts or {}
    if nonempty(facts.requirements) then
        line(parts, L.upgradeDetailRequirements .. ": " .. Widgets.display(facts.requirements))
    end
    if nonempty(facts.materials) then
        line(parts, L.upgradeDetailMaterials .. ": " .. Widgets.display(facts.materials))
    end
    return heading, table.concat(parts, " · ")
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

local function describe(callbacks, id, route)
    local source = callbacks.describe and worldSource(route)
    return source and callbacks.describe(id, source) or nil
end

-- What ItemSources says of a route, in place of its line of text.
local function showHow(row, how, callbacks)
    row.how = how
    local places = how and callbacks and callbacks.places and callbacks.places(how)
    row.places:set(places, how and how.rare)
    row.body:SetShown(not how)
    row.facts:setFacts(how and how.facts or {})
    row.map:SetShown(how ~= nil and (how.place ~= nil or row.places.map ~= nil))
    if how then
        Theme.setText(row.map, how.mapCaption or L.howToMap)
    end
end

local function howSignature(how)
    local parts = {}
    for _, fact in ipairs(how and how.facts or {}) do
        parts[#parts + 1] = type(fact) == "table"
                and table.concat(
                    { fact.title or fact[1], fact[2] or "", fact.detail or "", fact.tone or "" },
                    "="
                )
            or fact
    end
    return table.concat(parts, ";")
end

-- The routes of the source groups that match the result, in the order the
-- panel lists them, with the keys seen.
local function sourceRoutes(saved, result, link)
    local list, seen = {}, {}
    if link and not result.simulation then
        for _, group in ipairs(saved.sourceGroups or {}) do
            if matches(group.comparison, result) then
                for _, route in ipairs(group.routes or {}) do
                    local actionResult = route.action
                        and (route.action.comparisonResult or route.action.comparison)
                    local actionMatches = actionResult ~= nil and matches(actionResult, result)
                    if
                        type(route.key) == "string"
                        and not seen[route.key]
                        and (actionMatches or #(route.evidence or {}) > 0)
                    then
                        seen[route.key] = true
                        list[#list + 1] = { route = route, actionMatches = actionMatches }
                    end
                end
            end
        end
    end
    return list, seen
end

local routeCaptions = {
    dungeon = L.upgradeViewDungeon,
    quest = L.upgradeViewQuest,
    artisan = L.craftPersonalWith,
    guild = L.recipeContact,
}

function Detail.new(platform, parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameLevel(parent:GetFrameLevel() + 10)
    pane:EnableMouse(true)
    Theme.rectangle(pane, colors.content):SetAllPoints()
    Theme.rectangle(pane, colors.surface):SetAllPoints()
    Theme.outline(pane, colors.panelEdge)
    local self = setmetatable({ platform = platform, pane = pane, rows = {} }, Detail)
    -- Header band: the item name in its quality color, with the real tooltip.
    local band = CreateFrame("Frame", nil, pane)
    band:SetPoint("TOPLEFT", 1, -1)
    band:SetPoint("TOPRIGHT", -1, -1)
    band:SetHeight(64)
    Theme.rectangle(band, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(band, "BOTTOM", colors.frame, 1, "ARTWORK")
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
    self.iconEdges = Theme.outline(self.iconFrame, colors.frame)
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
        self.gain:SetFont(Theme.fonts.serif, 28, "")
    end
    self.gainCaption = Theme.text(self.content, "meta", colors.secondary)
    self.status = text(self.content, "GameFontHighlightSmall", colors.muted)
    Theme.font(self.status, "meta")
    self.roleRows, self.statRows = {}, {}
    self.statsTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.statsTitle:SetText(L.upgradeDetailChanges:upper())
    self.howTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.howTitle:SetText(L.upgradeDetailHow:upper())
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
        if row.how and self.callbacks and self.callbacks.openPlace then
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
    self.gainCaption:SetWordWrap(false)
    -- "In aggiornamento" takes the caption's line while it shows, so the
    -- marker never moves the rest of the panel.
    self.status:ClearAllPoints()
    self.status:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -32)
    self.status:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    self.status:SetWordWrap(false)
    local top = 52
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
    self.shownSignature = nil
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
    local current = not self.stale
    local status = current and self.baseStatus or L.comparisonUpdating
    Theme.setText(self.status, status)
    -- The data confidence is a chip; the line only says the panel is updating,
    -- in place of the caption (no layout change).
    self.status:SetShown(not current)
    self.gainCaption:SetShown(current)
    self.compare:SetEnabled(current and self.link ~= nil and cb.onCompare ~= nil)
    for _, row in ipairs(self.rows) do
        if row.route then
            row.action:SetEnabled(
                row.action:IsShown()
                    and current
                    and cb.onRoute ~= nil
                    and cb.canRoute ~= nil
                    and cb.canRoute(row.route, self.entry, self.saved, self.result) == true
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

-- Whether the panel may show `entry`: current (actions enabled), or, when
-- the caller allows it with canShow, as updating (actions disabled).
local function showable(entry, saved, callbacks)
    local result = entry and (entry.comparisonResult or entry.comparison)
    if
        type(result) ~= "table"
        or result.contractVersion ~= 1
        or type(result.item) ~= "table"
        or type(saved) ~= "table"
        or type(callbacks) ~= "table"
        or type(callbacks.isCurrent) ~= "function"
    then
        return nil
    end
    local item = result.item
    local link, identity = exact(item)
    local inputID, inputIdentity = addon.Order.item(entry.input)
    if (inputID and inputID ~= item.id) or (inputIdentity and inputIdentity ~= identity) then
        return nil
    end
    local live = callbacks.isCurrent(entry, saved, result) == true
    if not live and not (callbacks.canShow and callbacks.canShow(entry, saved, result) == true) then
        return nil
    end
    return result, link, live
end

-- What the panel shows for `entry`, as one string: the panel is drawn again
-- only when this changes.
function Detail:signature(entry, saved, callbacks)
    local result = entry.comparisonResult or entry.comparison
    local item = result.item
    local link = exact(item)
    local icon
    local api = self.platform and self.platform.api and self.platform.api.C_Item
    if link and api and type(api.GetItemIconByID) == "function" then
        icon = self.platform:read(api.GetItemIconByID, item.id)
    end
    local parts = {
        tostring(item.id),
        tostring(link),
        tostring(item.name),
        tostring(icon),
        tostring(addon.Profile.id(item.id) and Theme.itemQuality(item.id)),
        tostring(result.slot),
        tostring(P.percent(result) or P.gain(result)),
        P.gainMeaning(result),
        tostring((result.deltaRaw or 0) < 0),
        tostring(result.simulation and true or P.isPartial(result)),
        tostring(P.itemLevel(result)),
        tostring(result.dataConfidence),
        tostring(result.partial),
        tostring(result.deltaPartial),
        tostring(P.replaced(result)),
        tostring(entry.kind),
        tostring(entry.observedAt),
    }
    local roles = callbacks.rolePercents and callbacks.rolePercents(entry, result)
    for _, role in ipairs(type(roles) == "table" and roles or {}) do
        parts[#parts + 1] = tostring(role.label)
            .. "="
            .. tostring(P.percent(role.percent))
            .. tostring(role.mode)
    end
    for _, change in ipairs(Detail.statChanges(result)) do
        parts[#parts + 1] = tostring(change.label) .. "=" .. Detail.delta(change.value)
    end
    for _, listed in ipairs((sourceRoutes(saved, result, link))) do
        local heading, body = routeText(listed.route, nil, listed.actionMatches)
        parts[#parts + 1] = listed.route.key
            .. ":"
            .. heading
            .. ":"
            .. body
            .. ":"
            .. tostring(listed.actionMatches)
            .. howSignature(describe(callbacks, item.id, listed.route))
    end
    for _, route in ipairs(entry.pilotSources or {}) do
        local data = type(route.data) == "table" and route.data or {}
        parts[#parts + 1] = tostring(route.kind)
            .. ":"
            .. tostring(route.key)
            .. ":"
            .. tostring(data.name)
            .. ":"
            .. tostring(data.dungeon)
            .. ":"
            .. tostring(data.observedAt)
            .. howSignature(describe(callbacks, item.id, route))
    end
    return table.concat(parts, "\031")
end

-- The same item again, from a list made again: when what the panel shows
-- has not changed, it only takes the new entry (and its routes) without
-- being drawn again. Returns false when the caller has to open it again.
function Detail:rebind(entry, saved, callbacks)
    if not self.entry or not self.pane:IsShown() then
        return false
    end
    local result, link, live = showable(entry, saved, callbacks)
    if
        not result
        or link ~= self.link
        or result.slot ~= self.result.slot
        or result.item.id ~= self.result.item.id
        or self:signature(entry, saved, callbacks) ~= self.shownSignature
    then
        return false
    end
    self.entry, self.saved, self.result, self.callbacks = entry, saved, result, callbacks
    for index, listed in ipairs((sourceRoutes(saved, result, link))) do
        self.rows[index].route = listed.route
    end
    self.stale = not live or nil
    self:refresh()
    return true
end

function Detail:open(entry, saved, callbacks, appearance, routeFacts)
    local result, link, live = showable(entry, saved, callbacks)
    if not result then
        self:close()
        return false
    end
    -- The same item opened again keeps its place in the panel; the pane is
    -- not hidden in between.
    local scroll = self.pane:IsShown()
        and self.link ~= nil
        and self.link == link
        and self.scroll:GetVerticalScroll()
    self:clear()
    local item = result.item
    self.entry, self.saved, self.result, self.callbacks, self.link = entry, saved, result, callbacks, link
    self.stale = not live or nil
    local knownAppearance = link and type(appearance) == "table" and appearance.link == link
    local icon = knownAppearance and appearance.icon
    if type(icon) ~= "number" and type(icon) ~= "string" then
        icon = nil
    end
    local baseIcon
    if not icon and link and self.platform and self.platform.api and self.platform.api.C_Item then
        local method = self.platform.api.C_Item.GetItemIconByID
        if type(method) == "function" then
            icon = self.platform:read(method, item.id)
            baseIcon = icon ~= nil
        end
    end
    self.icon:SetTexture(icon or 134400)
    self.name:SetText(
        nonempty(item.name) and Widgets.display(addon.GameNames.item(item.name)) or L.pickerUnknownItem
    )
    self.name:SetTextColor(unpack(colors.goldTitle))
    local quality = knownAppearance and appearance.quality
    if type(quality) ~= "number" and addon.Profile.id(item.id) then
        quality = Theme.itemQuality(item.id)
    end
    local qualityText
    if type(quality) == "number" and quality >= 0 and quality <= 8 and quality % 1 == 0 then
        qualityText = _G["ITEM_QUALITY" .. quality .. "_DESC"]
        self.name:SetTextColor(unpack(Theme.qualityColor(quality)))
    end
    local percent = P.percent(result)
    Theme.setText(self.gain, percent or P.gain(result))
    self.gain:SetTextColor(unpack((result.deltaRaw or 0) < 0 and Theme.hex("#F2A08F") or colors.mint))
    Theme.setText(self.gainCaption, P.gainMeaning(result))
    local parts = { L.equipmentSlots[result.slot] }
    local level = P.itemLevel(result)
    if level then
        parts[#parts + 1] = level
    end
    if qualityText then
        parts[#parts + 1] = qualityText
    end
    Theme.setText(self.meta, table.concat(parts, " · "))
    self.icon:SetShown(true)
    self.baseIcon = baseIcon
    self.baseStatus = not result.simulation
            and result.dataConfidence == "observed"
            and not result.partial
            and not result.deltaPartial
            and L.comparisonDataObserved
        or ""
    Theme.setText(self.why, L.upgradeDetailInstead:format(P.replaced(result)))
    -- One bar per role; the role closest to this result is the player's.
    local roles = callbacks.rolePercents and callbacks.rolePercents(entry, result)
    local shownRoles, largest, mine = 0, 0.1, nil
    if type(roles) == "table" and #roles > 1 then
        for index, role in ipairs(roles) do
            largest = math.max(largest, math.abs(role.percent or 0))
            local distance = math.abs((role.percent or 0) - (result.gainPercent or 0))
            if not mine or distance < mine[2] then
                mine = { index, distance }
            end
        end
        for index, role in ipairs(roles) do
            local value = P.percent(role.percent)
            if value then
                shownRoles = shownRoles + 1
                local row = self:roleRow(shownRoles)
                local own = mine and mine[1] == index
                row.icon:SetTexture(addon.Art.roleIcon(role.mode, role.classID))
                Theme.setText(row.label, Widgets.display(role.label))
                row.label:SetTextColor(unpack(own and colors.text or colors.muted))
                local negative = role.percent < 0
                row.value:SetText(value)
                row.value:SetTextColor(unpack(negative and Theme.hex("#F2A08F") or colors.mint))
                row.fraction = math.abs(role.percent) / largest
                row.bar.fill:SetColorTexture(unpack(negative and colors.danger or colors.success))
                row.frame:SetAlpha(own and 1 or 0.8)
                row.frame:Show()
            end
        end
    end
    for index = shownRoles + 1, #self.roleRows do
        self.roleRows[index].frame:Hide()
    end
    local changes = Detail.statChanges(result)
    for index, change in ipairs(changes) do
        local row = self:statRow(index)
        Theme.setText(row.label, change.label)
        row.value:SetText(Detail.delta(change.value))
        row.value:SetTextColor(unpack(change.value < 0 and Theme.hex("#F2A08F") or colors.mint))
        row.frame:Show()
    end
    for index = #changes + 1, #self.statRows do
        self.statRows[index].frame:Hide()
    end
    self.statsTitle:SetShown(#changes > 0)
    local routes, seen = sourceRoutes(saved, result, link)
    local count = 0
    for _, listed in ipairs(routes) do
        local route, actionMatches = listed.route, listed.actionMatches
        count = count + 1
        local row = self:row(count)
        row.route = route
        local heading, body = routeText(route, routeFacts and routeFacts[route], actionMatches)
        row.heading:SetText(heading)
        row.body:SetText(body)
        showHow(row, describe(callbacks, item.id, route), callbacks)
        local actionable = actionMatches and callbacks.onRoute ~= nil and callbacks.canRoute ~= nil
        row.action:SetShown(actionable)
        Theme.setText(row.action, routeCaptions[route.kind] or L.upgradeDetailOpenRoute)
        row.bullet:SetColorTexture(unpack(actionable and colors.gold or Theme.chipStyles.grey[2]))
        row.frame:Show()
    end
    -- A copy already in the bags or the bank is a source without an action.
    local copies = {}
    for _, route in ipairs(entry.pilotSources or {}) do
        if route.kind == "bags" or route.kind == "bank" then
            copies[#copies + 1] = route
        end
    end
    if #copies == 0 and (entry.kind == "bags" or entry.kind == "bank") then
        copies[1] = { kind = entry.kind, data = { observedAt = entry.observedAt } }
    end
    -- Catalogue routes of an estimate row (a dungeon boss, a quest) without
    -- a matching activity route: where to look, without an action.
    for _, route in ipairs(entry.pilotSources or {}) do
        local data = type(route.data) == "table" and route.data or nil
        if
            data
            and route.kind ~= "bags"
            and route.kind ~= "bank"
            and type(route.key) == "string"
            and not seen[route.key]
        then
            seen[route.key] = true
            count = count + 1
            local row = self:row(count)
            row.route = nil
            local instance = data.dungeon and addon.DungeonData.instances[data.dungeon]
            local place = instance and instance.names[1]
            row.heading:SetText(
                place and Widgets.display(place)
                    or L.upgradePilotSourceKinds[route.kind]
                    or L.upgradeDetailUnknown
            )
            row.body:SetText(nonempty(data.name) and Widgets.display(addon.GameNames.source(data)) or "")
            showHow(row, describe(callbacks, item.id, route), callbacks)
            row.action:Hide()
            row.bullet:SetColorTexture(unpack(colors.gold))
            row.frame:Show()
        end
    end
    for _, route in ipairs(copies) do
        if not seen[route.kind] then
            seen[route.kind] = true
            count = count + 1
            local row = self:row(count)
            row.route = nil
            local at = route.kind == "bank" and type(route.data) == "table" and route.data.observedAt
            row.heading:SetText(L.upgradePilotSourceKinds[route.kind])
            showHow(row, nil)
            row.body:SetText(at and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(at)) or "")
            row.action:Hide()
            row.bullet:SetColorTexture(unpack(colors.gold))
            row.frame:Show()
        end
    end
    -- An activity row without a route: at least the dungeon or the quest.
    if count == 0 and type(entry.source) == "table" and nonempty(entry.source.name) then
        count = 1
        local row = self:row(count)
        showHow(row, nil)
        row.heading:SetText(L.upgradePilotSourceKinds[entry.source.kind] or L.upgradeDetailUnknown)
        row.body:SetText(Widgets.display(entry.source.name))
        row.action:Hide()
        row.bullet:SetColorTexture(unpack(colors.gold))
        row.frame:Show()
    end
    self.howTitle:SetShown(count > 0)
    self.pane:Show()
    self:refresh()
    self:arrange(self.scroll:GetWidth())
    self.scroll:SetVerticalScroll(scroll or 0)
    self.shownSignature = self:signature(entry, saved, callbacks)
    return true
end
