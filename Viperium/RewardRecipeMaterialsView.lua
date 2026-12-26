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
    elseif selected.gathering then
        rows = { selected, selected.gathering }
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

-- The sentences of the step, then its facts; returns the height of the card.
function View:stepHeight(width)
    local text = self.body:GetText() or ""
    local height = text ~= "" and 34 + self.body:GetStringHeight() or 24
    local facts = self.stepFacts
    if facts:IsShown() then
        height = height + 10
        facts:ClearAllPoints()
        facts:SetPoint("TOPLEFT", 12, -height)
        height = height + facts:arrange(width - 24) + 7
    end
    return height + 9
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
        action.facts:SetPoint("TOPLEFT", 46, -38 - labelHeight)
        local inside = 46 + labelHeight + action.facts:arrange(inner - 58)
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
    if farm.complete:IsShown() then
        local height = farm.complete:GetStringHeight() + 12
        put(farm.complete, pad, y, inner, height)
        y = y + height + 8
    end
    if farm.lastReading:IsShown() then
        local height = farm.lastReading:arrange(inner)
        put(farm.lastReading, pad, y + 4, inner, height)
        y = y + height + 16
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
        local height = farm.priceNote:arrange(rightWidth - 2 * pad)
        put(farm.priceNote, rightX + pad, ry + 12, rightWidth - 2 * pad, height)
        ry = ry + height + 16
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
    -- Behind a closed window nobody sees it: laid out once, when it opens.
    if self.quiet == false then
        self.layoutDue = true
        return
    end
    self.layoutDue = nil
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
        place(self.step, self:stepHeight(width))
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
        local right = self.batch and not compact and type(row.batchColumns) == "table" and -215 or -8
        local switched = type(row.source) == "table"
        if switched then
            row.source:SetPoint("RIGHT", right, 0)
            row.label:SetPoint(
                "TOPRIGHT",
                right - (row.source:IsShown() and row.source:GetWidth() + 8 or 0),
                -4
            )
        end
        if type(row.batchColumns) == "table" then
            if not switched then
                row.label:SetPoint("TOPRIGHT", right, -4)
            end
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
        place(self.step, self:stepHeight(width))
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
        -- Raccogli or Asta, as chosen for each material.
        farmSource = {},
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
    body:SetSpacing(3)
    self.stepFacts = addon.Facts.new(step)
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

-- Shared with the files of the single pages, loaded after this one.
View.ui = {
    bagCount = bagCount,
    cardBand = cardBand,
    destinationName = destinationName,
    guardianOpener = guardianOpener,
    hasPrintableAuctionAlternative = hasPrintableAuctionAlternative,
    itemLabel = itemLabel,
    itemRow = itemRow,
    materialLines = materialLines,
    professionArt = professionArt,
    professionCaptures = professionCaptures,
    prominentStep = prominentStep,
    recipeLearned = recipeLearned,
    setCardRank = setCardRank,
    showTrainer = showTrainer,
    skillName = skillName,
    skillRank = skillRank,
    stepCard = stepCard,
    styled = styled,
    titleStyle = titleStyle,
    trainerSource = trainerSource,
    wrapped = wrapped,
}
