local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local View = {}
View.__index = View
addon.ReleaseView = View

local function label(parent, left, top, font, color)
    local text = Theme.label(parent, font, color)
    text:SetPoint("TOPLEFT", left, top)
    return text
end

function View.new(core, frame, heading, dashboardMenu, onGuidamiPreference)
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    panel:SetPoint("BOTTOMRIGHT", -22, 22)
    local self = setmetatable({ core = core, pane = panel }, View)
    local installed = Theme.plate(panel)
    installed:SetPoint("TOPLEFT")
    installed:SetPoint("TOPRIGHT")
    installed:SetHeight(31)
    local emblem = Theme.icon(installed, "options", 19, Theme.colors.sky)
    emblem:SetPoint("LEFT", 10, 0)
    self.summary = label(installed, 37, -8, "GameFontHighlight", Theme.colors.text)
    self.preference = Widgets.checkbox(panel, L.releaseShowChanges, 310, function(checked)
        core.settings.hideReleaseNotes = not checked
    end)
    self.preference:SetPoint("TOPLEFT", 0, -42)
    local layout = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    local guidamiOffset = addon.debugBuild and core.settings and 30 or 0
    if guidamiOffset > 0 then
        self.guidamiPreference = Widgets.checkbox(panel, L.guidamiPreference, 310, function(checked)
            core.settings.guidamiEnabled = not not checked
            onGuidamiPreference(core.settings.guidamiEnabled)
        end)
        self.guidamiPreference:SetPoint("TOPLEFT", 0, -72)
    end
    layout:SetPoint("TOPLEFT", 0, -72 - guidamiOffset)
    layout:SetSize(182, 24)
    layout:SetDefaultText(L.dashboardLayout)
    layout:SetSelectionText(function()
        return L.dashboardLayout
    end)
    layout:SetupMenu(function(_, menu)
        if core:ready() then
            dashboardMenu(menu)
        end
    end)
    self.layout = layout
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -106 - guidamiOffset)
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    local body = label(child, 0, 0, "GameFontHighlight")
    body:SetPoint("TOPRIGHT")
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    body:SetSpacing(4)
    local function arrange(_, width)
        if width > 1 then
            child:SetWidth(width)
            child:SetHeight(math.max(1, body:GetStringHeight() + 8))
        end
    end
    scroll:HookScript("OnSizeChanged", arrange)
    self.scroll, self.body, self.arrange = scroll, body, arrange
    return self
end

function View:refresh(notes)
    local core, release = self.core, self.core.release
    Theme.setText(
        self.summary,
        L.releaseInstalled:format(
            release.current.text,
            release.mode == "D" and L.releaseDebug or L.releaseOperational
        )
    )
    self.preference:SetShown(core.settings ~= nil)
    self.preference:SetChecked(core.settings and core.settings.hideReleaseNotes ~= true)
    if self.guidamiPreference then
        self.guidamiPreference:SetChecked(core.settings.guidamiEnabled ~= false)
    end
    self.layout:SetShown(core:ready())
    local privileged = release:canInspect()
    local now = core.platform:time() or 0
    if self.lastNotes == notes and self.privileged == privileged and now < (self.nextRead or 0) then
        return
    end
    self.lastNotes, self.privileged, self.nextRead = notes, privileged, now + 5
    local lines = {}
    if notes then
        lines[#lines + 1] = L.releaseWhatsNew
        for _, line in ipairs(notes) do
            lines[#lines + 1] = "• " .. line
        end
    end
    local reports = privileged and release:debugReports()
    if reports then
        if notes then
            lines[#lines + 1] = ""
        end
        lines[#lines + 1] = L.releaseDebugReports
        if #reports == 0 then
            lines[#lines + 1] = L.releaseDebugNone
        end
        for _, row in ipairs(reports) do
            lines[#lines + 1] = L.releaseDebugPlayer:format(Widgets.display(row.name), row.version)
        end
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
    self.arrange(self.scroll, self.scroll:GetWidth() or 0)
end
