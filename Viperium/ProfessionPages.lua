local _, addon = ...
-- Chooses and draws the page of the selected profession.
local L, Theme, Names, Choice = addon.L, addon.Theme, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, destinationName, farmCacheMatches, farmingAvailable =
    ui.bagCount, ui.destinationName, ui.farmCacheMatches, ui.farmingAvailable
local guardianOpener, hasPrintableAuctionAlternative, itemLabel, localUnlocks =
    ui.guardianOpener, ui.hasPrintableAuctionAlternative, ui.itemLabel, ui.localUnlocks
local materialLines, professionArt, professionCaptures, prominentStep =
    ui.materialLines, ui.professionArt, ui.professionCaptures, ui.prominentStep
local routeLearning, skillName = ui.routeLearning, ui.skillName

local function leatherworkingRow(lines, name, stock)
    if stock and stock.have ~= nil then
        local missing = stock.need - stock.have
        lines[#lines + 1] = missing > 0
                and L.rewardLeatherworkingStockShort:format(name, stock.have, stock.need, missing)
            or L.rewardLeatherworkingStockCovered:format(name, stock.have, stock.need)
    end
end

local function playerClass(platform)
    if type(platform.api.UnitClass) ~= "function" then
        return nil
    end
    return platform:read(function()
        return (select(3, platform.api.UnitClass("player")))
    end)
end

--- Whether a reading that this page waits for is under way: one more
--- computation now would be thrown away in a moment.
function View:settling()
    local core = self.core
    local private, profiles = core.private, core.profiles
    return core.slices:busy("recipes")
        or profiles.due ~= nil and (profiles.due.recipes or profiles.due.professions) ~= nil
        or self.guided == 165
            and private ~= nil
            and private.farmDue ~= nil
            and not core.platform:inCombat()
end

-- The long part of a refresh, the choice of the recipe, for the profession
-- `id`. ProfessionChoice keeps the answer and the refresh finds it.
local function prepare(self, id)
    local core, model = self.core, addon.RewardRecipeMaterials
    local profile = core.profiles:localProfile(core.character)
    local member = core.roster and core.roster.members[core.character]
    local level = member and member.level
    local faction = core.platform:read(core.platform.api.UnitFactionGroup, "player")
    local captures = professionCaptures(core.activities, core.character) or {}
    if id == "combined" then
        Choice.combined(core, profile, faction, level, captures[185], function(item)
            return bagCount(core.platform, item)
        end)
        return
    end
    for _, skill in ipairs(model.skills(profile)) do
        if skill.id == id then
            local progress = model.progress(profile, faction, level, id)
            Choice.summary(core, skill, faction, profile, progress, captures[id])
        end
    end
end

--- A refresh whose long part is spread over frames. `finish` runs after it.
function View:refreshSoon(finish)
    local id = self.guided or self.selectedSkill
    self.core.slices:run("professions", function()
        -- After a long one, once more: something may have changed since.
        local computed = Choice.computed
        prepare(self, id)
        if Choice.computed ~= computed then
            prepare(self, id)
        end
    end, function()
        if self.owner ~= self.core.character or self.guild ~= self.core.guild then
            return
        end
        local quiet = self.quiet
        -- false: at once, and without laying out a page that is not shown.
        self.quiet = nil
        if self.fresh and not self.pane:IsVisible() then
            self.quiet = false
        end
        Choice.counted = true
        local ok, problem = pcall(self.refresh, self)
        Choice.counted = nil
        self.quiet = quiet
        if not ok then
            error(problem, 0)
        end
        if finish then
            finish()
        end
    end)
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    local profile = core.profiles:localProfile(owner)
    local professions, recipes = profile and profile.professions, profile and profile.recipes
    local bags = core.upgrades.bagRevision or 0
    local localMap = self.selectedSkill == 165 and core.farmLocalMap or nil
    local record = self.selectedSkill == 165
            and core.private
            and type(core.private.record) == "function"
            and core.private:record()
        or nil
    local inventory = record and record.farmInventory
    local pending = record and record.farmPending or {}
    local withdrawal = record
            and type(core.private.farmWithdrawal) == "function"
            and core.private:farmWithdrawal(record)
        or nil
    local activities = core.activities
    local captured = professionCaptures(activities, owner)
    local priorCapture = captured and captured[self.selectedSkill]
    local capital = addon.RewardRecipeMaterials.preferredCapital(core.platform)
    local member = core.roster and core.roster.members[owner]
    local level = member and member.level
    if self.owner ~= owner or self.guild ~= core.guild then
        self.showRecipe, self.selectedSkill, self.combined = nil, nil, nil
        self.lastOpenedSkill, self.choiceFocus = nil, nil
        self.inspectedStage = nil
        self.materialPlan.selection, self.materialPlan.shown = {}, nil
        self.threadUseAuction = nil
        self.guidamiStarted, self.lastGuided, self.guidamiState = nil, nil, nil
        self:setGuidamiActive(false)
        self.farmMetrics = nil
    end
    if
        not force
        and self.fresh
        and self.owner == owner
        and self.guild == core.guild
        and self.skill == professions
        and self.recipes == recipes
        and self.bags == bags
        and self.farmLocalMap == localMap
        and farmCacheMatches(self, record)
        and self.farmWithdrawal == withdrawal
        and self.level == level
        and self.capture == priorCapture
        and self.capital == capital
        and self.priceRevision == (core.prices and core.prices.revision)
        and self.learningRevision == (core.private and core.private.learningRevision)
    then
        if self.farmMetrics and self.farmDiagnostic and self.farmingEnabled then
            self.farmMetrics.hits = self.farmMetrics.hits + 1
        end
        if self.layoutDue and self.quiet ~= false then
            self:layout()
        end
        return
    end
    -- On the screen: the page stays as it is until the new one is ready.
    if not force and self.quiet and self.fresh and self.owner == owner and self.guild == core.guild then
        if self.selectedSkill and not self:settling() and not core.slices:busy("professions") then
            self:refreshSoon()
        end
        if self.selectedSkill then
            return
        end
    end
    self.fresh, self.owner, self.guild, self.skill, self.recipes, self.bags =
        true, owner, core.guild, professions, recipes, bags
    self.level, self.farmLocalMap, self.capital = level, localMap, capital
    self.learningRevision = core.private and core.private.learningRevision
    self.priceRevision = core.prices and core.prices.revision
    self.farmBags, self.farmBank, self.farmMail =
        inventory and inventory.bags, inventory and inventory.bank, inventory and inventory.mailbox
    self.farmBagsPending, self.farmBankPending, self.farmMailPending =
        pending.bags == true, pending.bank == true, pending.mailbox == true
    self.farmWithdrawal = withdrawal
    self.legacyGuide:Show()
    self.guideToggle:Hide()
    self.previewItem = nil
    self.nativeRecipeID = nil
    self.nativeRecipe:Hide()
    self.nativeRecipeStatus:Hide()
    self.guardianSources = nil
    self:refreshGuardianSources()
    self.threadHint = nil
    self.stepFacts:setFacts({})
    self.threadChoice:Hide()
    if not core:verified() then
        self.farmDiagnostic = nil
        self:closeFarmingMap()
        if self.farmingPanel then
            self.farmingPanel.frame:Hide()
        end
        Theme.setText(self.body, L.unavailable)
        self.skills, self.combined, self.selectedSkill = nil, nil, nil
        self.guide:Hide()
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        Theme.setText(self.choiceMessage, L.unavailable)
        self.choiceMessage:Show()
        self.learning:show(nil, professionArt)
        self:presentSkills({})
        self:presentEvidence({})
        self.details:Hide()
        self.materials:Hide()
        self:layout()
        return
    end
    local platform = core.platform
    local model = addon.RewardRecipeMaterials
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    -- The local profile already merges partial observations by character.
    local skills = model.skills(profile)
    local cooking, fishing, leatherworking, skinning
    for index, skill in ipairs(skills) do
        if skill.id == 185 then
            cooking = index
        elseif skill.id == 356 then
            fishing = index
        elseif skill.id == 165 then
            leatherworking = skill
        elseif skill.id == 393 then
            skinning = index
        end
    end
    local previous = self.selectedSkill
    -- With Cooking complete, Fishing goes on alone.
    if cooking and fishing and not (addon.isInteger(skills[cooking].rank, 300, 100000)) then
        skills[cooking] = { id = "combined", cooking = skills[cooking], fishing = skills[fishing] }
        table.remove(skills, fishing)
        if previous == 185 or previous == 356 then
            previous = "combined"
        end
    elseif previous == "combined" then
        previous = fishing and 356 or cooking and 185
    end
    if skinning and farmingAvailable(leatherworking, faction) then
        -- Look up the live index after any Cooking/Fishing replacement.
        for index, skill in ipairs(skills) do
            if skill.id == 393 then
                skinning = index
            end
        end
        local combined = {}
        for key, value in pairs(leatherworking) do
            combined[key] = value
        end
        combined.farmingSkinning = skills[skinning]
        for index, skill in ipairs(skills) do
            if skill == leatherworking then
                skills[index] = combined
            end
        end
        table.remove(skills, skinning)
        if previous == 393 then
            previous = 165
        end
    end
    addon.ProfessionPairs.join(skills, faction)
    previous = self:joinedSkill(skills, previous)
    self.skills = skills
    if not previous then
        self:summarizeSkills(skills, profile, faction, level)
    end
    local selected
    for _, skill in ipairs(skills) do
        if skill.id == previous then
            selected = skill
            break
        end
    end
    self.selectedSkill = selected and selected.id
    self:keepGuided(skills)
    self.combined = self.selectedSkill == "combined"
    self.capture = captured and captured[self.selectedSkill]
    if not self.capture or type(self.capture.recipes) ~= "table" then
        self.threadUseAuction = nil
    end
    self:presentSkills(skills)
    self.guide:SetShown(selected ~= nil and not self.materialPlan.shown)
    local missing = not selected
            and addon.ProfessionLearning.missing(
                -- A character without professions has no saved reading yet.
                professions or addon.ProfileReader.professions(core.platform, 0, nil, true),
                playerClass(core.platform),
                capital
            )
        or nil
    local learning = self.learning:show(missing, professionArt)
    self.choiceMessage:SetShown(#skills == 0 and not learning)
    if not selected then
        self.farmDiagnostic = nil
        self:closeFarmingMap()
        if self.farmingPanel then
            self.farmingPanel.frame:Hide()
        end
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        Theme.setText(self.choiceMessage, L.rewardProfessionNone)
        self:layout()
        return
    end
    self:presentBanner(selected)
    if farmingAvailable(selected, faction) then
        self.materialPlan.shown = nil
        self.materialPlan.frame:Hide()
        self:presentFarming(selected, faction, level, record, withdrawal)
        return
    end
    self:closeFarmingMap()
    if self.farmingPanel then
        self.farmingPanel.frame:Hide()
    end
    self.evidence = nil
    self:presentPath(selected, profile, faction, level, captured)
    self:presentGuidami(selected, profile, faction, level)
end

-- The page of a profession without the guided Leatherworking batch.
function View:presentPath(selected, profile, faction, level, captured)
    local core, platform, model = self.core, self.core.platform, addon.RewardRecipeMaterials
    self.gather:Hide()
    local recipes = profile and profile.recipes
    local function bagStock(id)
        return bagCount(platform, id)
    end
    local route = model.leatherworkingRoute(selected, faction, self.inspectedStage)
    self.route = route
    self.routeNav:SetShown(route ~= nil)
    self.openMaterialPlan:SetShown(route ~= nil and selected.rank < 300)
    self.materialPlan.shown = route ~= nil and self.materialPlan.shown
    self.materialPlan.frame:SetShown(self.materialPlan.shown == true)
    self.guide:SetShown(not self.materialPlan.shown)
    if self.materialPlan.shown then
        self:presentLeatherMaterialPlan(selected, route, recipes, bagStock)
        return
    end
    if route then
        self.routeButtons[1]:SetEnabled(route.index > route.current)
        self.routeButtons[2]:SetEnabled(self.inspectedStage ~= nil)
        self.routeButtons[3]:SetEnabled(route.index < route.last)
        Theme.setText(
            self.routeCaption,
            (self.inspectedStage and L.rewardLeatherRoutePreview or L.rewardLeatherRouteFollowing):format(
                route.index,
                route.last,
                route.minimum,
                route.target
            )
        )
        if self.inspectedStage and route.index ~= route.current then
            self:presentLeatherPreview(selected, recipes, route)
            return
        end
    end
    local nextPoints, choice
    if self.combined then
        local step
        step, nextPoints, choice =
            Choice.combined(core, profile, faction, level, captured and captured[185], bagStock)
        if not nextPoints then
            if faction == "Horde" then
                self:presentGather(selected.fishing or selected)
            end
            self:presentCombined(localUnlocks(step, self.capital), choice)
            return
        end
        -- Another recipe than the fish one: the rest is the page of Cooking.
        selected = selected.cooking
    end
    local routes = addon.ProfessionRoutes
    local routeStep = routes
        and selected.rank ~= selected.maximum
        and routes.step(selected, faction, self.inspectedStage)
    if routeStep then
        self.route = routeStep
        self.routeNav:Show()
        self:presentRoute(selected, routeStep, recipes, bagStock)
        return
    end
    local progress =
        model.localProgress(model.progress(profile, faction, level, selected.id), selected.id, self.capital)
    local lines, facts = {}, {}
    local belowCap = selected
        and progress.state ~= "miningUnknown"
        and progress.state ~= "observationUnknown"
        and selected.rank < selected.maximum
    if belowCap and not nextPoints and selected.id ~= 186 and selected.id ~= 393 then
        nextPoints, choice = Choice.nextPoints(core.prices, selected, self.capture, bagStock, progress.recipe)
        nextPoints = model.savedGuardianBatch(selected, progress, recipes, nextPoints, bagStock) or nextPoints
    end
    local observed = nextPoints and nextPoints.recipe
    local learned = recipes and recipes[165] and recipes[165].values
    local displayed = observed or progress.recipe
    if
        displayed
        and displayed.id == 7156
        and (observed or learned and learned[displayed.id])
        and guardianOpener(platform)
    then
        self.nativeRecipeID = displayed.id
        self.nativeRecipe:Show()
    end
    if faction == "Horde" and nextPoints and nextPoints.craftCount and nextPoints.recipe.id == 7156 then
        for _, reagent in ipairs(nextPoints.reagents or {}) do
            if reagent.id == 4291 then
                self.guardianSources =
                    { have = reagent.have, need = reagent.need, crafts = nextPoints.craftCount }
                self:refreshGuardianSources()
                break
            end
        end
    end
    -- Below the cap a verified craft or shortage is actionable; at the cap
    -- show only rank unlock information, never craft or material advice.
    local state = nextPoints and nextPoints.state
    local rankAction = progress.state ~= "unsupported"
    if not selected then
        lines[#lines + 1] = L.rewardProfessionNone
    elseif progress.state == "miningGather" then
        lines[#lines + 1] = L[progress.miningHint]
    elseif progress.state == "miningUnknown" then
        lines[#lines + 1] = L.rewardMiningUnknown
    elseif state == "learn" then
        local learn, place = nextPoints.learn, nextPoints.place
        lines[1] = L.farmLearnRecipe:format(addon.Widgets.display(Names.recipe(learn.name)))
        facts = routeLearning(platform, { recipe = learn }, place, self:learningText(learn))
        progress = {
            skill = selected,
            state = "trainer",
            source = place,
            map = place and place.map,
            trainer = place and place.npc,
        }
    elseif
        selected.id == 129
        and selected.rank == 225
        and selected.maximum == 300
        and nextPoints
        and nextPoints.craftCount
        and nextPoints.recipe.id == 10840
    then
        local reagent = nextPoints.reagents[1]
        local count = nextPoints.craftCount
        local cloth = addon.NameCatalog.itemName(platform, reagent.id) or L.rewardFirstAidMageweaveCloth
        cloth = addon.Widgets.display(cloth)
        if reagent.have == nil then
            lines[1] = L.rewardFirstAidVerifyCloth:format(cloth)
        elseif reagent.have < reagent.need * count then
            lines[1] = L.rewardFirstAidGetCloth:format(reagent.need * count - reagent.have, cloth)
        else
            lines[1] =
                L.farmCraftAction:format(count, addon.Widgets.display(Names.recipe(nextPoints.recipe.name)))
        end
    elseif state == "savedBatch" then
        lines[#lines + 1] = L.rewardGuardianSavedBatch
    elseif state == "covered" then
        if not nextPoints.orangeBatch or prominentStep[self.selectedSkill] then
            lines[#lines + 1] = L.rewardProfessionStretchCovered:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        end
    elseif state == "short" then
        if not nextPoints.orangeBatch or prominentStep[self.selectedSkill] then
            lines[#lines + 1] = L.rewardProfessionStretchShort:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        end

        if nextPoints.coveredAlternative then
            lines[#lines + 1] = L.rewardProfessionCoveredAlternative:format(
                addon.Widgets.display(Names.recipe(nextPoints.coveredAlternative.name))
            )
        end
        local _, _, materials = model.mediumKitSources(nextPoints, profile, faction, level)
        if not self.guardianSources and materials and #materials > 0 then
            self.threadHint = {
                lines = lines,
                index = #lines + 1,
                materials = materials,
            }
            lines[#lines + 1] = materialLines(self, materials)
            if hasPrintableAuctionAlternative(materials) then
                self.threadChoice:Show()
            else
                self.threadHint = nil
                self.threadChoice:Hide()
            end
        end
        if (not materials or #materials == 0) and progress.state == "craft" and selected.id ~= 165 then
            local ids = {}
            for id in pairs(nextPoints.shortages) do
                ids[#ids + 1] = id
            end
            table.sort(ids)
            for _, id in ipairs(ids) do
                lines[#lines + 1] =
                    L.rewardMaterialSourceUnknown:format(itemLabel(platform, id), nextPoints.shortages[id])
            end
        end
    elseif progress.state == "firstAidStarter" then
        local recipe = progress.recipe
        lines[#lines + 1] = L.rewardProfessionCheckCraft:format(
            skillName(selected),
            addon.Widgets.display(Names.recipe(recipe.name))
        )
        lines[#lines + 1] = recipe.cloth
                and L.rewardFirstAidBandageReagent:format(recipe.clothCount, Names.item(recipe.cloth))
            or L.rewardFirstAidLinenReagents
        local group = recipes and recipes[selected.id]
        local bandageLearned = group and group.values and group.values[recipe.id]
        local bandageObserved = nextPoints and nextPoints.recipe and nextPoints.recipe.id == recipe.id
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
        elseif state == "gated" then
            lines[#lines + 1] = L.rewardProfessionStretchGated
        end
        if not bandageLearned and not bandageObserved then
            lines[#lines + 1] = recipe.pattern
                    and L.rewardFirstAidBandageManual:format(recipe.pattern, Names.npc(progress.trainer))
                or L.rewardFirstAidLinenTrainer
        end
    elseif progress.state == "fishingPractice" then
        lines[#lines + 1] = L.rewardFishingArtisanPractice
    elseif progress.state == "cookingPractice" then
        local recipe = progress.recipe
        lines[#lines + 1] = L.rewardProfessionCheckCraft:format(
            skillName(selected),
            addon.Widgets.display(Names.recipe(recipe.name))
        )
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
        elseif state == "gated" then
            lines[#lines + 1] = L.rewardProfessionStretchGated
        end
        if
            recipe.sourceHint and not (nextPoints and nextPoints.recipe and nextPoints.recipe.id == recipe.id)
        then
            lines[#lines + 1] = L[recipe.sourceHint]
        end
        local ingredients = {}
        for _, id in ipairs(recipe.reagents) do
            local name = addon.NameCatalog.itemName(platform, id) or L.rewardCookingPracticeItems[id]
            ingredients[#ingredients + 1] =
                L.rewardCookingPracticeMaterial:format(addon.Widgets.display(name))
        end
        lines[#lines + 1] = L.rewardCookingPracticeReagents:format(table.concat(ingredients, ", "))
    elseif progress.state == "gather" then
        if progress.npc then
            local zone = destinationName(platform, progress.map)
            if selected.rank >= 295 then
                lines[#lines + 1] = L.rewardSkinningFinal:format(Names.npc(progress.npc, true), zone)
            else
                lines[#lines + 1] = L.rewardSkinningTarget:format(
                    Names.npc(progress.npc, true),
                    zone,
                    progress.minimumLevel,
                    progress.maximumLevel
                )
            end
        else
            lines[#lines + 1] = L.rewardSkinningStart
        end
    elseif progress.state == "craft" then
        if state == "unknown" then
            lines[#lines + 1] = L.rewardProfessionStretchUnknown
            lines[#lines + 1] = L.rewardProfessionVerifyBags:format(
                addon.Widgets.display(Names.recipe(nextPoints.recipe.name))
            )
        else
            if state == "gated" then
                lines[#lines + 1] = L.rewardProfessionStretchGated
            end
            local recipe = progress.recipe
            local name = addon.Widgets.display(Names.recipe(recipe.name))
            lines[#lines + 1] = L.rewardProfessionCheckCraft:format(skillName(selected), name)
            if recipe.source == "trainer" then
                lines[#lines + 1] = progress.trainer
                        and L.rewardProfessionCheckCraftAtTrainer:format(Names.npc(progress.trainer))
                    or L.rewardProfessionCheckCraftTrainer
            elseif recipe.pattern then
                local source = recipe.source == "vendor" and L.rewardProfessionPatternVendor
                    or L.rewardProfessionPatternDrop
                local pattern = addon.NameCatalog.itemName(platform, recipe.pattern)
                pattern = pattern and addon.Widgets.display(pattern) or L.rewardProfessionPattern:format(name)
                lines[#lines + 1] = source:format(pattern, Names.npc(recipe.npc))
            end
            if state == "uncaptured" and model.canReadCrafts(platform, selected.id) then
                lines[#lines + 1] = L.rewardProfessionAcquireData
            end
        end
    elseif progress.state == "book" then
        local source = progress.book
        local zone = destinationName(platform, progress.map)
        local title = addon.NameCatalog.itemName(platform, source.item) or Names.item(source.title)
        lines[#lines + 1] = zone
                and L.rewardProfessionBookZone:format(
                    addon.Widgets.display(title),
                    Names.npc(source.npc),
                    addon.Widgets.display(zone)
                )
            or L.rewardProfessionBook:format(addon.Widgets.display(title), Names.npc(source.npc))
    elseif progress.state == "quest" then
        local source = progress.source
        local zone = destinationName(platform, progress.map)
        local title = addon.NameCatalog.questName(platform, source.quest)
            or Names.quest(source.quest, source.title)
        lines[#lines + 1] = zone
                and L.rewardProfessionQuestZone:format(
                    Names.npc(source.npc),
                    addon.Widgets.display(zone),
                    addon.Widgets.display(title)
                )
            or L.rewardProfessionQuest:format(Names.npc(source.npc), addon.Widgets.display(title))
    elseif progress.state == "trainer" then
        local zone = destinationName(platform, progress.map)
        lines[#lines + 1] = zone
                and L.rewardProfessionTrainerZone:format(
                    Names.npc(progress.trainer),
                    addon.Widgets.display(zone)
                )
            or L.rewardProfessionTrainer:format(Names.npc(progress.trainer))
    elseif rankAction or not belowCap then
        local status = L.rewardProfessionProgressState[progress.state]
        lines[#lines + 1] = progress.requirement and status:format(progress.requirement) or status
    elseif state == "unknown" then
        lines[#lines + 1] = L.rewardProfessionStretchUnknown
    elseif state == "gated" then
        lines[#lines + 1] = L.rewardProfessionStretchGated
    elseif state == "uncaptured" and model.canReadCrafts(platform, selected.id) then
        lines[#lines + 1] = L.rewardOpenProfession:format(skillName(selected))
    elseif not progress.fishingHint then
        lines[#lines + 1] = L.rewardProfessionStretchUnconfirmed
    end
    if progress.fishingHint then
        table.insert(lines, 1, L[progress.fishingHint])
    end
    -- Below the cap, Herbalism and Mining past the Copper/Tin hints get the
    -- representative gathering zone for their rank.
    local gatherZone, names, other
    if
        faction == "Horde"
        and belowCap
        and (selected.id == 182 or (selected.id == 186 and progress.state ~= "miningGather"))
    then
        gatherZone, names, other = addon.GatheringAdvisor.zone(core, selected.id, selected.rank)
    end
    local gatherName = gatherZone and destinationName(platform, gatherZone)
    if gatherName then
        table.insert(lines, 1, L.activityGather:format(addon.Widgets.display(gatherName)))
        local otherName = destinationName(platform, other)
        if names and otherName then
            for index, name in ipairs(names) do
                names[index] = addon.Widgets.display(name)
            end
            table.insert(
                lines,
                2,
                L.gatherLookFor:format(table.concat(names, ", "), addon.Widgets.display(otherName))
            )
        end
    end
    if gatherName and progress.state ~= "trainer" then
        -- Until the next rank is within reach the map opens where to gather.
        progress = { skill = progress.skill, state = "gather", map = gatherZone }
    end
    self:presentEvidence(progress, nextPoints, recipes)
    if self.batch and not prominentStep[self.selectedSkill] and (state == "covered" or state == "short") then
        lines[1] = ""
    end
    local stock = not self.batch and nextPoints and nextPoints.leatherworkingStock
    if stock and (state == "covered" or state == "short") then
        leatherworkingRow(lines, itemLabel(platform, 4304), stock.thick)
        leatherworkingRow(lines, itemLabel(platform, 4291), stock.silken)
        if
            state == "short"
            and nextPoints.shortages[4304]
            and model.thickLeatherFeralas(profile, faction, level)
        then
            lines[#lines + 1] = L.rewardLeatherworkingThickFeralas
        end
    end
    if nextPoints and nextPoints.fire then
        lines[#lines + 1] = L.professionNeedsFire
    end
    if state ~= "learn" then
        self:addPlaceFacts(facts, nextPoints, selected.id)
    end
    self:addGathererFacts(facts, selected, nextPoints, self:pairWaits(selected, progress))
    if faction == "Horde" then
        self:presentGather(selected, state ~= "learn" and nextPoints, progress.state == "gather")
    end
    self:addPriceFacts(facts, nextPoints, choice)
    self.stepFacts:setFacts(facts)
    local detailsText = table.concat(lines, "\n"):gsub("^\n+", "")
    Theme.setText(self.body, detailsText)
    self.step:SetShown(not self.batch or detailsText ~= "" or #facts > 0)
    local smithSelected = belowCap and selected.id == 164
    self.details:SetShown(smithSelected == true)
    self.materials:SetShown(smithSelected == true and self.showRecipe == true)
    Theme.setText(
        self.details,
        self.showRecipe and L.rewardProfessionHideMaterials or L.rewardProfessionMaterialCheck
    )
    if not smithSelected or not self.showRecipe then
        self:layout()
        return
    end
    local result = model.blacksmith(profile, platform)
    lines = { L.rewardRecipeExample, L.rewardRecipeState[result.recipeState] }
    for _, item in ipairs(result.materials) do
        local name = L.rewardMaterialNames[item.itemID]
        local detail = item.state == "missing" and L.rewardMaterialShort:format(item.missing)
            or L.rewardMaterialState[item.state]
        lines[#lines + 1] = L.rewardMaterialLine:format(name, item.required, detail)
    end
    local hint = result.hint
    if hint then
        lines[#lines + 1] = hint.action and L[hint.action]:format(addon.Widgets.display(hint.name))
            or L[hint.reason]
    elseif result.materialsState == "known" and not result.requirementsMet then
        lines[#lines + 1] = L.rewardCraftRequirementsUnknown
    end
    Theme.setText(self.materials, table.concat(lines, "\n"))
    self:layout()
end
