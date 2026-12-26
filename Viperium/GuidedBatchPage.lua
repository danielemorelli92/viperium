local _, addon = ...
-- The page of the guided Leatherworking batch, step by step, and what the
-- Guidami window shows of it.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, convertText, destinationName, farmingAction =
    ui.bagCount, ui.convertText, ui.destinationName, ui.farmingAction
local farmingArea, farmingMapButtons, gatherRequest, itemLabel =
    ui.farmingArea, ui.farmingMapButtons, ui.gatherRequest, ui.itemLabel
local leatherLearningSource, procuring, professionArt, recipeLearned =
    ui.leatherLearningSource, ui.procuring, ui.professionArt, ui.recipeLearned
local showTrainer, skillName, stepCard, styled = ui.showTrainer, ui.skillName, ui.stepCard, ui.styled
local trainerSource, wrapped = ui.trainerSource, ui.wrapped

-- A panel background inside the guide: fill, edge and a header strip with
-- a title and a meta text. It sits at the guide's frame level, so the
-- widgets placed over it draw above.
local function farmBox(parent, title)
    local box = CreateFrame("Frame", nil, parent)
    local level = parent.GetFrameLevel and parent:GetFrameLevel()
    if type(level) == "number" then
        box:SetFrameLevel(level)
    end
    Theme.rectangle(box, Theme.colors.surface):SetAllPoints()
    Theme.outline(box, Theme.colors.panelEdge)
    local strip = CreateFrame("Frame", nil, box)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    strip:SetHeight(34)
    Theme.rectangle(strip, Theme.colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(strip, "BOTTOM", Theme.colors.frame, 1, "ARTWORK")
    box.title = Theme.text(strip, "panel", Theme.colors.goldTitle)
    box.title:SetPoint("LEFT", 12, 0)
    box.title:SetText(title)
    box.meta = Theme.text(strip, "body", Theme.colors.text)
    box.meta:SetPoint("RIGHT", -12, 0)
    box.meta:SetJustifyH("RIGHT")
    box:Hide()
    return box
end

local function stepLine(card, index)
    local line = card.lines[index]
    if line then
        return line
    end
    line = CreateFrame("Frame", nil, card)
    line:SetHeight(24)
    line:EnableMouse(true)
    addon.Widgets.itemIcon(line, 22, 0)
    line.dot = Theme.rectangle(line, Theme.colors.gold, "ARTWORK")
    line.dot:SetSize(6, 6)
    line.dot:SetPoint("LEFT", 8, 0)
    line.count = Theme.text(line, "body", Theme.colors.text)
    line.count:SetPoint("RIGHT")
    line.count:SetJustifyH("RIGHT")
    line.name = Theme.text(line, "body", Theme.colors.text)
    line.name:SetPoint("LEFT", 30, 0)
    line.name:SetPoint("RIGHT", line.count, "LEFT", -8, 0)
    line.name:SetWordWrap(false)
    card.lines[index] = line
    return line
end

local function stepCardFrame(parent)
    local card = CreateFrame("Frame", nil, parent)
    card.edges = Theme.outline(card, Theme.colors.dividerStrong)
    card.number = Theme.text(card, "panel", Theme.colors.muted)
    card.number:SetPoint("TOPLEFT", 12, -9)
    card.tag = Theme.text(card, "label", Theme.colors.gold)
    card.tag:SetPoint("LEFT", card.number, "RIGHT", 8, 0)
    card.title = Theme.text(card, "body", Theme.colors.secondary)
    card.title:SetPoint("LEFT", card.tag, "RIGHT", 8, 0)
    card.title:SetWordWrap(false)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetPoint("TOPRIGHT", -12, -11)
    card.place:SetJustifyH("RIGHT")
    card.title:SetPoint("RIGHT", card.place, "LEFT", -8, 0)
    card.lines = {}
    return card
end

local stepTagColors = {
    gather = "success",
    purchase = "info",
    craft = "gold",
    withdraw = "goldTitle",
    verify_reserve = "goldTitle",
    convert = "goldTitle",
}

-- The material lines of a step: icon, name and source, bags/total.
local function fillStepLines(view, card, entries)
    local platform = view.core.platform
    for index, entry in ipairs(entries) do
        local line = stepLine(card, index)
        local material = entry.material
        if material then
            addon.Widgets.setItem(line, material.id)
            line.dot:Hide()
            local name = itemLabel(platform, material.id)
            local text = name
            if entry.source then
                text = ("%s · %s"):format(text, entry.source)
            end
            Theme.setText(line.name, text)
            Theme.setText(
                line.count,
                ("%d/%d"):format(math.min(material.inBags or 0, material.total), material.total)
            )
        else
            addon.Widgets.setItem(line, nil)
            line.dot:Show()
            Theme.setText(line.name, entry.name)
            Theme.setText(line.count, entry.count or "")
        end
        line:Show()
    end
    for index = #entries + 1, #card.lines do
        card.lines[index]:Hide()
    end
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

-- The path below the current step: the remaining groups of the batch, in
-- order, then the craft. The current step card gets its kind, place and
-- material lines.
function View:presentFarmSteps(farm, current, activeKind, observed, skill, recipeName, switchable)
    local platform = self.core.platform
    local groups = {}
    for _, material in ipairs(current and current.materials or {}) do
        for _, stage in ipairs({ "reserves", "convert", "missing" }) do
            local kind, action = materialStep(self, material, switchable or {}, stage)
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
    local craftable = current and addon.isInteger(current.craftCount, 1, 65535) and recipeName
    if craftable then
        local target = addon.isInteger(current.target, 1, 300) and current.target or skill.maximum
        groups.craft = { { name = skillName(skill), count = ("%d/%d"):format(skill.rank, target) } }
    end
    -- One material is named with its quantity, several share a title.
    local function title(kind)
        local titles, entries = L.professionStepTitles, groups[kind]
        local single = #entries == 1 and titles[kind .. "One"]
        local action = single and entries[1].action
        if action and addon.isInteger(action.quantity, 1, 10000000) then
            local id = entries[1].material.id
            local name = itemLabel(platform, id)
            return single:format(action.quantity, name)
        end
        local mail = kind == "withdraw"
        for _, entry in ipairs(entries) do
            mail = mail and entry.action ~= nil and entry.action.source == "mailbox"
        end
        return mail and titles.mailbox or titles[kind] or L.professionStepKinds[kind]
    end
    local function place(kind, entries)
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
    local action = farm.action
    local kinds = L.professionStepKinds
    Theme.setText(action.number, "1")
    Theme.setText(action.heading, activeKind and kinds[activeKind] or kinds.next)
    action.heading:SetTextColor(unpack(Theme.colors[stepTagColors[activeKind] or "success"] or {}))
    Theme.setText(action.place, place(activeKind, groups[activeKind]) or "")
    -- The zone of a gathering step opens on the map while Guidami is off.
    local first = groups[activeKind] and groups[activeKind][1]
    local gatherMap = activeKind == "gather" and first and first.action and first.action.map
    farm.placeMap = gatherMap or nil
    farm.placeGather = gatherMap and first.material and gatherRequest(first.material.id, gatherMap) or nil
    fillStepLines(self, action, activeKind ~= "craft" and groups[activeKind] or {})
    -- Guidami window: every material of this kind of step, and the step after.
    self.guidamiEntries, self.guidamiNext = activeKind ~= "craft" and groups[activeKind] or {}, nil
    local count, number = 0, 1
    local after = activeKind == nil or groups[activeKind] == nil and activeKind ~= "craft"
    for _, kind in ipairs(procuring(current) and procureOrder or stepOrder) do
        if kind == activeKind then
            after = true
        elseif after and groups[kind] and not (kind == "verify_reserve" and groups.withdraw) then
            count, number = count + 1, number + 1
            local card = farm.steps[count] or stepCardFrame(farm.frame)
            farm.steps[count] = card
            Theme.setText(card.number, tostring(number))
            Theme.setText(card.tag, kinds[kind])
            card.tag:SetTextColor(unpack(Theme.colors[stepTagColors[kind]] or {}))
            local titles = L.professionStepTitles
            Theme.setText(
                card.title,
                kind == "craft" and titles.craft:format(current.craftCount, recipeName) or title(kind)
            )
            Theme.setText(card.place, place(kind, groups[kind]) or "")
            fillStepLines(self, card, groups[kind])
            card:Show()
            if not self.guidamiNext then
                local firstEntry = groups[kind][1]
                self.guidamiNext = {
                    kind = kind,
                    tag = kinds[kind],
                    title = card.title:GetText(),
                    place = card.place:GetText(),
                    item = firstEntry and firstEntry.material and firstEntry.material.id,
                }
            end
        end
    end
    for index = count + 1, #farm.steps do
        farm.steps[index]:Hide()
    end
    Theme.setText(
        farm.pathBox.meta,
        current and addon.isInteger(current.target, 1, 300) and L.professionPathTarget:format(current.target)
            or ""
    )
    Theme.setText(
        farm.materialsBox.meta,
        current
                and addon.isInteger(current.craftCount, 1, 65535)
                and L.professionMaterialsFor:format(current.craftCount)
            or ""
    )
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

-- "Borse 100 · Banca 50 · Mancano 130 su 280", for the step card of the page.
function View.stockText(need)
    local labels = L.guidamiFacts
    local counts, reserves = { labels.bags:format(need.inBags or 0) }, need.reserves or {}
    for _, source in ipairs({ "bank", "mailbox" }) do
        if reserves[source] and reserves[source] > 0 then
            counts[#counts + 1] = labels[source]:format(reserves[source])
        end
    end
    counts[#counts + 1] = labels.missing:format(need.quantity, need.total)
    return table.concat(counts, " · ")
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

-- The current action of the guided batch in the shape of the Guidami window:
-- a short title, what is in the bags of the item it is about (`goal`), the
-- materials it takes or the things to get (`lines`) and its facts.
function View:actionState(guide, vendor)
    local choice, material, stop, bags = guide.choice, guide.material, guide.stop, guide.bags
    local platform, labels = self.core.platform, L.guidamiFacts
    local titles, kinds = L.professionStepTitles, L.guidamiKinds
    local kind = choice.kind
    if kind == "skinning_skillup" or kind == "skinning_trainer" then
        local raise = kind == "skinning_skillup"
        local zone = destinationName(platform, choice.map)
        return {
            title = (raise and L.guidamiSkinning or L.guidamiSkinningRank):format(choice.target),
            facts = {
                { raise and labels.drop or labels.trainer, Names.npc(choice.npc, raise) },
                zone and { labels.zone, zone } or nil,
            },
        }
    end
    local name = itemLabel(platform, material.id)
    local state = {
        facts = {},
        kind = kind == "convert" and kinds.convert
            or kind == "purchase" and (choice.source == "vendor" and kinds.vendor or kinds.auction)
            or (kind == "withdraw" or kind == "verify_reserve") and choice.source == "mailbox" and kinds.mailbox
            or nil,
    }
    local rows = stop and stop.rows
    if not rows and kind == "withdraw" then
        -- The same visit takes everything the bank (or the mail) holds.
        rows = {}
        for _, entry in ipairs(self.guidamiEntries or {}) do
            if entry.action.kind == kind and entry.action.source == choice.source then
                rows[#rows + 1] = {
                    id = entry.material.id,
                    quantity = entry.action.quantity,
                    inBags = entry.material.inBags,
                    total = entry.material.total,
                }
            end
        end
    end
    -- Bought already: ticked while the rest is still to get.
    local waiting = {}
    if kind == "gather" or kind == "purchase" and choice.source == "auction" then
        for _, row in ipairs(guide.materials or {}) do
            for _, action in ipairs(row.actions) do
                if action.kind == "withdraw" and action.source == "mailbox" then
                    waiting[#waiting + 1] =
                        { item = row.id, total = row.total, short = (row.uncovered or 0) > 0 }
                end
            end
        end
    end
    if rows and #rows > 1 then
        state.title = kind == "purchase" and L.guidamiBuyList
            or choice.source ~= "mailbox" and L.farmWithdrawBankList
            or titles.mailbox
        state.lines, state.linesTitle = {}, L.guidamiList
        for index, row in ipairs(rows) do
            state.lines[index] = { id = row.id, name = itemLabel(platform, row.id), need = row.quantity }
        end
    else
        rows = { { id = material.id, quantity = choice.quantity } }
        if material.total then
            state.goal = { have = math.min(material.inBags or 0, material.total), need = material.total }
        end
        state.lines = {}
        if self:addBought(state.lines, waiting, { { item = material.id } }) then
            state.linesTitle = L.guidamiInMail
        end
    end
    if kind == "convert" then
        state.title = titles.convertOne:format(choice.quantity, name)
        state.lines, state.linesTitle = {}, L.guidamiMaterials
        for index, input in ipairs(choice.inputs) do
            state.lines[index] = {
                id = input.id,
                name = itemLabel(platform, input.id),
                have = addon.FarmLeatherworkingSlice.inBags(bags, input.id),
                need = input.quantity,
            }
        end
    elseif kind == "verify_reserve" then
        state.title = L.guidamiCheck[choice.source == "bank" and "bank" or "mailbox"]:format(name)
    elseif not state.title then
        local need = self.farmNeed
        local text = kind == "gather" and (need and need.auction and L.guidamiProcure or L.guidamiGather)
            or need and need.gather and L.guidamiProcure
            or titles[kind .. "One"]
        state.title = text:format(choice.quantity, name)
    end
    if vendor then
        state.facts = self:vendorFacts(vendor, rows)
    elseif self.farmNeed then
        state.facts = self:materialFacts(self.farmNeed)
    end
    -- What else this kind of step asks for comes before the next kind.
    local shown = {}
    for _, row in ipairs(rows) do
        shown[row.id] = true
    end
    for _, entry in ipairs(self.guidamiEntries or {}) do
        local text = titles[entry.action.kind .. "One"] or entry.action.kind == "gather" and L.guidamiGather
        if not shown[entry.material.id] and text and entry.action.quantity then
            state.next = {
                title = text:format(entry.action.quantity, itemLabel(platform, entry.material.id)),
                item = entry.material.id,
            }
            break
        end
    end
    return state
end

-- What the Guidami window shows for the current step: the profession and
-- its rank, the step (kind, title, place, goal, materials, facts), the
-- step after and the destinations its actions open. The icon and the title
-- are read from the page's step card when the window draws.
function View:guidamiStateFor(farm, skill, current, diagnostic, route)
    local kind = farm.action.heading:GetText()
    local map
    local vendor = diagnostic.vendor
    if vendor and addon.isInteger(vendor.map, 1, 100000) then
        local x, y = vendor.x, vendor.y
        map = {
            map = vendor.map,
            x = type(x) == "number" and x * 100 or nil,
            y = type(y) == "number" and y * 100 or nil,
            label = Names.npc(vendor.name),
        }
    elseif farm.trainerSource then
        local source = farm.trainerSource
        map = {
            map = source.map,
            x = source.x,
            y = source.y,
            label = Names.npc(source.npc),
            quest = source.quest,
        }
    elseif diagnostic.zone and addon.isInteger(diagnostic.zone.map, 1, 100000) then
        map = { map = diagnostic.zone.map, label = Names.npc(diagnostic.zone.npcName, true) }
    elseif farm.placeMap then
        map = { map = farm.placeMap }
    end
    local gather = map and map.map == farm.placeMap and not map.x and farm.placeGather or nil
    local craft = diagnostic.action == "craft"
    local labels, prices, guide = L.guidamiFacts, self.core.prices, self.farmGuide
    local shown = {}
    if guide then
        shown = self:actionState(guide, vendor)
    elseif craft then
        shown = { kind = L.guidamiKinds.craft, lines = {}, linesTitle = L.guidamiMaterials }
        for _, material in ipairs(current.materials or {}) do
            -- What makes another material is used up by now.
            if not material.makes then
                shown.lines[#shown.lines + 1] = {
                    id = material.id,
                    name = itemLabel(self.core.platform, material.id),
                    have = material.inBags,
                    need = material.total,
                }
            end
        end
    elseif self.farmLearning then
        if self:patternInMail(route.recipe) then
            local pattern = itemLabel(self.core.platform, route.recipe.pattern)
            shown = {
                kind = L.guidamiKinds.mailbox,
                title = L.professionStepTitles.withdrawOne:format(1, pattern),
            }
        else
            shown = { kind = L.guidamiKinds.learn, facts = self:recipeFacts(route) }
        end
    elseif self.farmUnmet then
        shown = { facts = { { labels.unmet, self.farmUnmet } } }
    end
    local facts = shown.facts or {}
    local rank = self.farmRank
    if rank then
        local zone = destinationName(self.core.platform, rank.source.map)
        shown.kind, shown.title = L.guidamiKinds.rank, L.guidamiRank:format(rank.target)
        facts[#facts + 1] = { labels.trainer, Names.npc(rank.source.npc) }
        if zone then
            facts[#facts + 1] = { labels.zone, addon.Widgets.display(zone) }
        end
        facts[#facts + 1] = { labels.level, tostring(rank.requiredLevel) }
        local cost = self.core.private and prices and self.core.private:rankCost(skill.id, rank.target)
        if cost then
            facts[#facts + 1] = { labels.cost, prices:money(cost) }
        end
    end
    local after = shown.next or self.guidamiNext
    if after and after.kind == "craft" and route then
        after.item = route.preview and route.preview.item or route.recipe.item
    end
    local offer = not rank and self:rankOffer(skill, self.farmLearnTrainer)
    if offer then
        facts[#facts + 1] = { labels.offer, offer }
    end
    return {
        title = shown.title,
        profession = addon.Widgets.display(skill.name) or skillName(skill),
        rank = skill.rank,
        maximum = skill.maximum,
        target = current and addon.isInteger(current.target, 1, 300) and current.target or nil,
        kind = shown.kind or kind,
        action = guide and guide.choice.kind or diagnostic.action,
        -- The kind of step already says "bank" or "mail".
        place = not (guide and guide.choice.source and guide.choice.kind ~= "purchase")
                and farm.action.place:GetText()
            or nil,
        goal = shown.goal,
        lines = shown.lines or {},
        linesTitle = shown.linesTitle,
        next = after,
        facts = facts,
        map = map,
        gather = gather,
        skill = skill.id,
        recipe = current and current.recipe or route and route.recipe and route.recipe.id or nil,
        openProfession = craft or self.farmOpenProfession == true,
    }
end

-- While the batch is not planned (no read, recipe to learn), the right
-- column previews the catalogue materials of the current band: totals with
-- the bag count when the band has a craft count, per craft otherwise.
function View.farmMaterialsPreview(_, coverage, route, record)
    local band = coverage and coverage.bands and coverage.bands[1]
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

-- The step while the current batch waits on the profession window: read
-- it (no read for this rank yet), learn the recipe (the read lacks it),
-- meet its requirements, or check it in the window. Names the profession
-- as the client does. Returns the text and the detail line.
function View:recipeReadStep(skill, route, current, recipeName)
    local platform = self.core.platform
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
        if recipeLearned(platform, self.recipes, 165, route.recipe.id) == true then
            -- Learned, but not among the crafts that still give points.
            return L.farmCheckRecipe:format(recipeName, profession), nil
        end
        self.farmOpenProfession, self.farmLearning = nil, true
        local source = route.recipe.source
        if source == "trainer" or source == "known" then
            local npc = route.preview and route.preview.npc
            local trainer =
                addon.ProfessionAdvice.recipeTrainer(skill.id, route.minimum or skill.rank, npc, self.capital)
            if trainer then
                local zone = destinationName(platform, trainer.map)
                self.farmLearnTrainer = trainer
                return L.farmLearnRecipe:format(recipeName),
                    L.farmLearnTrainer:format(
                        zone and ("%s · %s"):format(Names.npc(trainer.npc), zone) or Names.npc(trainer.npc)
                    )
            end
        end
        -- A merchant with a known zone gets the map button too.
        local place = route.preview and route.preview.place
        self.farmLearnTrainer = place and place.map and place or nil
        return L.farmLearnRecipe:format(recipeName), leatherLearningSource(platform, route)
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
        return L.farmRecipeGated:format(recipeName), self.farmUnmet
    end
    return L.farmCheckRecipe:format(recipeName, profession), nil
end

function View:presentFarming(skill, faction, level, record, withdrawal)
    local farm = self.farmingPanel
    if not farm then
        local frame = CreateFrame("Frame", nil, self.guide)
        frame:SetAllPoints(self.guide)
        -- Panel backgrounds first, below the path and material widgets.
        local pathBox = farmBox(frame, L.professionPathTitle)
        local materialsBox = farmBox(frame, L.farmMaterials)
        local action = stepCard(Theme.plate(frame))
        addon.Widgets.itemIcon(action, 26, 12)
        action.itemIcon:ClearAllPoints()
        action.itemIcon:SetPoint("TOPLEFT", 12, -30)
        action.number = Theme.text(action, "panel", Theme.colors.goldTitle)
        action.number:SetPoint("TOPLEFT", 12, -9)
        local title = Theme.text(action, "label", Theme.colors.success)
        title:SetPoint("LEFT", action.number, "RIGHT", 8, 0)
        Theme.setText(title, L.professionStepKinds.next)
        action.heading = title
        action.place = Theme.text(action, "meta", Theme.colors.muted)
        action.place:SetPoint("TOPRIGHT", -12, -11)
        action.place:SetJustifyH("RIGHT")
        action.lines = {}
        action.label = wrapped(action, "GameFontHighlight", Theme.colors.text, 46)
        Theme.font(action.label, "body")
        action.label:SetPoint("TOPLEFT", 46, -32)
        action.label:SetPoint("TOPRIGHT", -12, -32)
        action.detail = wrapped(action, "GameFontHighlightSmall", Theme.colors.muted, 46)
        local progressTrack = Theme.plate(frame)
        local progressFill = Theme.rectangle(progressTrack, Theme.colors.gold, "ARTWORK")
        progressFill:SetPoint("TOPLEFT", 1, -1)
        progressFill:SetPoint("BOTTOMLEFT", 1, 1)
        farm = {
            progressTrack = progressTrack,
            progressFill = progressFill,
            frame = frame,
            pathBox = pathBox,
            materialsBox = materialsBox,
            steps = {},
            action = action,
            routeRows = {},
            complete = wrapped(pathBox, "GameFontHighlight", Theme.colors.gold, 4),
            batchSummary = wrapped(action, "GameFontHighlightSmall", Theme.colors.muted, 70),
            lastReading = wrapped(pathBox, "GameFontHighlightSmall", Theme.colors.muted, 4),
            priceNote = wrapped(materialsBox, "GameFontHighlightSmall", Theme.colors.muted, 4),
        }
        farm.routeToggle = Theme.button(frame, L.farmRouteExpand, 234, 28, function()
            farm.routeExpanded = not farm.routeExpanded
            self:refresh(true)
        end)
        farm.toggle = self.guideToggle
        styled(farm.routeToggle, "secondary", true)
        farm.placeMapButton = styled(
            Theme.button(frame, L.experienceZoneMap, 180, 30, function()
                if not farm.frame:IsShown() then
                    return
                elseif farm.placeGather and self.openGathering and self.openGathering(farm.placeGather) then
                    return
                elseif farm.placeMap and addon.Navigation then
                    addon.Navigation.openMap(self.core.platform, farm.placeMap)
                end
            end),
            "primary",
            true
        )
        farm.placeMapButton:Hide()
        -- Materials of the current batch, each with its own Raccogli/Asta
        -- source when both are possible, and one button that buys them all.
        farm.materialsTitle = Theme.section(frame, L.farmMaterials)
        farm.materialRows = {}
        farm.buyAll = styled(
            Theme.button(frame, L.farmBuyAll, 234, 30, function()
                for _, id in ipairs(farm.switchable or {}) do
                    self.farmSource[id] = "auction"
                end
                self:refresh(true)
            end),
            "primary",
            true
        )
        -- The Skinning or Leatherworking rank NPC of the current action.
        farm.trainerMap = styled(
            Theme.button(frame, L.experienceZoneMap, 210, 28, function()
                if farm.frame:IsShown() then
                    showTrainer(self.core, farm.trainerSource)
                end
            end),
            "secondary",
            true
        )
        farm.trainerMap:Hide()
        if addon.FarmZoneMap then
            farm.mapButtons = {}
            for index = 1, 2 do
                local slot = index
                local button = Theme.button(frame, "", 234, 28, function()
                    local zone = farm.zoneCandidates and farm.zoneCandidates[slot]
                    if
                        not zone
                        or not self.farmingEnabled
                        or not farm.frame:IsShown()
                        or not farm.mapButtons[slot]:IsShown()
                    then
                        return
                    end
                    local platform = self.core.platform
                    if not farm.zone then
                        farm.zone = addon.FarmZoneMap.new(frame, platform, function()
                            if self.farmDiagnostic then
                                self.farmDiagnostic.map = farm.zone.artStatus
                            end
                            self:layout()
                        end)
                    end
                    if farm.zone.frame:IsShown() and farm.zone.zone == zone then
                        farm.zone:close()
                    else
                        farm.zone:open(zone, farmingArea(platform, zone))
                        farm.zone:setRemaining(farm.zoneRemaining)
                    end
                    if self.farmDiagnostic then
                        self.farmDiagnostic.map = farm.zone.frame:IsShown() and farm.zone.artStatus
                            or "zone-only"
                    end
                    farmingMapButtons(farm, platform)
                    self:layout()
                end)
                styled(button, "secondary", true)
                button:Hide()
                farm.mapButtons[slot] = button
            end
        end
        -- Board buttons: centered captions.
        local controls = { farm.routeToggle, farm.placeMapButton, farm.buyAll, farm.trainerMap }
        for _, button in ipairs(farm.mapButtons or {}) do
            controls[#controls + 1] = button
        end
        for _, control in ipairs(controls) do
            if type(control.label) == "table" then
                control.label:SetJustifyH("CENTER")
            end
        end
        self.farmingPanel = farm
    end
    farm.frame:Show()
    self.farmSource = self.farmSource or {}
    farm.progress = skill.rank / skill.maximum
    farm.progressFill:SetShown(skill.rank > 0)
    self.legacyGuide:Hide()
    self.guide:Show()
    local guidamiAvailable = not self.core.settings or self.core.settings.guidamiEnabled ~= false
    farm.toggle:SetShown(guidamiAvailable)
    self:presentToggle()
    local vendors = {}
    local observed = {
        capture = self.capture,
        record = record,
        skinning = skill.farmingSkinning,
        withdrawal = withdrawal,
        project = farm.routeExpanded == true,
        supply = self.farmingEnabled,
        localMap = self.core.farmLocalMap,
        level = level,
        vendor = function(item)
            if vendors[item] == nil then
                vendors[item] = addon.RewardRecipeMaterials.guidamiMerchantSource(self.core.platform, item)
                    or false
            end
            return vendors[item] or nil
        end,
    }
    local route, costs = Choice.leatherworking(self.core.prices, skill, faction, self.capture, function(id)
        return bagCount(self.core.platform, id)
    end)
    observed.route = route
    observed.conversion = Choice.conversion(self.core.prices, skill.id, function(item)
        return self:materialPlace(item)
    end)
    local coverage = addon.FarmLeatherworkingSlice.coverage(skill, faction, level, observed)
    self:presentFarmingRoute(farm, coverage, skill, faction)
    local platform, current, nextAction = self.core.platform, coverage.current, coverage.nextAction
    local diagnostic = { mode = self.farmingEnabled and "on" or "off" }
    local metrics = self.farmMetrics or { steps = 0, replans = 0, hits = 0 }
    self.farmMetrics = metrics
    if current and self.farmingEnabled then
        metrics.replans = metrics.replans + 1
    end
    if nextAction and nextAction.kind == "complete" then
        diagnostic.action, diagnostic.reason = "none", "complete"
    end
    local private = self.core.private
    local capture = self.capture
    local matchingCapture = capture and capture.rank == skill.rank and capture.maximum == skill.maximum
    if
        matchingCapture
        and self.savedPlanCapture ~= capture
        and private
        and private.rememberLeatherworkingPlan
        and private:rememberLeatherworkingPlan(skill, current)
    then
        self.savedPlanCapture = capture
    end
    local saved = not matchingCapture
        and private
        and private.lastLeatherworkingPlan
        and private:lastLeatherworkingPlan(skill, route.recipe.id)
    local history = {}
    if saved then
        local dateText = platform:read(platform.api.date, "%Y-%m-%d %H:%M", saved.at)
        history[1] = L.farmLastReading .. (dateText and (" · " .. dateText) or "")
        local count = L.rewardCraftBatchCount:format(saved.target, saved.count)
        history[2] = addon.Widgets.display(Names.recipe(route.recipe.name)) .. " · " .. count
        for _, reagent in ipairs(saved.reagents) do
            local name = itemLabel(platform, reagent.id)
            history[#history + 1] = ("%d × %s"):format(reagent.total, name)
        end
    end
    Theme.setText(farm.lastReading, table.concat(history, "\n"))
    farm.lastReading:SetShown(not not saved)
    local trainer
    farm.trainerSource = nil
    self.farmOpenProfession, self.farmLearnTrainer, self.farmLearning = nil, nil, nil
    self.farmNeed, self.farmGuide, self.farmRank, self.farmUnmet = nil, nil, nil, nil
    self.faction = faction
    if nextAction and nextAction.kind == "trainer" and nextAction.source then
        local source =
            addon.ProfessionAdvice.localTrainer(skill.id, nextAction.source, nextAction.target, self.capital)
        nextAction.source = source
        local zone = destinationName(platform, source.map)
        local destination = zone and ("%s · %s"):format(Names.npc(source.npc), zone) or Names.npc(source.npc)
        trainer = L.farmTrainer:format(destination, nextAction.requiredLevel)
        self.farmRank = nextAction
    end
    local complete = nextAction and nextAction.kind == "complete"
    farm.complete:SetShown(complete)
    Theme.setText(farm.complete, L.farmRouteComplete)
    farm.action:SetShown(not complete)
    local summary = {}
    for _, row in ipairs(current and current.materials or {}) do
        if not row.makes then
            summary[#summary + 1] = ("%d × %s"):format(row.total, itemLabel(platform, row.id))
        end
    end
    farm.batchSummary:SetShown(#summary > 0)
    local preview, previewMeta = self:farmMaterialsPreview(coverage, route, record)
    local switchable = self:presentFarmMaterials(farm, current, preview, costs)
    Theme.setText(farm.batchSummary, table.concat(summary, " · "))
    if not complete then
        local recipeName = addon.Widgets.display(Names.recipe(route.recipe.name))
        local text, detail, choice, material, actionTexture
        local item = route.preview and route.preview.item or (route.recipe.id == 2881 and 2318)
        if not item and current and current.recipe then
            for _, recipe in ipairs(self.capture and self.capture.recipes or {}) do
                if recipe.id == current.recipe and addon.Profile.id(recipe.item) then
                    item = recipe.item
                    break
                end
            end
        end
        choice, material = View.currentAction(current, function(id)
            return switchable[id] and self.farmSource[id]
        end)
        local stop = addon.FarmLeatherworkingSlice.supplyStop(
            current,
            coverage.supplyProjection,
            observed,
            choice,
            material,
            farm.supplyStop
        )
        if not stop and farm.supplyStop and choice then
            stop = addon.FarmLeatherworkingSlice.supplyStop(
                current,
                coverage.supplyProjection,
                observed,
                choice,
                material
            )
        end
        farm.supplyStop = stop
        self:presentFarmingMap(skill, route.recipe.id, level, self.farmingEnabled and current or nil, stop)
        if stop then
            local row = stop.rows[1]
            choice = {
                kind = stop.kind,
                source = stop.source,
                zone = stop.zone,
                quantity = row.quantity,
                map = stop.zone and stop.zone.map,
            }
            material = row
        end
        local bags = record and record.farmInventory and record.farmInventory.bags
        self.farmGuide = choice
                and {
                    choice = choice,
                    material = material,
                    materials = current.materials,
                    stop = stop,
                    bags = bags,
                }
            or nil
        if choice and (choice.kind == "skinning_skillup" or choice.kind == "skinning_trainer") then
            local spot
            if choice.kind == "skinning_trainer" then
                spot = addon.ProfessionAdvice.localTrainer(
                    393,
                    { map = choice.map, npc = choice.npc },
                    choice.target,
                    self.capital
                )
                choice.map, choice.npc = spot.map, spot.npc
            end
            text = farmingAction(choice, platform)
            item, actionTexture = nil, professionArt[393]
            farm.trainerSource = trainerSource(spot, choice.map, choice.npc)
            diagnostic.action = choice.kind
            diagnostic.reason = choice.kind == "skinning_trainer" and "skinning_cap" or "skinning_rank"
        elseif choice then
            local reagent = material.id
            local name = itemLabel(platform, reagent)
            text = farmingAction(choice, platform, name)
            local quantity = stop and L.farmStopTotal:format(material.total)
                or current.lotOnly and L.farmLotOnly:format(material.total)
                or L.farmStageTotal:format(current.target, material.total)
            detail = quantity .. " · " .. L.farmBatchInBags:format(material.inBags)
            if choice.kind == "gather" or choice.kind == "purchase" and choice.source == "auction" then
                local need = {
                    id = reagent,
                    name = name,
                    quantity = choice.quantity,
                    total = material.total,
                    inBags = material.inBags,
                }
                for _, row in ipairs(current.materials) do
                    for _, action in ipairs(row.id == reagent and row.actions or {}) do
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
                if need.gather and need.auction and self.farmSource[reagent] then
                    need[self.farmSource[reagent] == "auction" and "gather" or "auction"] = nil
                end
                self.farmNeed = need
                local reserved = need.reserves or {}
                if (reserved.bank or 0) + (reserved.mailbox or 0) > 0 then
                    detail = View.stockText(need)
                end
            end
            if not stop and choice.kind == "withdraw" and choice.source == "bank" then
                local withdrawals = {}
                for _, row in ipairs(current.materials) do
                    for _, action in ipairs(row.actions) do
                        if action.kind == "withdraw" and action.source == "bank" then
                            local itemName = itemLabel(platform, row.id)
                            withdrawals[#withdrawals + 1] = ("%d × %s"):format(action.quantity, itemName)
                        end
                    end
                end
                if #withdrawals > 1 then
                    text = L.farmWithdrawBankList
                    detail = table.concat(withdrawals, " · ")
                end
            end
            if choice.kind == "purchase" and choice.source == "vendor" then
                local vendor = stop and stop.vendor or observed.vendor(reagent)
                if vendor and vendor.city then
                    text = L.farmNamedVendorAction:format(
                        choice.quantity,
                        name,
                        addon.Widgets.display(Names.npc(vendor.name)),
                        addon.Widgets.display(vendor.city)
                    )
                    local known = self.core.prices
                    local cost = vendor.price or known and known:vendor(reagent)
                    if cost then
                        local price = vendor.observedInGame and L.rewardGuardianMerchantObserved
                            or L.rewardGuardianMerchantListed
                        detail = detail .. "\n" .. price:format(cost)
                    end
                    diagnostic.vendor = vendor
                end
            end
            if stop and #stop.rows > 1 then
                local supplies = {}
                for _, row in ipairs(stop.rows) do
                    local itemName = itemLabel(platform, row.id)
                    supplies[#supplies + 1] = ("%d × %s"):format(row.quantity, itemName)
                end
                text = stop.vendor and L.farmBuyStop:format(Names.npc(stop.vendor.name), stop.vendor.city)
                    or L.farmWithdrawBankList
                detail = table.concat(supplies, " · ")
            end
            if choice.kind == "gather" or choice.kind == "purchase" then
                local inventory = record and record.farmInventory
                if not inventory or not inventory.bank or not inventory.mailbox then
                    detail = detail .. " · " .. L.farmUnreadReserves
                end
            end
            item = reagent
            diagnostic.action, diagnostic.reason = choice.kind, current.status
            if choice.kind == "verify_reserve" then
                diagnostic.reason = choice.source .. "_unverified"
            elseif choice.kind == "withdraw" then
                diagnostic.reason = (choice.saved and "saved_" or "observed_") .. choice.source
            end
            if choice.kind == "gather" then
                diagnostic.zone = choice.zone
            end
            diagnostic.item, diagnostic.left = reagent, choice.quantity
        elseif nextAction then
            text, item = trainer or L.farmUnknownRank, nil
            farm.trainerSource = trainer and trainerSource(nextAction.source) or nil
            diagnostic.action = trainer and "trainer" or "none"
            diagnostic.reason = nextAction.eligible and "rank_cap"
                or (
                    nextAction.kind == "gap" and "rank_unverified"
                    or nextAction.levelKnown and "level_required"
                    or "level_unverified"
                )
        elseif current.status == "covered" then
            diagnostic.action, diagnostic.reason = "craft", current.evidence
            diagnostic.item, diagnostic.left = item or nil, 0
            text = L.farmCraftAction:format(current.craftCount, recipeName)
            if not current.lotOnly then
                detail = L.farmCraftTarget:format(current.target)
            end
        elseif current.status == "await_inventory" then
            text = L.farmAwaitStock
            diagnostic.action, diagnostic.reason = "none", "await_inventory"
        else
            text, detail = self:recipeReadStep(skill, route, current, recipeName)
            farm.trainerSource = self.farmLearnTrainer
            diagnostic.action, diagnostic.reason = "observe", current.status
        end
        local activeKind = choice and (choice.kind == "purchase" and "purchase" or choice.kind)
            or (nextAction and "trainer")
            or (current and current.status == "covered" and "craft")
            or nil
        self:presentFarmSteps(farm, current, activeKind, observed, skill, recipeName, switchable)
        if previewMeta and not (current and current.materials and current.materials[1]) then
            Theme.setText(farm.materialsBox.meta, previewMeta)
        end
        farm.action.iconItem = item
        addon.Widgets.setItem(farm.action, item)
        if item then
            self:requestLeatherItemIcon(farm.action, item)
        else
            local api = platform.api
            local texture = actionTexture
                or not nextAction
                    and platform:read(
                        api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture,
                        route.recipe.id
                    )
            farm.action.itemIcon:SetTexture(texture or professionArt[165])
            farm.action.itemIcon:Show()
        end
        Theme.setText(farm.action.label, text)
        Theme.setText(farm.action.detail, detail or "")
    end
    if complete then
        farm.supplyStop = nil
        self:closeFarmingMap()
        for _, card in ipairs(farm.steps) do
            card:Hide()
        end
    end
    if farm.zoneCandidates then
        diagnostic.map = farm.zone and farm.zone.frame:IsShown() and farm.zone.artStatus or "zone-only"
    end
    local previous = self.farmDiagnostic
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
        metrics.steps = metrics.steps + 1
    end
    if not addon.WorldMap.available(platform) then
        farm.trainerSource = nil
    end
    farm.trainerMap:SetShown(farm.trainerSource ~= nil)
    local zoneButtons = false
    for _, button in ipairs(farm.mapButtons or {}) do
        zoneButtons = zoneButtons or button:IsShown()
    end
    farm.placeMapButton:SetShown(
        not complete
            and farm.placeMap ~= nil
            and not zoneButtons
            and not farm.trainerMap:IsShown()
            and addon.Navigation ~= nil
            and addon.Navigation.canOpenMap(platform)
    )
    self.farmDiagnostic = diagnostic
    self.guidamiState = not complete and self:guidamiStateFor(farm, skill, current, diagnostic, route) or nil
    self.guidamiInputsPending = nil
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end
