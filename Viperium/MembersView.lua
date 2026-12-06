local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local button, display, printLine = addon.Widgets.button, addon.Widgets.display, addon.Widgets.printLine
local MEMBERS_PER_PAGE = 10
local memberStatus = addon.ProfileView.memberStatus
local Directory = addon.MemberDirectory
local professionRows, combatRole = Directory.professionRows, Directory.combatRole
local MembersView = {}
MembersView.__index = MembersView
addon.MembersView = MembersView

function MembersView.new(core, frame, heading, openCrafting, openComparison)
    local self = setmetatable({
        core = core,
        frame = frame,
        heading = heading,
        profileView = addon.ProfileView.new(core),
        openCrafting = openCrafting,
    }, MembersView)
    self.profileFor = function(guid)
        return core.profiles:memberProfile(guid)
    end
    self.artisanFor = function(guid)
        return core.crafting:isArtisan(guid)
    end
    self.openComparison = openComparison
    self:build(frame, heading)
    return self
end

function MembersView:clearSelection()
    self.memberGuid = nil
    self.profileView:clear()
    self.memberProfile:SetText("")
end

function MembersView:buildMemberFilters(pane)
    local function dropdown(key, field, labelField, allLabel, optionLabel)
        self[key] = false
        local control = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
        control:SetHeight(22)
        control:SetupMenu(function(_, menu)
            local function selected(value)
                return self[key] == value
            end
            local function selectValue(value)
                self[key], self.membersPage = value, 1
                self:refresh()
            end
            menu:CreateRadio(allLabel, selected, selectValue, false)
            if field == "professions" then
                menu:CreateRadio(L.membersOnlyArtisans, selected, selectValue, "artisans")
            end
            local choices, labels = {}, {}
            local function add(value, label)
                if value and label and not labels[value] then
                    choices[#choices + 1], labels[value] = value, label
                end
            end
            for _, member in ipairs(self.core:visibleMembers() or {}) do
                if field == "professions" then
                    for _, skill in ipairs(professionRows(self.core.profiles:memberProfile(member.guid))) do
                        if
                            type(skill) == "table"
                            and addon.isInteger(skill.id, 1, 4294967295)
                            and type(skill.name) == "string"
                        then
                            add(skill.id, skill.name)
                        end
                    end
                elseif field == "combat" then
                    local role = combatRole(self.core.profiles:memberProfile(member.guid))
                    add(role, L.combatRoles[role])
                else
                    add(member[field], member[labelField])
                end
            end
            table.sort(choices, function(a, b)
                if field == "professions" and labels[a] ~= labels[b] then
                    return labels[a] < labels[b]
                end
                return a < b
            end)
            for _, value in ipairs(choices) do
                menu:CreateRadio(optionLabel:format(display(labels[value])), selected, selectValue, value)
            end
        end)
        return control
    end
    local class =
        dropdown("memberClassFilter", "className", "className", L.membersAllClasses, L.membersClassOption)
    local rank =
        dropdown("memberRankFilter", "rankOrder", "rankLabel", L.membersAllRanks, L.membersRankOption)
    local profession = dropdown(
        "memberProfessionFilter",
        "professions",
        nil,
        L.membersAllProfessions,
        L.membersProfessionOption
    )
    local role = dropdown("memberCombatFilter", "combat", nil, L.membersAllCombatRoles, "%s")
    class:SetPoint("TOPLEFT", 0, -26)
    rank:SetPoint("TOPLEFT", class, "TOPRIGHT", 8, 0)
    profession:SetPoint("TOPRIGHT")
    role:SetPoint("TOPLEFT", 0, -52)
    local levels = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    levels:SetText(L.membersLevelRange)
    local function levelInput(key)
        local field = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
        field:SetSize(35, 22)
        field:SetNumeric(true)
        field:SetMaxLetters(3)
        field:SetAutoFocus(false)
        field:SetScript("OnTextChanged", function(box)
            local text = box:GetText() or ""
            self[key] = nil
            if text ~= "" then
                self[key] = tonumber(text) or 0
            end
            self.membersPage = 1
            self:refresh()
        end)
        field:SetScript("OnEscapePressed", field.ClearFocus)
        field:SetScript("OnEnterPressed", field.ClearFocus)
        return field
    end
    local minimum = levelInput("memberMinLevel")
    local maximum = levelInput("memberMaxLevel")
    maximum:SetPoint("TOPRIGHT", -3, -26)
    minimum:SetPoint("RIGHT", maximum, "LEFT", -9, 0)
    levels:SetPoint("RIGHT", minimum, "LEFT", -9, 0)
    local recipeLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    recipeLabel:SetPoint("LEFT", role, "RIGHT", 8, 0)
    recipeLabel:SetText(L.membersRecipeSearch)
    local recipe = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    recipe:SetHeight(22)
    recipe:SetPoint("LEFT", recipeLabel, "RIGHT", 10, 0)
    recipe:SetPoint("RIGHT", pane, "TOPRIGHT", -3, -63)
    recipe:SetMaxLetters(160)
    recipe:SetAutoFocus(false)
    self.memberRecipeQuery = ""
    recipe:SetScript("OnTextChanged", function(box)
        self.memberRecipeQuery = addon.asciiLower(addon.trim(box:GetText() or ""))
        self.membersPage = 1
        self:refresh()
    end)
    recipe:SetScript("OnEscapePressed", recipe.ClearFocus)
    recipe:SetScript("OnEnterPressed", recipe.ClearFocus)
    self.memberFilterControls =
        { class, rank, profession, levels, minimum, maximum, role, recipeLabel, recipe }
    self.memberFilterWidths = { class, rank, role }
    self.membersProfession = profession
    self.membersFilter:SetPoint("TOPRIGHT", profession, "TOPLEFT", -8, 0)
    self.membersSearch:SetPoint("TOPRIGHT", self.membersFilter, "TOPLEFT", -12, 0)
end

function MembersView:layout()
    local width = math.floor(self.frame:GetWidth() - 214)
    if self.layoutWidth == width then
        return
    end
    self.layoutWidth = width
    local extra = math.max(0, width - 466)
    self.membersProfession:SetWidth(162 + math.floor(extra * 0.25))
    self.membersFilter:SetWidth(105 + math.floor(extra * 0.10))
    for _, filter in ipairs(self.memberFilterWidths) do
        filter:SetWidth(135 + math.floor(extra / 2))
    end
    self.memberHeaders.className.button:SetWidth(83 + math.floor(extra * 0.07))
    self.memberHeaders.rankOrder.button:SetWidth(91 + math.floor(extra * 0.22))
    self.memberHeaders.presence.button:SetWidth(112 + math.floor(extra * 0.27))
end

function MembersView:buildCharacterLinks(pane)
    local chooser = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    chooser:SetSize(186, 22)
    chooser:SetPoint("TOPRIGHT", 0, -28)
    chooser:SetupMenu(function(_, menu)
        local me = self.core.identity and self.core.identity.guid
        if not me or me ~= self.memberGuid or not self.core.profiles:localProfile(me) then
            return
        end
        local role, main = self.core.profiles:characterLink(me)
        local function selected(guid)
            return (role and main.guid or false) == guid
        end
        local function selectMain(guid)
            if not self.core.profiles:setMainCharacter(guid) then
                printLine(L.profileCharacterLinkUnavailable)
            end
            self:refresh()
        end
        menu:CreateRadio(L.profileCharacterIndependent, selected, selectMain, false)
        if not main or role then
            menu:CreateRadio(L.profileCharacterMain, selected, selectMain, me)
        end
        if main and main.guid ~= me then
            menu:CreateRadio(
                L.profileCharacterAlt:format(display(main.target)),
                selected,
                selectMain,
                main.guid
            )
        elseif not main then
            for _, member in ipairs(self.core:visibleMembers() or {}) do
                if member.guid ~= me and self.core.profiles:localProfile(member.guid) then
                    menu:CreateRadio(
                        L.profileCharacterAlt:format(display(member.target)),
                        selected,
                        selectMain,
                        member.guid
                    )
                end
            end
        end
    end)
    self.characterLinks = chooser
    local role = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    role:SetSize(186, 22)
    role:SetPoint("TOPRIGHT", 0, -54)
    role:SetupMenu(function(_, menu)
        local guid = self.core.identity and self.core.identity.guid
        local profile = guid and guid == self.memberGuid and self.core.profiles:localProfile(guid)
        if not profile then
            return
        end
        local function selected(value)
            local combat = profile.combat
            return (type(combat) == "table" and combat.preferred or false) == value
        end
        local function set(value)
            self.core.profiles:setPreferredRole(value)
            self:refresh()
        end
        menu:CreateRadio(L.profileAutomaticRole, selected, set, false)
        for _, value in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            menu:CreateRadio(L.combatRoles[value], selected, set, value)
        end
    end)
    self.roleOverride = role
end

function MembersView:build(frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 20)
    pane:Hide()
    self.pane, self.membersPage, self.memberQuery, self.memberFilter = pane, 1, "", "all"
    self.memberSort, self.memberDescending = "nameKey", false

    local searchLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("TOPLEFT", 0, -6)
    searchLabel:SetText(L.membersSearch)
    self.membersSearchLabel = searchLabel
    local search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    search:SetPoint("TOPLEFT", searchLabel, "TOPRIGHT", 10, 6)
    search:SetHeight(22)
    search:SetMaxLetters(72)
    search:SetAutoFocus(false)
    search:SetScript("OnTextChanged", function(box)
        self.memberQuery = addon.asciiLower((box:GetText() or ""):gsub("%-", " "):match("^%s*(.-)%s*$"))
        self.membersPage = 1
        self:refresh()
    end)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    self.membersSearch = search
    local filter = button(pane, L.membersFilter.all, 105, function()
        self.memberFilter = ({ all = "online", online = "offline", offline = "all" })[self.memberFilter]
        self.membersPage = 1
        self:refresh()
    end)
    self.membersFilter = filter
    self:buildMemberFilters(pane)

    local summary = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    summary:SetPoint("TOPLEFT", 0, -78)
    self.membersSummary = summary

    local columns = {
        { heading = L.memberName, field = "nameKey" },
        { heading = L.memberLevel, field = "level", width = 51 },
        { heading = L.memberClass, field = "className", width = 83 },
        { heading = L.memberRank, field = "rankOrder", width = 91 },
        { heading = L.memberPresence, field = "presence", width = 112 },
    }
    self.memberHeaders = {}
    for index = #columns, 1, -1 do
        local column, nextColumn = columns[index], columns[index + 1]
        local header = CreateFrame("Button", nil, pane)
        if nextColumn then
            header:SetPoint("TOPRIGHT", self.memberHeaders[nextColumn.field].button, "TOPLEFT", -6, 0)
        else
            header:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, -94)
        end
        if column.width then
            header:SetWidth(column.width)
        else
            header:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -94)
        end
        header:SetHeight(19)
        header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        local label = Theme.label(header, "GameFontNormal", colors.gold)
        label:SetPoint("LEFT")
        label:SetText(column.heading)
        local arrow = header:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(9, 8)
        arrow:SetPoint("LEFT", label, "RIGHT", 5, 0)
        arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
        local field = column.field
        header:SetScript("OnClick", function()
            self.memberDescending = self.memberSort == field and not self.memberDescending
            self.memberSort, self.membersPage = field, 1
            self:refresh()
        end)
        self.memberHeaders[field] = { button = header, arrow = arrow }
    end
    self.membersRows = {}
    for row = 1, MEMBERS_PER_PAGE do
        local cells = {}
        self.membersRows[row] = cells
        for index, column in ipairs(columns) do
            local cell = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            local header = self.memberHeaders[column.field].button
            cell:SetPoint("LEFT", header, "LEFT", 0, -18 * row)
            cell:SetPoint("RIGHT", header, "RIGHT", 0, -18 * row)
            cell:SetWordWrap(false)
            cell:SetJustifyH("LEFT")
            cells[index] = cell
        end
        local hit = CreateFrame("Button", nil, pane)
        hit:SetPoint("TOPLEFT", -2, -96 - row * 18)
        hit:SetPoint("TOPRIGHT", 0, -96 - row * 18)
        hit:SetHeight(16)
        hit:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        cells.shade = Theme.rectangle(pane, row % 2 == 0 and colors.surface or colors.content)
        cells.shade:SetAllPoints(hit)
        hit:SetScript("OnClick", function()
            if cells.member then
                self.memberGuid, self.profileView.page = cells.member.guid, 1
                self.profileSection = nil
                self.core.profiles:requestMemberProfile(cells.member.guid)
                self:refresh()
            end
        end)
        cells.hit = hit
    end

    local profile = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    profile:SetPoint("TOPLEFT")
    profile:SetPoint("BOTTOMRIGHT", -4, 32)
    profile:SetJustifyH("LEFT")
    profile:SetJustifyV("TOP")
    profile:SetSpacing(3)
    self.memberProfile = profile
    self.talentsToggle = button(pane, L.profileTalents, 98, function()
        self.profileSection = self.profileSection ~= "talents" and "talents" or nil
        self.profileView.page = 1
        if self.profileSection and self.core.identity and self.memberGuid == self.core.identity.guid then
            self.core.profiles:markProfileDirty("talents")
        end
        self:refresh()
    end)
    self.talentsToggle:SetPoint("TOPRIGHT")
    self.recipesToggle = button(pane, L.profileRecipes, 98, function()
        self.profileSection = self.profileSection ~= "recipes" and "recipes" or nil
        self.profileView.page = 1
        self:refresh()
    end)
    self.recipesToggle:SetPoint("TOPRIGHT", -105, 0)
    self:buildCharacterLinks(pane)
    local api = self.core.platform.api
    local function memberAction(label, offset, method)
        local control = button(pane, label, 94, function()
            for _, member in ipairs(self.core:visibleMembers() or {}) do
                if member.guid == self.memberGuid and member.guid ~= self.core.identity.guid then
                    self.core.platform:read(method, member.target)
                    return
                end
            end
        end)
        control:SetPoint("TOPRIGHT", offset, -28)
        return control
    end
    self.contactMember =
        memberAction(L.profileContact, -100, api.ChatFrameUtil and api.ChatFrameUtil.SendTell)
    self.inviteMember = memberAction(L.profileInvite, 0, api.C_PartyInfo and api.C_PartyInfo.InviteUnit)
    self.contactMember:SetEnabled(api.ChatFrameUtil ~= nil and type(api.ChatFrameUtil.SendTell) == "function")
    self.inviteMember:SetEnabled(api.C_PartyInfo ~= nil and type(api.C_PartyInfo.InviteUnit) == "function")
    self.orderMember = button(pane, L.craftPersonalWith, 146, function()
        if self.memberGuid and self.core.crafting:hasArtisanRecipes(self.memberGuid) then
            self.openCrafting(self.memberGuid)
        end
    end)
    self.orderMember:SetPoint("TOPRIGHT", -200, -28)
    self.compareMember = button(pane, L.upgradeCompare, 106, function()
        if self.memberGuid and self.core:verified() then
            self.openComparison(self.memberGuid)
        end
    end)
    self.compareMember:SetPoint("BOTTOMRIGHT", -151, 27)
    self.membersBack = button(pane, L.membersBack, 144, function()
        self.memberGuid = nil
        self:refresh()
    end)
    self.membersBack:SetPoint("BOTTOMRIGHT")

    self.membersPrevious = button(pane, L.membersPrevious, 94, function()
        if self.memberGuid then
            self.profileView.page = self.profileView.page - 1
        else
            self.membersPage = self.membersPage - 1
        end
        self:refresh()
    end)
    self.membersPrevious:SetPoint("BOTTOMLEFT")
    self.membersNext = button(pane, L.membersNext, 124, function()
        if self.memberGuid then
            self.profileView.page = self.profileView.page + 1
        else
            self.membersPage = self.membersPage + 1
        end
        self:refresh()
    end)
    self.membersNext:SetPoint("BOTTOMLEFT", 174, 0)
    self.membersPageText = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.membersPageText:SetPoint("CENTER", self.membersPrevious, "RIGHT", 40, 0)
