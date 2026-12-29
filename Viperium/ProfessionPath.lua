local _, addon = ...
-- The page of a profession without the guided Leatherworking batch: what its
-- step of now says, for every state of the progress and of the next points.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local addGroup, bagCount, destinationName = ui.addGroup, ui.bagCount, ui.destinationName
local localUnlocks, routeLearning, skillName = ui.localUnlocks, ui.routeLearning, ui.skillName

-- What the pieces of the page share (`path`):
--   selected             the profession of the page (Cooking, of the pair with Fishing)
--   recipes              the recipes read so far, by profession
--   progress             what the rank asks for (RewardRecipeMaterials.progress)
--   nextPoints, choice   the recipe that gives the next points and why this one
--   state                the state of `nextPoints`
--   belowCap             whether the rank can still rise
--   facts, lines         the answer: the rows of the step and its remark

-- How to check a recipe nobody has read yet: { "Prima", "apri Cucina…" }, where
-- to learn it and what it takes, one fact each.
local function checkFacts(path, source, reagents, fire)
    local facts, words = path.facts, L.professionGuide
    facts[#facts + 1] = { words.before, words.open:format(skillName(path.selected)) }
    facts[#facts + 1] = source or nil
    facts[#facts + 1] = reagents and { words.perCraft, reagents } or nil
    facts[#facts + 1] = fire and { words.needs, words.fire } or nil
end

-- "Se ti manca": who teaches or sells a recipe, and where or how.
local function missingFact(value, detail)
    return { L.professionGuide.missing, value, detail = detail }
end

local function say(path, text)
    path.lines[#path.lines + 1] = text
end

-- The recipes that give points ask for something else too.
local function sayGated(path)
    if path.state == "gated" then
        say(path, L.rewardProfessionStretchGated)
    end
end

-- Whether the next points come from this very recipe: it is known, then.
local function advises(path, recipe)
    local advised = path.nextPoints and path.nextPoints.recipe
    return advised ~= nil and advised.id == recipe.id
end

-- What the step says in each state of the progress.
local says = {}

function says.miningGather(path)
    addGroup(path.facts, nil, L.miningHints[path.progress.miningHint])
end

function says.miningUnknown(path)
    say(path, L.rewardMiningUnknown)
end

function says.firstAidStarter(path)
    local progress, selected, words = path.progress, path.selected, L.professionGuide
    local recipe = progress.recipe
    local group = path.recipes and path.recipes[selected.id]
    local known = group and group.values and group.values[recipe.id] or advises(path, recipe)
    local source = not known
        and (
            recipe.pattern and missingFact(Names.npc(progress.trainer), words.brackenwall)
            or missingFact(words.trainer:format(skillName(selected)))
        )
    local cloth = recipe.cloth and Names.item(recipe.cloth) or Names.item("Linen Cloth")
    checkFacts(path, source, ("%d × %s"):format(recipe.clothCount or 1, cloth))
    sayGated(path)
end

function says.fishingPractice(path)
    addGroup(path.facts, nil, L.rewardFishingArtisanPractice)
end

function says.cookingPractice(path, view)
    local recipe = path.progress.recipe
    sayGated(path)
    local seller = recipe.sourceHint and not advises(path, recipe) and L[recipe.sourceHint]
    local ingredients = {}
    for index, id in ipairs(recipe.reagents) do
        local name = addon.NameCatalog.itemName(view.core.platform, id) or L.rewardCookingPracticeItems[id]
        ingredients[index] = L.rewardCookingPracticeMaterial:format(addon.Widgets.display(name))
    end
    checkFacts(path, seller and missingFact(seller[1], seller[2]), table.concat(ingredients, ", "), true)
end

function says.gather(path)
    local progress, facts, words = path.progress, path.facts, L.professionGuide
    if not progress.npc then
        addGroup(facts, nil, L.rewardSkinningStart)
        return
    end
    local final = path.selected.rank >= 295
    facts[1] = { words.creature, Names.npc(progress.npc, true) }
    facts[2] = {
        words.levels,
        final and "59" or ("%d–%d"):format(progress.minimumLevel, progress.maximumLevel),
    }
    facts[3] = { words.check, words.checkSkin }
end

function says.craft(path, view)
    local progress, facts, words = path.progress, path.facts, L.professionGuide
    if path.state == "unknown" then
        facts[1] = { words.before, words.open:format(skillName(path.selected)) }
        facts[2] = { words.check, words.checkBags }
        return
    end
    sayGated(path)
    local recipe = progress.recipe
    local source
    if recipe.source == "trainer" then
        source = missingFact(
            progress.trainer and Names.npc(progress.trainer) or words.trainer:format(skillName(path.selected))
        )
    elseif recipe.pattern then
        local name = addon.Widgets.display(Names.recipe(recipe.name))
        local pattern = addon.NameCatalog.itemName(view.core.platform, recipe.pattern)
        pattern = pattern and addon.Widgets.display(pattern) or L.rewardProfessionPattern:format(name)
        local how = recipe.source == "vendor" and words.sellsFew or words.drops
        source = missingFact(pattern, how:format(Names.npc(recipe.npc)))
    end
    checkFacts(path, source)
end

function says.book(path, view)
    path.facts = view:rankSource(path.progress.source)
end
says.quest = says.book

function says.trainer(path, view)
    local progress, private, prices = path.progress, view.core.private, view.core.prices
    path.facts[1] = { L.guidamiFacts.trainer, Names.npc(progress.trainer) }
    local cost = private
        and prices
        and progress.target
        and private:rankCost(path.selected.id, progress.target)
    path.facts[2] = cost and { L.guidamiFacts.cost, prices:money(cost) } or nil
end

-- The recipe of the next points is still to learn: the step is that lesson.
local function learnFirst(path, view)
    local learn, place = path.nextPoints.learn, path.nextPoints.place
    path.facts = routeLearning(view.core.platform, { recipe = learn }, place, view:learningText(learn))
    path.progress = {
        skill = path.selected,
        state = "trainer",
        source = place,
        map = place and place.map,
        trainer = place and place.npc,
    }
end

-- First Aid at 225 of 300: the bandages of all these points are planned
-- together, and what is missing is only the count of the cloth.
local function plansBandages(path)
    local skill, result = path.selected, path.nextPoints
    return skill.id == 129
        and skill.rank == 225
        and skill.maximum == 300
        and result
        and result.craftCount
        and result.recipe.id == 10840
end

local function countCloth(path, view)
    local reagent = path.nextPoints.reagents[1]
    if reagent.have == nil then
        local cloth = addon.NameCatalog.itemName(view.core.platform, reagent.id)
            or L.rewardFirstAidMageweaveCloth
        say(path, L.rewardFirstAidVerifyCloth:format(addon.Widgets.display(cloth)))
    end
end

-- The step card and "Materiali" say what to make and what is missing: here only
-- another recipe whose materials are all in the bags.
local function sayAlternative(path)
    local other, words = path.nextPoints.coveredAlternative, L.professionGuide
    if other then
        path.facts[#path.facts + 1] = {
            words.instead,
            addon.Widgets.display(Names.recipe(other.name)),
            detail = words.covered,
        }
    end
end

-- The level or the skill that the next rank waits for.
local function sayRequirement(path)
    local progress, words = path.progress, L.professionGuide
    local at = progress.requirement and words[progress.state == "skill" and "rankAt" or "levelAt"]
    if at then
        path.facts[#path.facts + 1] = { words.nextRank, at:format(progress.requirement) }
    else
        say(path, L.rewardProfessionProgressState[progress.state])
    end
end

-- No recipe of the data serves this rank: what the open window would tell.
local function sayUnread(path, view)
    local state, skill, words = path.state, path.selected, L.professionGuide
    if state == "unknown" then
        path.facts[#path.facts + 1] = { words.before, words.open:format(skillName(skill)) }
    elseif state == "gated" then
        sayGated(path)
    elseif
        state == "uncaptured" and addon.RewardRecipeMaterials.canReadCrafts(view.core.platform, skill.id)
    then
        say(path, L.rewardOpenProfession:format(skillName(skill)))
    elseif not path.progress.fishingHint and skill.id ~= 182 and skill.id ~= 186 then
        say(path, L.rewardProfessionStretchUnconfirmed)
    end
end

-- Below the cap a recipe to make or its shortage comes first; at the cap only
-- what opens the next rank, never a craft or a material.
local function describe(path, view)
    local state = path.state
    local text = says[path.progress.state]
    if state == "learn" then
        learnFirst(path, view)
    elseif plansBandages(path) then
        countCloth(path, view)
    elseif state == "covered" or state == "short" then
        sayAlternative(path)
    elseif text then
        text(path, view)
    elseif path.progress.state ~= "unsupported" or not path.belowCap then
        sayRequirement(path)
    else
        sayUnread(path, view)
    end
end

-- Where to fish: the first thing to know, or something for the meantime when
-- the next rank comes first.
local function addFishing(path)
    local progress, facts = path.progress, path.facts
    local hint = progress.fishingHint and L[progress.fishingHint]
    if not hint then
        return
    elseif progress.state == "trainer" or progress.state == "book" or progress.state == "quest" then
        addGroup(facts, L.professionGuide.meanwhile, hint)
        return
    end
    for index, fact in ipairs(hint) do
        table.insert(facts, index, fact)
    end
end

-- Below the cap, Herbalism and Mining past the Copper/Tin hints get the
-- representative gathering zone for their rank: the title of the step, unless
-- the next rank comes first.
local function addGathering(path, view)
    local selected, progress, words = path.selected, path.progress, L.professionGuide
    local platform = view.core.platform
    if not path.belowCap or selected.id ~= 182 and selected.id ~= 186 or progress.state == "miningGather" then
        return
    end
    local map, names, other = addon.GatheringAdvisor.zone(view.core, selected.id, selected.rank)
    local name = map and destinationName(platform, map)
    if not name then
        return
    end
    if progress.state == "trainer" then
        -- Until the next rank is within reach the map opens where to gather.
        path.facts[#path.facts + 1] =
            { words.meanwhile, L.professionNext.gatherZone:format(addon.Widgets.display(name)) }
    else
        path.progress = { skill = progress.skill, state = "gather", map = map }
    end
    if names and names[1] then
        for index, resource in ipairs(names) do
            names[index] = addon.Widgets.display(resource)
        end
        table.insert(path.facts, 1, { L.guidamiFacts.lookFor, table.concat(names, ", ") })
        local otherName = destinationName(platform, other)
        if otherName then
            table.insert(path.facts, 2, { words.alsoIn, addon.Widgets.display(otherName) })
        end
    end
end

-- The step of now with its materials, its places and what they cost.
local function present(path, view, faction)
    local selected, progress, result, facts = path.selected, path.progress, path.nextPoints, path.facts
    view:presentEvidence(progress, result, path.recipes)
    if result and result.fire then
        facts[#facts + 1] = { L.professionGuide.needs, L.professionGuide.fire }
    end
    -- A lesson comes before the materials of what it teaches.
    local crafts = path.state ~= "learn" and result
    if path.state ~= "learn" then
        view:addPlaceFacts(result, selected.id)
    end
    view:addGathererFacts(facts, selected, result, view:pairWaits(selected, progress))
    if faction == "Horde" then
        view:presentGather(selected, crafts, progress.state == "gather")
    end
    local costs = {}
    view:addPriceFacts(costs, result, path.choice, true)
    view.board.priceNote:setFacts(costs)
    view.stepFacts:setFacts(facts)
    Theme.setText(view.body, table.concat(path.lines, "\n"))
    view:layout()
end

--- Draws the page of a profession without the guided Leatherworking batch.
function View:presentPath(selected, profile, faction, level, captured)
    local core, model = self.core, addon.RewardRecipeMaterials
    local recipes = profile and profile.recipes
    local function bagStock(id)
        return bagCount(core.platform, id)
    end
    self.gather:Hide()
    self:hideStages(1)
    self.placeFacts = nil
    self.board.priceNote:setFacts({})
    local result, choice
    if self.combined then
        local step
        step, result, choice =
            Choice.combined(core, profile, faction, level, captured and captured[185], bagStock)
        if not result then
            if faction == "Horde" then
                self:presentGather(selected.fishing or selected)
            end
            self:presentCombined(localUnlocks(step, self.capital), choice, selected.cooking.maximum)
            return
        end
        -- Another recipe than the fish one: the rest is the page of Cooking.
        selected = selected.cooking
    end
    local routes = addon.ProfessionRoutes
    local step = routes and selected.rank ~= selected.maximum and routes.step(selected, faction)
    if step then
        self:presentRoute(selected, step, recipes, bagStock)
        return
    end
    local progress =
        model.localProgress(model.progress(profile, faction, level, selected.id), selected.id, self.capital)
    local belowCap = progress.state ~= "miningUnknown"
        and progress.state ~= "observationUnknown"
        and selected.rank < selected.maximum
    if belowCap and not result and selected.id ~= 186 and selected.id ~= 393 then
        result, choice = Choice.nextPoints(core.prices, selected, self.capture, bagStock, progress.recipe)
    end
    local path = {
        selected = selected,
        recipes = recipes,
        progress = progress,
        nextPoints = result,
        choice = choice,
        state = result and result.state,
        belowCap = belowCap,
        facts = {},
        lines = {},
    }
    describe(path, self)
    addFishing(path)
    if faction == "Horde" then
        addGathering(path, self)
    end
    present(path, self, faction)
end
