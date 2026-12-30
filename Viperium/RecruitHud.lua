local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Looks, Window = addon.RecruitLooks, addon.GuideWindow
-- What the recruiting campaign shows over the game to who takes part: the button
-- in the look they chose, with its gear, and the button beside the minimap.
-- RecruitCard.lua has the cards. Who does not take part sees one invitation.
local Hud = {}
Hud.__index = Hud
addon.RecruitHud = Hud

function Hud.new(ui)
    local self = setmetatable({ ui = ui, core = ui.core, frames = {} }, Hud)
    self.card = addon.RecruitCard.new(self)
    return self
end

--- The look and the place, one for all the characters.
function Hud:saved(create)
    local settings = self.core.settings
    if settings and create and type(settings.recruiting) ~= "table" then
        settings.recruiting = {}
    end
    return settings and type(settings.recruiting) == "table" and settings.recruiting or nil
end

function Hud:style()
    local saved = self:saved()
    local style = saved and saved.style
    return Looks[style] and L.recruit.styles[style] and style or nil
end

function Hud:setStyle(style)
    self:saved(true).style = style
    self:closeMenu()
    self:tick()
end

function Hud:name(guid)
    local member = self.core.roster and self.core.roster.members[guid]
    return member and Widgets.display(member.name or member.target or L.none) or L.recruit.gone
end

--- Shows what a step answered, for a few seconds where the player looks.
function Hud:say(status)
    if not status or status == "recruitJoined" or status == "recruitLeft" then
        self:tick()
        return
    end
    if self.shown and self.core.recruiting:active() then
        self.message, self.messageUntil = L[status], (self.core.platform:time() or 0) + 5
    else
        Widgets.printLine(L[status])
    end
    self:tick()
end

-- The first of each list that the client has. The start of a shared session of quests
-- for a campaign or for who recruits alone; a place shared in the chat for each message
-- in General; the alarm of the clock of the game for the button that comes
-- on, which must be heard by who looks elsewhere.
local sounds = {
    start = { "QUEST_SESSION_ACTIVATE", "PVP_ENTER_QUEUE", "IG_QUEST_LIST_COMPLETE" },
    send = { "UI_MAP_WAYPOINT_CHAT_SHARE", "MAP_PING", "IG_CHAT_EMOTE_BUTTON" },
    ready = { "ALARM_CLOCK_WARNING_3", "ALARM_CLOCK_WARNING_2", "UI_BNET_TOAST" },
}

-- Plays one, unless the player turned the sounds of the notices off.
local function play(core, name)
    local api = core.platform.api
    if addon.NoticeCard.style(core).sound == false or type(api.SOUNDKIT) ~= "table" then
        return
    end
    for _, kit in ipairs(sounds[name]) do
        local id = api.SOUNDKIT[kit]
        -- The client answers false, or nothing at all, for a sound that it does not play.
        if type(id) == "number" and core.platform:read(api.PlaySound, id) == true then
            return kit
        end
    end
end

-- What closes a zone: the next time that the button comes on is news again. A turn that
-- goes to the others and back is not.
local closing = { wait = true, nowhere = true, arriving = true }

-- Tells who can write that the button is on, once for each time that the zone opens. In a
-- fight it waits for the end; who hid the button or has just pressed "Avvia" knows.
local function ring(self, state)
    if closing[state.kind] or self.rung and self.rung ~= state.map then
        self.rung = nil
    end
    if state.kind ~= "mine" or self.rung or self.core.platform:inCombat() then
        return
    end
    self.rung = state.map
    if not self.joining and not self.hidden then
        play(self.core, "ready")
    end
end

--- Takes part, or recruits alone. The first time the page asks for the look.
function Hud:join(alone)
    if not self:style() then
        self.choosing = alone and "alone" or "join"
        self.ui:openFromOutside("recruiting")
        return
    end
    self.choosing, self.hidden = nil, nil
    local service = self.core.recruiting
    -- Who joins a campaign already on starts nothing.
    local on = service:active() or not alone and service.campaign ~= nil
    self.joining = true
    self:say(alone and service:goAlone() or service:join())
    self.joining = nil
    if not on and service:active() then
        play(self.core, "start")
    end
    self.ui:refresh()
end

function Hud:leave()
    self:closeMenu()
    if self.core.recruiting:last() then
        self.card.leaving = true
        self:tick()
        return
    end
    self:say(self.core.recruiting:leave())
    self.ui:refresh()
