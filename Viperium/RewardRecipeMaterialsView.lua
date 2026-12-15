local _, addon = ...
local L, Theme = addon.L, addon.Theme
local function skillName(skill)
    local entry = addon.ProfessionAdvice.rankEntry(skill.id)
    return entry and entry.label and L[entry.label] or addon.Widgets.display(skill.name)
end

local function leatherworkingRow(lines, name, stock)
    if stock and stock.have ~= nil then
        local missing = stock.need - stock.have
        lines[#lines + 1] = missing > 0
                and L.rewardLeatherworkingStockShort:format(name, stock.have, stock.need, missing)
            or L.rewardLeatherworkingStockCovered:format(name, stock.have, stock.need)
    end
end

local View = {}
View.__index = View
addon.RewardRecipeMaterialsView = View

function View.new(core, frame, heading, back)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -44, 18)
    local self = setmetatable({ core = core, pane = pane }, View)
    local previous = Theme.button(pane, L.overview, 110, 26, back, true)
    previous:SetPoint("TOPLEFT", 0, 0)
    local refresh = Theme.button(pane, L.rewardRefresh, 110, 26, function()
        self:refresh(true)
    end, true)
    refresh:SetPoint("LEFT", previous, "RIGHT", 8, 0)
    local title = Theme.label(pane, "GameFontNormalLarge", Theme.colors.text)
    title:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -14)
    title:SetText(L.rewardRecipeMaterials)
    local tabs = {}
    for i = 1, 2 do
        local tab = Theme.button(pane, "", 156, 26, function(button)
            self.selectedSkill = button.skillID
            self:refresh(true)
        end)
        if i == 1 then
            tab:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
        else
            tab:SetPoint("LEFT", tabs[1], "RIGHT", 8, 0)
        end
        tabs[i] = tab
    end
    local picker = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    picker:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    picker:SetSize(250, 26)
    picker:SetDefaultText(L.rewardProfessionSelect)
    picker:SetSelectionText(function()
        for _, skill in ipairs(self.skills or {}) do
            if skill.id == self.selectedSkill then
                return skillName(skill)
            end
        end
        return L.rewardProfessionSelect
    end)
    picker:SetupMenu(function(_, menu)
        local function selected(id)
            return self.selectedSkill == id
        end
        local function select(id)
            self.selectedSkill = id
            self:refresh(true)
        end
        for _, skill in ipairs(self.skills or {}) do
            menu:CreateRadio(skillName(skill), selected, select, skill.id)
        end
    end)
    self.tabs, self.picker = tabs, picker
    local body = Theme.label(pane, "GameFontHighlight", Theme.colors.text)
    body:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -108)
    body:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -108)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    local details = Theme.button(pane, L.rewardProfessionMaterialCheck, 200, 26, function()
        self.showRecipe = not self.showRecipe
        self:refresh(true)
    end)
    details:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -14)
    local materials = Theme.label(pane, "GameFontHighlight", Theme.colors.muted)
    materials:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -50)
    materials:SetPoint("TOPRIGHT", body, "BOTTOMRIGHT", 0, -50)
    materials:SetJustifyH("LEFT")
    materials:SetWordWrap(true)
    self.body, self.details, self.materials = body, details, materials
    return self
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    local profile = core.profiles:localProfile(owner)
    local professions, recipes = profile and profile.professions, profile and profile.recipes
    local bags = core.upgrades.bagRevision or 0
    local activities = core.activities
    local captured = activities.professionOwner == owner and activities.professionRecipes
    local priorCapture = captured and captured[self.selectedSkill]
    local member = core.roster and core.roster.members[owner]
    local level = member and member.level
    if self.owner ~= owner then
        self.showRecipe, self.selectedSkill = nil, nil
    end
    if
        not force
        and self.fresh
        and self.owner == owner
        and self.guild == core.guild
        and self.skill == professions
        and self.recipes == recipes
        and self.bags == bags
        and self.level == level
        and self.capture == priorCapture
    then
        return
    end
    self.fresh, self.owner, self.guild, self.skill, self.recipes, self.bags =
        true, owner, core.guild, professions, recipes, bags
    self.level = level
    if not core:verified() then
        Theme.setText(self.body, L.unavailable)
        self.picker:Hide()
        for _, tab in ipairs(self.tabs) do
            tab:Hide()
        end
        self.skills = nil
        self.details:Hide()
        self.materials:Hide()
        return
    end
    local platform = core.platform
    local model = addon.RewardRecipeMaterials
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local skills = model.skills(profile)
    self.skills = skills
    local selected = skills[1]
    for _, skill in ipairs(skills) do
        if skill.id == self.selectedSkill then
            selected = skill
            break
        end
    end
    self.selectedSkill = selected and selected.id
    self.capture = captured and captured[self.selectedSkill]
    self.picker:SetShown(#skills > 2)
    for i, tab in ipairs(self.tabs) do
        local skill = #skills <= 2 and skills[i] or nil
        tab.skillID = skill and skill.id
        tab:SetShown(skill ~= nil)
        if skill then
            Theme.setText(tab, skillName(skill))
            tab:SetEnabled(skill.id ~= self.selectedSkill)
        end
    end
    local progress = model.progress(profile, faction, level, self.selectedSkill)
    local lines = {}
    if progress.skill then
        local profession = progress.skill
        lines[#lines + 1] =
            L.rewardProfessionProgress:format(skillName(profession), profession.rank, profession.maximum)
    end
    local nextPoints
    local belowCap = selected and selected.rank < selected.maximum
    if belowCap then
        local api = platform.api
        nextPoints = model.nextPoints(selected, self.capture, function(id)
            return platform:read(
                api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
                id,
                false,
                false,
                false,
                false
            )
        end)
    end
    -- Below the cap a verified craft or shortage is actionable; at the cap
    -- show only rank unlock information, never craft or material advice.
    local state = nextPoints and nextPoints.state
    local rankAction = progress.state ~= "unsupported"
    if not selected then
        lines[#lines + 1] = L.rewardProfessionNone
    elseif state == "covered" then
        lines[#lines + 1] =
            L.rewardProfessionStretchCovered:format(addon.Widgets.display(nextPoints.recipe.name))
    elseif state == "short" then
        lines[#lines + 1] =
            L.rewardProfessionStretchShort:format(addon.Widgets.display(nextPoints.recipe.name))
        if nextPoints.stockIncomplete then
            lines[#lines + 1] = L.rewardProfessionStretchStockIncomplete
        end
        local leather, thread = model.mediumKitSources(nextPoints, profile, faction)
        if leather then
            lines[#lines + 1] = L.rewardMediumKitLeather:format(leather)
        end
        if thread then
            lines[#lines + 1] = L.rewardMediumKitThread:format(thread)
        end
    elseif progress.state == "book" then
        local source = progress.book
        local zone = addon.NameCatalog.zoneName(platform, progress.map)
        local title = addon.NameCatalog.itemName(platform, source.item) or source.title
        lines[#lines + 1] = zone
                and L.rewardProfessionBookZone:format(
                    addon.Widgets.display(title),
                    source.npc,
                    addon.Widgets.display(zone)
                )
            or L.rewardProfessionBook:format(addon.Widgets.display(title), source.npc)
    elseif progress.state == "quest" then
        local source = progress.source
        local zone = addon.NameCatalog.zoneName(platform, progress.map)
        local title = addon.NameCatalog.questName(platform, source.quest) or source.title
        lines[#lines + 1] = zone
                and L.rewardProfessionQuestZone:format(
                    source.npc,
                    addon.Widgets.display(zone),
                    addon.Widgets.display(title)
                )
            or L.rewardProfessionQuest:format(source.npc, addon.Widgets.display(title))
    elseif progress.state == "trainer" then
        local zone = addon.NameCatalog.zoneName(platform, progress.map)
        lines[#lines + 1] = zone
                and L.rewardProfessionTrainerZone:format(progress.trainer, addon.Widgets.display(zone))
            or L.rewardProfessionTrainer:format(progress.trainer)
        if progress.levelUnverified then
            lines[#lines + 1] = L.rewardProfessionLevelUnverified
        end
    elseif rankAction or not belowCap then
        local status = L.rewardProfessionProgressState[progress.state]
        lines[#lines + 1] = progress.requirement and status:format(progress.requirement) or status
    elseif state == "unknown" then
        lines[#lines + 1] = L.rewardProfessionStretchUnknown
    elseif state == "gated" then
        lines[#lines + 1] = L.rewardProfessionStretchGated
    elseif state == "uncaptured" and model.canReadCrafts(platform, selected.id) then
        lines[#lines + 1] = L.rewardOpenProfession:format(skillName(selected))
    else
        lines[#lines + 1] = L.rewardProfessionStretchUnconfirmed
    end
    local stock = nextPoints and nextPoints.leatherworkingStock
    if stock and (state == "covered" or state == "short") then
        leatherworkingRow(lines, "Thick Leather", stock.thick)
        leatherworkingRow(lines, "Silken Thread", stock.silken)
        if
            state == "short"
            and nextPoints.shortages[4304]
            and model.thickLeatherFeralas(profile, faction, level)
        then
            lines[#lines + 1] = L.rewardLeatherworkingThickFeralas
        end
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
    local smithSelected = belowCap and selected.id == 164
    self.details:SetShown(smithSelected == true)
    self.materials:SetShown(smithSelected == true and self.showRecipe == true)
    Theme.setText(
        self.details,
        self.showRecipe and L.rewardProfessionHideMaterials or L.rewardProfessionMaterialCheck
    )
    if not smithSelected or not self.showRecipe then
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
end
