local _, addon = ...
-- The two sides of the page of an own dungeon search: the guild, who answered
-- and who could still come, and what the game's group finder found outside it.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Parts, PageParts = addon.GroupParts, addon.PageParts
local Model, Signal = addon.OutsideModel, addon.SignalModel
local View = addon.OutsideView
local ui = View.ui
local action, caption, line = ui.action, ui.caption, ui.line
local colored, heading, list = ui.colored, ui.heading, ui.list
local colors = Theme.colors
local maxTokens = 5
local guildRow, outsideRow = 46, 66

local function className(core, person)
    return Parts.className(core, person.classID or person.member and person.member.classID)
        or person.member and person.member.className and Widgets.display(person.member.className)
end

function View:buildColumns()
    local guild = CreateFrame("Frame", nil, self.frame)
    self.guild, self.guildHead = guild, heading(guild, "guild", L.outsideFromGuild)
    self.guildList = list(guild, guildRow, function(row)
        row.token = Parts.medallion(row, 30)
        row.token:SetPoint("LEFT", 8, 0)
        row.invite = action(row, "primary", L.groupsInvite, function()
            self:act(Parts.invite(self.core, row.person))
        end, 24)
        row.invite:SetPoint("RIGHT", -8, 0)
        row.write = Theme.iconButton(row, "members", L.groupsWhisper, 24, function()
            Parts.whisper(self.core, row.person)
        end)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 46, -5)
        row.name:SetPoint("RIGHT", row.write, "LEFT", -6, 0)
        row.note = line(row, "meta", colors.muted)
        row.note:SetPoint("TOPLEFT", 46, -21)
        row.note:SetPoint("RIGHT", row.write, "LEFT", -6, 0)
    end, function(row, item)
        self:drawMember(row, item)
    end)
    self.guildList.scroll:SetPoint("TOPLEFT", 0, -36)
    self.guildList.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.guildNotice = PageParts.notice(guild, "guild", 36)

    local outside = CreateFrame("Frame", nil, self.frame)
    self.outside = outside
    heading(outside, "activities", L.outsideTitle)
    self.tabs = Theme.segmented(self.frame, {
        { "guild", L.outsideTabGuild },
        { "players", L.outsidePlayers },
        { "groups", L.outsideGroups },
    }, function(key)
        self.side = key == "guild" and "guild" or "outside"
        if key ~= "guild" then
            self.tab = key
        end
        self.messages = nil
        self.owner:refresh()
    end, 28)
    self.roles = {}
    for index = #Signal.roles, 1, -1 do
        local role = Signal.roles[index]
        local control = CreateFrame("Button", nil, outside)
        control:SetSize(26, 26)
        control.icon = control:CreateTexture(nil, "ARTWORK")
        control.icon:SetAllPoints()
        control:SetScript("OnClick", function()
            local field = self.tab == "groups" and "offer" or "wanted"
            local mask = field == "offer" and self.service:offered() or self.service:roles()
            mask = mask + (Signal.hasRole(mask, role.bit) and -role.bit or role.bit)
            self.service[field] = mask > 0 and mask or nil
            self.owner:refresh()
        end)
        control:SetScript("OnEnter", function(owner)
            Theme.showTooltip(owner, L.calendarRoles[role.name], { L.outsideRoleTip })
        end)
        control:SetScript("OnLeave", Theme.hideTooltip)
        self.roles[index] = control
    end
    self.rolesCaption = line(outside, "meta", colors.secondary)
    self.results = list(outside, outsideRow, function(row)
        self:buildResult(row)
    end, function(row, listing)
        self:drawResult(row, listing)
    end)
    self.results.scroll:SetPoint("TOPLEFT", 0, -36)
    self.results.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.notice = PageParts.notice(outside, "search", 36)
    -- Above the button that starts the search.
    self.notice:SetPoint("BOTTOMRIGHT", -16, 42)
    self.begin = action(outside, "primary", L.outsideSearch, function()
        self:act(self.service:search(self.key))
    end, 32)
    self.begin:SetPoint("BOTTOM", 0, 6)
end

