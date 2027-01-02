local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local View, Groups = addon.PadGroups, addon.GroupsView
local Model, Group = addon.SignalModel, addon.GroupParts
local Parts, display, colors = addon.PadParts, Widgets.display, addon.Theme.colors

-- The page of a search with the joystick (PadCard.lua): the group, what the player
-- finds there and what the author wants on the left; on the right how to join, or
-- for who searches the ones to invite. What takes something back is in «Altro».

-- Who can be invited from the page at once: two buttons for each.
local invited = 7

function View:buildDetails()
    self.card = addon.PadCard.new(self.core, self.pane, self.parent, self.heading)
    self.details = self.card.pane
    -- Where a search opened from elsewhere goes back to its top.
    self.scroll = self.card.sheet.scroll
    self.giveUp = Parts.hidden(self.details, function()
        self.message = self.service:setInterest(self.key, false)
        self:refresh()
    end)
    self.withdraw = Parts.hidden(self.details, function()
        local own = self.service:get(self.key).owner == self.core.character
        local status, listing
        if own then
            status, listing = self.core.outside:stop(self.key)
        else
            status = self.service:moderate(self.key)
        end
        if status == "signalWithdrawn" or status == "signalModerated" then
            self:open()
        end
        self.message = listing or status
        self:refresh()
    end)
end

local function personRow(person, role)
    local class = person.member and Theme.classColor(person.member.classID)
    return {
        "members",
        person.outsider and display(person.name) or Group.author(person.member, person.own, true),
        role and L.calendarRoles[role] or nil,
        class or colors.text,
    }
end

