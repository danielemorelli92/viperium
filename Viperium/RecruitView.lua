local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Looks, Numbers = addon.RecruitLooks, addon.RecruitNumbers
-- Gilda › Reclutamento: the campaign for who takes part. Everybody sees who
-- else is there, where and when they last wrote, and which zones are free; the
-- recruiters also who answered and the numbers; who leads the guild the texts
-- and who changed them.
-- The first time it asks for the look of the button.
local View = {}
View.__index = View
addon.RecruitView = View

local BAND = 54
local counted = Widgets.counted

local line = Theme.textLine

local function hudOf(self)
    return self.hud()
end

--- `hud()` returns the button over the game, for its look and its steps.
function View.new(core, frame, heading, hud)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, hud = hud, tabs = {} }, View)
    self:buildBand()
    local body = CreateFrame("Frame", nil, pane)
    body:SetPoint("TOPLEFT", 0, -(BAND + 40 + 10))
    body:SetPoint("BOTTOMRIGHT")
    self.body = body
    self.notice = addon.PageParts.notice(body, "announcements", 10)
    pane:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

function View:buildBand()
    local pane, texts = self.pane, L.recruit
    local band = CreateFrame("Frame", nil, pane)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(BAND)
    Theme.roundGround(band, colors.surface)
    band.state = line(band, "body", colors.successText)
    band.state:SetPoint("TOPLEFT", 14, -9)
    band.about = line(band, "meta", colors.secondary)
    band.about:SetPoint("TOPLEFT", 14, -30)
    band.second = Theme.actionButton(band, "secondary", texts.goAlone, 150, function()
        self:step(band.second.step)
    end, 30)
    band.first = Theme.actionButton(band, "primary", texts.start, 170, function()
        self:step(band.first.step)
    end, 30)
    band.first:SetPoint("RIGHT", -12, 0)
    band.second:SetPoint("RIGHT", band.first, "LEFT", -8, 0)
    self.band = band
    self.switch = Theme.segmentedBar(pane, 32, function(key)
        self.screen = key
        self:refresh()
    end)
    self.switch:SetPoint("TOPLEFT", 0, -(BAND + 10))
    self.status = line(pane, "meta", colors.goldTitle)
    self.status:SetPoint("LEFT", self.switch, "RIGHT", 14, 0)
    self.status:SetPoint("RIGHT", 0, 0)
end

function View:step(key)
    local hud, service = hudOf(self), self.core.recruiting
    if key == "join" or key == "start" then
        hud:join()
    elseif key == "alone" then
        hud:join(true)
    elseif key == "leave" then
        hud:leave()
    elseif key == "stop" then
        hud:say(service:leave())
    end
    self:refresh()
end

function View:say(status)
    if status and L[status] and status ~= "recruitJoined" and status ~= "recruitLeft" then
        self.message, self.messageUntil = L[status], (self.core.platform:time() or 0) + 6
    end
    self:refresh()
end

-- The two steps beside the state: what the player can do now.
local function setStep(button, step, caption, kind)
    button.step = step
    button:SetShown(step ~= nil)
    if step and button:GetText() ~= caption then
        button:SetText(caption)
        Theme.setText(button.label, caption)
        Theme.styleButton(button, kind)
        button:SetWidth(math.max(110, math.ceil(Theme.textWidth(button.label, 7)) + 28))
    end
end

