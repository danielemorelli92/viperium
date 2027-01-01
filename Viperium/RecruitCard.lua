local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Window = addon.GuideWindow
-- The card of the recruiting campaign: the invitation to take part, who answered
-- and what to do with them, the last recruiter who leaves. One at a time; the
-- count says how many wait behind. Above it, one line for each contact the player
-- already talks with: their name, "Ci pensa", "Invita" and the X.
local Card = {}
Card.__index = Card
addon.RecruitCard = Card

local WIDTH, HEADER, PAD, GAP = 304, 36, 11, 8
-- The lines above the card at most, and their height without and with a text.
local LINES, SLIM, TALL = 3, 34, 56

function Card.new(hud)
    return setmetatable({ hud = hud, core = hud.core }, Card)
end

function Card:saved(create)
    local saved = self.hud:saved(create)
    if saved and create and type(saved.card) ~= "table" then
        saved.card = {}
    end
    return saved and type(saved.card) == "table" and saved.card or nil
end

local function ground(frame)
    frame:SetWidth(WIDTH)
    Theme.solid(frame)
    Theme.raise(frame, { 0.043, 0.063, 0.055, 0.97 })
end

-- One contact the player talks with. It drags the whole card, like the header.
local function buildTalk(self, frame, header)
    local row = CreateFrame("Button", nil, frame)
    ground(row)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", header:GetScript("OnDragStart"))
    row:SetScript("OnDragStop", header:GetScript("OnDragStop"))
    local function step(action)
        return function()
            self.hud:say(action(row.contact))
            self.hud.ui:refresh()
        end
    end
    local service = self.core.recruiting
    row:SetScript(
        "OnClick",
        step(function(contact)
            return service:write(contact)
        end)
    )
    Theme.hint(row, L.recruit.talk)
    row.close = Theme.iconButton(
        row,
        "close",
        L.recruit.dismiss,
        20,
        step(function(contact)
            service:hide(contact)
        end)
    )
    row.close:SetPoint("TOPRIGHT", -8, -7)
    row.invite = Theme.actionButton(
        row,
        "primary",
        L.recruit.invite,
        72,
        step(function(contact)
            self.hud:invite(contact)
        end),
        24
    )
    row.invite:SetPoint("TOPRIGHT", row.close, "TOPLEFT", -8, 2)
    row.think = Theme.actionButton(
        row,
        "secondary",
        L.recruit.think,
        76,
        step(function(contact)
            service:think(contact)
        end),
        24
    )
    row.think:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
    Theme.hint(row.think, L.recruit.thinkAbout)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", PAD, -9)
    row.name:SetWordWrap(false)
    row.text = Theme.text(row, "meta", colors.secondary)
    row.text:SetPoint("TOPLEFT", PAD, -34)
    row.text:SetPoint("RIGHT", -PAD, 0)
    row.text:SetWordWrap(false)
    return row
end

-- The lines from the top, and where the card starts under them.
local function layTalks(self, frame, talks)
    local service, texts, y = self.core.recruiting, L.recruit, 0
    for index = 1, LINES do
        local contact, row = talks[index], frame.talks[index]
        if contact and not row then
            row = buildTalk(self, frame, frame.header)
            frame.talks[index] = row
        end
        if row then
            row:SetShown(contact ~= nil)
            row.contact = contact
        end
        if contact then
            local absent = contact.state == "written" and texts.absent[contact.absent]
            local text = absent or contact.again and service:quote(contact)
            local thinks = contact.state == "written"
            row.think:SetShown(thinks)
            row.name:SetPoint("RIGHT", thinks and row.think or row.invite, "LEFT", -8, 0)
            Theme.setText(row.name, Widgets.display(contact.name))
            row.name:SetTextColor(unpack(Theme.classColor(service:classOf(contact)) or colors.text))
            Theme.setText(row.text, text or "")
            row.text:SetTextColor(unpack(absent and colors.goldTitle or colors.secondary))
            local height = text and TALL or SLIM
            row:SetHeight(height)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            y = y + height + 4
        end
    end
    return y
