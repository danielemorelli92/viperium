local _, addon = ...
-- The page of the professions: its parts, where they stand and the cards of the
-- professions to choose from.
local L, Theme, Art = addon.L, addon.Theme, addon.Art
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

local Board = addon.ProfessionBoard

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

-- The names asked of each client: true until the answer, then false. Each item is
-- asked for once: one that the client does not know keeps its number.
local asked = setmetatable({}, { __mode = "k" })

local function requestName(platform, id)
    local request = platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID
    local names = asked[platform] or {}
    asked[platform] = names
    if type(request) == "function" and names[id] == nil then
        names[id] = true
        platform:read(request, id)
    end
end

--- Whether the item just loaded is one whose name was asked for.
local function nameArrived(platform, id)
    local names = asked[platform]
    if not names or not names[id] then
        return false
    end
    names[id] = false
    return true
end

-- The name of an item as shown: the client's, the catalogue's or its number.
local function itemLabel(platform, id)
    local name = addon.NameCatalog.itemName(platform, id)
    if not name then
        requestName(platform, id)
    end
    return addon.Widgets.display(name or View.materialName(id) or "#" .. id)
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
        return addon.ProfessionAdvice.located(source)
    end
    if addon.isInteger(map, 1, 100000) and npc then
        return addon.ProfessionAdvice.located({ map = map, npc = npc })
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