end

function MembersView:memberPageControls(page, pages)
    local paginate = pages > 1
    self.membersPrevious:SetShown(paginate)
    self.membersNext:SetShown(paginate)
    self.membersPageText:SetShown(paginate)
    self.membersPrevious:SetEnabled(page > 1)
    self.membersNext:SetEnabled(page < pages)
    local equipmentNavigation = self.memberGuid and not self.profileSection
    self.membersPrevious:SetText(equipmentNavigation and page == 2 and L.profileSummary or L.membersPrevious)
    self.membersNext:SetText(equipmentNavigation and page == 1 and L.profileOpenEquipment or L.membersNext)
    self.membersPageText:SetText(L.membersPage:format(page, pages))
end

function MembersView:setProfileMode(profile)
    self.membersSearch:SetShown(not profile)
    self.membersSearchLabel:SetShown(not profile)
    self.membersFilter:SetShown(not profile)
    for _, control in ipairs(self.memberFilterControls) do
        control:SetShown(not profile)
    end
    self.membersSummary:SetShown(not profile)
    self.memberProfile:SetShown(profile)
    self.membersBack:SetShown(profile)
    for field, header in pairs(self.memberHeaders) do
        header.button:SetShown(not profile)
        header.arrow:SetShown(self.memberSort == field)
        if self.memberSort == field then
            local top = self.memberDescending and 1 or 0
            header.arrow:SetTexCoord(0, 0.5625, top, 1 - top)
        end
    end