-- The five places of a dungeon group and who is left over, or who wants to join.
local function groupParts(row, people)
    local parts, others = {}, {}
    if row.kind == "dungeon" then
        local seats, unseated, free = Model.seat(people)
        local rows, taken = {}, { T = 0, H = 0, D = 0 }
        for index, role in ipairs(Group.places) do
            taken[role] = taken[role] + 1
            local person = seats[role][taken[role]]
            rows[index] = person and personRow(person, role)
                or { "ring", L.groupsPlace, L.calendarRoles[role], colors.muted }
        end
        local seeking = row.copy and "" or " · " .. Group.missing(free)
        parts[1] = { L.groupsComposition .. seeking, rows, 2 }
        for _, person in ipairs(unseated) do
            others[#others + 1] = personRow(person)
        end
    else
        for index = 2, #people do
            others[index - 1] = personRow(people[index])
        end
    end
    if others[1] then
        parts[#parts + 1] = { row.kind == "dungeon" and L.groupsOthers or L.groupsWhoWants, others, 2 }
    end
    return parts
end

-- Who searches invites: the ones in the game who are not in the group yet.
function View:inviteActions(people, row, at)
    local core, words = self.core, L.padGroups
    local actions = { { title = L.padCompany.invite }, { text = Group.waiting(self.service, row, at) } }
    local able, waiting = Group.canInvite(core), 0
    for _, person in ipairs(people) do
        local free = not person.own and not person.outsider and person.online
        if free and not core.platform:inOwnGroup(person.guid) then
            waiting = waiting + 1
            if waiting <= invited and able then
                actions[#actions + 1] = {
                    words.invite:format(Widgets.memberName(person.member)),
                    function()
                        self.message = Group.invite(core, person)
                        self:refresh()
                    end,
                    gold = waiting == 1,
                    share = 0.7,
                }
                actions[#actions + 1] = {
                    L.groupsWhisper,
                    function()
                        Group.whisper(core, person, nil, Group.about(core, row))
                    end,
                    share = 0.3,
                    key = "whisper:" .. person.guid,
                    off = not Group.canWhisper(core) and L.why.combat or nil,
                }
            end
        end
    end
    if waiting == 0 then
        actions[#actions + 1] = { text = words.nobodyYet }
    elseif waiting > invited then
        actions[#actions + 1] = { text = words.others:format(waiting - invited) }
    end
    return actions
end

function View:select(key)
    Groups.select(self, key)
    self.list:point(key)
    if self.screen == "details" then
        self.card:begin()
    end
end

-- How to join the search of somebody else.
function View:joinActions(row, at, reason)
    local service, words = self.service, L.padGroups
    local joins = Model.joinable(row) and not row.copy
    local refusal = self:refusal(row, reason)
    local actions = { { title = words.join }, { text = refusal or Group.waiting(service, row, at) } }
    local function put(action)
        actions[#actions + 1] = action
    end
    if joins and not refusal and row.kind == "dungeon" then
        put({
            roles = service:myRoles(),
            pick = function(mask)
                service:chooseRoles(mask)
                if self.interested then
                    self.message = service:setInterest(self.key, true, mask)
                end
                self:refresh()
            end,
        })
    end
    if joins and self.interested then
        put({ text = L.signalInterestAdded })
    elseif joins then
        put({
            L.signalInterested,
            function()
                self.message = service:setInterest(self.key, true)
                self:refresh()
            end,
            gold = true,
            off = refusal,
        })
    end
    local member = self.core.roster.members[row.owner]
    if Group.canWhisper(self.core) and member and member.target then
        put({
            words.write:format(Widgets.memberName(member)),
            function()
                Group.whisper(self.core, { guid = row.owner }, nil, Group.about(self.core, row))
            end,
            gold = not joins,
            off = refusal,
        })
    end
    return actions
end

function View:refreshDetails(row, at)
    local own = row.owner == self.core.character
    local context = row.kind == "questing" and self.service:questContext(at) or { quests = {} }
    local reason = not own and Model.relevance(row, self.service:level(), context) or nil
    self.interested = select(2, self.service:interestRoster(self.key))
    local people, parts = self.service:people(self.key), {}
    if Model.joinable(row) then
        parts = groupParts(row, people)
    end
    for _, part in ipairs(not own and self.gives(self.service.needs:of(row, at)) or {}) do
        parts[#parts + 1] = part
    end
    local wants = {}
    for index, want in ipairs(self:wantRows(row, at)) do
        wants[index] = { want.icon, display(want.text), want.note }
    end
    if wants[1] then
        parts[#parts + 1] = { own and L.groupsYouWant or L.groupsAuthorWants, wants, #wants > 4 and 2 or 1 }
    end
    local warning = self:warning({ row = row, reason = reason })
    self.card:draw({
        title = display(self.service:label(row)),
        text = own and L.signalOwn or L.signalKinds[Model.category(row)] .. " · " .. Group.author(
            self.core.roster.members[row.owner],
            false
        ),
        subject = self:subjectOf(row),
        note = row.copy and L.signalCopyDetail or warning and display((warning:gsub("\n", " "))) or nil,
        parts = parts,
        actions = own and self:inviteActions(people, row, at) or self:joinActions(row, at, reason),
    })
end

-- The same table for the same search, so that its picture is drawn once.
function View:subjectOf(row)
    if self.subjectKey ~= self.key then
        self.subjectKey, self.subject = self.key, Group.subject(self.core, row)
    end
    return self.subject
end

--- What takes something back, for «Altro».
function View:searchActions()
    local row, more = self.service:get(self.key), {}
    if not row then
        return more
    end
    local own = row.owner == self.core.character
    if self.interested and not own then
        more[1] = { L.signalInterestCancel, self.giveUp }
    end
    if own or not row.copy and self.service:canModerate(self.core.character) then
        more[#more + 1] = { own and L.signalWithdraw or L.signalModerate, self.withdraw }
    end
    return more
end

--- The way back in the bar; nothing where the screens of the mouse have theirs.
function View:shellPath()
    local row = self.screen == "details" and self.service:get(self.key)
    if not row and self.screen ~= "form" then
        return nil
    end
    return {
        {
            text = L.padGroups.searches,
            open = function()
                self:open()
            end,
        },
        { text = row and display(self.service:label(row)) or L.groupsNewSearch },
    }
end
