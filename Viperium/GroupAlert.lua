local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts

-- The proposal card: an important group notice with its picture, the reason
-- it matters to this player and the answer one click away. It shows one
-- notice at a time; UI:notify keeps the others waiting.
local Alert = {}
Alert.__index = Alert
addon.GroupAlert = Alert

local WIDTH, BAND, PAD, SECONDS = 390, 66, 12, 25
local MAX_LINES, MAX_ITEMS = 3, 7
local colors = Theme.colors
local titles = {
    noticeSignalDungeonNeeded = "groupAlertTitle",
    noticeSignalHelpNeeded = "groupAlertHelp",
    noticeGroupInterest = "groupAlertInterest",
}

function Alert.handles(key)
    return titles[key] ~= nil
end

function Alert.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Alert)
end

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("DIALOG")
    card:SetSize(WIDTH, 170)
    card:EnableMouse(true)
    Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.97 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(card, colors.gold)
    card.band = Parts.band(card, self.core)
    card.band:SetPoint("TOPLEFT")
    card.band:SetPoint("TOPRIGHT")
    card.band:SetHeight(BAND)
    local top = card.band.top
    card.heading = Theme.text(top, "meta", colors.successText)
    card.heading:SetPoint("TOPLEFT", PAD, -10)
    card.title = Theme.text(top, "page", colors.goldBright)
    card.title:SetPoint("TOPLEFT", PAD, -27)
    card.title:SetPoint("TOPRIGHT", -PAD, -27)
    card.title:SetWordWrap(false)
    card.close = Theme.iconButton(top, "close", L.noticeClose, 20, function()
        self:finish()
    end)
    card.close:SetPoint("TOPRIGHT", -6, -6)
    card.author = Theme.text(card, "meta", colors.secondary)
    card.author:SetPoint("TOPLEFT", PAD, -(BAND + 12))
    card.author:SetWordWrap(false)
    card.slots = Parts.slots(card, 22)
    card.slots:SetPoint("TOPRIGHT", -PAD, -(BAND + 8))
    card.reasons = {}
    for index = 1, MAX_LINES do
        local line = CreateFrame("Frame", nil, card)
        line:SetHeight(18)
        line.icon = Theme.icon(line, "quest", 14, colors.gold)
        line.icon:SetPoint("LEFT", 0, 0)
        line.text = Theme.text(line, "meta", colors.text)
        line.text:SetPoint("LEFT", 20, 0)
        line.text:SetPoint("RIGHT", 0, 0)
        line.text:SetWordWrap(false)
        card.reasons[index] = line
    end
    card.items = {}
    for index = 1, MAX_ITEMS do
        card.items[index] = Theme.itemSlot(card, 28)
    end
    card.itemText = Theme.text(card, "meta", colors.successText)
    card.primary = Theme.actionButton(card, "primary", "", 150, function()
        self:accept()
    end, 28)
    card.primary:SetPoint("BOTTOMLEFT", PAD, PAD)
    card.second = Theme.actionButton(card, "secondary", L.groupsWhisper, 90, function()
        Parts.whisper(self.core, self.person)
    end, 28)
    card.second:SetPoint("LEFT", card.primary, "RIGHT", 8, 0)
    card.details = Theme.actionButton(card, "secondary", L.groupHudOpen, 90, function()
        local key = self.key
        self:finish()
        self.ui.groupHud:open(key)
    end, 28)
    card.details:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    -- The time left as a thin line; the pointer over the card stops it.
    card.timer = Theme.rectangle(card, colors.gold, "ARTWORK")
    card.timer:SetPoint("BOTTOMLEFT", 1, 1)
    card.timer:SetHeight(2)
    card:SetScript("OnUpdate", function(_, elapsed)
        if not (type(card.IsMouseOver) == "function" and card:IsMouseOver()) then
            self.left = self.left - elapsed
        end
        card.timer:SetWidth(math.max(1, (WIDTH - 2) * math.max(0, self.left) / SECONDS))
        if self.left <= 0 then
            self:finish()
        end
    end)
    card:Hide()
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
    local people, person = service:people(key), nil
    if interest then
        local guid = type(entry.scope) == "string" and entry.scope:match("/([^/]+)$")
        for _, each in ipairs(people) do
            person = each.guid == guid and each or person
        end
        if not person then
            return false
        end
    else
        person = people[1]
    end
    self.notice, self.key, self.row, self.person, self.left = notice, key, row, person, SECONDS
    card.band:show(key, Parts.subject(core, row))
    Theme.setText(card.heading, L[titles[notice]])
    Theme.setText(card.title, Widgets.display(interest and person.name or service:label(row)))
    local seats = row.kind == "dungeon" and Model.seat(people) or nil
    card.slots:SetShown(seats ~= nil)
    if seats then
        card.slots:set(seats)
    end
    card.author:SetPoint("RIGHT", seats and card.slots or card, seats and "LEFT" or "RIGHT", -10, 0)
    local author = Parts.author(person.member, false)
    if interest then
        local role, class = Parts.roleNames(person.roles), person.member.className
        author = Widgets.display(service:label(row))
        if role ~= "" then
            author = role .. " · " .. author
        end
        if class then
            author = L.membersClassLevel:format(Widgets.display(class), person.member.level or 0)
                .. " · "
                .. author
        end
    elseif row.start > at then
        author = author .. " · " .. service:timing(row, at)
    end
    Theme.setText(card.author, author)

    local y = BAND + 40
    local needs = not interest and service.needs:of(row, at)
        or { quests = {}, pickup = {}, items = {}, recipes = {} }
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
    local canAccept = interest and Parts.canInvite(core)
        or not interest and Model.joinable(row) and joinable(core, key)
    card.primary:SetShown(canAccept)
    Theme.setText(card.primary, interest and L.groupsInvite or L.signalInterested)
    card.primary:SetWidth(math.ceil(Theme.textWidth(card.primary.label, 7)) + 30)
    card.second:ClearAllPoints()
    if canAccept then
        card.second:SetPoint("LEFT", card.primary, "RIGHT", 8, 0)
    else
        card.second:SetPoint("BOTTOMLEFT", PAD, PAD)
    end
    card.second:SetShown(Parts.canWhisper(core))
    card:SetHeight(y + 8 + 28 + PAD)
    local prefs = core.settings and addon.Notifications.preferences(core.settings) or {}
    local anchor = prefs.bottom and "BOTTOM" or "TOP"
    card:ClearAllPoints()
    card:SetPoint(anchor, UIParent, anchor, 0, prefs.bottom and 170 or -132)
    card:Show()
    return true
end

--- Hides a card whose signal ended, or that belongs to another guild.
function Alert:tick()
    if self:shown() and not self.core.groups:get(self.key) then
        self:finish()
    end
end
