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
    card:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, self.expanded and L.groupAlertLess or L.groupAlertMore, { L.noticeMove })
    end)
    -- The answer beside the texts, also on the small card.
    card.answer = Theme.iconButton(card, "check", "", 24, function()
        self:accept()
    end)
    Theme.styleButton(card.answer, "primary", true)
    card.answer.icon:SetVertexColor(unpack(Theme.buttonStyles.primary.text))
    card.answer:SetPoint("TOPRIGHT", -6, -34)
    card.why = Theme.text(card, "meta", colors.successText)
    card.why:SetPoint("TOPLEFT", card.detail, "BOTTOMLEFT", 0, -4)
    card.why:SetWidth(addon.NoticeCard.textWidth)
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
        control.label:SetTextColor(unpack(Theme.buttonStyles[kind].text))
        return control
    end
    card.primary = button("primary", "", function()
        self:accept()
    end)
    card.primary:SetPoint("BOTTOMLEFT", PAD, PAD)
    card.second = button("secondary", L.groupsWhisper, function()
        Parts.whisper(self.core, self.person)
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
    card.answer:SetShown(self.answerable and not expanded)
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

-- The line under the title: class, role and search of who wants to join, or
-- the author with the departure.
local function detail(service, row, person, interest, at)
    if interest then
        local role, class = Parts.roleNames(person.roles), person.member.className
        local text = Widgets.display(service:label(row))
        if role ~= "" then
            text = role .. " · " .. text
        end
        if class then
            text = L.membersClassLevel:format(Widgets.display(class), person.member.level or 0)
                .. " · "
                .. text
        end
        return text
    end
    local author = Parts.author(person.member, false)
    return row.start > at and author .. " · " .. service:timing(row, at) or author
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
            Theme.setText(line.text, Widgets.display(reason.text) .. (reason.note or ""))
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
        Theme.setText(card.reasons[1].text, L.groupNeedsShared)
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
    card.answer.tooltip = answer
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
    local needs = not interest and service.needs:of(row, at)
        or { quests = {}, pickup = {}, items = {}, recipes = {} }
    local why = table.concat(not needs.shared and addon.GroupNeeds.phrases(needs, true) or {}, ", ")
    if needs.shared then
        why = L.groupNeedsShared
    end
    card:present({
        kicker = L[titles[notice]],
        title = Widgets.display(interest and person.name or service:label(row)),
        detail = detail(service, row, person, interest, at),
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
    self.extra = drawNeeds(card, needs) + 8 + 26 + PAD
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
