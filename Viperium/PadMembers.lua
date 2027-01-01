local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Members, Directory = addon.MembersView, addon.MemberDirectory
local display = addon.Widgets.display

-- Membri with the joystick: the names on the left, who each one is on the
-- right. What is known of a member comes from the page of the mouse
-- (MembersView.lua), whose chips are here lists of their own.
local View = setmetatable({}, { __index = Members })
View.__index = View
addon.PadMembers = View

local roles = { tank = "TANK", healer = "HEALER", damager = "DAMAGER" }
local lists = { "all", "online", "tank", "healer", "damager", "artisan", "near", "quests" }

local function online(member)
    return member.presence == "memberStatusOnline"
end

-- Whether a member belongs to a list; all but the first are of who is online.
function View:belongs(key, member)
    if key == "all" then
        return true
    elseif not online(member) then
        return false
    elseif roles[key] then
        return Directory.hasRole(self.profileFor(member.guid), roles[key])
    elseif key == "artisan" then
        return addon.pageAvailable("crafting") and self.artisanFor(member.guid)
    end
    local signal = self.signals[member.guid]
    if key == "near" then
        return self:isNear(member, signal)
    end
    return key == "online" or signal ~= nil and #signal.shared > 0
end

-- The names of the lists that have somebody, and who is in the shown one.
function View:sort(members)
    local names, own = {}, members and self.core.roster.members[self.core.character]
    self.signals = self:questSignals()
    self.ownZone = own and own.zone
    local shown = {}
    for _, key in ipairs(lists) do
        local found = {}
        for _, member in ipairs(members or {}) do
            if self:belongs(key, member) then
                found[#found + 1] = member
            end
        end
        if found[1] or key == "all" or key == self.listed then
            names[#names + 1] = { key, L.padMembers.lists[key], #found }
        end
        shown = key == self.listed and found or shown
    end
    if self.listed == "all" then
        -- Who is there first, each part by name as the guild list is.
        local here, away = {}, {}
        for _, member in ipairs(shown) do
            local part = online(member) and here or away
            part[#part + 1] = member
        end
        for _, member in ipairs(away) do
            here[#here + 1] = member
        end
        shown = here
    end
    return names, shown
end

function View:sheetOf(member)
    local words, signal, platform = L.padMembers, self.signals[member.guid], self.core.platform
    local zone = online(member) and (member.zone or self:zoneName(signal))
    local plays, facts = {}, {}
    for index, role in ipairs(Directory.combatRoles(self.profileFor(member.guid))) do
        plays[index] = L.combatRoles[role]
    end
    local function add(name, value)
        if value and value ~= "" then
            facts[#facts + 1] = { name, value }
        end
    end
    add(words.where, zone and display(zone) or addon.ProfileView.memberStatus(member))
    add(words.plays, table.concat(plays, ", "))
    add(words.crafts, self:craftLine(member))
    add(L.profileFacts.rank, member.rankLabel and display(member.rankLabel))
    add(words.voice, self.core.discord:inVoice(member.guid) and L.discordInVoice)
    local quests = {}
    for index, id in ipairs(signal and signal.shared or {}) do
        quests[index] = { "quest", addon.NameCatalog.questName(platform, id), words.both }
        if not quests[index][2] then
            quests[index] = nil
            break
        end
    end
    return {
        title = display(member.target),
        color = Theme.classColor(member.classID),
        text = member.className and words.level:format(display(member.className), member.level or 0)
            or L.letters.level:format(member.level or 0),
        subject = zone and addon.Art.eventSubject("social", zone) or nil,
        facts = facts,
        parts = quests[1] and { { words.together, quests } } or nil,
    }
end

function View:entryOf(member)
    local core = self.core
    local signal = self.signals[member.guid]
    local zone = online(member) and (member.zone or self:zoneName(signal))
    local other = member.guid ~= core.character
    return {
        key = member.guid,
        name = display(member.target),
        color = Theme.classColor(member.classID),
        text = zone and display(zone) or addon.ProfileView.memberStatus(member),
        value = member.level and tostring(member.level),
        classID = member.classID or 0,
        online = online(member),
        verb = L.padMembers.profile,
        open = function()
            self:openMember(member.guid)
        end,
        primary = other and online(member) and addon.GroupParts.canWhisper(core) and {
            L.profileContact,
            function()
                addon.GroupParts.whisper(core, member)
            end,
        } or nil,
        sheet = function()
            return self:sheetOf(member)
        end,
    }
end

--- What «Altro» offers: a name to look for, and the chosen one in the group.
function View:more()
    if self.memberGuid then
        return self:profileActions()
    end
    local more, member = { { L.membersSearch, self.find } }, self.list.shown
    member = member and self.core.roster.members[member.key]
    if member and member.guid ~= self.core.character and online(member) then
        more[2] = { L.padMembers.invite, self.invite, own = true }
    end
    return more
end

-- Who the profile is of, over its chapters: X writes to them.
function View:drawProfile(member)
    local profile = self.profileView
    local width = math.floor(self.pane:GetWidth() / addon.GamepadStage.zoom)
    profile:render(member, width)
    if not member then
        return
    end
    local zone = online(member) and member.zone
    local status = addon.ProfileView.memberStatus(member) .. (zone and " · " .. display(zone) or "")
    local guide = addon.ClassGuide.get(member.classID)
    local room = self.cover:dress({
        title = display(member.target),
        color = Theme.classColor(member.classID),
        text = profile.about .. " · " .. status,
        subject = guide and self:picture(guide.cover),
        chapters = profile.shownSections,
        chapter = profile.section,
        gold = member.guid ~= self.core.character and profile.canContact and {
            L.profileContact,
            function()
                profile.contact:Click()
            end,
        } or nil,
    })
    if room then
        profile:render(member, width)
        self.cover:fade()
    end
end

-- The same table for the same class, so that its picture is drawn once.
function View:picture(cover)
    if not self.subject or self.subject.cover ~= cover then
        self.subject = { file = addon.Art.picture(cover), cover = cover }
    end
    return self.subject
end

-- The other buttons of a profile, when they can be pressed.
function View:profileActions()
    local profile, more = self.profileView, {}
    for _, action in ipairs({
        { L.craftPersonalWith, profile.order },
        { L.padMembers.invite, profile.invite },
        { L.upgradeCompare, profile.compare },
    }) do
        local control = action[2]
        if control:IsShown() and control:IsEnabled() then
            more[#more + 1] = action
        end
    end
    return more
end

function View:buildMore()
    local find = CreateFrame("Button", nil, self.pane)
    find:Hide()
    find:SetScript("OnClick", function()
        addon.GamepadPage.write(self.membersSearch)
    end)
    local invite = CreateFrame("Button", nil, self.pane)
    invite:Hide()
    invite:SetScript("OnClick", function()
        local chosen = self.list.shown
        if chosen then
            local result = addon.GroupParts.invite(self.core, { guid = chosen.key })
            addon.Widgets.printLine(L[result])
        end
    end)
    self.find, self.invite = find, invite
end

function View:refresh()
    if not self.pane:IsShown() then
        return
    end
    local members = self.core:visibleMembers()
    if members then
        self.core:askRoster(self.core.platform:time(), 30)
    end
    local selected
    for _, member in ipairs(self.memberGuid and members or {}) do
        selected = member.guid == self.memberGuid and member or selected
    end
    if self.memberGuid and members and not selected then
        self:clearSelection()
        self:tell()
    end
    local detail = self.memberGuid ~= nil
    self.list.pane:SetShown(not detail)
    self.profileView.pane:SetShown(detail)
    -- The chapters of the profile are those of the mouse, without pictures of their own.
    self.signed = not detail
    if detail then
        self:drawProfile(selected)
        return
    end
    self.cover.sheet.pane:Hide()
    local names, shown = self:sort(members)
    self.table.entries = shown
    local entries = {}
    for index, member in ipairs(shown) do
        entries[index] = {
            key = member.guid,
            make = function()
                return self:entryOf(member)
            end,
        }
    end
    local message = not members and L.membersPending
        or not shown[1] and (self.listed == "online" and L.membersNobodyOnline or L.membersNoMatches)
        or nil
    self.list:set(names, self.listed, entries, message)
end

function View.new(core, frame, title, openCrafting, openComparison)
    local self = setmetatable({ core = core, frame = frame, listed = "online", signals = {} }, View)
    self.profileFor = function(guid)
        return core.profiles:memberProfile(guid)
    end
    self.artisanFor = function(guid)
        return core.crafting:isArtisan(guid)
    end
    local pane = addon.PadParts.pane(frame, title)
    pane:Hide()
    self.pane = pane
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:refresh()
    end)
    -- The members in the list, for the path in the bar.
    self.table = { entries = {} }
    self.membersSearch = Theme.textField(pane, 220, L.membersSearch, 72)
    self.membersSearch:Hide()
    self.membersSearch.letters = function(text)
        return self:letters(text)
    end
    self:buildMore()
    local profile = addon.ProfileView.new(core, pane, openCrafting, openComparison, true)
    self.profileView = profile
    self.cover = addon.PadCover.new(core, frame, title, profile.pane, function(section)
        profile:selectTab(section)
        self:refresh()
    end)
    self.cover.sheet.pane:SetParent(pane)
    self.cover:scrolls(profile.scroll, profile.table.scroll)
    return self
end

--- The letters that go on from the names of the guild, and the first of them.
function View:letters(text)
    local key = addon.asciiLower(addon.trim(text:gsub("%-", " "), nil))
    local found = {}
    for _, member in ipairs(self.core:visibleMembers() or {}) do
        if addon.asciiLower(member.target or ""):find(key, 1, true) then
            found[#found + 1] = member
        end
    end
    self.table.entries = found
    return Members.letters(self, text)
end
