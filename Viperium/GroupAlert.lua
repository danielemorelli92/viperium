local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts

-- The proposal card: a search of the guild with its picture, the reason it
-- matters to this player and the answer one click away. It is a NoticeCard; a
-- click opens it on the places, the quests and the loot. It shows one search
-- at a time; UI:notify keeps the others waiting.
local Alert = {}
Alert.__index = Alert
addon.GroupAlert = Alert

local PAD, SECONDS, OPEN_SECONDS = 12, 25, 60
local REASON = addon.NoticeCard.width - 2 * PAD - 20 -- a reason, after its sign
local MAX_LINES, MAX_ITEMS = 3, 6
local colors = Theme.colors
local titles = {
    noticeSignalDungeonNeeded = "groupAlertTitle",
    noticeSignalHelpNeeded = "groupAlertHelp",
    noticeGroupInterest = "groupAlertInterest",
    noticeSignalDungeon = "groupAlertDungeon",
    noticeSignalHelp = "groupAlertAsk",
    noticeSignalPvp = "groupAlertPvp",
    noticeSignalBattleground = "groupAlertPvp",
}

function Alert.handles(key)
    return titles[key] ~= nil
end

function Alert.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Alert)
end

local function build(self)
    local card = addon.NoticeCard.new(self.core, function()
        self:finish()
    end, function()
        self:expand(not self.expanded)
    end)
    Theme.hint(card, function()
        return self.expanded and L.groupAlertLess or L.groupAlertMore, { L.noticeMove }
    end)
    -- The answer beside the texts, also on the small card.
    card.answer = Theme.actionButton(card, "primary", "", 88, function()
        self:accept()
    end, 24)
    Theme.buttonFont(card.answer, "meta")
    Theme.styleButton(card.answer, "primary", true)
    card.answer:SetPoint("TOPRIGHT", -8, -32)
    card.why = Theme.text(card, "meta", colors.successText)
    card.why:SetPoint("TOPLEFT", card.detail, "BOTTOMLEFT", 0, -4)
    card.why:SetWidth(addon.NoticeCard.textWidth + 30)
    card.why:SetWordWrap(false)

    local more = CreateFrame("Frame", nil, card)
    more:SetPoint("BOTTOMLEFT")
    more:SetPoint("BOTTOMRIGHT")
    more:Hide()
    card.more = more
    local line = Theme.line(more, "TOP", colors.dividerStrong)
    line:SetPoint("TOPLEFT", PAD, 0)
    line:SetPoint("TOPRIGHT", -PAD, 0)
    card.places = Theme.text(more, "meta", colors.secondary)
    card.places:SetPoint("TOPLEFT", PAD, -14)
    card.places:SetWordWrap(false)
    card.slots = Parts.slots(more, 22)
    card.slots:SetPoint("TOPRIGHT", -PAD, -9)
    card.reasons = {}
    for index = 1, MAX_LINES do
        local reason = CreateFrame("Frame", nil, more)
        reason:SetHeight(18)
        reason.icon = Theme.icon(reason, "quest", 14, colors.gold)
        reason.icon:SetPoint("LEFT", 0, 0)
        reason.text = Theme.text(reason, "meta", colors.text)
        reason.text:SetPoint("LEFT", 20, 0)
        reason.text:SetPoint("RIGHT", 0, 0)
        reason.text:SetWordWrap(false)
        card.reasons[index] = reason
    end
    card.items = {}
    for index = 1, MAX_ITEMS do
        card.items[index] = Theme.itemSlot(more, 28)
    end
    card.itemText = Theme.text(more, "meta", colors.successText)
    card.itemText:SetWordWrap(false)
    local function button(kind, caption, onClick)
        local control = Theme.actionButton(more, kind, caption, 84, onClick, 26)
        Theme.buttonFont(control, "meta")
        return Theme.styleButton(control, kind, true)
    end
    card.primary = button("primary", "", function()
        self:accept()
    end)
    card.primary:SetPoint("BOTTOMLEFT", PAD, PAD)
    card.second = button("secondary", L.groupsWhisper, function()
        Parts.whisper(self.core, self.person, nil, Parts.about(self.core, self.row))
    end)
    card.details = button("secondary", L.groupAlertPage, function()
        local key = self.key
        self:finish()
        self.ui.groupHud:open(key)
    end)
    card.details:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.card = card
    return card
end

function Alert:shown()
    return self.card ~= nil and self.card:IsShown()
end