end

function MembersView:setProfileControls(allowTalents, allowRecipes, allowLink, allowActions)
    self.talentsToggle:SetShown(allowTalents)
    self.recipesToggle:SetShown(allowRecipes)
    self.contactMember:SetShown(allowActions)
    self.inviteMember:SetShown(allowActions)
    self.orderMember:SetShown(allowActions and self.core.crafting:hasArtisanRecipes(self.memberGuid))
    local profile = self.memberGuid and self.profileFor(self.memberGuid)
    local own = self.memberGuid and self.memberGuid == self.core.character
    self.compareMember:SetShown(profile and profile.equipment ~= nil and (allowActions or own) or false)
    local linkWasVisible = self.characterLinks:IsShown()
    self.characterLinks:SetShown(allowLink)
    self.roleOverride:SetShown(allowLink)
    if allowLink and not linkWasVisible then
        self.characterLinks:GenerateMenu()
        self.roleOverride:GenerateMenu()
    end
end

function MembersView:renderProfile(selected)
    local pages = 1
    local allowTalents, allowRecipes, allowLink, allowActions = false, false, false, false
    self.heading:SetText(selected and display(selected.target) or L.members)
    local lines = { L.membersPending }
    if selected then
        local saved = self.core.profiles:memberProfile(selected.guid)
        local current = selected.guid == self.core.identity.guid
        allowActions = not current and self.profileView.page == 1 and not self.profileSection
        local talents = saved and saved.talents
        local combat = saved and saved.combat
        local skills = type(combat) == "table" and combat.skills
        local recipes = saved and saved.recipes
        allowTalents = current or type(talents) == "table" or type(skills) == "table"
        allowRecipes = current or type(recipes) == "table"
        if
            (self.profileSection == "talents" and not allowTalents)
            or (self.profileSection == "recipes" and not allowRecipes)
        then
            self.profileSection = nil
        end
        allowLink = current and saved ~= nil and self.profileView.page == 1 and self.profileSection == nil
        self.talentsToggle:SetText(self.profileSection == "talents" and L.profileSummary or L.profileTalents)
        self.recipesToggle:SetText(self.profileSection == "recipes" and L.profileSummary or L.profileRecipes)
        if self.profileSection == "talents" then
            lines, pages = self.profileView:talentLines(talents, skills)
        elseif self.profileSection == "recipes" then
            lines, pages = self.profileView:recipeLines(recipes, current)
        else
            if current or (saved and type(saved.equipment) == "table") then
                pages = addon.ProfileView.equipmentPages
            end
            self.profileView.page = math.min(self.profileView.page, pages)
            lines = self.profileView:summaryLines(selected, saved, current)
        end
    end
    local content = table.concat(lines, "\n")
    if self.memberProfile:GetText() ~= content then
        self.memberProfile:SetText(content)
    end
    self:setProfileControls(allowTalents, allowRecipes, allowLink, allowActions)
    if not selected or self.profileSection ~= "recipes" then
        self.profileView:clear()
    end
    return pages
