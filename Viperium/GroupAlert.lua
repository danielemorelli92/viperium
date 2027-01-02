local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Parts = addon.SignalModel, addon.GroupParts

-- The proposal card: a search of the guild with its picture, the reason it
-- matters to this player and the answer one click away. It is a NoticeCard; a
-- click opens it on the places, the quests and the loot. A search stays until the
-- player answers, one at a time, and waits while they are busy (GroupOffers.lua).
-- Who wants to join the player's own group has the same card for a moment;
-- UI:notify keeps the others of those waiting.
local Alert = {}
Alert.__index = Alert
addon.GroupAlert = Alert

local PAD, SECONDS, OPEN_SECONDS = 12, 25, 60
-- The answers under a search, and the room its texts have without an X.
local FOOT, TEXT_MORE = 42, 22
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

--- Whether a notice is a search to answer, which stays until then.
function Alert.offers(key)
    return titles[key] ~= nil and key ~= "noticeGroupInterest"
end

function Alert.new(ui)
    return setmetatable({ ui = ui, core = ui.core, answered = 0 }, Alert)
end

-- The three answers under a search, and how many more there are where the other
-- cards have their X: this one goes away with an answer.
local function buildFoot(self, card)
    local foot = CreateFrame("Frame", nil, card)
    foot:SetPoint("BOTTOMLEFT")
    foot:SetPoint("BOTTOMRIGHT")
    foot:SetHeight(FOOT)
    card.foot = foot
    local function button(kind, caption, onClick)
        local control = Theme.actionButton(foot, kind, caption, 84, onClick, 26)
        Theme.buttonFont(control, "meta")
        Theme.styleButton(control, kind, true)
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 24)
        return control
    end
    card.join = button("primary", L.signalInterested, function()
        self:accept()
    end)
    card.join:SetPoint("BOTTOMLEFT", PAD, 10)
    card.later = button("secondary", L.groupAlertLater, function()
        self:refuse()
    end)
    card.later:SetPoint("LEFT", card.join, "RIGHT", 8, 0)
    card.mute = button("secondary", L.groupAlertMute, function()
        self:mute()
    end)
    card.mute:SetPoint("BOTTOMRIGHT", -PAD, 10)
    Theme.hint(card.mute, L.groupAlertMute, { L.groupAlertMuteHint })
    card.position = Theme.text(card, "meta", colors.secondary)
    card.position:SetPoint("TOPRIGHT", -PAD, -10)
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
    buildFoot(self, card)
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

--- Whether the card shows a search to answer.
function Alert:offering()
    return self:shown() and Alert.offers(self.notice)
end

--- Opens the card on its details, or back to the small one.
function Alert:expand(expanded)
    local card, offer = self.card, self:offering()
    self.expanded = expanded
    card.more:SetShown(expanded)
    local beside = self.answerable and not expanded and not offer
    card.answer:SetShown(beside)
    -- The title and the line under it stop at the answer.
    local width = addon.NoticeCard.textWidth + (offer and TEXT_MORE or 0)
    width = width - (beside and card.answer:GetWidth() - 20 or 0)
    card.title:SetWidth(width)
    card.detail:SetWidth(width)
    card:SetHeight(card.compact + (expanded and self.extra or 0) + (offer and FOOT or 0))
    if offer then
        local at = self.core.platform:serverTime()
        if expanded and at then
            self.core.groups:seeOffers(at, self.key)
        end
    else
        -- Reading takes longer than answering.
        card.total = expanded and OPEN_SECONDS or SECONDS
        card.left = card.total
    end
    addon.NoticeCard.arrange()
end

-- After an answer the next search comes at once.
function Alert:next()
    self.answered = self.answered + 1
    self:finish()
    self:tick()
    self.ui:refresh()
end

function Alert:accept()
    local core = self.core
    if self:offering() then
        local status = core.groups:join(self.key)
        Widgets.printLine(L[status])
        if status == "signalInterestAdded" then
            self:next()
        end
        return
    end
    Widgets.printLine(L[Parts.invite(core, self.person)])
    self:finish()
    self.ui:refresh()
end

--- "Non ora": this search does not ask again.
function Alert:refuse()
    self.core.groups:answerOffer(self.key, "later")
    self:next()
end

--- No card until tomorrow; the searches stay on the button beside the minimap.
function Alert:mute()
    local at = self.core.platform:serverTime()
    if at then
        self.core.groups:mute(at)
        Widgets.printLine(L.groupAlertMuted)
    end
    self:finish()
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

-- The same line of a search to answer: who looks for company and whom for.
local function offerDetail(row, person, free, at)
    local member, texts = person.member, L.groupQuick
    local name = Parts.classed(member and member.target, member and member.classID)
    local lacking = free and Parts.lacking(free)
    local line = lacking and L.groupsLooking:format(name, lacking)
        or (row.kind == "help" and texts.helping or texts.company):format(name)
    if row.start > at then
        local moment = addon.CalendarWords.shortMoment(row.start, at)
        return addon.CalendarWords.sentence(moment) .. " · " .. line
    end
    return line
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
    card.foot:SetShown(not interest)
    card.close:SetShown(interest)
    card.more:SetPoint("BOTTOMLEFT", 0, interest and 0 or FOOT)
    card.more:SetPoint("BOTTOMRIGHT", 0, interest and 0 or FOOT)
    -- Right over the answers of a search, at the foot of the other card.
    local low = interest and PAD or 2
    card.details:SetPoint("BOTTOMRIGHT", -PAD, low)
    local answer = interest and L.groupsInvite or L.signalInterested
    Theme.setText(card.answer, answer)
    card.answer:SetWidth(math.ceil(Theme.textWidth(card.answer.label, 6)) + 20)
    card.primary:SetShown(self.answerable and interest)
    Theme.setText(card.primary, answer)
    card.primary:SetWidth(math.ceil(Theme.textWidth(card.primary.label, 7)) + 24)
    card.second:ClearAllPoints()
    if self.answerable and interest then
        card.second:SetPoint("LEFT", card.primary, "RIGHT", 8, 0)
    else
        card.second:SetPoint("BOTTOMLEFT", PAD, low)
    end
    card.second:SetShown(Parts.canWhisper(core))
