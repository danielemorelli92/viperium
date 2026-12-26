local _, addon = ...
-- The profession cards of Progressione › Professioni: one line with the next
-- step of each guide.
local L, Theme, Art, Names, Choice = addon.L, addon.Theme, addon.Art, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, cardBand, destinationName, professionArt =
    ui.bagCount, ui.cardBand, ui.destinationName, ui.professionArt
local professionCaptures, setCardRank, skillName, titleStyle =
    ui.professionCaptures, ui.setCardRank, ui.skillName, ui.titleStyle
local wrapped = ui.wrapped

-- Sends the rank steps of a Pesca e Cucina step to the player's city.
local function localUnlocks(step, capital)
    local model = addon.RewardRecipeMaterials
    model.localProgress(step.unlock, 185, capital)
    model.localProgress(step.fishingUnlock, 356, capital)
    return step
end

-- One line per profession card: the next step of its guide, and a chip
-- for guided paths and ready rank-ups. Nothing is asserted beyond the
-- progress model: unknown ranks or routes keep the line empty.
local function nextStepLine(core, profile, faction, level, skill, capital, capture)
    local platform, next = core.platform, L.professionNext
    if skill.id == "combined" then
        local shared = { "gold", L.professionChips.shared }
        -- The overview never reads live stock: the stage comes from ranks and recipes.
        local step = addon.RewardRecipeMaterials.combinedStep(profile, faction, level, function()
            return nil
        end)
        localUnlocks(step, capital)
        -- Only a reading of the recipes can prefer another one.
        local _, other
        if capture then
            _, other = Choice.combined(core, profile, faction, level, capture, function(id)
                return bagCount(platform, id)
            end)
        end
        if other then
            return (other.learn and next.learn or next.craft):format(
                addon.Widgets.display(Names.recipe(other.recipe.name))
            ),
                shared
        end
        local stage = step.stage
        if stage and stage.batch and stage.batch.name then
            return next.craft:format(addon.Widgets.display(Names.recipe(stage.batch.name))), shared
        elseif step.state == "cap" and step.unlock and step.unlock.trainer then
            return next.rank:format(Names.npc(step.unlock.trainer)), shared
        end
        return next.combined, shared
    end
    local progress = addon.RewardRecipeMaterials.localProgress(
        addon.RewardRecipeMaterials.progress(profile, faction, level, skill.id),
        skill.id,
        capital
    )
    local state = progress.state
    local zone = destinationName(platform, progress.map)
    zone = zone and addon.Widgets.display(zone)
    -- A joined pair goes on with gathering while the crafting one waits.
    if skill.gathering and View.pairWaits(nil, skill, progress) then
        local line = nextStepLine(core, profile, faction, level, skill.gathering, capital)
        return line, { "gold", L.professionChips.shared }
    end
    -- The same words for the same thing: a path to 300, or two professions in one.
    local chip = nil
    local craft = (state == "craft" or state == "cookingPractice" or state == "firstAidStarter")
        and Choice.summary(core, skill, faction, profile, progress, capture)
    if progress.route or skill.id == 165 and faction == "Horde" then
        chip = { "gold", L.professionChips.route }
    end
    if skill.gathering or skill.farmingSkinning then
        chip = { "gold", L.professionChips.shared }
    end
    if state == "complete" then
        return next.complete, { "green", L.professionChips.complete }
    elseif state == "disenchant" then
        return next.disenchant, chip
    elseif craft then
        return (craft.learn and next.learn or next.craft):format(
            addon.Widgets.display(Names.recipe(craft.name))
        ),
            chip
    elseif state == "gather" and progress.npc then
        local creature = Names.npc(progress.npc, true)
        return zone and next.gather:format(creature, zone) or creature, chip
    elseif (state == "gatherLevel" or state == "level") and progress.requirement then
        return next.level:format(progress.requirement), chip
    elseif state == "skill" and progress.requirement then
        return next.skill:format(progress.requirement), chip
    elseif (state == "trainer" or state == "book" or state == "quest") and progress.trainer then
        local where = zone and ("%s · %s"):format(Names.npc(progress.trainer), zone)
            or Names.npc(progress.trainer)
        return next.rank:format(where), chip or { "gold", L.professionChips.rank }
    elseif state == "fishingPractice" and zone then
        return next.fish:format(zone), chip
    elseif state == "miningGather" and progress.miningHint then
        return L.homeGatherVeins[progress.miningHint], chip
    end
    local gather = faction == "Horde"
        and (skill.id == 182 or skill.id == 186 or skill.id == 393)
        and addon.GatheringAdvisor.zone(core, skill.id, skill.rank)
    local area = gather and destinationName(platform, gather)
    if area then
        return next.gatherZone:format(addon.Widgets.display(area)), chip
    end
    if addon.isInteger(skill.rank, 0, 65535) and addon.isInteger(skill.maximum, 1, 65535) then
        return skill.rank < skill.maximum and next.raise:format(skill.maximum) or next.cap, chip
    end
    return nil, chip
end

function View:summarizeSkills(skills, profile, faction, level)
    local captures = professionCaptures(self.core.activities, self.core.character)
    for _, skill in ipairs(skills) do
        local ok, line, chip = pcall(
            nextStepLine,
            self.core,
            profile,
            faction,
            level,
            skill,
            self.capital,
            captures and captures[skill.id == "combined" and 185 or skill.id]
        )
        skill.nextLine, skill.chip = ok and line or nil, ok and chip or nil
    end
