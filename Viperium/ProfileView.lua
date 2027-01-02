local _, addon = ...
-- The profile of a member: who they are, what they wear, their professions
-- (ProfileViewSummary) and, behind the segments, the full lists
-- (ProfileViewLists). Here are the head of the page and what it shows of the two.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display, setText = Theme.colors, Widgets.display, Theme.setText

local ProfileView = {}
ProfileView.__index = ProfileView
addon.ProfileView = ProfileView

local segmentTop = 68
local sections = {
    { "summary", L.profileSummary },
    { "equipment", L.profileOpenEquipment },
    { "talents", L.profileTalents },
    { "recipes", L.profileRecipes },
    { "training", L.profileTraining },
}

local line = Theme.textLine

function ProfileView.memberStatus(member)
    local age = member.lastOnline
    if not age then
        return L[member.presence]
    elseif age.unit == "recent" then
        return L.memberOfflineRecent
    end
    return L.memberOfflineAge[age.unit][age.value == 1 and 1 or 2]:format(age.value)
end

function ProfileView.presenceColor(member)
    if member.presence == "memberStatusOnline" then
        return colors.mint
    elseif member.presence == "memberStatusMobile" then
        return colors.sky
    end
    return colors.muted
end

local function observedLine(platform, observedAt, caption)
    if addon.isInteger(observedAt, 1, 4294967295) then
        return (caption or L.profileObserved):format(
            addon.CalendarWords.shortMoment(observedAt, platform:serverTime())
        )
    end
end

-- For the pieces of the page.
ProfileView.ui = { observedLine = observedLine }

--- `covered` leaves out the name, the buttons and the row of the sections, which the
--- page of the joystick has over it (PadCover.lua).
function ProfileView.new(core, parent, openCrafting, openComparison, covered)
    local self = setmetatable({
        core = core,
        section = "summary",
        covered = covered,
        -- Where the sections begin.
        top = covered and 0 or segmentTop + 42,
    }, ProfileView)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    self.pane = pane
    self:buildHeader(openCrafting, openComparison)
    if covered then
        -- Written and pressed as ever, and never seen.
        local hidden = CreateFrame("Frame", nil, pane)
        hidden:Hide()
        for _, name in ipairs({ "name", "bio", "status", "order", "invite", "contact", "segments", "compare" }) do
            self[name]:SetParent(hidden)
        end
    end
    self:buildSummary()
    self:buildList()
    return self
end

function ProfileView:buildHeader(openCrafting, openComparison)
    local pane, core = self.pane, self.core
    self.name = line(pane, "banner", colors.text)
    self.name:SetPoint("LEFT", pane, "TOPLEFT", 0, -16)
    self.bio = line(pane, "body", colors.secondary)
    self.bio:SetPoint("LEFT", pane, "TOPLEFT", 0, -46)
    self.status = line(pane, "body", colors.mint)
    self.status:SetPoint("LEFT", self.bio, "RIGHT", 0, 0)
    local api = core.platform.api
    local chat, party = api.ChatFrameUtil, api.C_PartyInfo
    local function action(text, width, method, online)
        return Theme.actionButton(pane, "secondary", text, width, function()
            local member = self.selected
            if
                member
                and core:verified()
                and member.guid ~= core.character
                and (not online or member.presence == "memberStatusOnline")
            then
                core.platform:read(method, member.target)
            end
        end, 34)
    end
    self.canContact = chat and type(chat.SendTell) == "function"
    self.canInvite = party and type(party.InviteUnit) == "function"
    self.order = Theme.actionButton(pane, "primary", L.craftPersonalWith, 150, function()
        local member = self.selected
        if addon.pageAvailable("crafting") and member and core.crafting:hasArtisanRecipes(member.guid) then
            openCrafting(member.guid)
        end
    end, 34)
    self.invite = action(L.profileInvite, 86, party and function(name)
        addon.GameWindows.did(core.platform, "invite")
        return party.InviteUnit(name)
    end, true)
    self.contact = action(L.profileContact, 96, function(name)
        addon.GameWindows.whisper(core.platform, name)
    end, false)
    self.segments = Theme.segmentedBar(pane, 32, function(key)
        if key ~= self.section then
            self:selectTab(key)
        end
    end)
    self.segments:SetPoint("TOPLEFT", 0, -segmentTop)
    self.compare = Theme.actionButton(pane, "secondary", L.upgradeCompare, 112, function()
        if addon.pageAvailable("upgrades") and self.selected and core:verified() then
            openComparison(self.selected.guid)
        end
    end, 32)
    self.compare:SetPoint("TOPRIGHT", 0, -segmentTop)
