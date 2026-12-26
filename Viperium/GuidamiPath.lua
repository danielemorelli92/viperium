local _, addon = ...
-- Guidami for the professions without the guided Leatherworking batch.
local L, Names = addon.L, addon.GameNames
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, gatherRequest, itemLabel, nextStepLine =
    ui.destinationName, ui.gatherRequest, ui.itemLabel, ui.nextStepLine
local professionArt, skillName = ui.professionArt, ui.skillName

-- The followed profession after the list was read: joined with another one,
-- alone again, or no longer known.
function View:keepGuided(skills)
    if not self.guided then
        return
    end
    local joined = { [185] = "combined", [356] = "combined", [393] = 165 }
    local ids = {}
    for _, skill in ipairs(skills) do
        ids[skill.id] = true
    end
    if not ids[self.guided] then
        local other = self.guided == "combined" and (ids[356] and 356 or 185) or joined[self.guided]
        self.guided = other and ids[other] and other or nil
        self.lastGuided = self.guided
    end
    self.farmingEnabled = self.guided ~= nil and self.guided == self.selectedSkill or nil
end

-- What is left to do for a batch, by kind: { kind, item, missing, total, have,
-- map, vendor, place, text }.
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
            have = total - units,
            place = L.farmBank,
        })
    end
    if groups.withdraw then
        table.sort(groups.withdraw, function(a, b)
            return a.item < b.item
        end)
    end
    for _, entry in ipairs(plan.missing) do
        local id, missing = entry[1], entry[2]
        local have, unit = plan.used[id] or 0, prices:unit(id)
        local row = { item = id, missing = missing, have = have, total = have + missing, kind = "purchase" }
        local source, place = plan.sources[id], result.places[id]
        if source == "vendor" then
            local vendor = addon.RewardRecipeMaterials.guidamiMerchantSource(platform, id)
            row.vendor = vendor
            row.place = vendor and vendor.city and addon.Widgets.display(vendor.city) or nil
            row.text = vendor and L.guidamiFacts.vendor:format(Names.npc(vendor.name)) or nil
        elseif source == "gather" then
            row.kind, row.place, row.map, row.text = "gather", place.zone, place.map, place.text
        end
        if unit and source ~= "vendor" then
            local price = L.guidamiFacts.auction:format(prices:money(unit.price * missing))
            row.text = row.text and row.text .. "\n" .. price or price
        elseif not unit and row.kind == "purchase" then
            row.text = L.guidamiFacts.auctionUnread
        end
        add(row)
    end
    for _, entry in ipairs(plan.made) do
        add({
            kind = "convert",
            item = entry.item,
            missing = entry.quantity,
            skill = entry.make.skill or skillID,
            swap = entry.make.swap,
            text = (entry.make.swap and L.makeSwap or L.makeYourself):format(
                entry.quantity,
                itemLabel(platform, entry.item)
            ),
        })
    end
    return groups
end

