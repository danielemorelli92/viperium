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

local function fact(lines, caption, value, complete)
    if nonempty(value) then
        line(lines, caption .. ": " .. Widgets.display(value))
    end
    if complete ~= true or not nonempty(value) then
        line(lines, caption .. ": " .. L.upgradeDetailUnknown)
    end
end

local function whyText(result)
    local lines = { P.gain(result), L.upgradeReplaces:format(P.replaced(result)) }
    for _, value in ipairs(P.labels(result)) do
        line(lines, value)
    end
    P.reasons(result, lines)
    local breakdown = result.scoreBreakdown
    if
        P.metric(result) == "score"
        and breakdown
        and type(breakdown.item) == "number"
        and type(breakdown.set) == "number"
        and type(breakdown.effect) == "number"
    then
        line(
            lines,
            L.comparisonBreakdown:format(
                P.number(breakdown.item, 2, true),
                P.number(breakdown.set, 2, true),
                (P.number(breakdown.effect, 2, true))
            )
        )
    end
    local keys = {}
    for key, change in pairs(result.changes or {}) do
        if
            L.upgradeStats[key]
            and type(change.delta) == "number"
            and type(change.points) == "number"
            and (change.delta ~= 0 or change.points ~= 0)
        then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local change = result.changes[key]
        local points, sign = P.number(change.points, 2, true)
        local format = sign ~= 0 and L.upgradeStat or L.upgradeRawStat
        line(lines, format:format(L.upgradeStats[key], P.number(change.delta, 2, true), points))
    end
    return table.concat(lines, "\n")
end

local function routeText(route, facts, actionMatches)
    local lines = {}
    local state = L.rewardSourceState[route.state] or L.upgradeDetailUnknown
    line(lines, L.upgradeDetailAvailability .. ": " .. state)
    for _, evidence in ipairs(route.evidence or {}) do
        if type(evidence.data) == "table" and evidence.data.kind then
            for _, value in ipairs(addon.RewardEquipmentView.sourceLines(evidence)) do
                line(lines, value)
            end
        end
    end
    local action = route.action
    if action and actionMatches then
        if action.source and nonempty(action.source.name) then
            line(lines, Widgets.display(action.source.name))
        end
        if action.offer and nonempty(action.offer.member) then
            line(lines, Widgets.display(action.offer.member))
        end
        if action.gearListing and nonempty(action.member) then
            line(lines, Widgets.display(action.member))
        end
    end
    facts = type(facts) == "table" and facts or {}
    fact(lines, L.upgradeDetailRequirements, facts.requirements, facts.requirementsComplete)
    if route.kind == "craft" or route.kind == "artisan" or facts.materials ~= nil then
        fact(lines, L.upgradeDetailMaterials, facts.materials, facts.materialsComplete)
    end
    return table.concat(lines, "\n")
end

function Detail.new(platform, parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameLevel(parent:GetFrameLevel() + 10)
    pane:EnableMouse(true)
    Theme.rectangle(pane, colors.content):SetAllPoints()
    local self = setmetatable({ platform = platform, pane = pane, rows = {} }, Detail)
    self.back = Theme.button(pane, L.upgradeDetailBack, 120, 26, function()
        self:backToList()
    end, true)
    Theme.styleButton(self.back, "secondary")
    self.back:SetPoint("TOPLEFT", 0, 0)
    self.back:SetPoint("TOPRIGHT", 0, 0)
    self.compare = Theme.button(pane, L.upgradeCompare, 120, 26, function()
        self:dispatch()
    end, true)
    Theme.styleButton(self.compare, "primary")
    self.compare:SetPoint("BOTTOMLEFT", 0, 0)
    self.compare:SetPoint("BOTTOMRIGHT", 0, 0)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -34)
    scroll:SetPoint("BOTTOMRIGHT", -24, 34)
    self.scroll = scroll
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(1, 1)
    scroll:SetScrollChild(self.content)
    self.header = CreateFrame("Button", nil, self.content)
    self.header:EnableMouse(true)
    self.icon = self.header:CreateTexture(nil, "ARTWORK")
    self.icon:SetSize(42, 42)
    self.icon:SetPoint("TOPLEFT", 0, 0)
    self.name = Theme.font(text(self.header, "GameFontNormalLarge", colors.text), "panel")
    self.name:SetPoint("TOPLEFT", 50, 0)
    self.name:SetPoint("TOPRIGHT", 0, 0)
    self.quality = Theme.font(text(self.header, "GameFontHighlightSmall", colors.muted), "meta")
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
    self.status = text(self.content, "GameFontHighlightSmall", colors.gold)
    self.whyTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.whyTitle:SetText(L.upgradeDetailWhy:upper())
    self.why = Theme.font(text(self.content, "GameFontHighlight", colors.text), "body")
    self.howTitle = Theme.font(text(self.content, "GameFontNormalLarge", colors.muted), "label")
    self.howTitle:SetText(L.upgradeDetailHow:upper())
    self.noRoutes = Theme.font(text(self.content, "GameFontHighlight", colors.muted), "body")
    self.noRoutes:SetText(L.upgradeDetailNoRoutes)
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

