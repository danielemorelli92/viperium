local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- The text the administrator copies out of the game to have the data corrected.
local PAD, HEADER = 16, 34

local function shell(parent, width, height)
    local frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(width, height)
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
    frame.title = Theme.text(header, "panel", colors.goldTitle)
    frame.title:SetPoint("LEFT", PAD, 0)
    frame.title:SetWordWrap(false)
    frame.close = Theme.iconButton(header, "close", L.guildLinkClose, 22, function()
        frame:Hide()
    end)
    frame.close:SetPoint("RIGHT", -5, 0)
    return frame
end

local Export = {}
Export.__index = Export
addon.ReportExportWindow = Export

function Export.new(parent)
    local frame = shell(parent, 560, 400)
    local self = setmetatable({ frame = frame }, Export)
    self.hint = Theme.text(frame, "body", colors.text)
    self.hint:SetPoint("TOPLEFT", PAD, -(HEADER + 12))
    self.hint:SetPoint("RIGHT", -PAD, 0)
    self.hint:SetHeight(34)
    self.hint:SetJustifyV("TOP")
    self.hint:SetWordWrap(true)
    self.hint:SetText(L.reportExportHint)
    local well = CreateFrame("Frame", nil, frame)
    well:SetPoint("TOPLEFT", PAD, -(HEADER + 52))
    well:SetPoint("BOTTOMRIGHT", -PAD, PAD + 42)
    Theme.rectangle(well, colors.well):SetAllPoints()
    Theme.outline(well, colors.wellEdge)
    local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local text = CreateFrame("EditBox", nil, scroll)
    text:SetWidth(380)
    text:SetMultiLine(true)
    text:SetAutoFocus(false)
    text:SetFontObject(Theme.fontObject("body") or "ChatFontNormal")
    text:SetMaxLetters(0)
    scroll:SetScrollChild(text)
    scroll:SetScript("OnSizeChanged", function(_, width)
        if width > 0 then
            text:SetWidth(width)
        end
    end)
    self.text, self.scroll = text, scroll
    self.text:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    -- A key typed by mistake does not damage the text to copy.
    self.text:HookScript("OnTextChanged", function(_, typed)
        if typed then
            self:select()
        end
    end)
    self.next = Theme.actionButton(frame, "primary", L.reportExportNext, 170, function()
        self:show(self.index % #self.parts + 1)
    end, 32)
    self.next:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.part = Theme.text(frame, "meta", colors.secondary)
    self.part:SetPoint("BOTTOMLEFT", PAD, PAD + 9)
    frame:SetScript("OnHide", function()
        self.text:ClearFocus()
    end)
    return self
end

function Export:select()
    self.text:SetText(self.parts[self.index])
    Theme.focus(self.text)
    self.text:HighlightText()
end

function Export:show(index)
    self.index = index
    Theme.setText(self.frame.title, L.reportExportTitle)
    Theme.setText(self.part, #self.parts > 1 and L.reportExportPart:format(index, #self.parts) or "")
    self.next:SetShown(#self.parts > 1)
    self.scroll:SetVerticalScroll(0)
    self:select()
end

function Export:open(parts)
    self.parts = parts
    self.frame:Show()
    self:show(1)
end