end

local function sameDirectory(cache, members, filters, revision)
    if not cache or cache.revision ~= revision or (cache.members == nil) ~= (members == nil) then
        return false
    end
    if cache.members ~= members then
        if #cache.members ~= #members then
            return false
        end
        for index, member in ipairs(members) do
            if cache.members[index] ~= member then
                return false
            end
        end
    end
    for key, value in pairs(cache.filters) do
        if filters[key] ~= value then
            return false
        end
    end
    for key, value in pairs(filters) do
        if cache.filters[key] ~= value then
            return false
        end
    end
    return true
end

function MembersView:directory(members)
    local filters = {
        presence = self.memberFilter,
        class = self.memberClassFilter,
        rank = self.memberRankFilter,
        profession = self.memberProfessionFilter ~= "artisans" and self.memberProfessionFilter,
        artisans = self.memberProfessionFilter == "artisans" and self.artisanFor,
        role = self.memberCombatFilter,
        recipe = self.memberRecipeQuery,
        minimum = self.memberMinLevel,
        maximum = self.memberMaxLevel,
        name = self.memberQuery,
        sort = self.memberSort,
        descending = self.memberDescending,
    }
    local cache, revision = self.directoryCache, self.core.upgrades.revision
    if sameDirectory(cache, members, filters, revision) then
        return cache.rows, cache.problem, cache.active
    end
    local rows, problem, active = Directory.select(members, filters, self.profileFor)
    self.directoryCache = {
        members = members,
        filters = filters,
        revision = revision,
        rows = rows,
        problem = problem,
        active = active,
    }
    return rows, problem, active