--- "Apri Cucina" in the card of a step (`presentOpener`). Without a recipe to
--- craft the window is only read, and closes again by itself.
function View:openerButton(parent)
    local button
    button = Theme.button(parent, "", 170, 28, function()
        local state = button.state
        if not self.pane:IsVisible() or not state then
            return
        elseif state.recipe and self.openProfession then
            self.openProfession(state)
        else
            self.core.recipes:openProfession(state.skill)
        end
    end)
    Board.button(button, "secondary")
    button:Hide()
    return button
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
    addon.FollowButton.set(self.follow, addon.Guides.id("profession", rows[1].id))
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
    Theme.setText(self.guideCaption, (#rows > 1 and L.professionSharedPath or L.professionPath))
    Theme.setText(self.guideName, table.concat(names, " + "))
end

-- Bars beside the title when they fit, under it otherwise; returns the height.
function View:layoutBanner(width)
    local bars, follow = {}, self.follow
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
    local actions = 104 + (guided and 160 + 8 or 0)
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
    follow:ClearAllPoints()
    follow:SetPoint(point, guided and -180 or -12, offset)
    return beside and 58 or below and 130 or 88
end

-- The one layout of a guide (board Professioni): "Il tuo percorso" with the
-- current step card, the later ones and the following stages on the left,
-- "Materiali" with the Raccogli/Asta sources on the right. Below 620 points the
-- materials follow the path; without materials the path takes the whole width.
function View:layoutBoard(board, width, top)
    local gap, pad, header = 14, 12, 34
    local rows = {}
    for _, row in ipairs(board.materialRows) do
        rows[#rows + 1] = row:IsShown() and row or nil
    end
    local noted = board.priceNote:IsShown()
    local materials = rows[1] ~= nil or noted
    local two = materials and width >= 620
    local rightWidth = two and math.min(330, math.floor(width * 0.38)) or width
    local leftWidth = two and width - rightWidth - gap or width
    local guide = self.guide
    local function put(widget, x, y, w, h)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", guide, "TOPLEFT", x, -y)
        widget:SetWidth(w)
        widget:SetHeight(h)
    end
    -- Left: the path.
    local inner = leftWidth - 2 * pad
    local y = top + header + pad
    local function add(widget, height, room)
        put(widget, pad, y, room or inner, height)
        y = y + height + 8
    end
    local action = board.action
    if action:IsShown() then
        local inside = self:layoutAction(action, inner)
        -- The buttons of the step sit in its card, wrapping as needed.
        local x, rowTop, any = 12, inside + 6, false
        for _, button in ipairs(board.buttons) do
            if button:IsShown() then
                local caption = Theme.textWidth(button.label or button, 7)
                local buttonWidth =
                    math.min(inner - 24, math.max(150, type(caption) == "number" and caption + 32 or 150))
                if x > 12 and x + buttonWidth > inner - 12 then
                    x, rowTop = 12, rowTop + 36
                end
                put(button, pad + x, y + rowTop, buttonWidth, 30)
                -- Above the card, which takes the mouse for its item tooltip.
                button:SetFrameLevel((action:GetFrameLevel() or 0) + 5)
                x, any = x + buttonWidth + 8, true
            end
        end
        add(action, any and rowTop + 30 + 10 or inside + 6)
    end
    for _, card in ipairs(board.steps) do
        if card:IsShown() then
            add(card, self:layoutStepLines(card, 34, inner) + 8)
        end
    end
    if board.zone and board.zone.frame:IsShown() then
        add(board.zone.frame, board.zone:layout(inner))
    end
    for _, extra in ipairs(board.extras) do
        if extra.widget:IsShown() then
            add(extra.widget, extra.height(extra.widget, inner), extra.width and math.min(inner, extra.width))
        end
    end
    if board.routeToggle:IsShown() then
        add(board.routeToggle, 28, math.min(inner, 234))
    end
    for _, row in ipairs(board.routeRows) do
        if row:IsShown() then
            add(row, math.max(34, row.label:GetStringHeight() + 8))
        end
    end
    local leftHeight = y - top + pad
    -- Right: the materials.
    local rightX = two and leftWidth + gap or 0
    local rightTop = two and top or top + leftHeight + gap
    local ry = rightTop + header + 4
    for _, row in ipairs(rows) do
        put(row, rightX + 1, ry, rightWidth - 2, 44)
        ry = ry + 44
    end
    if noted then
        local height = board.priceNote:arrange(rightWidth - 2 * pad)
        put(board.priceNote, rightX + pad, ry + 12, rightWidth - 2 * pad, height)
        ry = ry + height + 16
    end
    board.materialsBox:SetShown(materials)
    local viewport = math.max(1, (self.scroll:GetHeight() or 0) - 2)
    local rightHeight = ry - rightTop + (board.buyAll:IsShown() and 30 + 2 * pad or pad)
    if two then
        local height = math.max(leftHeight, rightHeight, viewport - top)
        leftHeight, rightHeight = height, height
    elseif not materials then
        leftHeight = math.max(leftHeight, viewport - top)
    end
    if board.buyAll:IsShown() then
        -- At the foot of the panel, or of the visible part of a long page.
        local foot = rightTop + rightHeight
        if two then
            foot = math.max(ry + 30 + 2 * pad, math.min(foot, viewport))
        end
        put(board.buyAll, rightX + pad, foot - pad - 30, rightWidth - 2 * pad, 30)
    end
    put(board.pathBox, 0, top, leftWidth, leftHeight)
    put(board.materialsBox, rightX, rightTop, rightWidth, rightHeight)
    board.pathBox:Show()
    self:finishLayout(math.max(top + leftHeight, materials and rightTop + rightHeight or 0))
end

-- Title, remark, facts and material lines of the current step card; returns the
-- height they take.
function View:layoutAction(card, width)
    local offset = 32
    for _, text in ipairs({ card.label, card.remark }) do
        local filled = (text:GetText() or "") ~= ""
        text:SetShown(filled)
        if filled then
            text:SetPoint("TOPLEFT", 46, -offset)
            text:SetPoint("TOPRIGHT", -12, -offset)
            offset = offset + text:GetStringHeight() + 6
        end
    end
    -- A titled group stands a little apart from what is above it.
    local first = card.facts.list and card.facts.list[1]
    if (card.remark:GetText() or "") ~= "" or type(first) == "table" and first.title then
        offset = offset + 6
    end
    card.facts:SetPoint("TOPLEFT", 46, -offset)
    offset = offset + card.facts:arrange(width - 58)
    -- The picture is taller than a title on one line.
    return self:layoutStepLines(card, math.max(offset + 8, 62), width)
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
        -- Name, one bar per rank and the next step at the foot of the picture.
        local gap, inset, least = 14, 14, 150
        local columns = width >= 860 and 3 or width >= 520 and 2 or 1
        local tileWidth = math.floor((width - (columns - 1) * gap) / columns)
        for i = 1, #(self.skills or {}) do
            local card = self.tabs[i]
            local column = (i - 1) % columns
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", column * (tileWidth + gap), -y)
            card:SetWidth(tileWidth)
            card:SetHeight(least)
            card.top, card.bottom = y, y + least
            local offset = 12
            card.nextStep:ClearAllPoints()
            card.nextStep:SetPoint("BOTTOMLEFT", inset, offset)
            card.nextStep:SetPoint("BOTTOMRIGHT", -inset, offset)
            offset = offset + 20
            for index = #card.ranks, 1, -1 do
                local rank = card.ranks[index]
                if rank.label:IsShown() then
                    local whole = tileWidth - 2 * inset
                    local taken = math.min(whole * 0.62, math.ceil(Theme.textWidth(rank.label, 6)) + 4)
                    rank.label:ClearAllPoints()
                    rank.label:SetPoint("BOTTOMRIGHT", -inset, offset)
                    rank.label:SetWidth(taken)
                    rank.label:SetJustifyH("RIGHT")
                    rank.track:ClearAllPoints()
                    rank.track:SetPoint("BOTTOMLEFT", inset, offset + 4)
                    local room = math.max(20, whole - taken - 12)
                    rank.track:SetWidth(room)
                    rank.fill:SetWidth(math.max(0.01, room * (rank.fraction or 0)))
                    offset = offset + 19
                end
            end
            card.label:ClearAllPoints()
            card.label:SetPoint("BOTTOMLEFT", inset, offset + 1)
            card.label:SetWidth(math.max(60, tileWidth - 2 * inset))
            if column == columns - 1 or i == #self.skills then
                y = y + least + gap
            end
        end
        local artisan = self.artisan
        if artisan and artisan:IsShown() then
            artisan:ClearAllPoints()
            artisan:SetPoint("TOPLEFT", 0, -y - 6)
            artisan:SetWidth(width)
            artisan.open:SetWidth(math.ceil(Theme.textWidth(artisan.open.label, 7)) + 30)
            y = y + 6 + artisan:GetHeight() + gap
        end
        local messageHeight = self.choiceMessage:IsShown() and self.choiceMessage:GetStringHeight() + 8 or 0
        local height = math.max(1, y - gap, messageHeight)
        if self.learning.frame:IsShown() then
            height = self.learning:arrange(y > 0 and y + 4 or 0, width)
        end
        self:finishLayout(height)
        return
    end
    local bannerHeight = self:layoutBanner(width)
    if self.guideFile then
        Art.coverFile(self.guidePicture, self.guideFile, width - 2, bannerHeight - 2)
    end
    self.guideHeader:ClearAllPoints()
    self.guideHeader:SetPoint("TOPLEFT", self.guide, "TOPLEFT")
    self.guideHeader:SetPoint("TOPRIGHT", self.guide, "TOPRIGHT")
    self.guideHeader:SetHeight(bannerHeight)
    local farm = self.farmingPanel
    self:layoutBoard(farm and farm.frame:IsShown() and farm or self.board, width, bannerHeight + 8)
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
        if self.farmingEnabled then
            self:stopGuidami(true)
        else
            self:setGuidamiActive(true, true)
        end
    end, true)
    if type(self.guideToggle.label) == "table" then
        self.guideToggle.label:SetJustifyH("CENTER")
    end
    self.guideToggle:Hide()
    self.follow = addon.FollowButton.new(header, core)
    local legacyGuide = CreateFrame("Frame", nil, guide)
    legacyGuide:SetAllPoints(guide)
    self.legacyGuide = legacyGuide
    guide = legacyGuide
    self.routeNav = CreateFrame("Frame", nil, guide)
    self.routeNav:Hide()
    -- A stage on show in place of the current one (Leatherworking without the
    -- guided batch).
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
        Board.button(control, "secondary")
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
    Board.button(self.openMaterialPlan, "secondary")
    self.openMaterialPlan:Hide()
    -- The panels first, below everything that lies on them.
    local board = {
        frame = guide,
        pathBox = Board.box(guide, L.professionPathTitle),
        materialsBox = Board.box(guide, L.farmMaterials),
        action = Board.currentCard(guide),
        steps = {},
        routeRows = {},
        materialRows = self.reagentRows,
    }
    self.board = board
    local step = board.action
    self.step, self.stepCaption, self.destination = step, step.heading, step.place
    self.body, self.stepFacts = step.remark, step.facts
    board.priceNote = addon.Facts.new(board.materialsBox)
    board.buyAll = Board.buyAll(guide, function()
        self:buyAll(board.switchable)
    end)
    board.routeToggle = Theme.button(guide, L.farmRouteExpand, 234, 28, function()
        board.routeExpanded = not board.routeExpanded
        self:refresh(true)
    end)
    Board.button(board.routeToggle, "secondary")
    self.recipeRow = itemRow(guide)
    self.nativeRecipe = Theme.button(guide, L.rewardGuardianOpenNative, 220, 28, function()
        self:openGuardianRecipe()
    end)
    Board.button(self.nativeRecipe, "secondary")
    self.nativeRecipeStatus = wrapped(guide, "GameFontHighlightSmall", Theme.colors.muted, 4)
    self.nativeRecipe:Hide()
    self.nativeRecipeStatus:Hide()
    self.patternRow = itemRow(guide)
    for index = 1, 6 do
        self:materialRow(board, index):Hide()
    end
    self.merchantSources = wrapped(guide, "GameFontHighlight", Theme.colors.text, 4)
    self.gatheringSources = wrapped(guide, "GameFontHighlight", Theme.colors.text, 4)
    self.merchantSources:Hide()
    self.gatheringSources:Hide()
    self.gather = Theme.button(guide, L.gatherMapOpen, 170, 28, function()
        if self.pane:IsVisible() and self.gatherTarget and self.openGathering then
            self.openGathering(self.gatherTarget)
        end
    end)
    Board.button(self.gather, "primary")
    self.gather:Hide()
    self.openMap = Theme.button(guide, L.experienceZoneMap, 142, 28, function()
        if self.pane:IsVisible() and self.mapID then
            addon.WorldMap.open(self.core.platform, self.mapID)
        end
    end)
    Board.button(self.openMap, "primary")
    self.trainerMap = Theme.button(guide, L.experienceZoneMap, 170, 28, function()
        if self.pane:IsVisible() then
            showTrainer(self.core, self.trainerSource)
        end
    end)
    Board.button(self.trainerMap, "primary")
    self.trainerMap:Hide()
    self.readProfession = self:openerButton(guide)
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
    Board.button(self.threadChoice, "secondary")
    self.threadChoice:Hide()
    local details = Theme.button(guide, L.rewardProfessionMaterialCheck, 200, 26, function()
        self.showRecipe = not self.showRecipe
        self:refresh(true)
    end)
    Board.button(details, "secondary")
    local materials = Theme.label(guide, "GameFontHighlight", Theme.colors.muted)
    materials:SetJustifyH("LEFT")
    materials:SetWordWrap(true)
    self.details, self.materials = details, materials
    board.buttons = {
        self.gather,
        self.openMap,
        self.trainerMap,
        self.readProfession,
        self.nativeRecipe,
        self.threadChoice,
        self.openMaterialPlan,
        details,
    }
    local function text(widget)
        return widget:GetStringHeight() + 8
    end
    local function item(row)
        return math.max(row == self.recipeRow and 58 or 34, row.label:GetStringHeight() + 8)
    end
    board.extras = {
        { widget = self.recipeRow, height = item },
        {
            widget = self.routeNav,
            height = function(_, width)
                local room = math.max(1, (width - 16) / 3)
                for index, control in ipairs(self.routeButtons) do
                    control:SetWidth(room)
                    control:SetPoint("TOPLEFT", (index - 1) * (room + 8), 0)
                end
                return math.max(54, 35 + self.routeCaption:GetStringHeight())
            end,
        },
        { widget = self.nativeRecipeStatus, height = text },
        { widget = self.patternRow, height = item },
        { widget = self.merchantSources, height = text },
        { widget = self.gatheringSources, height = text },
        { widget = materials, height = text },
    }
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

-- Shows one guide from its top, or the cards without an id.
function View:openSkill(id)
    self.selectedSkill, self.lastOpenedSkill = id, id or self.lastOpenedSkill
    self.inspectedStage = nil
    self.materialPlan.selection, self.materialPlan.shown = {}, nil
    self.showRecipe, self.threadUseAuction = nil, nil
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

--- Back from a guide to the cards of the professions.
function View:showCards()
    self:openSkill(nil)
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
    self:openSkill(id)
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
    destinationName = destinationName,
    guardianOpener = guardianOpener,
    hasPrintableAuctionAlternative = hasPrintableAuctionAlternative,
    itemLabel = itemLabel,
    itemRow = itemRow,
    materialLines = materialLines,
    nameArrived = nameArrived,
    professionArt = professionArt,
    professionCaptures = professionCaptures,
    recipeLearned = recipeLearned,
    requestName = requestName,
    setCardRank = setCardRank,
    showTrainer = showTrainer,
    skillName = skillName,
    skillRank = skillRank,
    styled = styled,
    titleStyle = titleStyle,
    trainerSource = trainerSource,
    wrapped = wrapped,
}
