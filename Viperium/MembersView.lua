local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local Widgets, ProfileView = addon.Widgets, addon.ProfileView
local display, memberStatus = Widgets.display, ProfileView.memberStatus
local rowHeight, maxRows, sideWidth, wideWidth = 48, 14, 260, 700
local advancedKeys = {
    "memberClassFilter",
    "memberRankFilter",
    "memberProfessionFilter",
    "memberCombatFilter",
    "memberMinLevel",
    "memberMaxLevel",
    "memberRecipeQuery",
}
-- "Mi serve" needs, in chip order.
local needs = { "tank", "healer", "artisan", "near", "quests" }
local Directory = addon.MemberDirectory
local professionRows, combatRoles = Directory.professionRows, Directory.combatRoles
local roleLetters = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local MembersView = {}
MembersView.__index = MembersView
addon.MembersView = MembersView

function MembersView.new(core, frame, heading, openCrafting, openComparison)
    local self = setmetatable({
        core = core,
        frame = frame,
        heading = heading,
        needs = {},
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
                    for _, role in ipairs(combatRoles(self.core.profiles:memberProfile(member.guid))) do
                        add(role, L.combatRoles[role])
                    end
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
    local field = Theme.input(parent, 120, length, 24)
    field:SetScript("OnTextChanged", function(box)
        update(box:GetText() or "")
        if not self.resetting then
            self.membersPage = 1
            self:refresh()
        end
    end)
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

local function roleTags(parent)
    local tags = {}
    for index = 1, #addon.Profile.roleOrder do
        tags[index] = Theme.tag(parent)
    end
    return tags
end

-- One outlined tag for each role; `short` leaves only the initials.
local function setRoleTags(tags, roles, short)
    for index, tag in ipairs(tags) do
        local role = roles[index]
        tag:SetShown(role ~= nil)
        if role then
            Theme.setTag(
                tag,
                Theme.roleColors[role],
                short and L.calendarRoleShort[roleLetters[role]] or L.combatRoles[role]
            )
        end
    end
end

local function memberRow(self, parent)
    local row = Theme.tableRow(parent, function(control)
        if control.member then
            self:chooseMember(control.member.guid)
        end
    end)
    row:SetHeight(rowHeight)
    row.avatar = Theme.roundAvatar(row, 32)
    row.avatar:SetPoint("LEFT", 12, 0)
    -- Name in the class color with the level beside it, the zone or last
    -- seen below; chips and the combat role tag on the right.
    row[1] = Theme.text(row, "body", colors.text)
    row[1]:SetPoint("TOPLEFT", 54, -8)
    row[1]:SetWordWrap(false)
    row[2] = Theme.text(row, "meta", colors.muted)
    row[2]:SetPoint("BOTTOMLEFT", row[1], "BOTTOMRIGHT", 5, 0)
    row[3] = Theme.text(row, "meta", colors.muted)
    row[3]:SetPoint("BOTTOMLEFT", 54, 8)
    row[3]:SetWordWrap(false)
    row.marker = row.selection.LEFT
    row.roles = roleTags(row)
    row.chips = {}
    for index = 1, 2 do
        row.chips[index] = Theme.chip(row, "grey", "")
    end
    row:Hide()
    return row
end

function MembersView:buildTable(parent)
    local list = Theme.plate(parent)
    self.listPanel = list
    local header = CreateFrame("Frame", nil, list)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(Theme.sizes.tableHeader)
    Theme.rectangle(header, Theme.hex("#0A0F0D", 0.35)):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.divider)
    self.tableHeader = header
    self.listCaption = Theme.text(header, "label", colors.muted)
    self.listCaption:SetPoint("LEFT", 12, 0)
    self.membersRows = {}
    for index = 1, maxRows do
        local row = memberRow(self, list)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * rowHeight)
        self.membersRows[index] = row
    end
end

