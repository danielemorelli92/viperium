local _, addon = ...
-- The words of a step on the page Professioni and in the Guidami window: what
-- an action asks for, where a recipe or a rank is learned and for how much,
-- where the materials come from and what they cost. A fact is a row of Facts.
local L, Names, Choice, Pairs = addon.L, addon.GameNames, addon.ProfessionChoice, addon.ProfessionPairs
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, itemLabel, skillName = ui.destinationName, ui.itemLabel, ui.skillName

-- Adds a group of Facts, with its title, when it holds something.
local function addGroup(facts, title, rows)
    if title and #rows > 0 then
        facts[#facts + 1] = { title = title }
    end
    for _, row in ipairs(rows) do
        facts[#facts + 1] = row
    end
end

local function farmingArea(platform, zone)
    local name = destinationName(platform, zone.map) or L.farmSourceUnknown
    return zone.areaKey and ("%s, %s"):format(L[zone.areaKey], name) or name
end

-- "Crea 16 × Thick Leather con 96 × Heavy Leather".
local function makeText(platform, action)
    local inputs = {}
    for index, input in ipairs(action.inputs) do
        inputs[index] = ("%d × %s"):format(input.quantity, itemLabel(platform, input.id))
    end
    return L.farmConvertAction:format(
        action.quantity,
        itemLabel(platform, action.item),
        table.concat(inputs, " + ")
    )
end

-- A sentence with what a conversion takes and what it gives.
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
        return makeText(platform, action)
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

-- "Feralas 74.5, 42.8": the zone with the spot of a merchant or trainer when it
-- is known. `source` is { npc, map, x?, y? }.
local function spotName(platform, source, area)
    local spot = addon.ProfessionAdvice.located(source)
    local zone = destinationName(platform, spot.map) or area
    return zone and spot.x and not spot.area and L.professionSpot:format(zone, spot.x, spot.y) or zone
end

-- "Hahrana Ironhide · Feralas 74.5, 42.8", nil when neither is known.
local function learningPlace(platform, source, area)
    local parts = {}
    parts[1] = source.npc and Names.npc(source.npc)
    local zone = spotName(platform, source, area)
    parts[#parts + 1] = zone and addon.Widgets.display(zone)
    return parts[1] and table.concat(parts, " · ") or nil
end

-- Where the recipe of a guided Leatherworking step is learned (list of Facts).
local function leatherLearningFacts(platform, route)
    local recipe, preview, labels = route.recipe, route.preview or {}, L.learningFacts
    local facts = { { labels.how, L.rewardLeatherLearnType[recipe.source] } }
    local place = learningPlace(platform, { npc = preview.npc or recipe.npc, map = preview.map })
    facts[#facts + 1] = place and { labels.place, place }
    if preview.minimum then
        facts[#facts + 1] = { labels.needs, L.rewardLeatherLearnSkill:format(preview.minimum) }
    end
    if recipe.pattern then
        facts[#facts + 1] = { labels.pattern, itemLabel(platform, recipe.pattern) }
    end
    return facts
end

-- The same in a few words, under the name of a later step.
local function leatherLearningSource(platform, route)
    local recipe, preview = route.recipe, route.preview or {}
    local text = learningPlace(platform, { npc = preview.npc or recipe.npc, map = preview.map })
        or L.rewardLeatherLearnType[recipe.source]
    return preview.minimum and text .. " · " .. L.rewardLeatherLearnSkill:format(preview.minimum) or text
end

-- Where the recipe of a route step is learned (list of Facts, with its title).
local function routeLearning(platform, step, place, price)
    local recipe, labels = step.recipe, L.learningFacts
    local facts = {
        { title = L.rewardLeatherLearnWhere },
        { labels.how, L.professionRouteLearnType[recipe.source] },
    }
    local where = place and learningPlace(platform, place, L.professionRoutePlaces[place.place])
    facts[#facts + 1] = where and { labels.place, where }
    if recipe.pattern then
        local pattern = addon.NameCatalog.itemName(platform, recipe.pattern)
        facts[#facts + 1] = pattern and { labels.pattern, addon.Widgets.display(pattern) }
    end
    facts[#facts + 1] = price and { labels.cost, price }
    facts[#facts + 1] = place and place.note and L.professionRouteNotes[place.note] or nil
    return facts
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

-- The auction house as another way to a pattern that somebody far away sells
-- or drops (a fact of the Guidami window), nil when it is no use.
function View:marketFact(recipe)
    local prices, labels = self.core.prices, L.guidamiFacts
    if not prices or not recipe.pattern or recipe.source == "auction" or recipe.source == "owned" then
        return nil
    end
    local market = addon.RecipeOffers.market(prices, recipe.pattern)
    return market
        and { labels.orAuction, market.price and prices:money(market.price) or labels.orAuctionLook }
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

--- What opens a rank that no trainer teaches: the manual and who sells it, or
--- the quest and who gives it.
function View:rankSource(source)
    local platform, catalog, words = self.core.platform, addon.NameCatalog, L.professionGuide
    if source.quest then
        local title = catalog.questName(platform, source.quest) or Names.quest(source.quest, source.title)
        return {
            { words.quest, addon.Widgets.display(title) },
            { words.from, learningPlace(platform, source) },
        }
    end
    local title = catalog.itemName(platform, source.item) or Names.item(source.title)
    return {
        { words.book, addon.Widgets.display(title) },
        { L.guidamiFacts.vendor, learningPlace(platform, source) },
    }
end

-- Seller, zone and price of the recipe to learn, for the Guidami window. The
-- price is the one a trainer or merchant showed this player, else about the
-- published one.
function View:recipeFacts(route)
    local platform, prices, recipe = self.core.platform, self.core.prices, route.recipe
    local preview, labels = route.preview or {}, L.guidamiFacts
    local trainer = self.farmLearnTrainer
    local npc = trainer and trainer.npc or preview.npc or recipe.npc
    local zone = spotName(platform, trainer or { npc = npc, map = preview.map })
    local cost = self:learningPrice(recipe)
    local facts = {}
    if npc and labels[recipe.source] and recipe.source ~= "auction" then
        facts[#facts + 1] = { labels[recipe.source], Names.npc(npc) }
    end
    if zone then
        facts[#facts + 1] = { labels.zone, addon.Widgets.display(zone) }
    end
    if cost and prices then
        facts[#facts + 1] =
            { recipe.source == "auction" and labels.auction or labels.cost, prices:money(cost) }
    end
    facts[#facts + 1] = self:marketFact(recipe)
    return facts
end

-- What the bags and the reserves hold of a material, for the step card.
function View.stockFacts(need)
    local labels = L.guidamiFacts
    local facts, reserves =
        {
            { labels.inBags, L.farmOfTotal:format(need.inBags or 0, need.total) },
        }, need.reserves or {}
    if (reserves.bank or 0) > 0 then
        facts[#facts + 1] = { labels.inBank, tostring(reserves.bank) }
    end
    if (reserves.mailbox or 0) > 0 then
        facts[#facts + 1] = { labels.inMailbox, tostring(reserves.mailbox) }
    end
    return facts
end

-- The facts of the Guidami window are { label, value } rows or sentences.
-- Stocks out of the bags and sources of the material to procure.
function View:materialFacts(need)
    local platform, labels, facts = self.core.platform, L.guidamiFacts, {}
    local reserves = need.reserves or {}
    if (reserves.bank or 0) > 0 then
        facts[#facts + 1] = { labels.inBank, tostring(reserves.bank) }
    end
    if (reserves.mailbox or 0) > 0 then
        facts[#facts + 1] = { labels.inMailbox, tostring(reserves.mailbox) }
    end
    if need.gather then
        local function spot(zone)
            return farmingArea(platform, zone) .. " · " .. Names.npc(zone.npcName, true)
        end
        local zone, alternative = need.gather.zone, need.gather.alternative
        facts[#facts + 1] = {
            labels.gather,
            zone and spot(zone)
                or need.gather.spot
                or destinationName(platform, need.gather.map)
                or L.farmSourceUnknown,
        }
        if zone and alternative then
            facts[#facts + 1] = { labels.alternative, spot(alternative) }
        end
    end
    if need.auction then
        local prices = self.core.prices
        local unit = prices and prices:unit(need.id)
        facts[#facts + 1] =
            { labels.auction, unit and prices:money(unit.price * need.quantity) or labels.auctionUnread }
    end
    if need.makes then
        facts[#facts + 1] =
            { labels.makes, ("%d × %s"):format(need.makes.quantity, itemLabel(platform, need.makes.item)) }
    end
    if need.lacking then
        local names = {}
        for index, row in ipairs(need.lacking) do
            names[index] = ("%d × %s"):format(row.quantity, itemLabel(platform, row.id))
        end
        facts[#facts + 1] = labels.lacking:format(table.concat(names, ", "))
    end
    if need.refused then
        facts[#facts + 1] = convertText(platform, need.refused, labels.convertRefused)
    end
    return facts
end

-- Who sells what a stop buys, where, and what it costs when every price is
-- known. `rows` are { id, quantity }.
function View:vendorFacts(vendor, rows)
    local prices, labels, facts, cost = self.core.prices, L.guidamiFacts, {}, 0
    facts[1] = { labels.vendor, addon.Widgets.display(Names.npc(vendor.name)) }
    if vendor.place then
        facts[2] = { labels.zone, addon.Widgets.display(vendor.place) }
    end
    for _, row in ipairs(rows) do
        local price = prices and prices:vendor(row.id)
        cost = cost and price and cost + price * row.quantity
    end
    if cost and cost > 0 and prices then
        facts[#facts + 1] = { labels.cost, prices:money(cost) }
    end
    return facts
end

-- Where to gather what is missing for the batch, zone and creature, and what
-- to make instead of buying it: its own list, which the card of the current step
-- shows once the recipe is learned. The cards of the later steps name the places.
function View:addPlaceFacts(result, skillID)
    local plan, platform = self:batchPlan(result, skillID), self.core.platform
    local prices = self.core.prices
    local made, places, unread = {}, {}, false
    for _, row in ipairs(plan and plan.made or {}) do
        made[#made + 1] = {
            itemLabel(platform, row.item),
            (row.make.swap and L.makeSwap or L.makeYourself):format(row.quantity),
            detail = row.make.swap and L.makeSwapWhy or row.make.own and L.makeSmeltWhy or L.makeYourselfWhy,
        }
    end
    for _, row in ipairs(plan and plan.missing or {}) do
        local place = result.places[row[1]] or self:materialPlace(row[1])
        if place and not plan.chosen[row[1]] then
            places[#places + 1] = { itemLabel(platform, row[1]), place.how, detail = place.zones }
            if plan.sources[row[1]] ~= "vendor" then
                if prices:unit(row[1]) then
                    places[#places + 1] = { L.guidamiFacts.orAuction, self:auctionText(row[1], row[2]) }
                else
                    unread = true
                end
            end
        end
    end
    if places[1] then
        for _, row in ipairs(self:finishedFacts(result)) do
            places[#places + 1] = row
        end
    end
    -- Said once, however many materials have no price.
    if unread then
        places[#places + 1] = { L.guidamiFacts.orAuction, L.guidamiFacts.auctionUnread }
    end
    self.placeFacts = {}
    addGroup(self.placeFacts, L.makeTitle, made)
    addGroup(self.placeFacts, L.gatherTitle, places)
end

-- What the gathering profession joined to this one does for it: the rank that
-- a missing material asks for, or where to gather while the crafting one waits
-- for the character's level. Adds its rows to `facts`.
function View:addGathererFacts(facts, selected, result, waits)
    local gathering = selected.gathering
    if not gathering then
        return
    end
    local need = Pairs.need(gathering, result and result.plan)
    local rows = {}
    if need then
        rows[1] =
            { L.pairRaise:format(need.rank), L.pairRaiseFor:format(itemLabel(self.core.platform, need.item)) }
        rows[2] = { L.guidamiFacts.orAuction, self:auctionText(need.item, need.missing) }
    elseif waits and gathering.rank < gathering.maximum then
        local zone = addon.GatheringAdvisor.zone(self.core, gathering.id, gathering.rank)
        local name = destinationName(self.core.platform, zone)
        rows[1] = name
            and { L.pairMeanwhile, L.professionNext.gatherZone:format(addon.Widgets.display(name)) }
    end
    addGroup(facts, skillName(gathering), rows)
end

-- Who sells the supplies among `wanted` (item IDs): a row for each merchant, with
-- its place, and the supplies when they are not all from the same one.
function View:supplyFacts(wanted)
    local platform, prices = self.core.platform, self.core.prices
    local stops, byName = {}, {}
    for _, id in ipairs(wanted) do
        local unit = prices:unit(id)
        local vendor = unit
            and unit.source == "vendor"
            and addon.RewardRecipeMaterials.guidamiMerchantSource(platform, id)
        if vendor then
            local stop = byName[vendor.name]
            if not stop then
                stop = { vendor = vendor, items = {} }
                byName[vendor.name], stops[#stops + 1] = stop, stop
            end
            stop.items[#stop.items + 1] = itemLabel(platform, id)
        end
    end
    local facts = {}
    for index, stop in ipairs(stops) do
        local place = stop.vendor.place and addon.Widgets.display(stop.vendor.place)
        facts[index] = {
            L.guidamiFacts.vendor,
            addon.Widgets.display(Names.npc(stop.vendor.name)),
            detail = #stops > 1 and table.concat({ place or "", table.concat(stop.items, ", ") }, "\n")
                or place,
        }
    end
    return facts
end

-- What is left to buy for the batch (one craft without a count) and why this
-- recipe (ProfessionChoice.facts). Adds its rows to `facts`; `untitled` inside
-- a panel that already says "Materiali".
function View:addPriceFacts(facts, result, choice, untitled)
    local prices = self.core.prices
    if not prices or not result or not result.reagents or #result.reagents == 0 then
        return
    end
    local cost
    local wanted = {}
    if result.plan then
        local missing = {}
        for index, row in ipairs(result.plan.missing) do
            missing[index] = { id = row[1], need = row[2] }
            wanted[index] = row[1]
        end
        cost = prices:cost(missing, 1)
    else
        cost = prices:cost(result.reagents, result.craftCount or 1)
        for index, reagent in ipairs(result.reagents) do
            wanted[index] = reagent.id
        end
    end
    addGroup(facts, nil, self:supplyFacts(wanted))
    addGroup(facts, not untitled and L.priceTitle, prices:costFacts(cost))
    addGroup(facts, nil, Choice.facts(prices, choice))
end

ui.addGroup = addGroup
ui.convertText = convertText
ui.farmingAction = farmingAction
ui.farmingArea = farmingArea
ui.learningPlace = learningPlace
ui.leatherLearningFacts = leatherLearningFacts
ui.leatherLearningSource = leatherLearningSource
ui.routeLearning = routeLearning
