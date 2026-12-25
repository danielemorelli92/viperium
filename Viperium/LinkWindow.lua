local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- The small window with the invite to the guild's Discord or Telegram. The
-- game lets no addon open an address or write the clipboard, so the address
-- is already selected: Ctrl+C copies it and closes the window. The
-- administrator writes the invites here too.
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
    frame:SetSize(WIDTH, 178)
    frame:SetPoint("CENTER")
    Theme.solid(frame)
    Theme.rectangle(frame, colors.window, "BACKGROUND"):SetAllPoints()
    Theme.outline(frame, colors.frame)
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

function Window:select()
    self.field:SetText(self.url)
    self.field:SetFocus()
    self.field:HighlightText()
end

--- The client copies on this same key press, so the window closes later.
function Window:copied()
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
    self.channel, self.url = channel, url
    self.editing = manages and (editing or not url) or false
    Theme.setText(self.title, L.guildLinkTitles[channel])
    Theme.setText(self.hint, self.editing and L.guildLinkEditHint or L.guildLinkHint)
    self.hint:SetTextColor(unpack(colors.text))
    self.field.placeholder:SetText(L.guildLinkExamples[channel])
    self.primary:SetShown(self.editing)
    self.change:SetShown(manages and not self.editing or false)
    self.frame:SetHeight((manages or self.editing) and 178 or 132)
    self.frame:Show()
    self.field:SetText(url or "")
    self.field:SetFocus()
    self.field:HighlightText()
end