function MembersView:buildSide(pane)
    local side = Theme.panel(pane, "")
    side:SetWidth(sideWidth)
    self.side = side
    local body = side.body
    self.sideProfile = Theme.link(side.header, L.membersProfileLink, function()
        if self.previewGuid then
            self:openMember(self.previewGuid)
        end
    end)
    self.sideProfile:SetPoint("RIGHT", -Theme.sizes.panelPadding, 0)
    self.sideRoles = roleTags(body)
    self.sideChips = {}
    for index = 1, 2 do
        self.sideChips[index] = Theme.chip(body, "grey", "")
    end
    self.helpCaption = Theme.text(body, "label", colors.muted)
    self.helpCaption:SetText(L.membersCanHelp)
    self.helpRows = {}
    for index = 1, 3 do
        local line = CreateFrame("Frame", nil, body)
        line:SetHeight(18)
        line.icon = Theme.icon(line, "quest", 14, colors.gold)
        line.icon:SetPoint("LEFT")
        line.label = Theme.text(line, "meta", colors.text)
        line.label:SetPoint("LEFT", 20, 0)
        line.label:SetPoint("RIGHT")
        line.label:SetWordWrap(false)
        self.helpRows[index] = line
    end
    self.growthCaption = Theme.text(body, "label", colors.muted)
    self.growthCaption:SetText(L.membersGrowth)
    self.growth = {}
    for index = 1, 3 do
        local item = CreateFrame("Frame", nil, body)
        item:SetHeight(26)
        item.name = Theme.text(item, "meta", colors.text)
        item.name:SetPoint("TOPLEFT")
        item.value = Theme.text(item, "meta", colors.muted)
        item.value:SetPoint("TOPRIGHT")
        item.value:SetJustifyH("RIGHT")
        item.bar = Theme.progress(item, 6)
        item.bar:SetPoint("BOTTOMLEFT")
        item.bar:SetPoint("BOTTOMRIGHT")
        self.growth[index] = item
    end
    local api = self.core.platform.api
    local chat, party = api.ChatFrameUtil, api.C_PartyInfo
    local function send(method, online)
        local member = self.previewMember
        if
            member
            and self.core:verified()
            and member.guid ~= self.core.character
            and (not online or member.presence == "memberStatusOnline")
        then
            self.core.platform:read(method, member.target)
        end
    end
    self.sideContact = Theme.actionButton(body, "primary", L.profileContact, 110, function()
        send(chat and chat.SendTell)
    end, 34)
    self.sideInvite = Theme.actionButton(body, "secondary", L.profileInvite, 110, function()
        send(party and party.InviteUnit, true)
    end, 34)
    self.sideContact:SetPoint("BOTTOMLEFT")
    self.sideInvite:SetPoint("BOTTOMRIGHT")
    self.canContact = chat and type(chat.SendTell) == "function"
    self.canInvite = party and type(party.InviteUnit) == "function"
end