end

--- Gives the line that invites a contact, ready to copy, and waits for what the game
--- says of it.
function Hud:invite(contact)
    local texts = L.recruit
    self.lineWindow = self.lineWindow or addon.LinkWindow.new(UIParent)
    self.lineWindow:openLine({
        title = texts.inviteTitle:format(Widgets.display(contact.name)),
        text = self.core.recruiting:inviteLine(contact),
        hint = texts.inviteHint,
        copied = texts.inviteCopied,
    })
    self.inviting = { contact = contact, changed = contact.changed }
    self:tick()
end

local outcomes =
    { invited = "successText", entered = "successText", otherGuild = "goldTitle", refused = "goldTitle" }

local function followInvitation(self)
    local inviting = self.inviting
    if not inviting then
        return
    elseif not self.lineWindow.frame:IsShown() then
        self.inviting = nil
        return
    end
    local contact, texts = inviting.contact, L.recruit
    if contact.changed == inviting.changed then
        return
    end
    inviting.changed = contact.changed
    local absent = contact.state == "written" and texts.absent[contact.absent]
    local color = absent and "goldTitle" or outcomes[contact.state]
    if color then
        self.inviting = nil
        self.lineWindow:answer(absent or texts.states[contact.state], colors[color])
    end
end

function Hud:closeInvitation()
    self.inviting = nil
    if self.lineWindow then
        self.lineWindow.frame:Hide()
    end
end

-- The gear -----------------------------------------------------------------

function Hud:closeMenu()
    if self.menu then
        self.menu:Hide()
    end
end

function Hud:openMenu(anchor)
    local menu = self.menu
    if menu and menu:IsShown() then
        menu:Hide()
        return
    end
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent)
        menu:SetFrameStrata("DIALOG")
        menu:SetSize(168, 3 * 30 + 8)
        menu:SetClampedToScreen(true)
        Theme.solid(menu)
        Theme.rectangle(menu, colors.railSolid):SetAllPoints()
        Theme.outline(menu, colors.frame)
        menu.rows = {}
        for index, style in ipairs(addon.Recruiting.styles) do
            local row = Theme.button(menu, L.recruit.styles[style], 166, 30, function()
                self:setStyle(style)
            end)
            row.edge:Hide()
            row.lip:Hide()
            row:SetPoint("TOPLEFT", 1, -(4 + (index - 1) * 30))
            row.label:SetPoint("TOPLEFT", 34, 0)
            row.mark = Theme.icon(row, "ring", 14, colors.goldTitle)
            row.mark:SetPoint("LEFT", 12, 0)
            menu.rows[style] = row
        end
        self.menu = menu
    end
    for style, row in pairs(menu.rows) do
        local chosen = style == self:style()
        Theme.setIcon(row.mark, chosen and "dot" or "ring", colors.goldTitle)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
    end
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 8, -8)
    menu:Show()
end

-- The button on screen -----------------------------------------------------