end

function View:presentSkills(skills)
    local choosing = not self.selectedSkill and #skills > 0
    self.choiceKeys:SetShown(choosing)
    local platform = self.core.platform
    local keyboard = choosing and platform:read(platform.api.InCombatLockdown) == false
    self.choiceKeys:EnableKeyboard(keyboard)
    if keyboard then
        self.choiceKeys:SetPropagateKeyboardInput(true)
    end
    if not choosing or (self.choiceFocus and self.choiceFocus > #skills) then
        self.choiceFocus = nil
    end
    for index, skill in ipairs(skills) do
        local card = self.tabs[index]
        if not card then
            card = Theme.surface(self.content, function(button)
                self.selectedSkill, self.lastOpenedSkill = button.skillID, button.skillID
                self.inspectedStage = nil
                self.materialPlan.selection, self.materialPlan.shown = {}, nil
                self.showRecipe, self.threadUseAuction = nil, nil
                self.scroll:SetVerticalScroll(0)
                self:refresh(true)
            end)
            -- The picture of the profession on top, under its name.
            card.band = addon.PageParts.band(card, self.core, cardBand)
            card.band:SetPoint("TOPLEFT")
            card.band:SetPoint("TOPRIGHT")
            Theme.showOutline(card.band.edges, false)
            Theme.line(card.band.top, "BOTTOM", Theme.colors.frame)
            Theme.outline(card, Theme.colors.panelEdge, 1, 0, "ARTWORK")
            card.tile = Art.iconTile(card.band.top, 40)
            card.tile:SetPoint("LEFT", 14, 0)
            card.icon = card.tile.icon
            card.label =
                titleStyle(wrapped(card.band.top, "GameFontNormalLarge", Theme.colors.goldBright, 66))
            card.label:SetJustifyV("MIDDLE")
            card.chip = Theme.chip(card, "gold", "")
            card.chip:SetPoint("BOTTOMRIGHT", -12, 9)
            card.chip:Hide()
            card.marker = Theme.label(card.band.top, "GameFontNormalLarge", Theme.colors.gold)
            card.marker:SetPoint("TOPRIGHT", -12, -10)
            card.nextStep = Theme.text(card, "meta", Theme.colors.mint)
            card.nextStep:SetWordWrap(false)
            card.focusLine = Theme.rectangle(card, Theme.colors.gold, "OVERLAY")
            card.focusLine:SetPoint("TOPLEFT")
            card.focusLine:SetPoint("BOTTOMLEFT")
            card.focusLine:SetWidth(3)
            card.ranks = {}
            for row = 1, 2 do
                local label = wrapped(card, "GameFontHighlight", Theme.colors.text, 16)
                Theme.font(label, "meta")
                label:SetTextColor(unpack(Theme.colors.secondary))
                local track = Theme.rectangle(card, Theme.hex("#26342D"), "BORDER")
                track:SetHeight(7)
                local fill =
                    Theme.rectangle(card, row == 1 and Theme.colors.gold or Theme.colors.success, "ARTWORK")
                fill:SetPoint("TOPLEFT", track, "TOPLEFT")
                fill:SetHeight(7)
                card.ranks[row] = { label = label, track = track, fill = fill }
            end
            card:SetScript("OnEnter", function(button)
                button.hovered = true
                self:updateChoiceStates()
            end)
            card:SetScript("OnLeave", function(button)
                button.hovered = nil
                self:updateChoiceStates()
            end)
            card:HookScript("OnHide", function(button)
                button.hovered = nil
            end)
            self.tabs[index] = card
        end
        local combined = skill.id == "combined"
        card.skillID = skill.id
        local line = combined and 356 or skill.id
        card.icon:SetTexture(professionArt[line] or 134400)
        card.band:show(Art.professionPicture(line))
        Theme.setText(
            card.label,
            combined and L.rewardProfessionCombinedChoice
                or skill.farmingSkinning and L.farmLeatherworkingCombined
                or skill.gathering and L.professionPairs[skill.id]
                or skillName(skill)
        )
        local gathering = skill.farmingSkinning or skill.gathering
        setCardRank(card.ranks[1], combined and skill.fishing or skill, combined or gathering)
        if combined then
            setCardRank(card.ranks[2], skill.cooking, true)
        elseif gathering then
            setCardRank(card.ranks[2], gathering, true)
        else
            local extra = card.ranks[2]
            extra.label:Hide()
            extra.track:Hide()
            extra.fill:Hide()
        end
        -- The next step and a chip for guided paths (computed in refresh).
        card.nextStep:SetShown(skill.nextLine ~= nil)
        Theme.setText(card.nextStep, skill.nextLine or "")
        card.chip:SetShown(skill.chip ~= nil)
        if skill.chip then
            Theme.setChip(card.chip, skill.chip[1], skill.chip[2])
        end
        card:SetShown(choosing)
    end
    for index = #skills + 1, #self.tabs do
        self.tabs[index].skillID = nil
        self.tabs[index]:Hide()
    end
    self:updateChoiceStates()
end

ui.localUnlocks = localUnlocks
ui.nextStepLine = nextStepLine