--- Closes the card and lets the next waiting notice through.
function Alert:finish()
    if self:shown() then
        self.card:Hide()
        self.key, self.person = nil, nil
        self.ui:combatEnded()
    end
end

--- Opens the card on its details, or back to the small one.
function Alert:expand(expanded)
    local card = self.card
    self.expanded = expanded
    card.more:SetShown(expanded)
    local beside = self.answerable and not expanded
    card.answer:SetShown(beside)
    -- The title and the line under it stop at the answer.
    local width = addon.NoticeCard.textWidth - (beside and card.answer:GetWidth() - 20 or 0)
    card.title:SetWidth(width)
    card.detail:SetWidth(width)
    card:SetHeight(card.compact + (expanded and self.extra or 0))
    -- Reading takes longer than answering.
    card.total = expanded and OPEN_SECONDS or SECONDS
    card.left = card.total
    addon.NoticeCard.arrange()
end

function Alert:accept()
    local core = self.core
    local status
    if self.notice == "noticeGroupInterest" then
        status = Parts.invite(core, self.person)
    elseif Model.joinable(self.row) then
        status = core.groups:setInterest(self.key, true)
    end
    if status then
        Widgets.printLine(L[status])
    end
    self:finish()
    self.ui:refresh()
end

-- "Mi interessa" only when the player can still say so.
local function joinable(core, key)
    local _, interested = core.groups:interestRoster(key)
    return not interested
end

