local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- Two small windows over the main one: the form that tells the administrator
-- about data that does not match the game, and the text the administrator
-- copies out of the game to have the data corrected.
local PAD, HEADER = 16, 34
local CLOSE_AFTER = 2.5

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

-- A dark well with a field of several lines; `scrolls` for a long text.
-- The whole well takes the focus, not only the written lines.
local function well(parent, limit, scrolls)
    local frame = CreateFrame("Frame", nil, parent)
    Theme.rectangle(frame, colors.well):SetAllPoints()
    Theme.outline(frame, colors.wellEdge)
    local scroll = scrolls and CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    local input = CreateFrame("EditBox", nil, scroll or frame)
    input:SetMultiLine(true)
    input:SetAutoFocus(false)
    input:SetFontObject(Theme.fontObject("body") or "ChatFontNormal")
    input:SetMaxLetters(limit)
    if scroll then
        scroll:SetPoint("TOPLEFT", 8, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)
        input:SetWidth(380)
        scroll:SetScrollChild(input)
        scroll:SetScript("OnSizeChanged", function(_, width)
            if width > 0 then
                input:SetWidth(width)
            end
        end)
    end
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", function()
        input:SetFocus()
    end)
    return frame, input, scroll
end

-- The form ------------------------------------------------------------------

local Form = {}
Form.__index = Form
addon.ReportWindow = Form

local WIDTH = 440

--- `submit(report, context)` keeps the report and returns the key of its
--- message; `waiting()` is how many have not reached the administrator.
function Form.new(parent, submit, waiting)
    local frame = shell(parent, WIDTH, 380)
    local self = setmetatable({ frame = frame, submit = submit, waiting = waiting }, Form)
    Theme.setText(frame.title, L.reportWindow)
    self.about = Theme.text(frame, "button", colors.goldBright)
    self.about:SetPoint("TOPLEFT", PAD, -(HEADER + 14))
    self.about:SetPoint("RIGHT", -PAD, 0)
    self.about:SetWordWrap(false)
    self.ask = Theme.text(frame, "body", colors.text)
    self.ask:SetPoint("TOPLEFT", PAD, -(HEADER + 40))
    self.ask:SetText(L.reportAsk)
    local captions = {}
    for index, reason in ipairs(addon.DataReports.reasons) do
        captions[index] = L.reportReasons[reason]
    end
    self.reasons = Theme.choices(frame, captions, function(index)
        self:choose(index)
    end)
    self.reasons:SetPoint("TOPLEFT", PAD, -(HEADER + 62))
    self.reasons:SetPoint("TOPRIGHT", -PAD, -(HEADER + 62))
    local height = Theme.layoutChoices(self.reasons, WIDTH - 2 * PAD) or 66
    local top = HEADER + 62 + height + 14
    self.tell = Theme.text(frame, "body", colors.text)
    self.tell:SetPoint("TOPLEFT", PAD, -top)
    self.tell:SetText(L.reportTell)
    self.well, self.text = well(frame, 200)
    self.text:SetPoint("TOPLEFT", 8, -6)
    self.text:SetPoint("BOTTOMRIGHT", -8, 6)
    self.well:SetPoint("TOPLEFT", PAD, -(top + 20))
    self.well:SetPoint("TOPRIGHT", -PAD, -(top + 20))
    self.well:SetHeight(76)
    self.text:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    -- A report is one line: Enter sends instead of breaking.
    self.text:SetScript("OnEnterPressed", function()
        self:send()
    end)
    self.hint = Theme.text(frame, "meta", colors.secondary)
    self.hint:SetPoint("TOPLEFT", PAD, -(top + 104))
    self.hint:SetPoint("RIGHT", -PAD, 0)
    self.hint:SetHeight(34)
    self.hint:SetJustifyV("TOP")
    self.hint:SetWordWrap(true)
    frame:SetHeight(top + 104 + 38 + 32 + PAD)
    self.primary = Theme.actionButton(frame, "primary", L.reportSend, 130, function()
        self:send()
    end, 32)
    self.primary:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.cancel = Theme.actionButton(frame, "secondary", L.reportCancel, 100, function()
        frame:Hide()
    end, 32)
    self.cancel:SetPoint("RIGHT", self.primary, "LEFT", -8, 0)
    frame:SetScript("OnHide", function()
        self.text:ClearFocus()
    end)
    return self
end

function Form:say(text, strong)
    Theme.setText(self.hint, text)
    self.hint:SetTextColor(unpack(strong and colors.goldTitle or colors.secondary))
end

-- What goes with the text is said before it is sent.
function Form:explain()
    local parts, context = {}, self.context
    if addon.DataReports.reasons[self.reason] == "place" and context.where then
        parts[#parts + 1] = L.reportSendsPlace:format(context.where)
    end
    if context.npc > 0 and context.name then
        parts[#parts + 1] = L.reportSendsTarget:format(addon.GameNames.npc(context.name))
    end
    local waiting = self.waiting and self.waiting() or 0
    if waiting > 0 then
        parts[#parts + 1] = (waiting == 1 and L.reportWaitingOne or L.reportWaiting):format(
            waiting,
            addon.administratorName or L.reportAdministrator
        )
    end
    self:say(table.concat(parts, " "))
end

function Form:choose(index)
    self.reason = index
    Theme.selectChoice(self.reasons, index)
    self:explain()
    self.text:SetFocus()
end

--- Opens the form on what a page shows: `label` names it, `context` is
--- DataReports.context with the place in words.
function Form:open(page, subject, label, context)
    self.shown = (self.shown or 0) + 1
    self.page, self.subject, self.context, self.reason = page, subject, context, nil
    self.sent = nil
    Theme.setText(self.about, label)
    Theme.selectChoice(self.reasons, nil)
    self.text:SetText("")
    self.primary:SetEnabled(true)
    self:explain()
    self.frame:Show()
end

function Form:send()
    if self.sent then
        return
    end
    if not self.reason then
        self:say(L.reportChoose, true)
        return
    end
    local status = self.submit({
        page = self.page,
        subject = self.subject,
        reason = addon.DataReports.reasons[self.reason],
        text = self.text:GetText(),
    }, self.context)
    self:say(L[status]:format(addon.administratorName or L.reportAdministrator), true)
    if status ~= "reportSaved" and status ~= "reportKept" then
        return
    end
    self.sent = true
    self.primary:SetEnabled(false)
    self.text:ClearFocus()
    local shown = self.shown
    C_Timer.After(CLOSE_AFTER, function()
        if self.shown == shown then
            self.frame:Hide()
        end
    end)
end

-- The text to copy ----------------------------------------------------------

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
    self.well, self.text, self.scroll = well(frame, 0, true)
    self.well:SetPoint("TOPLEFT", PAD, -(HEADER + 52))
    self.well:SetPoint("BOTTOMRIGHT", -PAD, PAD + 42)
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
    self.text:SetFocus()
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
