local _, addon = ...
-- The cards of a path: the recipe, the materials and the map of the step of now
-- (presentEvidence), and the later steps (presentStep).
local L, Theme, Names, Board = addon.L, addon.Theme, addon.GameNames, addon.ProfessionBoard
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local addGroup, destinationName, nameArrived = ui.addGroup, ui.destinationName, ui.nameArrived
local professionArt, skillName, trainerSource = ui.professionArt, ui.skillName, ui.trainerSource

function View:presentEvidence(progress, result, recipes)
    local platform = self.core.platform
    self.evidence = { progress = progress, result = result }
    local skill = progress.skill
    local observed = result and result.recipe
    local suggestion = observed or progress.recipe
    local group = suggestion and skill and recipes and recipes[skill.id]
    local historical = not observed and group and group.values and group.values[suggestion.id]
    local output = observed and observed.item or historical and historical.output and historical.output.item
    local creations = result and addon.isInteger(result.craftCount, 1, 65535) and result.craftCount
    self.batch = suggestion ~= nil and not not creations
    self.step:SetShown(true)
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
        Theme.setText(
            self.recipeRow.label,
            caption:format(addon.Widgets.display(Names.recipe(suggestion.name)))
        )
    end
    -- How many items each craft gives, when it is more than one.
    self.yield = nil
    local minimum, maximum = suggestion and suggestion.outputMinimum, suggestion and suggestion.outputMaximum
    if
        self.batch
        and addon.isInteger(minimum, 1, 65535)
        and addon.isInteger(maximum, minimum, 65535)
        and maximum > 1
    then
        self.yield = {
            L.professionGuide.yield,
            minimum == maximum and L.professionGuide.yieldItems:format(maximum)
                or L.professionGuide.yieldRange:format(minimum, maximum),
        }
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
    for index, stock in ipairs(reagents) do
        local row = self:materialRow(self.board, index)
        local crafts = self.batch and creations or 1
        addon.Widgets.setItem(row, stock.id)
        self:requestRouteItem(stock.id)
        local name = addon.NameCatalog.itemName(platform, stock.id)
            or View.materialName(stock.id)
            or self.combined and L.rewardProfessionCombinedFishNames[stock.id]
            or "#" .. stock.id
        local total = stock.need * crafts
        Theme.setText(row.name, addon.Widgets.display(name))
        Theme.setText(
            row.count,
            self:countText(stock.id, total, stock.have, stock.have and math.max(0, total - stock.have))
        )
        Board.setSource(row, nil, false)
        Theme.stripeRow(row, index)
        row:Show()
    end
    for index = #reagents + 1, #self.reagentRows do
        self.reagentRows[index]:Hide()
    end
    self.board.buyAll:Hide()
    local target = creations and result.target or progress.target
    Theme.setText(
        self.board.pathBox.meta,
        addon.isInteger(target, 1, 300) and L.professionPathTarget:format(target)
            or skill and addon.isInteger(skill.maximum, 1, 300) and L.professionPathTarget:format(
                skill.maximum
            )
            or ""
    )
    Theme.setText(
        self.board.materialsBox.meta,
        savedMaterials and L.professionMaterialsSaved
            or self.batch and creations and creations > 1 and L.professionMaterialsFor:format(creations)
            or L.professionMaterialsForOne
    )
    self.mapID = progress.map
    if (progress.state == "cookingPractice" or progress.state == "firstAidStarter") and observed then
        self.mapID = nil
    end
    local zone = destinationName(platform, self.mapID)
    Theme.setText(self.destination, zone and addon.Widgets.display(zone) or "")
    local canOpen = addon.WorldMap.available(platform)
    -- A step naming an NPC (rank trainer, book or quest giver, the First Aid
    -- vendor and doctor) opens the map on the spot, the others on the zone.
    local rankStep = progress.state == "trainer" or progress.state == "book" or progress.state == "quest"
    -- Coordinates only on an actionable rank step; otherwise the zone alone.
    local source = trainerSource(rankStep and progress.source, self.mapID, progress.trainer)
    self.trainerSource = canOpen and self.mapID and source or nil
    self.trainerMap:SetShown(self.trainerSource ~= nil)
    self.openMap:SetShown(self.mapID ~= nil and canOpen and not self.trainerSource)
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
    if nameArrived(self.core.platform, item) then
        -- Names come many at a time: one refresh shows them all.
        self.fresh = nil
        self.core.guidamiInputsChanged = true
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

--- The button of the card that opens the profession: to craft, or to read the
--- recipes when the step still depends on them.
function View:presentOpener(button, state)
    local trades = self.core.platform.api.C_TradeSkillUI
    local wanted = state ~= nil
        and state.openProfession == true
        and type(trades) == "table"
        and type(trades.OpenTradeSkill) == "function"
    if wanted then
        button.state = state
        Theme.setText(button.label, L.professionOpen:format(skillName(self:ownSkill(state.skill))))
    end
    button:SetShown(wanted)
end

--- Draws the current step and the later ones from the state that Seguimi
--- shows too, so that page and window always say the same. Without a state (the
--- profession is complete) the first sentence of the page is the title.
function View:presentStep(state, skill)
    local board, step = self.board, self.board.action
    local steps = state and state.steps or {}
    local text = self.body:GetText() or ""
    if state then
        Theme.setText(step.label, state.title)
        self.recipeRow:SetShown(state.fault == true and self.recipeRow:IsShown())
        addon.Widgets.setItem(step, state.item)
        step.itemIcon:SetTexture(state.icon or professionArt[skill.id])
        if state.place then
            Theme.setText(step.place, state.place)
        end
        if self.placeFacts and state.kind ~= L.guidamiKinds.learn then
            local facts = {}
            for _, list in ipairs({ self.stepFacts.list, { self.yield }, self.placeFacts }) do
                addGroup(facts, nil, list)
            end
            self.stepFacts:setFacts(facts)
        end
    else
        local first, rest = text:match("^([^\n]*)\n?(.*)$")
        Theme.setText(step.label, first)
        Theme.setText(self.body, rest)
        addon.Widgets.setItem(step, nil)
        step.itemIcon:SetTexture(professionArt[skill.id] or professionArt[356])
    end
    step.itemIcon:Show()
    Board.setKind(step, state and state.action, state and state.kind)
    for index = 1, math.max(1, #steps, #board.steps + 1) do
        local entry = steps[index]
        local card = index == 1 and step or board.steps[index - 1]
        if entry and not card then
            card = Board.laterCard(board.frame)
            board.steps[index - 1] = card
        end
        local lines = entry and entry.lines or {}
        for position, line in ipairs(lines) do
            Board.setLine(card, position, line)
        end
        Board.hideLines(card, #lines + 1)
        if index > 1 then
            card:SetShown(entry ~= nil)
            if entry then
                Theme.setText(card.number, tostring(index))
                Theme.setText(card.tag, entry.tag)
                card.tag:SetTextColor(unpack(Theme.colors[Board.tagColors[entry.kind]] or {}))
                Theme.setText(card.title, entry.title)
                Theme.setText(card.place, entry.place or "")
            end
        end
    end
end
