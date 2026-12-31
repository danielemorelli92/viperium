local _, addon = ...
-- The current step of the guided Leatherworking batch as the Guidami window
-- shows it (GuidamiFrame.present): a short title, what is in the bags of the
-- item it is about (`goal`), the materials it takes or the things to get
-- (`lines`), its facts and the place that its buttons open.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, itemLabel, skillName = ui.destinationName, ui.itemLabel, ui.skillName

-- The leather asks for a higher rank of Skinning: what to skin, or who
-- teaches the next rank.
local function skinningState(platform, choice)
    local raise, labels = choice.kind == "skinning_skillup", L.guidamiFacts
    local zone = destinationName(platform, choice.map)
    return {
        title = (raise and L.guidamiSkinning or L.guidamiSkinningRank):format(choice.target),
        facts = {
            { raise and labels.drop or labels.trainer, Names.npc(choice.npc, raise) },
            zone and { labels.zone, zone } or nil,
        },
    }
end

-- The same visit takes everything that the bank, or the mail, holds.
local function takenTogether(entries, source)
    local rows = {}
    for _, entry in ipairs(entries or {}) do
        local action, material = entry.action, entry.material
        if action.kind == "withdraw" and action.source == source then
            rows[#rows + 1] = {
                id = material.id,
                quantity = action.quantity,
                inBags = material.inBags,
                total = material.total,
            }
        end
    end
    return rows
end

