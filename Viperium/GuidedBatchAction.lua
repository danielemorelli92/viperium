local _, addon = ...
-- What the guided Leatherworking batch asks to do now: the action and what its
-- card says, each kind in its own function. `batch` is the table of
-- GuidedBatchPage; a step is { text, detail, item, texture }.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local farmingAction, itemLabel = ui.farmingAction, ui.itemLabel
local leatherLearningFacts, professionArt, recipeLearned =
    ui.leatherLearningFacts, ui.professionArt, ui.recipeLearned
local skillName, trainerSource = ui.skillName, ui.trainerSource

-- The vendor or the bank where several materials are taken together; the one
-- shown before is kept while it still serves.
local function supplyStop(batch, choice, material)
    local farm, stopFor = batch.farm, addon.FarmLeatherworkingSlice.supplyStop
    local current, projection, observed = batch.current, batch.coverage.supplyProjection, batch.observed
    local stop = stopFor(current, projection, observed, choice, material, farm.supplyStop)
    if not stop and farm.supplyStop and choice then
        stop = stopFor(current, projection, observed, choice, material)
    end
    farm.supplyStop = stop
    return stop
end

--- Sets the action to do now (`batch.choice`), its material and the stop it
--- belongs to, and shows the zones of the map.
function View:chooseFarmingAction(batch)
    local current, record = batch.current, batch.record
    local choice, material = View.currentAction(current, function(id)
        return batch.switchable[id] and self.farmSource[id]
    end)
    local stop = supplyStop(batch, choice, material)
    self:presentFarmingMap(
        batch.skill,
        batch.route.recipe.id,
        batch.level,
        self.farmingEnabled and current or nil,
        stop
    )
    if stop then
        material = stop.rows[1]
        choice = {
            kind = stop.kind,
            source = stop.source,
            zone = stop.zone,
            quantity = material.quantity,
            map = stop.zone and stop.zone.map,
        }
    end
    batch.choice, batch.material, batch.stop = choice, material, stop
    self.farmGuide = choice
            and {
                choice = choice,
                material = material,
                materials = current.materials,
                stop = stop,
                bags = record and record.farmInventory and record.farmInventory.bags,
            }
        or nil
end

-- The leather of the batch asks for a higher rank of Skinning.
local function skinningStep(view, batch)
    local choice, diagnostic = batch.choice, batch.diagnostic
    local trainer = choice.kind == "skinning_trainer"
    local spot
    if trainer then
        local place = { map = choice.map, npc = choice.npc }
        spot = addon.ProfessionAdvice.localTrainer(393, place, choice.target, view.capital)
        choice.map, choice.npc = spot.map, spot.npc
    end
    diagnostic.action = choice.kind
    diagnostic.reason = trainer and "skinning_cap" or "skinning_rank"
    batch.farm.trainerSource = trainerSource(spot, choice.map, choice.npc)
    return { text = farmingAction(choice, view.core.platform), texture = professionArt[393] }
end

-- A material to gather or to buy from other players: how many are needed and
-- the sources still open.
local function neededMaterial(view, batch, name)
    local material = batch.material
    local id = material.id
    local need = {
        id = id,
        name = name,
        quantity = batch.choice.quantity,
        total = material.total,
        inBags = material.inBags,
    }
    for _, row in ipairs(batch.current.materials) do
        for _, action in ipairs(row.id == id and row.actions or {}) do
            need.reserves, need.refused = row.reserves, row.refused
            need.makes, need.lacking = row.makes, row.lacking
            if action.kind == "gather" then
                need.gather = action
            elseif action.kind == "purchase" and action.source == "auction" then
                need.auction = action
            end
        end
    end
    -- A source chosen on the page is the only one offered.
    local chosen = view.farmSource[id]
    if need.gather and need.auction and chosen then
        need[chosen == "auction" and "gather" or "auction"] = nil
    end
    return need
end

