local _, addon = ...
-- The pages of the single steps: materials, prices, where to gather, trainers,
-- Pesca e Cucina, the Leatherworking bands and the leveling routes.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local Pairs = addon.ProfessionPairs
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, destinationName, guardianOpener, itemLabel =
    ui.bagCount, ui.destinationName, ui.guardianOpener, ui.itemLabel
local professionArt, prominentStep, recipeLearned, skillRank =
    ui.professionArt, ui.prominentStep, ui.recipeLearned, ui.skillRank
local trainerSource, wrapped = ui.trainerSource, ui.wrapped

local batchColumns = { "rewardCraftBatchTotal", "rewardCraftBatchBags", "rewardCraftBatchMissing" }

local function batchColumnsFor(row)
    if type(row.batchColumns) ~= "table" then
        row.batchColumns = {}
        for index = 1, #batchColumns do
            local primary = index == 3
            local label = Theme.label(
                row,
                primary and "GameFontHighlight" or "GameFontHighlightSmall",
                primary and Theme.colors.gold or Theme.colors.muted
            )
            label:SetWidth(primary and 84 or 60)
            label:SetJustifyH("CENTER")
            row.batchColumns[index] = label
        end
    end
    return row.batchColumns
end

-- Unit price of a reagent, and the units on sale when they are fewer than
-- the missing ones. Nil without a price.
function View:priceText(id, missing)
    local prices = self.core.prices
    local unit = prices and prices:unit(id)
    if not unit then
        return nil
    end
    local text = (unit.source == "vendor" and L.priceEachVendor or L.priceEach):format(
        prices:money(unit.price)
    )
    if missing and unit.quantity and unit.quantity < missing then
        text = text .. " · " .. L.priceListed:format(unit.quantity)
    end
    return text
end

