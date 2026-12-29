local _, addon = ...
-- The cards of a path: the recipe, the materials and the map of the step of now
-- (presentEvidence), and the later steps (presentStep).
local L, Theme, Names, Board = addon.L, addon.Theme, addon.GameNames, addon.ProfessionBoard
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local addGroup, destinationName, nameArrived = ui.addGroup, ui.destinationName, ui.nameArrived
local professionArt, skillName, trainerSource = ui.professionArt, ui.skillName, ui.trainerSource

-- A first recipe that the profession has read already: where it was sold does
-- not matter any more.
local function firstRecipeKnown(progress, observed)
    return observed and (progress.state == "cookingPractice" or progress.state == "firstAidStarter")
end

-- The pattern that teaches `suggestion`, the recipe of the step.
local function presentPattern(view, progress, suggestion, observed)
    local planned, row = progress.recipe, view.patternRow
    local pattern = planned and suggestion and planned.id == suggestion.id and planned.pattern or nil
    if firstRecipeKnown(progress, observed) then
        pattern = nil
    end
    row:SetShown(pattern ~= nil)
    addon.Widgets.setItem(row, pattern)
    if pattern then
        local name = addon.NameCatalog.itemName(view.core.platform, pattern)
        Theme.setText(
            row.label,
            name and addon.Widgets.display(name)
                or L.rewardProfessionPattern:format(addon.Widgets.display(Names.recipe(suggestion.name)))
        )
    end
end

-- The recipe of the step: `saved` when only an old reading of it is known.
local function presentRecipe(view, suggestion, output, saved)
    local platform, row = view.core.platform, view.recipeRow
    row.itemIcon:SetSize(48, 48)
    row.label:SetPoint("TOPLEFT", 60, -4)
    row:SetShown(suggestion ~= nil)
    addon.Widgets.setItem(row, output)
    if not suggestion then
        return
    end
    if not output then
        local api = platform.api
        local texture = api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture
        row.itemIcon:SetTexture(platform:read(texture, suggestion.id) or 134400)
        row.itemIcon:Show()
    end
    local caption = saved and L.rewardProfessionHistorical or L.rewardProfessionRecipe
    Theme.setText(row.label, caption:format(addon.Widgets.display(Names.recipe(suggestion.name))))
end

-- How many items each craft gives, when it is more than one.
local function yieldFact(recipe)
    local minimum, maximum = recipe.outputMinimum, recipe.outputMaximum
    if
        not addon.isInteger(minimum, 1, 65535)
        or not addon.isInteger(maximum, minimum, 65535)
        or maximum == 1
    then
        return nil
    end
    return {
        L.professionGuide.yield,
        minimum == maximum and L.professionGuide.yieldItems:format(maximum)
            or L.professionGuide.yieldRange:format(minimum, maximum),
    }
end

-- The materials of a saved recipe, those that leave no choice of the item.
local function savedReagents(slots)
    local reagents = {}
    for _, slot in ipairs(slots) do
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
    return reagents
end

-- "Materiali": what `crafts` of the recipe take and what is in the bags.
local function presentReagents(view, reagents, crafts)
    local platform = view.core.platform
    for index, stock in ipairs(reagents) do
        local row = view:materialRow(view.board, index)
        addon.Widgets.setItem(row, stock.id)
        view:requestRouteItem(stock.id)
        local name = addon.NameCatalog.itemName(platform, stock.id)
            or View.materialName(stock.id)
            or view.combined and L.rewardProfessionCombinedFishNames[stock.id]
            or "#" .. stock.id
        local total = stock.need * crafts
        local missing = stock.have and math.max(0, total - stock.have)
        Theme.setText(row.name, addon.Widgets.display(name))
        Theme.setText(row.count, view:countText(stock.id, total, stock.have, missing))
        Board.setSource(row, nil, false)
        Theme.stripeRow(row, index)
        row:Show()
    end
    for index = #reagents + 1, #view.reagentRows do
        view.reagentRows[index]:Hide()
    end
    view.board.buyAll:Hide()
end

-- The zone of the step and the button that opens it. A step naming an NPC (rank
-- trainer, book or quest giver, the First Aid vendor and doctor) opens the map
-- on the spot, the others on the zone.
local function presentPlace(view, progress, observed)
    local platform, state = view.core.platform, progress.state
    view.mapID = progress.map
    if firstRecipeKnown(progress, observed) then
        view.mapID = nil
    end
    local zone = destinationName(platform, view.mapID)
    Theme.setText(view.destination, zone and addon.Widgets.display(zone) or "")
    local canOpen = addon.WorldMap.available(platform)
    -- Coordinates only on an actionable rank step; otherwise the zone alone.
    local rankStep = state == "trainer" or state == "book" or state == "quest"
    local source = trainerSource(rankStep and progress.source, view.mapID, progress.trainer)
    view.trainerSource = canOpen and view.mapID and source or nil
    view.trainerMap:SetShown(view.trainerSource ~= nil)
    view.openMap:SetShown(view.mapID ~= nil and canOpen and not view.trainerSource)
end

--- Draws the step of now: its recipe, its materials and its place. `progress` is
--- what the rank asks for, `result` the recipe that gives the next points and
--- `recipes` the saved readings.
function View:presentEvidence(progress, result, recipes)
    self.evidence = { progress = progress, result = result }
    local skill, board = progress.skill, self.board
    local observed = result and result.recipe
    local suggestion = observed or progress.recipe
    local group = suggestion and skill and recipes and recipes[skill.id]
    local historical = not observed and group and group.values and group.values[suggestion.id] or nil
    local output = historical and historical.output
    local crafts = result and addon.isInteger(result.craftCount, 1, 65535) and result.craftCount or nil
    self.batch = suggestion ~= nil and crafts ~= nil
    self.step:SetShown(true)
    presentPattern(self, progress, suggestion, observed)
    presentRecipe(self, suggestion, observed and observed.item or output and output.item, historical)
    self.yield = self.batch and yieldFact(suggestion) or nil
    local saved = output and output.materials
    presentReagents(
        self,
        saved and savedReagents(saved) or result and result.reagents or {},
        self.batch and crafts or 1
    )
    local target = crafts and result.target or progress.target
    if not addon.isInteger(target, 1, 300) then
        target = skill and addon.isInteger(skill.maximum, 1, 300) and skill.maximum or nil
    end
    Theme.setText(board.pathBox.meta, target and L.professionPathTarget:format(target) or "")
    Theme.setText(
        board.materialsBox.meta,
        saved and L.professionMaterialsSaved
            or self.batch and crafts > 1 and L.professionMaterialsFor:format(crafts)
            or L.professionMaterialsForOne
    )
    presentPlace(self, progress, observed)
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
