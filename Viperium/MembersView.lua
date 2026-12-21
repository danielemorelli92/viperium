local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local Widgets, ProfileView = addon.Widgets, addon.ProfileView
local display, memberStatus = Widgets.display, ProfileView.memberStatus
local rowHeight, maxRows = 27, 21
local advancedKeys = {
    "memberClassFilter",
    "memberRankFilter",
    "memberProfessionFilter",
    "memberCombatFilter",
    "memberMinLevel",
    "memberMaxLevel",
    "memberRecipeQuery",
}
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
    }, MembersView)
    self.profileFor = function(guid)
        return core.profiles:memberProfile(guid)
    end
    self.artisanFor = function(guid)
        return core.crafting:isArtisan(guid)
    end
    self:build(frame, heading, openCrafting, openComparison)
    return self
end

function MembersView:clearSelection()
    self.memberGuid = nil
    self.profileView:clear()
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
                if value == "artisans" and not addon.pageAvailable("crafting") then
                    return
                end
                self[key], self.membersPage = value, 1
                self:refresh()
            end
            menu:CreateRadio(allLabel, selected, selectValue, false)
            if field == "professions" and addon.pageAvailable("crafting") then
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
    local levels = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    levels:SetText(L.membersLevelRange)
    local minimum = self:input(pane, 3, function(value)
        self.memberMinLevel = value ~= "" and (tonumber(value) or 0) or nil
    end)
    local maximum = self:input(pane, 3, function(value)
        self.memberMaxLevel = value ~= "" and (tonumber(value) or 0) or nil
    end)
    for _, field in ipairs({ minimum, maximum }) do
        field:SetWidth(34)
        field:SetNumeric(true)
    end
    local reset = Widgets.button(pane, L.membersResetFilters, 85, function()
        self:resetFilters()
    end)
    local recipeLabel = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    recipeLabel:SetText(L.membersRecipeSearch)
    local recipe = self:input(pane, 160, function(value)
        self.memberRecipeQuery = addon.asciiLower(addon.trim(value))
    end)
    self.advancedDropdowns = { class, rank, profession, role }
    self.advancedInputs = { minimum, maximum, recipe }
    self.resetButton = reset
    self.levelLabel = levels
    self.recipeLabel = recipeLabel
end

function MembersView:input(parent, length, update)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetHeight(22)
    field:SetMaxLetters(length)
    field:SetAutoFocus(false)
    field:SetScript("OnTextChanged", function(box)
        update(box:GetText() or "")
        if not self.resetting then
            self.membersPage = 1
            self:refresh()
        end
    end)
    field:SetScript("OnEscapePressed", field.ClearFocus)
    field:SetScript("OnEnterPressed", field.ClearFocus)
    return field
end

function MembersView:resetFilters()
    self.resetting = true
    for _, key in ipairs(advancedKeys) do
        self[key] = nil
    end
    for _, input in ipairs(self.advancedInputs) do
        input:SetText("")
    end
    self.memberMinLevel, self.memberMaxLevel, self.memberRecipeQuery = nil, nil, ""
    for index, control in ipairs(self.advancedDropdowns) do
        self[advancedKeys[index]] = false
        control:GenerateMenu()
    end
    self.resetting = nil
    self.membersPage = 1
    self:refresh()
end

local columns = {
    { heading = L.memberName, field = "nameKey" },
    { heading = L.memberLevel, field = "level" },
    { heading = L.memberClass, field = "className" },
    { heading = L.memberRank, field = "rankOrder" },
    { heading = L.memberPresence, field = "presence" },
}