-- What is bought already and waits in the mail.
local function bought(materials)
    local waiting = {}
    for _, row in ipairs(materials or {}) do
        for _, action in ipairs(row.actions) do
            if action.kind == "withdraw" and action.source == "mailbox" then
                waiting[#waiting + 1] = { item = row.id, total = row.total, short = (row.uncovered or 0) > 0 }
            end
        end
    end
    return waiting
end

-- A stop where several things are taken: the list.
local function listState(platform, state, choice, rows)
    state.title = choice.kind == "purchase" and L.guidamiBuyList
        or choice.source ~= "mailbox" and L.farmWithdrawBankList
        or L.professionStepTitles.mailbox
    state.linesTitle = L.guidamiList
    for index, row in ipairs(rows) do
        state.lines[index] = { id = row.id, name = itemLabel(platform, row.id), need = row.quantity }
    end
end

-- One material: how many are here, with what is bought already ticked while the
-- rest is still to get.
local function singleState(view, state, guide)
    local choice, material = guide.choice, guide.material
    if material.total then
        state.goal = { have = math.min(material.inBags or 0, material.total), need = material.total }
    end
    local buys = choice.kind == "purchase" and choice.source == "auction"
    local waiting = (choice.kind == "gather" or buys) and bought(guide.materials) or {}
    if view:addBought(state.lines, waiting, { { item = material.id } }) then
        state.linesTitle = L.guidamiInMail
    end
end

-- What to make first, and from what.
local function convertState(platform, state, guide, name)
    local choice = guide.choice
    state.title = L.professionStepTitles.convertOne:format(choice.quantity, name)
    state.lines, state.linesTitle = {}, L.guidamiMaterials
    for index, input in ipairs(choice.inputs) do
        state.lines[index] = {
            id = input.id,
            name = itemLabel(platform, input.id),
            have = addon.FarmLeatherworkingSlice.inBags(guide.bags, input.id),
            need = input.quantity,
        }
    end
end

local function materialTitle(choice, need, name)
    local text = choice.kind == "gather" and (need and need.auction and L.guidamiProcure or L.guidamiGather)
        or need and need.gather and L.guidamiProcure
        or L.professionStepTitles[choice.kind .. "One"]
    return text:format(choice.quantity, name)
end

-- What else this kind of step asks for comes before the next kind.
local function nextOfKind(view, rows)
    local shown = {}
    for _, row in ipairs(rows) do
        shown[row.id] = true
    end
    for _, entry in ipairs(view.guidamiEntries or {}) do
        local action, id = entry.action, entry.material.id
        local text = L.professionStepTitles[action.kind .. "One"]
            or action.kind == "gather" and L.guidamiGather
        if not shown[id] and text and action.quantity then
            return { title = text:format(action.quantity, itemLabel(view.core.platform, id)), item = id }
        end
    end
end

-- The step that gets or makes a material.
local function materialState(view, guide, vendor)
    local platform, choice, kinds = view.core.platform, guide.choice, L.guidamiKinds
    local kind, source = choice.kind, choice.source
    if kind == "skinning_skillup" or kind == "skinning_trainer" then
        return skinningState(platform, choice)
    end
    local name = itemLabel(platform, guide.material.id)
    local state = { facts = {}, lines = {} }
    if kind == "convert" then
        state.kind = kinds.convert
    elseif kind == "purchase" then
        state.kind = source == "vendor" and kinds.vendor or kinds.auction
    elseif (kind == "withdraw" or kind == "verify_reserve") and source == "mailbox" then
        state.kind = kinds.mailbox
    end
    local rows = guide.stop and guide.stop.rows
        or kind == "withdraw" and takenTogether(view.guidamiEntries, source)
        or {}
    if #rows > 1 then
        listState(platform, state, choice, rows)
    else
        rows = { { id = guide.material.id, quantity = choice.quantity } }
        singleState(view, state, guide)
    end
    if kind == "convert" then
        convertState(platform, state, guide, name)
    elseif kind == "verify_reserve" then
        state.title = L.guidamiCheck[source == "bank" and "bank" or "mailbox"]:format(name)
    elseif not state.title then
        state.title = materialTitle(choice, view.farmNeed, name)
    end
    if vendor then
        state.facts = view:vendorFacts(vendor, rows)
    elseif view.farmNeed then
        state.facts = view:materialFacts(view.farmNeed)
    end
    state.next = nextOfKind(view, rows)
    return state
end

-- Everything is here: the craft and its materials.
local function craftState(platform, current)
    local state = { kind = L.guidamiKinds.craft, lines = {}, linesTitle = L.guidamiMaterials }
    for _, material in ipairs(current.materials or {}) do
        -- What makes another material is used up by now.
        if not material.makes then
            state.lines[#state.lines + 1] = {
                id = material.id,
                name = itemLabel(platform, material.id),
                have = material.inBags,
                need = material.total,
            }
        end
    end
    return state
end

-- The recipe is to learn, or its pattern to take from the mail.
local function lessonState(view, route)
    if view:patternInMail(route.recipe) then
        local pattern = itemLabel(view.core.platform, route.recipe.pattern)
        return {
            kind = L.guidamiKinds.mailbox,
            title = L.professionStepTitles.withdrawOne:format(1, pattern),
        }
    end
    return { kind = L.guidamiKinds.learn, facts = view:recipeFacts(route) }
end

-- The next rank of Leatherworking comes first: who teaches it, where, from
-- which level and for how much.
local function rankState(view, state, facts, skill)
    local core, labels, rank = view.core, L.guidamiFacts, view.farmRank
    local zone = destinationName(core.platform, rank.source.map)
    state.kind, state.title = L.guidamiKinds.rank, L.guidamiRank:format(rank.target)
    facts[#facts + 1] = { labels.trainer, Names.npc(rank.source.npc) }
    if zone then
        facts[#facts + 1] = { labels.zone, addon.Widgets.display(zone) }
    end
    facts[#facts + 1] = { labels.level, tostring(rank.requiredLevel) }
    local cost = core.private and core.prices and core.private:rankCost(skill.id, rank.target)
    if cost then
        facts[#facts + 1] = { labels.cost, core.prices:money(cost) }
    end
end

-- The place that the button of the map opens: the merchant, the trainer or the
-- zone to gather in.
local function placeOf(farm, diagnostic)
    local vendor, source, zone = diagnostic.vendor, farm.trainerSource, diagnostic.zone
    if vendor and addon.isInteger(vendor.map, 1, 100000) then
        local x, y = vendor.x, vendor.y
        return {
            map = vendor.map,
            x = type(x) == "number" and x * 100 or nil,
            y = type(y) == "number" and y * 100 or nil,
            label = Names.npc(vendor.name),
        }
    elseif source then
        return {
            map = source.map,
            x = source.x,
            y = source.y,
            label = Names.npc(source.npc, source.area ~= nil),
            quest = source.quest,
            area = source.area,
        }
    elseif zone and addon.isInteger(zone.map, 1, 100000) then
        return { map = zone.map, label = Names.npc(zone.npcName, true) }
    end
    return farm.placeMap and { map = farm.placeMap } or nil
end

--- What the Guidami window shows for the current step of `batch`
--- (GuidedBatchPage): the step itself, the one after and the places its buttons
--- open. The icon and the title are read from the page's step card when the
--- window draws.
function View:guidamiStateFor(batch)
    local farm, skill, current, route = batch.farm, batch.skill, batch.current, batch.route
    local diagnostic, guide = batch.diagnostic, self.farmGuide
    local map, craft = placeOf(farm, diagnostic), diagnostic.action == "craft"
    local state = {}
    if guide then
        state = materialState(self, guide, diagnostic.vendor)
    elseif craft then
        state = craftState(self.core.platform, current)
    elseif self.farmLearning then
        state = lessonState(self, route)
    elseif self.farmUnmet then
        state = { facts = { { L.guidamiFacts.unmet, self.farmUnmet } } }
    end
    local facts = state.facts or {}
    if self.farmRank then
        rankState(self, state, facts, skill)
    end
    local after = state.next or self.guidamiNext
    if after and after.kind == "craft" and route then
        after.item = route.preview and route.preview.item or route.recipe.item
    end
    local offer = not self.farmRank and self:rankOffer(skill, self.farmLearnTrainer)
    if offer then
        facts[#facts + 1] = { L.guidamiFacts.offer, offer }
    end
    return {
        title = state.title,
        profession = addon.Widgets.display(skill.name) or skillName(skill),
        rank = skill.rank,
        maximum = skill.maximum,
        target = current and addon.isInteger(current.target, 1, 300) and current.target or nil,
        kind = state.kind or farm.action.heading:GetText(),
        action = guide and guide.choice.kind or diagnostic.action,
        -- The kind of step already says "bank" or "mail".
        place = not (guide and guide.choice.source and guide.choice.kind ~= "purchase")
                and farm.action.place:GetText()
            or nil,
        goal = state.goal,
        lines = state.lines or {},
        linesTitle = state.linesTitle,
        next = after,
        facts = facts,
        map = map,
        gather = map and map.map == farm.placeMap and not map.x and farm.placeGather or nil,
        skill = skill.id,
        recipe = current and current.recipe or route and route.recipe and route.recipe.id or nil,
        openProfession = craft or self.farmOpenProfession == true,
    }
end
