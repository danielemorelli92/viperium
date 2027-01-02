local _, addon = ...
-- The cards of Professioni › Le mie professioni, on the picture of each: the
-- ranks and one line with the next step of its guide; and how one is chosen,
-- with the mouse, the keys or from another page.
local L, Theme, Art, Names, Choice = addon.L, addon.Theme, addon.Art, addon.GameNames, addon.ProfessionChoice
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, professionCaptures, recipeLabel =
    ui.destinationName, ui.professionCaptures, ui.recipeLabel
local skillName, wrapped = ui.skillName, ui.wrapped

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
            _, other = Choice.combined(core, profile, faction, level, capture, Choice.bagStock(platform))
        end
        if other then
            return (other.learn and next.learn or next.craft):format(recipeLabel(other.recipe)), shared
        end
        local stage = step.stage
        if stage and stage.batch and stage.batch.name then
            return next.craft:format(recipeLabel(stage.batch)), shared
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
        return (craft.learn and next.learn or next.craft):format(recipeLabel(craft)), chip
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

-- The line and the chip of every card, by profession. Apart from the rows,
-- which are those of the saved profile.
function View:summarizeSkills(skills, profile, faction, level)
    local captures = professionCaptures(self.core.activities, self.core.character)
    self.nextSteps = {}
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
        local fresh = addon.SpecializationNotice.fresh(self.core, addon.Specializations.professions(skill))
        if fresh then
            chip = { "gold", L.professionChips.specialization }
        end
        self.nextSteps[skill.id] = ok and { line = line, chip = chip, fresh = fresh } or nil
    end
end

function View.cardName(skill)
    return skill.id == "combined" and L.rewardProfessionCombinedChoice
        or skill.farmingSkinning and L.farmLeatherworkingCombined
        or skill.gathering and L.professionPairs[skill.id]
        or skillName(skill)
end

-- A serif gold title.
local function titleStyle(label)
    Theme.font(label, "panel")
    label:SetTextColor(unpack(Theme.colors.goldTitle))
    return label
end

-- One of the two ranks at the foot of a card: its text and its bar.
local function newRank(top, first)
    local label = wrapped(top, "GameFontHighlight", Theme.colors.text, 14)
    Theme.font(label, "meta")
    label:SetTextColor(unpack(Theme.colors.text))
    if label.SetShadowOffset then
        label:SetShadowColor(0, 0, 0, 1)
        label:SetShadowOffset(0, -1)
    end
    local track = Theme.rectangle(top, Theme.hex("#26342D"), "BORDER")
    track:SetHeight(7)
    local fill = Theme.rectangle(top, first and Theme.colors.gold or Theme.colors.success, "ARTWORK")
    fill:SetPoint("TOPLEFT", track, "TOPLEFT")
    fill:SetHeight(7)
    return { label = label, track = track, fill = fill }
end

-- The picture of the profession fills the card; the texts stand at its foot,
-- where it is darker.
local function newCard(view)
    local card = Theme.surface(view.content, function(button)
        view:openSkill(button.skillID)
    end)
    Theme.roundSurface(card)
    card.band = addon.PageParts.band(card, view.core, 10, 0.34)
    card.band:SetAllPoints()
    local top = card.band.top
    Theme.setOutline(card.band.edges, Theme.colors.divider)
    card.label = titleStyle(wrapped(top, "GameFontNormalLarge", Theme.colors.goldBright, 14))
    Theme.font(card.label, "bar")
    card.label:SetWordWrap(false)
    card.chip = Theme.chip(top, "gold", "")
    card.chip:SetPoint("TOPRIGHT", -12, -12)
    card.chip:Hide()
    card.marker = Theme.label(top, "GameFontNormalLarge", Theme.colors.gold)
    card.marker:SetPoint("TOPLEFT", 14, -12)
    card.nextStep = Theme.text(top, "meta", Theme.colors.text)
    card.nextStep:SetWordWrap(false)
    card.focusLine = Theme.rectangle(top, Theme.colors.gold, "OVERLAY")
    Theme.sideMark(card.focusLine, top)
    card.focusLine:SetWidth(3)
    card.ranks = { newRank(top, true), newRank(top, false) }
    card:SetScript("OnEnter", function(button)
        button.hovered = true
        view:updateChoiceStates()
    end)
    card:SetScript("OnLeave", function(button)
        button.hovered = nil
        view:updateChoiceStates()
    end)
    card:HookScript("OnHide", function(button)
        button.hovered = nil
    end)
    return card