function MembersView:buildTable(parent)
    local header = CreateFrame("Frame", nil, parent)
    header:SetHeight(23)
    Theme.rectangle(header, colors.header):SetAllPoints()
    self.tableHeader = header
    self.memberHeaders, self.membersRows = {}, {}
    for _, column in ipairs(columns) do
        local field = column.field
        local control = Theme.surface(header, function()
            self.memberDescending = self.memberSort == field and not self.memberDescending
            self.memberSort, self.membersPage = field, 1
            self:refresh()
        end)
        control:SetHeight(23)
        control.fill:SetColorTexture(unpack(colors.header))
        local label = Theme.label(control, "GameFontHighlightSmall", colors.gold)
        label:SetPoint("LEFT", 0, 0)
        label:SetText(column.heading)
        local arrow = control:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(9, 8)
        arrow:SetPoint("LEFT", label, "RIGHT", 4, 0)
        arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
        self.memberHeaders[field] = { button = control, arrow = arrow }
    end
    for index = 1, maxRows do
        local row = Theme.surface(parent, function(control)
            if control.member then
                self:openMember(control.member.guid)
            end
        end)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * rowHeight - 2)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * rowHeight - 2)
        row:SetHeight(rowHeight - 1)
        row.chevron = Theme.icon(row, "right", 14, colors.muted)
        row.chevron:SetPoint("RIGHT", -4, 0)
        row.marker = Theme.rectangle(row, colors.mint, "ARTWORK")
        row.marker:SetWidth(2)
        row.marker:SetPoint("TOPLEFT")
        row.marker:SetPoint("BOTTOMLEFT")
        for cell = 1, #columns do
            local label = Theme.label(row, "GameFontHighlight", cell == 1 and colors.text or colors.muted)
            label:SetWordWrap(false)
            row[cell] = label
        end
        row:Hide()
        self.membersRows[index] = row
    end
end

function MembersView:build(frame, heading, openCrafting, openComparison)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 20)
    pane:Hide()
    local directory = CreateFrame("Frame", nil, pane)
    directory:SetAllPoints()
    self.pane, self.directoryPane = pane, directory
    self.membersPage, self.memberQuery, self.memberRecipeQuery = 1, "", ""
    self.memberFilter, self.memberSort, self.memberDescending = "online", "nameKey", false
    local searchLabel = Theme.label(directory, "GameFontHighlightSmall", colors.gold)
    searchLabel:SetText(L.membersSearch)
    searchLabel:SetPoint("TOPLEFT", 0, -9)
    self.membersSearch = self:input(directory, 72, function(value)
        self.memberQuery = addon.asciiLower(addon.trim((value:gsub("%-", " "))))
    end)
    self.membersSearch:SetPoint("TOPLEFT", searchLabel, "TOPRIGHT", 10, 6)
    self.filtersToggle = Widgets.button(directory, L.membersMoreFilters, 120, function()
        self.filtersOpen = not self.filtersOpen
        self.membersPage = 1
        self:refresh()
    end)
    self.filtersToggle:SetPoint("TOPRIGHT")
    self.membersSearch:SetPoint("TOPRIGHT", self.filtersToggle, "TOPLEFT", -10, -2)
    self.presence = {}
    local previous
    for _, key in ipairs({ "online", "all", "offline" }) do
        local control = Theme.tab(directory, L.membersFilter[key], 91, function()
            self.memberFilter, self.membersPage = key, 1
            self:refresh()
        end)
        if previous then
            control:SetPoint("LEFT", previous, "RIGHT", 5, 0)
        else
            control:SetPoint("TOPLEFT", 0, -33)
        end
        self.presence[key], previous = control, control
    end
    local summary = Theme.label(directory, "GameFontHighlightSmall", colors.muted)
    summary:SetPoint("LEFT", previous, "RIGHT", 8, 0)
    summary:SetPoint("RIGHT", directory, "TOPRIGHT", 0, -46)
    summary:SetJustifyH("RIGHT")
    summary:SetWordWrap(false)
    self.membersSummary = summary

    local filters = Theme.plate(directory)
    filters:SetPoint("TOPLEFT", 0, -70)
    filters:SetPoint("TOPRIGHT", 0, -70)
    filters:SetHeight(92)
    self.filtersPanel = filters
    self:buildMemberFilters(filters)
    self:buildTable(directory)
    self.empty = Theme.label(directory, "GameFontHighlight", colors.muted)
    self.empty:SetPoint("TOPLEFT", self.tableHeader, "TOPLEFT", 10, -13)
    self.empty:SetPoint("TOPRIGHT", self.tableHeader, "TOPRIGHT", -10, -13)
    self.empty:SetWordWrap(true)
    self.membersPrevious = Theme.iconButton(directory, "left", L.membersPrevious, 26, function()
        self.membersPage = self.membersPage - 1
        self:refresh()
    end)
    self.membersPrevious:SetPoint("BOTTOMLEFT")
    self.membersNext = Theme.iconButton(directory, "right", L.membersNext, 26, function()
        self.membersPage = self.membersPage + 1
        self:refresh()
    end)
    self.membersNext:SetPoint("LEFT", self.membersPrevious, "RIGHT", 64, 0)
    self.membersPageText = Theme.label(directory, "GameFontHighlightSmall", colors.text)
    self.membersPageText:SetPoint("LEFT", self.membersPrevious, "RIGHT", 0, 0)
    self.membersPageText:SetPoint("RIGHT", self.membersNext, "LEFT", 0, 0)
    self.membersPageText:SetJustifyH("CENTER")
    self.profileView = ProfileView.new(self.core, pane, function()
        self:clearSelection()
        self:refresh()
    end, openCrafting, openComparison)