--- The reasons as lines: quests by name, then recipes. Items are icons.
function Alert.reasons(needs)
    local lines = {}
    local function add(rows, icon, note)
        for _, entry in ipairs(rows) do
            lines[#lines + 1] = { icon = icon, text = entry.name, note = note }
        end
    end
    add(needs.quests, "quest", L.groupNeedsNoteQuest)
    add(needs.pickup, "quest", L.groupNeedsNotePickup)
    add(needs.recipes, "recipeExchange", L.groupNeedsNoteRecipe)
    local hidden = #lines - MAX_LINES
    if hidden > 0 then
        hidden = hidden + 1
        for index = #lines, MAX_LINES, -1 do
            lines[index] = nil
        end
        lines[MAX_LINES] = { icon = "right", text = L.groupsMore:format(hidden) }
    end
    return lines
end

-- Who wants to join, as the notice says; nobody when they withdrew.
local function applicant(people, entry)
    local guid = type(entry.scope) == "string" and entry.scope:match("/([^/]+)$")
    local person
    for _, each in ipairs(people) do
        person = each.guid == guid and each or person
    end
    return person
end

-- The line under the title, short because the answer is beside it: the class of
-- who wants to join; else the author, after the time of a group that leaves later.
local function detail(row, person, interest, at)
    local member = person.member
    if interest then
        return member.className
                and L.membersClassLevel:format(Widgets.display(member.className), member.level or 0)
            or ""
    elseif row.start > at and member then
        return addon.CalendarWords.sentence(addon.CalendarWords.shortMoment(row.start, at))
            .. " · "
            .. Parts.classed(member.target, member.classID)
    end
    return Parts.author(member, false, true)
end

-- The whole line below: what the player finds there, or the role that who wants
-- to join can play, and in which group.
local function whyLine(service, row, person, needs)
    if not needs then
        local role, where = Parts.roleNames(person.roles), service:label(row)
        return role ~= "" and role .. " · " .. where or where
    elseif needs.shared then
        return L.groupNeedsShared
    end
    return table.concat(addon.GroupNeeds.phrases(needs, true), ", ")
end

-- The reasons and the items, measured from the top of their own part. Returns
-- where they end.
local function drawNeeds(card, needs)
    local y = 40
    local lines = Alert.reasons(needs)
    for index, line in ipairs(card.reasons) do
        local reason = lines[index]
        line:SetShown(reason ~= nil)
        if reason then
            line:SetPoint("TOPLEFT", PAD, -y)
            line:SetPoint("TOPRIGHT", -PAD, -y)
            Theme.setIcon(line.icon, reason.icon, colors.gold)
            local text = Widgets.display(reason.text) .. (reason.note or "")
            Theme.fitText(line.text, text, "meta", REASON)
            y = y + 20
        end
    end
    local count = math.min(MAX_ITEMS, #needs.items)
    if count > 0 then
        y = y + 4
    end
    for index, slot in ipairs(card.items) do
        local item = index <= count and needs.items[index]
        slot:SetShown(item ~= false)
        if item then
            slot:SetPoint("TOPLEFT", PAD + (index - 1) * 32, -y)
            Theme.setItemSlot(slot, item.id)
        end
    end
    card.itemText:SetShown(count > 0)
    if count > 0 then
        card.itemText:ClearAllPoints()
        card.itemText:SetPoint("LEFT", card.items[count], "RIGHT", 10, 0)
        card.itemText:SetWidth(addon.NoticeCard.width - 2 * PAD - count * 32 - 6)
        Theme.setText(
            card.itemText,
            #needs.items == 1 and L.groupNeedsItemOneShort or L.groupNeedsItemsShort:format(#needs.items)
        )
        y = y + 34
    end
    if needs.shared then
        card.reasons[1]:Show()
        card.reasons[1]:SetPoint("TOPLEFT", PAD, -y)
        card.reasons[1]:SetPoint("TOPRIGHT", -PAD, -y)
        Theme.setIcon(card.reasons[1].icon, "quest", colors.gold)
        Theme.fitText(card.reasons[1].text, L.groupNeedsShared, "meta", REASON)
        y = y + 20
    end
    return y
end

-- The buttons: the answer when the player can still give it, and the whisper.
function Alert:drawAnswers(row, person, interest)
    local core, card = self.core, self.card
    self.answerable = interest and Parts.canInvite(core) and not core.platform:inOwnGroup(person.guid)
        or not interest and Model.joinable(row) and joinable(core, self.key)
    local answer = interest and L.groupsInvite or L.signalInterested
    Theme.setText(card.answer, answer)
    card.answer:SetWidth(math.ceil(Theme.textWidth(card.answer.label, 6)) + 20)
    card.primary:SetShown(self.answerable)
    Theme.setText(card.primary, answer)
    card.primary:SetWidth(math.ceil(Theme.textWidth(card.primary.label, 7)) + 24)
    card.second:ClearAllPoints()
    if self.answerable then
        card.second:SetPoint("LEFT", card.primary, "RIGHT", 8, 0)
    else
        card.second:SetPoint("BOTTOMLEFT", PAD, PAD)
    end
    card.second:SetShown(Parts.canWhisper(core))
end

--- Shows the card for a notice about a live signal. Returns false when the
--- signal is gone, so the plain notice can be used.
function Alert:show(notice, entry)
    local core = self.core
    local service, at = core.groups, core.platform:serverTime()
    local key = entry and entry.entity
    local row = key and service:get(key)
    if not row or not at then
        return false
    end
    local card = self.card or build(self)
    local interest = notice == "noticeGroupInterest"
    local people = service:people(key)
    local person = people[1]
    if interest then
        person = applicant(people, entry)
        if not person then
            return false
        end
    end
    self.notice, self.key, self.row, self.person = notice, key, row, person
    local seats = row.kind == "dungeon" and Model.seat(people) or nil
    card.slots:SetShown(seats ~= nil)
    if seats then
        card.slots:set(seats)
    end
    Theme.setText(card.places, seats and L.groupAlertPlaces or L.groupAlertNoPlaces)
    local needs = not interest and service.needs:of(row, at) or nil
    local why = whyLine(service, row, person, needs)
    card:present({
        kicker = L[titles[notice]],
        title = Widgets.display(interest and person.name or service:label(row)),
        detail = detail(row, person, interest, at),
        accent = addon.Notifications.tier(notice) == "high" and colors.goldTitle or colors.mint,
        icon = row.kind == "help" and "quest" or row.kind == "pvp" and "tournaments" or "groups",
        picture = addon.NoticeCard.dungeonPicture(core, row),
        seconds = SECONDS,
        wrap = false,
    })
    card.why:SetShown(why ~= "")
    Theme.setText(card.why, Widgets.display(why))
    card:setCompact(card.compact + (why ~= "" and 14 or 0))

    self:drawAnswers(row, person, interest)
    self.extra = drawNeeds(card, needs or { quests = {}, pickup = {}, items = {}, recipes = {} })
        + 8
        + 26
        + PAD
    card.more:SetHeight(self.extra)
    self:expand(false)
    return true
end

--- Hides a card whose signal ended, or that belongs to another guild, and the
--- offer to invite who has joined the group or withdrawn in the meantime.
function Alert:tick()
    if not self:shown() then
        return
    end
    local core = self.core
    -- No signal without a guild: the answers are read only after this.
    local gone = not core.groups:get(self.key)
    if not gone and self.notice == "noticeGroupInterest" then
        gone = not core.groups:wants(self.key, self.person.guid)
            or self.answerable and core.platform:inOwnGroup(self.person.guid)
    end
    if gone then
        self:finish()
    end
end
