local _, addon = ...
-- The current step of a profession without the guided Leatherworking batch, as
-- the Guidami window shows it (GuidamiFrame.present).
local L, Names, Pairs, View = addon.L, addon.GameNames, addon.ProfessionPairs, addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, gatherRequest, itemLabel = ui.destinationName, ui.gatherRequest, ui.itemLabel
local nextStepLine, professionArt, recipeLabel = ui.nextStepLine, ui.professionArt, ui.recipeLabel
local skillName, Stations = ui.skillName, addon.ProfessionStations

--- The facts of the page for a step that has none of its own: a recipe nobody
--- has read yet (where it is learned, what it takes), what to disenchant.
function View:pageFacts()
    local result = {}
    for _, fact in ipairs(self.stepFacts.list or {}) do
        if type(fact) ~= "table" then
            result[#result + 1] = fact
        elseif not fact.title and fact[1] ~= L.professionGuide.nextRank then
            -- The title already names the level of the next rank.
            result[#result + 1] = { fact[1], fact.detail and fact[2] .. " · " .. fact.detail or fact[2] }
        end
    end
    return result
end

local function lessonFacts(self, recipe, npc, zone)
    local prices, labels, facts = self.core.prices, L.guidamiFacts, {}
    local cost = self:learningPrice(recipe)
    if npc and labels[recipe.source] and recipe.source ~= "auction" then
        facts[#facts + 1] = { labels[recipe.source], Names.npc(npc) }
    end
    if zone then
        facts[#facts + 1] = { labels.zone, zone }
    end
    if cost and prices then
        facts[#facts + 1] =
            { recipe.source == "auction" and labels.auction or labels.cost, prices:money(cost) }
    end
    facts[#facts + 1] = self:seasonFact(recipe, npc)
    facts[#facts + 1] = self:marketFact(recipe)
    return facts
end

-- The last card of the path: what to craft and how far the profession gets.
local function craftCard(skill, title, target)
    return {
        kind = "craft",
        tag = L.professionStepKinds.craft,
        title = title,
        lines = { { name = skillName(skill), count = ("%d/%d"):format(skill.rank, target or skill.maximum) } },
    }
end

local function zoneOf(platform, map)
    local zone = destinationName(platform, map)
    return zone and addon.Widgets.display(zone) or nil
end

-- The step of now, as its pieces share it (`work`):
--   view, skill           the page and the profession that the step is about
--   evidence, result      what the page worked out for it
--   recipe, name          the recipe to craft or to learn, if there is one
--   character             { profile, faction, level }
--   state                 the answer

-- What to do and where: `source` holds the exact spot, `npc` who to look for.
local function go(work, kind, title, map, npc, source)
    local state, kinds = work.state, L.professionStepKinds
    state.action, state.kind, state.title = kind, kinds[kind] or kinds.next, title
    state.place = zoneOf(work.view.core.platform, map)
    if addon.isInteger(map, 1, 100000) then
        local exact = source and source.map == map and source or { map = map, npc = npc }
        exact = addon.ProfessionAdvice.located(exact)
        state.map = {
            map = map,
            x = exact.x,
            y = exact.y,
            label = npc and Names.npc(npc) or nil,
            quest = exact.quest,
        }
    end
end

-- The recipe of the fish of `stage` is still to learn.
local function learnFish(work, stage)
    local state, labels, craft = work.state, L.guidamiFacts, L.professionNext.craft
    local name = recipeLabel(stage.batch)
    -- The map of the stage is where to fish: the merchant can be elsewhere.
    local seller = addon.ProfessionAdvice.merchant(stage.vendor)
    go(work, "trainer", L.professionNext.learn:format(name), seller and seller.map or stage.map, stage.vendor)
    state.kind = L.guidamiKinds.learn
    state.facts = { stage.vendor and { labels.vendor, Names.npc(stage.vendor) } or nil }
    if state.place then
        local place = seller and L.professionSpot:format(state.place, seller.x, seller.y) or state.place
        state.facts[#state.facts + 1] = { labels.zone, place }
    end
    state.facts[#state.facts + 1] = work.view:marketFact({ pattern = stage.recipe, source = "vendor" })
    state.item = stage.recipe
    state.steps = { { lines = {} }, craftCard(work.skill, craft:format(name)) }
end

-- Fish first: the food of this stage needs it.
local function fishFirst(work, selected, shared)
    local state, stage, craft = work.state, shared.stage, shared.craft
    local need = craft and craft.reagents and craft.reagents[1]
    local fish = itemLabel(work.view.core.platform, stage.raw)
    work.skill = selected.fishing or work.skill
    local map = (shared.waters or stage).map
    go(work, "gather", L.homeGatherFish:format(fish), map)
    state.gather = { skill = 356, item = stage.raw, map = map }
    state.item = stage.raw
    local line
    if need then
        local total = need.need * (craft.craftCount or 1)
        state.goal = { have = math.min(need.have or 0, total), need = total }
        state.left = math.max(1, total - (need.have or 0))
        state.facts = { { L.guidamiFacts.orAuction, work.view:auctionText(stage.raw, state.left) } }
        line = { id = stage.raw, name = fish, count = ("%d/%d"):format(state.goal.have, state.goal.need) }
    end
    state.next = { title = L.professionNext.craft:format(recipeLabel(stage.batch)), item = stage.batch.item }
    state.steps = {
        { lines = { line } },
        craftCard(selected.cooking, state.next.title, craft and craft.target),
    }
end

-- The recipe is to learn: where, for how much, and what to get after it.
local function learnRecipe(work)
    local view, state, result = work.view, work.state, work.result
    local recipe, name = work.recipe, work.name
    local place = result.place or work.evidence.progress.source or {}
    local source = result.learn or work.evidence.recipe or recipe
    local npc = place.npc or source.npc
    local kind = source.source == "auction" and "purchase" or "trainer"
    go(work, kind, L.professionNext.learn:format(name), place.map, npc, place)
    state.kind = L.guidamiKinds.learn
    -- A merchant that moves has a zone and no spot.
    local roams = not state.place and L.professionRoutePlaces[place.place] or nil
    state.facts = lessonFacts(view, source, npc, state.place or roams)
    -- Whether it is learned already is not known until the window is read.
    state.openProfession = view.unread
    state.item = source.pattern or recipe.item
    state.next = { title = L.professionNext.craft:format(name), item = recipe.item }
    -- What to get for it is known already: its cards follow.
    state.steps = { { lines = {} } }
    if result.reagents and result.reagents[1] then
        local order, _, titleOf = view:procurementOrder(result, work.skill.id)
        for _, card in ipairs(view:stepCards(order, titleOf)) do
            state.steps[#state.steps + 1] = card
        end
    end
    local crafts = result.craftCount and L.professionStepTitles.craft:format(result.craftCount, name)
    state.steps[#state.steps + 1] = craftCard(work.skill, crafts or state.next.title, result.target)
    if view:patternInMail(source) then
        local pattern = itemLabel(view.core.platform, source.pattern)
        state.next = { title = state.title, item = state.item }
        go(work, "withdraw", L.professionStepTitles.withdrawOne:format(1, pattern))
        state.kind, state.facts = L.guidamiKinds.mailbox, nil
    end
end

-- Several materials at the same stop: the list, and what they cost together.
local function listStop(work, rows, mail)
    local view, state, labels = work.view, work.state, L.guidamiFacts
    local prices, kind = view.core.prices, rows[1].kind
    state.linesTitle = L.guidamiList
    local cost = 0
    for index, row in ipairs(rows) do
        state.lines[index] = {
            id = row.item,
            name = itemLabel(view.core.platform, row.item),
            have = row.have,
            need = row.total,
            detail = row.detail,
        }
        cost = cost and row.price and cost + row.price
    end
    if kind == "purchase" then
        view:addBought(state.lines, mail, rows)
        state.facts = {
            cost and { labels.cost, prices:money(cost) } or { labels.auction, labels.auctionUnread },
        }
    elseif kind == "gather" then
        state.facts = {
            { labels.auction, cost and prices:money(cost) or labels.auctionUnread },
            unpack(view:finishedFacts(work.result)),
        }
    end
end

-- One material: how many of it are here, and where to get the others.
local function singleStop(work, rows, mail)
    local state, first = work.state, rows[1]
    state.goal = { have = first.have - (first.waiting or 0), need = first.total }
    state.facts = first.facts
    if first.waiting then
        table.insert(state.facts, 1, { L.guidamiFacts.inMailbox, tostring(first.waiting) })
    end
    if (first.auction or first.kind == "gather") and work.view:addBought(state.lines, mail, rows) then
        state.linesTitle = L.guidamiInMail
    end
    state.kind = first.vendor and L.guidamiKinds.vendor
        or first.auction and L.guidamiKinds.auction
        or state.kind
end

-- The first stop before the craft: where to go and what to get there.
local function firstStop(work, order, groups, titleOf)
    local state, rows = work.state, order[1]
    local first = rows[1]
    go(work, first.kind, titleOf(rows), first.map)
    state.place, state.item, state.left = first.place, first.item, first.missing
    state.gather = first.kind == "gather" and gatherRequest(first.item, first.map) or nil
    state.vendor = first.vendor
    state.openProfession, state.opens = first.kind == "convert" and not first.swap, first.skill
    if first.vendor then
        local vendor = first.vendor
        state.map = {
            map = vendor.map,
            x = vendor.x and vendor.x * 100,
            y = vendor.y and vendor.y * 100,
            label = Names.npc(vendor.name),
        }
    end
    if first.kind == "convert" then
        state.kind, state.facts = L.guidamiKinds.convert, first.facts
        state.lines, state.linesTitle = first.inputs, L.guidamiMaterials
        if not first.swap then
            Stations.add(work.view, state, first.recipe, first.skill)
        end
    elseif rows[2] then
        listStop(work, rows, groups.mail)
    else
        singleStop(work, rows, groups.mail)
    end
    if first.mail then
        state.kind = L.guidamiKinds.mailbox
    end
end

-- Everything is here: the craft, its materials and the recipe that follows.
local function craftNow(work, craft)
    local view, state, result, recipe = work.view, work.state, work.result, work.recipe
    go(work, "craft", craft)
    state.item, state.recipe, state.openProfession = recipe.item, recipe.id, true
    state.linesTitle = L.guidamiMaterials
    for index, reagent in ipairs(result.reagents) do
        state.lines[index] = {
            id = reagent.id,
            name = itemLabel(work.view.core.platform, reagent.id),
            have = reagent.have,
            need = reagent.need * (result.craftCount or 1),
        }
    end
    local coming = work.evidence.steps and work.evidence.steps[2]
    state.next = coming
            and {
                title = L.professionNext.craft:format(recipeLabel(coming.recipe)),
                item = coming.recipe.item,
            }
        or nil
    Stations.add(view, state, recipe.id, work.skill.id)
end

-- A recipe to craft: the stops before it, if any, then the craft.
local function craftRecipe(work)
    local view, state, result = work.view, work.state, work.result
    local craft = L.professionStepTitles.craft:format(result.craftCount or 1, work.name)
    local order, groups, titleOf = view:procurementOrder(result, work.skill.id)
    local rows, last = order[1], craftCard(work.skill, craft, result.target)
    if not rows then
        craftNow(work, craft)
        state.steps = { last }
        return
    end
    state.steps = view:stepCards(order, titleOf)
    state.steps[#state.steps + 1] = last
    firstStop(work, order, groups, titleOf)
    -- Conversions go one at a time: the other one comes next.
    local after = rows[1].kind == "convert" and rows[2] and { rows[2] } or order[2]
    state.next = after and { title = titleOf(after), item = not after[2] and after[1].item or nil }
        or { title = craft, item = work.recipe.item }
end

-- The next rank is to learn: from whom, or by which book or quest.
local function learnRank(work, progress, text)
    local view, state, labels = work.view, work.state, L.guidamiFacts
    local private, prices, target = view.core.private, view.core.prices, progress.target
    local title = target and L.guidamiRank:format(target) or text
    go(work, "trainer", title, progress.map, progress.trainer, progress.source)
    state.kind, state.facts = L.guidamiKinds.rank, {}
    if progress.state == "trainer" and target and progress.trainer then
        state.facts[1] = { labels.trainer, Names.npc(progress.trainer) }
    elseif progress.source then
        state.facts = view:rankSource(progress.source)
    end
    state.facts[#state.facts + 1] = state.place and { labels.zone, state.place }
    local cost = private and prices and target and private:rankCost(work.skill.id, target)
    if cost then
        state.facts[#state.facts + 1] = { labels.cost, prices:money(cost) }
    end
end

-- The zone to gather in for the rank of now, { map, name, finds }: empty for
-- the professions that have none.
local function gatheringZone(work, progress)
    local core, skill = work.view.core, work.skill
    if
        work.character.faction ~= "Horde"
        or skill.rank >= skill.maximum
        or not (skill.id == 182 or skill.id == 186 or skill.id == 393 and not progress.npc)
    then
        return {}
    end
    local map, finds = addon.GatheringAdvisor.zone(core, skill.id, skill.rank)
    return { map = map, name = map and zoneOf(core.platform, map), finds = finds }
end

-- Where to gather and what to look for.
local function gatherThere(work, progress, text, zone)
    local state, skill, map = work.state, work.skill, zone.map or progress.map
    go(work, "gather", zone.name and L.professionNext.gatherZone:format(zone.name) or text, map)
    state.gather = { skill = skill.id == 185 and 356 or skill.id, map = map }
    local names = zone.name and zone.finds and zone.finds[1] and zone.finds or nil
    for index, resource in ipairs(names or {}) do
        names[index] = skill.id == 393 and Names.npc(resource, true) or addon.Widgets.display(resource)
    end
    state.facts = names and { { L.guidamiFacts.lookFor, table.concat(names, ", ") } }
        or addon.copy(
            progress.fishingHint and L[progress.fishingHint]
                or skill.id == 393 and not progress.npc and L.rewardSkinningStart
                or {}
        )
end

-- No recipe: a rank to learn, gathering, or a level to reach. False when
-- nothing is left to do.
local function withoutRecipe(work)
    local view, skill, character = work.view, work.skill, work.character
    local profile, faction, level = character.profile, character.faction, character.level
    local model, alone = addon.RewardRecipeMaterials, skill
    if skill.gathering then
        -- What the crafting half itself waits for.
        alone = addon.copy(skill)
        alone.gathering = nil
    end
    local text = nextStepLine(view.core, profile, faction, level, alone, view.capital, view.capture)
    local progress =
        model.localProgress(model.progress(profile, faction, level, skill.id), skill.id, view.capital)
    if not text or progress.state == "complete" then
        return false
    end
    if progress.state == "trainer" or progress.state == "book" or progress.state == "quest" then
        learnRank(work, progress, text)
        return true
    end
    local zone, state = gatheringZone(work, progress), progress.state
    if zone.name or state == "gather" or state == "fishingPractice" or progress.fishingHint then
        gatherThere(work, progress, text, zone)
        return true
    end
    go(work, "next", text, progress.map, progress.trainer, progress.source)
    work.state.openProfession = skill.rank < skill.maximum
    work.state.facts = work.evidence == view.evidence and view:pageFacts() or nil
    return true
end

local practiceMaps = { rewardFishingStarterPractice = 1411, rewardFishingCityPractice = 1454 }

-- The fish of the stage is out of reach: where to raise Fishing meanwhile, or
-- who teaches its next rank.
local function raiseFishing(work, selected, shared)
    local hint, state = shared.fishingHint, work.state
    work.skill = selected.fishing or work.skill
    if hint then
        go(work, "gather", L.homeGatherWaters[hint], practiceMaps[hint])
        state.gather = { skill = 356, map = practiceMaps[hint] }
        state.facts = addon.copy(L[hint])
    elseif not withoutRecipe(work) then
        return false
    end
    state.lines = { L.rewardProfessionCombinedFishingSkill:format(shared.fishingNeeded) }
    state.steps = { { lines = {} } }
    return true
end

--- The icon of the step and the rank it starts from.
function View:finishState(state, skill, recipe)
    local platform = self.core.platform
    local api = platform.api
    state.icon = state.item
            and platform:read(api.C_Item and api.C_Item.GetItemIconByID or api.GetItemIcon, state.item)
        or recipe and platform:read(
            api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
            recipe.id
        )
        or professionArt[skill.id]
    if state.item then
        self:requestRouteItem(state.item)
    end
    state.profession, state.skill = skillName(skill), state.opens or skill.id
    state.rank, state.maximum = skill.rank, skill.maximum
    return state
end

-- The current step of a profession for the Guidami window, from what the page
-- just worked out. Nil when there is nothing left to do.
local function stepState(self, selected, character, evidence)
    local result, shared = evidence.result, evidence.combined
    local recipe = result and result.recipe
    local work = {
        view = self,
        skill = selected.cooking or selected,
        evidence = evidence,
        result = result,
        recipe = recipe,
        name = recipe and recipeLabel(recipe),
        character = character,
        state = { path = true, lines = {}, left = 1 },
    }
    local cooks = shared and (shared.state == "cook" or shared.state == "bridgeCook")
    if shared and shared.stage and (shared.state == "verifyRecipe" or shared.state == "learn") then
        learnFish(work, shared.stage)
    elseif shared and shared.state == "fishingSkill" then
        if not raiseFishing(work, selected, shared) then
            return nil
        end
    elseif shared and shared.stage and shared.state ~= "cap" and not cooks then
        fishFirst(work, selected, shared)
    elseif recipe and (result.learn or evidence.progress.state == "trainer") then
        learnRecipe(work)
    elseif recipe and result.reagents and result.reagents[1] then
        craftRecipe(work)
    elseif not withoutRecipe(work) then
        return nil
    end
    return self:finishState(work.state, work.skill, work.recipe)
end

-- The step of the gathering half of a pair, when it comes before `state`, the
-- step of the crafting one: a rank to learn or to raise for a missing material,
-- or the only thing to do while the crafting half waits.
local function gathererState(self, selected, state, character)
    local gathering, evidence = selected.gathering, self.evidence
    local waits = self:pairWaits(selected, evidence.progress)
    local digs = state
        and state.action == "gather"
        and state.gather
        and state.gather.skill == gathering.id
        and gathering.rank == gathering.maximum
    local settled = state
        and (state.action == "purchase" or state.action == "convert")
        and state.kind ~= L.guidamiKinds.learn
    local need = settled and Pairs.need(gathering, evidence.result and evidence.result.plan)
    if not waits and not digs and not need then
        return nil
    end
    local own = stepState(self, gathering, character, { progress = {} })
    if not own or own.action ~= "trainer" and (digs or own.action ~= "gather") then
        return nil
    end
    own.facts = own.facts or {}
    if need then
        local item = itemLabel(self.core.platform, need.item)
        table.insert(own.facts, 1, { L.pairRaise:format(need.rank), L.pairRaiseFor:format(item) })
        own.facts[#own.facts + 1] = { L.guidamiFacts.orAuction, self:auctionText(need.item, need.missing) }
    end
    own.next = state and { title = state.title, item = state.item } or nil
    if state then
        -- The steps of the crafting half follow, on the page too.
        own.steps = { { lines = {} } }
        for index, entry in ipairs(state.steps or {}) do
            local following = addon.copy(entry)
            following.kind, following.tag = entry.kind or state.action, entry.tag or state.kind
            following.title, following.place = entry.title or state.title, entry.place or state.place
            own.steps[index + 1] = following
        end
    end
    return own
end

function View:pathState(selected, profile, faction, level)
    local character = { profile = profile, faction = faction, level = level }
    local state = stepState(self, selected, character, self.evidence)
    return selected.gathering and gathererState(self, selected, state, character) or state
end