end

-- Over a page on the whole screen it is a line at the foot, as the notices
-- (NoticeCard.lua), until the joystick is given to it; then it is as large as they are.
local function follow(holder)
    local Notice = addon.NoticeCard
    local large = Notice.pageScale and holder.held and Notice.pageScale or 1
    holder:SetAlpha(Notice.behind(holder) and 0 or 1)
    if holder:GetScale() ~= large then
        holder:SetScale(large)
        if large == 1 then
            holder.place()
        else
            holder:ClearAllPoints()
            holder:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -74)
        end
    end
end

--- What it asks, in one line.
function Card:says()
    local shown = self.shown
    local line = shown and shown.lines and shown.lines[1] and shown.lines[1][1]
    return shown and addon.joined(shown.title, line) or L.recruit.minimapContacts
end

local function build(self)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetScript("OnUpdate", follow)
    -- Before our window, which may be what asked.
    holder:SetFrameStrata("FULLSCREEN")
    holder:SetWidth(WIDTH)
    local frame = CreateFrame("Frame", nil, holder)
    ground(frame)
    local header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.header, "BACKGROUND"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Theme.hint(header, L.recruit.move)
    local badge = Theme.icon(header, "announcements", 20, colors.goldTitle)
    badge:SetPoint("LEFT", PAD, 0)
    frame.close = Theme.iconButton(header, "close", L.recruit.dismiss, 20, function()
        if self.shown and self.shown.close then
            self.shown.close()
        end
        self.hud:tick()
    end)
    frame.close:SetPoint("RIGHT", -8, 0)
    frame.count = Theme.text(header, "meta", colors.secondary)
    frame.count:SetPoint("RIGHT", frame.close, "LEFT", -6, 0)
    frame.title = Theme.text(header, "panel", colors.goldTitle)
    frame.title:SetPoint("LEFT", badge, "RIGHT", 8, 0)
    frame.title:SetPoint("RIGHT", frame.count, "LEFT", -6, 0)
    frame.title:SetWordWrap(false)
    frame.lines = {}
    for index = 1, 4 do
        local line = Theme.text(frame, "body", colors.text)
        line:SetWidth(WIDTH - 2 * PAD)
        line:SetWordWrap(true)
        frame.lines[index] = line
    end
    frame.buttons = {}
    for index = 1, 4 do
        frame.buttons[index] = Theme.actionButton(frame, "secondary", "", 100, function()
            local action = frame.buttons[index].action
            if action then
                self.hud:say(action())
                self.hud.ui:refresh()
            end
        end, 28)
    end
    holder.box, holder.header, holder.talks = frame, header, {}
    for _, part in ipairs({ "title", "count", "close", "lines", "buttons" }) do
        holder[part] = frame[part]
    end
    holder.place = Window.movable(holder, header, {
        saved = function(create)
            return self:saved(create)
        end,
        x = 0,
        y = 0.1,
        side = 16,
    })
    holder:Hide()
    self.frame = holder
    return holder
end

