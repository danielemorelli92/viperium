local _, addon = ...
-- Guidami for the professions without the guided Leatherworking batch.
local L, Names, Pairs = addon.L, addon.GameNames, addon.ProfessionPairs
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, destinationName, gatherRequest, itemLabel, nextStepLine =
    ui.bagCount, ui.destinationName, ui.gatherRequest, ui.itemLabel, ui.nextStepLine
local professionArt, skillName = ui.professionArt, ui.skillName

-- The followed profession after the list was read: joined with another one,
-- alone again, or no longer known.
function View:keepGuided(skills)
    if not self.guided then
        return
    end
    local joined = { [185] = "combined", [356] = "combined", [393] = 165, [186] = 164, [182] = 171 }
    local ids = {}
    for _, skill in ipairs(skills) do
        ids[skill.id] = true
    end
    if not ids[self.guided] then
        local other = self.guided == "combined" and (ids[356] and 356 or 185) or joined[self.guided]
        self.guided = other and ids[other] and other or nil
        self.lastGuided = self.guided
        if not self.guided then
            -- Unlearned: nothing is left to resume from the minimap either.
            self:stopGuidami()
        end
    end
    self.farmingEnabled = self.guided ~= nil and self.guided == self.selectedSkill or nil
end

--- The row that stands for a profession in the joined list: its pair, or the
--- gathering one once the followed crafting profession is finished.
function View:joinedSkill(skills, id)
    for _, skill in ipairs(skills) do
        if skill.gathering and skill.gathering.id == id then
            return skill.id
        end
    end
    local successor = self.guided and Pairs.successor(skills, self.guided)
    if successor then
        id = id == self.guided and successor or id
        self.guided, self.lastGuided = successor, successor
    end
    return id
end

--- Whether the crafting half of a pair can do nothing now: it is at its cap and
--- the next rank asks for a higher level. The gathering half goes on, if it can.
function View.pairWaits(_, skill, progress)
    local gathering, state = skill.gathering, progress and progress.state
    return gathering ~= nil
        and gathering.rank < gathering.maximum
        and skill.rank >= skill.maximum
        and state ~= "trainer"
        and state ~= "book"
        and state ~= "quest"
end

--- The reading of one of this character's professions: the catalogue has no
--- name of its own for all of them, Mining among others.
function View:ownSkill(id)
    local profiles = self.core.profiles
    local profile = profiles and profiles:localProfile(self.core.character)
    for _, row in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if row.id == id then
            return row
        end
    end
    return { id = id, name = "" }
end