--- What the campaign is now for the player: its state, what it means and the two steps
--- there are, { step, caption, kind }.
function View:campaignState()
    local service, texts = self.core.recruiting, L.recruit
    local recruits = service:recruits()
    local state, about
    local first, second
    if service.joined or service.campaign and not service.solo then
        local recruiters, helpers = 0, 0
        for _, entry in ipairs(service:people()) do
            if entry.person.recruiter then
                recruiters = recruiters + 1
            else
                helpers = helpers + 1
            end
        end
        about = texts.counts:format(counted(texts.recruiters, recruiters), counted(texts.helpers, helpers))
        state = service.joined and texts.active or texts.invited
        first = service.joined and { "leave", texts.leaveCampaign, "red" }
            or { "join", texts.join, "primary" }
        second = not service.joined and recruits and { "alone", texts.goAlone, "secondary" } or nil
    elseif service.solo then
        state, about = texts.aloneActive, texts.aloneAbout
        first = { "stop", texts.stopAlone, "red" }
        second = service.campaign and { "join", texts.join, "secondary" }
            or { "start", texts.start, "secondary" }
    else
        state, about = texts.stopped, recruits and texts.stoppedAbout or texts.stoppedOthers
        if recruits then
            first, second = { "start", texts.start, "primary" }, { "alone", texts.goAlone, "secondary" }
        end
    end
    return state, about, first, second
end

function View:drawBand()
    local service, band = self.core.recruiting, self.band
    local state, about, first, second = self:campaignState()
    Theme.setText(band.state, state)
    band.state:SetTextColor(unpack(service:active() and colors.successText or colors.text))
    Theme.setText(band.about, about)
    setStep(band.first, unpack(first or {}, 1, 3))
    setStep(band.second, unpack(second or {}, 1, 3))
    local taken = 26
    for _, button in ipairs({ band.first, band.second }) do
        taken = taken + (button:IsShown() and button:GetWidth() + 8 or 0)
    end
    local room = math.max(80, (self.pane:GetWidth() or 700) - taken)
    band.state:SetWidth(room)
    band.about:SetWidth(room)
end

-- Who takes part and the zones ---------------------------------------------

--- How long ago: "3 min fa", "2 h fa", "ieri".
function View.ago(at, now)
    local texts, minutes = L.recruit, math.max(0, math.floor((now - at) / 60))
    if minutes < 1 then
        return texts.now
    elseif minutes < 60 then
        return texts.minutesAgo:format(minutes)
    elseif minutes < 24 * 60 then
        return texts.hoursAgo:format(math.floor(minutes / 60))
    elseif minutes < 48 * 60 then
        return texts.yesterday
    end
    return texts.daysAgo:format(math.floor(minutes / 1440))
end

function View:peoplePanel()
    local columns, texts = L.recruit.columns, L.recruit
    local list = addon.ListTable.new(self.body, {
        columns = {
            { key = "name", caption = columns.name, share = 4, meta = true },
            { key = "place", caption = columns.place, share = 4 },
            { key = "last", caption = columns.last, share = 4 },
        },
        rowHeight = 46,
        lead = 44,
        build = function(row)
            row.avatar = Theme.roundAvatar(row, 32)
            row.avatar:SetPoint("LEFT", 2, 0)
            row.sign = Theme.icon(row, "activities", 18, colors.gold)
            row.sign:SetPoint("LEFT", 9, 0)
        end,
        draw = function(row, entry)
            row.avatar:SetShown(entry.guid ~= nil)
            row.sign:SetShown(entry.map ~= nil)
            if entry.guid then
                local person, member = entry.person, entry.member
                local name = Widgets.memberName(member)
                local color = Theme.classColor(member.classID)
                Theme.setRoundAvatar(row.avatar, name, color)
                local role = person.recruiter and texts.isRecruiter or texts.isHelper
                local aside = person.away and texts.away or person.idle and texts.idle
                row:put(
                    "name",
                    entry.guid == self.core.character and texts.you:format(name) or name,
                    color,
                    aside and texts.counts:format(role, aside) or role
                )
                row:put(
                    "place",
                    person.map ~= 0 and Widgets.display(self.core.recruiting:zoneName(person.map))
                        or texts.nowhere,
                    person.map ~= 0 and colors.text or colors.muted
                )
                local send = person.sends[1]
                row:put(
                    "last",
                    send and View.ago(send.at, entry.at) or texts.never,
                    send and colors.text or colors.muted
                )
            elseif entry.map then
                row:put("name", entry.name, colors.text, "")
                row:put(
                    "place",
                    texts.zonePeople[math.min(3, entry.count + 1)]:format(entry.count),
                    entry.count > 0 and colors.text or colors.muted
                )
                row:put(
                    "last",
                    entry.left and texts.zoneWait:format(Looks.clock(entry.left)) or texts.zoneReady,
                    entry.left and colors.secondary or colors.successText
                )
            end
        end,
    })
    list.frame:SetAllPoints()
    return {
        frame = list.frame,
        draw = function()
            list:set(self:peopleRows())
        end,
    }