-- The bank holds more than one of the materials: one visit, and the list.
local function listBank(step, platform, materials)
    local rows = {}
    for _, row in ipairs(materials) do
        for _, action in ipairs(row.actions) do
            if action.kind == "withdraw" and action.source == "bank" then
                rows[#rows + 1] = { itemLabel(platform, row.id), tostring(action.quantity) }
            end
        end
    end
    if #rows > 1 then
        step.text, step.detail = L.farmWithdrawBankList, rows
    end
end

-- A stop where several materials are taken: the place, and the list.
local function listStop(step, platform, stop)
    step.text = stop.vendor and L.farmBuyStop:format(Names.npc(stop.vendor.name), stop.vendor.place or "")
        or L.farmWithdrawBankList
    step.detail = {}
    for index, row in ipairs(stop.rows) do
        step.detail[index] = { itemLabel(platform, row.id), tostring(row.quantity) }
    end
end

-- A stop takes what the next stages need too: how much of it is for this one,
-- because the materials count this one alone.
local function sayLater(step, stop)
    local row, later = stop.rows[1], false
    for _, other in ipairs(stop.rows) do
        later = later or other.quantity > other.now
    end
    if later then
        step.detail[#step.detail + 1] = #stop.rows > 1 and L.farmStopLater.list
            or row.now > 0 and L.farmStopLater.both:format(row.now, row.quantity - row.now)
            or L.farmStopLater.only
    end
end

-- The name, the city and the price of a vendor of the catalogue.
local function nameVendor(step, view, batch, name)
    local id, prices = batch.material.id, view.core.prices
    local vendor = batch.stop and batch.stop.vendor or batch.observed.vendor(id)
    if not (vendor and vendor.place) then
        return
    end
    step.text = L.farmNamedVendorAction:format(
        batch.choice.quantity,
        name,
        addon.Widgets.display(Names.npc(vendor.name)),
        addon.Widgets.display(vendor.place)
    )
    local cost = prices and prices:vendor(id)
    if cost then
        local money = prices and prices:money(cost) or L.farmCopper:format(cost)
        step.detail[#step.detail + 1] = { L.farmPrice, L.priceEach:format(money) }
    end
    batch.diagnostic.vendor = vendor
end

local function diagnoseMaterial(batch)
    local choice, diagnostic = batch.choice, batch.diagnostic
    diagnostic.action, diagnostic.reason = choice.kind, batch.current.status
    if choice.kind == "verify_reserve" then
        diagnostic.reason = choice.source .. "_unverified"
    elseif choice.kind == "withdraw" then
        diagnostic.reason = (choice.saved and "saved_" or "observed_") .. choice.source
    elseif choice.kind == "gather" then
        diagnostic.zone = choice.zone
    end
    diagnostic.item, diagnostic.left = batch.material.id, choice.quantity
end

-- A material to take from a reserve, to make, to gather or to buy.
local function materialStep(view, batch)
    local platform, choice, material = view.core.platform, batch.choice, batch.material
    local kind, name = choice.kind, itemLabel(platform, material.id)
    local step = {
        text = farmingAction(choice, platform, name),
        detail = View.stockFacts(material),
        item = material.id,
    }
    if kind == "gather" or kind == "purchase" and choice.source == "auction" then
        view.farmNeed = neededMaterial(view, batch, name)
        step.detail = View.stockFacts(view.farmNeed)
    elseif kind == "withdraw" and choice.source == "bank" and not batch.stop then
        listBank(step, platform, batch.current.materials)
    elseif kind == "purchase" and choice.source == "vendor" then
        nameVendor(step, view, batch, name)
    end
    if batch.stop and #batch.stop.rows > 1 then
        listStop(step, platform, batch.stop)
    end
    if batch.stop then
        sayLater(step, batch.stop)
    end
    local inventory = batch.record and batch.record.farmInventory
    if
        (kind == "gather" or kind == "purchase") and not (inventory and inventory.bank and inventory.mailbox)
    then
        step.detail[#step.detail + 1] = L.farmUnreadReserves
    end
    diagnoseMaterial(batch)
    return step
end

-- The rank is full: the trainer of the next one, when the level allows it.
local function rankStep(batch)
    local nextAction, trainer, diagnostic = batch.nextAction, batch.trainer, batch.diagnostic
    batch.farm.trainerSource = trainer and trainerSource(nextAction.source) or nil
    diagnostic.action = trainer and "trainer" or "none"
    diagnostic.reason = nextAction.eligible and "rank_cap"
        or nextAction.kind == "gap" and "rank_unverified"
        or nextAction.levelKnown and "level_required"
        or "level_unverified"
    return { text = trainer or L.farmUnknownRank }
end

-- The item that the recipe of the batch makes.
local function craftedItem(view, batch)
    local route, current = batch.route, batch.current
    local item = route.preview and route.preview.item or (route.recipe.id == 2881 and 2318)
    if not item and current and current.recipe then
        for _, recipe in ipairs(view.capture and view.capture.recipes or {}) do
            if recipe.id == current.recipe and addon.Profile.id(recipe.item) then
                return recipe.item
            end
        end
    end
    return item
end

--- What the card says of the step to do now.
function View:farmingStep(batch, recipeName)
    local choice, current, diagnostic = batch.choice, batch.current, batch.diagnostic
    if choice and (choice.kind == "skinning_skillup" or choice.kind == "skinning_trainer") then
        return skinningStep(self, batch)
    elseif choice then
        return materialStep(self, batch)
    elseif batch.nextAction then
        return rankStep(batch)
    end
    local step = { item = craftedItem(self, batch) }
    if current.status == "covered" then
        step.text = L.farmCraftAction:format(current.craftCount, recipeName)
        step.detail = not current.lotOnly and { L.farmCraftTarget:format(current.target) } or nil
        diagnostic.action, diagnostic.reason = "craft", current.evidence
        diagnostic.item, diagnostic.left = step.item or nil, 0
    elseif current.status == "await_inventory" then
        step.text = L.farmAwaitStock
        diagnostic.action, diagnostic.reason = "none", "await_inventory"
    else
        step.text, step.detail = self:recipeReadStep(batch.skill, batch.route, current, recipeName)
        batch.farm.trainerSource = self.farmLearnTrainer
        diagnostic.action, diagnostic.reason = "observe", current.status
    end
    return step
end

-- A recipe to learn: from a trainer, or where the guide says. The page keeps
-- the place for the button of the map and for Guidami.
local function learnRecipe(view, skill, route, recipeName)
    local platform, wanted = view.core.platform, route.recipe
    local text = L.farmLearnRecipe:format(recipeName)
    local preview = route.preview or {}
    if wanted.source == "trainer" or wanted.source == "known" then
        local minimum = route.minimum or skill.rank
        local trainer = addon.ProfessionAdvice.recipeTrainer(skill.id, minimum, preview.npc, view.capital)
        if trainer then
            view.farmLearnTrainer = trainer
            return text,
                {
                    ui.learningSentence(
                        L.rewardLeatherLearnType.trainer,
                        ui.learningPlace(platform, trainer)
                    ),
                }
        end
    end
    -- A merchant with a known zone gets the map button too.
    local place = preview.place
    if not place and (wanted.source == "vendor" or wanted.source == "drop") then
        -- The step of the guide itself, not one chosen by price.
        place = { npc = wanted.npc or preview.npc, map = preview.map }
    end
    view.farmLearnTrainer = place and trainerSource(place) or nil
    return text, leatherLearningFacts(platform, route)
end

--- The step while the current batch waits on the profession window: read
--- it (no read for this rank yet), learn the recipe (the read lacks it),
--- meet its requirements, or check it in the window. Names the profession
--- as the client does. Returns the text and the detail line.
function View:recipeReadStep(skill, route, current, recipeName)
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
        if recipeLearned(self.core.platform, self.recipes, 165, route.recipe.id) == true then
            -- Learned, but not among the crafts that still give points.
            return L.farmCheckRecipe:format(recipeName, profession), nil
        end
        self.farmOpenProfession, self.farmLearning = nil, true
        return learnRecipe(self, skill, route, recipeName)
    end
    if recipe.gates == "gated" then
        local unmet = {}
        local observation = recipe.requirementObservation
        for _, requirement in ipairs(observation and observation.values or {}) do
            if requirement.met ~= true then
                unmet[#unmet + 1] = addon.Widgets.display(requirement.name)
            end
        end
        self.farmUnmet = #unmet > 0 and table.concat(unmet, " · ") or nil
        return L.farmRecipeGated:format(recipeName),
            self.farmUnmet and { { L.guidamiFacts.unmet, self.farmUnmet } }
    end
    return L.farmCheckRecipe:format(recipeName, profession), nil
end