function MembersView:build(frame, heading, openCrafting, openComparison)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    pane:Hide()
    local directory = CreateFrame("Frame", nil, pane)
    directory:SetAllPoints()
    self.pane, self.directoryPane = pane, directory
    self.membersPage, self.memberQuery, self.memberRecipeQuery = 1, "", ""
    self.memberFilter = "online"
    self.membersSearch = Theme.textField(directory, 200, L.membersSearch, 72)
    self.membersSearch:SetPoint("TOPLEFT")
    self.membersSearch:HookScript("OnTextChanged", function(box)
        self.memberQuery = addon.asciiLower(addon.trim(((box:GetText() or ""):gsub("%-", " "))))
        self.membersPage = 1
        self:refresh()
    end)
    self.presence = Theme.segmentedBar(directory, 34, function(key)
        self.memberFilter, self.membersPage = key, 1
        self:refresh()
    end)
    self.presence:SetPoint("TOPRIGHT")
    self.presence:set({ { "online", L.membersFilter.online }, { "all", L.membersFilter.all } })
    self.needLabel = Theme.text(directory, "meta", colors.muted)
    self.needLabel:SetText(L.membersNeed)
    self.needChips = {}
    for _, key in ipairs(needs) do
        local chip = Theme.chipButton(directory, "grey", L.membersNeeds[key], function()
            self.needs[key] = not self.needs[key] or nil
            self.membersPage = 1
            self:refresh()
        end)
        self.needChips[key] = chip
    end

    local filters = Theme.plate(directory)
    filters:SetPoint("TOPLEFT", 0, -76)
    filters:SetPoint("TOPRIGHT", 0, -76)
    filters:SetHeight(92)
    self.filtersPanel = filters
    self:buildMemberFilters(filters)
    self:buildTable(directory)
    self:buildSide(directory)
    self.empty = addon.PageParts.notice(self.listPanel, "members", Theme.sizes.tableHeader)
    -- Paging sits in the list header so every row of height goes to members.
    local header = self.tableHeader
    self.membersNext = Theme.iconButton(header, "right", L.membersNext, 22, function()
        self.membersPage = self.membersPage + 1
        self:refresh()
    end)
    self.membersNext:SetPoint("RIGHT", -6, 0)
    self.membersPageText = Theme.text(header, "meta", colors.muted)
    self.membersPageText:SetPoint("RIGHT", self.membersNext, "LEFT", -8, 0)
    self.membersPrevious = Theme.iconButton(header, "left", L.membersPrevious, 22, function()
        self.membersPage = self.membersPage - 1
        self:refresh()
    end)
    self.membersPrevious:SetPoint("RIGHT", self.membersPageText, "LEFT", -8, 0)
    -- The advanced filters open from the list header, so the search row
    -- keeps only the search, the "Mi serve" chips and the presence switch.
    self.filtersToggle = Theme.link(header, L.membersMoreFilters, function()
        self.filtersOpen = not self.filtersOpen
        self.membersPage = 1
        self:refresh()
    end)
    Theme.buttonFont(self.filtersToggle, "meta")
    self.profileView = ProfileView.new(self.core, pane, function()
        self:clearSelection()
        self:refresh()
    end, openCrafting, openComparison)
end

-- On a wide page a row fills the side card; otherwise it opens the profile.
function MembersView:chooseMember(guid)
    if self.wide then
        self.previewGuid, self.lastMemberGuid = guid, guid
        self.core.profiles:requestMemberProfile(guid)
        self:refresh()
    else
        self:openMember(guid)
    end
end

function MembersView:openMember(guid)
    self.memberGuid, self.lastMemberGuid = guid, guid
    self.membersSearch:ClearFocus()
    self.profileView:clear()
    self.core.profiles:requestMemberProfile(guid)
    self:refresh()
end

function MembersView:layout(width, height)
    local shown = 0
    for index, key in ipairs(needs) do
        shown = shown + (self.needChips[key]:IsShown() and 2 ^ index or 0)
    end
    if
        self.layoutWidth == width
        and self.layoutHeight == height
        and self.layoutFilters == self.filtersOpen
        and self.layoutNeeds == shown
        and self.layoutPresence == self.presence:GetWidth()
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
    self.wide = width >= wideWidth
    -- "Mi serve" and its chips follow the search on the first line and wrap
    -- below it where the presence switch leaves no room.
    self.searchWidth = math.max(140, math.min(200, width - (self.presence:GetWidth() or 160) - 20))
    self.membersSearch:SetWidth(self.searchWidth)
    local limit = width - (self.presence:GetWidth() or 160) - 14
    local labelWidth = math.ceil(Theme.textWidth(self.needLabel, 6))
    local x, y = self.searchWidth + 14, -17
    local firstWidth = 0
    for _, key in ipairs(needs) do
        if self.needChips[key]:IsShown() then
            firstWidth = self.needChips[key]:GetWidth() or 0
            break
        end
    end
    if x + labelWidth + 8 + firstWidth > limit then
        x, y, limit = 0, -51, width
    end
    self.needLabel:ClearAllPoints()
    self.needLabel:SetPoint("LEFT", self.directoryPane, "TOPLEFT", x, y)
    x = x + labelWidth + 8
    for _, key in ipairs(needs) do
        local chip = self.needChips[key]
        local chipWidth = chip:GetWidth() or 0
        if chip:IsShown() then
            if x + chipWidth > limit then
                x, y, limit = 0, y - 30, width
            end
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", self.directoryPane, "TOPLEFT", x, y)
            x = x + chipWidth + 6
        end
    end
    local top = (y < -17 and -y + 17 or 34) + Theme.sizes.gap
    self.filtersPanel:SetPoint("TOPLEFT", 0, -top)
    self.filtersPanel:SetPoint("TOPRIGHT", 0, -top)
    local listTop = self.filtersOpen and top + 102 or top
    local right = self.wide and sideWidth + Theme.sizes.gap or 0
    self.listPanel:SetPoint("TOPLEFT", 0, -listTop)
    self.listPanel:SetPoint("BOTTOMRIGHT", -right, 0)
    self.tableHeader:SetPoint("TOPLEFT", 1, -1)
    self.side:SetPoint("TOPRIGHT", 0, -listTop)
    self.side:SetPoint("BOTTOMRIGHT")
    self.listWidth = width - right
    self.pageSize = math.max(
        1,
        math.min(maxRows, math.floor((height - listTop - Theme.sizes.tableHeader - 2) / rowHeight))
    )
    self.layoutWidth, self.layoutHeight, self.layoutFilters = width, height, self.filtersOpen
    self.layoutNeeds, self.layoutPresence = shown, self.presence:GetWidth()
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
        -- Everyone: online first, then by name.
        sort = self.memberFilter == "all" and "presence" or "nameKey",
        descending = false,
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