end

-- What changes on a search while it waits: who is in and how many there are.
local function signature(free, position)
    return (free and table.concat({ free.T, free.H, free.D }, "/") or "") .. " " .. position
end

local function freePlaces(row, people)
    if row.kind ~= "dungeon" then
        return nil
    end
    local _, _, free = Model.seat(people)
    return free
end

--- Shows the card for a notice about a live signal. Returns false when the
--- signal is gone, so the plain notice can be used. A search to answer comes
--- with what is kept of it (`record`) and its place among the others, "1 di 2".
function Alert:show(notice, entry, record, position)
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
    local opened = self:shown() and self.key == key and self.notice == notice and self.expanded or false
    self.notice, self.key, self.row, self.person = notice, key, row, person
    local seats, _, free
    if row.kind == "dungeon" then
        seats, _, free = Model.seat(people)
    end
    self.signature = signature(free, position or "")
    card.slots:SetShown(seats ~= nil)
    if seats then
        card.slots:set(seats)
    end
    Theme.setText(card.places, seats and L.groupAlertPlaces or L.groupAlertNoPlaces)
    local needs = not interest and service.needs:of(row, at) or nil
    local why = whyLine(service, row, person, needs)
    card:present({
        kicker = record and record.busy and L.groupAlertBusy or L[titles[notice]],
        title = Widgets.display(interest and person.name or service:label(row)),
        detail = interest and detail(row, person, interest, at) or offerDetail(row, person, free, at),
        accent = addon.Notifications.tier(notice) == "high" and colors.goldTitle or colors.mint,
        icon = row.kind == "help" and "quest" or row.kind == "pvp" and "tournaments" or "groups",
        picture = addon.NoticeCard.dungeonPicture(core, row),
        seconds = interest and SECONDS or nil,
        wrap = false,
    })
    Theme.setText(card.position, position or "")
    card.why:SetShown(why ~= "")
    Theme.setText(card.why, Widgets.display(why))
    card:setCompact(card.compact + (why ~= "" and 14 or 0))

    self:drawAnswers(row, person, interest)
    self.extra = drawNeeds(card, needs or { quests = {}, pickup = {}, items = {}, recipes = {} })
        + 8
        + 26
        + (interest and PAD or 2)
    card.more:SetHeight(self.extra)
    self:expand(opened)
    -- In the width that this card gives to its texts.
    Theme.fitText(card.detail, card.detail:GetText(), "meta")
    return true
end

-- "1 di 2" among the searches that wait, those answered a moment ago included.
local function positionOf(self, calls)
    local total = self.answered + #calls
    return total > 1 and L.groupAlertOf:format(self.answered + 1, total) or ""
end

local function present(self, offer, position)
    return self:show(offer.record.notice, { entity = offer.key }, offer.record, position)
end

-- One sound for the searches that arrive together, also while another one waits on
-- the screen or the quick panel is open: who does not look would miss it.
local function call(self, calls)
    local fresh
    for _, offer in ipairs(calls) do
        fresh = fresh or not offer.record.heard and offer.record
        offer.record.heard = true
    end
    if fresh then
        addon.GamepadKeys.shake(self.core)
        Parts.call(self.core, fresh.notice)
    end
end

-- The search on the card, or the next one. None while the player is busy: in a
-- fight one already there stays where it is, a dungeon or a group takes it away.
local function follow(self, calls)
    local core = self.core
    local service, now = core.groups, core.platform:time()
    local calm = now and service:calm(now)
    local _, away = service:occupied()
    local quick = self.ui.groupQuick and self.ui.groupQuick:shown()
    local covered = away or quick
    if #calls == 0 then
        self.answered = 0
    end
    local offer = calls[1]
    if self:shown() then
        offer = nil
        for _, other in ipairs(calls) do
            offer = other.key == self.key and other or offer
        end
        if covered or not offer then
            self:finish()
        else
            local position = positionOf(self, calls)
            local free = freePlaces(offer.row, core.groups:people(offer.key))
            if self.signature ~= signature(free, position) then
                present(self, offer, position)
            end
        end
    elseif offer and calm and not covered and self.ui:noticeRoom() then
        present(self, offer, positionOf(self, calls))
    end
    if calm and (quick or self:shown()) then
        call(self, calls)
    end
end

--- Every half second: the searches that wait for an answer. Hides a card whose
--- signal ended, or that belongs to another guild, and the offer to invite who
--- has joined the group or withdrawn in the meantime.
function Alert:tick()
    local core = self.core
    if not self:shown() or self:offering() then
        local at = core.platform:serverTime()
        follow(self, at and core.groups:ready() and core.groups:calls(at) or {})
        return
    end
    -- No signal without a guild: the answers are read only after this.
    if
        not core.groups:get(self.key)
        or not core.groups:wants(self.key, self.person.guid)
        or self.answerable and core.platform:inOwnGroup(self.person.guid)
    then
        self:finish()
    end
end
