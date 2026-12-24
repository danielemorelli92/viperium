local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local View = {}
addon.SuspendedView = View

local width = 420

--- The only window of a version that the owner suspended.
function View.new(reason)
    local frame = CreateFrame("Frame", "ViperiumSuspended", UIParent)
    frame:SetFrameStrata("DIALOG")
    Theme.solid(frame)
    frame:SetPoint("CENTER")
    Theme.rectangle(frame, colors.window):SetAllPoints()
    Theme.outline(frame, colors.frame, 2)
    local lines = { L.suspendedText }
    if reason ~= "" then
        lines[#lines + 1] = L.suspendedReason:format(addon.Widgets.display(reason))
    end
    lines[#lines + 1] = L.suspendedReload
    local title = Theme.text(frame, "panel", colors.goldTitle)
    title:SetPoint("TOPLEFT", 20, -18)
    title:SetText(L.suspendedTitle:format(addon.version))
    local text = Theme.text(frame, "body", colors.text)
    text:SetPoint("TOPLEFT", 20, -46)
    text:SetWidth(width - 40)
    text:SetWordWrap(true)
    text:SetSpacing(3)
    text:SetText(table.concat(lines, "\n\n"))
    local close = Theme.actionButton(frame, "secondary", L.suspendedClose, 110, function()
        frame:Hide()
    end, 32)
    close:SetPoint("BOTTOMRIGHT", -20, 18)
    frame:SetSize(width, math.max(60, math.ceil(text:GetStringHeight() or 60)) + 46 + 14 + 32 + 18)
    return frame
end