-- The card itself: title, lines and rows of buttons.
local function fill(frame, content, more)
    Theme.setText(frame.title, content.title)
    frame.title:SetTextColor(unpack(content.color or colors.goldTitle))
    Theme.setText(frame.count, more > 0 and L.recruit.more:format(more) or "")
    local y = HEADER + 11
    for index, line in ipairs(frame.lines) do
        local text = content.lines[index]
        line:SetShown(text ~= nil)
        if text then
            Theme.font(line, text[3] and "meta" or "body")
            line:SetTextColor(unpack(text[2] or colors.text))
            Theme.setText(line, text[1])
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", PAD, -y)
            y = y + math.ceil(line:GetStringHeight() or 16) + 6
        end
    end
    y = y + 4
    local used = 0
    for _, row in ipairs(content.rows) do
        local x, room = PAD, WIDTH - 2 * PAD - (#row - 1) * GAP
        for _, entry in ipairs(row) do
            used = used + 1
            local button = frame.buttons[used]
            local width = math.floor(room * (entry[4] or 1 / #row))
            button.action = entry[3]
            if button:GetText() ~= entry[1] or button.kind ~= entry[2] then
                button:SetText(entry[1])
                Theme.setText(button.label, entry[1])
                Theme.styleButton(button, entry[2])
            end
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", x, -y)
            button:Show()
            x = x + width + GAP
        end
        y = y + 28 + GAP
    end
    for index = used + 1, #frame.buttons do
        frame.buttons[index]:Hide()
    end
    frame:SetHeight(y - GAP + PAD)
end

--- Shows { key, title, color, lines = { { text, color, small } }, rows = { {
--- { caption, kind, action, share }, ... }, ... }, close } under the lines of who the
--- player talks with. Either may be missing.
function Card:show(content, more, talks)
    local holder = self.frame or build(self)
    local frame, top = holder.box, layTalks(self, holder, talks)
    self.shown = content
    frame:SetShown(content ~= nil)
    if content then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", 0, -top)
        fill(frame, content, more)
        top = top + frame:GetHeight()
    end
    holder:SetHeight(math.max(1, top))
    if not holder:IsShown() then
        holder.place()
        holder:Show()
    end
    follow(holder)
end

function Card:close()
    self.shown = nil
    if self.frame then
        self.frame:Hide()
    end
end

-- What each card says ------------------------------------------------------

local function invitation(self, campaign)
    local service, texts = self.core.recruiting, L.recruit
    local function later()
        service:dismissInvitation()
    end
    return {
        title = texts.title,
        lines = {
            { texts.started:format(self.core.recruiting:memberName(campaign.starter)) },
            { texts.startedAbout, colors.secondary, true },
        },
        rows = {
            {
                { texts.later, "secondary", later },
                {
                    texts.join,
                    "primary",
                    function()
                        self.hud:join()
                    end,
                },
            },
        },
        close = later,
    }
end

local function lastRecruiter(self)
    local service, texts = self.core.recruiting, L.recruit
    local waiting = #service:lists().waiting
    local function stay()
        self.leaving = nil
    end
    return {
        title = texts.lastTitle,
        lines = {
            { texts.lastText },
            waiting > 0 and { Widgets.counted(texts.lastOpen, waiting), colors.secondary, true } or nil,
        },
        rows = {
            {
                { texts.stay, "secondary", stay },
                {
                    texts.close,
                    "red",
                    function()
                        self.leaving = nil
                        return service:leave()
                    end,
                },
            },
        },
        close = stay,
    }
end

local function forgotten(self)
    local service, texts = self.core.recruiting, L.recruit
    local function goOn()
        service:goOn()
    end
    return {
        title = texts.longTitle,
        lines = { { texts.longText } },
        rows = {
            {
                {
                    texts.leave,
                    "secondary",
                    function()
                        return service:leave()
                    end,
                },
                { texts.goOn, "primary", goOn },
            },
        },
        close = goOn,
    }
end

local contacts = {}

-- Who answered, to a helper: to the recruiters, or a word from them.
function contacts.helper(service, contact, act, texts)
    local _, free = service:recruiters()
    local write = { texts.write, free > 0 and "secondary" or "primary", act.write, 0.32 }
    local pass = { texts.pass, free > 0 and "primary" or "secondary", act.pass, 0.68 }
    return {
        { service:quote(contact) },
        { free > 0 and Widgets.counted(texts.passAbout, free) or texts.passNobody, colors.secondary, true },
    }, { { write, pass }, { { texts.discard, "secondary", act.discard } } }
end

function contacts.own(service, contact, act, texts)
    local below = { { texts.discardShort, "secondary", act.discard } }
    if #service:others() > 0 then
        below[2] = { texts.hand, "secondary", act.pass }
    end
    -- The chat was opened and nothing left: the others see them too by now.
    local late = contact.state == "open" and { texts.unwritten, colors.goldTitle, true } or nil
    return { { service:quote(contact) }, late }, {
        { { texts.write, "secondary", act.write }, { texts.invite, "primary", act.invite } },
        below,
    }
end

function contacts.offer(service, contact, act, texts, name)
    return {
        { Widgets.display(contact.name), Theme.classColor(service:classOf(contact)) },
        { service:quote(contact) },
        { texts.from:format(name(contact.from), service:zoneName(contact.map)), colors.secondary, true },
    },
        { { { texts.take, "primary", act.take } } },
        texts.newContact
end

function contacts.mine(service, contact, act, texts)
    return {
        { service:quote(contact) },
        { texts.takenByYou, colors.successText },
    }, { { { texts.write, "secondary", act.write }, { texts.invite, "primary", act.invite } } }
end

function contacts.handed(service, contact, act, texts, name)
    return {
        { texts.handedTo:format(name(contact.by)), colors.successText },
        { texts.quote:format(Widgets.display(service:phrase("h"))), colors.secondary, true },
    }, { { { texts.tell, "primary", act.handed } } }
end

function contacts.untaken(service, contact, act, texts)
    return {
        { service:quote(contact) },
        { texts.untaken, colors.goldTitle },
        { texts.untakenAbout, colors.secondary, true },
    }, { { { texts.write, "primary", act.write } } }
end

function contacts.otherGuild(service, _, act, texts)
    return {
        { texts.otherGuild, colors.goldTitle },
        { texts.quote:format(Widgets.display(service:phrase("g"))), colors.secondary, true },
    }, { { { texts.leaveWaiting, "secondary", act.hide }, { texts.writeIt, "primary", act.otherGuild } } }
end

function contacts.welcome(service, contact, act, texts)
    return {
        { texts.states.entered, colors.successText },
        { texts.quote:format(Widgets.display(service:phrase("b", contact.name))) },
        { texts.welcomeAbout, colors.secondary, true },
    }, { { { texts.welcomeLater, "secondary", act.hide }, { texts.welcome, "primary", act.welcome } } }
end

local function contactCard(self, entry)
    local service, texts, contact = self.core.recruiting, L.recruit, entry.contact
    local act = {
        hide = function()
            service:hide(contact)
        end,
        handed = function()
            return service:tell(contact, "h")
        end,
        otherGuild = function()
            return service:tell(contact, "g")
        end,
    }
    for _, step in ipairs({ "write", "pass", "discard", "take", "welcome" }) do
        act[step] = function()
            return service[step](service, contact)
        end
    end
    function act.invite()
        self.hud:invite(contact)
    end
    local lines, rows, title = contacts[entry.kind](service, contact, act, texts, function(guid)
        return self.core.recruiting:memberName(guid)
    end)
    return {
        title = title or Widgets.display(contact.name),
        color = not title and Theme.classColor(service:classOf(contact)) or nil,
        lines = lines,
        rows = rows,
        close = act.hide,
    }
end

--- Shows what asks something of the player now. Returns how many contacts wait.
function Card:refresh()
    local service = self.core.recruiting
    local cards, talks = service:cards(), service:talks()
    local content, behind, busy = nil, #cards, service:busy()
    if self.leaving and service:last() then
        content = lastRecruiter(self)
    elseif service.askUntil then
        content = forgotten(self)
    elseif not busy then
        -- In a fight and in a dungeon they wait for the way out: until then the
        -- button beside the minimap says how many.
        if cards[1] then
            content, behind = contactCard(self, cards[1]), #cards - 1
        elseif service:invitation() then
            content = invitation(self, service:invitation())
        end
    end
    self.leaving = self.leaving and service:last() or nil
    -- Who has no room for a line is in the count, and is heard when the line comes.
    local waiting = #cards + #talks
    for index = #talks, LINES + 1, -1 do
        talks[index], behind = nil, behind + 1
    end
    if not busy and service:news(cards, talks) then
        addon.Sounds.play(self.core, "recruitAnswer")
    end
    if content or not busy and talks[1] then
        self:show(content, behind, busy and {} or talks)
    else
        self:close()
    end
    return waiting
end