-- Shared quest signals: questing members in the player's zone and the
-- quests they share with the player's log. Only data the addon already has.
function MembersView:questSignals()
    local core = self.core
    local groups = core.groups
    local at = core.platform:serverTime()
    if not (groups and at and addon.pageAvailable("groups") and groups:ready()) then
        return {}, nil
    end
    local context = groups:questContext(at)
    local signals = {}
    for _, entry in ipairs(groups:list("questing", at)) do
        local row = entry.row
        if row.owner ~= core.character then
            local shared = {}
            for _, id in ipairs(row.quests) do
                if context.quests[id] then
                    shared[#shared + 1] = id
                end
            end
            signals[row.owner] = {
                zone = row.zone,
                near = context.zone ~= 0 and row.zone == context.zone,
                shared = shared,
            }
        end
    end
    return signals, context
end

-- Reads the quest signals and shows the "Mi serve" chips that apply.
function MembersView:updateNeeds(members)
    local online = 0
    for _, member in ipairs(members or {}) do
        online = online + (member.presence == "memberStatusOnline" and 1 or 0)
    end
    self.presence:set({
        { "online", L.membersOnlineCount:format(online) },
        { "all", L.membersFilter.all },
    })
    self.presence:select(self.memberFilter)
    local signals, context = self:questSignals()
    self.signals, self.questContext = signals, context
    for _, key in ipairs(needs) do
        local available = key ~= "artisan" or addon.pageAvailable("crafting")
        if key == "near" or key == "quests" then
            available = context ~= nil
        end
        if not available then
            self.needs[key] = nil
        end
        self.needChips[key]:SetShown(available)
    end
end

function MembersView:needMatch(member, signal)
    local profile = (self.needs.tank or self.needs.healer) and self.profileFor(member.guid)
    return (self.needs.tank and Directory.hasRole(profile, "TANK"))
        or (self.needs.healer and Directory.hasRole(profile, "HEALER"))
        or (self.needs.artisan and addon.pageAvailable("crafting") and self.artisanFor(member.guid))
        or (self.needs.near and signal and signal.near)
        or (self.needs.quests and signal and #signal.shared > 0)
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
    Theme.setLink(self.filtersToggle, caption)
    self.filtersToggle.label:SetTextColor(
        unpack((self.filtersOpen or count > 0) and colors.goldTitle or colors.secondary)
    )
    self.resetButton:SetEnabled(count > 0)
    local signals = self.signals
    local needed = false
    for _, key in ipairs(needs) do
        Theme.setChip(self.needChips[key], self.needs[key] and "sky" or "grey")
        needed = needed or self.needs[key] == true
    end
    local filtered, problem, active = self:directory(members)
    if needed then
        local matching = {}
        for _, member in ipairs(filtered) do
            if self:needMatch(member, signals[member.guid]) then
                matching[#matching + 1] = member
            end
        end
        filtered = matching
    end
    local pages = math.max(1, math.ceil(#filtered / self.pageSize))
    self.membersPage = math.max(1, math.min(self.membersPage, pages))
    local message = not members and L.membersPending
        or problem == "invalidLevels" and L.membersInvalidLevels
        or #members == 0 and L.membersEmpty
        or #filtered == 0 and self.memberFilter == "online" and count == 0 and not needed and self.memberQuery == "" and L.membersNobodyOnline
        or #filtered == 0 and L.membersNoMatches
        or nil
    self.empty:say(message, message == L.membersNoMatches and L.membersNoMatchesHint or nil)
    local listCaption
    if needed then
        listCaption = L.membersCanHelpCount:format(#filtered)
    elseif members and (active or not full) then
        listCaption = (full and L.membersResultCount or L.membersResultLimited):format(#filtered, #members)
    elseif members then
        listCaption = L.membersFull:format(#members)
    end
    Theme.setText(self.listCaption, listCaption or "")
    local paginate = pages > 1
    self.membersPrevious:SetShown(paginate)
    self.membersNext:SetShown(paginate)
    self.membersPageText:SetShown(paginate)
    self.membersPrevious:SetEnabled(self.membersPage > 1)
    self.membersPrevious:SetAlpha(self.membersPage > 1 and 1 or 0.4)
    self.membersNext:SetEnabled(self.membersPage < pages)
    self.membersNext:SetAlpha(self.membersPage < pages and 1 or 0.4)
    Theme.setText(self.membersPageText, L.membersPage:format(self.membersPage, pages))
    self.filtersToggle:ClearAllPoints()
    if paginate then
        self.filtersToggle:SetPoint("RIGHT", self.membersPrevious, "LEFT", -14, 0)
    else
        self.filtersToggle:SetPoint("RIGHT", -12, 0)
    end
    self:renderRows(filtered)
end

-- The profession of an artisan, as "Alchimia 288": the registered one with
-- the highest skill, but a secondary profession only for a member who has no
-- main one.
function MembersView:craftChip(member)
    if not addon.pageAvailable("crafting") then
        return nil
    end
    local best, first
    for _, skill in ipairs(professionRows(self.profileFor(member.guid))) do
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.rank, 0, 65535)
        then
            if not first or Directory.professionBefore(skill, first) then
                first = skill
            end
            if
                self.core.crafting:registered(member.guid, skill.id)
                and (not best or Directory.professionBefore(skill, best))
            then
                best = skill
            end
        end
    end
    if best and Directory.isSecondary(best) then
        best = first
    end
    return best and L.craftSkillShort:format(display(best.name), best.rank)
end

-- Up to two chips (near, shared quests, best registered profession) and the
-- combat roles, which draw as outlined tags.
function MembersView:memberChips(member, signal)
    local chips = {}
    if signal and signal.near then
        chips[#chips + 1] = { "green", L.membersNearChip }
    end
    if signal and #signal.shared > 0 then
        chips[#chips + 1] = {
            "gold",
            #signal.shared == 1 and L.membersOneQuest or L.membersQuestCount:format(#signal.shared),
        }
    end
    if #chips < 2 and self.core.discord:inVoice(member.guid) then
        chips[#chips + 1] = { "grey", L.discordInVoice }
    end
    if #chips < 2 then
        local craft = self:craftChip(member)
        if craft then
            chips[#chips + 1] = { "sky", craft }
        end
    end
    return chips, combatRoles(self.profileFor(member.guid))
end

function MembersView:zoneName(signal)
    return signal
        and signal.zone
        and signal.zone > 0
        and addon.NameCatalog.zoneName(self.core.platform, signal.zone)
end

function MembersView:renderRows(filtered)
    local start = (self.membersPage - 1) * self.pageSize
    local previewed
    for index, row in ipairs(self.membersRows) do
        local member = index <= self.pageSize and filtered[start + index] or nil
        local selected = member ~= nil and member.guid == self.lastMemberGuid
        row.member = member
        row:SetShown(member ~= nil)
        Theme.stripeRow(row, index)
        Theme.markRow(row, selected)
        if member then
            if selected then
                previewed = member
            end
            local signal = self.signals[member.guid]
            local color = Theme.classColor(member.classID)
            local online = member.presence == "memberStatusOnline"
            Theme.setRoundAvatar(row.avatar, member.target, color, online)
            addon.Art.setPortrait(row.avatar, member.classID)
            row[1]:SetWidth(0)
            Theme.setText(row[1], display(member.target))
            row[1]:SetTextColor(unpack(color))
            Theme.setText(row[2], member.level and tostring(member.level) or L.none)
            local zone = online and self:zoneName(signal)
            Theme.setText(row[3], zone and display(zone) or memberStatus(member))
            row[3]:SetTextColor(unpack(zone and colors.muted or ProfileView.presenceColor(member)))
            local chips, roles = self:memberChips(member, signal)
            local right = 12
            -- Placed from the right: the last chip sits next to the role tags.
            local function place(control)
                control:ClearAllPoints()
                control:SetPoint("RIGHT", -right, 0)
                right = right + control:GetWidth() + 6
            end
            local wanted = math.ceil(Theme.textWidth(row[1], 8)) + 2
            setRoleTags(row.roles, roles)
            local taken = 0
            for chipIndex, chip in ipairs(row.chips) do
                local entry = chips[chipIndex - (#row.chips - #chips)]
                chip:SetShown(entry ~= nil)
                if entry then
                    Theme.setChip(chip, entry[1], entry[2])
                    taken = taken + chip:GetWidth() + 6
                end
            end
            for tagIndex = 1, #roles do
                taken = taken + row.roles[tagIndex]:GetWidth() + 6
            end
            local free = (self.listWidth or 400) - 54 - 12 - 40
            if #roles > 1 and free - taken < wanted then
                setRoleTags(row.roles, roles, true)
            end
            for tagIndex = #roles, 1, -1 do
                place(row.roles[tagIndex])
            end
            for chipIndex = #row.chips, 1, -1 do
                if row.chips[chipIndex]:IsShown() then
                    place(row.chips[chipIndex])
                end
            end
            -- The name keeps its own width so the level sits right beside it.
            local room = (self.listWidth or 400) - 54 - right - 40
            row[1]:SetWidth(math.max(40, math.min(room, wanted)))
            row[3]:SetPoint("RIGHT", row, "RIGHT", -right, 0)
        else
            for cell = 1, 3 do
                Theme.setText(row[cell], "")
            end
        end
    end
    if self.wide and not previewed then
        previewed = filtered[start + 1]
        if previewed then
            self.lastMemberGuid = previewed.guid
            Theme.markRow(self.membersRows[1], true)
        end
    end
    self.previewGuid = self.wide and previewed and previewed.guid or nil
    self.previewMember = self.wide and previewed or nil
    self.side:SetShown(self.previewMember ~= nil)
    if self.previewMember then
        self:renderSide(self.previewMember)
    end
end

function MembersView:renderSide(member)
    local core = self.core
    local signal = self.signals[member.guid]
    local profile = self.profileFor(member.guid)
    self.side.title:SetText(display(member.target))
    local chips = {}
    local roles = combatRoles(profile)
    local x, y, width = 0, 0, sideWidth - 2 * Theme.sizes.panelPadding
    setRoleTags(self.sideRoles, roles)
    for index = 1, #roles do
        local tag = self.sideRoles[index]
        tag:ClearAllPoints()
        tag:SetPoint("TOPLEFT", x, -1)
        x = x + tag:GetWidth() + 6
    end
    if member.className then
        chips[#chips + 1] = {
            "grey",
            member.level and L.membersClassLevel:format(display(member.className), member.level)
                or display(member.className),
        }
    end
    local zone = member.presence == "memberStatusOnline" and self:zoneName(signal)
    if zone then
        chips[#chips + 1] = { "green", L.membersZoneChip:format(display(zone)) }
    end
    for index, chip in ipairs(self.sideChips) do
        local entry = chips[index]
        chip:SetShown(entry ~= nil)
        if entry then
            Theme.setChip(chip, entry[1], entry[2])
            if x > 0 and x + chip:GetWidth() > width then
                x, y = 0, y - 26
            end
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", x, y)
            x = x + chip:GetWidth() + 6
        end
    end
    y = y - 34
    -- What the member can help with: shared quests, then registered crafts.
    local help = {}
    local names = self.questContext and self.questContext.names or {}
    for _, id in ipairs(signal and signal.shared or {}) do
        if names[id] then
            help[#help + 1] = { "quest", display(names[id]) }
        end
    end
    if addon.pageAvailable("crafting") then
        for _, skill in ipairs(professionRows(profile)) do
            if
                type(skill) == "table"
                and type(skill.name) == "string"
                and core.crafting:registered(member.guid, skill.id)
            then
                help[#help + 1] = {
                    "crafting",
                    addon.isInteger(skill.rank, 0, 65535)
                            and L.craftSkillShort:format(display(skill.name), skill.rank)
                        or display(skill.name),
                }
            end
        end
    end
    self.helpCaption:SetShown(#help > 0)
    self.helpCaption:ClearAllPoints()
    self.helpCaption:SetPoint("TOPLEFT", 0, y)
    if #help > 0 then
        y = y - 18
    end
    for index, line in ipairs(self.helpRows) do
        local entry = help[index]
        line:SetShown(entry ~= nil)
        if entry then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", 0, y)
            line:SetPoint("TOPRIGHT", 0, y)
            Theme.setIcon(line.icon, entry[1])
            Theme.setText(line.label, entry[2])
            y = y - 20
        end
    end
    if #help > 0 then
        y = y - 10
    end
    -- Growth: level, then two professions, the main ones first.
    local growth = {}
    local api = core.platform.api
    local cap = core.platform:read(api.GetMaxPlayerLevel)
    cap = addon.isInteger(cap, 1, 255) and cap or 60
    if member.level then
        growth[#growth + 1] = {
            L.membersLevelLabel,
            L.membersOfMax:format(member.level, cap),
            member.level / cap,
            Theme.hex("#8F6ABF"),
        }
    end
    local skills = {}
    for _, skill in ipairs(professionRows(profile)) do
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
        then
            skills[#skills + 1] = skill
        end
    end
    table.sort(skills, Directory.professionBefore)
    for index = 1, math.min(2, #skills) do
        local skill = skills[index]
        growth[#growth + 1] =
            { display(skill.name), tostring(skill.rank), skill.rank / skill.maximum, colors.success }
    end
    self.growthCaption:SetShown(#growth > 0)
    self.growthCaption:ClearAllPoints()
    self.growthCaption:SetPoint("TOPLEFT", 0, y)
    y = y - 18
    for index, item in ipairs(self.growth) do
        local entry = growth[index]
        item:SetShown(entry ~= nil)
        if entry then
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", 0, y)
            item:SetPoint("TOPRIGHT", 0, y)
            Theme.setText(item.name, entry[1])
            Theme.setText(item.value, entry[2])
            Theme.setProgress(item.bar, entry[3], width, entry[4])
            y = y - 34
        end
    end
    local other = member.guid ~= core.character
    local half = math.floor((width - 8) / 2)
    self.sideContact:SetWidth(half)
    self.sideInvite:SetWidth(half)
    self.sideContact:SetShown(other)
    self.sideInvite:SetShown(other)
    self.sideContact:SetEnabled(not not self.canContact)
    self.sideInvite:SetEnabled(self.canInvite and member.presence == "memberStatusOnline" or false)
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
        self:updateNeeds(members)
        self:layout(width, height)
        self:renderDirectory(members, full)
    end
end
