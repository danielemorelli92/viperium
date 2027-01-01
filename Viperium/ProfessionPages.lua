local _, addon = ...
-- Chooses and draws the page of the selected profession.
local L, Theme, Choice, View = addon.L, addon.Theme, addon.ProfessionChoice, addon.RewardRecipeMaterialsView
local ui = View.ui
local farmingAvailable, professionArt, professionCaptures =
    ui.farmingAvailable, ui.professionArt, ui.professionCaptures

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

--- Whether the followed step was worked out for another level than the one in
--- the guild list: the client updates the list some time after the level gained.
function View:outgrown()
    local core = self.core
    local member = core.roster and core.roster.members[core.character]
    return self.guided ~= nil
        and self.guild == core.guild
        and member ~= nil
        and member.level ~= self.level
        and not (core.slices and core.slices:busy("professions"))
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
        Choice.combined(core, profile, faction, level, captures[185], Choice.bagStock(core.platform))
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
    -- The page on the screen can show another profession than the followed one.
    local id = self.pane:IsVisible() and self.selectedSkill or self.guided or self.selectedSkill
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
        local ok, problem = pcall(self.refresh, self)
        self.quiet = quiet
        if not ok then
            error(problem, 0)
        end
        if finish then
            finish()
        end
    end)
end

-- What a page is made from: it stays as it is while none of these changes.
local INPUTS = {
    "owner",
    "guild",
    "skill",
    "recipes",
    "level",
    "bags",
    "capital",
    "priceRevision",
    "learningRevision",
    "farmLocalMap",
    "farmWithdrawal",
    "farmBags",
    "farmBank",
    "farmMail",
    "farmBagsPending",
    "farmBankPending",
    "farmMailPending",
}

-- Reads them: { name = value }, then the profile, the record of the stocks
-- (Leatherworking only) and the open recipe windows they come from.
local function readInputs(self)
    local core, owner = self.core, self.core.character
    local private, member = core.private, core.roster and core.roster.members[owner]
    local profile = core.profiles:localProfile(owner)
    local leather = self.selectedSkill == 165
    local record = leather and private and type(private.record) == "function" and private:record() or nil
    local stocks, pending = record and record.farmInventory or {}, record and record.farmPending or {}
    local withdraws = record and type(private.farmWithdrawal) == "function"
    return {
        owner = owner,
        guild = core.guild,
        skill = profile and profile.professions,
        recipes = profile and profile.recipes,
        level = member and member.level,
        bags = core.upgrades.bagRevision or 0,
        capital = addon.RewardRecipeMaterials.preferredCapital(core.platform),
        priceRevision = core.prices and core.prices.revision,
        learningRevision = private and private.learningRevision,
        farmLocalMap = leather and core.farmLocalMap or nil,
        farmWithdrawal = withdraws and private:farmWithdrawal(record) or nil,
        farmBags = stocks.bags,
        farmBank = stocks.bank,
        farmMail = stocks.mailbox,
        farmBagsPending = pending.bags == true,
        farmBankPending = pending.bank == true,
        farmMailPending = pending.mailbox == true,
    },
        profile,
        record,
        professionCaptures(core.activities, owner)
end

local function unchanged(self, inputs, capture)
    if not self.fresh or self.capture ~= capture then
        return false
    end
    for _, name in ipairs(INPUTS) do
        if self[name] ~= inputs[name] then
            return false
        end
    end
    return true
end

-- Another character, or another guild: nothing of the page is kept.
local function forget(self)
    self.selectedSkill, self.combined = nil, nil
    self.lastOpenedSkill, self.choiceFocus = nil, nil
    self.guidamiStarted, self.lastGuided, self.guidamiState = nil, nil, nil
    self.rankState, self.guidedRow = nil, nil
    self:setGuidamiActive(false)
    self.farmMetrics = nil
end

local function hideBatch(self)
    self:closeFarmingMap()
    if self.farmingPanel then
        self.farmingPanel.frame:Hide()
    end
end

-- Until the guild is known nothing is shown of the professions.
local function presentUnavailable(self)
    self.farmDiagnostic = nil
    hideBatch(self)
    Theme.setText(self.body, L.unavailable)
    self.skills, self.combined, self.selectedSkill = nil, nil, nil
    self.guide:Hide()
    Theme.setText(self.choiceMessage, L.unavailable)
    self.choiceMessage:Show()
    self.learning:show(nil, professionArt)
    self:presentSkills({})
    self:presentArtisan(false)
    self:presentEvidence({})
    self:layout()
end

local function positionOf(skills, id)
    for index, skill in ipairs(skills) do
        if skill.id == id then
            return index
        end
    end
end

