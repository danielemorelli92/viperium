local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local lowerScore = { 0.96, 0.61, 0.49, 1 }
local Comparison = {}
Comparison.__index = Comparison
addon.UpgradeComparisonView = Comparison

local function text(parent, font, color, x, y)
    local region = Theme.label(parent, font, color)
    region:SetPoint("TOPLEFT", x, y)
    region:SetPoint("TOPRIGHT", -x, y)
    region:SetJustifyV("TOP")
    return region
end

local function itemLine(parent, offset)
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("TOPLEFT", 11, -offset)
    row:SetPoint("TOPRIGHT", -11, -offset)
    row:SetHeight(34)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT")
    row.icon:SetSize(28, 28)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = Theme.label(row, "GameFontNormal", colors.text)
    row.name:SetPoint("TOPLEFT", 38, 0)
    row.name:SetPoint("TOPRIGHT", -2, 0)
    row.name:SetWordWrap(false)
    row.detail = Theme.label(row, "GameFontHighlightSmall", colors.muted)
    row.detail:SetPoint("TOPLEFT", 38, -17)
    row.detail:SetPoint("TOPRIGHT", -2, -17)
    row.detail:SetWordWrap(false)
    row:SetScript("OnEnter", function(button)
        if GameTooltip and button.link and GameTooltip.SetHyperlink then
            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(button.link)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    return row
end

local function card(parent, heading, count)
    local frame = CreateFrame("Frame", nil, parent)
    Theme.rectangle(frame, colors.surface):SetAllPoints()
    Theme.outline(frame, colors.divider)
    text(frame, "GameFontHighlightSmall", colors.gold, 11, -9):SetText(heading)
    local rows = {}
    for index = 1, count do
        rows[index] = itemLine(frame, 29 + (index - 1) * 38)
    end
    return { frame = frame, rows = rows }
end

function Comparison.new(platform, parent)
    local pane = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    pane:SetPoint("TOPLEFT", 0, -68)
    pane:SetPoint("BOTTOMRIGHT", -24, 43)
    local content = CreateFrame("Frame", nil, pane)
    content:SetSize(1, 1)
    pane:SetScrollChild(content)
    local self = setmetatable({ platform = platform, pane = pane, content = content }, Comparison)
    self.note = text(content, "GameFontHighlight", colors.muted, 0, 0)
    self.current = card(content, L.upgradeEquipped, 2)
    self.candidate = card(content, L.upgradeCandidate, 1)
    self.summary = Theme.label(content, "GameFontNormalLarge", colors.gold)
    self.summary:SetPoint("TOPRIGHT")
    self.body = Theme.label(content, "GameFontHighlight", colors.text)
    self.body:SetJustifyV("TOP")
    self.body:SetWordWrap(true)
    self.body:SetSpacing(4)
    pane:HookScript("OnSizeChanged", function(_, width)
        self:arrange(width)
    end)
    return self
end

function Comparison:arrange(width)
    if not width or width < 1 then
        return
    end
    self.width = width
    self.content:SetWidth(width)
    local top = self.note:IsShown() and self.note:GetStringHeight() + 10 or 0
    local current, candidate = self.current, self.candidate
    if self.hasCandidate then
        local leftHeight, rightHeight = self.replacements == 2 and 108 or 72, 72
        local split = self.hasCurrent and width >= 480
        local leftWidth = split and math.floor((width - 10) / 2) or width
        if self.hasCurrent then
            current.frame:SetPoint("TOPLEFT", 0, -top)
            current.frame:SetSize(leftWidth, leftHeight)
        end
        local rightTop = self.hasCurrent and not split and top + leftHeight + 8 or top
        candidate.frame:SetPoint("TOPLEFT", split and leftWidth + 10 or 0, -rightTop)
        candidate.frame:SetSize(
            split and width - leftWidth - 10 or width,
            split and leftHeight or rightHeight
        )
        top = (split and top + leftHeight or rightTop + rightHeight) + 10
    end
    if self.summary:IsShown() then
        self.summary:ClearAllPoints()
        self.summary:SetPoint("TOPLEFT", 0, -top)
        self.summary:SetPoint("TOPRIGHT", 0, -top)
        top = top + self.summary:GetStringHeight() + 8
    end
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 0, -top)
    self.body:SetPoint("TOPRIGHT", 0, -top)
    self.content:SetHeight(math.max(1, top + (self.body:IsShown() and self.body:GetStringHeight() or 0) + 8))
