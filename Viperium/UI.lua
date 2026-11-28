local _, addon = ...
local L = addon.L
local commands = L.commands
local MEMBERS_PER_PAGE = 10
local EQUIPMENT_PER_PAGE = 10
local TALENTS_PER_PAGE = 10
local presenceOrder = { memberStatusOnline = 1, memberStatusMobile = 2, memberStatusOffline = 3 }
local UI = {}
UI.__index = UI
addon.UI = UI

local function button(parent, label, width, onClick)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 24)
    control:SetText(label)
    control:SetScript("OnClick", onClick)
    return control
end

local function backdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(0.078, 0.106, 0.094, 0.98)
    frame:SetBackdropBorderColor(0.76, 0.64, 0.42, 0.9)
end

local function printLine(message)
    print(L.title .. " — " .. message)
end

local function tooltip(frame, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function UI.new(core)
    local self = setmetatable({ core = core, page = "overview" }, UI)
    core.toast = function(key)
        self:notify(key)
    end
    return self
end

function UI:attachMinimap()
    if self.minimap or not Minimap then
        return
    end
    local control = button(Minimap, L.title:sub(1, 1), 28, function()
        self:toggle()
    end)
    control:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 4, -1)
    control:SetFrameStrata("MEDIUM")
    tooltip(control, L.minimap)
    self.minimap = control
end

function UI:saveBounds()
    local settings = self.core.settings
    if settings then
        local x, y = self.frame:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            settings.window =
                { width = self.frame:GetWidth(), height = self.frame:GetHeight(), x = x - cx, y = y - cy }
        end
    end
end

function UI:build()
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    self.frame = frame
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(680, 440, 1100, 760)
    local bounds = self.core.settings and self.core.settings.window
    local function dimension(key, minimum, maximum, default)
        local value = type(bounds) == "table" and bounds[key]
        return type(value) == "number" and value >= minimum and value <= maximum and value or default
    end
    frame:SetSize(dimension("width", 680, 1100, 740), dimension("height", 440, 760, 480))
    frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        dimension("x", -8192, 8192, 0),
        dimension("y", -8192, 8192, 0)
    )
    backdrop(frame)

    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(53)
    local fill = titleBar:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.196, 0.412, 0.306, 1)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", 18, 0)
    title:SetText(L.title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("RIGHT", titleBar, "RIGHT", -10, 0)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    local navigation = { "overview", "members", "notifications", "diagnostics", "administration" }
    self.tabs = {}
    for index, page in ipairs(navigation) do
        local tab = button(frame, L[page], 148, function()
            self.page = page
            self:refresh()
        end)
        tab:SetPoint("TOPLEFT", 16, -62 - 32 * index)
        self.tabs[page] = tab
    end

    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 190, -70)
    self.heading = heading
    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 56)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetSpacing(3)
    self.body = body
    self:buildMembers(frame, heading)

    local action = button(frame, L.discover, 234, function()
        local status
        if self.page == "notifications" then
            local settings = self.core.settings
            local current = addon.Notifications.mode(settings)
            settings.noticeMode = ({ popup = "center", center = "off", off = "popup" })[current]
            if settings.noticeMode ~= "popup" then
                self.pendingToast = nil
                if self.toast then
                    self.toast:Hide()
                end
            end
        elseif self.page == "administration" then
            status = self.core:defaultRanks()
        else
            status = self.core:discover()
        end
        if status then
            printLine(L[status])
        end
        self:refresh()
    end)
    action:SetPoint("BOTTOMLEFT", 190, 20)
    self.action = action
    local adminStatus = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    adminStatus:SetText(L.adminCheckingRoster)
    self.adminStatus = adminStatus
    local resize = CreateFrame("Button", nil, frame)
    resize:SetSize(20, 20)
    resize:SetPoint("BOTTOMRIGHT", -4, 4)
    resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resize:RegisterForDrag("LeftButton")
    resize:SetScript("OnDragStart", function()
        frame:StartSizing("BOTTOMRIGHT")
    end)
    resize:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    tooltip(resize, L.resize)
end

local function display(text)
    return (text:gsub("%c", " "):gsub("|", "||"))
end

local function professionRows(profile)
    local professions = profile and profile.professions
    local values = type(professions) == "table" and professions.values
    return type(values) == "table" and values or {}
