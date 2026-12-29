local _, addon = ...
-- The page of the professions: its widgets, and the names and small helpers
-- that its other files share (View.ui).
local L, Theme, Names, Board = addon.L, addon.Theme, addon.GameNames, addon.ProfessionBoard

local View = {}
View.__index = View
addon.RewardRecipeMaterialsView = View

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

-- The guided materials that the client may not have loaded yet.
local materialNames = {
    [1206] = "Moss Agate",
    [2318] = "Light Leather",
    [2319] = "Medium Leather",
    [2320] = "Coarse Thread",
    [2321] = "Fine Thread",
    [2325] = "Black Dye",
    [2934] = "Ruined Leather Scraps",
    [4234] = "Heavy Leather",
    [4236] = "Cured Heavy Hide",
    [4291] = "Silken Thread",
    [4304] = "Thick Leather",
    [8170] = "Rugged Leather",
    [14047] = "Runecloth",
    [14341] = "Rune Thread",
}

--- The catalogue name of a guided material the client has not loaded yet.
function View.materialName(id)
    return Names.item(materialNames[id])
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

local function wrapped(parent, font, color, inset)
    local label = Theme.label(parent, font, color)
    label:SetPoint("TOPLEFT", inset, -4)
    label:SetPoint("TOPRIGHT", -8, -4)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    return label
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
    self.patternRow = itemRow(guide)
    for index = 1, 6 do
        self:materialRow(board, index):Hide()
    end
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
    board.buttons = { self.gather, self.openMap, self.trainerMap, self.readProfession }
    local function item(row)
        return math.max(row == self.recipeRow and 58 or 34, row.label:GetStringHeight() + 8)
    end
    board.extras = {
        { widget = self.recipeRow, height = item },
        { widget = self.patternRow, height = item },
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

-- Shared with the files of the single pages, loaded after this one.
View.ui = {
    bagCount = addon.ProfessionChoice.bagCount,
    destinationName = destinationName,
    itemLabel = itemLabel,
    itemRow = itemRow,
    nameArrived = nameArrived,
    professionArt = professionArt,
    professionCaptures = professionCaptures,
    recipeLearned = addon.ProfessionChoice.learned,
    requestName = requestName,
    showTrainer = showTrainer,
    skillName = skillName,
    trainerSource = trainerSource,
    wrapped = wrapped,
}
