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
local function delta(value)
    local formatted = P.number(value, 2, true)
    if formatted:find("%.") then
        formatted = formatted:gsub("0+$", ""):gsub("%.$", "")
    end
    return formatted
end

-- Why it is worth it: the stat deltas on one line and the replaced item.
local function whyText(result)
    local keys = {}
    for key, change in pairs(result.changes or {}) do
        if L.upgradeStats[key] and type(change.delta) == "number" and change.delta ~= 0 then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    local stats = {}
    for _, key in ipairs(keys) do
        local change = result.changes[key]
        local tint = change.delta > 0 and "ff8fd9b2" or "ffffb3a8"
        stats[#stats + 1] = L.upgradeStats[key] .. " |c" .. tint .. delta(change.delta) .. "|r"
    end
    local lines = {}
    if #stats > 0 then
        lines[1] = table.concat(stats, " · ")
    end
    line(lines, L.upgradeDetailInstead:format(P.replaced(result)))
    return table.concat(lines, "\n")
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

local routeCaptions = {
    dungeon = L.upgradeViewDungeon,
    quest = L.upgradeViewQuest,
    artisan = L.craftPersonalWith,
    guild = L.recipeContact,
}

local function chip(parent, style)
    local control = Theme.chip(parent, style, "")
    control:Hide()
    return control
end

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
    band:SetHeight(40)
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
    self.icon = self.header:CreateTexture(nil, "ARTWORK")
    self.icon:SetSize(26, 26)
    self.icon:SetPoint("LEFT", 10, 0)
    self.name = Theme.text(self.header, "panel", colors.goldTitle)
    self.name:SetPoint("LEFT", 44, 0)
    self.name:SetPoint("RIGHT", 0, 0)
    self.name:SetWordWrap(false)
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
    scroll:SetPoint("TOPLEFT", 12, -52)
    scroll:SetPoint("BOTTOMRIGHT", -30, 56)
    self.scroll = scroll
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(1, 1)
    scroll:SetScrollChild(self.content)
    self.chips = {
        quality = chip(self.content, "sky"),
        gain = chip(self.content, "green"),
        level = chip(self.content, "gold"),
        estimate = chip(self.content, "grey"),
    }
    self.gain = self.chips.gain.label
    self.quality = self.chips.quality.label
    self.status = text(self.content, "GameFontHighlightSmall", colors.muted)
    Theme.font(self.status, "meta")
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
    self.rows[index] = row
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
    local x, top = 0, 0
    for _, key in ipairs({ "quality", "gain", "level", "estimate" }) do
        local control = self.chips[key]
        if control:IsShown() then
            local chipWidth = control:GetWidth() or 40
            if x > 0 and x + chipWidth > width then
                x, top = 0, top + 26
            end
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", self.content, "TOPLEFT", x, -top)
            x = x + chipWidth + 6
        end
    end
    top = top + (x > 0 and 30 or 0)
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
            local y = 0
            y = y + place(row.heading, row.frame, 16, y) + 3
            y = y + place(row.body, row.frame, 16, y) + 6
            if row.action:IsShown() then
                row.action:ClearAllPoints()
                row.action:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 16, -y)
                row.action:SetWidth(
                    math.min(width - 16, math.ceil(Theme.textWidth(row.action.label, 7)) + 28)
                )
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
    local changed = self.status:GetText() ~= status or self.status:IsShown() == current
    Theme.setText(self.status, status)
    -- The data confidence is a chip; the line only says the panel is updating.
    self.status:SetShown(not current)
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
    local chips = self.chips
    Theme.setChip(
        chips.quality,
        quality == 2 and "green" or quality == 3 and "sky" or quality and quality >= 4 and "gold" or "grey",
        qualityText or L.upgradeDetailQualityUnknown
    )
    chips.quality:SetShown(qualityText ~= nil)
    local percent = P.percent(result)
    local gainText = percent or P.gain(result)
    Theme.setChip(chips.gain, (result.deltaRaw or 0) < 0 and "red" or "green", gainText)
    chips.gain:Show()
    local level = item.minLevel
    chips.level:SetShown(type(level) == "number" and level > 1)
    if chips.level:IsShown() then
        Theme.setChip(chips.level, "gold", L.upgradeDetailLevel:format(level))
    end
    local estimate = result.simulation or P.isPartial(result)
    chips.estimate:SetShown(estimate and true or false)
    if estimate then
        Theme.setChip(chips.estimate, "grey", L.upgradeDetailEstimateChip)
    end
    self.icon:SetShown(true)
    self.baseIcon = baseIcon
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
    local why = whyText(result)
    local roles = callbacks.rolePercents and callbacks.rolePercents(entry, result)
    if type(roles) == "table" and #roles > 1 then
        local parts = {}
        for _, role in ipairs(roles) do
            local value = P.percent(role.percent)
            if value then
                local tint = role.percent < 0 and "ffffb3a8" or "ff8fd9b2"
                parts[#parts + 1] = Widgets.display(role.label) .. " |c" .. tint .. value .. "|r"
            end
        end
        if #parts > 1 then
            why = why .. "\n" .. table.concat(parts, " · ")
        end
    end
    self.why:SetText(why)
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
                        local heading, body =
                            routeText(route, routeFacts and routeFacts[route], actionMatches)
                        row.heading:SetText(heading)
                        row.body:SetText(body)
                        local actionable = actionMatches
                            and callbacks.onRoute ~= nil
                            and callbacks.canRoute ~= nil
                        row.action:SetShown(actionable)
                        Theme.setText(row.action, routeCaptions[route.kind] or L.upgradeDetailOpenRoute)
                        row.bullet:SetColorTexture(
                            unpack(actionable and colors.gold or Theme.chipStyles.grey[2])
                        )
                        row.frame:Show()
                    end
                end
            end
        end
    end
    -- A copy already in the bags or the bank is a source without an action.
    local copies = {}
    for _, route in ipairs(not result.simulation and entry.pilotSources or {}) do
        if route.kind == "bags" or route.kind == "bank" then
            copies[#copies + 1] = route
        end
    end
    if #copies == 0 and not result.simulation and (entry.kind == "bags" or entry.kind == "bank") then
        copies[1] = { kind = entry.kind, data = { observedAt = entry.observedAt } }
    end
    -- Catalogue routes of an estimate row (a dungeon boss, a quest) without
    -- a matching activity route: where to look, without an action.
    for _, route in ipairs(not result.simulation and entry.pilotSources or {}) do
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
            row.body:SetText(nonempty(data.name) and Widgets.display(data.name) or "")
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
            row.body:SetText(at and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(at)) or "")
            row.action:Hide()
            row.bullet:SetColorTexture(unpack(colors.gold))
            row.frame:Show()
        end
    end
    self.noRoutes:SetShown(count == 0)
    self.pane:Show()
    self.scroll:SetVerticalScroll(0)
    self:refresh()
    self:arrange(self.scroll:GetWidth())
    return true
end