-- Pesca e Cucina in one row, until Cooking is complete and Fishing goes on
-- alone. Returns the row that takes the place of `shown`, as the next two do.
local function joinFood(skills, shown)
    local cooking, fishing = positionOf(skills, 185), positionOf(skills, 356)
    if cooking and fishing and not addon.isInteger(skills[cooking].rank, 300, 100000) then
        skills[cooking] = { id = "combined", cooking = skills[cooking], fishing = skills[fishing] }
        table.remove(skills, fishing)
        return (shown == 185 or shown == 356) and "combined" or shown
    elseif shown == "combined" then
        return fishing and 356 or cooking and 185
    end
    return shown
end

-- Leatherworking and Skinning in one row, where the guided batch serves both.
local function joinLeather(skills, shown, faction)
    local leather, skinning = positionOf(skills, 165), positionOf(skills, 393)
    if not skinning or not farmingAvailable(leather and skills[leather], faction) then
        return shown
    end
    local joined = addon.copy(skills[leather])
    joined.farmingSkinning = skills[skinning]
    skills[leather] = joined
    table.remove(skills, skinning)
    return shown == 393 and 165 or shown
end

-- The rows of the page, with the professions that go on together joined, and
-- the profession of `self.selectedSkill` among them.
local function joinedSkills(self, profile, faction)
    -- The local profile already merges partial observations by character.
    local skills = addon.RewardRecipeMaterials.skills(profile)
    local shown = joinLeather(skills, joinFood(skills, self.selectedSkill), faction)
    addon.ProfessionPairs.join(skills, faction)
    return skills, self:joinedSkill(skills, shown)
end

-- The cards to choose from, or what to learn first without a profession.
local function presentChoice(self, skills, selected)
    local platform = self.core.platform
    local missing = not selected
            and addon.ProfessionLearning.missing(
                -- A character without professions has no saved reading yet.
                self.skill or addon.ProfileReader.professions(platform, 0, nil, true),
                playerClass(platform),
                self.capital
            )
        or nil
    self:presentSkills(skills)
    self.guide:SetShown(selected ~= nil)
    local learning = self.learning:show(missing, professionArt)
    self:presentArtisan(not selected and #skills > 0)
    self.choiceMessage:SetShown(#skills == 0 and not learning)
end

--- Draws the page again when something it shows has changed, or when asked to.
function View:refresh(force)
    local core = self.core
    local inputs, profile, record, captured = readInputs(self)
    local capture = captured and captured[self.selectedSkill]
    if self.owner ~= inputs.owner or self.guild ~= inputs.guild then
        forget(self)
    end
    if not force and unchanged(self, inputs, capture) then
        if self.farmMetrics and self.farmDiagnostic and self.farmingEnabled then
            self.farmMetrics.hits = self.farmMetrics.hits + 1
        end
        self:renewSpecialization()
        -- The steps of a specialization follow the quests and what is in the bags.
        local steps = self.questsChanged and self.chapter == 2
        if (self.layoutDue or steps) and self.quiet ~= false then
            self:layout()
        end
        return
    end
    -- On the screen: the page stays as it is until the new one is ready.
    local same = self.fresh and self.owner == inputs.owner and self.guild == inputs.guild
    if not force and self.quiet and same and self.selectedSkill then
        if not self:settling() and not core.slices:busy("professions") then
            self:refreshSoon()
        end
        return
    end
    self.fresh, self.unread = true, nil
    for _, name in ipairs(INPUTS) do
        self[name] = inputs[name]
    end
    self.legacyGuide:Show()
    self.guideToggle:Hide()
    self.stepFacts:setFacts({})
    if not core:verified() then
        presentUnavailable(self)
        return
    end
    local level = inputs.level
    local faction = core.platform:read(core.platform.api.UnitFactionGroup, "player")
    local skills, shown = joinedSkills(self, profile, faction)
    self.skills = skills
    local selected = shown and skills[positionOf(skills, shown)]
    if not selected then
        self:summarizeSkills(skills, profile, faction, level)
    end
    self.selectedSkill = selected and selected.id
    self:keepGuided(skills)
    self.combined = self.selectedSkill == "combined"
    self.capture = captured and captured[self.selectedSkill]
    presentChoice(self, skills, selected)
    if not selected then
        self.farmDiagnostic = nil
        hideBatch(self)
        Theme.setText(self.choiceMessage, L.rewardProfessionNone)
        self:layout()
        return
    end
    self:presentBanner(selected)
    if farmingAvailable(selected, faction) then
        self:presentFarming(selected, faction, level, record, inputs.farmWithdrawal)
        return
    end
    hideBatch(self)
    self.evidence = nil
    self.readProfession:Hide()
    self:presentPath(selected, profile, faction, level, captured)
    self:presentGuidami(selected, profile, faction, level)
end
