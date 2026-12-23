local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local P = addon.ComparisonPresentation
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
    row.name = Theme.font(Theme.label(row, "GameFontNormal", colors.text), "body")
    row.name:SetPoint("TOPLEFT", 38, 0)
    row.name:SetPoint("TOPRIGHT", -2, 0)
    row.name:SetWordWrap(false)
    row.detail = Theme.font(Theme.label(row, "GameFontHighlightSmall", colors.muted), "meta")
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
    Theme.outline(frame, colors.panelEdge)
    Theme.font(text(frame, "GameFontHighlightSmall", colors.muted, 11, -9), "label"):SetText(heading:upper())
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
    self.summary = Theme.font(Theme.label(content, "GameFontNormalLarge", colors.gold), "page")
    self.summary:SetPoint("TOPRIGHT")
    self.versus = Theme.font(Theme.label(content, "GameFontNormalLarge", colors.muted), "page")
    self.versus:SetText(L.comparisonVersus)
    self.caption = Theme.text(content, "meta", colors.muted)
    self.statsTitle = Theme.text(content, "label", colors.muted)
    self.statsTitle:SetText(L.comparisonStatsTitle:upper())
    self.statsHeader = self:statLine(true)
    self.statLines = {}
    self.verdictTitle = Theme.text(content, "label", colors.muted)
    self.verdictTitle:SetText(L.comparisonVerdict:upper())
    self.verdict = Theme.text(content, "body", colors.text)
    self.verdict:SetWordWrap(true)
    self.verdict:SetJustifyV("TOP")
    self.roleLines = {}
    self.howButton = Theme.button(content, L.comparisonShowHow, 200, 24, function()
        self.howOpen = not self.howOpen
        self:refreshHow()
    end)
    self.body = Theme.font(Theme.label(content, "GameFontHighlight", colors.text), "body")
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
        local gap = 32
        local leftWidth = split and math.floor((width - gap) / 2) or width
        if self.hasCurrent then
            current.frame:SetPoint("TOPLEFT", 0, -top)
            current.frame:SetSize(leftWidth, leftHeight)
        end
        local rightTop = self.hasCurrent and not split and top + leftHeight + 8 or top
        candidate.frame:SetPoint("TOPLEFT", split and leftWidth + gap or 0, -rightTop)
        candidate.frame:SetSize(
            split and width - leftWidth - gap or width,
            split and leftHeight or rightHeight
        )
        top = (split and top + leftHeight or rightTop + rightHeight) + 10
        self.versus:SetShown(self.hasCurrent and split)
        if self.versus:IsShown() then
            self.versus:ClearAllPoints()
            self.versus:SetPoint(
                "CENTER",
                self.content,
                "TOPLEFT",
                leftWidth + gap / 2,
                -(top - 10 - leftHeight / 2)
            )
        end
    else
        self.versus:Hide()
    end
    if self.summary:IsShown() then
        self.summary:ClearAllPoints()
        self.summary:SetPoint("TOPLEFT", 0, -top)
        self.summary:SetPoint("TOPRIGHT", 0, -top)
        top = top + self.summary:GetStringHeight() + 2
    end
    if self.caption:IsShown() then
        self.caption:ClearAllPoints()
        self.caption:SetPoint("TOPLEFT", 0, -top)
        self.caption:SetPoint("TOPRIGHT", 0, -top)
        top = top + self.caption:GetStringHeight() + 12
    end
    local count = self.statCount or 0
    local roles = self.roleCount or 0
    local side = roles > 0 and width >= 600
    local tableWidth = side and width - 236 or width
    self.statsTitle:SetShown(count > 0)
    self.statsHeader.frame:SetShown(count > 0)
    local sectionTop = top
    if count > 0 then
        self.statsTitle:ClearAllPoints()
        self.statsTitle:SetPoint("TOPLEFT", 0, -top)
        top = top + 18
        for index = 0, count do
            local row = index == 0 and self.statsHeader or self.statLines[index]
            row.frame:ClearAllPoints()
            row.frame:SetPoint("TOPLEFT", 0, -top)
            row.frame:SetWidth(tableWidth)
            row.points:SetWidth(math.min(110, tableWidth / 4))
            row.delta:SetWidth(math.min(110, tableWidth / 4))
            top = top + 22
        end
        top = top + 10
    end
    -- The verdict: one line per role of the class, beside the table on a
    -- wide pane and under it on a narrow one.
    self.verdictTitle:SetShown(roles > 0)
    self.verdict:SetShown(roles > 0)
    if roles > 0 then
        local left = side and tableWidth + 16 or 0
        local verdictWidth = side and width - left or width
        local y = side and sectionTop or top
        self.verdictTitle:ClearAllPoints()
        self.verdictTitle:SetPoint("TOPLEFT", left, -y)
        y = y + 18
        self.verdict:ClearAllPoints()
        self.verdict:SetPoint("TOPLEFT", left, -y)
        self.verdict:SetWidth(verdictWidth)
        y = y + self.verdict:GetStringHeight() + 8
        for index = 1, roles do
            local line = self.roleLines[index]
            line.frame:ClearAllPoints()
            line.frame:SetPoint("TOPLEFT", left, -y)
            line.frame:SetWidth(verdictWidth)
            y = y + 40
        end
        top = math.max(top, y + 8)
    end
    if self.howButton:IsShown() then
        self.howButton:ClearAllPoints()
        self.howButton:SetPoint("TOPLEFT", 0, -top)
        top = top + 32
    end
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 0, -top)
    self.body:SetPoint("TOPRIGHT", 0, -top)
    self.content:SetHeight(math.max(1, top + (self.body:IsShown() and self.body:GetStringHeight() or 0) + 8))
