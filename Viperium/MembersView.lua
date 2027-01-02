local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local Widgets, ProfileView = addon.Widgets, addon.ProfileView
local display, memberStatus = Widgets.display, ProfileView.memberStatus
local rowHeight, titleHeight, menuRows = 44, 36, 14
-- Seconds between two requests of the guild list while the page is open.
local zoneInterval = 30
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
        local control = addon.ChoiceList.dropdown(pane)
        control:SetHeight(22)
        control:SetupMenu(function(_, menu)
            local function selected(value)
                return self[key] == value
            end
            local function selectValue(value)
                if value == "artisans" and not addon.pageAvailable("crafting") then
                    return
                end
                self[key] = value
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
                            add(skill.id, addon.GameNames.profession(skill.name))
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
    local reset = Theme.actionButton(pane, "plain", L.membersResetFilters, 100, function()
        self:resetFilters()
    end, 24)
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
    self:refresh()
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
    self.memberQuery, self.memberRecipeQuery = "", ""
    self.memberFilter = "online"
    self.title = Theme.text(directory, "bar", colors.goldTitle)
    self.title:SetPoint("LEFT", directory, "TOPLEFT", 0, -17)
    self.title:SetWordWrap(false)
    self.title:SetJustifyH("LEFT")
    self.listCaption = Theme.text(directory, "body", colors.muted)
    self.listCaption:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.listCaption:SetWordWrap(false)
    self.presence = Theme.segmentedBar(directory, 34, function(key)
        self.memberFilter = key
        self:refresh()
    end)
    self.presence:SetPoint("TOPRIGHT")
    self.presence:set({ { "online", L.membersFilter.online }, { "all", L.membersFilter.all } })
    self.membersSearch = Theme.textField(directory, 220, L.membersSearch, 72)
    self.membersSearch:SetPoint("RIGHT", self.presence, "LEFT", -10, 0)
    self.membersSearch:HookScript("OnTextChanged", function(box)
        self.memberQuery = addon.asciiLower(addon.trim(((box:GetText() or ""):gsub("%-", " "))))
        self:refresh()
    end)
    self.membersSearch.letters = function(text)
        return self:letters(text)
    end
    self.needLabel = Theme.text(directory, "meta", colors.muted)
    self.needLabel:SetText(L.membersNeed)
    self.needChips = {}
    for _, key in ipairs(needs) do
        self.needChips[key] = Theme.chipButton(directory, "grey", L.membersNeeds[key], function()
            self.needs[key] = not self.needs[key] or nil
            self:refresh()
        end)
    end
    self.filtersToggle = Theme.link(directory, L.membersMoreFilters, function()
        self.filtersOpen = not self.filtersOpen
        self:refresh()
    end)
    self.filtersToggle:SetPoint("TOPRIGHT", 0, -titleHeight - 8)
    local filters = CreateFrame("Frame", nil, directory)
    Theme.roundGround(filters, colors.surface)
    filters:SetHeight(92)
    self.filtersPanel = filters
    self:buildMemberFilters(filters)
    self.table = addon.ListTable.new(directory, {
        columns = {
            { key = "name", caption = L.membersColumns.name, share = 30, meta = true },
            { key = "level", caption = L.membersColumns.level, width = 50 },
            { key = "class", caption = L.membersColumns.class, width = 100, from = 640 },
            {
                key = "crafts",
                caption = L.membersColumns.crafts,
                share = 34,
                from = 520,
                color = colors.secondary,
            },
            { key = "place", caption = L.membersColumns.place, share = 28, meta = true },
        },
        rowHeight = rowHeight,
        lead = 44,
        build = function(row)
            row.avatar = Theme.roundAvatar(row, 30)
            row.avatar:SetPoint("LEFT", 4, 0)
        end,
        draw = function(row, member)
            self:drawMember(row, member)
        end,
        onClick = function(member)
            self:openMember(member.guid)
        end,
    })
    self.table.frame:SetPoint("BOTTOMRIGHT")
    self.empty = addon.PageParts.notice(self.table.frame, "members", 24)
    self.profileView = ProfileView.new(self.core, pane, openCrafting, openComparison)
end

-- For who searches with the joystick (Letters.lua): the letters that go on from
-- the names, and the first members in the list, which has its filters.
function MembersView:letters(text)
    local names, rows = {}, {}
    for index, member in ipairs(self.table.entries or {}) do
        names[index] = member.target or ""
        rows[index] = index <= addon.Letters.results
                and {
                    key = member.guid,
                    name = display(member.target),
                    icon = "members",
                    detail = member.level and L.letters.level:format(member.level) or nil,
                    color = Theme.classColor(member.classID),
                    open = function()
                        self:openMember(member.guid)
                    end,
                }
            or nil
    end
    return addon.SearchIndex.following(text, names), rows, rows[1] and L.letters.found or L.searchNothing
end

-- The bar of the window shows the path of the open profile.
function MembersView:tell()
    if self.onTab then
        self.onTab()
    end
end

--- The path in the bar: the list, then the open member with the others of it.
function MembersView:shellPath()
    local chosen = self.memberGuid and self.profileView.selected
    if not chosen then
        return nil
    end
    return {
        {
            text = L.members,
            open = function()
                self:clearSelection()
                self:refresh()
                self:tell()
            end,
        },
        {
            text = display(chosen.target),
            menu = function()
                local rows = {}
                for index, member in ipairs(self.table.entries) do
                    if index > menuRows then
                        break
                    end
                    rows[index] = {
                        text = display(member.target),
                        info = member.level and tostring(member.level) or "",
                        selected = member.guid == self.memberGuid,
                        open = function()
                            self:openMember(member.guid)
                        end,
                    }
                end
                return rows
            end,
        },
    }
end

function MembersView:openMember(guid)
    self.memberGuid, self.lastMemberGuid = guid, guid
    self.membersSearch:ClearFocus()
    self.profileView:clear()
    self.core.profiles:requestMemberProfile(guid)
    self:refresh()
    self:tell()
end

function MembersView:layout(width)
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
    -- A narrow page drops the name of the guild before the search.
    local titleWidth = math.ceil(Theme.textWidth(self.title, 10))
    local captionWidth = math.ceil(Theme.textWidth(self.listCaption, 7))
    local free = width - (self.presence:GetWidth() or 160) - 24
    local search = math.max(130, math.min(220, free - titleWidth - captionWidth - 12))
    self.membersSearch:SetWidth(search)
    self.title:SetWidth(math.max(60, math.min(titleWidth + 2, free - search - 12 - captionWidth)))
    -- "Mi serve" and its chips, on as many lines as they need.
    local limit = width - math.ceil(Theme.textWidth(self.filtersToggle.label, 7)) - 16
    local x, y = math.ceil(Theme.textWidth(self.needLabel, 6)) + 8, -titleHeight - 17
    self.needLabel:SetPoint("LEFT", self.directoryPane, "TOPLEFT", 0, y)
    for _, key in ipairs(needs) do
        local chip = self.needChips[key]
        local chipWidth = chip:GetWidth() or 0
        if chip:IsShown() then
            if x + chipWidth > limit then
                x, y = 0, y - 30
            end
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", self.directoryPane, "TOPLEFT", x, y)
            x = x + chipWidth + 6
        end
    end
    local top = -y + 22
    self.filtersPanel:SetPoint("TOPLEFT", 0, -top)
    self.filtersPanel:SetPoint("TOPRIGHT", 0, -top)
    self.table.frame:SetPoint("TOPLEFT", 0, -(self.filtersOpen and top + 100 or top))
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
    local own = members and self.core.roster.members[self.core.character]
    self.signals, self.questContext, self.ownZone = signals, context, own and own.zone
    for _, key in ipairs(needs) do
        local available = key ~= "artisan" or addon.pageAvailable("crafting")
        if key == "near" or key == "quests" then
            available = context ~= nil or key == "near" and self.ownZone ~= nil
        end
        if not available then
            self.needs[key] = nil
        end
        self.needChips[key]:SetShown(available)
    end
end

-- Whether a member is where the player is: as the guild list says, else as told
-- with the quests they share.
function MembersView:isNear(member, signal)
    if self.ownZone and member.zone then
        return member.zone == self.ownZone and member.guid ~= self.core.character
    end
    return signal ~= nil and signal.near
end

function MembersView:needMatch(member, signal)
    local profile = (self.needs.tank or self.needs.healer) and self.profileFor(member.guid)
    return (self.needs.tank and Directory.hasRole(profile, "TANK"))
        or (self.needs.healer and Directory.hasRole(profile, "HEALER"))
        or (self.needs.artisan and addon.pageAvailable("crafting") and self.artisanFor(member.guid))
        or (self.needs.near and self:isNear(member, signal))
        or (self.needs.quests and signal and #signal.shared > 0)
end

function MembersView:renderDirectory(members, full, width)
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
    Theme.allow(self.resetButton, count > 0, L.why.noFilters)
    local signals = self.signals
    local needed = false
    for _, key in ipairs(needs) do
        Theme.setChip(self.needChips[key], self.needs[key] and "sky" or "grey")
        self.needChips[key].selected = self.needs[key] == true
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
    local message = not members and L.membersPending
        or problem == "invalidLevels" and L.membersInvalidLevels
        or #members == 0 and L.membersEmpty
        or #filtered == 0 and self.memberFilter == "online" and count == 0 and not needed and self.memberQuery == "" and L.membersNobodyOnline
        or #filtered == 0 and L.membersNoMatches
        or nil
    self.empty:say(message, message == L.membersNoMatches and L.membersNoMatchesHint or nil)
    local listCaption
    if needed then
        listCaption = #filtered == 1 and L.membersCanHelpOne or L.membersCanHelpCount:format(#filtered)
    elseif members and (active or not full) then
        listCaption = (full and L.membersResultCount or L.membersResultLimited):format(#filtered, #members)
    elseif members then
        listCaption = L.membersFull:format(#members)
    end
    Theme.setText(self.listCaption, listCaption or "")
    local guild = self.core.identity and self.core.identity.name
    Theme.setText(self.title, guild and display(guild) or L.navigationNames.guild)
    self:layout(width)
    self.table:set(filtered)
end

-- The professions of a member, main ones first, as "Alchimia 288, Erbalismo
-- 300". A registered artisan leads with the profession the orders go to.
function MembersView:craftLine(member)
    local skills = {}
    for _, skill in ipairs(professionRows(self.profileFor(member.guid))) do
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.rank, 0, 65535)
        then
            skills[#skills + 1] = skill
        end
    end
    table.sort(skills, Directory.professionBefore)
    local names = {}
    for index = 1, math.min(2, #skills) do
        -- A secondary profession only for who has no main one.
        if index == 1 or not Directory.isSecondary(skills[index]) then
            names[#names + 1] = L.craftSkillShort:format(
                display(addon.GameNames.profession(skills[index].name)),
                skills[index].rank
            )
        end
    end
    return table.concat(names, ", ")
end

function MembersView:zoneName(signal)
    return signal
        and signal.zone
        and signal.zone > 0
        and addon.NameCatalog.zoneName(self.core.platform, signal.zone)
end

function MembersView:drawMember(row, member)
    local signal = self.signals[member.guid]
    local color = Theme.classColor(member.classID)
    local online = member.presence == "memberStatusOnline"
    Theme.setRoundAvatar(row.avatar, member.target, color, online)
    addon.Art.setPortrait(row.avatar, member.classID)
    local notes = {}
    for _, role in ipairs(combatRoles(self.profileFor(member.guid))) do
        notes[#notes + 1] = L.combatRoles[role]
    end
    if addon.pageAvailable("crafting") and self.artisanFor(member.guid) then
        notes[#notes + 1] = L.membersArtisan
    end
    row:put("name", display(member.target), color, table.concat(notes, " · "))
    row:put("level", member.level and tostring(member.level) or L.none)
    row:put("class", member.className and display(member.className) or "")
    row:put("crafts", self:craftLine(member))
    local zone = online and (member.zone or self:zoneName(signal))
    local close = self:isNear(member, signal)
    local shared = signal and #signal.shared or 0
    local near = {}
    if close then
        near[#near + 1] = L.membersNearChip
    end
    if shared > 0 then
        near[#near + 1] = shared == 1 and L.membersOneQuest or L.membersQuestCount:format(shared)
    end
    if #near == 0 and self.core.discord:inVoice(member.guid) then
        near[1] = L.discordInVoice
    end
    row:put(
        "place",
        zone and display(zone) or memberStatus(member),
        zone and colors.text or ProfileView.presenceColor(member),
        table.concat(near, " · ")
    )
    row.metas.place:SetTextColor(unpack(close and colors.mint or colors.muted))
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
    if members then
        -- The members move: the list is asked for again while someone looks.
        self.core:askRoster(self.core.platform:time(), zoneInterval)
    end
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
            self:tell()
        end
    end
    local detail = self.memberGuid ~= nil
    self.directoryPane:SetShown(not detail)
    self.profileView.pane:SetShown(detail)
    if detail then
        self.profileView:render(selected, width)
    else
        self:updateNeeds(members)
        self:renderDirectory(members, full, width)
    end
end