function Detail:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    local frame = Theme.plate(self.content)
    row = { frame = frame }
    Theme.line(frame, "LEFT", colors.gold, 3, "ARTWORK")
    row.heading = Theme.font(text(frame, "GameFontNormal", colors.text), "body")
    row.body = Theme.font(text(frame, "GameFontHighlightSmall", colors.muted), "meta")
    row.action = Theme.button(frame, L.upgradeDetailOpenRoute, 100, 26, function()
        if row.route then
            self:dispatch(row.route)
        end
    end, true)
    Theme.styleButton(row.action, "secondary")
    Theme.buttonFont(row.action, "meta")
    self.rows[index] = row
    return row
end

function Detail:arrange(width)
    if type(width) ~= "number" or width < 1 then
        return
    end
    self.content:SetWidth(width)
    local top
    local function place(region, parent, x, y)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        region:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -x, -y)
        return region:GetStringHeight()
    end
    self.header:SetPoint("TOPLEFT", 0, 0)
    self.header:SetPoint("TOPRIGHT", 0, 0)
    self.quality:ClearAllPoints()
    self.quality:SetPoint("TOPLEFT", 50, -self.name:GetStringHeight() - 3)
    self.quality:SetPoint("TOPRIGHT", 0, -self.name:GetStringHeight() - 3)
    local headerHeight = math.max(42, self.name:GetStringHeight() + 3 + self.quality:GetStringHeight())
    self.header:SetHeight(headerHeight)
    top = headerHeight + 10
    for _, region in ipairs({ self.status, self.whyTitle, self.why, self.howTitle, self.noRoutes }) do
        if region:IsShown() then
            top = top + place(region, self.content, 0, top) + 8
        end
    end
    for _, row in ipairs(self.rows) do
        if row.frame:IsShown() then
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -top)
            row.frame:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, -top)
            local y = 8
            y = y + place(row.heading, row.frame, 8, y) + 5
            y = y + place(row.body, row.frame, 8, y) + 8
            if row.action:IsShown() then
                row.action:ClearAllPoints()
                row.action:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 8, -y)
                row.action:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -8, -y)
                y = y + 34
            end
            row.frame:SetHeight(y)
            top = top + y + 8
        end
    end
    self.content:SetHeight(math.max(1, top))
end

function Detail:clear()
    hideTooltip(self)
    self.entry, self.saved, self.result, self.callbacks, self.link, self.stale = nil, nil, nil, nil, nil, nil
    for _, row in ipairs(self.rows) do
        row.route = nil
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
    local changed = self.status:GetText() ~= status
    Theme.setText(self.status, status)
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
    if changed then
        self:arrange(self.scroll:GetWidth())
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

function Detail:open(entry, saved, callbacks, appearance, routeFacts)
    self:close()
    local result = entry and (entry.comparisonResult or entry.comparison)
    if
        type(result) ~= "table"
        or result.contractVersion ~= 1
        or type(result.item) ~= "table"
        or type(saved) ~= "table"
        or type(callbacks) ~= "table"
        or type(callbacks.isCurrent) ~= "function"
    then
        return false
    end
    local item = result.item
    local link, identity = exact(item)
    local inputID, inputIdentity = addon.Order.item(entry.input)
    if (inputID and inputID ~= item.id) or (inputIdentity and inputIdentity ~= identity) then
        return false
    end
    if callbacks.isCurrent(entry, saved, result) ~= true then
        return false
    end
    self.entry, self.saved, self.result, self.callbacks, self.link = entry, saved, result, callbacks, link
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
    self.name:SetText(nonempty(item.name) and Widgets.display(item.name) or L.pickerUnknownItem)
    self.name:SetTextColor(unpack(colors.text))
    local quality = knownAppearance and appearance.quality
    local qualityText, qualityColor
    if type(quality) == "number" and quality >= 0 and quality <= 8 and quality % 1 == 0 then
        qualityText = _G["ITEM_QUALITY" .. quality .. "_DESC"]
        qualityColor = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    end
    if
        qualityColor
        and type(qualityColor.r) == "number"
        and type(qualityColor.g) == "number"
        and type(qualityColor.b) == "number"
    then
        self.name:SetTextColor(qualityColor.r, qualityColor.g, qualityColor.b, 1)
    end
    self.quality:SetText(
        (qualityText or L.upgradeDetailQualityUnknown)
            .. (baseIcon and (" · " .. L.upgradeDetailBaseIcon) or "")
    )
    self.baseStatus = result.simulation and L.upgradeDetailEstimate
        or (
            result.dataConfidence == "observed"
                and not result.partial
                and not result.deltaPartial
                and L.comparisonDataObserved
            or (result.partial or result.deltaPartial or result.dataConfidence == "partial") and L.comparisonDataPartial
            or L.comparisonDataUnknown
        )
    if not link then
        self.baseStatus = self.baseStatus .. " · " .. L.upgradeDetailVariantUnknown
    end
    self.why:SetText(whyText(result))
    local count, seen = 0, {}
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
                        count = count + 1
                        local row = self:row(count)
                        row.route = route
                        row.heading:SetText(L.upgradePilotSourceKinds[route.kind] or L.upgradeDetailUnknown)
                        row.body:SetText(routeText(route, routeFacts and routeFacts[route], actionMatches))
                        row.action:SetShown(
                            actionMatches and callbacks.onRoute ~= nil and callbacks.canRoute ~= nil
                        )
                        row.frame:Show()
                    end
                end
            end
        end
    end
    self.noRoutes:SetShown(count == 0)
    self.pane:Show()
    self.scroll:SetVerticalScroll(0)
    self:refresh()
    self:arrange(self.scroll:GetWidth())
    return true
end