end

-- Places the buttons of the head from the right and gives the texts the rest.
function ProfileView:placeHeader(width)
    local right = 0
    for _, control in ipairs({ self.order, self.invite, self.contact }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -right, -4)
            right = right + control:GetWidth() + 8
        end
    end
    local room = math.max(120, width - right - 12)
    self.name:SetWidth(room)
    local bio, zone = math.ceil(Theme.textWidth(self.bio, 7)) + 2, self.selected and self.selected.zone
    local status = math.ceil(Theme.textWidth(self.status, 7)) + 2
    if zone then
        -- Where they are, when class and race stay whole beside it.
        local plain = self.status:GetText()
        setText(self.status, plain .. " · " .. display(zone))
        local whole = math.ceil(Theme.textWidth(self.status, 7)) + 2
        if bio + whole > room then
            setText(self.status, plain)
        else
            status = whole
        end
    end
    self.bio:SetWidth(math.max(60, math.min(bio, room - status)))
end

function ProfileView:clear()
    self.scroll:SetVerticalScroll(0)
    self.table.scroll:SetVerticalScroll(0)
    self.selected, self.settingsReady = nil, nil
    self.section = "summary"
    self.trainingMode = nil
    self.trainingProjection = nil
    self.recipeSource, self.recipeRows = nil, nil
    self.talentProjection = nil
end

function ProfileView:selectTab(section)
    self.section = section
    self.scroll:SetVerticalScroll(0)
    self.table.scroll:SetVerticalScroll(0)
    local member = self.selected
    local profiles = self.core.profiles
    if member and section == "talents" and member.guid == self.core.character then
        -- The client tells every change of the talents: they are asked for again
        -- only when their last reading was not whole.
        if profiles.buildStatus ~= "committed" then
            profiles:markProfileDirty("talents")
        end
    end
    self:render(member, self.width)
end

function ProfileView:render(member, width)
    self.selected, self.width = member, width
    if not member then
        setText(self.name, L.membersPending)
        setText(self.bio, "")
        setText(self.status, "")
        for _, control in ipairs({
            self.summary,
            self.list,
            self.contact,
            self.invite,
            self.order,
            self.compare,
            self.segments,
        }) do
            control:Hide()
        end
        self:placeHeader(width)
        return
    end
    local core = self.core
    local saved = core.profiles:memberProfile(member.guid)
    local current = member.guid == core.character
    local progress = core.private:progression(member.guid)
    local canReadTraining = current or progress ~= nil
    if not canReadTraining and self.section == "training" then
        self.section = "summary"
    end
    local shown = {}
    for _, section in ipairs(sections) do
        if section[1] ~= "training" or canReadTraining then
            shown[#shown + 1] = section
        end
    end
    self.shownSections = shown
    self.segments:Show()
    self.segments:set(shown)
    self.segments:select(self.section)
    local race = addon.RosterReader.raceName(core.platform, member)
    local details = {
        member.className
                and L.profileClassLevel:format(display(member.className), tostring(member.level or L.none))
            or L.profileLevelShort:format(member.level or L.none),
    }
    if race then
        details[#details + 1] = display(race)
    end
    setText(self.name, display(member.target))
    self.name:SetTextColor(unpack(Theme.classColor(member.classID)))
    self.about = table.concat(details, " · ")
    setText(self.bio, self.about .. " · ")
    setText(self.status, ProfileView.memberStatus(member))
    self.status:SetTextColor(unpack(ProfileView.presenceColor(member)))
    self.contact:SetShown(not current)
    self.contact:SetEnabled(not not self.canContact)
    self.invite:SetShown(not current)
    local grouped = core.platform:inOwnGroup(member.guid)
    Theme.allow(
        self.invite,
        self.canInvite and member.presence == "memberStatusOnline" and not grouped,
        grouped and L.groupsAlreadyInGroup or L.why.offline
    )
    self.order:SetShown(
        addon.pageAvailable("crafting") and not current and core.crafting:hasArtisanRecipes(member.guid)
            or false
    )
    self:placeHeader(width)
    local summary = self.section == "summary"
    self.summary:SetShown(summary)
    self.list:SetShown(not summary)
    self.compare:SetShown(
        addon.pageAvailable("upgrades")
            and self.section == "equipment"
            and type(saved and saved.equipment) == "table"
    )
    if summary then
        self:renderSummary(member, saved, current, width - 14)
    else
        self:renderList(saved, current, progress)
    end
end