end

function MembersView:openMember(guid)
    self.memberGuid, self.lastMemberGuid = guid, guid
    self.membersSearch:ClearFocus()
    self.profileView:clear()
    self.core.profiles:requestMemberProfile(guid)
    self:refresh()
end

function MembersView:layout(width, height)
    if
        self.layoutWidth == width
        and self.layoutHeight == height
        and self.layoutFilters == self.filtersOpen
    then
        return
    end
    self.layoutWidth = nil
    local gap, inset = 8, 9
    local columnWidth = math.floor((width - 2 * inset - 2 * gap) / 3)
    for index, control in ipairs(self.advancedDropdowns) do
        local x, y = inset + (index - 1) % 3 * (columnWidth + gap), index <= 3 and -8 or -36
        control:SetPoint("TOPLEFT", x, y)
        control:SetWidth(columnWidth)
    end
    local minimum, maximum, recipe = unpack(self.advancedInputs)
    self.levelLabel:SetPoint("LEFT", self.advancedDropdowns[4], "RIGHT", 9, 0)
    minimum:SetPoint("LEFT", self.levelLabel, "RIGHT", 8, 0)
    maximum:SetPoint("LEFT", minimum, "RIGHT", 8, 0)
    self.resetButton:SetPoint("TOPRIGHT", -inset, -35)
    self.recipeLabel:SetPoint("BOTTOMLEFT", inset, 14)
    recipe:SetPoint("LEFT", self.recipeLabel, "RIGHT", 10, 0)
    recipe:SetPoint("RIGHT", self.filtersPanel, "BOTTOMRIGHT", -inset - 3, 19)
    local tableTop = self.filtersOpen and 171 or 70
    self.tableHeader:SetPoint("TOPLEFT", 0, -tableTop)
    self.tableHeader:SetPoint("TOPRIGHT", 0, -tableTop)
    local columnWidths = {
        0,
        49,
        math.floor(width * 0.145),
        math.floor(width * 0.215),
        math.max(115, math.floor(width * 0.19)),
    }
    columnWidths[1] = width - 18 - columnWidths[2] - columnWidths[3] - columnWidths[4] - columnWidths[5]
    local x = 10
    for index, column in ipairs(columns) do
        local w = columnWidths[index]
        local control = self.memberHeaders[column.field].button
        control:SetPoint("TOPLEFT", x, 0)
        control:SetWidth(w - 6)
        for _, row in ipairs(self.membersRows) do
            row[index]:SetPoint("LEFT", x, 0)
            row[index]:SetWidth(w - (index == #columns and 16 or 7))
        end
        x = x + w
    end
    self.pageSize = math.max(1, math.min(maxRows, math.floor((height - tableTop - 58) / rowHeight)))
    self.layoutWidth, self.layoutHeight, self.layoutFilters = width, height, self.filtersOpen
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
    if not addon.pageAvailable("crafting") and self.memberProfessionFilter == "artisans" then
        self.memberProfessionFilter = false
    end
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
    self.filtersPanel:SetShown(not not self.filtersOpen)
    local count = 0
    for _, key in ipairs(advancedKeys) do
        if self[key] and self[key] ~= "" then
            count = count + 1
        end
    end
    local caption = count == 0 and L.membersMoreFilters or L.membersActiveFilters:format(count)
    Theme.setText(self.filtersToggle, caption)
    self.filtersToggle.fill:SetColorTexture(unpack(self.filtersOpen and colors.selected or colors.surface))
    self.resetButton:SetEnabled(count > 0)
    for key, control in pairs(self.presence) do
        Theme.selectTab(control, key == self.memberFilter)
    end
    for field, header in pairs(self.memberHeaders) do
        header.arrow:SetShown(self.memberSort == field)
        if self.memberSort == field then
            local top = self.memberDescending and 1 or 0
            header.arrow:SetTexCoord(0, 0.5625, top, 1 - top)
        end
    end
    local filtered, problem, active = self:directory(members)
    local pages = math.max(1, math.ceil(#filtered / self.pageSize))
    self.membersPage = math.max(1, math.min(self.membersPage, pages))
    local message = not members and L.membersPending
        or problem == "invalidLevels" and L.membersInvalidLevels
        or #members == 0 and L.membersEmpty
        or #filtered == 0 and self.memberFilter == "online" and count == 0 and self.memberQuery == "" and L.membersNobodyOnline
        or #filtered == 0 and L.membersNoMatches
        or nil
    self.empty:SetShown(message ~= nil)
    Theme.setText(self.empty, message or "")
    local summary = members and (full and L.membersFull or L.membersLimited):format(#members) or ""
    if members and active then
        summary = L.membersResultCount:format(#filtered, #members)
        if not full then
            summary = L.membersResultLimited:format(#filtered, #members)
        end
    end
    Theme.setText(self.membersSummary, summary)
    self.tableHeader:SetShown(message == nil)
    local paginate = pages > 1
    self.membersPrevious:SetShown(paginate)
    self.membersNext:SetShown(paginate)
    self.membersPageText:SetShown(paginate)
    self.membersPrevious:SetEnabled(self.membersPage > 1)
    self.membersPrevious:SetAlpha(self.membersPage > 1 and 1 or 0.4)
    self.membersNext:SetEnabled(self.membersPage < pages)
    self.membersNext:SetAlpha(self.membersPage < pages and 1 or 0.4)
    Theme.setText(self.membersPageText, L.membersPage:format(self.membersPage, pages))
    self:renderRows(filtered)
end

function MembersView:renderRows(filtered)
    local start = (self.membersPage - 1) * self.pageSize
    for index, row in ipairs(self.membersRows) do
        local member = index <= self.pageSize and filtered[start + index] or nil
        local selected = member ~= nil and member.guid == self.lastMemberGuid
        row.member = member
        row:SetShown(member ~= nil)
        row.marker:SetShown(selected)
        row.fill:SetColorTexture(
            unpack(selected and colors.selected or index % 2 == 0 and colors.surface or colors.content)
        )
        if member then
            Theme.setText(row[1], display(member.target))
            Theme.setText(row[2], member.level and tostring(member.level) or L.none)
            Theme.setText(row[3], member.className and display(member.className) or L.none)
            Theme.setText(row[4], member.rankLabel and display(member.rankLabel) or L.memberRankUnknown)
            Theme.setText(row[5], memberStatus(member))
            row[5]:SetTextColor(unpack(ProfileView.presenceColor(member)))
        else
            for _, label in ipairs(row) do
                Theme.setText(label, "")
            end
        end
    end
end

function MembersView:refresh()
    if not self.pane:IsShown() then
        return
    end
    local width = math.floor(self.pane:GetWidth() or (self.frame:GetWidth() - Theme.sizes.contentLeft - 24))
    local height = math.floor(self.pane:GetHeight() or (self.frame:GetHeight() - Theme.sizes.contentTop - 19))
    if width < 1 or height < 1 then
        return
    end
    local members, full = self.core:visibleMembers()
    local selected
    if self.memberGuid and members then
        for _, member in ipairs(members) do
            if member.guid == self.memberGuid then
                selected = member
                break
            end
        end
        if not selected then
            self:clearSelection()
        end
    end
    local detail = self.memberGuid ~= nil
    self.directoryPane:SetShown(not detail)
    self.profileView.pane:SetShown(detail)
    if detail then
        self.profileView:render(selected, width)
    else
        self:layout(width, height)
        self:renderDirectory(members, full)
    end
end
