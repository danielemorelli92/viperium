local _, addon = ...
-- The guided Leatherworking batch: its actions, map and materials.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, itemLabel, itemRow, leatherLearningSource =
    ui.destinationName, ui.itemLabel, ui.itemRow, ui.leatherLearningSource
local professionArt, professionCaptures, recipeLearned =
    ui.professionArt, ui.professionCaptures, ui.recipeLearned

local function farmingAvailable(skill, faction)
    return addon.FarmLeatherworkingSlice
        and faction == "Horde"
        and skill
        and skill.id == 165
        and addon.isInteger(skill.maximum, 1, 300)
        and addon.isInteger(skill.rank, 1, skill.maximum)
end

local farmPriority = {
    withdraw = 1,
    verify_reserve = 2,
    convert = 3,
    gather = 4,
    vendor = 5,
    skinning_skillup = 6,
    skinning_trainer = 6,
    purchase = 7,
}
local function farmingPriority(action, procuring)
    -- Stocks already owned wait while something is still to be procured.
    if procuring and (action.kind == "withdraw" or action.kind == "verify_reserve") then
        return farmPriority[action.kind] + 10
    end
    return farmPriority[action.kind == "purchase" and action.source == "vendor" and "vendor" or action.kind]
end

-- Whether the batch lacks something to gather or to buy from other players.
-- Vendor supplies alone do not count: they are bought in the same city.
local function procuring(current)
    for _, row in ipairs(current and current.materials or {}) do
        for _, action in ipairs(row.actions) do
            if action.kind == "gather" or action.kind == "purchase" and action.source == "auction" then
                return true
            end
        end
    end
    return false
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

local function farmingMapButtons(farm, platform)
    local selected = farm.zone and farm.zone.frame:IsShown() and farm.zone.zone
    local available = selected or (farm.zoneRemaining and farm.zoneRemaining > 0)
    for index, button in ipairs(farm.mapButtons or {}) do
        local zone = farm.zoneCandidates and farm.zoneCandidates[index]
        button:SetShown(zone ~= nil and not not available)
        if zone then
            Theme.setText(
                button,
                (selected == zone and L.farmZoneMapClose or L.farmZoneMapOpen):format(
                    farmingArea(platform, zone)
                )
            )
        end
    end
end

function View:closeFarmingMap()
    local farm = self.farmingPanel
    if farm then
        farm.zoneCandidates, farm.zoneRemaining = nil, nil
        if farm.zone then
            farm.zone:close()
        end
        farmingMapButtons(farm, self.core.platform)
    end
end

--- Guidami follows `guided`, the profession it was started on, also while the
--- page shows another one; `farmingEnabled` says that the page shows that one.
function View:setGuidamiActive(enabled, refresh, keepStep)
    if
        enabled
        and (
            self.owner ~= self.core.character
            or self.guild ~= self.core.guild
            or self.core.settings and self.core.settings.guidamiEnabled == false
        )
    then
        return
    end
    self.farmingEnabled = enabled or nil
    if enabled then
        self.guidamiStarted = true
        if not self.selectedSkill then
            -- Resumed from the minimap with the list of professions open.
            self.selectedSkill, refresh = self.lastGuided, true
        end
        self.guided, self.lastGuided = self.selectedSkill, self.selectedSkill
    else
        self.guided = nil
    end
    self.fresh = nil
    if not enabled then
        if not keepStep then
            self.farmDiagnostic = nil
        end
        self:closeFarmingMap()
    end
    if refresh then
        self:refresh(true)
    end
    if self.guidamiChanged then
        self.guidamiChanged()
    end
end

--- Back to the followed profession and its current step, once the page is no
--- longer open.
function View:followGuided()
    if self.guided and (self.selectedSkill ~= self.guided or self.inspectedStage) then
        self.selectedSkill, self.inspectedStage = self.guided, nil
        self.materialPlan.shown = nil
        self:refresh(true)
    end
end

-- Gold while it invites to start, plain while Guidami runs.
function View:presentToggle()
    local toggle, active = self.guideToggle, self.farmingEnabled
    Theme.setText(toggle, active and L.farmToggleOn or L.farmToggleOff)
    Theme.styleButton(toggle, active and "secondary" or "primary")
end

function View:guidamiPreferenceChanged(enabled)
    if not enabled then
        self:setGuidamiActive(false)
    else
        self.fresh = nil
        if self.guidamiChanged then
            self.guidamiChanged()
        end
    end
    self.guideToggle:SetShown(enabled and self.selectedSkill ~= nil and self.guidamiState ~= nil)
    self:presentToggle()
    self:layout()