local function lessonText(self, recipe, npc, zone)
    local prices, labels, lines = self.core.prices, L.guidamiFacts, {}
    local cost, seen = self:learningPrice(recipe)
    if zone then
        lines[#lines + 1] = labels.zone:format(zone)
    end
    if npc and labels[recipe.source] then
        lines[#lines + 1] = labels[recipe.source]:format(Names.npc(npc))
    end
    if cost and prices then
        local text = recipe.source == "auction" and labels.auction or seen and labels.cost or labels.listed
        lines[#lines + 1] = text:format(prices:money(cost))
    end
    return lines[1] and table.concat(lines, "\n") or nil
end

-- The current step of a profession for the Guidami window, from what the page
-- just worked out. Nil when there is nothing left to do.
function View:pathState(selected, profile, faction, level)
    local evidence, platform = self.evidence, self.core.platform
    local kinds, titles, step = L.professionStepKinds, L.professionStepTitles, L.professionNext
    local skill = selected.cooking or selected
    local progress, result = evidence.progress, evidence.result
    local shared = evidence.combined
    local state = { path = true, counted = true, lines = {}, left = 1 }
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
            local exact = source and source.map == map and source or {}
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
        to(
            "trainer",
            step.learn:format(addon.Widgets.display(Names.recipe(pending.batch.name))),
            pending.map,
            pending.vendor
        )
        state.facts = pending.vendor and L.guidamiFacts.vendor:format(Names.npc(pending.vendor)) or nil
        state.item = pending.recipe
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
            state.lines[1] =
                { id = stage.raw, name = fish, have = math.min(need.have or 0, total), need = total }
            state.left = math.max(1, total - (need.have or 0))
        end
        state.next = { title = step.craft:format(addon.Widgets.display(Names.recipe(stage.batch.name))) }
    elseif recipe and (lesson or progress.state == "trainer") then
        local place = result.place or progress.source or {}
        local source = lesson or evidence.recipe or recipe
        local npc, map = place.npc or source.npc, place.map
        to(source.source == "auction" and "purchase" or "trainer", step.learn:format(name), map, npc, place)
        state.facts = lessonText(self, source, npc, state.place)
        state.item = source.pattern or recipe.item
        state.next = { title = step.craft:format(name) }
    elseif recipe and result.reagents and result.reagents[1] then
        local groups, count = self:procurement(result, skill.id), result.craftCount or 1
        local craft = titles.craft:format(count, name)
        local order = {}
        for _, kind in ipairs({ "withdraw", "gather", "purchase", "convert" }) do
            order[#order + 1] = groups[kind]
        end
        local function titleOf(rows)
            local row = rows[1]
            if rows[2] then
                return titles[row.kind]
            end
            local text = row.kind == "gather" and L.guidamiProcure or titles[row.kind .. "One"]
            return text:format(row.missing, itemLabel(platform, row.item))
        end
        local rows = order[1]
        if rows then
            local first, facts = rows[1], {}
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
            for _, row in ipairs(rows) do
                facts[#facts + 1] = row.text
                if row.total then
                    state.lines[#state.lines + 1] = {
                        id = row.item,
                        name = itemLabel(platform, row.item),
                        have = row.have,
                        need = row.total,
                    }
                end
            end
            state.facts = facts[1] and table.concat(facts, "\n") or nil
            local after = order[2]
            state.next = after and { title = titleOf(after), place = after[1].place } or { title = craft }
        else
            to("craft", craft)
            state.item, state.recipe, state.openProfession = recipe.item, recipe.id, true
            local coming = evidence.steps and evidence.steps[2]
            state.next = coming
                    and { title = step.craft:format(addon.Widgets.display(Names.recipe(coming.recipe.name))) }
                or nil
            state.facts = (result.fire or skill.id == 185) and L.professionNeedsFire or nil
        end
    else
        -- No recipe: gathering, a rank to learn, or a level to reach.
        local text = nextStepLine(self.core, profile, faction, level, skill, self.capital, self.capture)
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
            to("trainer", text, progress.map, progress.trainer, progress.source)
            local private, prices = self.core.private, self.core.prices
            local cost, seen
            if private and prices and progress.target then
                cost, seen = private:rankCost(skill.id, progress.target)
            end
            state.facts = cost
                and (seen and L.guidamiFacts.cost or L.guidamiFacts.listed):format(prices:money(cost))
        elseif gathers then
            to("gather", area and step.gatherZone:format(area) or text, zone or progress.map)
            state.gather = { skill = skill.id == 185 and 356 or skill.id, map = zone or progress.map }
            names = area and names and names[1] and names or nil
            for index, resource in ipairs(names or {}) do
                names[index] = skill.id == 393 and Names.npc(resource, true)
                    or addon.Widgets.display(resource)
            end
            state.facts = names and L.guidamiLookFor:format(table.concat(names, ", "))
                or progress.fishingHint and L[progress.fishingHint]
                or skill.id == 393 and not progress.npc and L.rewardSkinningStart
                or nil
        else
            to("next", text, progress.map, progress.trainer, progress.source)
            state.openProfession = skill.rank < skill.maximum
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

-- Guidami for the professions without the guided Leatherworking batch.
function View:presentGuidami(selected, profile, faction, level)
    if self.inspectedStage or not self.evidence then
        -- Another stage is on show: the followed step does not change.
        self:presentToggle()
        return
    end
    local state = self:pathState(selected, profile, faction, level)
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