end

function View.skillRank(skill)
    return addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
            and ("%d/%d"):format(skill.rank, skill.maximum)
        or L.rewardProfessionSkillUnknown
end

local function setCardRank(rank, profession, named)
    local text = View.skillRank(profession)
    Theme.setText(rank.label, named and ("%s · %s"):format(skillName(profession), text) or text)
    rank.fraction = text ~= L.rewardProfessionSkillUnknown and profession.rank / profession.maximum or nil
    rank.label:Show()
    rank.track:SetShown(rank.fraction ~= nil)
    rank.fill:SetShown(rank.fraction ~= nil and rank.fraction > 0)
end

-- Name, picture, ranks and next step of a profession, or of two joined ones.
local function fillCard(card, skill, step)
    local combined = skill.id == "combined"
    card.skillID = skill.id
    card.band:show(Art.professionPicture(combined and 356 or skill.id))
    Theme.setText(card.label, View.cardName(skill))
    local other = combined and skill.cooking or skill.farmingSkinning or skill.gathering
    setCardRank(card.ranks[1], combined and skill.fishing or skill, other)
    if other then
        setCardRank(card.ranks[2], other, true)
    else
        local extra = card.ranks[2]
        extra.label:Hide()
        extra.track:Hide()
        extra.fill:Hide()
    end
    card.nextStep:SetShown(step.line ~= nil)
    Theme.setText(card.nextStep, step.line or "")
    card.chip:SetShown(step.chip ~= nil)
    if step.chip then
        Theme.setChip(card.chip, step.chip[1], step.chip[2])
    end
end

function View:updateChoiceStates()
    for i, card in ipairs(self.tabs) do
        local focused = i == self.choiceFocus or card.hovered == true
        local lastOpened = card.skillID ~= nil and card.skillID == self.lastOpenedSkill
        card.marker:SetShown(focused or lastOpened)
        Theme.setText(card.marker, focused and "›" or "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t")
        card.focusLine:SetShown(focused)
    end
end

--- The cards to choose from; with a profession open they are only made ready.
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
    local steps = self.nextSteps or {}
    for index, skill in ipairs(skills) do
        local card = self.tabs[index] or newCard(self)
        self.tabs[index] = card
        local step = steps[skill.id] or {}
        fillCard(card, skill, step)
        addon.SpecializationNotice.blink(card, step.fresh == true)
        card:SetShown(choosing)
    end
    for index = #skills + 1, #self.tabs do
        self.tabs[index].skillID = nil
        self.tabs[index]:Hide()
    end
    self:updateChoiceStates()
    -- The bar shows the path only inside a guide.
    if self.told ~= self.selectedSkill then
        self.told = self.selectedSkill
        if self.onTab then
            self.onTab()
        end
    end
    if self.onSkills then
        self.onSkills()
    end
end

function View:chooseByKey(key)
    local platform = self.core.platform
    local api = platform.api
    if platform:read(api.InCombatLockdown) ~= false then
        return
    end
    local keys = self.choiceKeys
    keys:SetPropagateKeyboardInput(true)
    if platform:read(api.GetCurrentKeyBoardFocus) then
        return
    end
    local count = #(self.skills or {})
    local index = self.choiceFocus
    if key == "TAB" and count > 0 then
        keys:SetPropagateKeyboardInput(false)
        local reverse = platform:read(api.IsShiftKeyDown)
        index = index and ((index - 1 + (reverse and -1 or 1)) % count + 1) or (reverse and count or 1)
        self.choiceFocus = index
        self:updateChoiceStates()
        local card = self.tabs[index]
        local top = self.scroll:GetVerticalScroll()
        local height = self.scroll:GetHeight()
        if card.top < top or card.bottom > top + height then
            self.scroll:SetVerticalScroll(math.min(card.top, math.max(0, card.bottom - height)))
        end
    elseif (key == "ENTER" or key == "NUMPADENTER") and index and self.tabs[index]:IsShown() then
        keys:SetPropagateKeyboardInput(false)
        self.tabs[index]:Click()
    end
