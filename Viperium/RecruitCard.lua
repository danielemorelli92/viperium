local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Window = addon.GuideWindow
-- The card of the recruiting campaign: the invitation to take part, who answered
-- and what to do with them, the last recruiter who leaves. One at a time; the
-- count says how many wait behind.
local Card = {}
Card.__index = Card
addon.RecruitCard = Card

local WIDTH, HEADER, PAD, GAP = 304, 36, 11, 8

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

local function build(self)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetWidth(WIDTH)
    Theme.solid(frame)
    Theme.rectangle(frame, { 0.043, 0.063, 0.055, 0.97 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(frame, colors.frame)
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
    frame.place = Window.movable(frame, header, {
        saved = function(create)
            return self:saved(create)
        end,
        x = 0,
        y = 0.1,
        side = 16,
    })
    frame:Hide()
    self.frame = frame
    return frame
end

--- Shows { key, title, color, lines = { { text, color, small } }, rows = { {
--- { caption, kind, action, share }, ... }, ... }, close }.
function Card:show(content, more)
    local frame = self.frame or build(self)
    self.shown = content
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
    if not frame:IsShown() then
        frame.place()
        frame:Show()
    end
end

function Card:close()
    self.shown = nil
    if self.frame then
        self.frame:Hide()
    end
end

-- What each card says ------------------------------------------------------

local function plural(forms, count)
    return (count == 1 and forms[1] or forms[2]):format(count)
end

local function invitation(self, campaign)
    local service, texts = self.core.recruiting, L.recruit
    local function later()
        service:dismissInvitation()
    end
    return {
        title = texts.title,
        lines = {
            { texts.started:format(self.hud:name(campaign.starter)) },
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
            waiting > 0 and { plural(texts.lastOpen, waiting), colors.secondary, true } or nil,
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
        { free > 0 and plural(texts.passAbout, free) or texts.passNobody, colors.secondary, true },
    }, { { write, pass }, { { texts.discard, "secondary", act.discard } } }
end

-- The client keeps the invitation to the guild for its own chat.
local function byHand(contact, texts)
    return { texts.byHand:format(Widgets.display(contact.name)), colors.secondary, true }
end

function contacts.own(service, contact, act, texts)
    local below = { { texts.discardShort, "secondary", act.discard } }
    if #service:others() > 0 then
        below[2] = { texts.hand, "secondary", act.pass }
    end
    -- The chat was opened and nothing left: the others see them too by now.
    local late = contact.state == "open" and { texts.unwritten, colors.goldTitle, true } or nil
    local lines = { { service:quote(contact) } }
    lines[#lines + 1] = late
    lines[#lines + 1] = byHand(contact, texts)
    return lines, {
        { { texts.write, "primary", act.write } },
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
        { texts.absent[contact.absent] or texts.takenByYou, colors.successText },
        byHand(contact, texts),
    }, { { { texts.write, "primary", act.write } } }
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

local function contactCard(self, entry)
    local service, texts, contact = self.core.recruiting, L.recruit, entry.contact
    local act = {
        hide = function()
            if entry.kind == "otherGuild" then
                contact.toldg = true
            end
            service:hide(contact)
        end,
        handed = function()
            return service:tell(contact, "h")
        end,
        otherGuild = function()
            return service:tell(contact, "g")
        end,
    }
    for _, step in ipairs({ "write", "pass", "discard", "take" }) do
        act[step] = function()
            return service[step](service, contact)
        end
    end
    local lines, rows, title = contacts[entry.kind](service, contact, act, texts, function(guid)
        return self.hud:name(guid)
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
    local cards = service:cards()
    local content, behind = nil, #cards
    if self.leaving and service:last() then
        content = lastRecruiter(self)
    elseif service.askUntil then
        content = forgotten(self)
    elseif not service:busy() then
        -- In a fight and in a dungeon they wait for the way out: until then the
        -- button beside the minimap says how many.
        if cards[1] then
            content, behind = contactCard(self, cards[1]), #cards - 1
        elseif service:invitation() then
            content = invitation(self, service:invitation())
        end
    end
    self.leaving = self.leaving and service:last() or nil
    if content then
        self:show(content, behind)
    else
        self:close()
    end
    return #cards
end