function View:buildResult(row)
    row.token = Parts.medallion(row, 40)
    row.token:SetPoint("LEFT", 8, 0)
    row.act = action(row, "primary", L.groupsInvite, function()
        if row.listing.group then
            self:act(self.service:ask(row.listing))
        else
            self:act(self.service:invite(row.listing))
        end
    end, 26)
    row.act:SetPoint("RIGHT", -8, 0)
    row.done = line(row, "meta", colors.successText)
    row.done:SetPoint("RIGHT", -12, 0)
    row.write = action(row, "secondary", L.outsideWrite, function()
        self:openChat(self.service:chat(row.listing), true)
    end, 26)
    row.write:SetPoint("RIGHT", row.act, "LEFT", -6, 0)
    row.members = {}
    for index = 1, maxTokens do
        row.members[index] = Parts.medallion(row, 28)
        row.members[index]:SetPoint("RIGHT", row.act, "LEFT", -(maxTokens - index) * 32 - 12, 0)
    end
    row.name = line(row, "body", colors.text)
    row.place = line(row, "meta", colors.muted)
    row.comment = line(row, "meta", colors.text)
end

function View:drawMember(row, item)
    row.person = item.person
    local heads = item.caption ~= nil
    for _, region in ipairs({ row.token, row.note, row.fill }) do
        region:SetShown(not heads)
    end
    Theme.showOutline(row.edges, not heads)
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", heads and 0 or 46, heads and -18 or -5)
    row.name:SetPoint("RIGHT", heads and row or row.write, heads and "RIGHT" or "LEFT", heads and 0 or -6, 0)
    row.invite:SetShown(item.wants == true and item.person.online and Parts.canInvite(self.core))
    row.write:SetShown(not heads and Parts.canWhisper(self.core))
    if heads then
        Theme.setText(row.name, item.caption)
        row.name:SetTextColor(unpack(colors.secondary))
        return
    end
    row.name:SetTextColor(unpack(colors.text))
    row.write:ClearAllPoints()
    row.write:SetPoint(
        "RIGHT",
        row.invite:IsShown() and row.invite or row,
        row.invite:IsShown() and "LEFT" or "RIGHT",
        row.invite:IsShown() and -6 or -8,
        0
    )
    row.fill:SetColorTexture(unpack(item.wants and colors.selected or colors.surface))
    Theme.setOutline(row.edges, item.wants and colors.selectedEdge or colors.panelEdge)
    row.token:set(item.person, item.role)
    local level = item.person.member and item.person.member.level
    Theme.setText(row.name, colored(item.person) .. (level and "  " .. level or ""))
    Theme.setText(row.note, className(self.core, item.person) or "")
end