end

-- Shows one guide from its top, or the cards without an id.
function View:openSkill(id)
    self.chapter = nil
    if self.specialization then
        self.specialization:forget()
    end
    self.selectedSkill, self.lastOpenedSkill = id, id or self.lastOpenedSkill
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

--- Back from a guide to the cards of the professions.
function View:showCards()
    self:openSkill(nil)
end

-- Opens the guide of one profession, as Home profession tiles do; `path` is the
-- specialization to open in it, or true for its chapter.
function View:showSkill(id, path)
    if not addon.isInteger(id, 1, 100000) then
        return
    end
    if self.owner ~= self.core.character or self.guild ~= self.core.guild then
        -- A first refresh resets the selection for a new character.
        self:refresh(true)
    end
    self:openSkill(id)
    if path then
        self:openChapter(2, path ~= true and path or nil)
    end
end

--- The path in the bar: the professions, then the guide with the others.
function View:shellPath()
    local chosen
    for _, skill in ipairs(self.skills or {}) do
        chosen = self.selectedSkill ~= nil and skill.id == self.selectedSkill and skill or chosen
    end
    if not chosen then
        return nil
    end
    return {
        {
            text = L.navigationTabs.rewardRecipeMaterials,
            open = function()
                self:showCards()
            end,
        },
        {
            text = View.cardName(chosen),
            menu = function()
                local rows = {}
                for _, skill in ipairs(self.skills or {}) do
                    rows[#rows + 1] = {
                        text = View.cardName(skill),
                        selected = skill == chosen,
                        open = function()
                            self:openSkill(skill.id)
                        end,
                    }
                end
                return rows
            end,
        },
    }
end

--- What the guild knows of the player as an artisan, and the professions they
--- take orders for.
function View:artisanLine()
    local core, names = self.core, {}
    for _, skill in ipairs(self.skills or {}) do
        for _, row in ipairs({ skill, skill.cooking or false, skill.gathering or false }) do
            if row and core.crafting:registered(core.character, row.id) then
                names[#names + 1] = skillName(row)
            end
        end
    end
    if #names == 0 then
        return L.professionGuildNone, false
    end
    local count = core.crafting:availableCount()
    return L.professionGuildArtisan:format(
        table.concat(names, ", "),
        count == 0 and L.professionGuildNoOrders
            or count == 1 and L.professionGuildOneOrder
            or L.professionGuildOrders:format(count)
    ),
        true
end

-- The guild's side of the professions: the orders this character can make,
-- or how to become an artisan.
function View:presentArtisan(shown)
    local core, box = self.core, self.artisan
    shown = shown and core.crafting ~= nil and self.openCrafting ~= nil and core:verified()
    if not shown then
        if box then
            box:Hide()
        end
        return
    end
    if not box then
        box = Theme.roundSurface(Theme.surface(self.content))
        box:SetHeight(72)
        box.name = Theme.text(box, "body", Theme.colors.text)
        box.name:SetPoint("TOPLEFT", 18, -17)
        box.name:SetText(L.professionGuildTitle)
        box.text = Theme.text(box, "meta", Theme.colors.secondary)
        box.text:SetPoint("TOPLEFT", 18, -40)
        box.text:SetWordWrap(false)
        box.open = Theme.actionButton(box, "secondary", "", 150, function()
            self.openCrafting(box.registered)
        end, 34)
        box.open:SetPoint("RIGHT", -18, 0)
        box.text:SetPoint("RIGHT", box.open, "LEFT", -14, 0)
        self.artisan = box
    end
    local text
    text, box.registered = self:artisanLine()
    Theme.setText(box.text, text)
    Theme.setText(box.open.label, box.registered and L.professionGuildOpen or L.professionGuildJoin)
    box:Show()
end

ui.localUnlocks = localUnlocks
ui.nextStepLine = nextStepLine
