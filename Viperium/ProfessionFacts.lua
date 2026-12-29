local _, addon = ...
-- The facts of a step on the page Professioni and in the Guidami window: what a
-- recipe or a rank costs, who sells it, where a material is and what it is for.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local convertText, destinationName, farmingArea, itemLabel =
    ui.convertText, ui.destinationName, ui.farmingArea, ui.itemLabel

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

function View:learningText(recipe)
    local cost, seen = self:learningPrice(recipe)
    local prices = self.core.prices
    if cost and prices then
        local text = prices:money(cost)
        return seen and text or L.learningListed:format(text)
    end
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

-- Seller, zone and price of the recipe to learn, for the Guidami window. The
-- price is the one a trainer or merchant showed this player, else about the
-- published one.
function View:recipeFacts(route)
    local platform, prices, recipe = self.core.platform, self.core.prices, route.recipe
    local preview, labels = route.preview or {}, L.guidamiFacts
    local trainer = self.farmLearnTrainer
    local npc = trainer and trainer.npc or preview.npc or recipe.npc
    local zone = destinationName(platform, trainer and trainer.map or preview.map)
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

-- Who sells what a stop buys, where, and what it costs when every price is
-- known. `rows` are { id, quantity }.
function View:vendorFacts(vendor, rows)
    local prices, labels, facts, cost = self.core.prices, L.guidamiFacts, {}, 0
    facts[1] = { labels.vendor, addon.Widgets.display(Names.npc(vendor.name)) }
    if vendor.city then
        facts[2] = { labels.zone, addon.Widgets.display(vendor.city) }
    end
    for _, row in ipairs(rows) do
        local price = #rows == 1 and vendor.price or prices and prices:vendor(row.id)
        cost = cost and price and cost + price * row.quantity
    end
    if cost and cost > 0 and prices then
        facts[#facts + 1] = { labels.cost, prices:money(cost) }
    end
    return facts
end
