local _, addon = ...
-- The page of a profession with a leveling route (ProfessionRoutes): its step
-- of now and the stages that follow.
local L, Names, Theme, Choice = addon.L, addon.GameNames, addon.Theme, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local addGroup, itemRow, learningPlace = ui.addGroup, ui.itemRow, ui.learningPlace
local professionArt, recipeLearned, routeLearning = ui.professionArt, ui.recipeLearned, ui.routeLearning

-- A step of the leveling routes (ProfessionRoutes): what to craft, the
-- average materials still needed against the bags, where the recipe is
-- learned and the steps that follow.
function View:presentRoute(skill, step, recipes, stock)
    local platform, routes = self.core.platform, addon.ProfessionRoutes
    local choice
    step, choice = Choice.routeStep(self.core.prices, skill, step, self.capture, stock)
    local lines, facts, evidence, result = {}, {}, { skill = skill, target = step.finish }, nil
    if step.disenchant then
        facts[1] = { L.professionGuide.what, L.professionGuide.disenchant }
        facts[2] = { L.professionGuide.why, L.professionGuide.disenchantWhy }
    else
        local recipe = step.recipe
        local learned = recipeLearned(platform, recipes, skill.id, recipe.id)
        if learned ~= true and recipe.source ~= "known" then
            local place = routes.learnAt(step, self.capital)
            if learned ~= false then
                lines[#lines + 1] = L.rewardLeatherRouteUnobserved
                self.unread = true
            end
            addGroup(facts, nil, routeLearning(platform, step, place, self:learningText(recipe)))
            if place then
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
    if step.recipe and not step.advised then
        local live = addon.RewardRecipeMaterials.nextPoints(skill, self.capture, stock, step.recipe.id)
        local other = live and (live.state == "covered" and live.recipe or live.coveredAlternative)
        if other and other.id ~= step.recipe.id then
            addGroup(facts, L.professionGuide.meanwhile, {
                {
                    L.professionGuide.make,
                    addon.Widgets.display(Names.recipe(other.name)),
                    detail = L.professionGuide.covered,
                },
            })
        end
    end
    self:addPlaceFacts(result, skill.id)
    self:addGathererFacts(facts, skill, result)
    self:presentGather(skill, result)
    local costs = {}
    self:addPriceFacts(costs, step.remaining and result, choice, true)
    self.board.priceNote:setFacts(costs)
    self:presentEvidence(evidence, result, recipes)
    self.evidence.recipe, self.evidence.steps = step.recipe, choice and choice.steps
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.stepFacts:setFacts(facts)
    self:presentStages(skill, step, choice, recipes)
    self:layout()
end

-- The stages after the current one: ranks, what to make, its materials and,
-- for a recipe still to learn, who teaches it. One of them until the player
-- asks for all, as for Leatherworking.
function View:presentStages(skill, step, choice, recipes)
    local platform, board, routes = self.core.platform, self.board, addon.ProfessionRoutes
    local stages = {}
    if choice and choice.steps and choice.steps[2] then
        for index = 2, #choice.steps do
            local row = choice.steps[index]
            -- The same recipe goes on, green from here.
            if row.recipe.id ~= choice.steps[index - 1].recipe.id then
                stages[#stages + 1] = {
                    from = row.from,
                    to = row.to,
                    recipe = row.recipe,
                    crafts = row.crafts,
                    materials = row.materials,
                }
            end
        end
    end
    local from = stages[1] and stages[#stages].to or choice and choice.steps and choice.steps[1].to
    for index = step.index + 1, step.last do
        local row = routes.stage(skill.id, index)
        if not from or row.minimum >= from then
            stages[#stages + 1] = {
                from = row.minimum,
                to = row.target,
                recipe = row.recipe,
                crafts = row.crafts,
                materials = row.materials,
                place = row.recipe and routes.learnAt(row, self.capital),
            }
        end
    end
    local shown = board.routeExpanded and #stages or math.min(1, #stages)
    for index = 1, shown do
        local stage = stages[index]
        local recipe = stage.recipe
        local row = board.routeRows[index] or itemRow(board.frame)
        board.routeRows[index] = row
        addon.Widgets.setItem(row, recipe and recipe.item)
        if not (recipe and recipe.item) then
            local api = platform.api
            local texture = recipe
                and platform:read(
                    api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
                    recipe.id
                )
            row.itemIcon:SetTexture(texture or professionArt[skill.id])
            row.itemIcon:Show()
        end
        local title = recipe and addon.Widgets.display(Names.recipe(recipe.name))
            or L.professionRouteDisenchantStep
        local lines = {}
        if stage.from >= skill.maximum then
            lines[1] = L.farmProjectionLocked
        elseif recipe then
            local place = stage.place
            if place and recipeLearned(platform, recipes, skill.id, recipe.id) == false then
                title = L.farmLearnRecipe:format(title)
                lines[1] = learningPlace(platform, place.npc, place.map, L.professionRoutePlaces[place.place])
            end
            local materials = {}
            for _, material in ipairs(stage.materials or {}) do
                local name = addon.NameCatalog.itemName(platform, material[1])
                self:requestRouteItem(material[1])
                materials[#materials + 1] = name
                    and L.farmProjectionMaterial:format(
                        addon.Widgets.display(name),
                        math.ceil(material[2] * (stage.crafts or 1))
                    )
            end
            -- All of them or none, until every name has arrived.
            if materials[1] and #materials == #stage.materials then
                lines[#lines + 1] = table.concat(materials, " · ")
            end
        end
        table.insert(lines, 1, ("%d–%d · %s"):format(stage.from, stage.to, title))
        Theme.setText(row.label, table.concat(lines, "\n"))
        row:Show()
    end
    self:hideStages(shown + 1)
    board.routeToggle:SetShown(#stages > 1)
    Theme.setText(board.routeToggle, board.routeExpanded and L.farmRouteCollapse or L.farmRouteExpand)
end

function View:hideStages(from)
    for index = from, #self.board.routeRows do
        self.board.routeRows[index]:Hide()
    end
    self.board.routeToggle:Hide()
end