end

function MembersView:renderDirectory(members, full)
    self.heading:SetText(L.members)
    self.membersFilter:SetText(L.membersFilter[self.memberFilter])
    local filtered, problem, active = self:directory(members)
    local pages = math.max(1, math.ceil(#filtered / MEMBERS_PER_PAGE))
    self.membersPage = math.max(1, math.min(self.membersPage, pages))
    local summary
    if not members then
        summary = L.membersPending
    elseif problem == "invalidLevels" then
        summary = L.membersInvalidLevels
    elseif #members == 0 then
        summary = L.membersEmpty
    elseif #filtered == 0 then
        summary = L.membersNoMatches
    else
        summary = (full and L.membersFull or L.membersLimited):format(#members)
        if active then
            summary = L.membersFiltered:format(summary, #filtered)
        end
    end
    self.membersSummary:SetText(summary)
    return filtered, pages
end

function MembersView:renderRows(filtered)
    local start = (self.membersPage - 1) * MEMBERS_PER_PAGE
    for index, cells in ipairs(self.membersRows) do
        local member = filtered[start + index]
        cells.member = member
        cells.hit:SetShown(member ~= nil)
        cells.shade:SetShown(member ~= nil)
        cells[1]:SetText(member and display(member.target) or "")
        cells[2]:SetText(member and (member.level and tostring(member.level) or L.none) or "")
        cells[3]:SetText(member and (member.className and display(member.className) or L.none) or "")
        cells[4]:SetText(
            member and (member.rankLabel and display(member.rankLabel) or L.memberRankUnknown) or ""
        )
        cells[5]:SetText(member and memberStatus(member) or "")
    end
end

function MembersView:selectedMember(members)
    local selected
    if self.memberGuid and members then
        for _, member in ipairs(members) do
            if member.guid == self.memberGuid then
                selected = member
                break
            end
        end
        if not selected then
            self.memberGuid = nil
        end
    end
    return selected
end

function MembersView:refresh()
    if not self.pane:IsShown() then
        return
    end
    self:layout()
    local members, full = self.core:visibleMembers()
    local selected = self:selectedMember(members)
    local profile = self.memberGuid ~= nil
    self:setProfileMode(profile)
    if profile then
        local pages = self:renderProfile(selected)
        self:renderRows({})
        self:memberPageControls(self.profileView.page, pages)
    else
        self:setProfileControls(false, false, false, false)
        self.profileView:clear()
        local filtered, pages = self:renderDirectory(members, full)
        self:renderRows(filtered)
        self:memberPageControls(self.membersPage, pages)
    end
end
