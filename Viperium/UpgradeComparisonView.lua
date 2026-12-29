local _, addon = ...
-- The comparison of two pieces, on the page: a card for each, the gain, the
-- stats that change and what each role of the class makes of it. Its words are
-- in UpgradeComparisonText.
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
    Theme.font(text(frame, "GameFontHighlightSmall", colors.muted, 11, -9), "label"):SetText(heading)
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
    self.statsTitle:SetText(L.comparisonStatsTitle)
    self.statsHeader = self:statLine(true)
    self.statLines = {}
    self.verdictTitle = Theme.text(content, "label", colors.muted)
    self.verdictTitle:SetText(L.comparisonVerdict)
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
        local split = self.hasResult and width >= 480
        local gap = 32
        local leftWidth = split and math.floor((width - gap) / 2) or width
        if self.hasResult then
            current.frame:SetPoint("TOPLEFT", 0, -top)
            current.frame:SetSize(leftWidth, leftHeight)
        end
        local rightTop = self.hasResult and not split and top + leftHeight + 8 or top
        candidate.frame:SetPoint("TOPLEFT", split and leftWidth + gap or 0, -rightTop)
        candidate.frame:SetSize(
            split and width - leftWidth - gap or width,
            split and leftHeight or rightHeight
        )
        top = (split and top + leftHeight or rightTop + rightHeight) + 10
        self.versus:SetShown(self.hasResult and split)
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
        row.label:SetText(L.comparisonStatColumn)
        row.delta:SetText(L.comparisonDeltaColumn)
        row.points:SetText(L.comparisonPointsColumn)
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

-- The table of the stats that change (Comparison.changes).
function Comparison:fillStats(changes)
    local count = 0
    for _, change in ipairs(changes) do
        if change.moves then
            count = count + 1
            local line = self.statLines[count] or self:statLine(false)
            self.statLines[count] = line
            Theme.setText(line.label, change.label)
            Theme.setText(line.delta, change.amount)
            line.delta:SetTextColor(unpack(change.sign < 0 and lowerScore or colors.mint))
            Theme.setText(line.points, change.points)
            line.frame:Show()
        end
    end
    for index = count + 1, #self.statLines do
        self.statLines[index].frame:Hide()
    end
    self.statCount = count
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

local function equipmentSlot(item, slot)
    return item and item.invType == "INVTYPE_2HWEAPON" and L.upgradeTwoHanded or L.equipmentSlots[slot]
end

-- The slot of a piece and its level, under its name.
local function slotAndLevel(slot, level)
    return slot and level and slot .. " · " .. level or slot or level
end

function Comparison:showCandidate(result, item)
    self.candidate.frame:SetShown(item ~= nil)
    if item then
        local level = not (result and P.metric(result) == "capacity") and P.itemLevel(result, item) or nil
        local slot = result and result.slot and equipmentSlot(item, result.slot)
        self:showItem(self.candidate.rows[1], item, slotAndLevel(slot, level))
    end
end

-- The bag the new one takes the place of.
function Comparison:showBag(result)
    local bag = result.bag
    local slot = result.item.bagKind == "reagent" and L.upgradeReagentBag
        or bag.ordinal and L.upgradeNormalBag:format(bag.ordinal)
        or L.upgradeUnknownSlot
    local worn = bag.id and bag or nil
    self:showItem(self.current.rows[1], worn, slot, P.slotStatus(result, nil, worn))
end

-- The pieces the new one takes the place of: one, or two for two hands.
function Comparison:showWorn(result)
    for index, slot in ipairs(result.replacementSlots) do
        local item = result.equipped[slot]
        local level = item and P.itemLevel(result, item, slot)
        local detail = slotAndLevel(equipmentSlot(item, slot) or L.upgradeUnknownSlot, level)
        self:showItem(self.current.rows[index], item, detail, P.slotStatus(result, slot, item))
    end
    if result.offhandCovered then
        local slot = L.equipmentSlots.SecondaryHandSlot
        self:showItem(self.current.rows[2], nil, slot, L.upgradeOffhandCovered)
    end
end

function Comparison:showPieces(result, candidate)
    local item = result and result.item or candidate
    self.hasResult, self.hasCandidate = result ~= nil, item ~= nil
    self.replacements = result and (result.offhandCovered and 2 or #result.replacementSlots) or 1
    self:showCandidate(result, item)
    self.current.frame:SetShown(self.hasResult)
    self.current.rows[2]:Hide()
    if result and P.metric(result) == "capacity" then
        self:showBag(result)
    elseif result then
        self:showWorn(result)
    end
end

-- The gain in large type and the build it is measured for.
function Comparison:showGain(result)
    local summary, sign, caption
    if result then
        summary, sign = P.summary(result)
        self.summary:SetTextColor(
            unpack(sign == -1 and lowerScore or sign == 1 and colors.mint or colors.gold)
        )
        caption = P.metric(result) ~= "capacity"
            and L.comparisonCaption:format(L.upgradeModes[result.modelId] or L.comparisonUnknown)
    end
    self.summary:SetShown(summary ~= nil)
    Theme.setText(self.summary, summary or "")
    self.caption:SetShown(caption and true or false)
    Theme.setText(self.caption, caption or "")
end

-- What to write when there is nothing to compare: why, and what the piece needs.
local function noComparison(issue, candidate)
    local lines = { L[issue or "upgradeInstructions"] }
    if candidate and candidate.minLevel and candidate.minLevel > 0 then
        lines[2] = L.upgradeRequiredLevel:format(candidate.minLevel)
    end
    return lines
end

function Comparison:render(result, candidate, issue, recipient, effectLines)
    self:showPieces(result, candidate)
    self:showGain(result)
    local changes = result and P.metric(result) ~= "capacity" and Comparison.changes(result) or {}
    self:fillStats(changes)
    self:fillRoles(result and self.roles)
    local note = recipient and L.upgradeMember:format(Widgets.display(recipient.member)) or nil
    self.note:SetShown(note ~= nil)
    Theme.setText(self.note, note or "")
    local lines = result and Comparison.explanation(result, changes, effectLines)
        or noComparison(issue, candidate)
    Theme.setText(self.body, table.concat(lines, "\n"))
    self:refreshHow()
end