end

-- One row of the stat table; the header row uses muted captions.
function Comparison:statLine(header)
    local frame = CreateFrame("Frame", nil, self.content)
    frame:SetHeight(22)
    Theme.line(frame, "BOTTOM", header and colors.panelEdge or colors.divider)
    local style, tone = header and "label" or "body", header and colors.muted or colors.secondary
    local row = { frame = frame }
    row.label = Theme.text(frame, style, tone)
    row.label:SetPoint("LEFT", 4, 0)
    row.points = Theme.text(frame, style, tone)
    row.points:SetPoint("RIGHT", -4, 0)
    row.points:SetJustifyH("RIGHT")
    row.delta = Theme.text(frame, style, header and tone or colors.mint)
    row.delta:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
    row.delta:SetJustifyH("RIGHT")
    if header then
        row.label:SetText(L.comparisonStatColumn:upper())
        row.delta:SetText(L.comparisonDeltaColumn:upper())
        row.points:SetText(L.comparisonPointsColumn:upper())
    end
    return row
end

-- A role line of the verdict: icon, role, better or worse, percent.
function Comparison:roleLine(index)
    local line = self.roleLines[index]
    if line then
        return line
    end
    local frame = CreateFrame("Frame", nil, self.content)
    frame:SetHeight(36)
    Theme.rectangle(frame, colors.surface):SetAllPoints()
    Theme.outline(frame, colors.panelEdge)
    line = { frame = frame }
    line.icon = frame:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(22, 22)
    line.icon:SetPoint("LEFT", 8, 0)
    line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    line.label = Theme.text(frame, "body", colors.text)
    line.label:SetPoint("TOPLEFT", 38, -4)
    line.label:SetWordWrap(false)
    line.state = Theme.text(frame, "meta", colors.muted)
    line.state:SetPoint("TOPLEFT", 38, -19)
    line.value = Theme.text(frame, "body", colors.mint)
    line.value:SetPoint("RIGHT", -10, 0)
    line.value:SetJustifyH("RIGHT")
    self.roleLines[index] = line
    return line
end