end

function View:presentFarmingMap(skill, recipeID, level, current, stop)
    local farm = self.farmingPanel
    if not farm.mapButtons then
        return
    end
    if not current or (not current.materials and current.status ~= "await_inventory") then
        self:closeFarmingMap()
        return
    end
    local open = farm.zoneRecipe == recipeID and farm.zone and farm.zone.frame:IsShown() and farm.zone.zone
    local zones, remaining
    for _, row in ipairs(current.materials or {}) do
        if row.zones then
            if open and row.id == open.material then
                zones = row.zones
                if not row.needsReserve then
                    remaining = row.uncovered or 0
                end
                break
            elseif not zones and row.uncovered and not row.needsReserve then
                zones, remaining = row.zones, row.uncovered
            end
        end
    end
    if stop and stop.zone then
        zones, remaining = stop.zones, stop.rows[1].quantity
    end
    if open and current.status == "await_inventory" then
        zones = addon.FarmLeatherworkingSlice.gatheringZones(
            recipeID,
            open.material,
            skill.farmingSkinning,
            level,
            self.core.farmLocalMap
        )
    end
    local keepOpen = false
    for _, zone in ipairs(zones or {}) do
        if zone == open then
            keepOpen = true
            break
        end
    end
    if farm.zone and not keepOpen then
        farm.zone:close()
    end
    farm.zoneCandidates, farm.zoneRemaining, farm.zoneRecipe = zones, remaining, recipeID
    -- Renews only the counter of a map already opened by the player.
    if keepOpen then
        farm.zone:setRemaining(remaining)
    end
    farmingMapButtons(farm, self.core.platform)
end

local function farmCacheMatches(view, record)
    local inventory, pending = record and record.farmInventory, record and record.farmPending or {}
    return view.farmBags == (inventory and inventory.bags)
        and view.farmBank == (inventory and inventory.bank)
        and view.farmMail == (inventory and inventory.mailbox)
        and view.farmBagsPending == (pending.bags == true)
        and view.farmBankPending == (pending.bank == true)
        and view.farmMailPending == (pending.mailbox == true)
end

local function diagnosticRank(skill)
    if skill and addon.isInteger(skill.rank, 1, 300) and addon.isInteger(skill.maximum, skill.rank, 300) then
        return ("%d/%d"):format(skill.rank, skill.maximum)
    end
    return "unverified"
end

function View.farmingDiagnostic(core, profile, view)
    local states, record
    if core.private and core.private.farmDiagnosticStates then
        states, record = core.private:farmDiagnosticStates()
    end
    states = states or {}
    local ranks = {}
    for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if skill.id == 165 or skill.id == 393 then
            ranks[skill.id] = skill
        end
    end
    local removed = profile and profile.professions and profile.professions.removed
    removed = type(removed) == "table" and removed or {}
    local mode, action, reason, item, left, map =
        "unverified", "unverified", "unverified", "NA", "NA", "unverified"
    local metrics
    if view and view.owner == core.character and view.guild == core.guild then
        metrics = view.farmMetrics
        local diagnostic = view.farmDiagnostic
        if diagnostic then
            mode = view.farmingEnabled and diagnostic.mode or "off"
            local activities = core.activities
            local captures = professionCaptures(activities, core.character)
            local capture = captures and captures[165] or nil
            if mode == "off" then
                action, reason, map = "none", "consultation", "closed"
            elseif
                view.skill == (profile and profile.professions)
                and view.capture == capture
                and farmCacheMatches(view, record)
            then
                action, reason = diagnostic.action, diagnostic.reason
                item, left = diagnostic.item or "NA", diagnostic.left or "NA"
                map = diagnostic.map or "unverified"
            end
        end
    end
    return ("FARMING | bags=%s bank=%s mail=%s mode=%s LW=%s SK=%s action=%s reason=%s item=%s left=%s map=%s steps=%s replans=%s cache_hits=%s"):format(
        states.bags or "unverified",
        states.bank or "unverified",
        states.mailbox or "unverified",
        mode,
        removed[165] and "unlearned" or diagnosticRank(ranks[165]),
        removed[393] and "unlearned" or diagnosticRank(ranks[393]),
        action,
        reason,
        tostring(item),
        tostring(left),
        map,
        metrics and metrics.steps or "NA",
        metrics and metrics.replans or "NA",
        metrics and metrics.hits or "NA"
    )