function Hud:frame(style)
    local frame = self.frames[style]
    if frame then
        return frame
    end
    frame = Looks[style](UIParent, {
        send = function()
            local status = self.core.recruiting:send()
            if not status then
                play(self.core, "send")
            end
            self:say(status)
        end,
        leave = function()
            self:leave()
        end,
        tune = function(anchor)
            self:openMenu(anchor)
        end,
    })
    frame:Hide()
    frame:SetFrameStrata("MEDIUM")
    Theme.solid(frame)
    -- One place for the three looks.
    frame.place = Window.movable(frame, frame.handle, {
        saved = function(create)
            return self:saved(create)
        end,
        x = 0,
        y = -0.16,
        side = 16,
    })
    Theme.hint(frame.send, function()
        local view = self.view
        if not view then
            return nil
        end
        local lines = {}
        if view.quote and view.on then
            lines[1] = view.quote
        end
        if view.note then
            lines[#lines + 1] = view.note
        end
        return view.zone .. " · " .. view.line, lines
    end)
    if style ~= "round" then
        Theme.hint(frame.handle, L.recruit.move)
    end
    self.frames[style] = frame
    return frame
end

local function present(self, state)
    local style = self:style() or "bar"
    for other, frame in pairs(self.frames) do
        if other ~= style then
            frame:Hide()
        end
    end
    if self.hidden then
        if self.frames[style] then
            self.frames[style]:Hide()
        end
        self.shown = nil
        return
    end
    local frame = self:frame(style)
    local view = Looks.describe(state, function(guid)
        return self:name(guid)
    end)
    view.now = self.core.platform:time()
    if self.message then
        view.line, view.short, view.tone = self.message, self.message, colors.goldTitle
    end
    self.view = view
    frame:show(view)
    if not frame:IsShown() then
        frame.place()
        frame:Show()
    end
    self.shown = frame
end

-- Beside the minimap -------------------------------------------------------

local function minimapLines(self)
    local service, texts = self.core.recruiting, L.recruit
    local lines = {}
    local state = service:status()
    if state then
        local view = Looks.describe(state, function(guid)
            return self:name(guid)
        end)
        lines[1] = { view.zone, view.held and view.button or view.short }
    end
    if service.joined then
        lines[#lines + 1] = { texts.minimapPeople, tostring(#service:people()) }
    end
    if (self.waiting or 0) > 0 then
        lines[#lines + 1] = { texts.minimapContacts, tostring(self.waiting) }
    end
    for _, action in ipairs(texts.minimapActions) do
        lines[#lines + 1] = action
    end
    return lines
end

function Hud:button()
    if self.minimap or not self.ui.minimap then
        return self.minimap
    end
    local control = self.ui.createMinimapButton(self.ui.minimap:GetParent())
    local halo = Theme.disc(control, 26, colors.goldBright, "BACKGROUND", 1)
    halo:SetPoint("CENTER", control.background, "CENTER")
    control.halo = halo
    control.icon = Theme.icon(control, "announcements", 18, colors.goldBright)
    control.icon:SetPoint("CENTER", control.background, "CENTER")
    control.count = Theme.badge(control)
    control.count:SetPoint("TOPRIGHT", 4, 4)
    control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    control:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            self.ui:openFromOutside("recruiting")
        else
            self.hidden = not self.hidden or nil
            self:closeMenu()
            self:tick()
        end
    end)
    Theme.hint(control, function()
        local texts = L.recruit
        return self.core.recruiting.solo and texts.alone or texts.minimap, minimapLines(self)
    end)
    -- Its light breathes in the turn of the player, and is still otherwise.
    control:SetScript("OnUpdate", function(_, elapsed)
        if self.mine then
            self.phase = ((self.phase or 0) + elapsed) % 1.6
            halo:SetAlpha(0.25 + 0.6 * (0.5 - 0.5 * math.cos(self.phase / 1.6 * 2 * math.pi)))
        else
            halo:SetAlpha(0.12)
        end
    end)
    self.minimap = control
    return control
end

-- The first place free after the button of the addon.
function Hud:besideMinimap()
    local guide = self.ui.guidamiMinimap
    self.ui.positionGuidamiMinimap(self.minimap, guide and guide:IsShown() and 2 or 1)
end

-- As time goes by ----------------------------------------------------------

function Hud:hide()
    for _, frame in pairs(self.frames) do
        frame:Hide()
    end
    if self.minimap then
        self.minimap:Hide()
    end
    self:closeMenu()
    self.shown, self.view, self.mine = nil, nil, nil
end

--- As at the start of the game: nothing on screen and nothing asked.
function Hud:clear()
    self:hide()
    self.card.leaving = nil
    self.card:close()
    self:closeInvitation()
    self.choosing, self.hidden, self.message, self.waiting = nil, nil, nil, nil
end

--- Every half second from the addon ticker, and after every step.
function Hud:tick()
    local core = self.core
    local service, now = core.recruiting, core.platform:time()
    if not core:ready() or not service.registered or not now then
        self:hide()
        self.card:close()
        self:closeInvitation()
        return
    end
    followInvitation(self)
    if service.notice then
        local notice = service.notice
        service.notice = nil
        self:say(notice)
        return
    end
    if self.message and now >= (self.messageUntil or 0) then
        self.message = nil
    end
    local state = service:status()
    if not state then
        self.message, self.hidden, self.rung = nil, nil, nil
        self:hide()
    else
        self.mine = state.kind == "mine"
        present(self, state)
        ring(self, state)
    end
    self.waiting = self.card:refresh()
    if state and self:button() then
        self:besideMinimap()
        Theme.setBadge(self.minimap.count, self.waiting)
        self.minimap:Show()
    end
end
