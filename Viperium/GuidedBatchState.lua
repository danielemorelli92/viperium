local _, addon = ...
-- The current step of the guided Leatherworking batch as the Guidami window
-- shows it (GuidamiFrame.present).
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, itemLabel, skillName = ui.destinationName, ui.itemLabel, ui.skillName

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