end

local function projectedMaterials(platform, step)
    local materials = {}
    for _, material in ipairs(step.materials) do
        local name = itemLabel(platform, material.id)
        local text = L.farmProjectionMaterial:format(name, material.total)
        if material.fromConversion then
            text = text .. L.farmProjectionConversion:format(material.fromConversion)
        end
        if material.missing and material.missing > 0 then
            text = text .. L.farmProjectionMissing:format(material.missing)
        end
        materials[#materials + 1] = text
    end
    return table.concat(materials, " · ")
end

function View:presentFarmingRoute(farm, coverage, skill, faction)
    local platform = self.core.platform
    local projection = {}
    for _, step in ipairs(coverage.projection and coverage.projection.steps or {}) do
        projection[step.from] = step
    end
    local first = coverage.nextAction and 1 or 2
    local last = farm.routeExpanded and #coverage.bands or first
    local count = 0
    for index = first, math.min(last, #coverage.bands) do
        local band = coverage.bands[index]
        local step = projection[band.from]
        local name = addon.Widgets.display(Names.recipe(band.recipe.name))
        local route = addon.RewardRecipeMaterials.leatherworkingRoute(
            { id = skill.id, rank = band.from, maximum = 300 },
            faction
        )
        route = route and route.recipe.id == band.recipe.id and route or nil
        local source = not band.beyondCap
            and not (step and step.materials)
            and route
            and recipeLearned(platform, self.recipes, 165, band.recipe.id) == false
            and leatherLearningSource(platform, route)
        local title, detail = name
        if band.beyondCap then
            detail = L.farmProjectionLocked
        elseif source then
            title, detail = L.farmLearnRecipe:format(name), source
        elseif band.learn then
            title = L.farmLearnRecipe:format(name)
        elseif step and step.materials then
            title = L.farmCraftAction:format(step.craftCount, name)
            detail = projectedMaterials(platform, step)
        end
        count = count + 1
        local row = farm.routeRows[count] or itemRow(farm.frame)
        farm.routeRows[count] = row
        local api = platform.api
        local texture =
            platform:read(api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture, band.recipe.id)
        local item = band.recipe.item or route and route.preview and route.preview.item
        row.iconItem, row.spellTexture = item, texture
        addon.Widgets.setItem(row, item)
        if item then
            self:requestLeatherItemIcon(row, item, texture)
        else
            row.itemIcon:SetTexture(texture or professionArt[165])
        end
        row.itemIcon:Show()
        Theme.setText(
            row.label,
            ("%d–%d · %s"):format(band.from, band.target, title) .. (detail and ("\n" .. detail) or "")
        )
        row:Show()
    end
    for index = count + 1, #farm.routeRows do
        farm.routeRows[index]:Hide()
    end
    farm.routeToggle:SetShown(#coverage.bands > first)
    Theme.setText(farm.routeToggle, farm.routeExpanded and L.farmRouteCollapse or L.farmRouteExpand)
end

-- The Raccogli/Asta source of an action, nil for the other kinds.
local function sourceOf(action)
    if action.kind == "gather" then
        return "gather"
    elseif action.kind == "purchase" and action.source == "auction" then
        return "auction"
    end
end

--- The action of the guided batch to do now and its material row, or nil when
--- the materials ask for none. `preferred(id)` names the source ("gather" or
--- "auction") chosen on the page. Home asks here too.
function View.currentAction(current, preferred)
    local choice, material
    local missing = procuring(current)
    for _, row in ipairs(current and current.materials or {}) do
        local source = preferred and preferred(row.id)
        for _, action in ipairs(row.actions) do
            local priority = farmingPriority(action, missing)
            if source and (sourceOf(action) or source) ~= source then
                priority = nil
            end
            if priority and (not choice or priority < farmingPriority(choice, missing)) then
                choice, material = action, row
            end
        end
    end
    return choice, material
end

local function materialRow(view, farm, index)
    local row = farm.materialRows[index]
    if row then
        return row
    end
    row = Theme.tableRow(farm.frame)
    addon.Widgets.itemIcon(row, 24, 10)
    row.name = Theme.text(row, "body", Theme.colors.text)
    row.name:SetPoint("TOPLEFT", 42, -6)
    row.name:SetWordWrap(false)
    -- Name above, bags/total below, so long names keep room beside the source.
    row.count = Theme.text(row, "meta", Theme.colors.secondary)
    row.count:SetPoint("BOTTOMLEFT", 42, 6)
    row.count:SetJustifyH("LEFT")
    row.count:SetWordWrap(false)
    row.source = Theme.segmented(
        row,
        { { "gather", L.farmSourceGather }, { "auction", L.farmSourceAuction } },
        function(key)
            view.farmSource[row.materialID] = key
            view:refresh(true)
        end,
        26
    )
    row.source:SetPoint("RIGHT", -8, 0)
    row.vendor = Theme.chip(row, "sky", L.farmSourceVendor)
    row.vendor:SetPoint("RIGHT", -8, 0)
    farm.materialRows[index] = row
    return row
end

-- Materials of the current batch: icon, name, bags/total and the source.
-- Returns the set of materials whose source the player can switch.
function View:presentFarmMaterials(farm, current, preview, choice)
    local platform = self.core.platform
    local switchable, order, priced, price = {}, {}, true, 0
    local count = 0
    local prices = self.core.prices
    local reagents, batch = {}, true
    local materials = current and current.materials
    if not (materials and materials[1]) then
        materials = preview or {}
    end
    for _, material in ipairs(materials) do
        count = count + 1
        local row = materialRow(self, farm, count)
        local gather, auction, vendor
        for _, action in ipairs(material.actions or {}) do
            local source = sourceOf(action)
            gather = gather or source == "gather"
            auction = auction or (source == "auction" and action)
            vendor = vendor or (action.kind == "purchase" and action.source == "vendor")
        end
        local canSwitch = gather and auction and (material.uncovered or 0) > 0
        if canSwitch then
            switchable[material.id] = true
            order[#order + 1] = material.id
            local unit = prices and prices:unit(material.id)
            if unit then
                price = price + unit.price * (auction.quantity or 0)
            else
                priced = false
            end
        end
        row.materialID = material.id
        addon.Widgets.setItem(row, material.id)
        local name = itemLabel(platform, material.id)
        Theme.setText(row.name, name)
        local counts = material.perCraft and ("× %d"):format(material.total)
            or ("%d/%d"):format(math.min(material.inBags or 0, material.total), material.total)
        local unit = prices and prices:unit(material.id)
        Theme.setText(row.count, unit and counts .. " · " .. prices:money(unit.price) or counts)
        batch = batch and not material.perCraft
        -- What the bags, bank and conversions do not cover, once planned.
        reagents[count] = { id = material.id, need = material.total, have = material.inBags }
        if material.actions then
            reagents[count] = { id = material.id, need = material.missing or material.uncovered or 0 }
        end
        row.source:SetShown(canSwitch and true or false)
        row.vendor:SetShown(not canSwitch and vendor and (material.uncovered or 0) > 0 or false)
        local right = canSwitch and row.source or row.vendor:IsShown() and row.vendor or nil
        if right then
            row.name:SetPoint("RIGHT", right, "LEFT", -8, 0)
            row.count:SetPoint("RIGHT", right, "LEFT", -8, 0)
            row.source.select(self.farmSource[material.id] or "gather")
        else
            row.name:SetPoint("RIGHT", -12, 0)
            row.count:SetPoint("RIGHT", -12, 0)
        end
        Theme.stripeRow(row, count)
        row:Show()
    end
    for index = count + 1, #farm.materialRows do
        farm.materialRows[index]:Hide()
    end
    farm.materialsTitle:SetShown(count > 0)
    farm.switchable = order
    local pending = false
    for _, id in ipairs(order) do
        pending = pending or self.farmSource[id] ~= "auction"
    end
    local coin = priced and #order > 0 and prices and prices:money(price)
    Theme.setText(farm.buyAll, coin and L.farmBuyAllPrice:format(coin) or L.farmBuyAll)
    farm.buyAll:SetShown(count > 0 and #order > 0)
    farm.buyAll:SetEnabled(pending)
    local lines = {}
    self:addPriceLines(lines, { reagents = reagents })
    -- One craft of a preview has unit prices only; its total would mislead.
    if not batch then
        lines = {}
    end
    lines[#lines + 1] = prices and Choice.line(prices, choice)
    Theme.setText(farm.priceNote, table.concat(lines, "\n"))
    farm.priceNote:SetShown(count > 0 and #lines > 0)
    return switchable
end

ui.convertText = convertText
ui.farmCacheMatches = farmCacheMatches
ui.farmingAction = farmingAction
ui.farmingArea = farmingArea
ui.farmingAvailable = farmingAvailable
ui.farmingMapButtons = farmingMapButtons
ui.procuring = procuring
