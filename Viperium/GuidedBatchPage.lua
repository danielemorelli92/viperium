local _, addon = ...
-- The page of the guided Leatherworking batch: its plan, the path below the
-- current step and the state of the widgets.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local Board = addon.ProfessionBoard
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, destinationName, farmingArea, gatherRequest =
    ui.bagCount, ui.destinationName, ui.farmingArea, ui.gatherRequest
local itemLabel, procuring, professionArt, skillName =
    ui.itemLabel, ui.procuring, ui.professionArt, ui.skillName

-- The material lines of a step: icon, name and source, bags/total.
local function fillStepLines(view, card, entries)
    local platform = view.core.platform
    for index, entry in ipairs(entries) do
        local material = entry.material
        local line = { name = entry.name, count = entry.count }
        if material then
            local name = itemLabel(platform, material.id)
            line.id = material.id
            line.name = entry.source and ("%s · %s"):format(name, entry.source) or name
            line.count = ("%d/%d"):format(math.min(material.inBags or 0, material.total), material.total)
        end
        Board.setLine(card, index, line)
    end
    Board.hideLines(card, #entries + 1)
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

-- The steps of the batch by kind: { material, action, source } for each
-- material, and the craft at the end.
local function groupSteps(view, batch, recipeName)
    local current, skill, groups = batch.current, batch.skill, {}
    for _, material in ipairs(current and current.materials or {}) do
        for _, stage in ipairs({ "reserves", "convert", "missing" }) do
            local kind, action = materialStep(view, material, batch.switchable, stage)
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
    if current and addon.isInteger(current.craftCount, 1, 65535) and recipeName then
        local target = addon.isInteger(current.target, 1, 300) and current.target or skill.maximum
        groups.craft = { { name = skillName(skill), count = ("%d/%d"):format(skill.rank, target) } }
    end
    return groups
end

-- One material is named with its quantity, several share a title.
local function stepTitle(platform, kind, entries)
    local titles = L.professionStepTitles
    local single = #entries == 1 and titles[kind .. "One"]
    local action = single and entries[1].action
    if action and addon.isInteger(action.quantity, 1, 10000000) then
        return single:format(action.quantity, itemLabel(platform, entries[1].material.id))
    end
    local mail = kind == "withdraw"
    for _, entry in ipairs(entries) do
        mail = mail and entry.action ~= nil and entry.action.source == "mailbox"
    end
    return mail and titles.mailbox or titles[kind] or L.professionStepKinds[kind]
end

local function stepPlace(platform, kind, entries, observed)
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

-- The kind, the place and the materials on the card of the current step. The
-- zone of a gathering step opens on the map while Guidami is off.
local function fillCurrentStep(view, batch, kind, entries)
    local farm, platform = batch.farm, view.core.platform
    Board.setKind(farm.action, kind)
    Theme.setText(farm.action.place, stepPlace(platform, kind, entries, batch.observed) or "")
    local first = entries and entries[1]
    local map = kind == "gather" and first and first.action and first.action.map
    farm.placeMap = map or nil
    farm.placeGather = map and first.material and gatherRequest(first.material.id, map) or nil
    -- Guidami window: every material of this kind of step, and the step after.
    view.guidamiEntries, view.guidamiNext = kind ~= "craft" and entries or {}, nil
    fillStepLines(view, farm.action, view.guidamiEntries)
end

-- The remaining steps of the batch, in order, then the craft.
local function fillLaterSteps(view, batch, activeKind, groups, recipeName)
    local farm, platform, current = batch.farm, view.core.platform, batch.current
    local kinds, titles = L.professionStepKinds, L.professionStepTitles
    local count = 0
    local after = activeKind == nil or groups[activeKind] == nil and activeKind ~= "craft"
    for _, kind in ipairs(procuring(current) and procureOrder or stepOrder) do
        local entries = groups[kind]
        if kind == activeKind then
            after = true
        elseif after and entries and not (kind == "verify_reserve" and groups.withdraw) then
            count = count + 1
            local card = farm.steps[count] or Board.laterCard(farm.frame)
            farm.steps[count] = card
            Theme.setText(card.number, tostring(count + 1))
            Theme.setText(card.tag, kinds[kind])
            card.tag:SetTextColor(unpack(Theme.colors[Board.tagColors[kind]] or {}))
            Theme.setText(
                card.title,
                kind == "craft" and titles.craft:format(current.craftCount, recipeName)
                    or stepTitle(platform, kind, entries)
            )
            Theme.setText(card.place, stepPlace(platform, kind, entries, batch.observed) or "")
            fillStepLines(view, card, entries)
            card:Show()
            view.guidamiNext = view.guidamiNext
                or {
                    kind = kind,
                    tag = kinds[kind],
                    title = card.title:GetText(),
                    place = card.place:GetText(),
                    item = entries[1].material and entries[1].material.id,
                }
        end
    end
    for index = count + 1, #farm.steps do
        farm.steps[index]:Hide()
    end
end

-- The card of the current step gets its kind, place and material lines, the
-- path below it the steps after.
local function presentSteps(view, batch, recipeName)
    local farm, choice, current = batch.farm, batch.choice, batch.current
    local kind = choice and choice.kind
        or batch.nextAction and "trainer"
        or current and current.status == "covered" and "craft"
        or nil
    local groups = groupSteps(view, batch, recipeName)
    fillCurrentStep(view, batch, kind, groups[kind])
    fillLaterSteps(view, batch, kind, groups, recipeName)
    Theme.setText(
        farm.pathBox.meta,
        current and addon.isInteger(current.target, 1, 300) and L.professionPathTarget:format(current.target)
            or ""
    )
    local creations = current and addon.isInteger(current.craftCount, 1, 65535) and current.craftCount
    Theme.setText(
        farm.materialsBox.meta,
        creations == 1 and L.professionMaterialsForOne
            or creations and L.professionMaterialsFor:format(creations)
            or ""
    )
end

-- While the batch is not planned (no read, recipe to learn), the right
-- column previews the catalogue materials of the current band: totals with
-- the bag count when the band has a craft count, per craft otherwise.
local function materialsPreview(batch)
    local coverage, route, record = batch.coverage, batch.route, batch.record
    local band = coverage.bands and coverage.bands[1]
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

-- What the character has and knows, and the plan of the batch from it: what
-- the functions of the page and of its action share.
local function planBatch(view, skill, faction, level, record, withdrawal)
    local core, farm = view.core, view.farmingPanel
    local vendors = {}
    local observed = {
        capture = view.capture,
        record = record,
        skinning = skill.farmingSkinning,
        withdrawal = withdrawal,
        project = farm.routeExpanded == true,
        supply = view.farmingEnabled,
        localMap = core.farmLocalMap,
        level = level,
        vendor = function(item)
            if vendors[item] == nil then
                vendors[item] = addon.RewardRecipeMaterials.guidamiMerchantSource(core.platform, item)
                    or false
            end
            return vendors[item] or nil
        end,
    }
    local route, costs = Choice.leatherworking(core.prices, skill, faction, view.capture, function(id)
        return bagCount(core.platform, id)
    end)
    observed.route = route
    observed.conversion = Choice.conversion(core.prices, skill.id, function(item)
        return view:materialPlace(item)
    end)
    local coverage = addon.FarmLeatherworkingSlice.coverage(skill, faction, level, observed)
    local nextAction = coverage.nextAction
    local complete = nextAction and nextAction.kind == "complete"
    return {
        farm = farm,
        skill = skill,
        level = level,
        record = record,
        observed = observed,
        route = route,
        costs = costs,
        coverage = coverage,
        current = coverage.current,
        nextAction = nextAction,
        complete = complete,
        diagnostic = {
            mode = view.farmingEnabled and "on" or "off",
            action = complete and "none" or nil,
            reason = complete and "complete" or nil,
        },
    }
end

-- The quantities of a batch planned with the profession window open are kept;
-- they are given back when nothing was read at this rank.
local function savedPlan(view, batch)
    local private, capture, skill = view.core.private, view.capture, batch.skill
    if capture and capture.rank == skill.rank and capture.maximum == skill.maximum then
        if
            view.savedPlanCapture ~= capture
            and private
            and private.rememberLeatherworkingPlan
            and private:rememberLeatherworkingPlan(skill, batch.current)
        then
            view.savedPlanCapture = capture
        end
        return nil
    end
    return private
        and private.lastLeatherworkingPlan
        and private:lastLeatherworkingPlan(skill, batch.route.recipe.id)
end

local function presentLastReading(view, batch)
    local platform, saved, history = view.core.platform, savedPlan(view, batch), {}
    if saved then
        local dateText = platform:read(platform.api.date, "%Y-%m-%d %H:%M", saved.at)
        history[1] = { title = L.farmLastReading, hint = dateText }
        history[2] = {
            addon.Widgets.display(Names.recipe(batch.route.recipe.name)),
            L.rewardCraftBatchCount:format(saved.target, saved.count),
        }
        for _, reagent in ipairs(saved.reagents) do
            history[#history + 1] = { itemLabel(platform, reagent.id), tostring(reagent.total) }
        end
    end
    batch.farm.lastReading:setFacts(history)
end

-- Forgets what the step before left for the buttons and for Guidami.
local function forgetStep(view)
    view.farmingPanel.trainerSource = nil
    view.farmOpenProfession, view.farmLearnTrainer, view.farmLearning = nil, nil, nil
    view.farmNeed, view.farmGuide, view.farmRank, view.farmUnmet = nil, nil, nil, nil
end

-- The trainer of the next rank nearest to the capital: who, where, and the
-- level it takes.
local function rankTrainer(view, batch)
    local nextAction = batch.nextAction
    if not (nextAction and nextAction.kind == "trainer" and nextAction.source) then
        return nil
    end
    local source = addon.ProfessionAdvice.localTrainer(
        batch.skill.id,
        nextAction.source,
        nextAction.target,
        view.capital
    )
    nextAction.source = source
    view.farmRank = nextAction
    local zone, name = destinationName(view.core.platform, source.map), Names.npc(source.npc)
    return L.farmTrainer:format(zone and ("%s · %s"):format(name, zone) or name, nextAction.requiredLevel)
end

-- The icon of the card: the item, or the picture of the step.
local function presentIcon(view, batch, step)
    local card, platform = batch.farm.action, view.core.platform
    card.iconItem = step.item
    addon.Widgets.setItem(card, step.item)
    if step.item then
        view:requestLeatherItemIcon(card, step.item)
        return
    end
    local api = platform.api
    local texture = step.texture
        or not batch.nextAction
            and platform:read(
                api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
                batch.route.recipe.id
            )
    card.itemIcon:SetTexture(texture or professionArt[165])
    card.itemIcon:Show()
end

-- The card of the step to do now, and the path below it.
local function presentStep(view, batch, materialsMeta)
    local farm, current = batch.farm, batch.current
    local recipeName = addon.Widgets.display(Names.recipe(batch.route.recipe.name))
    view:chooseFarmingAction(batch)
    local step = view:farmingStep(batch, recipeName)
    presentSteps(view, batch, recipeName)
    if materialsMeta and not (current and current.materials and current.materials[1]) then
        Theme.setText(farm.materialsBox.meta, materialsMeta)
    end
    presentIcon(view, batch, step)
    Theme.setText(farm.action.label, step.text)
    farm.action.facts:setFacts(step.detail or {})
end

-- The last rank is reached: nothing to do and nothing on the map.
local function hideSteps(view, farm)
    farm.supplyStop = nil
    view:closeFarmingMap()
    for _, card in ipairs(farm.steps) do
        card:Hide()
    end
end

-- One button at most opens a map: the trainer, the zones or the place.
local function presentMapButtons(view, batch)
    local farm, platform = batch.farm, view.core.platform
    if not addon.WorldMap.available(platform) then
        farm.trainerSource = nil
    end
    farm.trainerMap:SetShown(farm.trainerSource ~= nil)
    local zones = false
    for _, button in ipairs(farm.mapButtons) do
        zones = zones or button:IsShown()
    end
    farm.placeMapButton:SetShown(
        not batch.complete
            and farm.placeMap ~= nil
            and not zones
            and not farm.trainerMap:IsShown()
            and addon.Navigation ~= nil
            and addon.Navigation.canOpenMap(platform)
    )
end

-- What the report of the diagnostics says of the batch: the step, and how many
-- there were.
local function diagnose(view, batch)
    local farm, diagnostic, previous = batch.farm, batch.diagnostic, view.farmDiagnostic
    if farm.zoneCandidates then
        diagnostic.map = farm.zone and farm.zone.frame:IsShown() and farm.zone.artStatus or "zone-only"
    end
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
        view.farmMetrics.steps = view.farmMetrics.steps + 1
    end
    view.farmDiagnostic = diagnostic
end

--- Shows the guided batch of `skill`: the step to do now, the path, the
--- materials, and what the window of Guidami takes from them.
function View:presentFarming(skill, faction, level, record, withdrawal)
    local farm = self.farmingPanel or self:createFarmingPanel()
    farm.frame:Show()
    self.farmSource, self.faction = self.farmSource or {}, faction
    self.legacyGuide:Hide()
    self.guide:Show()
    farm.toggle:SetShown(not self.core.settings or self.core.settings.guidamiEnabled ~= false)
    self:presentToggle()
    local batch = planBatch(self, skill, faction, level, record, withdrawal)
    self:presentFarmingRoute(farm, batch.coverage, skill, faction)
    self.farmMetrics = self.farmMetrics or { steps = 0, replans = 0, hits = 0 }
    if batch.current and self.farmingEnabled then
        self.farmMetrics.replans = self.farmMetrics.replans + 1
    end
    presentLastReading(self, batch)
    forgetStep(self)
    batch.trainer = rankTrainer(self, batch)
    farm.complete:SetShown(batch.complete)
    Theme.setText(farm.complete, L.farmRouteComplete)
    farm.action:SetShown(not batch.complete)
    local preview, previewMeta = materialsPreview(batch)
    batch.switchable = self:presentFarmMaterials(farm, batch.current, preview, batch.costs)
    if batch.complete then
        hideSteps(self, farm)
    else
        presentStep(self, batch, previewMeta)
    end
    presentMapButtons(self, batch)
    diagnose(self, batch)
    self.guidamiState = not batch.complete
            and self:guidamiStateFor(farm, skill, batch.current, batch.diagnostic, batch.route)
        or nil
    self:presentOpener(farm.readProfession, self.guidamiState)
    self.guidamiInputsPending = nil
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end