-- What is left to do for a batch, by kind: { kind, item, missing, total, have,
-- map, vendor, place, facts, detail, inputs }. `facts` are the rows of the window
-- when the step is about this item alone, `detail` is its line among others.
function View:procurement(result, skillID)
    local platform, prices = self.core.platform, self.core.prices
    local plan = result.plan or self:batchPlan(result, skillID)
    local groups = {}
    local function add(row)
        groups[row.kind] = groups[row.kind] or {}
        table.insert(groups[row.kind], row)
    end
    if not plan then
        return groups
    end
    for id, units in pairs(plan.bank) do
        local total = plan.used[id]
        add({
            kind = "withdraw",
            item = id,
            missing = units,
            total = total,
            -- In the bags: what waits in the mail is a step of its own.
            have = total - units - (plan.mail[id] or 0),
            place = L.farmBank,
        })
    end
    local short = {}
    for _, entry in ipairs(plan.missing) do
        short[entry[1]] = true
    end
    for id, units in pairs(plan.mail) do
        groups.mail = groups.mail or {}
        table.insert(groups.mail, {
            kind = "withdraw",
            mail = true,
            short = short[id],
            item = id,
            missing = units,
            total = plan.used[id],
            have = plan.used[id] - units,
        })
    end
    for _, rows in pairs(groups) do
        table.sort(rows, function(a, b)
            return a.item < b.item
        end)
    end
    for _, entry in ipairs(plan.missing) do
        local id, missing = entry[1], entry[2]
        local have, unit = plan.used[id] or 0, prices:purchase(id, missing)
        local row = { item = id, missing = missing, have = have, total = have + missing, kind = "purchase" }
        row.waiting = plan.mail[id]
        local source, place, labels = plan.sources[id], result.places[id], L.guidamiFacts
        local facts, price = {}, unit and prices:money(unit.price * missing)
        if source == "vendor" then
            local vendor = addon.RewardRecipeMaterials.guidamiMerchantSource(platform, id)
            row.vendor, row.detail = vendor, L.professionSourceVendor
            row.place = vendor and vendor.city and addon.Widgets.display(vendor.city) or nil
            if vendor then
                facts = self:vendorFacts(vendor, { { id = id, quantity = missing } })
                row.detail = Names.npc(vendor.name)
            end
        elseif source == "gather" then
            row.kind, row.place, row.map = "gather", place.zone, place.map
            row.detail = place.how .. " · " .. place.zones
            facts[1] = { labels.gather, row.detail }
            facts[2] = { labels.auction, price or labels.auctionUnread }
            for _, fact in ipairs(self:finishedFacts(result)) do
                facts[#facts + 1] = fact
            end
            row.detail = row.detail .. (price and " · " .. L.professionSourceAuction .. " " .. price or "")
        else
            row.auction, row.detail = true, L.professionSourceAuction .. (price and " · " .. price or "")
            facts[1] = { labels.auction, price or labels.auctionUnread }
            -- Chosen on the page: where to gather it stays in sight.
            local ground = plan.chosen[id] and self:materialPlace(id)
            facts[2] = ground and { labels.orGather, ground.how .. " · " .. ground.zones } or nil
        end
        row.facts, row.price = facts, unit and unit.price * missing
        add(row)
    end
    for _, entry in ipairs(plan.made) do
        local inputs = {}
        for index, input in ipairs(entry.make.materials) do
            inputs[index] = {
                id = input[1],
                name = itemLabel(platform, input[1]),
                have = bagCount(platform, input[1]),
                need = input[2] * math.ceil(entry.quantity / entry.make.quantity),
            }
        end
        local skill = entry.make.skill or skillID
        add({
            kind = "convert",
            item = entry.item,
            missing = entry.quantity,
            skill = skill,
            swap = entry.make.swap,
            inputs = inputs,
            facts = not entry.make.swap
                    and {
                        skill ~= skillID and { L.guidamiFacts.profession, skillName(self:ownSkill(skill)) }
                            or L.guidamiFacts.cheaper,
                    }
                or nil,
        })
    end
    return groups
end

--- Adds what is already bought and waits in the mail to the lines of the step
--- that buys the rest, leaving out the items of `rows` and those still `short`.
--- True when it added any.
function View:addBought(lines, mail, rows)
    local listed, added = {}, false
    for _, row in ipairs(rows) do
        listed[row.item] = true
    end
    for _, row in ipairs(mail or {}) do
        if not listed[row.item] and not row.short then
            added = true
            lines[#lines + 1] = {
                id = row.item,
                name = itemLabel(self.core.platform, row.item),
                have = row.total,
                need = row.total,
                detail = #rows > 1 and L.guidamiFacts.inMailbox or nil,
            }
        end
    end
    return added
end

--- Whether the recipe to learn is owned but still in the mail.
function View:patternInMail(recipe)
    local private, pattern = self.core.private, recipe.pattern
    if recipe.source ~= "owned" or not pattern or not private or type(private.mailStock) ~= "function" then
        return false
    end
    local mail, bags = private:mailStock(), bagCount(self.core.platform, pattern)
    return mail ~= nil and bags == 0 and mail(pattern, bags) > 0
end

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
    facts[#facts + 1] = self:marketFact(recipe)
    return facts
end

--- The procurement of a batch as the stops to make, in order, the groups they
--- come from and the function that titles one of them.
function View:procurementOrder(result, skillID)
    local platform, titles = self.core.platform, L.professionStepTitles
    local groups = self:procurement(result, skillID)
    -- The mail comes after the last purchase in the auction house or the
    -- last material to gather: one visit takes everything.
    local later = groups.gather ~= nil
    for _, row in ipairs(groups.purchase or {}) do
        later = later or row.auction == true
    end
    local order = {}
    for _, kind in ipairs({ "withdraw", "mail", "gather", "purchase", "later", "convert" }) do
        local rows = groups[kind]
        if kind == "mail" or kind == "later" then
            rows = (kind == "later") == later and groups.mail or nil
        end
        order[#order + 1] = rows
    end
    local function titleOne(row)
        local text = row.kind == "gather" and L.guidamiProcure
            or row.swap and L.guidamiSwap
            or titles[row.kind .. "One"]
        return text:format(row.missing, itemLabel(platform, row.item))
    end
    -- Conversions go one at a time, each with its own materials.
    local function titleOf(rows)
        return rows[2] and rows[1].kind ~= "convert" and titles[rows[1].mail and "mailbox" or rows[1].kind]
            or titleOne(rows[1])
    end
    return order, groups, titleOf
end

--- One card of the page for each stop: its kind, title, place and materials.
function View:stepCards(order, titleOf)
    local cards, kinds = {}, L.professionStepKinds
    for index, rows in ipairs(order) do
        local first, lines = rows[1], {}
        for position, row in ipairs(rows) do
            local name = itemLabel(self.core.platform, row.item)
            -- A stop with several materials says where each one comes from.
            local place = row.kind == "gather" and row.place
            lines[position] = {
                id = row.item,
                name = place and ("%s · %s"):format(name, place) or name,
                count = ("%d/%d"):format(row.have or 0, row.total or row.missing),
            }
        end
        cards[index] = {
            kind = first.kind,
            tag = first.mail and L.guidamiKinds.mailbox or kinds[first.kind],
            title = titleOf(rows),
            place = first.place,
            lines = lines,
        }
    end
    return cards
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

-- The current step of a profession for the Guidami window, from what the page
-- just worked out. Nil when there is nothing left to do.
local function stepState(self, selected, profile, faction, level, evidence)
    local platform = self.core.platform
    local labels = L.guidamiFacts
    local prices = self.core.prices
    local kinds, titles, step = L.professionStepKinds, L.professionStepTitles, L.professionNext
    local skill = selected.cooking or selected
    local progress, result = evidence.progress, evidence.result
    local shared = evidence.combined
    local state = { path = true, lines = {}, left = 1 }
    local recipe = result and result.recipe
    local name = recipe and addon.Widgets.display(Names.recipe(recipe.name))
    local function zoneOf(map)
        local zone = destinationName(platform, map)
        return zone and addon.Widgets.display(zone) or nil
    end
    local function to(kind, title, map, npc, source)
        state.action, state.kind, state.title = kind, kinds[kind] or kinds.next, title
        state.place = zoneOf(map)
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
    local lesson = result and result.learn
    local pending = shared and (shared.state == "verifyRecipe" or shared.state == "learn") and shared.stage
    if pending then
        -- The map of the stage is where to fish: the merchant can be elsewhere.
        local seller = addon.ProfessionAdvice.merchant(pending.vendor)
        to(
            "trainer",
            step.learn:format(addon.Widgets.display(Names.recipe(pending.batch.name))),
            seller and seller.map or pending.map,
            pending.vendor
        )
        state.kind = L.guidamiKinds.learn
        state.facts = { pending.vendor and { labels.vendor, Names.npc(pending.vendor) } or nil }
        if state.place then
            state.facts[#state.facts + 1] = { labels.zone, state.place }
        end
        state.facts[#state.facts + 1] = self:marketFact({ pattern = pending.recipe, source = "vendor" })
        state.item = pending.recipe
        state.steps = {
            { lines = {} },
            craftCard(skill, step.craft:format(addon.Widgets.display(Names.recipe(pending.batch.name)))),
        }
    elseif
        shared
        and shared.state ~= "cap"
        and shared.stage
        and not (shared.state == "cook" or shared.state == "bridgeCook")
    then
        -- Fish first: the food of this stage needs it.
        local stage, craft = shared.stage, shared.craft
        local need = craft and craft.reagents and craft.reagents[1]
        local fish = itemLabel(platform, stage.raw)
        skill = selected.fishing or skill
        to("gather", L.homeGatherFish:format(fish), stage.map)
        state.gather = { skill = 356, item = stage.raw, map = stage.map }
        state.item = stage.raw
        if need then
            local total = need.need * (craft.craftCount or 1)
            state.goal = { have = math.min(need.have or 0, total), need = total }
            state.left = math.max(1, total - (need.have or 0))
            state.facts = { { labels.orAuction, self:auctionText(stage.raw, state.left) } }
        end
        state.next = {
            title = step.craft:format(addon.Widgets.display(Names.recipe(stage.batch.name))),
            item = stage.batch.item,
        }
        state.steps = {
            {
                lines = {
                    need and {
                        id = stage.raw,
                        name = fish,
                        count = ("%d/%d"):format(state.goal.have, state.goal.need),
                    } or nil,
                },
            },
            craftCard(selected.cooking, state.next.title, craft and craft.target),
        }
    elseif recipe and (lesson or progress.state == "trainer") then
        local place = result.place or progress.source or {}
        local source = lesson or evidence.recipe or recipe
        local npc, map = place.npc or source.npc, place.map
        to(source.source == "auction" and "purchase" or "trainer", step.learn:format(name), map, npc, place)
        state.kind = L.guidamiKinds.learn
        -- A merchant that moves has a zone and no spot.
        local roams = not state.place and L.professionRoutePlaces[place.place] or nil
        state.facts = lessonFacts(self, source, npc, state.place or roams)
        -- Whether it is learned already is not known until the window is read.
        state.openProfession = self.unread
        state.item = source.pattern or recipe.item
        state.next = { title = step.craft:format(name), item = recipe.item }
        -- What to get for it is known already: its cards follow.
        state.steps = { { lines = {} } }
        if result.reagents and result.reagents[1] then
            local order, _, titleOf = self:procurementOrder(result, skill.id)
            for _, card in ipairs(self:stepCards(order, titleOf)) do
                state.steps[#state.steps + 1] = card
            end
        end
        state.steps[#state.steps + 1] = craftCard(
            skill,
            result.craftCount and titles.craft:format(result.craftCount, name) or state.next.title,
            result.target
        )
        if self:patternInMail(source) then
            state.next = { title = state.title, item = state.item }
            to("withdraw", titles.withdrawOne:format(1, itemLabel(platform, source.pattern)))
            state.kind, state.facts = L.guidamiKinds.mailbox, nil
        end
    elseif recipe and result.reagents and result.reagents[1] then
        local count = result.craftCount or 1
        local craft = titles.craft:format(count, name)
        local order, groups, titleOf = self:procurementOrder(result, skill.id)
        local craftStep = craftCard(skill, craft, result.target)
        local rows = order[1]
        if rows then
            state.steps = self:stepCards(order, titleOf)
            state.steps[#state.steps + 1] = craftStep
            local first = rows[1]
            to(first.kind, titleOf(rows), first.map)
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
            elseif rows[2] then
                state.linesTitle = L.guidamiList
                local cost = 0
                for index, row in ipairs(rows) do
                    state.lines[index] = {
                        id = row.item,
                        name = itemLabel(platform, row.item),
                        have = row.have,
                        need = row.total,
                        detail = row.detail,
                    }
                    cost = cost and row.price and cost + row.price
                end
                if first.kind == "purchase" then
                    self:addBought(state.lines, groups.mail, rows)
                    state.facts = {
                        cost and { labels.cost, prices:money(cost) }
                            or { labels.auction, labels.auctionUnread },
                    }
                elseif first.kind == "gather" then
                    state.facts = {
                        { labels.auction, cost and prices:money(cost) or labels.auctionUnread },
                        unpack(self:finishedFacts(result)),
                    }
                end
            else
                state.goal = { have = first.have - (first.waiting or 0), need = first.total }
                state.facts = first.facts
                if first.waiting then
                    table.insert(state.facts, 1, { labels.inMailbox, tostring(first.waiting) })
                end
                if
                    (first.auction or first.kind == "gather")
                    and self:addBought(state.lines, groups.mail, rows)
                then
                    state.linesTitle = L.guidamiInMail
                end
                state.kind = first.vendor and L.guidamiKinds.vendor
                    or first.auction and L.guidamiKinds.auction
                    or state.kind
            end
            if first.mail then
                state.kind = L.guidamiKinds.mailbox
            end
            local after = first.kind == "convert" and rows[2] and { rows[2] } or order[2]
            state.next = after and { title = titleOf(after), item = not after[2] and after[1].item or nil }
                or { title = craft, item = recipe.item }
        else
            to("craft", craft)
            state.steps = { craftStep }
            state.item, state.recipe, state.openProfession = recipe.item, recipe.id, true
            state.linesTitle = L.guidamiMaterials
            for index, reagent in ipairs(result.reagents) do
                state.lines[index] = {
                    id = reagent.id,
                    name = itemLabel(platform, reagent.id),
                    have = reagent.have,
                    need = reagent.need * count,
                }
            end
            local coming = evidence.steps and evidence.steps[2]
            state.next = coming
                    and {
                        title = step.craft:format(addon.Widgets.display(Names.recipe(coming.recipe.name))),
                        item = coming.recipe.item,
                    }
                or nil
            state.facts = (result.fire or skill.id == 185) and { L.professionNeedsFire } or nil
        end
    else
        -- No recipe: gathering, a rank to learn, or a level to reach.
        local alone = skill
        if skill.gathering then
            -- What the crafting half itself waits for.
            alone = addon.copy(skill)
            alone.gathering = nil
        end
        local text = nextStepLine(self.core, profile, faction, level, alone, self.capital, self.capture)
        progress = addon.RewardRecipeMaterials.localProgress(
            addon.RewardRecipeMaterials.progress(profile, faction, level, skill.id),
            skill.id,
            self.capital
        )
        if not text or progress.state == "complete" then
            return nil
        end
        local rank = progress.state == "trainer" or progress.state == "book" or progress.state == "quest"
        local zone, names
        if
            not rank
            and faction == "Horde"
            and skill.rank < skill.maximum
            and (skill.id == 182 or skill.id == 186 or skill.id == 393 and not progress.npc)
        then
            zone, names = addon.GatheringAdvisor.zone(self.core, skill.id, skill.rank)
        end
        local area = zone and zoneOf(zone)
        local gathers = area
            or progress.state == "gather"
            or progress.state == "fishingPractice"
            or progress.fishingHint
        if rank then
            local trainer = progress.state == "trainer" and progress.target and progress.trainer
            to(
                "trainer",
                progress.target and L.guidamiRank:format(progress.target) or text,
                progress.map,
                progress.trainer,
                progress.source
            )
            state.kind, state.facts = L.guidamiKinds.rank, {}
            if trainer then
                state.facts[1] = { labels.trainer, Names.npc(trainer) }
            elseif progress.source then
                state.facts = self:rankSource(progress.source)
            end
            state.facts[#state.facts + 1] = state.place and { labels.zone, state.place }
            local private = self.core.private
            local cost = private
                and prices
                and progress.target
                and private:rankCost(skill.id, progress.target)
            if cost then
                state.facts[#state.facts + 1] = { labels.cost, prices:money(cost) }
            end
        elseif gathers then
            to("gather", area and step.gatherZone:format(area) or text, zone or progress.map)
            state.gather = { skill = skill.id == 185 and 356 or skill.id, map = zone or progress.map }
            names = area and names and names[1] and names or nil
            for index, resource in ipairs(names or {}) do
                names[index] = skill.id == 393 and Names.npc(resource, true)
                    or addon.Widgets.display(resource)
            end
            state.facts = names and { { labels.lookFor, table.concat(names, ", ") } }
                or addon.copy(
                    progress.fishingHint and L[progress.fishingHint]
                        or skill.id == 393 and not progress.npc and L.rewardSkinningStart
                        or {}
                )
        else
            to("next", text, progress.map, progress.trainer, progress.source)
            state.openProfession = skill.rank < skill.maximum
            state.facts = evidence == self.evidence and self:pageFacts() or nil
        end
    end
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

-- The step of the gathering half of a pair, when it comes before `state`, the
-- step of the crafting one: a rank to learn or to raise for a missing material,
-- or the only thing to do while the crafting half waits.
local function gathererState(self, selected, state, profile, faction, level)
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
    local own = stepState(self, gathering, profile, faction, level, { progress = {} })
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
    local state = stepState(self, selected, profile, faction, level, self.evidence)
    return selected.gathering and gathererState(self, selected, state, profile, faction, level) or state
end

-- Keeps the step of now for the page and for the window that follows it.
function View:presentGuidami(selected, profile, faction, level)
    -- Another stage picked from the strip is only looked at.
    local route = self.route
    local elsewhere = self.inspectedStage and not (route and route.index == route.current)
    self:presentSources(selected, not elsewhere and self.evidence and self.evidence.result)
    if elsewhere or not self.evidence then
        -- Another stage is on show: the followed step does not change.
        self:presentStep(nil, selected.cooking or selected)
        self:presentToggle()
        self:layout()
        return
    end
    -- The page stands on its own: a fault here must not take the button away.
    local ok, state = pcall(self.pathState, self, selected, profile, faction, level)
    if not ok then
        if addon.DebugLog then
            addon.DebugLog.capture(state, true)
        end
        local skill = selected.cooking or selected
        state = {
            path = true,
            fault = true,
            action = "next",
            kind = L.professionStepKinds.next,
            title = L.farmReadProfession:format(skillName(skill)),
            lines = {},
            left = 1,
            openProfession = true,
            icon = professionArt[skill.id],
            profession = skillName(skill),
            skill = skill.id,
            rank = skill.rank,
            maximum = skill.maximum,
        }
    end
    self:presentStep(state, selected.cooking or selected)
    self:presentOpener(self.readProfession, state)
    self.guidamiState, self.guidamiInputsPending = state, nil
    self.farmDiagnostic = state
            and {
                mode = self.farmingEnabled and "on" or "off",
                action = state.action,
                zone = state.action == "gather" and state.map or nil,
                vendor = state.vendor,
                left = state.left,
                text = state.title,
                icon = state.icon,
            }
        or nil
    local enabled = not self.core.settings or self.core.settings.guidamiEnabled ~= false
    self.guideToggle:SetShown(state ~= nil and enabled)
    self:presentToggle()
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end
