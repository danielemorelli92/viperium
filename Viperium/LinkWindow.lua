local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- The small window with the invite to the guild's Discord or Telegram. The
-- game lets no addon open an address or write the clipboard, so the address
-- is already selected: Ctrl+C copies it and closes the window. The
-- administrator writes the invites here too. It also gives a line of the chat that
-- the client refuses from an addon, as the invitation to the guild.
local Window = {}
Window.__index = Window
addon.LinkWindow = Window

local WIDTH, PAD, HEADER = 420, 16, 34
local CLOSE_AFTER = 1.5

local function copying()
    local control, command = _G.IsControlKeyDown, _G.IsMetaKeyDown
    return control and control() or command and command() or false
end

--- `save(channel, text)` stores an invite and returns the key of its message.
function Window.new(parent, save)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ frame = frame, save = save }, Window)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    Theme.overPages(frame)
    frame:SetSize(WIDTH, 178)
    frame:SetPoint("CENTER")
    Theme.solid(frame)
    Theme.raise(frame, colors.window)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    self.title = Theme.text(header, "panel", colors.goldTitle)
    self.title:SetPoint("LEFT", PAD, 0)
    self.title:SetWordWrap(false)
    self.close = Theme.iconButton(header, "close", L.guildLinkClose, 22, function()
        frame:Hide()
    end)
    self.close:SetPoint("RIGHT", -5, 0)

    local field = Theme.textField(frame, WIDTH - 2 * PAD, "", 200)
    field:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    field:SetPoint("TOPRIGHT", -PAD, -(HEADER + PAD))
    self.field = field
    field:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    field:SetScript("OnEnterPressed", function()
        if self.editing then
            self:store()
        elseif self.line then
            -- Pressed before copying: the line is still to take.
            self:select()
        else
            frame:Hide()
        end
    end)
    -- A key typed by mistake does not damage the address to copy.
    field:HookScript("OnTextChanged", function()
        if not self.editing and self.url and field:GetText() ~= self.url then
            self:select()
        end
    end)
    field:SetScript("OnKeyDown", function(_, key)
        if key == "C" and not self.editing and copying() then
            self:copied()
        end
    end)
    field:SetScript("OnMouseUp", function()
        if not self.editing then
            self:select()
        end
    end)

    self.hint = Theme.text(frame, "body", colors.text)
    self.hint:SetPoint("TOPLEFT", field, "BOTTOMLEFT", 0, -10)
    self.hint:SetPoint("TOPRIGHT", field, "BOTTOMRIGHT", 0, -10)
    self.hint:SetWordWrap(true)
    self.primary = Theme.actionButton(frame, "primary", L.guildLinkSave, 170, function()
        self:store()
    end, 32)
    self.primary:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.change = Theme.actionButton(frame, "secondary", L.guildLinkChange, 130, function()
        self:open(self.channel, self.url, true, true)
    end, 32)
    self.change:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    frame:SetScript("OnHide", function()
        field:ClearFocus()
    end)
    return self
end

local MODULE, QUIET = 6, 4

--- The address as a square to frame with the phone, for who plays with the
--- joystick and cannot copy it. Each line of dark modules is one rectangle.
--- Returns the plate, made in `parent` the first time, and its side.
function Window.drawCode(parent, plate, url, module)
    local rows, size = addon.QRCode.make(url)
    if not rows then
        if plate then
            plate:Hide()
        end
        return plate, nil
    end
    if not plate then
        plate = CreateFrame("Frame", nil, parent)
        Theme.rectangle(plate, { 1, 1, 1, 1 }):SetAllPoints()
        plate.words = Theme.text(plate, "body", colors.goldTitle)
        plate.words:SetPoint("TOP", plate, "BOTTOM", 0, -8)
        plate.words:SetText(L.guildLinkFrame)
        plate.bars = {}
    end
    local side, used = (size + 2 * QUIET) * module, 0
    plate:SetSize(side, side)
    for y = 0, size - 1 do
        local from
        for x = 0, size do
            local dark = x < size and rows[y][x]
            if dark and not from then
                from = x
            elseif from and not dark then
                used = used + 1
                local bar = plate.bars[used] or Theme.rectangle(plate, { 0, 0, 0, 1 }, "ARTWORK")
                plate.bars[used] = bar
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", (from + QUIET) * module, -(y + QUIET) * module)
                bar:SetSize((x - from) * module, module)
                bar:Show()
                from = nil
            end
        end
    end
    for index = used + 1, #plate.bars do
        plate.bars[index]:Hide()
    end
    plate:Show()
    return plate, side
