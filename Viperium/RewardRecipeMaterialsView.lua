local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
-- Height of the picture on top of a profession card.
local cardBand = 66
local Choice = addon.ProfessionChoice
local bagCount, recipeLearned = Choice.bagCount, Choice.learned
local function skillName(skill)
    local entry = addon.ProfessionAdvice.rankEntry(skill.id)
    return entry and entry.label and L[entry.label] or addon.Widgets.display(skill.name)
end

-- The current character's profession reads (live or saved), nil for others.
local function professionCaptures(activities, owner)
    if not activities then
        return nil
    end
    if type(activities.professionCaptures) == "function" then
        return owner == activities.core.character and activities:professionCaptures() or nil
    end
    return activities.professionOwner == owner and activities.professionRecipes or nil
end

local function leatherworkingRow(lines, name, stock)
    if stock and stock.have ~= nil then
        local missing = stock.need - stock.have
        lines[#lines + 1] = missing > 0
                and L.rewardLeatherworkingStockShort:format(name, stock.have, stock.need, missing)
            or L.rewardLeatherworkingStockCovered:format(name, stock.have, stock.need)
    end
end

local batchColumnOffsets = { 65, 4, 126 }

local prominentStep = { [129] = true, [185] = true, [356] = true, [393] = true, combined = true }

local View = {}
View.__index = View
addon.RewardRecipeMaterialsView = View

local Names = addon.GameNames

local sourceText = {
    [8170] = { name = "Rugged Leather", farming = L.rewardRuggedLeatherRoute },
    [2325] = { name = "Black Dye", vendor = L.rewardBlackDyeRoute },
    [14341] = { name = "Rune Thread", vendor = L.rewardRuneThreadRoute },
    [4234] = { name = "Heavy Leather", farming = L.rewardHeavyLeatherRoute },
    [2321] = { name = "Fine Thread", vendor = L.rewardFineThreadRoute },
    [4291] = { name = "Silken Thread", vendor = L.rewardSilkenThreadRoute },
    [4304] = { name = "Thick Leather", farming = L.rewardThickLeatherRoute },
    [4236] = { name = "Cured Heavy Hide" },
    [1206] = { name = "Moss Agate" },
    [14047] = { name = "Runecloth" },
    [2319] = {
        name = "Medium Leather",
        farming = L.rewardMediumKitLeather,
        auction = L.rewardMediumKitLeatherAuction,
    },
    [2320] = {
        name = "Coarse Thread",
        vendor = L.rewardMediumKitThread,
        auction = L.rewardMediumKitThreadAuction,
    },
}

local farmItems = { [2934] = "Ruined Leather Scraps", [2318] = "Light Leather" }

--- The catalogue name of a guided material the client has not loaded yet.
function View.materialName(id)
    return Names.item(sourceText[id] and sourceText[id].name or farmItems[id])
end

-- The name of an item as shown: the client's, the catalogue's or its number.
local function itemLabel(platform, id)
    local name = addon.NameCatalog.itemName(platform, id) or View.materialName(id) or "#" .. id
    return addon.Widgets.display(name)
end

local function printableAuction(text, evidence)
    return text
        and evidence
        and evidence.tradeable == true
        and type(text.auction) == "string"
        and text.auction ~= ""
end

local function hasPrintableAuctionAlternative(materials)
    local model = addon.RewardRecipeMaterials
    for _, material in ipairs(materials) do
        local text, evidence = sourceText[material.id], material.evidence
        if printableAuction(text, evidence) then
            local source = model.chooseMaterialSource(evidence, {
                vendor = true,
                farming = true,
                auction = false,
            })
            if source ~= "auction" then
                local alternative, reason = model.chooseMaterialSource(evidence, {
                    vendor = false,
                    farming = false,
                    auction = true,
                })
                if alternative == "auction" and reason == "optional" then
                    return true
                end
            end
        end
    end
    return false
end

local function materialLines(self, materials)
    local auction = self.threadUseAuction == true
    local model = addon.RewardRecipeMaterials
    local lines = {}
    Theme.setText(self.threadChoice, auction and L.rewardThreadChooseVendor or L.rewardThreadChooseAuction)

    for _, material in ipairs(materials) do
        local text = sourceText[material.id]
        local evidence = material.evidence
        local quantity = material.quantity

        local source, status =
            model.chooseMaterialSource(evidence, { vendor = true, farming = true, auction = false })

        if evidence.vendor == true and text.vendor then
            lines[#lines + 1] = text.vendor:format(quantity)
        end
        if evidence.farming == true and text.farming then
            lines[#lines + 1] = text.farming:format(quantity)
        end
        if source == "auction" and status == "required" then
            lines[#lines + 1] = L.rewardMaterialAuctionRequired:format(Names.item(text.name), quantity)
        elseif not source then
            lines[#lines + 1] = L.rewardMaterialSourceUnknown:format(Names.item(text.name), quantity)
        end

        if auction and source ~= "auction" then
            local alternative, reason =
                model.chooseMaterialSource(evidence, { vendor = false, farming = false, auction = true })
            if alternative == "auction" and reason == "optional" and printableAuction(text, evidence) then
                lines[#lines + 1] = text.auction:format(quantity)
            end
        end
    end
    return table.concat(lines, "\n")
end

local professionArt = {
    [164] = 136241,
    [165] = 133611,
    [171] = 136240,
    [182] = 136246,
    [185] = 133971,
    [186] = 136248,
    [197] = 136249,
    [202] = 136243,
    [333] = 136244,
    [356] = 136245,
    [393] = 134366,
    [129] = 135966,
}

local function skillRank(skill)
    return addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
            and ("%d/%d"):format(skill.rank, skill.maximum)
        or L.rewardProfessionSkillUnknown
end

local function playerClass(platform)
    if type(platform.api.UnitClass) ~= "function" then
        return nil
    end
    return platform:read(function()
        return (select(3, platform.api.UnitClass("player")))
    end)
end

local function destinationName(platform, map)
    return map and (addon.NameCatalog.zoneName(platform, map) or L.rewardProfessionZones[map])
end

-- The rank-up NPC of a step ({ map, npc, x?, y? }), nil without a known map.
local function trainerSource(source, map, npc)
    if type(source) == "table" and addon.isInteger(source.map, 1, 100000) then
        return source
    end
    if addon.isInteger(map, 1, 100000) and npc then
        return { map = map, npc = npc }
    end
end

-- Opens the map on the trainer's zone, with a pin when the spot is known.
local function showTrainer(core, source)
    if source and source.quest then
        return addon.Navigation.openQuestPlace(core.platform, source.quest, source, source)
    end
    return source ~= nil and addon.WorldMap.open(core.platform, source.map, source.x, source.y)
end

local function guardianOpener(platform)
    local api = platform.api
    local trades, professions = api.C_TradeSkillUI, api.ProfessionsUtil
    if
        api.WOW_PROJECT_ID ~= addon.project
        or not trades
        or not professions
        or type(professions.OpenProfessionFrameToRecipe) ~= "function"
        or type(trades.GetTradeSkillLineForRecipe) ~= "function"
        or type(trades.GetRecipeInfo) ~= "function"
        or type(api.GetBuildInfo) ~= "function"
    then
        return nil
    end
    local client = { version = platform:read(api.GetBuildInfo) }
    client.build = platform:read(function()
        local _, value = api.GetBuildInfo()
        return value
    end)
    -- Verified on 1.60.1.71542; later builds of the same client keep it.
    if addon.buildAtLeast(client, "1.60.1", 71542) then
        return professions.OpenProfessionFrameToRecipe
    end
end

local function wrapped(parent, font, color, inset)
    local label = Theme.label(parent, font, color)
    label:SetPoint("TOPLEFT", inset, -4)
    label:SetPoint("TOPRIGHT", -8, -4)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    return label
end

-- Restyle helpers: a serif gold title, token buttons and the current-step card.
local function titleStyle(label)
    Theme.font(label, "panel")
    label:SetTextColor(unpack(Theme.colors.goldTitle))
    return label
end

local function styled(control, kind, compact)
    Theme.buttonFont(control, compact and "meta" or "button")
    return Theme.styleButton(control, kind, true)
end

local function stepCard(frame)
    Theme.rectangle(frame, Theme.hex("#3A3018", 0.35), "BORDER"):SetAllPoints()
    Theme.outline(frame, Theme.colors.gold, 1, 0, "ARTWORK")
    return frame
end

function View:updateScroll()
    local scroll = self.scroll
    local overflow = math.max(0, self.contentHeight - scroll:GetHeight())
    if scroll:GetVerticalScroll() > overflow then
        scroll:SetVerticalScroll(overflow)
    end
    local bar = scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(overflow > 0)
    end
end

function View:finishLayout(height)
    self.contentHeight = math.max(1, height)
    self.content:SetHeight(self.contentHeight)
    self:updateScroll()
end

-- The banner of a guide: "Percorso condiviso" with two professions, else
-- "Percorso"; each bar shows rank -> cap of the current rank.
function View:presentBanner(selected)
    local rows
    if selected.farmingSkinning then
        rows = { selected, selected.farmingSkinning }
    elseif selected.id == "combined" then
        rows = { selected.fishing, selected.cooking }
    else
        rows = { selected }
    end
    self.guideFile = Art.professionPicture(rows[1] and rows[1].id)
    self.guidePicture:SetTexture(self.guideFile)
    local names = {}
    for index, bar in ipairs(self.bannerBars) do
        local skill = rows[index]
        local known = skill
            and addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
        bar:SetShown(skill ~= nil)
        if skill then
            names[#names + 1] = skillName(skill)
            Theme.setText(bar.name, skillName(skill))
            Theme.setText(
                bar.value,
                known and L.professionBannerRank:format(skill.rank, skill.maximum)
                    or L.rewardProfessionSkillUnknown
            )
            bar.fraction = known and skill.rank / skill.maximum or 0
        end
    end
    Theme.setText(self.guideCaption, (#rows > 1 and L.professionSharedPath or L.professionPath):upper())
    Theme.setText(self.guideName, table.concat(names, " + "))
end

-- Bars beside the title when they fit, under it otherwise; returns the height.
function View:layoutBanner(width)
    local bars, back = {}, self.back
    for _, bar in ipairs(self.bannerBars) do
        if bar:IsShown() then
            bars[#bars + 1] = bar
        end
    end
    local title = Theme.textWidth(self.guideName, 9)
    title = type(title) == "number" and title or 200
    local caption = Theme.textWidth(self.guideCaption, 7)
    title = math.max(title, type(caption) == "number" and caption or 0)
    local barWidth = 170
    -- Guidami is the page's main action: gold, at the right end of the banner.
    local toggle = self.guideToggle
    local guided = toggle:IsShown()
    local actions = 128 + (guided and 160 + 8 or 0)
    local beside = 14 + title + 24 + #bars * (barWidth + 22) + actions + 12 <= width
    -- On a narrow page the actions take a row of their own under the bars.
    local below = not beside and 14 + title + 16 + actions + 12 > width
    local x = beside and 14 + title + 24 or 14
    for _, bar in ipairs(bars) do
        bar:ClearAllPoints()
        bar:SetWidth(barWidth)
        if beside then
            bar:SetPoint("TOPLEFT", x, -18)
        else
            bar:SetPoint("TOPLEFT", x, -50)
        end
        bar.fill:SetWidth(math.max(0.01, barWidth * (bar.fraction or 0)))
        x = x + barWidth + 22
    end
    local point, offset = beside and "RIGHT" or "TOPRIGHT", beside and 0 or below and -86 or -11
    if guided then
        toggle:ClearAllPoints()
        toggle:SetPoint(point, -12, offset)
        toggle:SetSize(160, 34)
    end
    back:ClearAllPoints()
    back:SetPoint(point, guided and -180 or -12, beside and 0 or offset - 3)
    return beside and 58 or below and 130 or 88
end

-- Guided path (board Professioni): "Il tuo percorso" with the current step
-- card and the following steps on the left, "Materiali" on the right with
-- the Raccogli/Asta sources and the buy-all action at its foot. Below 620
-- points the materials panel follows the path.
function View:layoutFarming(farm, width, top)
    local gap, pad, header = 14, 12, 34
    local two = width >= 620
    local rightWidth = two and math.min(330, math.floor(width * 0.38)) or width
    local leftWidth = two and width - rightWidth - gap or width
    local guide = self.guide
    local function put(widget, x, y, w, h)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", guide, "TOPLEFT", x, -y)
        widget:SetWidth(w)
        widget:SetHeight(h)
    end
    farm.progressTrack:Hide()
    -- Left: the path.
    local inner = leftWidth - 2 * pad
    local y = top + header + pad
    local action = farm.action
    if action:IsShown() then
        local buttons = { farm.placeMapButton, farm.trainerMap }
        for _, button in ipairs(farm.mapButtons or {}) do
            buttons[#buttons + 1] = button
        end
        action.label:SetPoint("TOPLEFT", 46, -32)
        action.label:SetPoint("TOPRIGHT", -12, -32)
        local labelHeight = action.label:GetStringHeight()
        action.detail:SetPoint("TOPLEFT", 46, -36 - labelHeight)
        action.detail:SetPoint("TOPRIGHT", -12, -36 - labelHeight)
        local detailHeight = action.detail:GetStringHeight()
        farm.batchSummary:SetPoint("TOPLEFT", 46, -40 - labelHeight - detailHeight)
        farm.batchSummary:SetPoint("TOPRIGHT", -12, -40 - labelHeight - detailHeight)
        local summaryHeight = farm.batchSummary:IsShown() and farm.batchSummary:GetStringHeight() + 4 or 0
        local inside = 44 + labelHeight + detailHeight + summaryHeight
        inside = self:layoutStepLines(action, inside, inner)
        -- The map actions sit in the card, wrapping as needed.
        local x, rowTop, any = 12, inside + 6, false
        for _, button in ipairs(buttons) do
            if button:IsShown() then
                local caption = Theme.textWidth(button.label or button, 7)
                local buttonWidth =
                    math.min(inner - 24, math.max(150, type(caption) == "number" and caption + 32 or 150))
                if x > 12 and x + buttonWidth > inner - 12 then
                    x, rowTop = 12, rowTop + 36
                end
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", guide, "TOPLEFT", pad + x, -(y + rowTop))
                button:SetSize(buttonWidth, 30)
                -- Above the card, which takes the mouse for its item tooltip.
                button:SetFrameLevel((action:GetFrameLevel() or 0) + 5)
                x, any = x + buttonWidth + 8, true
            end
        end
        local height = any and rowTop + 30 + 10 or inside + 6
        put(action, pad, y, inner, height)
        y = y + height + 8
    elseif farm.trainerMap:IsShown() then
        put(farm.trainerMap, pad, y, math.min(inner, 234), 28)
        y = y + 36
    end
    for _, card in ipairs(farm.steps or {}) do
        if card:IsShown() then
            local height = self:layoutStepLines(card, 34, inner) + 8
            put(card, pad, y, inner, height)
            y = y + height + 8
        end
    end
    if farm.zone and farm.zone.frame:IsShown() then
        local height = farm.zone:layout(inner)
        put(farm.zone.frame, pad, y, inner, height)
        y = y + height + 8
    end
    for _, widget in ipairs({ farm.complete, farm.lastReading }) do
        if widget:IsShown() then
            local height = widget:GetStringHeight() + 12
            put(widget, pad, y, inner, height)
            y = y + height + 8
        end
    end
    if farm.routeToggle:IsShown() then
        put(farm.routeToggle, pad, y, math.min(inner, 234), 28)
        y = y + 36
    end
    for _, row in ipairs(farm.routeRows) do
        if row:IsShown() then
            local height = math.max(34, row.label:GetStringHeight() + 8)
            put(row, pad, y, inner, height)
            y = y + height + 8
        end
    end
    local leftHeight = y - top + pad
    -- Right: the materials.
    local rightX = two and leftWidth + gap or 0
    local rightTop = two and top or top + leftHeight + gap
    local ry = rightTop + header + 4
    local rows = 0
    for _, row in ipairs(farm.materialRows) do
        if row:IsShown() then
            put(row, rightX + 1, ry, rightWidth - 2, 44)
            ry = ry + 44
            rows = rows + 1
        end
    end
    if farm.priceNote:IsShown() then
        farm.priceNote:SetWidth(rightWidth - 2 * pad)
        local height = farm.priceNote:GetStringHeight() + 4
        put(farm.priceNote, rightX + pad, ry + 8, rightWidth - 2 * pad, height)
        ry = ry + height + 12
    end
    local materialsShown = farm.materialsTitle:IsShown()
    farm.materialsBox:SetShown(materialsShown)
    farm.materialsTitle:Hide()
    local viewport = math.max(1, (self.scroll:GetHeight() or 0) - 2)
    local rightHeight = ry - rightTop + (farm.buyAll:IsShown() and 30 + 2 * pad or pad)
    if two then
        local height = math.max(leftHeight, rightHeight, viewport - top)
        leftHeight, rightHeight = height, height
    end
    if farm.buyAll:IsShown() then
        -- At the foot of the panel, or of the visible part of a long page.
        local foot = rightTop + rightHeight
        if two then
            foot = math.max(ry + 30 + 2 * pad, math.min(foot, viewport))
        end
        put(farm.buyAll, rightX + pad, foot - pad - 30, rightWidth - 2 * pad, 30)
    end
    put(farm.pathBox, 0, top, leftWidth, leftHeight)
    put(farm.materialsBox, rightX, rightTop, rightWidth, rightHeight)
    farm.pathBox:Show()
    local bottom = math.max(top + leftHeight, materialsShown and rightTop + rightHeight or 0)
    self:finishLayout(bottom)
end

-- Material lines of a step card from `offset`; returns the height used.
function View.layoutStepLines(_, card, offset, width)
    for _, line in ipairs(card.lines or {}) do
        if line:IsShown() then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -offset)
            line:SetWidth(math.max(1, width - 24))
            line:SetHeight(24)
            offset = offset + 26
        end
    end
    return offset
end

function View:layout(width)
    width = math.max(1, width or self.scroll:GetWidth() or 460)
    self.content:SetWidth(width)
    local y = 0
    if self.materialPlan.shown then
        local plan = self.materialPlan
        local function place(widget, height)
            widget:SetPoint("TOPLEFT", plan.frame, "TOPLEFT", 0, -y)
            widget:SetPoint("TOPRIGHT", plan.frame, "TOPRIGHT", 0, -y)
            widget:SetHeight(height)
            y = y + height + 8
        end
        place(plan.header, math.max(32, plan.title:GetStringHeight() + 8))
        place(plan.summary, plan.summary:GetStringHeight() + 8)
        for _, row in ipairs(plan.rows) do
            if row:IsShown() then
                place(row, math.max(34, row.label:GetStringHeight() + 12))
            end
        end
        self:finishLayout(y)
        return
    end
    if not self.selectedSkill then
        -- Profession cards (board Professioni): icon, name and chip, one bar
        -- per rank, then the next step on one line.
        local gap = 14
        local columns = width >= 520 and 2 or 1
        local tileWidth = (width - (columns - 1) * gap) / columns
        local rowHeight = 0
        for i = 1, #(self.skills or {}) do
            local card = self.tabs[i]
            local column = (i - 1) % columns
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", column * (tileWidth + gap), -y)
            card:SetWidth(tileWidth)
            card.top = y
            local wide = tileWidth >= 260
            local inset = 14
            card.tile:SetShown(wide)
            card.label:ClearAllPoints()
            card.label:SetPoint("LEFT", wide and 66 or 14, 0)
            card.label:SetWidth(math.max(60, math.min(tileWidth * 0.5, tileWidth - 80)))
            local offset = cardBand + 14
            for _, rank in ipairs(card.ranks) do
                if rank.label:IsShown() then
                    rank.label:SetPoint("TOPLEFT", inset, -offset)
                    rank.label:SetPoint("TOPRIGHT", -14, -offset)
                    offset = offset + rank.label:GetStringHeight() + 5
                    rank.track:SetPoint("TOPLEFT", inset, -offset)
                    rank.track:SetPoint("TOPRIGHT", -14, -offset)
                    rank.fill:SetWidth(math.max(0.01, (tileWidth - inset - 16) * (rank.fraction or 0)))
                    offset = offset + 7 + 10
                end
            end
            card.nextStep:ClearAllPoints()
            card.nextStep:SetPoint("BOTTOMLEFT", inset, 12)
            card.nextStep:SetPoint(
                "BOTTOMRIGHT",
                card.chip:IsShown() and -(card.chip:GetWidth() + 20) or -40,
                12
            )
            if card.nextStep:IsShown() then
                offset = offset + card.nextStep:GetStringHeight() + 4
            end
            -- The next step sits at the foot of the card.
            rowHeight = math.max(rowHeight, cardBand + 84, offset + 12)
            if column == columns - 1 or i == #self.skills then
                for index = i - column, i do
                    self.tabs[index]:SetHeight(rowHeight)
                    self.tabs[index].bottom = y + rowHeight
                end
                y, rowHeight = y + rowHeight + gap, 0
            end
        end
        local messageHeight = self.choiceMessage:IsShown() and self.choiceMessage:GetStringHeight() + 8 or 0
        local height = math.max(1, y - gap, messageHeight)
        if self.learning.frame:IsShown() then
            height = self.learning:arrange(y > 0 and y + 4 or 0, width)
        end
        self:finishLayout(height)
        return
    end
    self.step:SetWidth(width)
    self.recipeRow:SetWidth(width)
    self.patternRow:SetWidth(width)
    for _, row in ipairs(self.reagentRows) do
        row:SetWidth(width)
    end
    self.destination:SetWidth(width)
    self.materials:SetWidth(width)
    local function place(widget, height)
        if widget:IsShown() then
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT", self.guide, "TOPLEFT", 0, -y)
            widget:SetPoint("TOPRIGHT", self.guide, "TOPRIGHT", 0, -y)
            widget:SetHeight(height)
            y = y + height + 8
        end
    end
    self.progressFill:SetWidth(math.max(0.01, (width - 2) * (self.progressRatio or 0)))
    local bannerHeight = self:layoutBanner(width)
    if self.guideFile then
        Art.coverFile(self.guidePicture, self.guideFile, width - 2, bannerHeight - 2)
    end
    place(self.guideHeader, bannerHeight)
    local farm = self.farmingPanel
    if farm and farm.frame:IsShown() then
        self:layoutFarming(farm, width, y)
        return
    end
    local stepFirst = not self.batch or prominentStep[self.selectedSkill]
    if stepFirst then
        place(self.step, 39 + self.body:GetStringHeight())
    end
    place(self.recipeRow, math.max(58, self.recipeRow.label:GetStringHeight() + 8))
    place(self.routeNav, math.max(54, 35 + self.routeCaption:GetStringHeight()))
    local navWidth = math.max(1, (width - 16) / 3)
    for index, control in ipairs(self.routeButtons) do
        control:SetWidth(navWidth)
        control:SetPoint("TOPLEFT", (index - 1) * (navWidth + 8), 0)
    end
    -- The banner bars already show the rank; the old strip only stays without them.
    local bannerBars = false
    for _, bar in ipairs(self.bannerBars or {}) do
        bannerBars = bannerBars or bar:IsShown()
    end
    if bannerBars then
        self.progressTrack:Hide()
    end
    place(self.progressTrack, 8)
    place(self.nativeRecipe, 28)
    place(self.nativeRecipeStatus, self.nativeRecipeStatus:GetStringHeight() + 4)
    place(self.patternRow, math.max(34, self.patternRow.label:GetStringHeight() + 8))
    place(self.reagentTitle, self.reagentTitle:GetStringHeight() + 4)
    for _, row in ipairs(self.reagentRows) do
        local compact = self.batch and width < 320 and type(row.batchColumns) == "table"
        if type(row.batchColumns) == "table" then
            row.label:SetPoint("TOPRIGHT", self.batch and not compact and -215 or -8, -4)
            for index, column in ipairs(row.batchColumns) do
                column:ClearAllPoints()
                column:SetPoint(
                    compact and "BOTTOMRIGHT" or "RIGHT",
                    row,
                    compact and "BOTTOMRIGHT" or "RIGHT",
                    -batchColumnOffsets[index],
                    compact and 4 or 0
                )
            end
        end
        place(row, math.max(compact and 58 or 34, row.label:GetStringHeight() + (compact and 34 or 8)))
    end
    if not stepFirst then
        place(self.step, 39 + self.body:GetStringHeight())
    end
    place(self.openMaterialPlan, 28)
    place(self.merchantSources, self.merchantSources:GetStringHeight() + 8)
    place(self.gatheringSources, self.gatheringSources:GetStringHeight() + 8)
    place(self.destination, self.destination:GetStringHeight() + 4)
    if self.gather:IsShown() then
        self.gather:ClearAllPoints()
        self.gather:SetPoint("TOPLEFT", self.guide, "TOPLEFT", 0, -y)
        y = y + 36
    end
    if self.openMap:IsShown() then
        self.openMap:ClearAllPoints()
        self.openMap:SetPoint("TOPLEFT", self.guide, "TOPLEFT", 0, -y)
        self.openMap:SetSize(math.min(width, 170), 28)
        y = y + 36
    end
    if self.trainerMap:IsShown() then
        -- Compact: its own width, left aligned under the destination.
        self.trainerMap:ClearAllPoints()
        self.trainerMap:SetPoint("TOPLEFT", self.guide, "TOPLEFT", 0, -y)
        self.trainerMap:SetSize(math.min(width, 170), 28)
        y = y + 36
    end
    place(self.threadChoice, 28)
    place(self.details, 28)
    place(self.materials, self.materials:GetStringHeight() + 8)
    self:finishLayout(y)
end

local function itemRow(parent)
    local row = Theme.tableRow(parent)
    addon.Widgets.itemIcon(row, 26, 6)
    row.label = wrapped(row, "GameFontHighlightSmall", Theme.colors.text, 40)
    Theme.font(row.label, "body")
    row:Hide()
    return row
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local self = setmetatable({
        core = core,
        pane = pane,
        scroll = scroll,
        content = content,
        contentHeight = 1,
        tabs = {},
        reagentRows = {},
    }, View)
    self.choiceMessage = wrapped(content, "GameFontHighlight", Theme.colors.muted, 4)
    self.learning = addon.ProfessionLearning.new(content, core)
    self.choiceKeys = CreateFrame("Frame", nil, pane)
    self.choiceKeys:Hide()
    self.choiceKeys:SetScript("OnKeyDown", function(_, key)
        self:chooseByKey(key)
    end)
    self.choiceKeys:SetScript("OnKeyUp", function(keys)
        local platform = self.core.platform
        if platform:read(platform.api.InCombatLockdown) == false then
            keys:SetPropagateKeyboardInput(true)
        end
    end)
    self.choiceKeys:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.choiceKeys:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.choiceKeys:SetScript("OnEvent", function(keys, event)
        local enabled = event == "PLAYER_REGEN_ENABLED" and keys:IsShown()
        keys:EnableKeyboard(enabled)
        if enabled then
            keys:SetPropagateKeyboardInput(true)
        end
    end)

    local guide = CreateFrame("Frame", nil, content)
    guide:SetAllPoints(content)
    self.guide = guide
    guide:Hide()
    -- The path banner (board Professioni): caption, profession names, one
    -- bar per profession and the way back to the cards.
    local header = Theme.plate(guide)
    self.guideHeader = header
    -- The picture of the profession, darkened where the texts and bars are.
    local picture = header:CreateTexture(nil, "BORDER")
    picture:SetPoint("TOPLEFT", 1, -1)
    picture:SetPoint("BOTTOMRIGHT", -1, 1)
    self.guidePicture = picture
    local shade = header:CreateTexture(nil, "BORDER", nil, 1)
    shade:SetAllPoints(picture)
    Theme.gradient(shade, Theme.hex("#0A0F0D", 0.96), Theme.hex("#0A0F0D", 0.2), "HORIZONTAL")
    self.guideCaption = Theme.text(header, "label", Theme.colors.muted)
    self.guideCaption:SetPoint("TOPLEFT", 14, -10)
    self.guideName = Theme.text(header, "panel", Theme.colors.goldBright)
    Theme.font(self.guideName, "panel")
    self.guideName:SetPoint("TOPLEFT", 14, -26)
    self.guideName:SetWordWrap(false)
    self.bannerBars = {}
    for index = 1, 2 do
        local bar = CreateFrame("Frame", nil, header)
        bar:SetSize(170, 26)
        bar.name = Theme.text(bar, "meta", Theme.colors.text)
        bar.name:SetPoint("TOPLEFT")
        bar.value = Theme.text(bar, "meta", Theme.colors.secondary)
        bar.value:SetPoint("TOPRIGHT")
        bar.value:SetJustifyH("RIGHT")
        bar.track = Theme.rectangle(bar, Theme.hex("#26342D"), "BORDER")
        bar.track:SetPoint("BOTTOMLEFT")
        bar.track:SetPoint("BOTTOMRIGHT")
        bar.track:SetHeight(7)
        bar.fill = Theme.rectangle(bar, index == 1 and Theme.colors.gold or Theme.colors.success, "ARTWORK")
        bar.fill:SetPoint("BOTTOMLEFT")
        bar.fill:SetHeight(7)
        bar:Hide()
        self.bannerBars[index] = bar
    end
    -- Guidami follows whatever profession the page shows.
    self.guideToggle = Theme.button(header, L.farmToggleOff, 160, 34, function()
        self:setGuidamiActive(not self.farmingEnabled, true)
    end, true)
    if type(self.guideToggle.label) == "table" then
        self.guideToggle.label:SetJustifyH("CENTER")
    end
    self.guideToggle:Hide()
    self.back = Theme.button(header, L.professionBack, 128, 28, function()
        self.selectedSkill, self.showRecipe, self.threadUseAuction = nil, nil, nil
        self.inspectedStage = nil
        self.materialPlan.selection, self.materialPlan.shown = {}, nil
        self.scroll:SetVerticalScroll(0)
        self:refresh(true)
    end)
    styled(self.back, "secondary", true)
    self.back:SetPoint("RIGHT", -12, 0)
    local legacyGuide = CreateFrame("Frame", nil, guide)
    legacyGuide:SetAllPoints(guide)
    self.legacyGuide = legacyGuide
    guide = legacyGuide
    self.routeNav = CreateFrame("Frame", nil, guide)
    self.routeNav:Hide()
    self.routeCaption = wrapped(self.routeNav, "GameFontHighlightSmall", Theme.colors.muted, 4)
    self.routeCaption:SetPoint("TOPLEFT", 4, -34)
    self.routeCaption:SetPoint("TOPRIGHT", -8, -34)
    local function inspect(index)
        self.inspectedStage = index
        self.scroll:SetVerticalScroll(0)
        self:refresh(true)
    end
    self.routeButtons = {
        Theme.button(self.routeNav, L.rewardLeatherRoutePrevious, 100, 26, function()
            inspect(self.route.index - 1)
        end),
        Theme.button(self.routeNav, L.rewardLeatherRouteCurrent, 100, 26, function()
            inspect(nil)
        end),
        Theme.button(self.routeNav, L.rewardLeatherRouteNext, 100, 26, function()
            inspect(self.route.index + 1)
        end),
    }
    for _, control in ipairs(self.routeButtons) do
        styled(control, "secondary", true)
    end
    local planFrame = CreateFrame("Frame", nil, content)
    planFrame:SetAllPoints(content)
    planFrame:Hide()
    local planHeader = CreateFrame("Frame", nil, planFrame)
    local plan = {
        frame = planFrame,
        header = planHeader,
        rows = {},
        selection = {},
        title = titleStyle(wrapped(planHeader, "GameFontNormalLarge", Theme.colors.gold, 114)),
        summary = wrapped(planFrame, "GameFontHighlight", Theme.colors.text, 4),
    }
    self.materialPlan = plan
    plan.back = Theme.button(planHeader, L.calendarBack, 102, 28, function()
        plan.shown = nil
        self.scroll:SetVerticalScroll(0)
        self:refresh(true)
        self.scroll:SetVerticalScroll(
            math.min(plan.guideScroll, math.max(0, self.content:GetHeight() - self.scroll:GetHeight()))
        )
    end)
    styled(plan.back, "secondary", true)
    plan.back:SetPoint("TOPLEFT")
    self.openMaterialPlan = Theme.button(guide, L.rewardLeatherMaterialPlan, 280, 28, function()
        plan.guideScroll = self.scroll:GetVerticalScroll()
        plan.shown = true
        self.scroll:SetVerticalScroll(0)
        self:refresh(true)
    end)
    styled(self.openMaterialPlan, "secondary", true)
    self.openMaterialPlan:Hide()
    local step = stepCard(Theme.plate(guide))
    self.step = step
    local caption = titleStyle(wrapped(step, "GameFontNormalLarge", Theme.colors.gold, 12))
    self.stepCaption = caption
    caption:SetText(L.rewardProfessionNextStep)
    caption:SetPoint("TOPLEFT", 12, -9)
    self.progressTrack = Theme.plate(guide)
    self.progressFill = Theme.rectangle(self.progressTrack, Theme.colors.gold, "ARTWORK")
    self.progressFill:SetPoint("TOPLEFT", 1, -1)
    self.progressFill:SetHeight(6)
    self.recipeRow = itemRow(guide)
    self.recipeRow.label:SetFontObject("GameFontNormalLarge")
    self.nativeRecipe = Theme.button(guide, L.rewardGuardianOpenNative, 220, 28, function()
        self:openGuardianRecipe()
    end)
    styled(self.nativeRecipe, "primary", true)
    self.nativeRecipeStatus = wrapped(guide, "GameFontHighlightSmall", Theme.colors.muted, 4)
    self.nativeRecipe:Hide()
    self.nativeRecipeStatus:Hide()
    self.patternRow = itemRow(guide)
    self.reagentTitle = titleStyle(wrapped(guide, "GameFontNormal", Theme.colors.gold, 4))
    for i = 1, 6 do
        self.reagentRows[i] = itemRow(guide)
    end
    self.merchantSources = wrapped(guide, "GameFontHighlight", Theme.colors.text, 4)
    self.gatheringSources = wrapped(guide, "GameFontHighlight", Theme.colors.text, 4)
    self.merchantSources:Hide()
    self.gatheringSources:Hide()
    self.destination = wrapped(guide, "GameFontHighlightSmall", Theme.colors.muted, 4)
    self.gather = Theme.button(guide, L.gatherMapOpen, 170, 28, function()
        if self.pane:IsVisible() and self.gatherTarget and self.openGathering then
            self.openGathering(self.gatherTarget)
        end
    end)
    styled(self.gather, "primary", true)
    self.gather:Hide()
    self.openMap = Theme.button(guide, L.rewardProfessionOpenMap, 142, 28, function()
        if self.pane:IsVisible() and self.mapID then
            addon.WorldMap.open(self.core.platform, self.mapID)
        end
    end)
    styled(self.openMap, "primary", true)
    self.trainerMap = Theme.button(guide, L.experienceZoneMap, 170, 28, function()
        if self.pane:IsVisible() then
            showTrainer(self.core, self.trainerSource)
        end
    end)
    styled(self.trainerMap, "secondary", true)
    self.trainerMap:Hide()
    local body = Theme.label(step, "GameFontHighlight", Theme.colors.text)
    Theme.font(body, "body")
    body:SetPoint("TOPLEFT", 12, -34)
    body:SetPoint("TOPRIGHT", -12, -34)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    self.threadChoice = Theme.button(guide, L.rewardThreadChooseAuction, 200, 26, function()
        local hint = self.threadHint
        local activities = self.core.activities
        if not hint then
            return
        end
        if
            self.owner ~= self.core.character
            or not professionCaptures(activities, self.owner)
            or professionCaptures(activities, self.owner)[self.selectedSkill] ~= self.capture
            or self.bags ~= (self.core.upgrades.bagRevision or 0)
        then
            hint.lines[hint.index] = ""
            Theme.setText(self.body, table.concat(hint.lines, "\n"))
            self.threadHint = nil
            self.threadChoice:Hide()
            self:layout()
            return
        end
        self.threadUseAuction = not self.threadUseAuction
        hint.lines[hint.index] = materialLines(self, hint.materials)
        Theme.setText(self.body, table.concat(hint.lines, "\n"))
        self:layout()
    end)
    styled(self.threadChoice, "secondary", true)
    self.threadChoice:Hide()
    local details = Theme.button(guide, L.rewardProfessionMaterialCheck, 200, 26, function()
        self.showRecipe = not self.showRecipe
        self:refresh(true)
    end)
    styled(details, "secondary", true)
    local materials = Theme.label(guide, "GameFontHighlight", Theme.colors.muted)
    materials:SetJustifyH("LEFT")
    materials:SetWordWrap(true)
    self.body, self.details, self.materials = body, details, materials
    pane:HookScript("OnHide", function()
        self:closeFarmingMap()
    end)
    scroll:HookScript("OnSizeChanged", function(_, width)
        self:layout(width)
    end)
    scroll:HookScript("OnScrollRangeChanged", function()
        self:updateScroll()
    end)
    return self
end

local function setCardRank(rank, profession, named)
    local text = skillRank(profession)
    Theme.setText(rank.label, named and ("%s · %s"):format(skillName(profession), text) or text)
    rank.fraction = text ~= L.rewardProfessionSkillUnknown and profession.rank / profession.maximum or nil
    rank.label:Show()
    rank.track:SetShown(rank.fraction ~= nil)
    rank.fill:SetShown(rank.fraction ~= nil and rank.fraction > 0)
end

function View:updateChoiceStates()
    for i, card in ipairs(self.tabs) do
        local focused = i == self.choiceFocus or card.hovered == true
        local lastOpened = card.skillID ~= nil and card.skillID == self.lastOpenedSkill
        card.marker:SetShown(focused or lastOpened)
        Theme.setText(card.marker, focused and "›" or "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t")
        card.focusLine:SetShown(focused)
    end
end

-- Opens the guide of one profession, as Home profession tiles do.
function View:showSkill(id)
    if not addon.isInteger(id, 1, 100000) then
        return
    end
    if self.owner ~= self.core.character or self.guild ~= self.core.guild then
        -- A first refresh resets the selection for a new character.
        self:refresh(true)
    end
    self.selectedSkill, self.lastOpenedSkill = id, id
    self.inspectedStage = nil
    self.materialPlan.selection, self.materialPlan.shown = {}, nil
    self.showRecipe, self.threadUseAuction = nil, nil
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

function View:chooseByKey(key)
    local platform = self.core.platform
    local api = platform.api
    if platform:read(api.InCombatLockdown) ~= false then
        return
    end
    local keys = self.choiceKeys
    keys:SetPropagateKeyboardInput(true)
    if platform:read(api.GetCurrentKeyBoardFocus) then
        return
    end
    local count = #(self.skills or {})
    local index = self.choiceFocus
    if key == "TAB" and count > 0 then
        keys:SetPropagateKeyboardInput(false)
        local reverse = platform:read(api.IsShiftKeyDown)
        index = index and ((index - 1 + (reverse and -1 or 1)) % count + 1) or (reverse and count or 1)
        self.choiceFocus = index
        self:updateChoiceStates()
        local card = self.tabs[index]
        local top = self.scroll:GetVerticalScroll()
        local height = self.scroll:GetHeight()
        if card.top < top or card.bottom > top + height then
            self.scroll:SetVerticalScroll(math.min(card.top, math.max(0, card.bottom - height)))
        end
    elseif (key == "ENTER" or key == "NUMPADENTER") and index and self.tabs[index]:IsShown() then
        keys:SetPropagateKeyboardInput(false)
        self.tabs[index]:Click()
    end
end

-- Sends the rank steps of a Pesca e Cucina step to the player's city.
local function localUnlocks(step, capital)
    local model = addon.RewardRecipeMaterials
    model.localProgress(step.unlock, 185, capital)
    model.localProgress(step.fishingUnlock, 356, capital)
    return step
end

-- One line per profession card: the next step of its guide, and a chip
-- for guided paths and ready rank-ups. Nothing is asserted beyond the
-- progress model: unknown ranks or routes keep the line empty.
local function nextStepLine(core, profile, faction, level, skill, capital, capture)
    local platform, next = core.platform, L.professionNext
    if skill.id == "combined" then
        local shared = { "gold", L.professionChips.shared }
        -- The overview never reads live stock: the stage comes from ranks and recipes.
        local step = addon.RewardRecipeMaterials.combinedStep(profile, faction, level, function()
            return nil
        end)
        localUnlocks(step, capital)
        -- Only a reading of the recipes can prefer another one.
        local _, other
        if capture then
            _, other = Choice.combined(core, profile, faction, level, capture, function(id)
                return bagCount(platform, id)
            end)
        end
        if other then
            return (other.learn and next.learn or next.craft):format(
                addon.Widgets.display(Names.recipe(other.recipe.name))
            ),
                shared
        end
        local stage = step.stage
        if stage and stage.batch and stage.batch.name then
            return next.craft:format(addon.Widgets.display(Names.recipe(stage.batch.name))), shared
        elseif step.state == "cap" and step.unlock and step.unlock.trainer then
            return next.rank:format(Names.npc(step.unlock.trainer)), shared
        end
        return next.combined, shared
    end
    local progress = addon.RewardRecipeMaterials.localProgress(
        addon.RewardRecipeMaterials.progress(profile, faction, level, skill.id),
        skill.id,
        capital
    )
    local state = progress.state
    local zone = destinationName(platform, progress.map)
    zone = zone and addon.Widgets.display(zone)
    local chip = skill.farmingSkinning and { "gold", L.professionChips.guided } or nil
    local craft = (state == "craft" or state == "cookingPractice" or state == "firstAidStarter")
        and Choice.summary(core, skill, faction, profile, progress, capture)
    if progress.route then
        chip = { "gold", L.professionChips.route }
    end
    if state == "complete" then
        return next.complete, { "green", L.professionChips.complete }
    elseif state == "disenchant" then
        return next.disenchant, chip
    elseif craft then
        return (craft.learn and next.learn or next.craft):format(
            addon.Widgets.display(Names.recipe(craft.name))
        ),
            chip
    elseif state == "gather" and progress.npc then
        local creature = Names.npc(progress.npc, true)
        return zone and next.gather:format(creature, zone) or creature, chip
    elseif (state == "gatherLevel" or state == "level") and progress.requirement then
        return next.level:format(progress.requirement), chip
    elseif state == "skill" and progress.requirement then
        return next.skill:format(progress.requirement), chip
    elseif (state == "trainer" or state == "book" or state == "quest") and progress.trainer then
        local where = zone and ("%s · %s"):format(Names.npc(progress.trainer), zone)
            or Names.npc(progress.trainer)
        return next.rank:format(where), chip or { "gold", L.professionChips.rank }
    elseif state == "fishingPractice" and zone then
        return next.fish:format(zone), chip
    elseif state == "miningGather" and progress.miningHint then
        return L[progress.miningHint], chip
    end
    local gather = (skill.id == 182 or skill.id == 186 or skill.id == 393)
        and addon.GatheringAdvisor.zone(core, skill.id, skill.rank)
    local area = gather and destinationName(platform, gather)
    if area then
        return next.gatherZone:format(addon.Widgets.display(area)), chip
    end
    if addon.isInteger(skill.rank, 0, 65535) and addon.isInteger(skill.maximum, 1, 65535) then
        return skill.rank < skill.maximum and next.raise:format(skill.maximum) or next.cap, chip
    end
    return nil, chip
end

function View:summarizeSkills(skills, profile, faction, level)
    local captures = professionCaptures(self.core.activities, self.core.character)
    for _, skill in ipairs(skills) do
        local ok, line, chip = pcall(
            nextStepLine,
            self.core,
            profile,
            faction,
            level,
            skill,
            self.capital,
            captures and captures[skill.id == "combined" and 185 or skill.id]
        )
        skill.nextLine, skill.chip = ok and line or nil, ok and chip or nil
    end
end

function View:presentSkills(skills)
    local choosing = not self.selectedSkill and #skills > 0
    self.choiceKeys:SetShown(choosing)
    local platform = self.core.platform
    local keyboard = choosing and platform:read(platform.api.InCombatLockdown) == false
    self.choiceKeys:EnableKeyboard(keyboard)
    if keyboard then
        self.choiceKeys:SetPropagateKeyboardInput(true)
    end
    if not choosing or (self.choiceFocus and self.choiceFocus > #skills) then
        self.choiceFocus = nil
    end
    for index, skill in ipairs(skills) do
        local card = self.tabs[index]
        if not card then
            card = Theme.surface(self.content, function(button)
                self.selectedSkill, self.lastOpenedSkill = button.skillID, button.skillID
                self.inspectedStage = nil
                self.materialPlan.selection, self.materialPlan.shown = {}, nil
                self.showRecipe, self.threadUseAuction = nil, nil
                self.scroll:SetVerticalScroll(0)
                self:refresh(true)
            end)
            -- The picture of the profession on top, under its name.
            card.band = addon.PageParts.band(card, self.core, cardBand)
            card.band:SetPoint("TOPLEFT")
            card.band:SetPoint("TOPRIGHT")
            Theme.showOutline(card.band.edges, false)
            Theme.line(card.band.top, "BOTTOM", Theme.colors.frame)
            Theme.outline(card, Theme.colors.panelEdge, 1, 0, "ARTWORK")
            card.tile = Art.iconTile(card.band.top, 40)
            card.tile:SetPoint("LEFT", 14, 0)
            card.icon = card.tile.icon
            card.label =
                titleStyle(wrapped(card.band.top, "GameFontNormalLarge", Theme.colors.goldBright, 66))
            card.label:SetJustifyV("MIDDLE")
            card.chip = Theme.chip(card, "gold", "")
            card.chip:SetPoint("BOTTOMRIGHT", -12, 9)
            card.chip:Hide()
            card.marker = Theme.label(card.band.top, "GameFontNormalLarge", Theme.colors.gold)
            card.marker:SetPoint("TOPRIGHT", -12, -10)
            card.nextStep = Theme.text(card, "meta", Theme.colors.mint)
            card.nextStep:SetWordWrap(false)
            card.focusLine = Theme.rectangle(card, Theme.colors.gold, "OVERLAY")
            card.focusLine:SetPoint("TOPLEFT")
            card.focusLine:SetPoint("BOTTOMLEFT")
            card.focusLine:SetWidth(3)
            card.ranks = {}
            for row = 1, 2 do
                local label = wrapped(card, "GameFontHighlight", Theme.colors.text, 16)
                Theme.font(label, "meta")
                label:SetTextColor(unpack(Theme.colors.secondary))
                local track = Theme.rectangle(card, Theme.hex("#26342D"), "BORDER")
                track:SetHeight(7)
                local fill =
                    Theme.rectangle(card, row == 1 and Theme.colors.gold or Theme.colors.success, "ARTWORK")
                fill:SetPoint("TOPLEFT", track, "TOPLEFT")
                fill:SetHeight(7)
                card.ranks[row] = { label = label, track = track, fill = fill }
            end
            card:SetScript("OnEnter", function(button)
                button.hovered = true
                self:updateChoiceStates()
            end)
            card:SetScript("OnLeave", function(button)
                button.hovered = nil
                self:updateChoiceStates()
            end)
            card:HookScript("OnHide", function(button)
                button.hovered = nil
            end)
            self.tabs[index] = card
        end
        local combined = skill.id == "combined"
        card.skillID = skill.id
        local line = combined and 356 or skill.id
        card.icon:SetTexture(professionArt[line] or 134400)
        card.band:show(Art.professionPicture(line))
        Theme.setText(
            card.label,
            combined and L.rewardProfessionCombinedChoice
                or skill.farmingSkinning and L.farmLeatherworkingCombined
                or skillName(skill)
        )
        setCardRank(card.ranks[1], combined and skill.fishing or skill, combined or skill.farmingSkinning)
        if combined then
            setCardRank(card.ranks[2], skill.cooking, true)
        elseif skill.farmingSkinning then
            setCardRank(card.ranks[2], skill.farmingSkinning, true)
        else
            local extra = card.ranks[2]
            extra.label:Hide()
            extra.track:Hide()
            extra.fill:Hide()
        end
        -- The next step and a chip for guided paths (computed in refresh).
        card.nextStep:SetShown(skill.nextLine ~= nil)
        Theme.setText(card.nextStep, skill.nextLine or "")
        card.chip:SetShown(skill.chip ~= nil)
        if skill.chip then
            Theme.setChip(card.chip, skill.chip[1], skill.chip[2])
        end
        card:SetShown(choosing)
    end
    for index = #skills + 1, #self.tabs do
        self.tabs[index].skillID = nil
        self.tabs[index]:Hide()
    end
    self:updateChoiceStates()
end

local batchColumns = { "rewardCraftBatchTotal", "rewardCraftBatchBags", "rewardCraftBatchMissing" }

local function batchColumnsFor(row)
    if type(row.batchColumns) ~= "table" then
        row.batchColumns = {}
        for index = 1, #batchColumns do
            local primary = index == 3
            local label = Theme.label(
                row,
                primary and "GameFontHighlight" or "GameFontHighlightSmall",
                primary and Theme.colors.gold or Theme.colors.muted
            )
            label:SetWidth(primary and 84 or 60)
            label:SetJustifyH("CENTER")
            row.batchColumns[index] = label
        end
    end
    return row.batchColumns
end

-- Unit price of a reagent, and the units on sale when they are fewer than
-- the missing ones. Nil without a price.
function View:priceText(id, missing)
    local prices = self.core.prices
    local unit = prices and prices:unit(id)
    if not unit then
        return nil
    end
    local text = (unit.source == "vendor" and L.priceEachVendor or L.priceEach):format(
        prices:money(unit.price)
    )
    if missing and unit.quantity and unit.quantity < missing then
        text = text .. " · " .. L.priceListed:format(unit.quantity)
    end
    return text
end

-- How and where to gather a material, as { text, map, zone }; nil when nothing
-- documents a place for the Horde.
function View:materialPlace(item)
    local places, core = addon.GatheringPlaces, self.core
    local platform = core.platform
    if not places or platform:read(platform.api.UnitFactionGroup, "player") ~= "Horde" then
        return nil
    end
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions
    local skills = {}
    for _, row in ipairs(professions and professions.values or {}) do
        skills[row.id] = row.rank
    end
    local member = core.roster and core.roster.members[core.character]
    local place = places.material(item, member and member.level, skills, core.fieldData)
    place = addon.GatheringAdvisor.material(core, item, place)
    local zones, first = {}, nil
    for _, map in ipairs(place and place.maps or {}) do
        local zone = destinationName(platform, map)
        if zone then
            zones[#zones + 1], first = addon.Widgets.display(zone), first or map
        end
    end
    if not zones[1] then
        return nil
    end
    local how
    if place.kind == "kill" or place.kind == "skin" then
        how = L.gatherHow[place.kind]:format(Names.npc(place.name, true), place.low, place.high)
    elseif place.kind == "ore" then
        how = L.gatherHow.ore:format(addon.Widgets.display(place.name))
    else
        how = L.gatherHow[place.kind]
    end
    return {
        text = L.gatherWhere:format(itemLabel(platform, item), how, table.concat(zones, L.gatherOr)),
        map = first,
        zone = zones[1],
    }
end

-- What "Dove farmare" opens on for a material; nil when no place on the map
-- gives it.
local function gatherRequest(item, map)
    local skill, from = addon.GatheringAdvisor.source(item)
    return skill and { skill = skill, item = from, map = map } or nil
end

-- The button of the page: for a gathering profession its best zones, for the
-- others those of the first missing material that has places on the map.
function View:presentGather(selected, result, gathers)
    local advisor, request = addon.GatheringAdvisor, nil
    if advisor.skills[selected.id] then
        request = { skill = selected.id }
    end
    local plan = not request and result and result.plan
    for _, row in ipairs(plan and plan.missing or {}) do
        local place = result.places[row[1]]
        request = request or place and gatherRequest(row[1], place.map)
    end
    self.gatherTarget = request and advisor.available(self.core, request) and request or nil
    self.gather:SetShown(self.openGathering ~= nil and self.gatherTarget ~= nil)
    -- "Dove farmare" has its own way to the map of the zone.
    if self.gather:IsShown() and gathers then
        self.openMap:Hide()
    end
end

-- What is left to do for the batch of a page (ProfessionChoice.plan), kept in
-- the result. Nil without prices to compare.
function View:batchPlan(result, skillID)
    local prices, platform = self.core.prices, self.core.platform
    if not prices or not result or not result.reagents or not result.reagents[1] then
        return nil
    end
    result.places = {}
    result.plan = Choice.plan(prices, skillID, Choice.rows(result), result.craftCount or 1, function(id)
        return bagCount(platform, id)
    end, function(id)
        result.places[id] = self:materialPlace(id)
        return result.places[id]
    end)
    return result.plan
end

-- Where to gather what is missing for the batch, zone and creature, and what
-- to make instead of buying it.
function View:addPlaceLines(lines, result, skillID)
    local plan = self:batchPlan(result, skillID)
    for _, row in ipairs(plan and plan.made or {}) do
        lines[#lines + 1] = (row.make.swap and L.makeSwap or L.makeYourself):format(
            row.quantity,
            itemLabel(self.core.platform, row.item)
        )
    end
    for _, row in ipairs(plan and plan.missing or {}) do
        local place = result.places[row[1]] or self:materialPlace(row[1])
        if place then
            lines[#lines + 1] = place.text
        end
    end
end

-- What is left to buy for the batch (one craft without a count) and why this
-- recipe (ProfessionChoice.line). Adds its lines to `lines`.
function View:addPriceLines(lines, result, choice)
    local prices = self.core.prices
    if not prices or not result or not result.reagents or #result.reagents == 0 then
        return
    end
    local cost
    if result.plan then
        local missing = {}
        for index, row in ipairs(result.plan.missing) do
            missing[index] = { id = row[1], need = row[2] }
        end
        cost = prices:cost(missing, 1)
    else
        cost = prices:cost(result.reagents, result.craftCount or 1)
    end
    for _, line in ipairs(prices:costLines(cost) or {}) do
        lines[#lines + 1] = line
    end
    lines[#lines + 1] = Choice.line(prices, choice)
end

function View:presentEvidence(progress, result, recipes)
    local platform = self.core.platform
    self.evidence = { progress = progress, result = result }
    local skill = progress.skill
    local valid = skill
        and addon.isInteger(skill.maximum, 1, 100000)
        and addon.isInteger(skill.rank, 0, skill.maximum)
    self.progressTrack:SetShown(valid == true)
    self.progressRatio = valid and skill.rank / skill.maximum or 0
    local observed = result and result.recipe
    local suggestion = observed or progress.recipe
    local group = suggestion and skill and recipes and recipes[skill.id]
    local historical = not observed and group and group.values and group.values[suggestion.id]
    local output = observed and observed.item or historical and historical.output and historical.output.item
    local creations = result and addon.isInteger(result.craftCount, 1, 65535) and result.craftCount
    -- A recipe just read whose number of crafts nobody knows: one at a time.
    local single = not creations and observed ~= nil
    self.batch = suggestion ~= nil and (not not creations or skill ~= nil and skill.id == 165)
    self.step:SetShown(true)
    Theme.setText(
        self.stepCaption,
        self.batch and not prominentStep[self.selectedSkill] and L.rewardCraftBatchDetails
            or L.rewardProfessionNextStep
    )
    self.recipeRow.itemIcon:SetSize(48, 48)
    self.recipeRow.label:SetPoint("TOPLEFT", 60, -4)
    local planned = progress.recipe
    local pattern = planned and suggestion and planned.id == suggestion.id and planned.pattern
    if (progress.state == "cookingPractice" or progress.state == "firstAidStarter") and observed then
        pattern = nil
    end
    self.patternRow:SetShown(pattern ~= nil and pattern ~= false)
    addon.Widgets.setItem(self.patternRow, pattern)
    if pattern then
        local name = addon.NameCatalog.itemName(platform, pattern)
        Theme.setText(
            self.patternRow.label,
            name and addon.Widgets.display(name)
                or L.rewardProfessionPattern:format(addon.Widgets.display(Names.recipe(suggestion.name)))
        )
    end
    self.recipeRow:SetShown(suggestion ~= nil)
    addon.Widgets.setItem(self.recipeRow, output)
    local icon = self.recipeRow.itemIcon
    if suggestion and not output then
        local api = platform.api
        icon:SetTexture(
            platform:read(api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture, suggestion.id)
                or 134400
        )
        icon:Show()
    end
    if suggestion then
        local caption = historical and L.rewardProfessionHistorical or L.rewardProfessionRecipe
        if self.batch then
            local count = creations and L.rewardCraftBatchCount:format(result.target, creations)
                or single and L.rewardCraftOrangeSingle
                or L.rewardCraftBatchUnknown
            if creations and result.orangeSingleCraft then
                count = L.rewardCraftOrangeSingle
            elseif creations and not result.estimatedCraftCount then
                count = count .. L.rewardCraftBatchSkillGain:format(creations)
            end
            if self.combined then
                count = L.rewardProfessionCombinedBatch:format(count)
            end
            local text = addon.Widgets.display(Names.recipe(suggestion.name)) .. "\n" .. count
            local minimum, maximum = suggestion.outputMinimum, suggestion.outputMaximum
            if
                addon.isInteger(minimum, 1, 65535)
                and addon.isInteger(maximum, minimum, 65535)
                and maximum > 1
            then
                text = text
                    .. "\n"
                    .. (
                        minimum == maximum and L.rewardCraftBatchYield:format(maximum)
                        or L.rewardCraftBatchYieldRange:format(minimum, maximum)
                    )
            end
            Theme.setText(self.recipeRow.label, text)
        else
            Theme.setText(
                self.recipeRow.label,
                caption:format(addon.Widgets.display(Names.recipe(suggestion.name)))
            )
        end
    end
    local savedMaterials = historical and historical.output and historical.output.materials
    local reagents = result and result.reagents or {}
    if savedMaterials then
        for _, slot in ipairs(savedMaterials) do
            local option = type(slot.options) == "table" and #slot.options == 1 and slot.options[1]
            if
                option
                and not option.currency
                and addon.Profile.id(option.id)
                and addon.isInteger(slot.quantity, 1, 100000)
            then
                reagents[#reagents + 1] = { id = option.id, need = slot.quantity }
            end
        end
    end
    self.reagentTitle:SetShown(self.batch or #reagents > 0)
    Theme.setText(
        self.reagentTitle,
        savedMaterials and L.rewardProfessionHistoricalReagents or L.rewardProfessionReagents
    )
    if self.batch then
        Theme.setText(
            self.reagentTitle,
            creations
                    and #reagents > 0
                    and (result.orangeSingleCraft and L.rewardCraftOrangeSingleMaterials or L.rewardCraftBatchMaterials)
                or single and #reagents > 0 and L.rewardCraftOrangeSingleMaterials
                or L.rewardCraftBatchMaterialsUnknown
        )
    end
    for index, row in ipairs(self.reagentRows) do
        local stock = reagents[index]
        row:SetShown(stock ~= nil)
        addon.Widgets.setItem(row, stock and stock.id)
        if type(row.batchColumns) == "table" then
            for _, column in ipairs(row.batchColumns) do
                column:Hide()
            end
        end
        row.label:SetPoint("TOPRIGHT", self.batch and -215 or -8, -4)
        if stock then
            local name = addon.NameCatalog.itemName(platform, stock.id)
                or View.materialName(stock.id)
                or self.combined and L.rewardProfessionCombinedFishNames[stock.id]
                or "#" .. stock.id
            local counts = stock.have == nil and L.rewardProfessionReagentUnknown:format(stock.need)
                or L.rewardProfessionReagentStock:format(
                    stock.need,
                    stock.have,
                    math.max(0, stock.need - stock.have)
                )
            if self.batch then
                local crafts = creations or single and 1
                local total = crafts and stock.need * crafts
                local values = {
                    total or false,
                    stock.have or false,
                    total and stock.have and math.max(0, total - stock.have) or false,
                }
                local price = self:priceText(stock.id, type(values[3]) == "number" and values[3] or nil)
                Theme.setText(row.label, addon.Widgets.display(name) .. (price and "\n" .. price or ""))
                for i, column in ipairs(batchColumnsFor(row)) do
                    -- What was not read has no column: the title says how to read it.
                    Theme.setText(column, values[i] and L[batchColumns[i]] .. "\n" .. values[i] or "")
                    column:SetShown(values[i] ~= false)
                end
            else
                local price = self:priceText(stock.id)
                counts = price and counts .. " · " .. price or counts
                Theme.setText(row.label, addon.Widgets.display(name) .. "\n" .. counts)
            end
        end
    end
    self.mapID = progress.map
    if (progress.state == "cookingPractice" or progress.state == "firstAidStarter") and observed then
        self.mapID = nil
    end
    local zone = destinationName(platform, self.mapID)
    self.destination:SetShown(zone ~= nil)
    if zone then
        Theme.setText(self.destination, L.rewardProfessionSource .. " · " .. zone)
    end
    local canOpen = addon.WorldMap.available(platform)
    -- A step naming an NPC (rank trainer, book or quest giver, the First Aid
    -- vendor and doctor) gets "Mostra sulla mappa" instead of "Apri mappa".
    local rankStep = progress.state == "trainer" or progress.state == "book" or progress.state == "quest"
    -- Coordinates only on an actionable rank step; otherwise the zone alone.
    local source = trainerSource(rankStep and progress.source, self.mapID, progress.trainer)
    self.trainerSource = canOpen and self.mapID and source or nil
    self.trainerMap:SetShown(self.trainerSource ~= nil)
    self.openMap:SetShown(self.mapID ~= nil and canOpen and not self.trainerSource)
end

local function combinedArtisan(unlock)
    local quest = unlock and unlock.source and unlock.source.quest
    if quest ~= 6610 and quest ~= 6607 then
        return
    end
    if unlock.state == "levelUnknown" then
        return L.rewardProfessionCombinedArtisanLevelUnknown
    end
    if unlock.state == "level" then
        return quest == 6610 and L.rewardProfessionCombinedArtisanCookingLocked
            or L.rewardProfessionCombinedArtisanFishingLocked
    end
    if unlock.state == "quest" then
        return quest == 6610 and L.rewardProfessionCombinedArtisanCooking
            or L.rewardProfessionCombinedArtisanFishing
    end
end

function View:presentCombined(result, choice)
    local state, stage = result.state, result.stage
    local message
    if stage then
        local name = addon.NameCatalog.itemName(self.core.platform, stage.raw)
            or L.rewardProfessionCombinedFishNames[stage.raw]
        if state == "verifyRecipe" then
            message = stage.vendor and L.rewardProfessionCombinedRecipe:format(Names.npc(stage.vendor))
                or L.rewardProfessionCombinedRecipeUnknownVendor
            if stage.vendorLocation then
                message = message .. " " .. L[stage.vendorLocation] .. "."
            end
        elseif state == "learn" then
            message = L.rewardProfessionCombinedLearn
        elseif state == "fish" then
            message = L.rewardProfessionCombinedFish:format(addon.Widgets.display(name), L[stage.location])
            if stage.fishingMinimum then
                message = message
                    .. "\n"
                    .. L.rewardProfessionCombinedFishingThresholds:format(
                        stage.fishingMinimum,
                        stage.fishingNoEscape
                    )
            end
        elseif state == "fishingSkill" then
            message = L.rewardProfessionCombinedFishingSkill:format(stage.fishingMinimum)
        elseif state == "fishingUnknown" then
            message = L.rewardProfessionCombinedFishingUnknown
        elseif state == "bridgeCook" then
            message = L.rewardProfessionCombinedBridge:format(addon.Widgets.display(name))
        elseif state == "cook" then
            message = L.rewardProfessionCombinedCook:format(addon.Widgets.display(name))
        else
            message = L.rewardProfessionCombinedStock:format(addon.Widgets.display(name))
        end
        if result.fishingUnlock then
            message = message
                .. "\n"
                .. (combinedArtisan(result.fishingUnlock) or L.rewardProfessionCombinedFishingCap)
        end
        message = message .. "\n" .. L.rewardProfessionCombinedFire
        local lines = { message }
        self:addPriceLines(lines, result.craft, choice)
        message = table.concat(lines, "\n")
    elseif state == "cap" then
        message = L.rewardProfessionCombinedCap
        if result.fishingHint then
            message = L[result.fishingHint] .. "\n" .. message
        end
        local artisan = combinedArtisan(result.unlock)
        if artisan then
            message = message .. "\n" .. artisan
        elseif result.unlock.state == "trainer" then
            message = message
                .. "\n"
                .. L.rewardProfessionCombinedTrain:format(Names.npc(result.unlock.trainer))
        elseif result.unlock.book then
            local book = result.unlock.book
            local hint = addon.isInteger(result.bookCount, 1, 100000)
                    and L.rewardProfessionCombinedBookOwned:format(book.item)
                or L.rewardProfessionCombinedBookCheck:format(book.item, Names.npc(book.npc))
            message = message .. "\n" .. hint
        end
        local fishingArtisan = combinedArtisan(result.fishingUnlock)
        if fishingArtisan then
            message = message .. "\n" .. fishingArtisan
        end
    elseif state == "outside" then
        message = L.rewardProfessionCombinedOutside
    elseif state == "unknown" then
        message = L.rewardProfessionCombinedUnknown
    else
        message = L.rewardProfessionCombinedUnavailable
    end
    Theme.setText(self.body, message)
    local unlock = state == "cap" and result.unlock
    if unlock and (unlock.state == "trainer" or unlock.state == "book" or unlock.state == "quest") then
        -- The Cooking rank NPC: "Mostra sulla mappa" with its waypoint.
        self:presentEvidence(
            { map = unlock.map, source = unlock.source, state = unlock.state, trainer = unlock.trainer },
            result.craft
        )
    else
        self:presentEvidence({ map = result.map }, result.craft)
    end
    self.evidence.combined = result
    if stage and (state == "verifyRecipe" or state == "learn") then
        local name = addon.NameCatalog.itemName(self.core.platform, stage.recipe)
            or L.rewardProfessionRecipe:format(Names.recipe(stage.batch.name))
        addon.Widgets.setItem(self.recipeRow, stage.recipe)
        Theme.setText(self.recipeRow.label, addon.Widgets.display(name))
        self.recipeRow:Show()
    end
    self.details:Hide()
    self.materials:Hide()
    self:layout()
end

local function leatherItemIcon(platform, row, item, fallback)
    local api = platform.api
    local texture = platform:read(api.C_Item and api.C_Item.GetItemIconByID or api.GetItemIcon, item)
    row.itemIcon:SetTexture(texture or fallback or professionArt[165])
    row.itemIcon:Show()
    return texture
end

function View:requestLeatherItemIcon(row, item, fallback)
    local platform = self.core.platform
    local texture = leatherItemIcon(platform, row, item, fallback)
    local request = platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID
    if not texture and type(request) == "function" then
        self.previewRequests = self.previewRequests or {}
        if not self.previewRequests[item] then
            self.previewRequests[item] = true
            platform:read(request, item)
        end
    end
end

function View:previewItemInfoUpdated(item)
    if not item then
        return
    end
    if self.routeRequests and self.routeRequests[item] then
        -- Asked once: an item the client does not know keeps its number.
        self.routeRequests[item] = false
        if self.pane:IsVisible() then
            self:refresh(true)
        end
    end
    if item == self.previewItem then
        leatherItemIcon(self.core.platform, self.recipeRow, item)
    end
    local farm = self.farmingPanel
    if not farm or not farm.frame:IsShown() then
        return
    end
    if farm.action:IsShown() and item == farm.action.iconItem then
        leatherItemIcon(self.core.platform, farm.action, item)
        if self.farmingEnabled and self.guidamiChanged then
            self.guidamiChanged()
        end
    end
    for _, row in ipairs(farm.routeRows) do
        if row:IsShown() and row.iconItem == item then
            leatherItemIcon(self.core.platform, row, item, row.spellTexture)
        end
    end
end

local function leatherLearningSource(platform, route)
    local recipe, preview = route.recipe, route.preview
    local parts = { L.rewardLeatherLearnWhere, L.rewardLeatherLearnType[recipe.source] }
    local npc = preview and preview.npc or recipe.npc
    if npc then
        parts[#parts + 1] = Names.npc(npc)
    end
    local zone = preview and destinationName(platform, preview.map)
    if zone then
        parts[#parts + 1] = addon.Widgets.display(zone)
    end
    if preview and preview.minimum then
        parts[#parts + 1] = L.rewardLeatherLearnSkill:format(preview.minimum)
    end
    if recipe.pattern then
        parts[#parts + 1] = L.rewardLeatherLearnPattern:format(recipe.pattern)
    end
    return table.concat(parts, " · ")
end

function View:presentLeatherPreview(skill, recipes, route)
    local recipe, preview = route.recipe, route.preview
    local platform = self.core.platform
    local learned = recipeLearned(platform, recipes, 165, recipe.id)
    local lines = {}
    if skill.maximum <= route.minimum then
        lines[#lines + 1] = L.rewardLeatherRouteCap:format(skill.maximum)
    end
    if learned ~= true then
        lines[#lines + 1] = learned == false and L.rewardLeatherRouteUnlearned
            or L.rewardLeatherRouteUnobserved
        lines[#lines + 1] = leatherLearningSource(platform, route)
    end
    self:presentEvidence({ recipe = { id = recipe.id, name = recipe.name }, skill = skill })
    self.previewItem = preview and preview.item
    addon.Widgets.setItem(self.recipeRow, self.previewItem)
    if self.previewItem then
        self:requestLeatherItemIcon(self.recipeRow, self.previewItem)
    else
        self.recipeRow.itemIcon:SetTexture(professionArt[165])
        self.recipeRow.itemIcon:Show()
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.reagentTitle:Hide()
    self.step:SetShown(#lines > 0)
    self.details:Hide()
    local materials = {}
    for _, reagent in ipairs(preview and preview.materials or {}) do
        local id, quantity = unpack(reagent)
        local name = itemLabel(platform, id)
        materials[#materials + 1] = ("%s ×%d"):format(name, quantity)
    end
    self.materials:SetShown(#materials > 0)
    Theme.setText(
        self.materials,
        #materials > 0 and (L.rewardLeatherPreviewMaterials .. "\n" .. table.concat(materials, " · ")) or ""
    )
    self:layout()
end

local function routeStepName(row)
    return row.disenchant and L.professionRouteDisenchantStep or addon.Widgets.display(Names.recipe(row.name))
end

-- Where the recipe of a route step is learned: "Dove impararla · ...".
local function routeLearning(platform, step, place, price)
    local recipe = step.recipe
    local parts = { L.professionRouteLearnType[recipe.source] }
    if recipe.pattern then
        local pattern = addon.NameCatalog.itemName(platform, recipe.pattern)
        parts[#parts + 1] = pattern and addon.Widgets.display(pattern)
    end
    parts[#parts + 1] = place and Names.npc(place.npc)
    local zone = place and (destinationName(platform, place.map) or L.professionRoutePlaces[place.place])
    if zone then
        parts[#parts + 1] = addon.Widgets.display(zone)
    end
    if price then
        parts[#parts + 1] = price
    end
    local line = L.rewardLeatherLearnWhere .. " · " .. table.concat(parts, " · ")
    if place and place.note then
        line = line .. "\n" .. L.professionRouteNotes[place.note]
    end
    return line
end

-- A step of the leveling routes (ProfessionRoutes): what to craft, the
-- average materials still needed against the bags, where the recipe is
-- learned and the steps that follow.
function View:presentRoute(skill, step, recipes, stock)
    local platform, routes = self.core.platform, addon.ProfessionRoutes
    local inspecting = step.index ~= step.current
    local choice
    step, choice = Choice.routeStep(self.core.prices, skill, step, self.capture, stock)
    self.routeButtons[1]:SetEnabled(step.index > step.current)
    self.routeButtons[2]:SetEnabled(inspecting)
    self.routeButtons[3]:SetEnabled(step.index < step.last)
    Theme.setText(
        self.routeCaption,
        (inspecting and L.rewardLeatherRoutePreview or L.rewardLeatherRouteFollowing):format(
            step.index,
            step.last,
            step.minimum,
            step.target
        )
    )
    local lines, evidence, result = {}, { skill = skill }, nil
    if step.disenchant then
        lines[#lines + 1] = L.professionRouteDisenchant:format(step.target)
    else
        local recipe = step.recipe
        local learned = recipeLearned(platform, recipes, skill.id, recipe.id)
        if learned ~= true and recipe.source ~= "known" then
            local place = routes.learnAt(step, self.capital)
            lines[#lines + 1] = learned == false and L.rewardLeatherRouteUnlearned
                or L.rewardLeatherRouteUnobserved
            lines[#lines + 1] = routeLearning(platform, step, place, self:learningText(recipe))
            if place and place.map then
                evidence.state, evidence.source = "trainer", place
                evidence.map, evidence.trainer = place.map, place.npc
            end
        end
        result = { recipe = { id = recipe.id, name = recipe.name, item = recipe.item } }
        if step.remaining then
            result.target, result.craftCount, result.estimatedCraftCount = step.finish, step.remaining, true
        end
        result.reagents = {}
        for index, reagent in ipairs(step.materials) do
            local have = stock(reagent[1])
            result.reagents[index] = {
                id = reagent[1],
                need = reagent[2],
                have = addon.isInteger(have, 0, 10000000) and have or nil,
            }
        end
    end
    if skill.maximum <= step.minimum then
        table.insert(lines, 1, L.rewardLeatherRouteCap:format(skill.maximum))
    elseif skill.maximum < step.target then
        lines[#lines + 1] = L.professionRouteRank:format(skill.maximum)
    end
    if not inspecting and step.recipe and not step.advised then
        local live = addon.RewardRecipeMaterials.nextPoints(skill, self.capture, stock, step.recipe.id)
        local other = live and (live.state == "covered" and live.recipe or live.coveredAlternative)
        if other and other.id ~= step.recipe.id then
            lines[#lines + 1] =
                L.professionRouteCovered:format(addon.Widgets.display(Names.recipe(other.name)))
        end
    end
    self:addPlaceLines(lines, result, skill.id)
    self:presentGather(skill, result)
    self:addPriceLines(lines, step.remaining and result, choice)
    local following = {}
    if choice and choice.steps and choice.steps[2] then
        for index = 2, #choice.steps do
            local row = choice.steps[index]
            -- The same recipe goes on, green from here.
            if #following < 3 and row.recipe.id ~= choice.steps[index - 1].recipe.id then
                following[#following + 1] = L.professionRouteNext:format(
                    row.from,
                    addon.Widgets.display(Names.recipe(row.recipe.name))
                )
            end
        end
    elseif not (choice and choice.steps) or choice.steps[1].to < skill.maximum then
        for _, row in ipairs(routes.following(skill.id, step.index, 3)) do
            following[#following + 1] = L.professionRouteNext:format(row.minimum, routeStepName(row))
        end
    end
    if #following > 0 then
        lines[#lines + 1] = L.professionRouteThen .. "\n" .. table.concat(following, "\n")
    end
    self:presentEvidence(evidence, result, recipes)
    self.evidence.recipe, self.evidence.steps = step.recipe, choice and choice.steps
    for _, reagent in ipairs(result and result.reagents or {}) do
        self:requestRouteItem(reagent.id)
    end
    Theme.setText(
        self.stepCaption,
        step.disenchant and L.rewardProfessionNextStep or L.rewardCraftBatchDetails
    )
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.step:SetShown(#lines > 0)
    self.details:Hide()
    self.materials:Hide()
    self:layout()
end

-- Names of materials never seen by the client load on request.
function View:requestRouteItem(item)
    local platform = self.core.platform
    local request = platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID
    self.routeRequests = self.routeRequests or {}
    if type(request) == "function" and self.routeRequests[item] == nil then
        if not addon.NameCatalog.itemName(platform, item) then
            self.routeRequests[item] = true
            platform:read(request, item)
        end
    end
end

function View:refreshGuardianSources()
    local core, batch = self.core, self.guardianSources
    local shown = batch ~= nil
        and self.selectedSkill == 165
        and (not self.route or self.route.index == self.route.current)
        and self.owner == core.character
        and self.guild == core.guild
    self.merchantSources:SetShown(shown)
    self.gatheringSources:SetShown(shown)
    if not shown then
        return
    end
    local source = addon.RewardRecipeMaterials.silkenThreadSource(core.platform)
    local lines = {
        L.rewardGuardianMerchant .. " · " .. L[source.context]:format(addon.Widgets.display(source.city)),
        (source.alternative and L.rewardGuardianSilkenThreadAlternative or L.rewardGuardianSilkenThread):format(
            addon.Widgets.display(source.vendorCity),
            Names.npc(source.vendor)
        ),
    }
    local price = source.price
    if price then
        local label = source.observedInGame and L.rewardGuardianMerchantObserved
            or L.rewardGuardianMerchantListed
        lines[#lines + 1] = label:format(price)
        if batch.have ~= nil then
            local missing = math.max(0, batch.need * batch.crafts - batch.have)
            lines[#lines + 1] = L.rewardGuardianMerchantTotal:format(missing, missing * price)
        else
            lines[#lines + 1] = L.rewardGuardianMerchantStockUnknown
        end
    end
    Theme.setText(self.merchantSources, table.concat(lines, "\n"))
    Theme.setText(
        self.gatheringSources,
        L.rewardGuardianGathering .. "\n" .. L.rewardGuardianGatheringOptions
    )
end

function View:openGuardianRecipe()
    if not self.nativeRecipe:IsShown() then
        return
    end
    self:refresh()
    local recipe = self.nativeRecipeID
    local platform = self.core.platform
    local api = platform.api
    local opener = recipe and guardianOpener(platform)
    if not opener then
        return
    end
    local message = L.rewardGuardianNativeCheck
    local combat = platform:read(api.InCombatLockdown)
    if combat ~= false and combat ~= 0 then
        message = L.rewardGuardianNativeCombat
    else
        local trades = api.C_TradeSkillUI
        local info = platform:read(trades.GetRecipeInfo, recipe)
        local profession = platform:read(function()
            local skillLine, _, parent = trades.GetTradeSkillLineForRecipe(recipe)
            return platform:plain(parent) or platform:plain(skillLine)
        end)
        -- The button requires this character's observed recipe. A current
        -- unlearned result takes precedence over that saved observation.
        if
            profession == 165
            and (info == nil or type(info) == "table" and platform:plain(info.learned) == true)
            and not platform:read(trades.IsTradeSkillLinked)
            and not platform:read(trades.IsTradeSkillGuild)
            and not platform:read(trades.IsTradeSkillGuildMember)
            and not platform:read(trades.IsNPCCrafting)
            and platform:read(opener, recipe) == true
        then
            message = nil
        end
    end
    Theme.setText(self.nativeRecipeStatus, message or "")
    self.nativeRecipeStatus:SetShown(message ~= nil)
    self:layout()
end

function View:presentLeatherMaterialPlan(skill, route, recipes, stock)
    local plan = self.materialPlan
    local steps, items =
        addon.RewardRecipeMaterials.leatherworkingPreparation(skill, route.current, plan.selection, stock)
    local platform = self.core.platform
    local known = recipes and recipes[165] and recipes[165].values
    Theme.setText(plan.title, L.rewardLeatherMaterialPlan .. " · " .. skillRank(skill))
    local lines, outcomes = { L.rewardLeatherMaterialPlanHelp }, {}
    for index, step in ipairs(steps) do
        local row = plan.rows[index]
        if not row then
            row = Theme.surface(plan.frame, function(button)
                plan.selection[button.key] = not plan.selection[button.key] or nil
                self:refresh(true)
            end)
            row.label = wrapped(row, "GameFontHighlight", Theme.colors.text, 10)
            plan.rows[index] = row
        end
        row.key = step.key
        local label = L.rewardLeatherPlanInterval:format(Names.recipe(step.name), step.start, step.target)
        if step.selected then
            local statuses = {}
            if step.included then
                statuses[#statuses + 1] = L.rewardLeatherPlanIncluded:format(step.start, step.included)
            elseif step.needsEstimate then
                statuses[#statuses + 1] = L.rewardLeatherPlanLater:format(step.start)
            end
            if step.needsRank then
                statuses[#statuses + 1] =
                    L.rewardLeatherPlanRank:format(math.max(step.start, skill.maximum), step.target)
            end
            if not (known and known[step.recipe]) then
                statuses[#statuses + 1] = L.rewardLeatherPlanRecipeCheck
            end
            local status = table.concat(statuses, " · ")
            outcomes[#outcomes + 1] = label .. " · " .. status
            label = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " .. label .. "\n" .. status
        else
            label = "+ " .. label
        end
        Theme.setText(row.label, label)
        row:Show()
    end
    for index = #steps + 1, #plan.rows do
        plan.rows[index]:Hide()
    end
    if #outcomes > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanSelected
        for _, status in ipairs(outcomes) do
            lines[#lines + 1] = status
        end
    end
    if #items > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanSubtotal
        for _, row in ipairs(items) do
            local name = itemLabel(platform, row.id)
            lines[#lines + 1] = row.have
                    and row.missing
                    and L.rewardLeatherPrepareMaterial:format(name, row.total, row.have, row.missing)
                or L.rewardLeatherPrepareTotal:format(name, row.total)
        end
    elseif #outcomes > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanEmpty
    end
    Theme.setText(plan.summary, table.concat(lines, "\n"))
    self:layout()
end

local function farmingAvailable(skill, faction)
    return addon.FarmLeatherworkingSlice
        and faction == "Horde"
        and skill
        and skill.id == 165
        and addon.isInteger(skill.maximum, 1, 300)
        and addon.isInteger(skill.rank, 1, skill.maximum)
end

local farmPriority = {
    withdraw = 1,
    verify_reserve = 2,
    convert = 3,
    gather = 4,
    vendor = 5,
    skinning_skillup = 6,
    skinning_trainer = 6,
    purchase = 7,
}
local function farmingPriority(action, procuring)
    -- Stocks already owned wait while something is still to be procured.
    if procuring and (action.kind == "withdraw" or action.kind == "verify_reserve") then
        return farmPriority[action.kind] + 10
    end
    return farmPriority[action.kind == "purchase" and action.source == "vendor" and "vendor" or action.kind]
end

-- Whether the batch lacks something to gather or to buy from other players.
-- Vendor supplies alone do not count: they are bought in the same city.
local function procuring(current)
    for _, row in ipairs(current and current.materials or {}) do
        for _, action in ipairs(row.actions) do
            if action.kind == "gather" or action.kind == "purchase" and action.source == "auction" then
                return true
            end
        end
    end
    return false
end

local function farmingArea(platform, zone)
    local name = destinationName(platform, zone.map) or L.farmSourceUnknown
    return zone.areaKey and ("%s, %s"):format(L[zone.areaKey], name) or name
end

-- "Converti 96 × Heavy Leather in 16 × Thick Leather", or another sentence
-- with the same four values.
local function convertText(platform, action, format)
    local inputs = {}
    for index, input in ipairs(action.inputs) do
        local name = itemLabel(platform, input.id)
        inputs[index] = index == 1 and name or ("%d × %s"):format(input.quantity, name)
    end
    return format:format(
        action.consumed,
        table.concat(inputs, " + "),
        action.quantity,
        itemLabel(platform, action.item)
    )
end

local function farmingAction(action, platform, name)
    if action.kind == "withdraw" then
        return L.farmWithdrawAction:format(
            action.quantity,
            name,
            action.source == "bank" and L.farmBank or L.farmMailbox
        )
    elseif action.kind == "convert" then
        return convertText(platform, action, L.farmConvertAction)
    elseif action.kind == "gather" then
        local area = action.zone and farmingArea(platform, action.zone)
            or destinationName(platform, action.map)
            or L.farmSourceUnknown
        local text = L.farmGatherAction:format(action.quantity, name, area)
        if action.zone and action.alternative then
            local alternative = action.alternative
            text = text
                .. " · "
                .. Names.npc(action.zone.npcName, true)
                .. "\n"
                .. L.farmZoneAlternative:format(
                    farmingArea(platform, alternative) .. " · " .. Names.npc(alternative.npcName, true)
                )
        end
        return text
    elseif action.kind == "purchase" then
        return (action.source == "vendor" and L.farmVendorAction or L.farmAuctionAction):format(
            action.quantity,
            name
        )
    end
    if action.kind == "skinning_skillup" or action.kind == "skinning_trainer" then
        local format = action.kind == "skinning_skillup" and L.farmSkinningSkillup or L.farmSkinningTrainer
        return format:format(
            action.target,
            Names.npc(action.npc, action.kind == "skinning_skillup"),
            destinationName(platform, action.map) or L.farmSourceUnknown
        ) .. (action.levelUnverified and L.farmSkinningTrainerLevel or "")
    end
    local source = action.source == "bank" and L.farmBank or L.farmMailbox
    return L.farmVerifyReserveAction:format(source, name)
end

local function farmingMapButtons(farm, platform)
    local selected = farm.zone and farm.zone.frame:IsShown() and farm.zone.zone
    local available = selected or (farm.zoneRemaining and farm.zoneRemaining > 0)
    for index, button in ipairs(farm.mapButtons or {}) do
        local zone = farm.zoneCandidates and farm.zoneCandidates[index]
        button:SetShown(zone ~= nil and not not available)
        if zone then
            Theme.setText(
                button,
                (selected == zone and L.farmZoneMapClose or L.farmZoneMapOpen):format(
                    farmingArea(platform, zone)
                )
            )
        end
    end
end

function View:closeFarmingMap()
    local farm = self.farmingPanel
    if farm then
        farm.zoneCandidates, farm.zoneRemaining = nil, nil
        if farm.zone then
            farm.zone:close()
        end
        farmingMapButtons(farm, self.core.platform)
    end
end

--- Guidami follows `guided`, the profession it was started on, also while the
--- page shows another one; `farmingEnabled` says that the page shows that one.
function View:setGuidamiActive(enabled, refresh, keepStep)
    if
        enabled
        and (
            self.owner ~= self.core.character
            or self.guild ~= self.core.guild
            or self.core.settings and self.core.settings.guidamiEnabled == false
        )
    then
        return
    end
    self.farmingEnabled = enabled or nil
    if enabled then
        self.guidamiStarted = true
        if not self.selectedSkill then
            -- Resumed from the minimap with the list of professions open.
            self.selectedSkill, refresh = self.lastGuided, true
        end
        self.guided, self.lastGuided = self.selectedSkill, self.selectedSkill
    else
        self.guided = nil
    end
    self.fresh = nil
    if not enabled then
        if not keepStep then
            self.farmDiagnostic = nil
        end
        self:closeFarmingMap()
    end
    if refresh then
        self:refresh(true)
    end
    if self.guidamiChanged then
        self.guidamiChanged()
    end
end

--- Back to the followed profession and its current step, once the page is no
--- longer open.
function View:followGuided()
    if self.guided and (self.selectedSkill ~= self.guided or self.inspectedStage) then
        self.selectedSkill, self.inspectedStage = self.guided, nil
        self.materialPlan.shown = nil
        self:refresh(true)
    end
end

-- Gold while it invites to start, plain while Guidami runs.
function View:presentToggle()
    local toggle, active = self.guideToggle, self.farmingEnabled
    Theme.setText(toggle, active and L.farmToggleOn or L.farmToggleOff)
    Theme.styleButton(toggle, active and "secondary" or "primary")
end

function View:guidamiPreferenceChanged(enabled)
    if not enabled then
        self:setGuidamiActive(false)
    else
        self.fresh = nil
        if self.guidamiChanged then
            self.guidamiChanged()
        end
    end
    self.guideToggle:SetShown(enabled and self.selectedSkill ~= nil and self.guidamiState ~= nil)
    self:presentToggle()
    self:layout()
end

function View:presentFarmingMap(skill, recipeID, level, current, stop)
    local farm = self.farmingPanel
    if not farm.mapButtons then
        return
    end
    if not current or (not current.materials and current.status ~= "await_inventory") then
        self:closeFarmingMap()
        return
    end
    local open = farm.zoneRecipe == recipeID and farm.zone and farm.zone.frame:IsShown() and farm.zone.zone
    local zones, remaining
    for _, row in ipairs(current.materials or {}) do
        if row.zones then
            if open and row.id == open.material then
                zones = row.zones
                if not row.needsReserve then
                    remaining = row.uncovered or 0
                end
                break
            elseif not zones and row.uncovered and not row.needsReserve then
                zones, remaining = row.zones, row.uncovered
            end
        end
    end
    if stop and stop.zone then
        zones, remaining = stop.zones, stop.rows[1].quantity
    end
    if open and current.status == "await_inventory" then
        zones = addon.FarmLeatherworkingSlice.gatheringZones(
            recipeID,
            open.material,
            skill.farmingSkinning,
            level,
            self.core.farmLocalMap
        )
    end
    local keepOpen = false
    for _, zone in ipairs(zones or {}) do
        if zone == open then
            keepOpen = true
            break
        end
    end
    if farm.zone and not keepOpen then
        farm.zone:close()
    end
    farm.zoneCandidates, farm.zoneRemaining, farm.zoneRecipe = zones, remaining, recipeID
    -- Renews only the counter of a map already opened by the player.
    if keepOpen then
        farm.zone:setRemaining(remaining)
    end
    farmingMapButtons(farm, self.core.platform)
end

local function farmCacheMatches(view, record)
    local inventory, pending = record and record.farmInventory, record and record.farmPending or {}
    return view.farmBags == (inventory and inventory.bags)
        and view.farmBank == (inventory and inventory.bank)
        and view.farmMail == (inventory and inventory.mailbox)
        and view.farmBagsPending == (pending.bags == true)
        and view.farmBankPending == (pending.bank == true)
        and view.farmMailPending == (pending.mailbox == true)
end

local function diagnosticRank(skill)
    if skill and addon.isInteger(skill.rank, 1, 300) and addon.isInteger(skill.maximum, skill.rank, 300) then
        return ("%d/%d"):format(skill.rank, skill.maximum)
    end
    return "unverified"
end

function View.farmingDiagnostic(core, profile, view)
    local states, record
    if core.private and core.private.farmDiagnosticStates then
        states, record = core.private:farmDiagnosticStates()
    end
    states = states or {}
    local ranks = {}
    for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if skill.id == 165 or skill.id == 393 then
            ranks[skill.id] = skill
        end
    end
    local removed = profile and profile.professions and profile.professions.removed
    removed = type(removed) == "table" and removed or {}
    local mode, action, reason, item, left, map =
        "unverified", "unverified", "unverified", "NA", "NA", "unverified"
    local metrics
    if view and view.owner == core.character and view.guild == core.guild then
        metrics = view.farmMetrics
        local diagnostic = view.farmDiagnostic
        if diagnostic then
            mode = view.farmingEnabled and diagnostic.mode or "off"
            local activities = core.activities
            local captures = professionCaptures(activities, core.character)
            local capture = captures and captures[165] or nil
            if mode == "off" then
                action, reason, map = "none", "consultation", "closed"
            elseif
                view.skill == (profile and profile.professions)
                and view.capture == capture
                and farmCacheMatches(view, record)
            then
                action, reason = diagnostic.action, diagnostic.reason
                item, left = diagnostic.item or "NA", diagnostic.left or "NA"
                map = diagnostic.map or "unverified"
            end
        end
    end
    return ("FARMING | bags=%s bank=%s mail=%s mode=%s LW=%s SK=%s action=%s reason=%s item=%s left=%s map=%s steps=%s replans=%s cache_hits=%s"):format(
        states.bags or "unverified",
        states.bank or "unverified",
        states.mailbox or "unverified",
        mode,
        removed[165] and "unlearned" or diagnosticRank(ranks[165]),
        removed[393] and "unlearned" or diagnosticRank(ranks[393]),
        action,
        reason,
        tostring(item),
        tostring(left),
        map,
        metrics and metrics.steps or "NA",
        metrics and metrics.replans or "NA",
        metrics and metrics.hits or "NA"
    )
end

local function projectedMaterials(platform, step)
    local materials = {}
    for _, material in ipairs(step.materials) do
        local name = itemLabel(platform, material.id)
        local text = L.farmProjectionMaterial:format(name, material.total)
        if material.fromConversion then
            text = text .. L.farmProjectionConversion:format(material.fromConversion)
        end
        if material.missing and material.missing > 0 then
            text = text .. L.farmProjectionMissing:format(material.missing)
        end
        materials[#materials + 1] = text
    end
    return table.concat(materials, " · ")
end

function View:presentFarmingRoute(farm, coverage, skill, faction)
    local platform = self.core.platform
    local projection = {}
    for _, step in ipairs(coverage.projection and coverage.projection.steps or {}) do
        projection[step.from] = step
    end
    local first = coverage.nextAction and 1 or 2
    local last = farm.routeExpanded and #coverage.bands or first
    local count = 0
    for index = first, math.min(last, #coverage.bands) do
        local band = coverage.bands[index]
        local step = projection[band.from]
        local name = addon.Widgets.display(Names.recipe(band.recipe.name))
        local route = addon.RewardRecipeMaterials.leatherworkingRoute(
            { id = skill.id, rank = band.from, maximum = 300 },
            faction
        )
        route = route and route.recipe.id == band.recipe.id and route or nil
        local source = not band.beyondCap
            and not (step and step.materials)
            and route
            and recipeLearned(platform, self.recipes, 165, band.recipe.id) == false
            and leatherLearningSource(platform, route)
        local title, detail = name
        if band.beyondCap then
            detail = L.farmProjectionLocked
        elseif source then
            title, detail = L.farmLearnRecipe:format(name), source
        elseif band.learn then
            title = L.farmLearnRecipe:format(name)
        elseif step and step.materials then
            title = L.farmCraftAction:format(step.craftCount, name)
            detail = projectedMaterials(platform, step)
        end
        count = count + 1
        local row = farm.routeRows[count] or itemRow(farm.frame)
        farm.routeRows[count] = row
        local api = platform.api
        local texture =
            platform:read(api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture, band.recipe.id)
        local item = band.recipe.item or route and route.preview and route.preview.item
        row.iconItem, row.spellTexture = item, texture
        addon.Widgets.setItem(row, item)
        if item then
            self:requestLeatherItemIcon(row, item, texture)
        else
            row.itemIcon:SetTexture(texture or professionArt[165])
        end
        row.itemIcon:Show()
        Theme.setText(
            row.label,
            ("%d–%d · %s"):format(band.from, band.target, title) .. (detail and ("\n" .. detail) or "")
        )
        row:Show()
    end
    for index = count + 1, #farm.routeRows do
        farm.routeRows[index]:Hide()
    end
    farm.routeToggle:SetShown(#coverage.bands > first)
    Theme.setText(farm.routeToggle, farm.routeExpanded and L.farmRouteCollapse or L.farmRouteExpand)
end

-- The Raccogli/Asta source of an action, nil for the other kinds.
local function sourceOf(action)
    if action.kind == "gather" then
        return "gather"
    elseif action.kind == "purchase" and action.source == "auction" then
        return "auction"
    end
end

--- The action of the guided batch to do now and its material row, or nil when
--- the materials ask for none. `preferred(id)` names the source ("gather" or
--- "auction") chosen on the page. Home asks here too.
function View.currentAction(current, preferred)
    local choice, material
    local missing = procuring(current)
    for _, row in ipairs(current and current.materials or {}) do
        local source = preferred and preferred(row.id)
        for _, action in ipairs(row.actions) do
            local priority = farmingPriority(action, missing)
            if source and (sourceOf(action) or source) ~= source then
                priority = nil
            end
            if priority and (not choice or priority < farmingPriority(choice, missing)) then
                choice, material = action, row
            end
        end
    end
    return choice, material
end

local function materialRow(view, farm, index)
    local row = farm.materialRows[index]
    if row then
        return row
    end
    row = Theme.tableRow(farm.frame)
    addon.Widgets.itemIcon(row, 24, 10)
    row.name = Theme.text(row, "body", Theme.colors.text)
    row.name:SetPoint("TOPLEFT", 42, -6)
    row.name:SetWordWrap(false)
    -- Name above, bags/total below, so long names keep room beside the source.
    row.count = Theme.text(row, "meta", Theme.colors.secondary)
    row.count:SetPoint("BOTTOMLEFT", 42, 6)
    row.count:SetJustifyH("LEFT")
    row.count:SetWordWrap(false)
    row.source = Theme.segmented(
        row,
        { { "gather", L.farmSourceGather }, { "auction", L.farmSourceAuction } },
        function(key)
            view.farmSource[row.materialID] = key
            view:refresh(true)
        end,
        26
    )
    row.source:SetPoint("RIGHT", -8, 0)
    row.vendor = Theme.chip(row, "sky", L.farmSourceVendor)
    row.vendor:SetPoint("RIGHT", -8, 0)
    farm.materialRows[index] = row
    return row
end

-- Materials of the current batch: icon, name, bags/total and the source.
-- Returns the set of materials whose source the player can switch.
function View:presentFarmMaterials(farm, current, preview, choice)
    local platform = self.core.platform
    local switchable, order, priced, price = {}, {}, true, 0
    local count = 0
    local prices = self.core.prices
    local reagents, batch = {}, true
    local materials = current and current.materials
    if not (materials and materials[1]) then
        materials = preview or {}
    end
    for _, material in ipairs(materials) do
        count = count + 1
        local row = materialRow(self, farm, count)
        local gather, auction, vendor
        for _, action in ipairs(material.actions or {}) do
            local source = sourceOf(action)
            gather = gather or source == "gather"
            auction = auction or (source == "auction" and action)
            vendor = vendor or (action.kind == "purchase" and action.source == "vendor")
        end
        local canSwitch = gather and auction and (material.uncovered or 0) > 0
        if canSwitch then
            switchable[material.id] = true
            order[#order + 1] = material.id
            local unit = prices and prices:unit(material.id)
            if unit then
                price = price + unit.price * (auction.quantity or 0)
            else
                priced = false
            end
        end
        row.materialID = material.id
        addon.Widgets.setItem(row, material.id)
        local name = itemLabel(platform, material.id)
        Theme.setText(row.name, name)
        local counts = material.perCraft and ("× %d"):format(material.total)
            or ("%d/%d"):format(math.min(material.inBags or 0, material.total), material.total)
        local unit = prices and prices:unit(material.id)
        Theme.setText(row.count, unit and counts .. " · " .. prices:money(unit.price) or counts)
        batch = batch and not material.perCraft
        -- What the bags, bank and conversions do not cover, once planned.
        reagents[count] = { id = material.id, need = material.total, have = material.inBags }
        if material.actions then
            reagents[count] = { id = material.id, need = material.missing or material.uncovered or 0 }
        end
        row.source:SetShown(canSwitch and true or false)
        row.vendor:SetShown(not canSwitch and vendor and (material.uncovered or 0) > 0 or false)
        local right = canSwitch and row.source or row.vendor:IsShown() and row.vendor or nil
        if right then
            row.name:SetPoint("RIGHT", right, "LEFT", -8, 0)
            row.count:SetPoint("RIGHT", right, "LEFT", -8, 0)
            row.source.select(self.farmSource[material.id] or "gather")
        else
            row.name:SetPoint("RIGHT", -12, 0)
            row.count:SetPoint("RIGHT", -12, 0)
        end
        Theme.stripeRow(row, count)
        row:Show()
    end
    for index = count + 1, #farm.materialRows do
        farm.materialRows[index]:Hide()
    end
    farm.materialsTitle:SetShown(count > 0)
    farm.switchable = order
    local pending = false
    for _, id in ipairs(order) do
        pending = pending or self.farmSource[id] ~= "auction"
    end
    local coin = priced and #order > 0 and prices and prices:money(price)
    Theme.setText(farm.buyAll, coin and L.farmBuyAllPrice:format(coin) or L.farmBuyAll)
    farm.buyAll:SetShown(count > 0 and #order > 0)
    farm.buyAll:SetEnabled(pending)
    local lines = {}
    self:addPriceLines(lines, { reagents = reagents })
    -- One craft of a preview has unit prices only; its total would mislead.
    if not batch then
        lines = {}
    end
    lines[#lines + 1] = prices and Choice.line(prices, choice)
    Theme.setText(farm.priceNote, table.concat(lines, "\n"))
    farm.priceNote:SetShown(count > 0 and #lines > 0)
    return switchable
end

-- A panel background inside the guide: fill, edge and a header strip with
-- a title and a meta text. It sits at the guide's frame level, so the
-- widgets placed over it draw above.
local function farmBox(parent, title)
    local box = CreateFrame("Frame", nil, parent)
    local level = parent.GetFrameLevel and parent:GetFrameLevel()
    if type(level) == "number" then
        box:SetFrameLevel(level)
    end
    Theme.rectangle(box, Theme.colors.surface):SetAllPoints()
    Theme.outline(box, Theme.colors.panelEdge)
    local strip = CreateFrame("Frame", nil, box)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(34)
    Theme.rectangle(strip, Theme.colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(strip, "BOTTOM", Theme.colors.frame, 1, "ARTWORK")
    box.title = Theme.text(strip, "panel", Theme.colors.goldTitle)
    box.title:SetPoint("LEFT", 12, 0)
    box.title:SetText(title)
    box.meta = Theme.text(strip, "body", Theme.colors.text)
    box.meta:SetPoint("RIGHT", -12, 0)
    box.meta:SetJustifyH("RIGHT")
    box:Hide()
    return box
end

local function stepLine(card, index)
    local line = card.lines[index]
    if line then
        return line
    end
    line = CreateFrame("Frame", nil, card)
    line:SetHeight(24)
    line:EnableMouse(true)
    addon.Widgets.itemIcon(line, 22, 0)
    line.dot = Theme.rectangle(line, Theme.colors.gold, "ARTWORK")
    line.dot:SetSize(6, 6)
    line.dot:SetPoint("LEFT", 8, 0)
    line.count = Theme.text(line, "body", Theme.colors.text)
    line.count:SetPoint("RIGHT")
    line.count:SetJustifyH("RIGHT")
    line.name = Theme.text(line, "body", Theme.colors.text)
    line.name:SetPoint("LEFT", 30, 0)
    line.name:SetPoint("RIGHT", line.count, "LEFT", -8, 0)
    line.name:SetWordWrap(false)
    card.lines[index] = line
    return line
end

local function stepCardFrame(parent)
    local card = CreateFrame("Frame", nil, parent)
    card.edges = Theme.outline(card, Theme.colors.dividerStrong)
    card.number = Theme.text(card, "panel", Theme.colors.muted)
    card.number:SetPoint("TOPLEFT", 12, -9)
    card.tag = Theme.text(card, "label", Theme.colors.gold)
    card.tag:SetPoint("LEFT", card.number, "RIGHT", 8, 0)
    card.title = Theme.text(card, "body", Theme.colors.secondary)
    card.title:SetPoint("LEFT", card.tag, "RIGHT", 8, 0)
    card.title:SetWordWrap(false)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("TOPRIGHT", -12, -11)
    card.place:SetJustifyH("RIGHT")
    card.title:SetPoint("RIGHT", card.place, "LEFT", -8, 0)
    card.lines = {}
    return card
end

local stepTagColors = {
    gather = "success",
    purchase = "info",
    craft = "gold",
    withdraw = "goldTitle",
    verify_reserve = "goldTitle",
    convert = "goldTitle",
}

-- The material lines of a step: icon, name and source, bags/total.
local function fillStepLines(view, card, entries)
    local platform = view.core.platform
    for index, entry in ipairs(entries) do
        local line = stepLine(card, index)
        local material = entry.material
        if material then
            addon.Widgets.setItem(line, material.id)
            line.dot:Hide()
            local name = itemLabel(platform, material.id)
            local text = name
            if entry.source then
                text = ("%s · %s"):format(text, entry.source)
            end
            Theme.setText(line.name, text)
            Theme.setText(
                line.count,
                ("%d/%d"):format(math.min(material.inBags or 0, material.total), material.total)
            )
        else
            addon.Widgets.setItem(line, nil)
            line.dot:Show()
            Theme.setText(line.name, entry.name)
            Theme.setText(line.count, entry.count or "")
        end
        line:Show()
    end
    for index = #entries + 1, #card.lines do
        card.lines[index]:Hide()
    end
end

-- The kind of step a material belongs to, by its planned actions and the
-- chosen Raccogli/Asta source. A material can have one for each `stage`: the
-- stop at the bank or mail ("reserves"), the conversion of what is in the bags
-- ("convert") and what is still missing after them ("missing").
local function materialStep(view, material, switchable, stage)
    local reserves = stage == "reserves"
    local kinds = {}
    for _, action in ipairs(material.actions or {}) do
        -- The first stop wins: bank before mail.
        kinds[action.kind] = kinds[action.kind] or action
    end
    if reserves then
        if kinds.withdraw then
            return "withdraw", kinds.withdraw
        elseif kinds.verify_reserve then
            return "verify_reserve", kinds.verify_reserve
        end
        return nil
    elseif stage == "convert" then
        return kinds.convert and "convert", kinds.convert
    end
    if (material.uncovered or 0) <= 0 then
        return nil
    end
    if kinds.gather and kinds.purchase then
        if switchable[material.id] and view.farmSource[material.id] == "auction" then
            return "purchase", kinds.purchase
        end
        return "gather", kinds.gather
    end
    if kinds.gather then
        return "gather", kinds.gather
    elseif kinds.purchase then
        return "purchase", kinds.purchase
    end
end

local stepOrder = { "withdraw", "verify_reserve", "convert", "gather", "purchase", "craft" }
-- While something is to be procured, the stocks are a stop on the way.
local procureOrder = { "convert", "gather", "purchase", "withdraw", "verify_reserve", "craft" }

-- The path below the current step: the remaining groups of the batch, in
-- order, then the craft. The current step card gets its kind, place and
-- material lines.
function View:presentFarmSteps(farm, current, activeKind, observed, skill, recipeName, switchable)
    local platform = self.core.platform
    local groups = {}
    for _, material in ipairs(current and current.materials or {}) do
        for _, stage in ipairs({ "reserves", "convert", "missing" }) do
            local kind, action = materialStep(self, material, switchable or {}, stage)
            if kind then
                groups[kind] = groups[kind] or {}
                local source
                if kind == "purchase" then
                    source = action.source == "vendor" and L.professionSourceVendor
                        or L.professionSourceAuction
                end
                table.insert(groups[kind], { material = material, action = action, source = source })
            end
        end
    end
    local craftable = current and addon.isInteger(current.craftCount, 1, 65535) and recipeName
    if craftable then
        local target = addon.isInteger(current.target, 1, 300) and current.target or skill.maximum
        groups.craft = { { name = skillName(skill), count = ("%d/%d"):format(skill.rank, target) } }
    end
    -- One material is named with its quantity, several share a title.
    local function title(kind)
        local titles, entries = L.professionStepTitles, groups[kind]
        local single = #entries == 1 and titles[kind .. "One"]
        local action = single and entries[1].action
        if action and addon.isInteger(action.quantity, 1, 10000000) then
            local id = entries[1].material.id
            local name = itemLabel(platform, id)
            return single:format(action.quantity, name)
        end
        return titles[kind] or L.professionStepKinds[kind]
    end
    local function place(kind, entries)
        local first = entries and entries[1]
        local action = first and first.action
        if kind == "gather" and action then
            return action.zone and farmingArea(platform, action.zone) or destinationName(platform, action.map)
        elseif kind == "withdraw" or kind == "verify_reserve" then
            return action and (action.source == "bank" and L.farmBank or L.farmMailbox)
        elseif kind == "purchase" and first then
            for _, entry in ipairs(entries) do
                local vendor = entry.action.source == "vendor" and observed.vendor(entry.material.id)
                if vendor and vendor.city then
                    return addon.Widgets.display(vendor.city)
                end
            end
        end
    end
    local action = farm.action
    local kinds = L.professionStepKinds
    Theme.setText(action.number, "1")
    Theme.setText(action.heading, activeKind and kinds[activeKind] or kinds.next)
    action.heading:SetTextColor(unpack(Theme.colors[stepTagColors[activeKind] or "success"] or {}))
    Theme.setText(action.place, place(activeKind, groups[activeKind]) or "")
    -- The zone of a gathering step opens on the map while Guidami is off.
    local first = groups[activeKind] and groups[activeKind][1]
    local gatherMap = activeKind == "gather" and first and first.action and first.action.map
    farm.placeMap = gatherMap or nil
    farm.placeGather = gatherMap and first.material and gatherRequest(first.material.id, gatherMap) or nil
    fillStepLines(self, action, activeKind ~= "craft" and groups[activeKind] or {})
    -- Guidami window: the current step's material counts and the step after.
    local guideLines = {}
    for _, entry in ipairs(activeKind ~= "craft" and groups[activeKind] or {}) do
        local material = entry.material
        local name = itemLabel(platform, material.id)
        guideLines[#guideLines + 1] = {
            id = material.id,
            name = name,
            have = math.min(material.inBags or 0, material.total),
            need = material.total,
        }
    end
    self.guidamiLines, self.guidamiNext = guideLines, nil
    local count, number = 0, 1
    local after = activeKind == nil or groups[activeKind] == nil and activeKind ~= "craft"
    for _, kind in ipairs(procuring(current) and procureOrder or stepOrder) do
        if kind == activeKind then
            after = true
        elseif after and groups[kind] and not (kind == "verify_reserve" and groups.withdraw) then
            count, number = count + 1, number + 1
            local card = farm.steps[count] or stepCardFrame(farm.frame)
            farm.steps[count] = card
            Theme.setText(card.number, tostring(number))
            Theme.setText(card.tag, kinds[kind])
            card.tag:SetTextColor(unpack(Theme.colors[stepTagColors[kind]] or {}))
            local titles = L.professionStepTitles
            Theme.setText(
                card.title,
                kind == "craft" and titles.craft:format(current.craftCount, recipeName) or title(kind)
            )
            Theme.setText(card.place, place(kind, groups[kind]) or "")
            fillStepLines(self, card, groups[kind])
            card:Show()
            if not self.guidamiNext then
                local firstEntry = groups[kind][1]
                self.guidamiNext = {
                    kind = kind,
                    tag = kinds[kind],
                    title = card.title:GetText(),
                    place = card.place:GetText(),
                    item = firstEntry and firstEntry.material and firstEntry.material.id,
                }
            end
        end
    end
    for index = count + 1, #farm.steps do
        farm.steps[index]:Hide()
    end
    Theme.setText(
        farm.pathBox.meta,
        current and addon.isInteger(current.target, 1, 300) and L.professionPathTarget:format(current.target)
            or ""
    )
    Theme.setText(
        farm.materialsBox.meta,
        current
                and addon.isInteger(current.craftCount, 1, 65535)
                and L.professionMaterialsFor:format(current.craftCount)
            or ""
    )
end

-- What learning a recipe costs: the price a trainer or merchant showed this
-- player (second result true), else the published one; nil when unknown.
function View:learningPrice(recipe)
    local core = self.core
    if recipe.price then
        -- A recipe chosen by price brings its own; one already owned is free.
        return recipe.price > 0 and recipe.price or nil, recipe.priceSeen == true
    end
    if recipe.source == "vendor" then
        local seen = core.prices and core.prices:pattern(recipe.pattern)
        return seen or addon.ProfessionCosts.pattern(recipe.pattern), seen ~= nil
    elseif recipe.source == "trainer" and core.private then
        return core.private:learningCost(recipe.id)
    end
end

function View:learningText(recipe)
    local cost, seen = self:learningPrice(recipe)
    local prices = self.core.prices
    if cost and prices then
        local text = prices:money(cost)
        return seen and text or L.learningListed:format(text)
    end
end

-- The rank the trainer at hand also teaches: the one whose window is open,
-- or the one to visit for a recipe. Only when the player can learn it now.
function View:rankOffer(skill, trainer)
    local private = self.core.private
    if skill.maximum >= 300 or not private then
        return nil
    end
    local cap, cost
    for _, rank in ipairs(private.trainerRanks or {}) do
        if rank.skill == skill.id and rank.available and rank.cap > skill.maximum then
            cap, cost = rank.cap, rank.cost
        end
    end
    local seen = cost ~= nil
    if not cap and trainer then
        local unlock = addon.ProfessionAdvice.rankRoute(skill.id, skill.maximum, self.faction)
        local teaches = addon.ProfessionAdvice.trainerCap(skill.id, trainer.npc)
        if
            unlock
            and unlock.action == "trainer"
            and teaches
            and teaches >= unlock.target
            and skill.rank >= unlock.minimum
            and addon.SignalModel.level(self.level)
            and self.level >= unlock.level
        then
            cap = unlock.target
            cost, seen = private:rankCost(skill.id, cap)
        end
    end
    if not cap then
        return nil
    end
    local labels, prices = L.guidamiFacts, self.core.prices
    if not cost or not prices then
        return labels.rank:format(cap)
    end
    local text = prices:money(cost)
    return labels.rankCost:format(cap, seen and text or L.learningListed:format(text))
end

-- Stocks and sources of the material to procure, for the Guidami window.
function View:materialFacts(need)
    local platform, labels = self.core.platform, L.guidamiFacts
    local counts, reserves = { labels.bags:format(need.inBags or 0) }, need.reserves or {}
    for _, source in ipairs({ "bank", "mailbox" }) do
        if reserves[source] and reserves[source] > 0 then
            counts[#counts + 1] = labels[source]:format(reserves[source])
        end
    end
    counts[#counts + 1] = labels.missing:format(need.quantity, need.total)
    local lines = { table.concat(counts, " · ") }
    if need.gather then
        local zone = need.gather.zone
        local area = zone and farmingArea(platform, zone) .. " · " .. Names.npc(zone.npcName, true)
            or destinationName(platform, need.gather.map)
            or L.farmSourceUnknown
        lines[#lines + 1] = need.gather.text or labels.gather:format(area)
    end
    if need.auction then
        local prices = self.core.prices
        local unit = prices and prices:unit(need.id)
        lines[#lines + 1] = unit and labels.auction:format(prices:money(unit.price * need.quantity))
            or labels.auctionUnread
    end
    if need.refused then
        lines[#lines + 1] = convertText(platform, need.refused, labels.convertRefused)
    end
    return table.concat(lines, "\n")
end

-- Zone, seller and price of the recipe to learn, for the Guidami window. The
-- price is the one a trainer or merchant showed this player, else about the
-- published one.
function View:recipeFacts(route)
    local platform, prices, recipe = self.core.platform, self.core.prices, route.recipe
    local preview, labels = route.preview or {}, L.guidamiFacts
    local trainer = self.farmLearnTrainer
    local npc = trainer and trainer.npc or preview.npc or recipe.npc
    local zone = destinationName(platform, trainer and trainer.map or preview.map)
    local cost, seen = self:learningPrice(recipe)
    local lines = {}
    if zone then
        lines[#lines + 1] = labels.zone:format(addon.Widgets.display(zone))
    end
    if npc and labels[recipe.source] then
        lines[#lines + 1] = labels[recipe.source]:format(Names.npc(npc))
    end
    if cost and prices then
        lines[#lines + 1] = (seen and labels.cost or labels.listed):format(prices:money(cost))
    end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- What the Guidami window shows for the current step: the profession and
-- its rank, the step (kind, title, place, material counts, detail), the
-- step after and the destinations its actions open. The icon and the title
-- are read from the page's step card when the window draws.
function View:guidamiStateFor(farm, skill, current, diagnostic, route)
    local kind = farm.action.heading:GetText()
    local map
    local vendor = diagnostic.vendor
    if vendor and addon.isInteger(vendor.map, 1, 100000) then
        local x, y = vendor.x, vendor.y
        map = {
            map = vendor.map,
            x = type(x) == "number" and x * 100 or nil,
            y = type(y) == "number" and y * 100 or nil,
            label = Names.npc(vendor.name),
        }
    elseif farm.trainerSource then
        local source = farm.trainerSource
        map = {
            map = source.map,
            x = source.x,
            y = source.y,
            label = Names.npc(source.npc),
            quest = source.quest,
        }
    elseif diagnostic.zone and addon.isInteger(diagnostic.zone.map, 1, 100000) then
        map = { map = diagnostic.zone.map, label = Names.npc(diagnostic.zone.npcName, true) }
    elseif farm.placeMap then
        map = { map = farm.placeMap }
    end
    local gather = map and map.map == farm.placeMap and not map.x and farm.placeGather or nil
    local craft = diagnostic.action == "craft"
    local need, title = self.farmNeed, nil
    local facts = self.farmLearning and self:recipeFacts(route) or need and self:materialFacts(need) or nil
    if need and need.gather and need.auction then
        title = L.guidamiProcure:format(need.quantity, need.name)
    end
    local rankStep = diagnostic.action == "trainer"
    if rankStep and self.core.private and self.core.prices then
        local cost, seen = self.core.private:rankCost(skill.id, self.farmRankTarget)
        facts = cost
            and (seen and L.guidamiFacts.cost or L.guidamiFacts.listed):format(self.core.prices:money(cost))
    end
    local offer = not rankStep and self:rankOffer(skill, self.farmLearnTrainer)
    if offer then
        facts = facts and facts .. "\n" .. offer or offer
    end
    return {
        title = title,
        -- The counts replace the zone's own progress line.
        counted = need ~= nil,
        profession = addon.Widgets.display(skill.name) or skillName(skill),
        rank = skill.rank,
        maximum = skill.maximum,
        target = current and addon.isInteger(current.target, 1, 300) and current.target or nil,
        kind = kind,
        place = farm.action.place:GetText(),
        lines = self.guidamiLines or {},
        next = self.guidamiNext,
        facts = facts,
        map = map,
        gather = gather,
        skill = skill.id,
        recipe = current and current.recipe or route and route.recipe and route.recipe.id or nil,
        openProfession = craft or self.farmOpenProfession == true,
    }
end

-- While the batch is not planned (no read, recipe to learn), the right
-- column previews the catalogue materials of the current band: totals with
-- the bag count when the band has a craft count, per craft otherwise.
function View.farmMaterialsPreview(_, coverage, route, record)
    local band = coverage and coverage.bands and coverage.bands[1]
    if not band or band.beyondCap then
        return nil
    end
    local bags = record and record.farmInventory and record.farmInventory.bags
    local rows = {}
    -- The band knows the guide's recipe only, not one chosen by price.
    if band.materials and not (route and route.advised) then
        for _, material in ipairs(band.materials) do
            rows[#rows + 1] = {
                id = material.id,
                total = material.total,
                inBags = addon.FarmLeatherworkingSlice.inBags(bags, material.id),
            }
        end
        return #rows > 0 and rows or nil, L.farmMaterialsPreview:format(band.craftCount or 0)
    end
    for _, reagent in ipairs(route and route.materials or {}) do
        local id, quantity = unpack(reagent)
        if addon.isInteger(id, 1, 4294967295) and addon.isInteger(quantity, 1, 1000) then
            rows[#rows + 1] = { id = id, total = quantity, perCraft = true }
        end
    end
    return #rows > 0 and rows or nil, L.farmMaterialsPerCraft
end

-- The step while the current batch waits on the profession window: read
-- it (no read for this rank yet), learn the recipe (the read lacks it),
-- meet its requirements, or check it in the window. Names the profession
-- as the client does. Returns the text and the detail line.
function View:recipeReadStep(skill, route, current, recipeName)
    local platform = self.core.platform
    local profession = addon.Widgets.display(skill.name) or skillName(skill)
    local capture = self.capture
    self.farmOpenProfession = true
    if current.status == "await_recipe_observation" or not capture then
        return L.farmReadProfession:format(profession), nil
    end
    local recipe
    for _, row in ipairs(capture.recipes or {}) do
        if row.id == route.recipe.id then
            recipe = row
            break
        end
    end
    if not recipe then
        if recipeLearned(platform, self.recipes, 165, route.recipe.id) == true then
            -- Learned, but not among the crafts that still give points.
            return L.farmCheckRecipe:format(recipeName, profession), nil
        end
        self.farmOpenProfession, self.farmLearning = nil, true
        local source = route.recipe.source
        if source == "trainer" or source == "known" then
            local npc = route.preview and route.preview.npc
            local trainer =
                addon.ProfessionAdvice.recipeTrainer(skill.id, route.minimum or skill.rank, npc, self.capital)
            if trainer then
                local zone = destinationName(platform, trainer.map)
                self.farmLearnTrainer = trainer
                return L.farmLearnRecipe:format(recipeName),
                    L.farmLearnTrainer:format(
                        zone and ("%s · %s"):format(Names.npc(trainer.npc), zone) or Names.npc(trainer.npc)
                    )
            end
        end
        -- A merchant with a known zone gets the map button too.
        local place = route.preview and route.preview.place
        self.farmLearnTrainer = place and place.map and place or nil
        return L.farmLearnRecipe:format(recipeName), leatherLearningSource(platform, route)
    end
    if recipe.gates == "gated" then
        local unmet = {}
        local observation = recipe.requirementObservation
        for _, requirement in ipairs(observation and observation.values or {}) do
            if requirement.met ~= true then
                unmet[#unmet + 1] = addon.Widgets.display(requirement.name)
            end
        end
        return L.farmRecipeGated:format(recipeName), #unmet > 0 and table.concat(unmet, " · ") or nil
    end
    return L.farmCheckRecipe:format(recipeName, profession), nil
end

function View:presentFarming(skill, faction, level, record, withdrawal)
    local farm = self.farmingPanel
    if not farm then
        local frame = CreateFrame("Frame", nil, self.guide)
        frame:SetAllPoints(self.guide)
        -- Panel backgrounds first, below the path and material widgets.
        local pathBox = farmBox(frame, L.professionPathTitle)
        local materialsBox = farmBox(frame, L.farmMaterials)
        local action = stepCard(Theme.plate(frame))
        addon.Widgets.itemIcon(action, 26, 12)
        action.itemIcon:ClearAllPoints()
        action.itemIcon:SetPoint("TOPLEFT", 12, -30)
        action.number = Theme.text(action, "panel", Theme.colors.goldTitle)
        action.number:SetPoint("TOPLEFT", 12, -9)
        local title = Theme.text(action, "label", Theme.colors.success)
        title:SetPoint("LEFT", action.number, "RIGHT", 8, 0)
        Theme.setText(title, L.professionStepKinds.next)
        action.heading = title
        action.place = Theme.text(action, "meta", Theme.colors.muted)
        action.place:SetPoint("TOPRIGHT", -12, -11)
        action.place:SetJustifyH("RIGHT")
        action.lines = {}
        action.label = wrapped(action, "GameFontHighlight", Theme.colors.text, 46)
        Theme.font(action.label, "body")
        action.label:SetPoint("TOPLEFT", 46, -32)
        action.label:SetPoint("TOPRIGHT", -12, -32)
        action.detail = wrapped(action, "GameFontHighlightSmall", Theme.colors.muted, 46)
        local progressTrack = Theme.plate(frame)
        local progressFill = Theme.rectangle(progressTrack, Theme.colors.gold, "ARTWORK")
        progressFill:SetPoint("TOPLEFT", 1, -1)
        progressFill:SetPoint("BOTTOMLEFT", 1, 1)
        farm = {
            progressTrack = progressTrack,
            progressFill = progressFill,
            frame = frame,
            pathBox = pathBox,
            materialsBox = materialsBox,
            steps = {},
            action = action,
            routeRows = {},
            complete = wrapped(pathBox, "GameFontHighlight", Theme.colors.gold, 4),
            batchSummary = wrapped(action, "GameFontHighlightSmall", Theme.colors.muted, 70),
            lastReading = wrapped(pathBox, "GameFontHighlightSmall", Theme.colors.muted, 4),
            priceNote = wrapped(materialsBox, "GameFontHighlightSmall", Theme.colors.muted, 4),
        }
        farm.routeToggle = Theme.button(frame, L.farmRouteExpand, 234, 28, function()
            farm.routeExpanded = not farm.routeExpanded
            self:refresh(true)
        end)
        farm.toggle = self.guideToggle
        styled(farm.routeToggle, "secondary", true)
        farm.placeMapButton = styled(
            Theme.button(frame, L.experienceZoneMap, 180, 30, function()
                if not farm.frame:IsShown() then
                    return
                elseif farm.placeGather and self.openGathering and self.openGathering(farm.placeGather) then
                    return
                elseif farm.placeMap and addon.Navigation then
                    addon.Navigation.openMap(self.core.platform, farm.placeMap)
                end
            end),
            "primary",
            true
        )
        farm.placeMapButton:Hide()
        -- Materials of the current batch, each with its own Raccogli/Asta
        -- source when both are possible, and one button that buys them all.
        farm.materialsTitle = Theme.section(frame, L.farmMaterials)
        farm.materialRows = {}
        farm.buyAll = styled(
            Theme.button(frame, L.farmBuyAll, 234, 30, function()
                for _, id in ipairs(farm.switchable or {}) do
                    self.farmSource[id] = "auction"
                end
                self:refresh(true)
            end),
            "primary",
            true
        )
        -- The Skinning or Leatherworking rank NPC of the current action.
        farm.trainerMap = styled(
            Theme.button(frame, L.experienceZoneMap, 210, 28, function()
                if farm.frame:IsShown() then
                    showTrainer(self.core, farm.trainerSource)
                end
            end),
            "secondary",
            true
        )
        farm.trainerMap:Hide()
        if addon.FarmZoneMap then
            farm.mapButtons = {}
            for index = 1, 2 do
                local slot = index
                local button = Theme.button(frame, "", 234, 28, function()
                    local zone = farm.zoneCandidates and farm.zoneCandidates[slot]
                    if
                        not zone
                        or not self.farmingEnabled
                        or not farm.frame:IsShown()
                        or not farm.mapButtons[slot]:IsShown()
                    then
                        return
                    end
                    local platform = self.core.platform
                    if not farm.zone then
                        farm.zone = addon.FarmZoneMap.new(frame, platform, function()
                            if self.farmDiagnostic then
                                self.farmDiagnostic.map = farm.zone.artStatus
                            end
                            self:layout()
                        end)
                    end
                    if farm.zone.frame:IsShown() and farm.zone.zone == zone then
                        farm.zone:close()
                    else
                        farm.zone:open(zone, farmingArea(platform, zone))
                        farm.zone:setRemaining(farm.zoneRemaining)
                    end
                    if self.farmDiagnostic then
                        self.farmDiagnostic.map = farm.zone.frame:IsShown() and farm.zone.artStatus
                            or "zone-only"
                    end
                    farmingMapButtons(farm, platform)
                    self:layout()
                end)
                styled(button, "secondary", true)
                button:Hide()
                farm.mapButtons[slot] = button
            end
        end
        -- Board buttons: centered captions.
        local controls = { farm.routeToggle, farm.placeMapButton, farm.buyAll, farm.trainerMap }
        for _, button in ipairs(farm.mapButtons or {}) do
            controls[#controls + 1] = button
        end
        for _, control in ipairs(controls) do
            if type(control.label) == "table" then
                control.label:SetJustifyH("CENTER")
            end
        end
        self.farmingPanel = farm
    end
    farm.frame:Show()
    self.farmSource = self.farmSource or {}
    farm.progress = skill.rank / skill.maximum
    farm.progressFill:SetShown(skill.rank > 0)
    self.legacyGuide:Hide()
    self.guide:Show()
    local guidamiAvailable = not self.core.settings or self.core.settings.guidamiEnabled ~= false
    farm.toggle:SetShown(guidamiAvailable)
    self:presentToggle()
    local vendors = {}
    local observed = {
        capture = self.capture,
        record = record,
        skinning = skill.farmingSkinning,
        withdrawal = withdrawal,
        project = farm.routeExpanded == true,
        supply = self.farmingEnabled,
        localMap = self.core.farmLocalMap,
        level = level,
        vendor = function(item)
            if vendors[item] == nil then
                vendors[item] = addon.RewardRecipeMaterials.guidamiMerchantSource(self.core.platform, item)
                    or false
            end
            return vendors[item] or nil
        end,
    }
    local route, costs = Choice.leatherworking(self.core.prices, skill, faction, self.capture, function(id)
        return bagCount(self.core.platform, id)
    end)
    observed.route = route
    observed.conversion = Choice.conversion(self.core.prices, skill.id, function(item)
        return self:materialPlace(item)
    end)
    local coverage = addon.FarmLeatherworkingSlice.coverage(skill, faction, level, observed)
    self:presentFarmingRoute(farm, coverage, skill, faction)
    local platform, current, nextAction = self.core.platform, coverage.current, coverage.nextAction
    local diagnostic = { mode = self.farmingEnabled and "on" or "off" }
    local metrics = self.farmMetrics or { steps = 0, replans = 0, hits = 0 }
    self.farmMetrics = metrics
    if current and self.farmingEnabled then
        metrics.replans = metrics.replans + 1
    end
    if nextAction and nextAction.kind == "complete" then
        diagnostic.action, diagnostic.reason = "none", "complete"
    end
    local private = self.core.private
    local capture = self.capture
    local matchingCapture = capture and capture.rank == skill.rank and capture.maximum == skill.maximum
    if
        matchingCapture
        and self.savedPlanCapture ~= capture
        and private
        and private.rememberLeatherworkingPlan
        and private:rememberLeatherworkingPlan(skill, current)
    then
        self.savedPlanCapture = capture
    end
    local saved = not matchingCapture
        and private
        and private.lastLeatherworkingPlan
        and private:lastLeatherworkingPlan(skill, route.recipe.id)
    local history = {}
    if saved then
        local dateText = platform:read(platform.api.date, "%Y-%m-%d %H:%M", saved.at)
        history[1] = L.farmLastReading .. (dateText and (" · " .. dateText) or "")
        local count = L.rewardCraftBatchCount:format(saved.target, saved.count)
        history[2] = addon.Widgets.display(Names.recipe(route.recipe.name)) .. " · " .. count
        for _, reagent in ipairs(saved.reagents) do
            local name = itemLabel(platform, reagent.id)
            history[#history + 1] = ("%d × %s"):format(reagent.total, name)
        end
    end
    Theme.setText(farm.lastReading, table.concat(history, "\n"))
    farm.lastReading:SetShown(not not saved)
    local trainer
    farm.trainerSource = nil
    self.farmOpenProfession, self.farmLearnTrainer, self.farmLearning = nil, nil, nil
    self.farmNeed, self.farmRankTarget = nil, nextAction and nextAction.target
    self.faction = faction
    if nextAction and nextAction.kind == "trainer" and nextAction.source then
        local source =
            addon.ProfessionAdvice.localTrainer(skill.id, nextAction.source, nextAction.target, self.capital)
        nextAction.source = source
        local zone = destinationName(platform, source.map)
        local destination = zone and ("%s · %s"):format(Names.npc(source.npc), zone) or Names.npc(source.npc)
        trainer = L.farmTrainer:format(destination, nextAction.requiredLevel)
    end
    local complete = nextAction and nextAction.kind == "complete"
    farm.complete:SetShown(complete)
    Theme.setText(farm.complete, L.farmRouteComplete)
    farm.action:SetShown(not complete)
    local summary = {}
    for _, row in ipairs(current and current.materials or {}) do
        local name = itemLabel(platform, row.id)
        summary[#summary + 1] = ("%d × %s"):format(row.total, name)
    end
    farm.batchSummary:SetShown(#summary > 0)
    local preview, previewMeta = self:farmMaterialsPreview(coverage, route, record)
    local switchable = self:presentFarmMaterials(farm, current, preview, costs)
    Theme.setText(farm.batchSummary, table.concat(summary, " · "))
    farm.objectiveProgress = nil
    if not complete then
        local recipeName = addon.Widgets.display(Names.recipe(route.recipe.name))
        local text, detail, choice, material, actionTexture
        local item = route.preview and route.preview.item or (route.recipe.id == 2881 and 2318)
        if not item and current and current.recipe then
            for _, recipe in ipairs(self.capture and self.capture.recipes or {}) do
                if recipe.id == current.recipe and addon.Profile.id(recipe.item) then
                    item = recipe.item
                    break
                end
            end
        end
        choice, material = View.currentAction(current, function(id)
            return switchable[id] and self.farmSource[id]
        end)
        local stop = addon.FarmLeatherworkingSlice.supplyStop(
            current,
            coverage.supplyProjection,
            observed,
            choice,
            material,
            farm.supplyStop
        )
        if not stop and farm.supplyStop and choice then
            stop = addon.FarmLeatherworkingSlice.supplyStop(
                current,
                coverage.supplyProjection,
                observed,
                choice,
                material
            )
        end
        farm.supplyStop = stop
        self:presentFarmingMap(skill, route.recipe.id, level, self.farmingEnabled and current or nil, stop)
        if stop then
            local row = stop.rows[1]
            choice = {
                kind = stop.kind,
                source = stop.source,
                zone = stop.zone,
                quantity = row.quantity,
                map = stop.zone and stop.zone.map,
            }
            material = row
        end
        if choice and (choice.kind == "skinning_skillup" or choice.kind == "skinning_trainer") then
            local spot
            if choice.kind == "skinning_trainer" then
                spot = addon.ProfessionAdvice.localTrainer(
                    393,
                    { map = choice.map, npc = choice.npc },
                    choice.target,
                    self.capital
                )
                choice.map, choice.npc = spot.map, spot.npc
            end
            text = farmingAction(choice, platform)
            item, actionTexture = nil, professionArt[393]
            farm.trainerSource = trainerSource(spot, choice.map, choice.npc)
            diagnostic.action = choice.kind
            diagnostic.reason = choice.kind == "skinning_trainer" and "skinning_cap" or "skinning_rank"
        elseif choice then
            local reagent = material.id
            local name = itemLabel(platform, reagent)
            text = farmingAction(choice, platform, name)
            local quantity = stop and L.farmStopTotal:format(material.total)
                or current.lotOnly and L.farmLotOnly:format(material.total)
                or L.farmStageTotal:format(current.target, material.total)
            detail = quantity .. " · " .. L.farmBatchInBags:format(material.inBags)
            if choice.kind == "gather" or choice.kind == "purchase" and choice.source == "auction" then
                local need = {
                    id = reagent,
                    name = name,
                    quantity = choice.quantity,
                    total = material.total,
                    inBags = material.inBags,
                }
                for _, row in ipairs(current.materials) do
                    for _, action in ipairs(row.id == reagent and row.actions or {}) do
                        need.reserves, need.refused = row.reserves, row.refused
                        if action.kind == "gather" then
                            need.gather = action
                        elseif action.kind == "purchase" and action.source == "auction" then
                            need.auction = action
                        end
                    end
                end
                -- A source chosen on the page is the only one offered.
                if need.gather and need.auction and self.farmSource[reagent] then
                    need[self.farmSource[reagent] == "auction" and "gather" or "auction"] = nil
                end
                self.farmNeed = need
                local reserved = need.reserves or {}
                if (reserved.bank or 0) + (reserved.mailbox or 0) > 0 then
                    detail = (self:materialFacts(need):match("^[^\n]+"))
                end
            end
            if not stop and choice.kind == "withdraw" and choice.source == "bank" then
                local withdrawals = {}
                for _, row in ipairs(current.materials) do
                    for _, action in ipairs(row.actions) do
                        if action.kind == "withdraw" and action.source == "bank" then
                            local itemName = itemLabel(platform, row.id)
                            withdrawals[#withdrawals + 1] = ("%d × %s"):format(action.quantity, itemName)
                        end
                    end
                end
                if #withdrawals > 1 then
                    text = L.farmWithdrawBankList
                    detail = table.concat(withdrawals, " · ")
                    farm.objectiveProgress = detail
                end
            end
            if choice.kind == "purchase" and choice.source == "vendor" then
                local vendor = stop and stop.vendor or observed.vendor(reagent)
                if vendor and vendor.city then
                    text = L.farmNamedVendorAction:format(
                        choice.quantity,
                        name,
                        addon.Widgets.display(Names.npc(vendor.name)),
                        addon.Widgets.display(vendor.city)
                    )
                    local known = self.core.prices
                    local cost = vendor.price or known and known:vendor(reagent)
                    if cost then
                        local price = vendor.observedInGame and L.rewardGuardianMerchantObserved
                            or L.rewardGuardianMerchantListed
                        detail = detail .. "\n" .. price:format(cost)
                    end
                    diagnostic.vendor = vendor
                end
            end
            if stop and #stop.rows > 1 then
                local supplies = {}
                for _, row in ipairs(stop.rows) do
                    local itemName = itemLabel(platform, row.id)
                    supplies[#supplies + 1] = ("%d × %s"):format(row.quantity, itemName)
                end
                text = stop.vendor and L.farmBuyStop:format(Names.npc(stop.vendor.name), stop.vendor.city)
                    or L.farmWithdrawBankList
                detail = table.concat(supplies, " · ")
                farm.objectiveProgress = detail
            end
            if choice.kind == "gather" and choice.zone and material.inBags ~= nil then
                farm.objectiveProgress = ("%s · %d/%d"):format(
                    Names.npc(choice.zone.npcName, true),
                    material.inBags,
                    material.total
                )
            end
            if choice.kind == "gather" or choice.kind == "purchase" then
                local inventory = record and record.farmInventory
                if not inventory or not inventory.bank or not inventory.mailbox then
                    detail = detail .. " · " .. L.farmUnreadReserves
                end
            end
            item = reagent
            diagnostic.action, diagnostic.reason = choice.kind, current.status
            if choice.kind == "verify_reserve" then
                diagnostic.reason = choice.source .. "_unverified"
            elseif choice.kind == "withdraw" then
                diagnostic.reason = (choice.saved and "saved_" or "observed_") .. choice.source
            end
            if choice.kind == "gather" then
                diagnostic.zone = choice.zone
            end
            diagnostic.item, diagnostic.left = reagent, choice.quantity
        elseif nextAction then
            text, item = trainer or L.farmUnknownRank, nil
            farm.trainerSource = trainer and trainerSource(nextAction.source) or nil
            diagnostic.action = trainer and "trainer" or "none"
            diagnostic.reason = nextAction.eligible and "rank_cap"
                or (
                    nextAction.kind == "gap" and "rank_unverified"
                    or nextAction.levelKnown and "level_required"
                    or "level_unverified"
                )
        elseif current.status == "covered" then
            diagnostic.action, diagnostic.reason = "craft", current.evidence
            diagnostic.item, diagnostic.left = item or nil, 0
            text = L.farmCraftAction:format(current.craftCount, recipeName)
            if not current.lotOnly then
                detail = L.farmCraftTarget:format(current.target)
            end
        elseif current.status == "await_inventory" then
            text = L.farmAwaitStock
            diagnostic.action, diagnostic.reason = "none", "await_inventory"
        else
            text, detail = self:recipeReadStep(skill, route, current, recipeName)
            farm.trainerSource = self.farmLearnTrainer
            diagnostic.action, diagnostic.reason = "observe", current.status
        end
        local activeKind = choice and (choice.kind == "purchase" and "purchase" or choice.kind)
            or (nextAction and "trainer")
            or (current and current.status == "covered" and "craft")
            or nil
        self:presentFarmSteps(farm, current, activeKind, observed, skill, recipeName, switchable)
        if previewMeta and not (current and current.materials and current.materials[1]) then
            Theme.setText(farm.materialsBox.meta, previewMeta)
        end
        farm.action.iconItem = item
        addon.Widgets.setItem(farm.action, item)
        if item then
            self:requestLeatherItemIcon(farm.action, item)
        else
            local api = platform.api
            local texture = actionTexture
                or not nextAction
                    and platform:read(
                        api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
                        route.recipe.id
                    )
            farm.action.itemIcon:SetTexture(texture or professionArt[165])
            farm.action.itemIcon:Show()
        end
        Theme.setText(farm.action.label, text)
        Theme.setText(farm.action.detail, detail or "")
    end
    if complete then
        farm.supplyStop = nil
        self:closeFarmingMap()
        for _, card in ipairs(farm.steps) do
            card:Hide()
        end
    end
    if farm.zoneCandidates then
        diagnostic.map = farm.zone and farm.zone.frame:IsShown() and farm.zone.artStatus or "zone-only"
    end
    local previous = self.farmDiagnostic
    if
        diagnostic.mode == "on"
        and (
            not previous
            or previous.action ~= diagnostic.action
            or previous.reason ~= diagnostic.reason
            or previous.item ~= diagnostic.item
            or previous.left ~= diagnostic.left
        )
    then
        metrics.steps = metrics.steps + 1
    end
    if not addon.WorldMap.available(platform) then
        farm.trainerSource = nil
    end
    farm.trainerMap:SetShown(farm.trainerSource ~= nil)
    local zoneButtons = false
    for _, button in ipairs(farm.mapButtons or {}) do
        zoneButtons = zoneButtons or button:IsShown()
    end
    farm.placeMapButton:SetShown(
        not complete
            and farm.placeMap ~= nil
            and not zoneButtons
            and not farm.trainerMap:IsShown()
            and addon.Navigation ~= nil
            and addon.Navigation.canOpenMap(platform)
    )
    self.farmDiagnostic = diagnostic
    self.guidamiState = not complete and self:guidamiStateFor(farm, skill, current, diagnostic, route) or nil
    self.guidamiInputsPending = nil
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end

-- The followed profession after the list was read: joined with another one,
-- alone again, or no longer known.
function View:keepGuided(skills)
    if not self.guided then
        return
    end
    local joined = { [185] = "combined", [356] = "combined", [393] = 165 }
    local ids = {}
    for _, skill in ipairs(skills) do
        ids[skill.id] = true
    end
    if not ids[self.guided] then
        local other = self.guided == "combined" and (ids[356] and 356 or 185) or joined[self.guided]
        self.guided = other and ids[other] and other or nil
        self.lastGuided = self.guided
    end
    self.farmingEnabled = self.guided ~= nil and self.guided == self.selectedSkill or nil
end

-- What is left to do for a batch, by kind: { kind, item, missing, total, have,
-- map, vendor, place, text }.
function View:procurement(result, skillID)
    local platform, prices = self.core.platform, self.core.prices
    local plan = result.plan or self:batchPlan(result, skillID)
    local groups = {}
    local function add(row)
        groups[row.kind] = groups[row.kind] or {}
        table.insert(groups[row.kind], row)
    end
    if not plan then
        return groups
    end
    for id, units in pairs(plan.bank) do
        local total = plan.used[id]
        add({
            kind = "withdraw",
            item = id,
            missing = units,
            total = total,
            have = total - units,
            place = L.farmBank,
        })
    end
    if groups.withdraw then
        table.sort(groups.withdraw, function(a, b)
            return a.item < b.item
        end)
    end
    for _, entry in ipairs(plan.missing) do
        local id, missing = entry[1], entry[2]
        local have, unit = plan.used[id] or 0, prices:unit(id)
        local row = { item = id, missing = missing, have = have, total = have + missing, kind = "purchase" }
        local source, place = plan.sources[id], result.places[id]
        if source == "vendor" then
            local vendor = addon.RewardRecipeMaterials.guidamiMerchantSource(platform, id)
            row.vendor = vendor
            row.place = vendor and vendor.city and addon.Widgets.display(vendor.city) or nil
            row.text = vendor and L.guidamiFacts.vendor:format(Names.npc(vendor.name)) or nil
        elseif source == "gather" then
            row.kind, row.place, row.map, row.text = "gather", place.zone, place.map, place.text
        end
        if unit and source ~= "vendor" then
            local price = L.guidamiFacts.auction:format(prices:money(unit.price * missing))
            row.text = row.text and row.text .. "\n" .. price or price
        elseif not unit and row.kind == "purchase" then
            row.text = L.guidamiFacts.auctionUnread
        end
        add(row)
    end
    for _, entry in ipairs(plan.made) do
        add({
            kind = "convert",
            item = entry.item,
            missing = entry.quantity,
            skill = entry.make.skill or skillID,
            swap = entry.make.swap,
            text = (entry.make.swap and L.makeSwap or L.makeYourself):format(
                entry.quantity,
                itemLabel(platform, entry.item)
            ),
        })
    end
    return groups
end

local function lessonText(self, recipe, npc, zone)
    local prices, labels, lines = self.core.prices, L.guidamiFacts, {}
    local cost, seen = self:learningPrice(recipe)
    if zone then
        lines[#lines + 1] = labels.zone:format(zone)
    end
    if npc and labels[recipe.source] then
        lines[#lines + 1] = labels[recipe.source]:format(Names.npc(npc))
    end
    if cost and prices then
        local text = recipe.source == "auction" and labels.auction or seen and labels.cost or labels.listed
        lines[#lines + 1] = text:format(prices:money(cost))
    end
    return lines[1] and table.concat(lines, "\n") or nil
end

-- The current step of a profession for the Guidami window, from what the page
-- just worked out. Nil when there is nothing left to do.
function View:pathState(selected, profile, faction, level)
    local evidence, platform = self.evidence, self.core.platform
    local kinds, titles, step = L.professionStepKinds, L.professionStepTitles, L.professionNext
    local skill = selected.cooking or selected
    local progress, result = evidence.progress, evidence.result
    local shared = evidence.combined
    local state = { path = true, counted = true, lines = {}, left = 1 }
    local recipe = result and result.recipe
    local name = recipe and addon.Widgets.display(Names.recipe(recipe.name))
    local function zoneOf(map)
        local zone = destinationName(platform, map)
        return zone and addon.Widgets.display(zone) or nil
    end
    local function to(kind, title, map, npc, source)
        state.action, state.kind, state.title = kind, kinds[kind] or kinds.next, title
        state.place = zoneOf(map)
        if addon.isInteger(map, 1, 100000) then
            local exact = source and source.map == map and source or {}
            state.map = {
                map = map,
                x = exact.x,
                y = exact.y,
                label = npc and Names.npc(npc) or nil,
                quest = exact.quest,
            }
        end
    end
    local lesson = result and result.learn
    local pending = shared and (shared.state == "verifyRecipe" or shared.state == "learn") and shared.stage
    if pending then
        to(
            "trainer",
            step.learn:format(addon.Widgets.display(Names.recipe(pending.batch.name))),
            pending.map,
            pending.vendor
        )
        state.facts = pending.vendor and L.guidamiFacts.vendor:format(Names.npc(pending.vendor)) or nil
        state.item = pending.recipe
    elseif
        shared
        and shared.state ~= "cap"
        and shared.stage
        and not (shared.state == "cook" or shared.state == "bridgeCook")
    then
        -- Fish first: the food of this stage needs it.
        local stage, craft = shared.stage, shared.craft
        local need = craft and craft.reagents and craft.reagents[1]
        local fish = itemLabel(platform, stage.raw)
        skill = selected.fishing or skill
        to("gather", L.homeGatherFish:format(fish), stage.map)
        state.gather = { skill = 356, item = stage.raw, map = stage.map }
        state.item = stage.raw
        if need then
            local total = need.need * (craft.craftCount or 1)
            state.lines[1] =
                { id = stage.raw, name = fish, have = math.min(need.have or 0, total), need = total }
            state.left = math.max(1, total - (need.have or 0))
        end
        state.next = { title = step.craft:format(addon.Widgets.display(Names.recipe(stage.batch.name))) }
    elseif recipe and (lesson or progress.state == "trainer") then
        local place = result.place or progress.source or {}
        local source = lesson or evidence.recipe or recipe
        local npc, map = place.npc or source.npc, place.map
        to(source.source == "auction" and "purchase" or "trainer", step.learn:format(name), map, npc, place)
        state.facts = lessonText(self, source, npc, state.place)
        state.item = source.pattern or recipe.item
        state.next = { title = step.craft:format(name) }
    elseif recipe and result.reagents and result.reagents[1] then
        local groups, count = self:procurement(result, skill.id), result.craftCount or 1
        local craft = titles.craft:format(count, name)
        local order = {}
        for _, kind in ipairs({ "withdraw", "gather", "purchase", "convert" }) do
            order[#order + 1] = groups[kind]
        end
        local function titleOf(rows)
            local row = rows[1]
            if rows[2] then
                return titles[row.kind]
            end
            local text = row.kind == "gather" and L.guidamiProcure or titles[row.kind .. "One"]
            return text:format(row.missing, itemLabel(platform, row.item))
        end
        local rows = order[1]
        if rows then
            local first, facts = rows[1], {}
            to(first.kind, titleOf(rows), first.map)
            state.place, state.item, state.left = first.place, first.item, first.missing
            state.gather = first.kind == "gather" and gatherRequest(first.item, first.map) or nil
            state.vendor = first.vendor
            state.openProfession, state.opens = first.kind == "convert" and not first.swap, first.skill
            if first.vendor then
                local vendor = first.vendor
                state.map = {
                    map = vendor.map,
                    x = vendor.x and vendor.x * 100,
                    y = vendor.y and vendor.y * 100,
                    label = Names.npc(vendor.name),
                }
            end
            for _, row in ipairs(rows) do
                facts[#facts + 1] = row.text
                if row.total then
                    state.lines[#state.lines + 1] = {
                        id = row.item,
                        name = itemLabel(platform, row.item),
                        have = row.have,
                        need = row.total,
                    }
                end
            end
            state.facts = facts[1] and table.concat(facts, "\n") or nil
            local after = order[2]
            state.next = after and { title = titleOf(after), place = after[1].place } or { title = craft }
        else
            to("craft", craft)
            state.item, state.recipe, state.openProfession = recipe.item, recipe.id, true
            local coming = evidence.steps and evidence.steps[2]
            state.next = coming
                    and { title = step.craft:format(addon.Widgets.display(Names.recipe(coming.recipe.name))) }
                or nil
            state.facts = (result.fire or skill.id == 185) and L.professionNeedsFire or nil
        end
    else
        -- No recipe: gathering, a rank to learn, or a level to reach.
        local text = nextStepLine(self.core, profile, faction, level, skill, self.capital, self.capture)
        progress = addon.RewardRecipeMaterials.localProgress(
            addon.RewardRecipeMaterials.progress(profile, faction, level, skill.id),
            skill.id,
            self.capital
        )
        if not text or progress.state == "complete" then
            return nil
        end
        local rank = progress.state == "trainer" or progress.state == "book" or progress.state == "quest"
        local zone, names
        if
            not rank
            and faction == "Horde"
            and skill.rank < skill.maximum
            and (skill.id == 182 or skill.id == 186 or skill.id == 393 and not progress.npc)
        then
            zone, names = addon.GatheringAdvisor.zone(self.core, skill.id, skill.rank)
        end
        local area = zone and zoneOf(zone)
        local gathers = area
            or progress.state == "gather"
            or progress.state == "fishingPractice"
            or progress.fishingHint
        if rank then
            to("trainer", text, progress.map, progress.trainer, progress.source)
            local private, prices = self.core.private, self.core.prices
            local cost, seen
            if private and prices and progress.target then
                cost, seen = private:rankCost(skill.id, progress.target)
            end
            state.facts = cost
                and (seen and L.guidamiFacts.cost or L.guidamiFacts.listed):format(prices:money(cost))
        elseif gathers then
            to("gather", area and step.gatherZone:format(area) or text, zone or progress.map)
            state.gather = { skill = skill.id == 185 and 356 or skill.id, map = zone or progress.map }
            names = area and names and names[1] and names or nil
            for index, resource in ipairs(names or {}) do
                names[index] = skill.id == 393 and Names.npc(resource, true)
                    or addon.Widgets.display(resource)
            end
            state.facts = names and L.guidamiLookFor:format(table.concat(names, ", "))
                or progress.fishingHint and L[progress.fishingHint]
                or skill.id == 393 and not progress.npc and L.rewardSkinningStart
                or nil
        else
            to("next", text, progress.map, progress.trainer, progress.source)
            state.openProfession = skill.rank < skill.maximum
        end
    end
    local api = platform.api
    state.icon = state.item
            and platform:read(api.C_Item and api.C_Item.GetItemIconByID or api.GetItemIcon, state.item)
        or recipe and platform:read(
            api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
            recipe.id
        )
        or professionArt[skill.id]
    if state.item then
        self:requestRouteItem(state.item)
    end
    state.profession, state.skill = skillName(skill), state.opens or skill.id
    state.rank, state.maximum = skill.rank, skill.maximum
    return state
end

-- Guidami for the professions without the guided Leatherworking batch.
function View:presentGuidami(selected, profile, faction, level)
    if self.inspectedStage or not self.evidence then
        -- Another stage is on show: the followed step does not change.
        self:presentToggle()
        return
    end
    local state = self:pathState(selected, profile, faction, level)
    self.guidamiState, self.guidamiInputsPending = state, nil
    self.farmDiagnostic = state
            and {
                mode = self.farmingEnabled and "on" or "off",
                action = state.action,
                zone = state.action == "gather" and state.map or nil,
                vendor = state.vendor,
                left = state.left,
                text = state.title,
                icon = state.icon,
            }
        or nil
    local enabled = not self.core.settings or self.core.settings.guidamiEnabled ~= false
    self.guideToggle:SetShown(state ~= nil and enabled)
    self:presentToggle()
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    local profile = core.profiles:localProfile(owner)
    local professions, recipes = profile and profile.professions, profile and profile.recipes
    local bags = core.upgrades.bagRevision or 0
    local localMap = self.selectedSkill == 165 and core.farmLocalMap or nil
    local record = self.selectedSkill == 165
            and core.private
            and type(core.private.record) == "function"
            and core.private:record()
        or nil
    local inventory = record and record.farmInventory
    local pending = record and record.farmPending or {}
    local withdrawal = record
            and type(core.private.farmWithdrawal) == "function"
            and core.private:farmWithdrawal(record)
        or nil
    local activities = core.activities
    local captured = professionCaptures(activities, owner)
    local priorCapture = captured and captured[self.selectedSkill]
    local capital = addon.RewardRecipeMaterials.preferredCapital(core.platform)
    local member = core.roster and core.roster.members[owner]
    local level = member and member.level
    if self.owner ~= owner or self.guild ~= core.guild then
        self.showRecipe, self.selectedSkill, self.combined = nil, nil, nil
        self.lastOpenedSkill, self.choiceFocus = nil, nil
        self.inspectedStage = nil
        self.materialPlan.selection, self.materialPlan.shown = {}, nil
        self.threadUseAuction = nil
        self.guidamiStarted, self.lastGuided, self.guidamiState = nil, nil, nil
        self:setGuidamiActive(false)
        self.farmMetrics = nil
    end
    if
        not force
        and self.fresh
        and self.owner == owner
        and self.guild == core.guild
        and self.skill == professions
        and self.recipes == recipes
        and self.bags == bags
        and self.farmLocalMap == localMap
        and farmCacheMatches(self, record)
        and self.farmWithdrawal == withdrawal
        and self.level == level
        and self.capture == priorCapture
        and self.capital == capital
        and self.priceRevision == (core.prices and core.prices.revision)
        and self.learningRevision == (core.private and core.private.learningRevision)
    then
        if self.farmMetrics and self.farmDiagnostic and self.farmingEnabled then
            self.farmMetrics.hits = self.farmMetrics.hits + 1
        end
        return
    end
    self.fresh, self.owner, self.guild, self.skill, self.recipes, self.bags =
        true, owner, core.guild, professions, recipes, bags
    self.level, self.farmLocalMap, self.capital = level, localMap, capital
    self.learningRevision = core.private and core.private.learningRevision
    self.priceRevision = core.prices and core.prices.revision
    self.farmBags, self.farmBank, self.farmMail =
        inventory and inventory.bags, inventory and inventory.bank, inventory and inventory.mailbox
    self.farmBagsPending, self.farmBankPending, self.farmMailPending =
        pending.bags == true, pending.bank == true, pending.mailbox == true
    self.farmWithdrawal = withdrawal
    self.legacyGuide:Show()
    self.guideToggle:Hide()
    self.previewItem = nil
    self.nativeRecipeID = nil
    self.nativeRecipe:Hide()
    self.nativeRecipeStatus:Hide()
    self.guardianSources = nil
    self:refreshGuardianSources()
    self.threadHint = nil
    self.threadChoice:Hide()
    if not core:verified() then
        self.farmDiagnostic = nil
        self:closeFarmingMap()
        if self.farmingPanel then
            self.farmingPanel.frame:Hide()
        end
        Theme.setText(self.body, L.unavailable)
        self.skills, self.combined, self.selectedSkill = nil, nil, nil
        self.guide:Hide()
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        Theme.setText(self.choiceMessage, L.unavailable)
        self.choiceMessage:Show()
        self.learning:show(nil, professionArt)
        self:presentSkills({})
        self:presentEvidence({})
        self.details:Hide()
        self.materials:Hide()
        self:layout()
        return
    end
    local platform = core.platform
    local model = addon.RewardRecipeMaterials
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    -- The local profile already merges partial observations by character.
    local skills = model.skills(profile)
    local cooking, fishing, leatherworking, skinning
    for index, skill in ipairs(skills) do
        if skill.id == 185 then
            cooking = index
        elseif skill.id == 356 then
            fishing = index
        elseif skill.id == 165 then
            leatherworking = skill
        elseif skill.id == 393 then
            skinning = index
        end
    end
    local previous = self.selectedSkill
    -- With Cooking complete, Fishing goes on alone.
    if cooking and fishing and not (addon.isInteger(skills[cooking].rank, 300, 100000)) then
        skills[cooking] = { id = "combined", cooking = skills[cooking], fishing = skills[fishing] }
        table.remove(skills, fishing)
        if previous == 185 or previous == 356 then
            previous = "combined"
        end
    elseif previous == "combined" then
        previous = fishing and 356 or cooking and 185
    end
    if skinning and farmingAvailable(leatherworking, faction) then
        -- Look up the live index after any Cooking/Fishing replacement.
        for index, skill in ipairs(skills) do
            if skill.id == 393 then
                skinning = index
            end
        end
        local combined = {}
        for key, value in pairs(leatherworking) do
            combined[key] = value
        end
        combined.farmingSkinning = skills[skinning]
        for index, skill in ipairs(skills) do
            if skill == leatherworking then
                skills[index] = combined
            end
        end
        table.remove(skills, skinning)
        if previous == 393 then
            previous = 165
        end
    end
    self.skills = skills
    if not previous then
        self:summarizeSkills(skills, profile, faction, level)
    end
    local selected
    for _, skill in ipairs(skills) do
        if skill.id == previous then
            selected = skill
            break
        end
    end
    self.selectedSkill = selected and selected.id
    self:keepGuided(skills)
    self.combined = self.selectedSkill == "combined"
    self.capture = captured and captured[self.selectedSkill]
    if not self.capture or type(self.capture.recipes) ~= "table" then
        self.threadUseAuction = nil
    end
    self:presentSkills(skills)
    self.guide:SetShown(selected ~= nil and not self.materialPlan.shown)
    local missing = not selected
            and addon.ProfessionLearning.missing(
                -- A character without professions has no saved reading yet.
                professions or addon.ProfileReader.professions(core.platform, 0, nil, true),
                playerClass(core.platform),
                capital
            )
        or nil
    local learning = self.learning:show(missing, professionArt)
    self.choiceMessage:SetShown(#skills == 0 and not learning)
    if not selected then
        self.farmDiagnostic = nil
        self:closeFarmingMap()
        if self.farmingPanel then
            self.farmingPanel.frame:Hide()
        end
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        Theme.setText(self.choiceMessage, L.rewardProfessionNone)
        self:layout()
        return
    end
    self:presentBanner(selected)
    if farmingAvailable(selected, faction) then
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        self:presentFarming(selected, faction, level, record, withdrawal)
        return
    end
    self:closeFarmingMap()
    if self.farmingPanel then
        self.farmingPanel.frame:Hide()
    end
    self.evidence = nil
    self:presentPath(selected, profile, faction, level, captured)
    self:presentGuidami(selected, profile, faction, level)
end

-- The page of a profession without the guided Leatherworking batch.
function View:presentPath(selected, profile, faction, level, captured)
    local core, platform, model = self.core, self.core.platform, addon.RewardRecipeMaterials
    self.gather:Hide()
    local recipes = profile and profile.recipes
    local function bagStock(id)
        return bagCount(platform, id)
    end
    local route = model.leatherworkingRoute(selected, faction, self.inspectedStage)
    self.route = route
    self.routeNav:SetShown(route ~= nil)
    self.openMaterialPlan:SetShown(route ~= nil and selected.rank < 300)
    self.materialPlan.shown = route ~= nil and self.materialPlan.shown
    self.materialPlan.frame:SetShown(self.materialPlan.shown == true)
    self.guide:SetShown(not self.materialPlan.shown)
    if self.materialPlan.shown then
        self:presentLeatherMaterialPlan(selected, route, recipes, bagStock)
        return
    end
    if route then
        self.routeButtons[1]:SetEnabled(route.index > route.current)
        self.routeButtons[2]:SetEnabled(self.inspectedStage ~= nil)
        self.routeButtons[3]:SetEnabled(route.index < route.last)
        Theme.setText(
            self.routeCaption,
            (self.inspectedStage and L.rewardLeatherRoutePreview or L.rewardLeatherRouteFollowing):format(
                route.index,
                route.last,
                route.minimum,
                route.target
            )
        )
        if self.inspectedStage and route.index ~= route.current then
            self:presentLeatherPreview(selected, recipes, route)
            return
        end
    end
    local nextPoints, choice
    if self.combined then
        local step
        step, nextPoints, choice =
            Choice.combined(core, profile, faction, level, captured and captured[185], bagStock)
        if not nextPoints then
            if faction == "Horde" then
                self:presentGather(selected.fishing or selected)
            end
            self:presentCombined(localUnlocks(step, self.capital), choice)
            return
        end
        -- Another recipe than the fish one: the rest is the page of Cooking.
        selected = selected.cooking
    end
    local routes = addon.ProfessionRoutes
    local routeStep = routes
        and selected.rank ~= selected.maximum
        and routes.step(selected, faction, self.inspectedStage)
    if routeStep then
        self.route = routeStep
        self.routeNav:Show()
        self:presentRoute(selected, routeStep, recipes, bagStock)
        return
    end
    local progress =
        model.localProgress(model.progress(profile, faction, level, selected.id), selected.id, self.capital)
    local lines = {}
    local belowCap = selected
        and progress.state ~= "miningUnknown"
        and progress.state ~= "observationUnknown"
        and selected.rank < selected.maximum
    if belowCap and not nextPoints and selected.id ~= 186 and selected.id ~= 393 then
        nextPoints, choice = Choice.nextPoints(core.prices, selected, self.capture, bagStock, progress.recipe)
        nextPoints = model.savedGuardianBatch(selected, progress, recipes, nextPoints, bagStock) or nextPoints
    end
    local observed = nextPoints and nextPoints.recipe
    local learned = recipes and recipes[165] and recipes[165].values
    local displayed = observed or progress.recipe
    if
        displayed
        and displayed.id == 7156
        and (observed or learned and learned[displayed.id])
        and guardianOpener(platform)
    then
        self.nativeRecipeID = displayed.id
        self.nativeRecipe:Show()
    end
    if faction == "Horde" and nextPoints and nextPoints.craftCount and nextPoints.recipe.id == 7156 then
        for _, reagent in ipairs(nextPoints.reagents or {}) do
            if reagent.id == 4291 then
                self.guardianSources =
                    { have = reagent.have, need = reagent.need, crafts = nextPoints.craftCount }
                self:refreshGuardianSources()
                break
            end
        end
    end
    -- Below the cap a verified craft or shortage is actionable; at the cap
    -- show only rank unlock information, never craft or material advice.
    local state = nextPoints and nextPoints.state
    local rankAction = progress.state ~= "unsupported"
    if not selected then
        lines[#lines + 1] = L.rewardProfessionNone
    elseif progress.state == "miningGather" then
        lines[#lines + 1] = L[progress.miningHint]
    elseif progress.state == "miningUnknown" then
        lines[#lines + 1] = L.rewardMiningUnknown
    elseif state == "learn" then
        local learn, place = nextPoints.learn, nextPoints.place
        lines[1] = L.farmLearnRecipe:format(addon.Widgets.display(Names.recipe(learn.name)))
        lines[2] = routeLearning(platform, { recipe = learn }, place, self:learningText(learn))
        progress = {
            skill = selected,
            state = "trainer",
            source = place,
            map = place and place.map,
            trainer = place and place.npc,
        }
    elseif
        selected.id == 129
        and selected.rank == 225
        and selected.maximum == 300
        and nextPoints
        and nextPoints.craftCount
        and nextPoints.recipe.id == 10840
    then
        local reagent = nextPoints.reagents[1]
        local count = nextPoints.craftCount
        local cloth = addon.NameCatalog.itemName(platform, reagent.id) or L.rewardFirstAidMageweaveCloth
        cloth = addon.Widgets.display(cloth)
        if reagent.have == nil then
            lines[1] = L.rewardFirstAidVerifyCloth:format(cloth)
        elseif reagent.have < reagent.need * count then
            lines[1] = L.rewardFirstAidGetCloth:format(reagent.need * count - reagent.have, cloth)
        else
            lines[1] =
                L.farmCraftAction:format(count, addon.Widgets.display(Names.recipe(nextPoints.recipe.name)))
        end
    elseif state == "savedBatch" then
        lines[#lines + 1] = L.rewardGuardianSavedBatch
    elseif state == "covered" then
        if not nextPoints.orangeBatch or prominentStep[self.selectedSkill] then
            lines[#lines + 1] = L.rewardProfessionStretchCovered:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        end
    elseif state == "short" then
        if not nextPoints.orangeBatch or prominentStep[self.selectedSkill] then
            lines[#lines + 1] = L.rewardProfessionStretchShort:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        end

        if nextPoints.coveredAlternative then
            lines[#lines + 1] = L.rewardProfessionCoveredAlternative:format(
                addon.Widgets.display(Names.recipe(nextPoints.coveredAlternative.name))
            )
        end
        local _, _, materials = model.mediumKitSources(nextPoints, profile, faction, level)
        if not self.guardianSources and materials and #materials > 0 then
            self.threadHint = {
                lines = lines,
                index = #lines + 1,
                materials = materials,
            }
            lines[#lines + 1] = materialLines(self, materials)
            if hasPrintableAuctionAlternative(materials) then
                self.threadChoice:Show()
            else
                self.threadHint = nil
                self.threadChoice:Hide()
            end
        end
        if (not materials or #materials == 0) and progress.state == "craft" and selected.id ~= 165 then
            local ids = {}
            for id in pairs(nextPoints.shortages) do
                ids[#ids + 1] = id
            end
            table.sort(ids)
            for _, id in ipairs(ids) do
                lines[#lines + 1] =
                    L.rewardMaterialSourceUnknown:format(itemLabel(platform, id), nextPoints.shortages[id])
            end
        end
    elseif progress.state == "firstAidStarter" then
        local recipe = progress.recipe
        lines[#lines + 1] = L.rewardProfessionCheckCraft:format(
            skillName(selected),
            addon.Widgets.display(Names.recipe(recipe.name))
        )
        lines[#lines + 1] = recipe.cloth
                and L.rewardFirstAidBandageReagent:format(recipe.clothCount, Names.item(recipe.cloth))
            or L.rewardFirstAidLinenReagents
        local group = recipes and recipes[selected.id]
        local bandageLearned = group and group.values and group.values[recipe.id]
        local bandageObserved = nextPoints and nextPoints.recipe and nextPoints.recipe.id == recipe.id
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
        elseif state == "gated" then
            lines[#lines + 1] = L.rewardProfessionStretchGated
        end
        if not bandageLearned and not bandageObserved then
            lines[#lines + 1] = recipe.pattern
                    and L.rewardFirstAidBandageManual:format(recipe.pattern, Names.npc(progress.trainer))
                or L.rewardFirstAidLinenTrainer
        end
    elseif progress.state == "fishingPractice" then
        lines[#lines + 1] = L.rewardFishingArtisanPractice
    elseif progress.state == "cookingPractice" then
        local recipe = progress.recipe
        lines[#lines + 1] = L.rewardProfessionCheckCraft:format(
            skillName(selected),
            addon.Widgets.display(Names.recipe(recipe.name))
        )
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
        elseif state == "gated" then
            lines[#lines + 1] = L.rewardProfessionStretchGated
        end
        if
            recipe.sourceHint and not (nextPoints and nextPoints.recipe and nextPoints.recipe.id == recipe.id)
        then
            lines[#lines + 1] = L[recipe.sourceHint]
        end
        local ingredients = {}
        for _, id in ipairs(recipe.reagents) do
            local name = addon.NameCatalog.itemName(platform, id) or L.rewardCookingPracticeItems[id]
            ingredients[#ingredients + 1] =
                L.rewardCookingPracticeMaterial:format(addon.Widgets.display(name))
        end
        lines[#lines + 1] = L.rewardCookingPracticeReagents:format(table.concat(ingredients, ", "))
    elseif progress.state == "gather" then
        if progress.npc then
            local zone = destinationName(platform, progress.map)
            if selected.rank >= 295 then
                lines[#lines + 1] = L.rewardSkinningFinal:format(Names.npc(progress.npc, true), zone)
            else
                lines[#lines + 1] = L.rewardSkinningTarget:format(
                    Names.npc(progress.npc, true),
                    zone,
                    progress.minimumLevel,
                    progress.maximumLevel
                )
            end
        else
            lines[#lines + 1] = L.rewardSkinningStart
        end
    elseif progress.state == "craft" then
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
            lines[#lines + 1] = L.rewardProfessionVerifyBags:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        else
            if state == "gated" then
                lines[#lines + 1] = L.rewardProfessionStretchGated
            end
            local recipe = progress.recipe
            local name = addon.Widgets.display(Names.recipe(recipe.name))
            lines[#lines + 1] = L.rewardProfessionCheckCraft:format(skillName(selected), name)
            if recipe.source == "trainer" then
                lines[#lines + 1] = progress.trainer
                        and L.rewardProfessionCheckCraftAtTrainer:format(Names.npc(progress.trainer))
                    or L.rewardProfessionCheckCraftTrainer
            elseif recipe.pattern then
                local source = recipe.source == "vendor" and L.rewardProfessionPatternVendor
                    or L.rewardProfessionPatternDrop
                local pattern = addon.NameCatalog.itemName(platform, recipe.pattern)
                pattern = pattern and addon.Widgets.display(pattern) or L.rewardProfessionPattern:format(name)
                lines[#lines + 1] = source:format(pattern, Names.npc(recipe.npc))
            end
            if state == "uncaptured" and model.canReadCrafts(platform, selected.id) then
                lines[#lines + 1] = L.rewardProfessionAcquireData
            end
        end
    elseif progress.state == "book" then
        local source = progress.book
        local zone = destinationName(platform, progress.map)
        local title = addon.NameCatalog.itemName(platform, source.item) or Names.item(source.title)
        lines[#lines + 1] = zone
                and L.rewardProfessionBookZone:format(
                    addon.Widgets.display(title),
                    Names.npc(source.npc),
                    addon.Widgets.display(zone)
                )
            or L.rewardProfessionBook:format(addon.Widgets.display(title), Names.npc(source.npc))
    elseif progress.state == "quest" then
        local source = progress.source
        local zone = destinationName(platform, progress.map)
        local title = addon.NameCatalog.questName(platform, source.quest)
            or Names.quest(source.quest, source.title)
        lines[#lines + 1] = zone
                and L.rewardProfessionQuestZone:format(
                    Names.npc(source.npc),
                    addon.Widgets.display(zone),
                    addon.Widgets.display(title)
                )
            or L.rewardProfessionQuest:format(Names.npc(source.npc), addon.Widgets.display(title))
    elseif progress.state == "trainer" then
        local zone = destinationName(platform, progress.map)
        lines[#lines + 1] = zone
                and L.rewardProfessionTrainerZone:format(
                    Names.npc(progress.trainer),
                    addon.Widgets.display(zone)
                )
            or L.rewardProfessionTrainer:format(Names.npc(progress.trainer))
    elseif rankAction or not belowCap then
        local status = L.rewardProfessionProgressState[progress.state]
        lines[#lines + 1] = progress.requirement and status:format(progress.requirement) or status
    elseif state == "unknown" then
        lines[#lines + 1] = L.rewardProfessionStretchUnknown
    elseif state == "gated" then
        lines[#lines + 1] = L.rewardProfessionStretchGated
    elseif state == "uncaptured" and model.canReadCrafts(platform, selected.id) then
        lines[#lines + 1] = L.rewardOpenProfession:format(skillName(selected))
    elseif not progress.fishingHint then
        lines[#lines + 1] = L.rewardProfessionStretchUnconfirmed
    end
    if progress.fishingHint then
        table.insert(lines, 1, L[progress.fishingHint])
    end
    -- Below the cap, Herbalism and Mining past the Copper/Tin hints get the
    -- representative gathering zone for their rank.
    local gatherZone, names, other
    if
        faction == "Horde"
        and belowCap
        and (selected.id == 182 or (selected.id == 186 and progress.state ~= "miningGather"))
    then
        gatherZone, names, other = addon.GatheringAdvisor.zone(core, selected.id, selected.rank)
    end
    local gatherName = gatherZone and destinationName(platform, gatherZone)
    if gatherName then
        table.insert(lines, 1, L.activityGather:format(addon.Widgets.display(gatherName)))
        local otherName = destinationName(platform, other)
        if names and otherName then
            for index, name in ipairs(names) do
                names[index] = addon.Widgets.display(name)
            end
            table.insert(
                lines,
                2,
                L.gatherLookFor:format(table.concat(names, ", "), addon.Widgets.display(otherName))
            )
        end
    end
    if gatherName and progress.state ~= "trainer" then
        -- Until the next rank is within reach the map opens where to gather.
        progress = { skill = progress.skill, state = "gather", map = gatherZone }
    end
    self:presentEvidence(progress, nextPoints, recipes)
    if self.batch and not prominentStep[self.selectedSkill] and (state == "covered" or state == "short") then
        lines[1] = ""
    end
    local stock = not self.batch and nextPoints and nextPoints.leatherworkingStock
    if stock and (state == "covered" or state == "short") then
        leatherworkingRow(lines, itemLabel(platform, 4304), stock.thick)
        leatherworkingRow(lines, itemLabel(platform, 4291), stock.silken)
        if
            state == "short"
            and nextPoints.shortages[4304]
            and model.thickLeatherFeralas(profile, faction, level)
        then
            lines[#lines + 1] = L.rewardLeatherworkingThickFeralas
        end
    end
    if nextPoints and nextPoints.fire then
        lines[#lines + 1] = L.professionNeedsFire
    end
    if state ~= "learn" then
        self:addPlaceLines(lines, nextPoints, selected.id)
    end
    if faction == "Horde" then
        self:presentGather(selected, state ~= "learn" and nextPoints, progress.state == "gather")
    end
    self:addPriceLines(lines, nextPoints, choice)
    local detailsText = table.concat(lines, "\n"):gsub("^\n+", "")
    Theme.setText(self.body, detailsText)
    self.step:SetShown(not self.batch or detailsText ~= "")
    local smithSelected = belowCap and selected.id == 164
    self.details:SetShown(smithSelected == true)
    self.materials:SetShown(smithSelected == true and self.showRecipe == true)
    Theme.setText(
        self.details,
        self.showRecipe and L.rewardProfessionHideMaterials or L.rewardProfessionMaterialCheck
    )
    if not smithSelected or not self.showRecipe then
        self:layout()
        return
    end
    local result = model.blacksmith(profile, platform)
    lines = { L.rewardRecipeExample, L.rewardRecipeState[result.recipeState] }
    for _, item in ipairs(result.materials) do
        local name = L.rewardMaterialNames[item.itemID]
        local detail = item.state == "missing" and L.rewardMaterialShort:format(item.missing)
            or L.rewardMaterialState[item.state]
        lines[#lines + 1] = L.rewardMaterialLine:format(name, item.required, detail)
    end
    local hint = result.hint
    if hint then
        lines[#lines + 1] = hint.action and L[hint.action]:format(addon.Widgets.display(hint.name))
            or L[hint.reason]
    elseif result.materialsState == "known" and not result.requirementsMet then
        lines[#lines + 1] = L.rewardCraftRequirementsUnknown
    end
    Theme.setText(self.materials, table.concat(lines, "\n"))
    self:layout()
end