-- How and where to gather a material, as { text, map, zone }; nil when nothing
-- documents a place for the Horde.
function View:materialPlace(item)
    local places, core = addon.GatheringPlaces, self.core
    local platform = core.platform
    if not places or platform:read(platform.api.UnitFactionGroup, "player") ~= "Horde" then
        return nil
    end
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions
    local skills = {}
    for _, row in ipairs(professions and professions.values or {}) do
        skills[row.id] = row.rank
    end
    local member = core.roster and core.roster.members[core.character]
    local place = places.material(item, member and member.level, skills, core.fieldData)
    place = addon.GatheringAdvisor.material(core, item, place)
    local zones, first = {}, nil
    for _, map in ipairs(place and place.maps or {}) do
        local zone = destinationName(platform, map)
        if zone then
            zones[#zones + 1], first = addon.Widgets.display(zone), first or map
        end
    end
    if not zones[1] then
        return nil
    end
    local how
    if place.kind == "kill" or place.kind == "skin" then
        how = L.gatherHow[place.kind]:format(Names.npc(place.name, true), place.low, place.high)
    elseif place.kind == "ore" then
        how = L.gatherHow.ore:format(addon.Widgets.display(place.name))
    else
        how = L.gatherHow[place.kind]
    end
    return {
        text = L.gatherWhere:format(itemLabel(platform, item), how, table.concat(zones, L.gatherOr)),
        how = how,
        zones = table.concat(zones, L.gatherOr),
        map = first,
        zone = zones[1],
    }
end

-- What "Dove farmare" opens on for a material; nil when no place on the map
-- gives it.
local function gatherRequest(item, map)
    local skill, from = addon.GatheringAdvisor.source(item)
    return skill and { skill = skill, item = from, map = map } or nil
end

-- The button of the page: for a gathering profession its best zones, for the
-- others those of the first missing material that has places on the map.
function View:presentGather(selected, result, gathers)
    local advisor, request = addon.GatheringAdvisor, nil
    if advisor.skills[selected.id] then
        request = { skill = selected.id }
    end
    local plan = not request and result and result.plan
    for _, row in ipairs(plan and plan.missing or {}) do
        local place = result.places[row[1]]
        request = request or place and gatherRequest(row[1], place.map)
    end
    if not request and selected.gathering then
        request = { skill = selected.gathering.id }
    end
    self.gatherTarget = request and advisor.available(self.core, request) and request or nil
    self.gather:SetShown(self.openGathering ~= nil and self.gatherTarget ~= nil)
    -- "Dove farmare" has its own way to the map of the zone.
    if self.gather:IsShown() and gathers then
        self.openMap:Hide()
    end
end

-- What is left to do for the batch of a page (ProfessionChoice.plan), kept in
-- the result. Nil without prices to compare.
function View:batchPlan(result, skillID)
    local prices, platform = self.core.prices, self.core.platform
    if not prices or not result or not result.reagents or not result.reagents[1] then
        return nil
    end
    result.places = {}
    result.plan = Choice.plan(prices, skillID, Choice.rows(result), result.craftCount or 1, function(id)
        return bagCount(platform, id)
    end, function(id)
        result.places[id] = self:materialPlace(id)
        return result.places[id]
    end, function(id)
        return self.farmSource[id] == "auction"
    end)
    return result.plan
end

--- What units of an item cost in the auction house, or how to read it.
function View:auctionText(id, units)
    local prices = self.core.prices
    local unit = prices and prices:unit(id)
    return unit and prices:money(unit.price * units) or L.guidamiFacts.auctionUnread
end

--- The finished materials of a batch that the character makes from what it
--- digs, with their price: { "Oppure all'asta", "60 × Copper Bar · 33a" }.
function View:finishedFacts(result)
    local facts, wanted, prices = {}, {}, self.core.prices
    for _, reagent in ipairs(result and result.reagents or {}) do
        wanted[reagent.id] = true
    end
    for _, row in ipairs(result and result.plan and result.plan.made or {}) do
        local unit = row.make.own and wanted[row.item] and prices:unit(row.item)
        if unit then
            facts[#facts + 1] = {
                L.guidamiFacts.orAuction,
                ("%d × %s · %s"):format(
                    row.quantity,
                    itemLabel(self.core.platform, row.item),
                    prices:money(unit.price * row.quantity)
                ),
            }
        end
    end
    return facts
end

local function sourceSwitch(self, row)
    local switch = Theme.segmented(
        row,
        { { "gather", L.farmSourceGather }, { "auction", L.farmSourceAuction } },
        function(key)
            self.farmSource[row.materialID] = key
            self:refresh(true)
        end,
        26
    )
    row.source = switch
    return switch
end

-- Raccogli/Asta beside each missing material that can be gathered, by this
-- character or by the profession joined to the one on show. Raccogli first.
function View:presentSources(selected, result)
    local plan, short = result and result.plan, {}
    for _, list in ipairs({ plan and plan.missing or {}, plan and plan.made or {} }) do
        for _, entry in ipairs(list) do
            short[entry.item or entry[1]] = true
        end
    end
    for index, row in ipairs(self.reagentRows) do
        local reagent = plan and result.reagents[index]
        local id, can = reagent and reagent.id, false
        if id and short[id] and plan.sources[id] ~= "vendor" then
            local skill = addon.GatheringPlaces and addon.GatheringPlaces.requirement(id)
            can = selected.gathering ~= nil and skill == selected.gathering.id
                or self:materialPlace(id) ~= nil
        end
        if can then
            row.materialID = id
            local switch = type(row.source) == "table" and row.source or sourceSwitch(self, row)
            switch.select(self.farmSource[id] or "gather")
        end
        if type(row.source) == "table" then
            row.source:SetShown(can)
        end
    end
end

-- Adds a group of Facts, with its title, when it holds something.
local function addGroup(facts, title, rows)
    if title and #rows > 0 then
        facts[#facts + 1] = { title = title }
    end
    for _, row in ipairs(rows) do
        facts[#facts + 1] = row
    end
end

-- Where to gather what is missing for the batch, zone and creature, and what
-- to make instead of buying it. Adds its rows to `facts`.
function View:addPlaceFacts(facts, result, skillID)
    local plan, platform = self:batchPlan(result, skillID), self.core.platform
    local made, places = {}, {}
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
                places[#places + 1] = { L.guidamiFacts.orAuction, self:auctionText(row[1], row[2]) }
            end
        end
    end
    addGroup(facts, L.makeTitle, made)
    if places[1] then
        for _, row in ipairs(self:finishedFacts(result)) do
            places[#places + 1] = row
        end
    end
    addGroup(facts, L.gatherTitle, places)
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
    addGroup(facts, ui.skillName(gathering), rows)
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
    if result.plan then
        local missing = {}
        for index, row in ipairs(result.plan.missing) do
            missing[index] = { id = row[1], need = row[2] }
        end
        cost = prices:cost(missing, 1)
    else
        cost = prices:cost(result.reagents, result.craftCount or 1)
    end
    addGroup(facts, not untitled and L.priceTitle, prices:costFacts(cost))
    addGroup(facts, nil, Choice.facts(prices, choice))
end

function View:presentEvidence(progress, result, recipes)
    local platform = self.core.platform
    self.evidence = { progress = progress, result = result }
    local skill = progress.skill
    local valid = skill
        and addon.isInteger(skill.maximum, 1, 100000)
        and addon.isInteger(skill.rank, 0, skill.maximum)
    self.progressTrack:SetShown(valid == true)
    self.progressRatio = valid and skill.rank / skill.maximum or 0
    local observed = result and result.recipe
    local suggestion = observed or progress.recipe
    local group = suggestion and skill and recipes and recipes[skill.id]
    local historical = not observed and group and group.values and group.values[suggestion.id]
    local output = observed and observed.item or historical and historical.output and historical.output.item
    local creations = result and addon.isInteger(result.craftCount, 1, 65535) and result.craftCount
    -- A recipe just read whose number of crafts nobody knows: one at a time.
    local single = not creations and observed ~= nil
    self.batch = suggestion ~= nil and (not not creations or skill ~= nil and skill.id == 165)
    self.step:SetShown(true)
    Theme.setText(
        self.stepCaption,
        self.batch and not prominentStep[self.selectedSkill] and L.rewardCraftBatchDetails
            or L.rewardProfessionNextStep
    )
    self.recipeRow.itemIcon:SetSize(48, 48)
    self.recipeRow.label:SetPoint("TOPLEFT", 60, -4)
    local planned = progress.recipe
    local pattern = planned and suggestion and planned.id == suggestion.id and planned.pattern
    if (progress.state == "cookingPractice" or progress.state == "firstAidStarter") and observed then
        pattern = nil
    end
    self.patternRow:SetShown(pattern ~= nil and pattern ~= false)
    addon.Widgets.setItem(self.patternRow, pattern)
    if pattern then
        local name = addon.NameCatalog.itemName(platform, pattern)
        Theme.setText(
            self.patternRow.label,
            name and addon.Widgets.display(name)
                or L.rewardProfessionPattern:format(addon.Widgets.display(Names.recipe(suggestion.name)))
        )
    end
    self.recipeRow:SetShown(suggestion ~= nil)
    addon.Widgets.setItem(self.recipeRow, output)
    local icon = self.recipeRow.itemIcon
    if suggestion and not output then
        local api = platform.api
        icon:SetTexture(
            platform:read(api.C_Spell and api.C_Spell.GetSpellTexture or api.GetSpellTexture, suggestion.id)
                or 134400
        )
        icon:Show()
    end
    if suggestion then
        local caption = historical and L.rewardProfessionHistorical or L.rewardProfessionRecipe
        if self.batch then
            local count = creations and L.rewardCraftBatchCount:format(result.target, creations)
                or single and L.rewardCraftOrangeSingle
                or L.rewardCraftBatchUnknown
            if creations and result.orangeSingleCraft then
                count = L.rewardCraftOrangeSingle
            elseif creations and not result.estimatedCraftCount then
                count = count .. L.rewardCraftBatchSkillGain:format(creations)
            end
            if self.combined then
                count = L.rewardProfessionCombinedBatch:format(count)
            end
            local text = addon.Widgets.display(Names.recipe(suggestion.name)) .. "\n" .. count
            local minimum, maximum = suggestion.outputMinimum, suggestion.outputMaximum
            if
                addon.isInteger(minimum, 1, 65535)
                and addon.isInteger(maximum, minimum, 65535)
                and maximum > 1
            then
                text = text
                    .. "\n"
                    .. (
                        minimum == maximum and L.rewardCraftBatchYield:format(maximum)
                        or L.rewardCraftBatchYieldRange:format(minimum, maximum)
                    )
            end
            Theme.setText(self.recipeRow.label, text)
        else
            Theme.setText(
                self.recipeRow.label,
                caption:format(addon.Widgets.display(Names.recipe(suggestion.name)))
            )
        end
    end
    local savedMaterials = historical and historical.output and historical.output.materials
    local reagents = result and result.reagents or {}
    if savedMaterials then
        for _, slot in ipairs(savedMaterials) do
            local option = type(slot.options) == "table" and #slot.options == 1 and slot.options[1]
            if
                option
                and not option.currency
                and addon.Profile.id(option.id)
                and addon.isInteger(slot.quantity, 1, 100000)
            then
                reagents[#reagents + 1] = { id = option.id, need = slot.quantity }
            end
        end
    end
    self.reagentTitle:SetShown(self.batch or #reagents > 0)
    Theme.setText(
        self.reagentTitle,
        savedMaterials and L.rewardProfessionHistoricalReagents or L.rewardProfessionReagents
    )
    if self.batch then
        Theme.setText(
            self.reagentTitle,
            creations
                    and #reagents > 0
                    and (result.orangeSingleCraft and L.rewardCraftOrangeSingleMaterials or L.rewardCraftBatchMaterials)
                or single and #reagents > 0 and L.rewardCraftOrangeSingleMaterials
                or L.rewardCraftBatchMaterialsUnknown
        )
    end
    for index, row in ipairs(self.reagentRows) do
        local stock = reagents[index]
        row:SetShown(stock ~= nil)
        addon.Widgets.setItem(row, stock and stock.id)
        if type(row.batchColumns) == "table" then
            for _, column in ipairs(row.batchColumns) do
                column:Hide()
            end
        end
        row.label:SetPoint("TOPRIGHT", self.batch and -215 or -8, -4)
        if stock then
            local name = addon.NameCatalog.itemName(platform, stock.id)
                or View.materialName(stock.id)
                or self.combined and L.rewardProfessionCombinedFishNames[stock.id]
                or "#" .. stock.id
            local counts = stock.have == nil and L.rewardProfessionReagentUnknown:format(stock.need)
                or L.rewardProfessionReagentStock:format(
                    stock.need,
                    stock.have,
                    math.max(0, stock.need - stock.have)
                )
            if self.batch then
                local crafts = creations or single and 1
                local total = crafts and stock.need * crafts
                local values = {
                    total or false,
                    stock.have or false,
                    total and stock.have and math.max(0, total - stock.have) or false,
                }
                local price = self:priceText(stock.id, type(values[3]) == "number" and values[3] or nil)
                Theme.setText(row.label, addon.Widgets.display(name) .. (price and "\n" .. price or ""))
                for i, column in ipairs(batchColumnsFor(row)) do
                    -- What was not read has no column: the title says how to read it.
                    Theme.setText(column, values[i] and L[batchColumns[i]] .. "\n" .. values[i] or "")
                    column:SetShown(values[i] ~= false)
                end
            else
                local price = self:priceText(stock.id)
                counts = price and counts .. " · " .. price or counts
                Theme.setText(row.label, addon.Widgets.display(name) .. "\n" .. counts)
            end
        end
    end
    self.mapID = progress.map
    if (progress.state == "cookingPractice" or progress.state == "firstAidStarter") and observed then
        self.mapID = nil
    end
    local zone = destinationName(platform, self.mapID)
    self.destination:SetShown(zone ~= nil)
    if zone then
        Theme.setText(self.destination, L.rewardProfessionSource .. " · " .. zone)
    end
    local canOpen = addon.WorldMap.available(platform)
    -- A step naming an NPC (rank trainer, book or quest giver, the First Aid
    -- vendor and doctor) gets "Mostra sulla mappa" instead of "Apri mappa".
    local rankStep = progress.state == "trainer" or progress.state == "book" or progress.state == "quest"
    -- Coordinates only on an actionable rank step; otherwise the zone alone.
    local source = trainerSource(rankStep and progress.source, self.mapID, progress.trainer)
    self.trainerSource = canOpen and self.mapID and source or nil
    self.trainerMap:SetShown(self.trainerSource ~= nil)
    self.openMap:SetShown(self.mapID ~= nil and canOpen and not self.trainerSource)
end

local function combinedArtisan(unlock)
    local quest = unlock and unlock.source and unlock.source.quest
    if quest ~= 6610 and quest ~= 6607 then
        return
    end
    if unlock.state == "levelUnknown" then
        return L.rewardProfessionCombinedArtisanLevelUnknown
    end
    if unlock.state == "level" then
        return quest == 6610 and L.rewardProfessionCombinedArtisanCookingLocked
            or L.rewardProfessionCombinedArtisanFishingLocked
    end
    if unlock.state == "quest" then
        return quest == 6610 and L.rewardProfessionCombinedArtisanCooking
            or L.rewardProfessionCombinedArtisanFishing
    end
end

function View:presentCombined(result, choice)
    local state, stage = result.state, result.stage
    local message
    if stage then
        local name = addon.NameCatalog.itemName(self.core.platform, stage.raw)
            or L.rewardProfessionCombinedFishNames[stage.raw]
        if state == "verifyRecipe" then
            message = stage.vendor and L.rewardProfessionCombinedRecipe:format(Names.npc(stage.vendor))
                or L.rewardProfessionCombinedRecipeUnknownVendor
            if stage.vendorLocation then
                message = message .. " " .. L[stage.vendorLocation] .. "."
            end
        elseif state == "learn" then
            message = L.rewardProfessionCombinedLearn
        elseif state == "fish" then
            message = L.rewardProfessionCombinedFish:format(addon.Widgets.display(name), L[stage.location])
            if stage.fishingMinimum then
                message = message
                    .. "\n"
                    .. L.rewardProfessionCombinedFishingThresholds:format(
                        stage.fishingMinimum,
                        stage.fishingNoEscape
                    )
            end
        elseif state == "fishingSkill" then
            message = L.rewardProfessionCombinedFishingSkill:format(stage.fishingMinimum)
        elseif state == "fishingUnknown" then
            message = L.rewardProfessionCombinedFishingUnknown
        elseif state == "bridgeCook" then
            message = L.rewardProfessionCombinedBridge:format(addon.Widgets.display(name))
        elseif state == "cook" then
            message = L.rewardProfessionCombinedCook:format(addon.Widgets.display(name))
        else
            message = L.rewardProfessionCombinedStock:format(addon.Widgets.display(name))
        end
        if result.fishingUnlock then
            message = message
                .. "\n"
                .. (combinedArtisan(result.fishingUnlock) or L.rewardProfessionCombinedFishingCap)
        end
        message = message .. "\n" .. L.rewardProfessionCombinedFire
        local facts = {}
        self:addPriceFacts(facts, result.craft, choice)
        self.stepFacts:setFacts(facts)
    elseif state == "cap" then
        message = L.rewardProfessionCombinedCap
        if result.fishingHint then
            message = L[result.fishingHint] .. "\n" .. message
        end
        local artisan = combinedArtisan(result.unlock)
        if artisan then
            message = message .. "\n" .. artisan
        elseif result.unlock.state == "trainer" then
            message = message
                .. "\n"
                .. L.rewardProfessionCombinedTrain:format(Names.npc(result.unlock.trainer))
        elseif result.unlock.book then
            local book = result.unlock.book
            local hint = addon.isInteger(result.bookCount, 1, 100000)
                    and L.rewardProfessionCombinedBookOwned:format(book.item)
                or L.rewardProfessionCombinedBookCheck:format(book.item, Names.npc(book.npc))
            message = message .. "\n" .. hint
        end
        local fishingArtisan = combinedArtisan(result.fishingUnlock)
        if fishingArtisan then
            message = message .. "\n" .. fishingArtisan
        end
    elseif state == "outside" then
        message = L.rewardProfessionCombinedOutside
    elseif state == "unknown" then
        message = L.rewardProfessionCombinedUnknown
    else
        message = L.rewardProfessionCombinedUnavailable
    end
    Theme.setText(self.body, message)
    local unlock = state == "cap" and result.unlock
    if unlock and (unlock.state == "trainer" or unlock.state == "book" or unlock.state == "quest") then
        -- The Cooking rank NPC: "Mostra sulla mappa" with its waypoint.
        self:presentEvidence(
            { map = unlock.map, source = unlock.source, state = unlock.state, trainer = unlock.trainer },
            result.craft
        )
    else
        self:presentEvidence({ map = result.map }, result.craft)
    end
    self.evidence.combined = result
    if stage and (state == "verifyRecipe" or state == "learn") then
        local name = addon.NameCatalog.itemName(self.core.platform, stage.recipe)
            or L.rewardProfessionRecipe:format(Names.recipe(stage.batch.name))
        addon.Widgets.setItem(self.recipeRow, stage.recipe)
        Theme.setText(self.recipeRow.label, addon.Widgets.display(name))
        self.recipeRow:Show()
    end
    self.details:Hide()
    self.materials:Hide()
    self:layout()
end

local function leatherItemIcon(platform, row, item, fallback)
    local api = platform.api
    local texture = platform:read(api.C_Item and api.C_Item.GetItemIconByID or api.GetItemIcon, item)
    row.itemIcon:SetTexture(texture or fallback or professionArt[165])
    row.itemIcon:Show()
    return texture
end

function View:requestLeatherItemIcon(row, item, fallback)
    local platform = self.core.platform
    local texture = leatherItemIcon(platform, row, item, fallback)
    local request = platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID
    if not texture and type(request) == "function" then
        self.previewRequests = self.previewRequests or {}
        if not self.previewRequests[item] then
            self.previewRequests[item] = true
            platform:read(request, item)
        end
    end
end

function View:previewItemInfoUpdated(item)
    if not item then
        return
    end
    if self.routeRequests and self.routeRequests[item] then
        -- Asked once: an item the client does not know keeps its number.
        self.routeRequests[item] = false
        if self.pane:IsVisible() then
            self:refresh(true)
        end
    end
    if item == self.previewItem then
        leatherItemIcon(self.core.platform, self.recipeRow, item)
    end
    local farm = self.farmingPanel
    if not farm or not farm.frame:IsShown() then
        return
    end
    if farm.action:IsShown() and item == farm.action.iconItem then
        leatherItemIcon(self.core.platform, farm.action, item)
        if self.farmingEnabled and self.guidamiChanged then
            self.guidamiChanged()
        end
    end
    for _, row in ipairs(farm.routeRows) do
        if row:IsShown() and row.iconItem == item then
            leatherItemIcon(self.core.platform, row, item, row.spellTexture)
        end
    end
end

-- "Hahrana Ironhide · Feralas", nil when neither is known.
local function learningPlace(platform, npc, map, area)
    local parts = {}
    parts[1] = npc and Names.npc(npc)
    local zone = destinationName(platform, map) or area
    parts[#parts + 1] = zone and addon.Widgets.display(zone)
    return parts[1] and table.concat(parts, " · ") or nil
end

-- Where the recipe of a guided Leatherworking step is learned (list of Facts).
local function leatherLearningFacts(platform, route)
    local recipe, preview, labels = route.recipe, route.preview or {}, L.learningFacts
    local facts = { { labels.how, L.rewardLeatherLearnType[recipe.source] } }
    local place = learningPlace(platform, preview.npc or recipe.npc, preview.map)
    facts[#facts + 1] = place and { labels.place, place }
    if preview.minimum then
        facts[#facts + 1] = { labels.needs, L.rewardLeatherLearnSkill:format(preview.minimum) }
    end
    if recipe.pattern then
        local name = addon.NameCatalog.itemName(platform, recipe.pattern)
        facts[#facts + 1] = { labels.pattern, name and addon.Widgets.display(name) or "#" .. recipe.pattern }
    end
    return facts
end

-- The same in a few words, under the name of a later step.
local function leatherLearningSource(platform, route)
    local recipe, preview = route.recipe, route.preview or {}
    local text = learningPlace(platform, preview.npc or recipe.npc, preview.map)
        or L.rewardLeatherLearnType[recipe.source]
    return preview.minimum and text .. " · " .. L.rewardLeatherLearnSkill:format(preview.minimum) or text
end

function View:presentLeatherPreview(skill, recipes, route)
    local recipe, preview = route.recipe, route.preview
    local platform = self.core.platform
    local learned = recipeLearned(platform, recipes, 165, recipe.id)
    local lines, facts = {}, {}
    if skill.maximum <= route.minimum then
        lines[#lines + 1] = L.rewardLeatherRouteCap:format(skill.maximum)
    end
    if learned ~= true then
        lines[#lines + 1] = learned == false and L.rewardLeatherRouteUnlearned
            or L.rewardLeatherRouteUnobserved
        addGroup(facts, L.rewardLeatherLearnWhere, leatherLearningFacts(platform, route))
    end
    self:presentEvidence({ recipe = { id = recipe.id, name = recipe.name }, skill = skill })
    self.previewItem = preview and preview.item
    addon.Widgets.setItem(self.recipeRow, self.previewItem)
    if self.previewItem then
        self:requestLeatherItemIcon(self.recipeRow, self.previewItem)
    else
        self.recipeRow.itemIcon:SetTexture(professionArt[165])
        self.recipeRow.itemIcon:Show()
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.stepFacts:setFacts(facts)
    self.reagentTitle:Hide()
    self.step:SetShown(#lines > 0)
    self.details:Hide()
    local materials = {}
    for _, reagent in ipairs(preview and preview.materials or {}) do
        local id, quantity = unpack(reagent)
        local name = itemLabel(platform, id)
        materials[#materials + 1] = ("%s ×%d"):format(name, quantity)
    end
    self.materials:SetShown(#materials > 0)
    Theme.setText(
        self.materials,
        #materials > 0 and (L.rewardLeatherPreviewMaterials .. "\n" .. table.concat(materials, " · ")) or ""
    )
    self:layout()
end

local function routeStepName(row)
    return row.disenchant and L.professionRouteDisenchantStep or addon.Widgets.display(Names.recipe(row.name))
end

-- Where the recipe of a route step is learned (list of Facts, with its title).
local function routeLearning(platform, step, place, price)
    local recipe, labels = step.recipe, L.learningFacts
    local facts = {
        { title = L.rewardLeatherLearnWhere },
        { labels.how, L.professionRouteLearnType[recipe.source] },
    }
    local where = place
        and learningPlace(platform, place.npc, place.map, L.professionRoutePlaces[place.place])
    facts[#facts + 1] = where and { labels.place, where }
    if recipe.pattern then
        local pattern = addon.NameCatalog.itemName(platform, recipe.pattern)
        facts[#facts + 1] = pattern and { labels.pattern, addon.Widgets.display(pattern) }
    end
    facts[#facts + 1] = price and { labels.cost, price }
    facts[#facts + 1] = place and place.note and L.professionRouteNotes[place.note] or nil
    return facts
end

-- A step of the leveling routes (ProfessionRoutes): what to craft, the
-- average materials still needed against the bags, where the recipe is
-- learned and the steps that follow.
function View:presentRoute(skill, step, recipes, stock)
    local platform, routes = self.core.platform, addon.ProfessionRoutes
    local inspecting = step.index ~= step.current
    local choice
    step, choice = Choice.routeStep(self.core.prices, skill, step, self.capture, stock)
    self.routeButtons[1]:SetEnabled(step.index > step.current)
    self.routeButtons[2]:SetEnabled(inspecting)
    self.routeButtons[3]:SetEnabled(step.index < step.last)
    Theme.setText(
        self.routeCaption,
        (inspecting and L.rewardLeatherRoutePreview or L.rewardLeatherRouteFollowing):format(
            step.index,
            step.last,
            step.minimum,
            step.target
        )
    )
    local lines, facts, evidence, result = {}, {}, { skill = skill }, nil
    if step.disenchant then
        lines[#lines + 1] = L.professionRouteDisenchant:format(step.target)
    else
        local recipe = step.recipe
        local learned = recipeLearned(platform, recipes, skill.id, recipe.id)
        if learned ~= true and recipe.source ~= "known" then
            local place = routes.learnAt(step, self.capital)
            lines[#lines + 1] = learned == false and L.rewardLeatherRouteUnlearned
                or L.rewardLeatherRouteUnobserved
            addGroup(facts, nil, routeLearning(platform, step, place, self:learningText(recipe)))
            if place and place.map then
                evidence.state, evidence.source = "trainer", place
                evidence.map, evidence.trainer = place.map, place.npc
            end
        end
        result = { recipe = { id = recipe.id, name = recipe.name, item = recipe.item } }
        if step.remaining then
            result.target, result.craftCount, result.estimatedCraftCount = step.finish, step.remaining, true
        end
        result.reagents = {}
        for index, reagent in ipairs(step.materials) do
            local have = stock(reagent[1])
            result.reagents[index] = {
                id = reagent[1],
                need = reagent[2],
                have = addon.isInteger(have, 0, 10000000) and have or nil,
            }
        end
    end
    if skill.maximum <= step.minimum then
        table.insert(lines, 1, L.rewardLeatherRouteCap:format(skill.maximum))
    elseif skill.maximum < step.target then
        lines[#lines + 1] = L.professionRouteRank:format(skill.maximum)
    end
    if not inspecting and step.recipe and not step.advised then
        local live = addon.RewardRecipeMaterials.nextPoints(skill, self.capture, stock, step.recipe.id)
        local other = live and (live.state == "covered" and live.recipe or live.coveredAlternative)
        if other and other.id ~= step.recipe.id then
            lines[#lines + 1] =
                L.professionRouteCovered:format(addon.Widgets.display(Names.recipe(other.name)))
        end
    end
    self:addPlaceFacts(facts, result, skill.id)
    self:addGathererFacts(facts, skill, result)
    self:presentGather(skill, result)
    self:addPriceFacts(facts, step.remaining and result, choice)
    local following = {}
    if choice and choice.steps and choice.steps[2] then
        for index = 2, #choice.steps do
            local row = choice.steps[index]
            -- The same recipe goes on, green from here.
            if #following < 3 and row.recipe.id ~= choice.steps[index - 1].recipe.id then
                following[#following + 1] = {
                    L.professionRouteFrom:format(row.from),
                    addon.Widgets.display(Names.recipe(row.recipe.name)),
                }
            end
        end
    elseif not (choice and choice.steps) or choice.steps[1].to < skill.maximum then
        for _, row in ipairs(routes.following(skill.id, step.index, 3)) do
            following[#following + 1] = { L.professionRouteFrom:format(row.minimum), routeStepName(row) }
        end
    end
    addGroup(facts, L.professionRouteThen, following)
    self:presentEvidence(evidence, result, recipes)
    self.evidence.recipe, self.evidence.steps = step.recipe, choice and choice.steps
    for _, reagent in ipairs(result and result.reagents or {}) do
        self:requestRouteItem(reagent.id)
    end
    Theme.setText(
        self.stepCaption,
        step.disenchant and L.rewardProfessionNextStep or L.rewardCraftBatchDetails
    )
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.stepFacts:setFacts(facts)
    self.step:SetShown(#lines + #facts > 0)
    self.details:Hide()
    self.materials:Hide()
    self:layout()
end

-- Names of materials never seen by the client load on request.
function View:requestRouteItem(item)
    local platform = self.core.platform
    local request = platform.api.C_Item and platform.api.C_Item.RequestLoadItemDataByID
    self.routeRequests = self.routeRequests or {}
    if type(request) == "function" and self.routeRequests[item] == nil then
        if not addon.NameCatalog.itemName(platform, item) then
            self.routeRequests[item] = true
            platform:read(request, item)
        end
    end
end

function View:refreshGuardianSources()
    local core, batch = self.core, self.guardianSources
    local shown = batch ~= nil
        and self.selectedSkill == 165
        and (not self.route or self.route.index == self.route.current)
        and self.owner == core.character
        and self.guild == core.guild
    self.merchantSources:SetShown(shown)
    self.gatheringSources:SetShown(shown)
    if not shown then
        return
    end
    local source = addon.RewardRecipeMaterials.silkenThreadSource(core.platform)
    local lines = {
        L.rewardGuardianMerchant .. " · " .. L[source.context]:format(addon.Widgets.display(source.city)),
        (source.alternative and L.rewardGuardianSilkenThreadAlternative or L.rewardGuardianSilkenThread):format(
            addon.Widgets.display(source.vendorCity),
            Names.npc(source.vendor)
        ),
    }
    local price = source.price
    if price then
        local label = source.observedInGame and L.rewardGuardianMerchantObserved
            or L.rewardGuardianMerchantListed
        lines[#lines + 1] = label:format(price)
        if batch.have ~= nil then
            local missing = math.max(0, batch.need * batch.crafts - batch.have)
            lines[#lines + 1] = L.rewardGuardianMerchantTotal:format(missing, missing * price)
        else
            lines[#lines + 1] = L.rewardGuardianMerchantStockUnknown
        end
    end
    Theme.setText(self.merchantSources, table.concat(lines, "\n"))
    Theme.setText(
        self.gatheringSources,
        L.rewardGuardianGathering .. "\n" .. L.rewardGuardianGatheringOptions
    )
end

function View:openGuardianRecipe()
    if not self.nativeRecipe:IsShown() then
        return
    end
    self:refresh()
    local recipe = self.nativeRecipeID
    local platform = self.core.platform
    local api = platform.api
    local opener = recipe and guardianOpener(platform)
    if not opener then
        return
    end
    local message = L.rewardGuardianNativeCheck
    local combat = platform:read(api.InCombatLockdown)
    if combat ~= false and combat ~= 0 then
        message = L.rewardGuardianNativeCombat
    else
        local trades = api.C_TradeSkillUI
        local info = platform:read(trades.GetRecipeInfo, recipe)
        local profession = platform:read(function()
            local skillLine, _, parent = trades.GetTradeSkillLineForRecipe(recipe)
            return platform:plain(parent) or platform:plain(skillLine)
        end)
        -- The button requires this character's observed recipe. A current
        -- unlearned result takes precedence over that saved observation.
        if
            profession == 165
            and (info == nil or type(info) == "table" and platform:plain(info.learned) == true)
            and not platform:read(trades.IsTradeSkillLinked)
            and not platform:read(trades.IsTradeSkillGuild)
            and not platform:read(trades.IsTradeSkillGuildMember)
            and not platform:read(trades.IsNPCCrafting)
            and platform:read(opener, recipe) == true
        then
            message = nil
        end
    end
    Theme.setText(self.nativeRecipeStatus, message or "")
    self.nativeRecipeStatus:SetShown(message ~= nil)
    self:layout()
end

function View:presentLeatherMaterialPlan(skill, route, recipes, stock)
    local plan = self.materialPlan
    local steps, items =
        addon.RewardRecipeMaterials.leatherworkingPreparation(skill, route.current, plan.selection, stock)
    local platform = self.core.platform
    local known = recipes and recipes[165] and recipes[165].values
    Theme.setText(plan.title, L.rewardLeatherMaterialPlan .. " · " .. skillRank(skill))
    local lines, outcomes = { L.rewardLeatherMaterialPlanHelp }, {}
    for index, step in ipairs(steps) do
        local row = plan.rows[index]
        if not row then
            row = Theme.surface(plan.frame, function(button)
                plan.selection[button.key] = not plan.selection[button.key] or nil
                self:refresh(true)
            end)
            row.label = wrapped(row, "GameFontHighlight", Theme.colors.text, 10)
            plan.rows[index] = row
        end
        row.key = step.key
        local label = L.rewardLeatherPlanInterval:format(Names.recipe(step.name), step.start, step.target)
        if step.selected then
            local statuses = {}
            if step.included then
                statuses[#statuses + 1] = L.rewardLeatherPlanIncluded:format(step.start, step.included)
            elseif step.needsEstimate then
                statuses[#statuses + 1] = L.rewardLeatherPlanLater:format(step.start)
            end
            if step.needsRank then
                statuses[#statuses + 1] =
                    L.rewardLeatherPlanRank:format(math.max(step.start, skill.maximum), step.target)
            end
            if not (known and known[step.recipe]) then
                statuses[#statuses + 1] = L.rewardLeatherPlanRecipeCheck
            end
            local status = table.concat(statuses, " · ")
            outcomes[#outcomes + 1] = label .. " · " .. status
            label = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " .. label .. "\n" .. status
        else
            label = "+ " .. label
        end
        Theme.setText(row.label, label)
        row:Show()
    end
    for index = #steps + 1, #plan.rows do
        plan.rows[index]:Hide()
    end
    if #outcomes > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanSelected
        for _, status in ipairs(outcomes) do
            lines[#lines + 1] = status
        end
    end
    if #items > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanSubtotal
        for _, row in ipairs(items) do
            local name = itemLabel(platform, row.id)
            lines[#lines + 1] = row.have
                    and row.missing
                    and L.rewardLeatherPrepareMaterial:format(name, row.total, row.have, row.missing)
                or L.rewardLeatherPrepareTotal:format(name, row.total)
        end
    elseif #outcomes > 0 then
        lines[#lines + 1] = L.rewardLeatherPlanEmpty
    end
    Theme.setText(plan.summary, table.concat(lines, "\n"))
    self:layout()
end

ui.gatherRequest = gatherRequest
ui.addGroup = addGroup
ui.leatherLearningFacts = leatherLearningFacts
ui.leatherLearningSource = leatherLearningSource
ui.learningPlace = learningPlace
ui.routeLearning = routeLearning