-- Fills the verdict from the gain of the same item for each role.
function Comparison:fillRoles(roles)
    local shown, better, worse = 0, {}, {}
    for _, role in ipairs(type(roles) == "table" and #roles > 1 and roles or {}) do
        local value = P.percent(role.percent)
        if value then
            shown = shown + 1
            local line = self:roleLine(shown)
            local negative = role.percent < 0
            line.icon:SetTexture(addon.Art.roleIcon(role.mode, role.classID))
            Theme.setText(line.label, Widgets.display(role.label))
            Theme.setText(line.state, negative and L.comparisonWorse or L.comparisonBetter)
            line.value:SetText(value)
            line.value:SetTextColor(unpack(negative and lowerScore or colors.mint))
            line.frame:Show()
            local list = negative and worse or better
            list[#list + 1] = Widgets.display(role.label)
        end
    end
    for index = shown + 1, #self.roleLines do
        self.roleLines[index].frame:Hide()
    end
    self.roleCount = shown
    local verdict = #better > 0 and L.comparisonBetterAs:format(table.concat(better, ", "))
        or L.comparisonNoRole
    if #worse > 0 then
        verdict = verdict .. "\n" .. L.comparisonWorseAs:format(table.concat(worse, ", "))
    end
    Theme.setText(self.verdict, shown > 0 and verdict or "")
end

-- Fills the stat table from the result's changes, largest weight first.
function Comparison:fillStats(result)
    local rows = {}
    for key, change in pairs(result and P.metric(result) ~= "capacity" and result.changes or {}) do
        local label = L.upgradeStats[key]
        local _, rawSign = P.number(change.delta, 2, true)
        if label and rawSign ~= 0 then
            rows[#rows + 1] = { key = key, label = label, change = change }
        end
    end
    table.sort(rows, function(a, b)
        local left, right = math.abs(a.change.points or 0), math.abs(b.change.points or 0)
        if left ~= right then
            return left > right
        end
        return a.key < b.key
    end)
    for index, row in ipairs(rows) do
        local line = self.statLines[index] or self:statLine(false)
        self.statLines[index] = line
        local factor = result.ratingFactors and result.ratingFactors[row.key]
        local delta, sign = P.number(row.change.delta * (factor or 1), 2, true)
        Theme.setText(line.label, factor and L.upgradeRatingStats[row.key] or row.label)
        Theme.setText(line.delta, factor and delta .. "%" or delta)
        line.delta:SetTextColor(unpack(sign < 0 and lowerScore or colors.mint))
        Theme.setText(line.points, (P.number(row.change.points or 0, 2, true)))
        line.frame:Show()
    end
    for index = #rows + 1, #self.statLines do
        self.statLines[index].frame:Hide()
    end
    self.statCount = #rows
end

-- The full reasoning stays one click away instead of filling the screen.
function Comparison:refreshHow()
    local hasLines = (self.body:GetText() or "") ~= ""
    self.howButton:SetShown(self.hasResult and hasLines)
    self.body:SetShown(hasLines and (self.howOpen or not self.hasResult))
    Theme.setText(self.howButton, self.howOpen and L.comparisonHideHow or L.comparisonShowHow)
    self:arrange(self.pane:GetWidth() or self.width)
end

function Comparison:showItem(control, item, detail, slotStatus)
    local name = item and item.name
    local api = self.platform.api.C_Item
    local icon = item and api and self.platform:read(api.GetItemIconByID, item.id)
    control.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    control.icon:SetShown(item ~= nil or not slotStatus)
    control.link = item and item.link
    Theme.setText(
        control.name,
        name and Widgets.display(addon.GameNames.item(name)) or slotStatus or L.pickerUnknownItem
    )
    Theme.setText(control.detail, detail or "")
    control:Show()
end

local function stats(result, lines)
    local rows = {}
    for key, change in pairs(result.changes or {}) do
        local _, rawSign = P.number(change.delta, 2, true)
        local _, pointSign = P.number(change.points, 2, true)
        if rawSign ~= 0 or pointSign ~= 0 then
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
                P.number(change.delta * factor, 2, true),
                (P.number(change.points, 2, true))
            )
        else
            local points, sign = P.number(change.points, 2, true)
            local format = sign ~= 0 and L.upgradeStat or L.upgradeRawStat
            lines[#lines + 1] =
                format:format(L.upgradeStats[row.key], P.number(change.delta, 2, true), points)
        end
    end
end

local function shieldBlockEvidence(result, lines)
    local candidate = result.item
    local current = result.equipped and result.equipped.SecondaryHandSlot
    if
        result.slot ~= "SecondaryHandSlot"
        or candidate.invType ~= "INVTYPE_SHIELD"
        or not current
        or current.invType ~= "INVTYPE_SHIELD"
    then
        return
    end
    local function format(value, signed)
        return (P.number(value, value and value % 1 ~= 0 and 2 or 0, signed))
    end
    local before, after = addon.Upgrade.shieldBlockValue(current), addon.Upgrade.shieldBlockValue(candidate)
    local line = L.upgradeShieldBlockValue:format(format(before), format(after))
    if before ~= nil and after ~= nil then
        line = line .. L.upgradeShieldBlockDelta:format(format(after - before, true))
    end
    lines[#lines + 1] = line
end

local function equipmentSlot(item, slot)
    return item and item.invType == "INVTYPE_2HWEAPON" and L.upgradeTwoHanded or L.equipmentSlots[slot]
end

local function temporaryLabel(slot, state)
    local label = state == "active" and L.upgradeTemporary
        or state == "inactive" and L.upgradeTemporaryInactive
        or L.upgradeTemporaryUnknown
    return label:format(L.equipmentSlots[slot])
end

function Comparison.effects(_, result)
    local lines = {}
    local function append(item, equipped)
        local block = {}
        if item.upgradeRank then
            block[#block + 1] = L.upgradeRank:format(item.upgradeRank.current, item.upgradeRank.maximum)
        end
        for _, effect in ipairs(item.effects or {}) do
            block[#block + 1] = L.upgradeEffectKind[effect.kind]:format(Widgets.display(effect.text))
        end
        local enchant = item.permanentEnchant
        if enchant then
            local label = enchant.state == "known"
                    and (enchant.value == 0 and L.upgradeEnchantAbsent or L.upgradeEnchantObserved:format(
                        enchant.value
                    ))
                or (enchant.state == "conflict" and L.upgradeEnchantConflict or L.upgradeEnchantUnknown)
            block[#block + 1] = label
            if item.enchantDelta and item.enchantDelta.state ~= "known" then
                block[#block + 1] = L.upgradeEnchantDeltaUnknown
            end
        end
        local keys = {}
        for key in pairs(item.enchantStats or {}) do
            keys[#keys + 1] = key
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            block[#block + 1] =
                L.upgradeEnchantStat:format(L.upgradeStats[key], (P.number(item.enchantStats[key], 2, true)))
        end
        if #block > 0 then
            local heading = equipped and L.upgradeEffectEquipped or L.upgradeEffectCandidate
            lines[#lines + 1] = heading:format(Widgets.display(addon.GameNames.item(item.name)))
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
        local temporary = result.temporary[slot]
        if temporary then
            lines[#lines + 1] = temporaryLabel(slot, temporary)
        end
    end
    for _, set in ipairs(result.sets or {}) do
        local name = L.upgradeUnknownSet .. " #" .. set.id
        local label = set.complete and L.upgradeSetComplete or L.upgradeSetPartial
        lines[#lines + 1] = label:format(name, set.before, set.after)
        for _, bonus in ipairs(set.bonuses) do
            local transition = bonus.after and L.upgradeSetActivated or L.upgradeSetDeactivated
            lines[#lines + 1] = L.upgradeSetThreshold:format(bonus.threshold, transition)
            if bonus.state == "modeled" then
                lines[#lines + 1] = L.upgradeSetContribution:format((P.number(bonus.points, 2, true)))
            else
                lines[#lines + 1] = L.upgradeSetEffectUnknown
            end
        end
    end
    if not result.contractVersion and (result.setPartial or #(result.sets or {}) > 0) then
        lines[#lines + 1] = L.upgradeSetBreakdown:format(
            P.number(result.itemDelta, 2, true),
            (P.number(result.setDelta, 2, true))
        )
    end
    if result.setPartial then
        lines[#lines + 1] = L.upgradeSetUncertain
    end
    for _, effect in ipairs(result.effects or {}) do
        local state = effect.state == "unchanged" and L.upgradeEffectUnchanged
            or effect.state == "modeled" and L.comparisonEffectContribution:format(
                (P.number(effect.points, 2, true))
            )
            or L.upgradeEffectUnknown
        lines[#lines + 1] = (effect.after and "+ " or "- ")
            .. Widgets.display(effect.text or "?")
            .. ": "
            .. state
    end
    return lines
end

function Comparison:render(result, candidate, issue, recipient, effectLines)
    local lines = {}
    local note = recipient and L.upgradeMember:format(Widgets.display(recipient.member)) or nil
    local summary, sign
    self.hasCurrent, self.hasCandidate = result ~= nil, candidate ~= nil or result ~= nil
    local replacementSlots = result and (result.replacementSlots or result.replace)
    self.replacements = result and (result.offhandCovered and 2 or replacementSlots and #replacementSlots)
        or 1
    self.current.frame:SetShown(self.hasCurrent)
    self.candidate.frame:SetShown(self.hasCandidate)
    self.current.rows[2]:Hide()
    candidate = result and result.item or candidate
    if candidate then
        local detail = (not result or P.metric(result) ~= "capacity") and P.itemLevel(result, candidate)
            or nil
        if result and result.slot then
            local slot = equipmentSlot(candidate, result.slot)
            detail = slot and (detail and slot .. " · " .. detail or slot) or detail
        end
        self:showItem(self.candidate.rows[1], candidate, detail)
    end
    if result then
        local labels = P.labels(result)
        local evidence = result.dataConfidence == "observed" and L.comparisonDataObserved
            or result.dataConfidence == "partial" and L.comparisonDataPartial
            or L.comparisonDataUnknown
        lines[#lines + 1] = evidence
        if #labels > 0 then
            lines[#lines + 1] = table.concat(labels, " · ")
        end
        if result.referenceAt then
            lines[#lines + 1] =
                L.comparisonReferenceAt:format(addon.CalendarDate.formatRome(result.referenceAt))
        end
        if result.contractVersion and P.metric(result) == "score" then
            lines[#lines + 1] = L.comparisonModelVersion:format(
                P.number(result.modelVersion, 0, false),
                (P.number(result.level, 0, false))
            )
        end
        P.reasons(result, lines)
        if result.striderKickMeleeNote then
            lines[#lines + 1] = L.comparisonStriderKickMelee
        end
        if result.mutilateDaggerWarning then
            lines[#lines + 1] = L.comparisonMutilateDaggers
        end
    end
    if not result then
        local message = L[issue or "upgradeInstructions"]
        lines[1] = message
        if candidate and candidate.minLevel and candidate.minLevel > 0 then
            lines[2] = L.upgradeRequiredLevel:format(candidate.minLevel)
        end
    elseif P.metric(result) == "capacity" then
        local bag = result.bag or {}
        local slot = result.item.bagKind == "reagent" and L.upgradeReagentBag
            or bag.ordinal and L.upgradeNormalBag:format(bag.ordinal)
            or L.upgradeUnknownSlot
        local equipped = bag.id and bag or nil
        self:showItem(self.current.rows[1], equipped, slot, P.slotStatus(result, nil, equipped))
        summary, sign = P.summary(result)
        if bag.used then
            lines[#lines + 1] = L.upgradeBagUsed:format(bag.used)
            local capacity = result.contractVersion and result.candidateCapacity
                or not result.contractVersion and result.value
            if capacity and bag.used > capacity then
                lines[#lines + 1] = L.upgradeBagOccupied
            end
        end
        if result.partial then
            lines[#lines + 1] = L.upgradeBagIncomplete
            lines[#lines + 1] = L.comparisonBagPartial
        end
    else
        for index, slot in ipairs(result.replacementSlots or result.replace or {}) do
            local item = result.equipped and result.equipped[slot]
            local detail = equipmentSlot(item, slot) or L.upgradeUnknownSlot
            if item then
                detail = detail .. " · " .. P.itemLevel(result, item, slot)
            end
            self:showItem(self.current.rows[index], item, detail, P.slotStatus(result, slot, item))
        end
        if result.offhandCovered then
            self:showItem(
                self.current.rows[2],
                nil,
                L.equipmentSlots.SecondaryHandSlot,
                L.upgradeOffhandCovered
            )
        end
        summary, sign = P.summary(result)
        local model = result.contractVersion and result.modelId or not result.contractVersion and result.scale
        lines[#lines + 1] = L.upgradeUsingScale:format(L.upgradeModes[model] or L.comparisonUnknown)
        if result.outsideArmorPreference then
            lines[#lines + 1] = L.upgradeArmorMismatch
        elseif result.lighterArmor then
            lines[#lines + 1] = L.upgradeLighterArmor
        end
        if result.armorConditional then
            lines[#lines + 1] = L.upgradeArmorConditional
        end
        local breakdown = result.scoreBreakdown
        if breakdown then
            lines[#lines + 1] = L.comparisonBreakdown:format(
                P.number(breakdown.item, 2, true),
                P.number(breakdown.set, 2, true),
                (P.number(breakdown.effect, 2, true))
            )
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
        if result.wandDpsUnweighted then
            lines[#lines + 1] = L.comparisonWandDpsUnweighted
        end
        if
            result.mentalDexterityRatio
            and result.changes.intellect
            and result.changes.intellect.delta ~= 0
        then
            lines[#lines + 1] = L.comparisonMentalDexterity
        end
        if
            result.ancestralKnowledgeRatio
            and result.changes.intellect
            and result.changes.intellect.delta ~= 0
        then
            lines[#lines + 1] =
                L.comparisonAncestralKnowledge:format(P.number(result.ancestralKnowledgeRatio * 100, 0))
        end
        if result.livingSpiritRatio and result.changes.spirit and result.changes.spirit.delta ~= 0 then
            lines[#lines + 1] = L.comparisonLivingSpirit:format(P.number(result.livingSpiritRatio * 100, 0))
        end
        if
            result.heartIntellectRatio
            and result.changes.intellect
            and result.changes.intellect.delta ~= 0
        then
            lines[#lines + 1] =
                L.comparisonHeartIntellect:format(P.number(result.heartIntellectRatio * 100, 0))
        end
        if
            result.arcaneMindIntellectRatio
            and result.changes.intellect
            and result.changes.intellect.delta ~= 0
        then
            lines[#lines + 1] =
                L.comparisonArcaneMindIntellect:format(P.number(result.arcaneMindIntellectRatio * 100, 0))
        end
        if result.spiritualGuidanceRatio and result.changes.spirit and result.changes.spirit.delta ~= 0 then
            lines[#lines + 1] =
                L.comparisonSpiritualGuidance:format(P.number(result.spiritualGuidanceRatio * 100, 0))
        end
        if not result.blockValueScored then
            -- A scored block value is already a stat line above.
            shieldBlockEvidence(result, lines)
        end
        if result.item.speed then
            local old = result.equipped[result.slot]
            lines[#lines + 1] = L.upgradeSpeed:format(
                result.item.speed,
                old and old.speed and ("%.2f"):format(old.speed) or L.none
            )
        end
        if result.combinationPartial then
            lines[#lines + 1] = L.upgradeHandConditional
        end
        if result.uniquePartial then
            lines[#lines + 1] = L.upgradeUniqueConditional
        end
        if result.rangedPartial then
            lines[#lines + 1] = L.upgradeRangedConditional
        end
        if result.blockValueUnknown then
            lines[#lines + 1] = L.upgradeBlockValueUnknown
        end
        if result.ratingPartial then
            lines[#lines + 1] = L.upgradeRatingConditional
        end
        if result.temporaryPartial then
            lines[#lines + 1] = L.upgradeTemporaryConditional
        end
        if result.partialAlternative then
            local alternative = result.partialAlternative
            lines[#lines + 1] = P.alternative(alternative)
            if alternative.combinationPartial then
                lines[#lines + 1] = L.upgradeHandConditional
            end
            if alternative.uniquePartial then
                lines[#lines + 1] = L.upgradeUniqueConditional
            end
            if alternative.rangedPartial then
                lines[#lines + 1] = L.upgradeRangedConditional
            end
            if alternative.ratingPartial then
                lines[#lines + 1] = L.upgradeRatingConditional
            end
            if alternative.healingPowerPartial and not result.healingPowerPartial then
                lines[#lines + 1] = L.comparisonHealingPowerUnknown
            end
            if alternative.setPartial then
                lines[#lines + 1] = L.upgradeSetUncertain
            end
            if alternative.effectPartial then
                lines[#lines + 1] = L.upgradeEffectUnknown
            end
            if alternative.temporaryPartial then
                for _, hand in ipairs({ "MainHandSlot", "SecondaryHandSlot" }) do
                    local state = alternative.temporary and alternative.temporary[hand]
                    if state and state ~= "inactive" then
                        lines[#lines + 1] = temporaryLabel(hand, state)
                    end
                end
            end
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
            unpack(sign == -1 and lowerScore or sign == 1 and colors.mint or colors.gold)
        )
    end
    self.hasResult = result ~= nil
    local model = result
        and (result.contractVersion and result.modelId or not result.contractVersion and result.scale)
    local caption = result
        and P.metric(result) ~= "capacity"
        and L.comparisonCaption:format(L.upgradeModes[model] or L.comparisonUnknown)
    self.caption:SetShown(caption and true or false)
    Theme.setText(self.caption, caption or "")
    self:fillStats(result)
    self:fillRoles(result and self.roles)
    Theme.setText(self.note, note or "")
    Theme.setText(self.summary, summary or "")
    Theme.setText(self.body, table.concat(lines, "\n"))
    self:refreshHow()
end