end

function Comparison:showItem(control, item, detail, slotStatus)
    local name = item and item.name
    local api = self.platform.api.C_Item
    local icon = item and api and self.platform:read(api.GetItemIconByID, item.id)
    control.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    control.icon:SetShown(not slotStatus)
    control.link = item and item.link
    Theme.setText(control.name, name and Widgets.display(name) or slotStatus or L.upgradeEmptySlot)
    Theme.setText(control.detail, detail or "")
    control:Show()
end

local function stats(result, lines)
    local rows = {}
    for key, change in pairs(result.changes) do
        if math.abs(change.delta) > 0.005 or math.abs(change.points) > 0.005 then
            rows[#rows + 1] = { key = key, change = change }
        end
    end
    table.sort(rows, function(a, b)
        local left, right = math.abs(a.change.points), math.abs(b.change.points)
        if left ~= right then
            return left > right
        end
        return a.key < b.key
    end)
    for _, row in ipairs(rows) do
        local change = row.change
        local factor = result.ratingFactors and result.ratingFactors[row.key]
        if factor then
            lines[#lines + 1] = L.upgradePercentStat:format(
                L.upgradeRatingStats[row.key],
                change.delta * factor,
                change.points
            )
        else
            local format = math.abs(change.points) > 0.005 and L.upgradeStat or L.upgradeRawStat
            lines[#lines + 1] = format:format(L.upgradeStats[row.key], change.delta, change.points)
        end
    end
end

local function equipmentSlot(item, slot)
    return item and item.invType == "INVTYPE_2HWEAPON" and L.upgradeTwoHanded or L.equipmentSlots[slot]
end

function Comparison:effects(result)
    local lines = {}
    local function append(item, equipped)
        local block = {}
        if item.upgradeRank then
            block[#block + 1] = L.upgradeRank:format(item.upgradeRank.current, item.upgradeRank.maximum)
        end
        for _, effect in ipairs(item.effects or {}) do
            block[#block + 1] = L.upgradeEffectKind[effect.kind]:format(Widgets.display(effect.text))
        end
        local keys = {}
        for key in pairs(item.enchantStats or {}) do
            keys[#keys + 1] = key
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            block[#block + 1] = L.upgradeEnchantStat:format(L.upgradeStats[key], item.enchantStats[key])
        end
        if #block > 0 then
            local heading = equipped and L.upgradeEffectEquipped or L.upgradeEffectCandidate
            lines[#lines + 1] = heading:format(Widgets.display(item.name))
            for _, value in ipairs(block) do
                lines[#lines + 1] = value
            end
        end
    end
    append(result.item, false)
    for _, slot in ipairs(result.replace) do
        local old = result.equipped[slot]
        if old then
            append(old, true)
        end
        if result.temporary[slot] then
            lines[#lines + 1] = L.upgradeTemporary:format(L.equipmentSlots[slot])
        end
    end
    local items = self.platform.api.C_Item
    for _, set in ipairs(result.sets) do
        local name = items and self.platform:read(items.GetItemSetInfo, set.id)
        name = addon.Profile.validText(name, 160) and Widgets.display(name) or L.upgradeUnknownSet
        local label = set.complete and L.upgradeSetComplete or L.upgradeSetPartial
        lines[#lines + 1] = label:format(name, set.before, set.after)
    end
    return lines
end

function Comparison:render(result, candidate, issue, recipient, effectLines)
    local lines = {}
    local note = recipient and L.upgradeMember:format(Widgets.display(recipient.member)) or nil
    local summary
    self.hasCurrent, self.hasCandidate = result ~= nil, candidate ~= nil or result ~= nil
    self.replacements = result and (result.offhandCovered and 2 or result.replace and #result.replace) or 1
    self.current.frame:SetShown(self.hasCurrent)
    self.candidate.frame:SetShown(self.hasCandidate)
    self.current.rows[2]:Hide()
    candidate = result and result.item or candidate
    if candidate then
        local detail = candidate.itemLevel and L.pickerItemLevel:format(candidate.itemLevel) or nil
        if result and result.slot then
            local slot = equipmentSlot(candidate, result.slot)
            detail = slot and (detail and slot .. " · " .. detail or slot) or detail
        end
        self:showItem(self.candidate.rows[1], candidate, detail)
    end
    if not result then
        local message = L[issue or "upgradeInstructions"]
        lines[1] = message
        if candidate and candidate.minLevel and candidate.minLevel > 0 then
            lines[2] = L.upgradeRequiredLevel:format(candidate.minLevel)
        end
    elseif result.metric == "capacity" then
        local bag = result.bag
        local slot = result.item.bagKind == "reagent" and L.upgradeReagentBag
            or L.upgradeNormalBag:format(bag.ordinal)
        self:showItem(self.current.rows[1], bag.id and bag or nil, slot)
        summary = L.upgradeBagSummary:format(result.delta, result.baseline, result.value)
        if bag.used then
            lines[#lines + 1] = L.upgradeBagUsed:format(bag.used)
            if bag.used > result.value then
                lines[#lines + 1] = L.upgradeBagOccupied
            end
        end
        if result.partial then
            lines[#lines + 1] = L.upgradeBagIncomplete
        end
    else
        for index, slot in ipairs(result.replace) do
            local item = result.equipped[slot]
            self:showItem(self.current.rows[index], item, equipmentSlot(item, slot))
        end
        if result.offhandCovered then
            self:showItem(
                self.current.rows[2],
                nil,
                L.equipmentSlots.SecondaryHandSlot,
                L.upgradeOffhandCovered
            )
        end
        local key = result.delta > 0 and "upgradePositive"
            or result.delta < 0 and "upgradeNegative"
            or "upgradeEqual"
        summary = L.upgradeSummary:format(L[key], result.delta, result.baseline, result.value)
        lines[#lines + 1] = L.upgradeUsingScale:format(L.upgradeModes[result.scale] or L.upgradeModes.auto)
        if result.outsideArmorPreference then
            lines[#lines + 1] = L.upgradeArmorMismatch
        elseif result.lighterArmor then
            lines[#lines + 1] = L.upgradeLighterArmor
        end
        stats(result, lines)
        for _, stat in ipairs({ "hit", "expertise" }) do
            local cap = result.caps and result.caps[stat]
            if cap then
                lines[#lines + 1] =
                    L.upgradeCapLine:format(L.upgradeCapStats[stat], cap.current, cap.after, cap.cap)
            end
        end
        if result.capUnknown then
            lines[#lines + 1] = L.upgradeCapUnknown
        end
        if result.item.speed then
            local old = result.equipped[result.slot]
            lines[#lines + 1] = L.upgradeSpeed:format(
                result.item.speed,
                old and old.speed and ("%.2f"):format(old.speed) or L.none
            )
        end
        if result.partial then
            lines[#lines + 1] = L.upgradePartial
        end
        if result.observedAt then
            lines[#lines + 1] = L.profileObserved:format(addon.CalendarDate.formatRome(result.observedAt))
        end
        for _, line in ipairs(effectLines or {}) do
            lines[#lines + 1] = line
        end
    end
    self.note:SetShown(note ~= nil)
    self.summary:SetShown(summary ~= nil)
    if result then
        self.summary:SetTextColor(
            unpack(result.delta < 0 and lowerScore or result.delta > 0 and colors.mint or colors.gold)
        )
    end
    self.body:SetShown(#lines > 0)
    Theme.setText(self.note, note or "")
    Theme.setText(self.summary, summary or "")
    Theme.setText(self.body, table.concat(lines, "\n"))
    self:arrange(self.pane:GetWidth() or self.width)
end