-- Members that answered first, then who could still come.
function View:guildItems(row)
    local items, people = {}, self.core.groups:people(self.key)
    local seats = Signal.seat(people)
    local held = {}
    for role, seated in pairs(seats) do
        for _, person in ipairs(seated) do
            held[person.guid] = role
        end
    end
    for index = 2, #people do
        local person = people[index]
        if not person.outsider and not self.core.platform:inOwnGroup(person.guid) then
            items[#items + 1] = { person = person, role = held[person.guid], wants = true }
        end
    end
    local wants = #items
    local candidates = self.service:candidates(self.key, row)
    if #candidates > 0 then
        items[#items + 1] = { caption = L.outsideTold }
        for _, person in ipairs(candidates) do
            items[#items + 1] = { person = person }
        end
    end
    return items, wants
end

function View:drawGuild(row)
    local items, wants = self:guildItems(row)
    self.guildList:set(items)
    Theme.setText(self.guildHead.count, wants > 0 and Parts.interested(wants) or "")
    self.guildNotice:say(#items == 0 and L.outsideGuildNobody or nil, L.outsideGuildNobodyHint)
    self.guildList.scroll:SetShown(#items > 0)
end

function View:drawResult(row, listing)
    row.listing = listing
    local state = self.service:state(listing.key)
    local group = listing.group
    row.token:SetShown(not group)
    local left = group and 12 or 58
    for _, token in ipairs(row.members) do
        token:SetShown(group and self.wide)
    end
    if not group then
        local role
        for _, entry in ipairs(Signal.roles) do
            if
                not role
                and Signal.hasRole(listing.roles, entry.bit)
                and Signal.hasRole(self.wantedMask, entry.bit)
            then
                role = entry.name
            end
        end
        row.token:set(listing, role)
    elseif self.wide then
        self:drawMembers(row, listing)
    end
    caption(row.act, group and L.outsideAsk or L.groupsInvite)
    row.act:SetShown(state == nil)
    row.done:SetShown(state ~= nil)
    Theme.setText(row.done, state == "asked" and L.outsideAskedShort or L.outsideInvited)
    row.write:SetShown(not group)
    local edge = group and (self.wide and row.members[1] or row.act) or row.write
    local comment = listing.comment and L.outsideNote:format(Widgets.display(listing.comment))
    local lines = { row.name, row.place, row.comment }
    for index, text in ipairs(lines) do
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", left, -((comment and 5 or 13) + (index - 1) * 17))
        text:SetPoint("RIGHT", edge, "LEFT", -8, 0)
    end
    Theme.setText(row.name, colored(listing) .. (listing.level and "  " .. listing.level or ""))
    local facts = {}
    facts[1] = className(self.core, listing)
    if group and not self.wide then
        facts[#facts + 1] = L.outsideSize:format(listing.size)
    end
    if listing.area then
        facts[#facts + 1] = listing.near and L.outsideNear:format(Widgets.display(listing.area))
            or Widgets.display(listing.area)
    end
    Theme.setText(row.place, table.concat(facts, " · "))
    row.place:SetTextColor(unpack(listing.near and colors.mint or colors.muted))
    Theme.setText(row.comment, comment or "")
end

-- The members of a listed group, then its free places.
function View.drawMembers(_, row, listing)
    local names = { [1] = "T", [2] = "H", [4] = "D" }
    local index = 0
    for _, person in ipairs(listing.members) do
        index = index + 1
        if row.members[index] then
            row.members[index]:set(person, names[person.assigned or person.roles])
        end
    end
    while index < math.min(listing.size, maxTokens) do
        index = index + 1
        row.members[index]:set({ name = "?" })
    end
    local open = Model.open(listing)
    for _, role in ipairs(Signal.roles) do
        for _ = 1, open[role.name] do
            index = index + 1
            if row.members[index] then
                row.members[index]:vacant(role.name)
            end
        end
    end
    for rest = index + 1, maxTokens do
        row.members[rest]:Hide()
    end
end

function View:drawOutside(row, at)
    local service = self.service
    local searched = service.searched ~= nil or service.pending ~= nil or service.failed
    local places = Model.count(self.free)
    self.wantedMask = service:roles()
    local players = service.searched and service:players() or {}
    local groups = service.searched and service:groupsOpen() or {}
    local rows = self.tab == "groups" and groups or players
    self.tabs.rename(
        "players",
        service.searched and L.outsidePlayersCount:format(#players) or L.outsidePlayers
    )
    self.tabs.rename("groups", service.searched and L.outsideGroupsCount:format(#groups) or L.outsideGroups)
    self.tabs.select(not self.wide and self.side == "guild" and "guild" or self.tab)
    local mask = self.tab == "groups" and service:offered() or self.wantedMask
    for index, role in ipairs(Signal.roles) do
        Parts.roleIcon(self.roles[index].icon, role.name, Signal.hasRole(mask, role.bit) and 1 or 0.3)
        self.roles[index]:SetShown(service.searched ~= nil)
    end
    self.rolesCaption:SetShown(service.searched ~= nil)
    Theme.setText(self.rolesCaption, self.tab == "groups" and L.outsideTheySeek or L.outsideMissing)
    self.results:set(rows)
    local text, hint
    if not searched then
        text = places == 0 and L.outsideFull or L.outsideStart
        hint = places == 0 and L.outsideFullHint
            or service:due(self.key, row, at) and L.outsideStartNow
            or L.outsideStartHint
    elseif service.pending then
        text, hint = L.outsideSearching, ""
    elseif service.failed then
        text, hint = L.outsideFailed, L.outsideFailedHint
    elseif #rows == 0 then
        text = self.tab == "groups" and L.outsideNoGroups or L.outsideNoPlayers
        hint = L.outsideNobodyHint
    end
    self.notice:say(text, hint)
    self.results.scroll:SetShown(text == nil)
    self.begin:SetShown(not searched)
    Theme.styleButton(self.begin, service:due(self.key, row, at) and "primary" or "secondary")
    return #rows
end

function View:found(count)
    if self.tab == "groups" then
        return count == 1 and L.outsideGroupsForOne or L.outsideGroupsFor
    end
    return count == 1 and L.outsidePlayersForOne or L.outsidePlayersFor
end