end

local function combatRole(profile)
    local combat = profile and profile.combat
    if type(combat) == "table" then
        return combat.preferred or combat.role
    end
end

function UI:buildMemberFilters(pane)
    local function dropdown(key, field, labelField, offset, allLabel, optionLabel, top)
        self[key] = false
        local control = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
        if offset then
            control:SetPoint("TOPLEFT", offset, top or -26)
        else
            control:SetPoint("TOPLEFT", self.membersFilter, "TOPRIGHT", 7, 0)
        end
        control:SetSize(offset and 129 or 145, 22)
        control:SetupMenu(function(_, menu)
            local function selected(value)
                return self[key] == value
            end
            local function selectValue(value)
                self[key], self.membersPage = value, 1
                self:refresh()
            end
            menu:CreateRadio(allLabel, selected, selectValue, false)
            local choices, labels = {}, {}
            local function add(value, label)
                if value and label and not labels[value] then
                    choices[#choices + 1], labels[value] = value, label
                end
            end
            for _, member in ipairs(self.core:visibleMembers() or {}) do
                if field == "professions" then
                    for _, skill in ipairs(professionRows(self.core:memberProfile(member.guid))) do
                        if
                            type(skill) == "table"
                            and addon.isInteger(skill.id, 1, 4294967295)
                            and type(skill.name) == "string"
                        then
                            add(skill.id, skill.name)
                        end
                    end
                elseif field == "combat" then
                    local role = combatRole(self.core:memberProfile(member.guid))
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
        dropdown("memberClassFilter", "className", "className", 0, L.membersAllClasses, L.membersClassOption)
    local rank =
        dropdown("memberRankFilter", "rankOrder", "rankLabel", 136, L.membersAllRanks, L.membersRankOption)
    local profession = dropdown(
        "memberProfessionFilter",
        "professions",
        nil,
        nil,
        L.membersAllProfessions,
        L.membersProfessionOption
    )
    local role = dropdown("memberCombatFilter", "combat", nil, 0, L.membersAllCombatRoles, "%s", -52)
    local levels = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    levels:SetPoint("TOPLEFT", 274, -32)
    levels:SetText(L.membersLevelRange)
    local function levelInput(key, relative)
        local field = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
        field:SetSize(35, 22)
        field:SetPoint("LEFT", relative, "RIGHT", 10, 0)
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
    local minimum = levelInput("memberMinLevel", levels)
    local maximum = levelInput("memberMaxLevel", minimum)
    local recipeLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    recipeLabel:SetPoint("TOPLEFT", 136, -58)
    recipeLabel:SetText(L.membersRecipeSearch)
    local recipe = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    recipe:SetSize(160, 22)
    recipe:SetPoint("LEFT", recipeLabel, "RIGHT", 10, 0)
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
end

function UI:buildCharacterLinks(pane)
    local chooser = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    chooser:SetSize(186, 22)
    chooser:SetPoint("TOPRIGHT", 0, -28)
    chooser:SetupMenu(function(_, menu)
        local me = self.core.identity and self.core.identity.guid
        if not me or me ~= self.memberGuid or not self.core:localProfile(me) then
            return
        end
        local role, main = self.core:characterLink(me)
        local function selected(guid)
            return (role and main.guid or false) == guid
        end
        local function selectMain(guid)
            if not self.core:setMainCharacter(guid) then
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
                if member.guid ~= me and self.core:localProfile(member.guid) then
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
        local profile = guid and guid == self.memberGuid and self.core:localProfile(guid)
        if not profile then
            return
        end
        local function selected(value)
            local combat = profile.combat
            return (type(combat) == "table" and combat.preferred or false) == value
        end
        local function set(value)
            self.core:setPreferredRole(value)
            self:refresh()
        end
        menu:CreateRadio(L.profileAutomaticRole, selected, set, false)
        for _, value in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            menu:CreateRadio(L.combatRoles[value], selected, set, value)
        end
    end)
    self.roleOverride = role
end

function UI:buildMembers(frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 20)
    pane:Hide()
    self.membersPane, self.membersPage, self.memberQuery, self.memberFilter = pane, 1, "", "all"
    self.memberSort, self.memberDescending = "nameKey", false

    local searchLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    searchLabel:SetPoint("TOPLEFT", 0, -6)
    searchLabel:SetText(L.membersSearch)
    self.membersSearchLabel = searchLabel
    local search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    search:SetPoint("TOPLEFT", searchLabel, "TOPRIGHT", 10, 6)
    search:SetSize(112, 22)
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
    filter:SetPoint("TOPLEFT", search, "TOPRIGHT", 12, 1)
    self.membersFilter = filter
    self:buildMemberFilters(pane)

    local summary = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
        local label = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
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
        hit:SetScript("OnClick", function()
            if cells.member then
                self.memberGuid, self.profilePage = cells.member.guid, 1
                self.profileSection = nil
                self.core:requestMemberProfile(cells.member.guid)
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
        self.profilePage = 1
        if self.profileSection and self.core.identity and self.memberGuid == self.core.identity.guid then
            self.core:markProfileDirty("talents")
        end
        self:refresh()
    end)
    self.talentsToggle:SetPoint("TOPRIGHT")
    self.recipesToggle = button(pane, L.profileRecipes, 98, function()
        self.profileSection = self.profileSection ~= "recipes" and "recipes" or nil
        self.profilePage = 1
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
    self.membersBack = button(pane, L.membersBack, 144, function()
        self.memberGuid = nil
        self:refresh()
    end)
    self.membersBack:SetPoint("BOTTOMRIGHT")

    self.membersPrevious = button(pane, L.membersPrevious, 94, function()
        local key = self.memberGuid and "profilePage" or "membersPage"
        self[key] = self[key] - 1
        self:refresh()
    end)
    self.membersPrevious:SetPoint("BOTTOMLEFT")
    self.membersNext = button(pane, L.membersNext, 124, function()
        local key = self.memberGuid and "profilePage" or "membersPage"
        self[key] = self[key] + 1
        self:refresh()
    end)
    self.membersNext:SetPoint("BOTTOMLEFT", 174, 0)
    self.membersPageText = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.membersPageText:SetPoint("CENTER", self.membersPrevious, "RIGHT", 40, 0)
end

local function memberStatus(member)
    local age = member.lastOnline
    if not age then
        return L[member.presence]
    end
    if age.unit == "recent" then
        return L.memberOfflineRecent
    end
    return L.memberOfflineAge[age.unit][age.value == 1 and 1 or 2]:format(age.value)
end

function UI:memberPageControls(page, pages)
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

local function observedLine(api, observedAt, label)
    if addon.isInteger(observedAt, 1, 4294967295) then
        local time = api:read(api.api.date, L.profileDateFormat, observedAt)
        if type(time) == "string" then
            return (label or L.profileObserved):format(time)
        end
    end
end

function UI:memberTalentLines(talents, skills)
    local valid = type(talents) == "table"
        and type(talents.values) == "table"
        and addon.isInteger(talents.group, 1, 2)
    local talentPages = valid and math.max(1, math.ceil(#talents.values / TALENTS_PER_PAGE)) or 1
    local weapons = {}
    for _, id in ipairs(addon.Profile.weaponSkillIDs) do
        local skill = type(skills) == "table" and skills[id]
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.rank, 0, 65535)
            and addon.isInteger(skill.maximum, skill.rank, 65535)
        then
            weapons[#weapons + 1] = skill
        end
    end
    local pages = talentPages + math.ceil(#weapons / TALENTS_PER_PAGE)
    self.profilePage = math.min(self.profilePage, pages)
    if self.profilePage > talentPages then
        local lines = { L.profileWeaponSkills, "" }
        local first, at = (self.profilePage - talentPages - 1) * TALENTS_PER_PAGE + 1, 0
        for i = first, math.min(#weapons, first + TALENTS_PER_PAGE - 1) do
            local skill = weapons[i]
            lines[#lines + 1] = L.profileProfessionRank:format(display(skill.name), skill.rank, skill.maximum)
            if addon.isInteger(skill.observedAt, 1, 4294967295) then
                at = math.max(at, skill.observedAt)
            end
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = observedLine(self.core.platform, at)
        return lines, pages
    end
    if not valid then
        return { L.profileTalents, "", L.profileUnknown }, pages
    end
    local lines = { L.profileTalents, "", L.profileTalentGroup:format(talents.group) }
    local first = (self.profilePage - 1) * TALENTS_PER_PAGE + 1
    for index = first, math.min(#talents.values, first + TALENTS_PER_PAGE - 1) do
        local talent = talents.values[index]
        if
            type(talent) == "table"
            and addon.isInteger(talent.rank, 1, 255)
            and addon.isInteger(talent.entryID, 1, 4294967295)
        then
            local name = addon.Profile.talentName(self.core.platform, talent)
            lines[#lines + 1] = L.profileTalentRank:format(
                name and display(name) or L.profileTalentID:format(talent.entryID),
                talent.rank
            )
        end
    end
    if #talents.values == 0 then
        lines[#lines + 1] = L.profileTalentsEmpty
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, talents.observedAt)
    return lines, pages
end

function UI:memberRecipeLines(recipes, current)
    if type(recipes) ~= "table" then
        self.profilePage = 1
        return { L.profileRecipes, "", current and L.profileRecipesPending or L.profileUnknown }, 1
    end
    if self.recipeSource ~= recipes then
        local rows = {}
        for _, group in pairs(recipes) do
            if type(group) == "table" and type(group.name) == "string" and type(group.values) == "table" then
                for id, recipe in pairs(group.values) do
                    if
                        addon.isInteger(id, 1, 4294967295)
                        and type(recipe) == "table"
                        and type(recipe.name) == "string"
                    then
                        rows[#rows + 1] = {
                            id = id,
                            profession = group.name,
                            name = recipe.name,
                            observedAt = recipe.observedAt,
                            output = recipe.output,
                        }
                    end
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.profession ~= b.profession then
                return a.profession < b.profession
            elseif a.name ~= b.name then
                return a.name < b.name
            end
            return a.id < b.id
        end)
        self.recipeSource, self.recipeRows = recipes, rows
    end
    local rows = self.recipeRows
    local pages = math.max(1, math.ceil(#rows / MEMBERS_PER_PAGE))
    self.profilePage = math.min(self.profilePage, pages)
    local lines = { L.profileRecipeCount:format(#rows), "" }
    local first, observedAt = (self.profilePage - 1) * MEMBERS_PER_PAGE + 1, 0
    for i = first, math.min(#rows, first + MEMBERS_PER_PAGE - 1) do
        local row = rows[i]
        local line = L.profileRecipeLine:format(display(row.profession), display(row.name))
        local output = row.output
        if type(output) == "table" and addon.isInteger(output.item, 1, 4294967295) then
            local quantity = output.minimum == output.maximum and tostring(output.maximum)
                or (tostring(output.minimum) .. "–" .. tostring(output.maximum))
            line = L.profileRecipeOutput:format(line, output.item, quantity)
        end
        lines[#lines + 1] = line
        if addon.isInteger(row.observedAt, 1, 4294967295) then
            observedAt = math.max(observedAt, row.observedAt)
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, observedAt)
    return lines, pages
end

function UI:memberProfileLines(member, saved, current)
    if self.profilePage == 1 then
        local race = self.core.platform:memberRaceName(member)
        local lines = {
            L.profileClass:format(member.className and display(member.className) or L.profileUnknown),
            L.profileRace:format(race and display(race) or L.profileUnknown),
            L.profileLevel:format(member.level or L.profileUnknown),
            L.profileRank:format(member.rankLabel and display(member.rankLabel) or L.memberRankUnknown),
            L.profilePresence:format(memberStatus(member)),
        }
        local role, main = self.core:characterLink(member.guid)
        if not role and saved and saved.syncedAt and type(saved.link) == "table" then
            main = self.core.roster.members[saved.link.main]
            if main and main.target then
                role = main.guid == member.guid and "main" or "alt"
            end
        end
        if role then
            lines[#lines + 1] = role == "main" and L.profileCharacterMain
                or L.profileCharacterAlt:format(display(main.target))
        end
        if saved then
            lines[#lines + 1] = observedLine(self.core.platform, saved.syncedAt, L.profileReceived)
            if member.presence == "memberStatusOffline" then
                lines[#lines + 1] = observedLine(self.core.platform, saved.lastLogoutAt, L.profileLogout)
            end
            local combat = saved.combat
            local label = L.combatRoles[combatRole(saved)]
            if label then
                lines[#lines + 1] = L.profileCombatRole:format(label)
            end
            if type(combat) == "table" and type(combat.name) == "string" then
                lines[#lines + 1] = L.profileSpecialization:format(display(combat.name))
            end
        end
        local professions = saved and saved.professions
        if current or professions then
            lines[#lines + 1] = ""
            lines[#lines + 1] = current and L.profileProfessions
                or (saved and saved.syncedAt and L.profileReceivedProfessions or L.profileSavedProfessions)
            if type(professions) == "table" and type(professions.values) == "table" then
                for _, row in ipairs(professions.values) do
                    if
                        type(row) == "table"
                        and type(row.name) == "string"
                        and addon.isInteger(row.rank, 0, 65535)
                        and addon.isInteger(row.maximum, 1, 65535)
                    then
                        local line = L.profileProfessionRank:format(display(row.name), row.rank, row.maximum)
                        if row.observedAt ~= professions.observedAt then
                            line = L.profilePreviousReading:format(line)
                        end
                        lines[#lines + 1] = line
                    end
                end
                lines[#lines + 1] = observedLine(self.core.platform, professions.observedAt)
            else
                lines[#lines + 1] = L.profileUnknown
            end
        end
        return lines
    end
    local lines = {
        current and L.profileEquipment
            or (saved and saved.syncedAt and L.profileReceivedEquipment or L.profileSavedEquipment),
        "",
    }
    local slots = addon.Profile.slots
    local equipment = saved and saved.equipment
    local first = (self.profilePage - 2) * EQUIPMENT_PER_PAGE + 1
    local observedAt = 0
    for index = first, math.min(#slots, first + EQUIPMENT_PER_PAGE - 1) do
        local slot = slots[index]
        local item = type(equipment) == "table" and equipment[slot]
        local name = L.profileUnknown
        if type(item) == "table" then
            if item.id == false then
                name = L.profileEmptySlot
            elseif addon.isInteger(item.id, 1, 4294967295) then
                local title = type(item.link) == "string" and item.link:match("|h%[(.-)%]|h")
                name = title and display(title) or L.profileItemID:format(item.id)
            end
            if addon.isInteger(item.observedAt, 1, 4294967295) then
                observedAt = math.max(observedAt, item.observedAt)
            end
        end
        lines[#lines + 1] = L.profileSlotItem:format(L.equipmentSlots[slot], name)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, observedAt)
    return lines
end

local function sortMembers(rows, field, descending)
    if field == "nameKey" and not descending then
        return -- Platform already orders the roster by name.
    end
    table.sort(rows, function(a, b)
        local left, right = a[field], b[field]
        if field == "presence" then
            left, right = presenceOrder[left], presenceOrder[right]
        end
        if left == right then
            return a.nameKey < b.nameKey
        elseif left == nil or right == nil then
            return left ~= nil
        elseif descending then
            return left > right
        end
        return left < right
    end)
end

local function matchesProfession(core, member, id)
    for _, skill in ipairs(professionRows(core:memberProfile(member.guid))) do
        if type(skill) == "table" and skill.id == id then
            return true
        end
    end
    return false
end

local function matchesRecipe(profile, query)
    local recipes = profile and profile.recipes
    if type(recipes) ~= "table" then
        return false
    end
    local recipeID = tonumber(query:match("|hspell:(%d+)") or query:match("|henchant:(%d+)"))
    local outputID = tonumber(query:match("|hitem:(%d+)"))
    local numeric = tonumber(query:match("^%d+$"))
    for _, group in pairs(recipes) do
        if type(group) == "table" and type(group.values) == "table" then
            for id, recipe in pairs(group.values) do
                local output = type(recipe) == "table" and recipe.output
                if
                    id == recipeID
                    or id == numeric
                    or (type(output) == "table" and output.item and (output.item == outputID or output.item == numeric))
                    or (
                        not recipeID
                        and not outputID
                        and not numeric
                        and type(recipe) == "table"
                        and type(recipe.name) == "string"
                        and addon.asciiLower(recipe.name):find(query, 1, true)
                    )
                then
                    return true
                end
            end
        end
    end
    return false
end

function UI:refreshMembers(members, full)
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
    local profile = self.memberGuid ~= nil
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

    local filtered, pages = {}, 1
    local allowTalents, allowRecipes, allowLink = false, false, false
    local allowActions = false
    if profile then
        self.heading:SetText(selected and display(selected.target) or L.members)
        local lines = { L.membersPending }
        if selected then
            local saved = self.core:memberProfile(selected.guid)
            local current = selected.guid == self.core.identity.guid
            allowActions = not current and self.profilePage == 1 and not self.profileSection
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
            allowLink = current and saved ~= nil and self.profilePage == 1 and self.profileSection == nil
            self.talentsToggle:SetText(
                self.profileSection == "talents" and L.profileSummary or L.profileTalents
            )
            self.recipesToggle:SetText(
                self.profileSection == "recipes" and L.profileSummary or L.profileRecipes
            )
            if self.profileSection == "talents" then
                lines, pages = self:memberTalentLines(talents, skills)
            elseif self.profileSection == "recipes" then
                lines, pages = self:memberRecipeLines(recipes, current)
            else
                if current or (saved and type(saved.equipment) == "table") then
                    pages = 1 + math.ceil(#addon.Profile.slots / EQUIPMENT_PER_PAGE)
                end
                self.profilePage = math.min(self.profilePage, pages)
                lines = self:memberProfileLines(selected, saved, current)
            end
        end
        local content = table.concat(lines, "\n")
        if self.memberProfile:GetText() ~= content then
            self.memberProfile:SetText(content)
        end
    else
        self.heading:SetText(L.members)
        local presence = ({ online = "memberStatusOnline", offline = "memberStatusOffline" })[self.memberFilter]
        local class, rank = self.memberClassFilter, self.memberRankFilter
        local profession = self.memberProfessionFilter
        local role, recipe = self.memberCombatFilter, self.memberRecipeQuery
        local minimum, maximum = self.memberMinLevel, self.memberMaxLevel
        local levelFilter = minimum ~= nil or maximum ~= nil
        local invalidLevels = levelFilter
            and (
                not addon.isInteger(minimum or 1, 1, 255)
                or not addon.isInteger(maximum or 255, 1, 255)
                or (minimum or 1) > (maximum or 255)
            )
        self.membersFilter:SetText(L.membersFilter[self.memberFilter])
        for _, member in ipairs(members or {}) do
            if
                not invalidLevels
                and (not presence or member.presence == presence)
                and (not class or member.className == class)
                and (not rank or member.rankOrder == rank)
                and (not levelFilter or (member.level and member.level >= (minimum or 1) and member.level <= (maximum or 255)))
                and member.nameKey:find(self.memberQuery, 1, true)
                and (not profession or matchesProfession(self.core, member, profession))
                and (not role or combatRole(self.core:memberProfile(member.guid)) == role)
                and (recipe == "" or matchesRecipe(self.core:memberProfile(member.guid), recipe))
            then
                filtered[#filtered + 1] = member
            end
        end
        sortMembers(filtered, self.memberSort, self.memberDescending)
        pages = math.max(1, math.ceil(#filtered / MEMBERS_PER_PAGE))
        self.membersPage = math.max(1, math.min(self.membersPage, pages))
        local summary
        if not members then
            summary = L.membersPending
        elseif invalidLevels then
            summary = L.membersInvalidLevels
        elseif #members == 0 then
            summary = L.membersEmpty
        elseif #filtered == 0 then
            summary = L.membersNoMatches
        else
            summary = (full and L.membersFull or L.membersLimited):format(#members)
            if
                presence
                or class
                or rank
                or profession
                or role
                or levelFilter
                or recipe ~= ""
                or self.memberQuery ~= ""
            then
                summary = L.membersFiltered:format(summary, #filtered)
            end
        end
        self.membersSummary:SetText(summary)
    end
    self.talentsToggle:SetShown(allowTalents)
    self.recipesToggle:SetShown(allowRecipes)
    self.contactMember:SetShown(allowActions)
    self.inviteMember:SetShown(allowActions)
    local linkWasVisible = self.characterLinks:IsShown()
    self.characterLinks:SetShown(allowLink)
    self.roleOverride:SetShown(allowLink)
    if allowLink and not linkWasVisible then
        self.characterLinks:GenerateMenu()
        self.roleOverride:GenerateMenu()
    end
    if not selected or self.profileSection ~= "recipes" then
        self.recipeSource, self.recipeRows = nil, nil
    end
    local start = (self.membersPage - 1) * MEMBERS_PER_PAGE
    for index, cells in ipairs(self.membersRows) do
        local member = filtered[start + index]
        cells.member = member
        cells.hit:SetShown(member ~= nil)
        cells[1]:SetText(member and display(member.target) or "")
        cells[2]:SetText(member and (member.level and tostring(member.level) or L.none) or "")
        cells[3]:SetText(member and (member.className and display(member.className) or L.none) or "")
        cells[4]:SetText(
            member and (member.rankLabel and display(member.rankLabel) or L.memberRankUnknown) or ""
        )
        cells[5]:SetText(member and memberStatus(member) or "")
    end
    self:memberPageControls(profile and self.profilePage or self.membersPage, pages)
end

function UI:adminLines(authority)
    local core = self.core
    local master = core.master
    local lines = {}
    if authority == "master" then
        local mapping = addon.Permissions.rankMapping(core.roster, master)
        lines = {
            master and L.rankMappingSaved or mapping and L.rankMappingAutomatic or L.rankMappingUnavailable,
            L.mapCommand,
            L.delegateCommand,
        }
        local native, byKey = {}, {}
        for order = 2, 32 do
            local rank = core.roster.ranks[order]
            if rank then
                local label = display(rank.label)
                native[#native + 1] = ("%d %s"):format(order, label)
                byKey[rank.key] = label
            end
        end
        lines[#lines + 1] = L.nativeRanks:format(#native > 0 and table.concat(native, ", ") or L.none)
        for role = 2, 6 do
            local key = mapping and mapping[role - 1]
            lines[#lines + 1] = L.mapLine:format(role, L.rankNames[role], key and byKey[key] or L.none)
        end
        local member = master and master.delegate and core.roster.members[master.delegate]
        local active = member and addon.Permissions.canManage(core.roster, master, member.guid) == "deputy"
        lines[#lines + 1] =
            L.delegateStatus:format(active and member.target and display(member.target) or L.none)
    end
    lines[#lines + 1] = L.capCommand
    local caps = core.deputy and core.deputy.caps or master and master.caps or addon.Permissions.defaultCaps
    for i, definition in ipairs(addon.Permissions.capabilities) do
        local level = tonumber(caps:sub(i, i))
        lines[#lines + 1] = L.capLine:format(
            L[definition.label],
            L.capabilityCodes[definition.key],
            L.rankNames[level] or L.off
        )
    end
    return lines
end

function UI:refresh()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local core = self.core
    local authority = core:manage()
    local identity, previous = core.identity, self.adminIdentity
    local sameIdentity = identity
        and previous
        and identity.key == previous.key
        and identity.guid == previous.guid
    if not sameIdentity then
        self.adminDetails = nil
    end
    -- Retain the last verified display during refreshes. The core still
    -- requires fresh authority for edits.
    local awaitingRoster = not authority
        and core.state == "authorized"
        and not core.roster
        and sameIdentity
        and core.platform:matches(identity)
    if authority then
        self.adminIdentity = identity
    elseif not awaitingRoster then
        self.adminIdentity, self.adminDetails = nil, nil
    end
    self.tabs.administration:SetShown(self.adminIdentity ~= nil)
    local memberAccess = core.state == "authorized"
    if not memberAccess then
        self.memberGuid = nil
        self.memberProfile:SetText("")
    end
    self.tabs.members:SetShown(memberAccess)
    if
        (self.page == "administration" and not self.adminIdentity)
        or (self.page == "members" and not memberAccess)
    then
        self.page = "overview"
    end
    for page, tab in pairs(self.tabs) do
        tab:SetEnabled(page ~= self.page and (page ~= "administration" or authority ~= nil))
    end
    local lines, label
    local showMembers = self.page == "members"
    if not showMembers then
        self.heading:SetText(L[self.page])
    end
    self.membersPane:SetShown(showMembers)
    self.body:SetShown(not showMembers)
    if showMembers then
        self:refreshMembers(core:visibleMembers())
        lines = {}
    elseif self.page == "diagnostics" then
        lines = core:report()
    elseif self.page == "administration" then
        if authority then
            lines = self:adminLines(authority)
            local automatic = core.roster.automaticRanks
            if
                authority == "master"
                and automatic
                and core.master
                and table.concat(core.master.ranks, ",") ~= table.concat(automatic, ",")
            then
                label = L.defaultRanks
            end
            self.adminDetails = { lines = lines, label = label }
        elseif self.adminDetails then
            lines, label = self.adminDetails.lines, self.adminDetails.label
        else
            lines = {}
        end
    elseif self.page == "notifications" then
        lines = {}
        local items = addon.Notifications.list(core.settings, core.character, core.platform:serverTime())
        for i = #items, math.max(1, #items - 8), -1 do
            lines[#lines + 1] = L[items[i].key]
        end
        if #lines == 0 then
            lines[1] = L.noNotifications
        end
        if core.settings then
            label = L.notificationMode:format(L[addon.Notifications.mode(core.settings)])
        end
    else
        lines = { L.status:format(L[core.reason]) }
        local role = core:role()
        if role then
            lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
        end
        if core.reason == "needsHash" then
            lines[#lines + 1] = L.configHelp
        elseif core:ready() and core.sync then
            lines[#lines + 1] = L.reportPeers:format(core.sync.peerCount)
            if core.sync.peerCount == 0 then
                lines[#lines + 1] = L.noPeers
            end
            label = L.discover
        end
    end
    local content = table.concat(lines, "\n")
    if self.body:GetText() ~= content then
        self.body:SetText(content)
    end
    local adminWaiting = self.page == "administration" and authority == nil
    self.adminStatus:SetShown(adminWaiting)
    self.action:SetEnabled(not adminWaiting)
    self.action:SetShown(label ~= nil)
    if label then
        self.action:SetText(label)
    end
end

function UI:show()
    if not self.frame then
        self:build()
    end
    self.frame:Show()
    self:refresh()
end

function UI:toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:show()
    end
end

function UI:notify(key)
    if self.core.platform:inCombat() then
        self.pendingToast = key
        return
    end
    if not self.toast then
        local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetFrameStrata("DIALOG")
        frame:SetSize(350, 52)
        frame:SetPoint("TOP", UIParent, "TOP", 0, -132)
        backdrop(frame)
        local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOPLEFT", 12, -10)
        body:SetPoint("BOTTOMRIGHT", -12, 10)
        self.toast, self.toastBody = frame, body
    end
    local marker = {}
    self.toastMarker = marker
    self.toastBody:SetText(L[key])
    self.toast:Show()
    C_Timer.After(5, function()
        if self.toastMarker == marker then
            self.toast:Hide()
        end
    end)
end

function UI:combatEnded()
    local key = self.pendingToast
    self.pendingToast = nil
    if key and addon.Notifications.mode(self.core.settings) == "popup" then
        self:notify(key)
    end
end

function UI:command(input)
    local command, args = addon.trim(input):match("^(%S+)%s*(.*)$")
    command = command and addon.asciiLower(command)
    local core, status = self.core
    if not command then
        self:toggle()
    elseif command == commands.diagnostics then
        self.page = "diagnostics"
        self:show()
        for _, line in ipairs(core:report()) do
            printLine(line)
        end
    elseif command == commands.hash then
        local digest = core:hash()
        printLine(digest and L.hashOutput:format(digest) or L.hashHelp)
    elseif command == commands.authorize then
        status = core:setHash(args)
    elseif command == commands.discover then
        status = core:discover()
    elseif command == commands.mapRank then
        local role, order = args:match("^(%d+)%s+(%d+)$")
        status = core:mapRank(tonumber(role), tonumber(order))
    elseif command == commands.delegate then
        status = core:delegate(args)
    elseif command == commands.capability then
        local token, level = args:match("^([a-z]+)%s+(%d+)$")
        status = "policyInvalid"
        for key, localized in pairs(L.capabilityCodes) do
            if localized == token then
                status = core:changeCapability(key, tonumber(level))
                break
            end
        end
    else
        status = "help"
    end
    if status then
        printLine(L[status])
    end
    self:refresh()
end