end

local function drawCode(self, url)
    local side
    self.field.readOnly = false
    if url and addon.GameWindows.gamepad(addon.GameWindows.core and addon.GameWindows.core.platform) then
        self.plate, side = Window.drawCode(self.frame, self.plate, url, MODULE)
    elseif self.plate then
        self.plate:Hide()
    end
    if not side then
        return 0
    end
    -- Nothing to copy with the joystick: what to do is under the code.
    self.field.readOnly = true
    Theme.setText(self.hint, "")
    self.plate:ClearAllPoints()
    self.plate:SetPoint("TOP", self.field, "BOTTOM", 0, -14)
    return side + 24
end

function Window:select()
    self.field:SetText(self.url)
    Theme.focus(self.field)
    self.field:HighlightText()
end

--- The client copies on this same key press, so the window closes later. For a line
--- of the chat it stays with the keys to press, and leaves them to the game.
function Window:copied()
    if self.line then
        Theme.setText(self.hint, self.line.copied)
        self.hint:SetTextColor(unpack(colors.goldTitle))
        local shown = self.shown
        C_Timer.After(0.1, function()
            if self.shown == shown then
                self.field:HighlightText(0, 0)
                self.field:ClearFocus()
            end
        end)
        return
    end
    Theme.setText(self.hint, L.guildLinkCopied)
    self.hint:SetTextColor(unpack(colors.goldTitle))
    local shown = self.shown
    C_Timer.After(CLOSE_AFTER, function()
        if self.shown == shown then
            self.frame:Hide()
        end
    end)
end

function Window:store()
    local status = self.save(self.channel, self.field:GetText())
    if status == "guildLinkSaved" or status == "guildLinkRemoved" then
        self.frame:Hide()
        addon.Widgets.printLine(L[status])
    else
        Theme.setText(self.hint, L[status])
        self.hint:SetTextColor(unpack(colors.goldTitle))
    end
end

--- Shows the address of a channel. `manages` adds the way to change it, and
--- `editing` opens the window ready to write it.
function Window:open(channel, url, manages, editing)
    self.shown = (self.shown or 0) + 1
    self.channel, self.url, self.line = channel, url, nil
    self.editing = manages and (editing or not url) or false
    Theme.setText(self.title, L.guildLinkTitles[channel])
    Theme.setText(self.hint, self.editing and L.guildLinkEditHint or L.guildLinkHint)
    self.hint:SetTextColor(unpack(colors.text))
    self.field.placeholder:SetText(L.guildLinkExamples[channel])
    self.primary:SetShown(self.editing)
    self.change:SetShown(manages and not self.editing or false)
    local code = drawCode(self, not self.editing and url or nil)
    self.frame:SetHeight(((manages or self.editing) and 178 or 132) + code)
    self.frame:Show()
    self.field:SetText(url or "")
    if not self.field.readOnly then
        Theme.focus(self.field)
        self.field:HighlightText()
    end
end

--- Shows a line to paste in the chat: { title, text, hint, copied }.
function Window:openLine(line)
    self.shown = (self.shown or 0) + 1
    self.channel, self.url, self.line, self.editing = nil, line.text, line, false
    Theme.setText(self.title, line.title)
    Theme.setText(self.hint, line.hint)
    self.hint:SetTextColor(unpack(colors.text))
    self.primary:Hide()
    self.change:Hide()
    drawCode(self, nil)
    self.frame:SetHeight(132)
    self.frame:Show()
    self:select()
end

--- What came of the line, for a moment before it closes.
function Window:answer(text, color)
    self.shown = self.shown + 1
    self.field:ClearFocus()
    Theme.setText(self.hint, text)
    self.hint:SetTextColor(unpack(color))
    local shown = self.shown
    C_Timer.After(CLOSE_AFTER, function()
        if self.shown == shown then
            self.frame:Hide()
        end
    end)
end