end

-- The members, with those of the player's zone on top, then the zones: where
-- somebody is, those that wait, and the cities where nobody is.
function View:peopleRows()
    local service, core = self.core.recruiting, self.core
    local at = core.platform:serverTime() or 0
    local rows, elsewhere, counts = {}, {}, {}
    local here = service.place and service.place.map
    for _, entry in ipairs(service:people()) do
        entry.at = at
        local map = entry.person.map
        if map ~= 0 then
            counts[map] = (counts[map] or 0) + 1
        end
        local list = map == here and rows or elsewhere
        list[#list + 1] = entry
    end
    for _, entry in ipairs(elsewhere) do
        rows[#rows + 1] = entry
    end
    for _, map in ipairs(addon.Recruiting.home(core.platform)) do
        counts[map] = counts[map] or 0
    end
    for map, zone in pairs(service:table("zones") or {}) do
        if zone.at + zone.wait > at then
            counts[map] = counts[map] or 0
        end
    end
    local zones = {}
    for map, count in pairs(counts) do
        local free = service:free(map)
        zones[#zones + 1] = {
            map = map,
            name = Widgets.display(service:zoneName(map)),
            count = count,
            left = free > at and free - at or nil,
        }
    end
    table.sort(zones, function(left, right)
        if (left.count > 0) ~= (right.count > 0) then
            return left.count > 0
        end
        return left.name < right.name
    end)
    rows[#rows + 1] = { heading = L.recruit.zones }
    for _, zone in ipairs(zones) do
        rows[#rows + 1] = zone
    end
    return rows
end

-- Who answered -------------------------------------------------------------

-- What a recruiter can do with a contact, the main step last.
local function stepsOf(service, contact, place)
    local mine = contact.by == service.core.character
    if service:greets(contact) then
        return { "welcome" }
    elseif service:unwritten(contact) then
        return { "discard", "write", "invite" }
    elseif contact.state == "open" then
        return { "take" }
    elseif place == "again" then
        -- Of every recruiter, whoever talked with them.
        return { "refuse", "write", "invite" }
    elseif mine and place == "running" then
        local other = ({ taken = "release", written = "think" })[contact.state]
        return other and { "refuse", other, "write", "invite" } or { "refuse", "write", "invite" }
    end
    return {}
end

local stepNames = { discard = "discardShort", refuse = "refuseShort" }

-- What was said with a contact, under its row: when, who and the words.
function View:buildTalk()
    local talk = CreateFrame("Frame", nil, self.body)
    talk.fill = Theme.roundGround(talk, colors.surface)
    talk.rows = {}
    self.talk = talk
    return talk
end

local WHEN, WHO, INDENT = 112, 120, 44

-- One message is already in the row.
local function readable(contact)
    return contact.lines ~= nil and #contact.lines > 1
end

function View:drawTalk(contact, width)
    local talk, y, today = self.talk, 6, nil
    local now = self.core.platform:serverTime() or 0
    for index, entry in ipairs(contact.lines) do
        local row = talk.rows[index]
        if not row then
            row = {
                when = line(talk, "meta", colors.muted),
                who = line(talk, "meta", colors.goldTitle),
                text = Theme.text(talk, "meta", colors.text),
            }
            row.when:SetWidth(WHEN)
            row.who:SetWidth(WHO)
            row.text:SetWordWrap(true)
            talk.rows[index] = row
        end
        -- The day is written once.
        local day = addon.Recruiting.slot(entry.at)
        Theme.setText(
            row.when,
            day == today and addon.CalendarDate.formatRome(entry.at):sub(-5)
                or addon.CalendarWords.shortMoment(entry.at, now)
        )
        today = day
        local own = entry.by == self.core.character and L.recruit.talkYou
        Theme.setText(
            row.who,
            own or entry.by and self.core.recruiting:memberName(entry.by) or Widgets.display(contact.name)
        )
        local color = entry.by and colors.goldTitle or Theme.classColor(contact.classID)
        row.who:SetTextColor(unpack(color))
        row.text:SetWidth(math.max(60, width - INDENT - WHEN - WHO - 28))
        Theme.setText(row.text, Widgets.display(entry.text))
        for key, x in pairs({ when = INDENT, who = INDENT + WHEN + 8, text = INDENT + WHEN + WHO + 16 }) do
            row[key]:ClearAllPoints()
            row[key]:SetPoint("TOPLEFT", x, -y)
            row[key]:Show()
        end
        y = y + math.max(16, math.ceil(row.text:GetStringHeight() or 16)) + 6
    end
    for index = #contact.lines + 1, #talk.rows do
        for _, region in pairs(talk.rows[index]) do
            region:Hide()
        end
    end
    return y + 6
end

local function buildContact(self, row)
    local service = self.core.recruiting
    row.avatar = Theme.roundAvatar(row, 32)
    row.avatar:SetPoint("LEFT", 2, 0)
    row.result = line(row, "body", colors.secondary, true)
    row.result:SetPoint("RIGHT", -4, 0)
    row.result:SetWidth(336)
    row.steps = {}
    for index = 1, 4 do
        local button
        button = Theme.actionButton(row, "secondary", "", 70, function()
            local step, contact = button.step, row.entry.contact
            if step == "invite" then
                hudOf(self):invite(contact)
            else
                self:say(service[step](service, contact))
            end
            hudOf(self):tick()
        end, 28)
        row.steps[index] = button
    end
end

-- The buttons of what one can do with a contact, from the right.
local function drawSteps(row, steps)
    local x = -2
    for index, button in ipairs(row.steps) do
        local step = steps[#steps - index + 1]
        button.step = step
        button:SetShown(step ~= nil)
        if step then
            local caption = L.recruit[stepNames[step] or step]
            local kind = index == 1 and "primary" or "secondary"
            if button:GetText() ~= caption or button.kind ~= kind then
                button:SetText(caption)
                Theme.setText(button.label, caption)
                Theme.styleButton(button, kind)
            end
            button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + 22)
            button:ClearAllPoints()
            button:SetPoint("RIGHT", x, 0)
            x = x - button:GetWidth() - 6
        end
    end
end

local function drawContact(self, row, entry)
    local texts, service, contact = L.recruit, self.core.recruiting, entry.contact
    local place = contact and service:groupOf(contact, entry.at)
    local steps = contact and stepsOf(service, contact, place) or {}
    row.avatar:SetShown(contact ~= nil)
    row.result:SetShown(contact ~= nil and #steps == 0)
    drawSteps(row, steps)
    if not contact then
        return
    end
    local closed = place == "closed"
    local color = Theme.classColor(service:classOf(contact))
    local name = Widgets.display(contact.name)
    Theme.setRoundAvatar(row.avatar, name, color)
    row:put("name", name, color)
    local from = contact.from == self.core.character and texts.wroteToYou or service:memberName(contact.from)
    local zone = Widgets.display(service:zoneName(contact.map))
    local meta = texts.wroteTo:format(from, zone, View.ago(contact.at, entry.at))
    local state = contact.by == self.core.character and texts.states[contact.state]
    if state and (#steps > 0 or not closed) then
        -- The row has four buttons: what is known already gives them the room.
        meta = texts.counts:format(state, place == "running" and View.ago(contact.changed, entry.at) or meta)
    end
    if place == "again" then
        local who = contact.by == self.core.character and texts.wroteToYou or service:memberName(contact.by)
        meta = texts.againAbout:format(
            contact.state == "invited" and texts.unanswered or texts.states[contact.state],
            who,
            View.ago(contact.changed, entry.at)
        )
    end
    if readable(contact) then
        local words = self.reading == contact and texts.talkClose or texts.talkOpen:format(#contact.lines)
        meta = texts.counts:format("|cffe6c98a" .. words .. "|r", meta)
    end
    row:put("line", service:quote(contact), colors.text, meta)
    Theme.setText(
        row.result,
        closed and (contact.state == "written" and texts.silent or texts.states[contact.state])
            or contact.by and texts.handedTo:format(service:memberName(contact.by))
            or ""
    )
    row.result:SetTextColor(unpack(contact.state == "entered" and colors.successText or colors.secondary))
end

-- The contacts under the heading of what waits, goes on, is to hear again or is closed.
local function contactRows(service, at)
    local rows, groups = {}, service:lists()
    for _, key in ipairs({ "waiting", "running", "again", "closed" }) do
        if #groups[key] > 0 then
            rows[#rows + 1] = { heading = L.recruit.groups[key]:format(#groups[key]) }
            for _, contact in ipairs(groups[key]) do
                rows[#rows + 1] = { contact = contact, at = at }
            end
        end
    end
    return rows
end

function View:contactsPanel()
    local list = addon.ListTable.new(self.body, {
        headless = true,
        columns = {
            { key = "name", share = 3 },
            { key = "line", share = 7, meta = true },
        },
        rowHeight = 50,
        lead = 44,
        trail = 366,
        detail = self:buildTalk(),
        openDetail = function(entry, width)
            return self:drawTalk(entry.contact, width)
        end,
        onClick = function(entry)
            local contact = entry.contact
            self.reading = readable(contact) and self.reading ~= contact and contact or nil
            self:refresh()
            self.contactList:reveal()
        end,
        build = function(row)
            buildContact(self, row)
        end,
        draw = function(row, entry)
            drawContact(self, row, entry)
        end,
    })
    self.contactList = list
    list.frame:SetAllPoints()
    return {
        frame = list.frame,
        draw = function()
            local rows = contactRows(self.core.recruiting, self.core.platform:serverTime() or 0)
            list:set(rows, function(entry)
                return self.reading ~= nil and entry.contact == self.reading and readable(self.reading)
            end)
            if #rows == 0 then
                return L.recruit.noContacts, L.recruit.noContactsAbout
            end
        end,
    }
end

-- The other tabs -----------------------------------------------------------

function View:numbersPanel()
    local holder = CreateFrame("Frame", nil, self.body)
    holder:SetAllPoints()
    local numbers = Numbers.new(self.core, holder)
    return {
        frame = holder,
        draw = function()
            numbers:show(self.core.recruiting:session(), true)
        end,
    }
end

function View:textsPanel()
    local holder = CreateFrame("Frame", nil, self.body)
    holder:SetAllPoints()
    local editor = addon.RecruitTextsView.new(self.core, holder, function(status)
        self:say(status)
    end)
    self.editor = editor
    return {
        frame = holder,
        draw = function()
            editor:refresh()
        end,
    }
end

-- What a change says in one line: the waits whole, a text as long as there is room.
local function changed(entry, text)
    if entry.key == "w" then
        local waits = addon.RecruitWire.waits(text)
        return L.recruit.registerWaits:format(waits.city, waits.other)
    end
    return Widgets.display(text)
end

-- One line for each change; the pointer on it shows the whole text of that
-- change and the one it took the place of.
function View:changesPanel()
    local texts, core = L.recruit, self.core
    local columns = texts.registerColumns
    local list = addon.ListTable.new(self.body, {
        columns = {
            { key = "who", caption = columns.who, share = 3 },
            { key = "what", caption = columns.what, share = 4 },
            { key = "now", caption = columns.now, share = 7, style = "meta", color = colors.secondary },
            { key = "when", caption = columns.when, width = 110, right = true, color = colors.muted },
        },
        rowHeight = 32,
        build = function(row)
            row:SetScript("OnEnter", function()
                local entry = row.entry
                if not entry then
                    return
                end
                Theme.showTooltip(row, texts.registerNames[entry.key], {
                    entry.after == "" and texts.registerRemoved
                        or texts.registerNow:format(changed(entry, entry.after)),
                    entry.before == "" and texts.registerAdded
                        or texts.registerBefore:format(changed(entry, entry.before)),
                })
            end)
            row:SetScript("OnLeave", Theme.hideTooltip)
        end,
        draw = function(row, entry)
            local member = core.roster and core.roster.members[entry.actor]
            row:put("who", member and Widgets.memberName(member) or texts.gone)
            row:put("what", texts.registerNames[entry.key])
            row:put("now", entry.after == "" and texts.registerRemoved or changed(entry, entry.after))
            row:put("when", addon.CalendarWords.shortMoment(entry.at, core.platform:serverTime()))
        end,
    })
    list.frame:SetAllPoints()
    return {
        frame = list.frame,
        table = list,
        draw = function()
            local rows = core.recruiting:register()
            list:set(rows)
            if #rows == 0 then
                return texts.registerNone, texts.registerNoneAbout
            end
        end,
    }
end

local makers = {
    people = View.peoplePanel,
    contacts = View.contactsPanel,
    numbers = View.numbersPanel,
    texts = View.textsPanel,
    changes = View.changesPanel,
}

-- The screens of this player now, in their order.
local function screens(self)
    local service, list = self.core.recruiting, {}
    local me = service:own()
    if service.joined then
        list[1] = "people"
    end
    if me and me.recruiter or not me and service:recruits() then
        list[#list + 1] = "contacts"
        if me then
            list[#list + 1] = "numbers"
        end
    end
    if self.core.policy:displayDirects() then
        list[#list + 1] = "texts"
        list[#list + 1] = "changes"
    end
    return list
end

-- What RecruitView has for the page of the joystick (PadRecruit.lua).
View.ui = {
    stepsOf = stepsOf,
    stepNames = stepNames,
    contactRows = contactRows,
    readable = readable,
    changed = changed,
    screens = screens,
}

-- The first choice of the look ---------------------------------------------

local sample = { kind = "mine", left = 7, total = 10 }

function View:buildChoice()
    local texts = L.recruit
    local frame = CreateFrame("Frame", nil, self.pane)
    frame:SetAllPoints()
    frame.title = line(frame, "page", colors.goldTitle)
    frame.title:SetPoint("TOPLEFT", 0, -6)
    frame.title:SetText(texts.chooseTitle)
    frame.about = line(frame, "body", colors.secondary)
    frame.about:SetPoint("TOPLEFT", 0, -36)
    frame.about:SetText(texts.chooseAbout)
    local nothing = {
        send = function() end,
        leave = function() end,
        tune = function() end,
    }
    frame.cards = {}
    for index, style in ipairs(addon.Recruiting.styles) do
        local card = CreateFrame("Button", nil, frame)
        card.fill, card.edges = Theme.roundBox(card, colors.surface, colors.dividerStrong)
        card.name = line(card, "bar", colors.goldTitle)
        card.name:SetPoint("TOPLEFT", 14, -12)
        card.name:SetText(texts.styles[style])
        card.note = Theme.text(card, "meta", colors.secondary)
        card.note:SetWordWrap(true)
        card.note:SetText(texts.stylesAbout[style])
        card.look = Looks[style](card, nothing)
        -- A picture of it: the clicks are of the card.
        for _, part in ipairs({ card.look, card.look.handle, card.look.send, card.look.leave, card.look.tune }) do
            part:EnableMouse(false)
        end
        card:SetScript("OnClick", function()
            self.look = style
            self:drawChoice()
        end)
        if card.look.quote then
            card.look.quote:SetMaxLines(3)
        end
        frame.cards[index] = card
    end
    frame.confirm = Theme.actionButton(frame, "primary", texts.join, 130, function()
        local hud = hudOf(self)
        local alone = hud.choosing == "alone"
        hud:setStyle(self.look)
        hud:join(alone)
        self:refresh()
    end, 32)
    frame.cancel = Theme.actionButton(frame, "secondary", texts.cancel, 110, function()
        hudOf(self).choosing = nil
        self:refresh()
    end, 32)
    frame.confirm:SetPoint("BOTTOMRIGHT")
    frame.cancel:SetPoint("RIGHT", frame.confirm, "LEFT", -10, 0)
    self.choice = frame
end

--- The button as each look shows it, for the choice.
function View:sampleLook()
    local service = self.core.recruiting
    local place = service.place or {}
    return Looks.describe({
        kind = sample.kind,
        left = sample.left,
        total = sample.total,
        zone = place.name or service:zoneName(1454),
        text = service:texts()[1],
    }, tostring)
end

function View:drawChoice()
    if not self.choice then
        self:buildChoice()
    end
    local frame, service = self.choice, self.core.recruiting
    self.look = self.look or "bar"
    local alone = hudOf(self).choosing == "alone"
    local caption = (alone or not service.campaign) and L.recruit.begin or L.recruit.join
    frame.confirm:SetText(caption)
    Theme.setText(frame.confirm.label, caption)
    local width, height = self.pane:GetWidth() or 0, self.pane:GetHeight() or 0
    local view = self:sampleLook()
    local across = width >= 900
    local size = across and math.floor((width - 2 * 16) / 3) or width
    local tall = across and math.min(330, height - 120) or nil
    -- One below the other the first look, with the text, takes more room.
    local rest = math.floor((height - 120 - 16 - 178) / 2)
    local top = 66
    for index, card in ipairs(frame.cards) do
        local chosen = addon.Recruiting.styles[index] == self.look
        card.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(card.edges, chosen and colors.goldTitle or colors.dividerStrong)
        card:ClearAllPoints()
        local high = tall or index == 1 and 178 or rest
        card:SetSize(size, high)
        card:SetPoint("TOPLEFT", across and (index - 1) * (size + 16) or 0, -top)
        top = across and top or top + high + 8
        card.look:show(view)
        card.look:ClearAllPoints()
        card.note:ClearAllPoints()
        if across then
            local scale = math.min(1, (size - 28) / Looks.width)
            card.look:SetScale(scale)
            card.look:SetPoint("CENTER", 0, 6)
            card.note:SetPoint("BOTTOMLEFT", 14, 14)
            card.note:SetWidth(size - 28)
        else
            card.look:SetScale(1)
            card.look:SetPoint("RIGHT", -14, 0)
            card.note:SetPoint("TOPLEFT", 14, -36)
            card.note:SetWidth(math.max(60, size - Looks.width - 50))
        end
    end
end

-- The page -----------------------------------------------------------------

function View:refresh()
    local core = self.core
    if not core:ready() then
        return
    end
    local hud = hudOf(self)
    local choosing = hud and hud.choosing ~= nil and not core.recruiting:active()
    self.band:SetShown(not choosing)
    self.switch:SetShown(not choosing)
    self.body:SetShown(not choosing)
    self.status:SetShown(not choosing)
    if choosing then
        self:drawChoice()
        self.choice:Show()
        return
    elseif self.choice then
        self.choice:Hide()
    end
    self:drawBand()
    local now = core.platform:time() or 0
    if self.message and now >= self.messageUntil then
        self.message = nil
    end
    Theme.setText(self.status, self.message or "")
    local list = screens(self)
    local items, found = {}, false
    for index, key in ipairs(list) do
        items[index] = { key, L.recruit.tabs[key] }
        found = found or key == self.screen
    end
    if not found then
        self.screen = list[1]
    end
    self.switch:SetShown(#items > 1)
    self.switch.current = self.screen
    self.switch:set(items)
    for key, tab in pairs(self.tabs) do
        tab.frame:SetShown(key == self.screen)
    end
    local title, detail
    if self.screen then
        local tab = self.tabs[self.screen]
        if not tab then
            tab = makers[self.screen](self)
            self.tabs[self.screen] = tab
        end
        title, detail = tab.draw()
    else
        title = L.recruit.stopped
    end
    self.notice:say(title, detail)
end
