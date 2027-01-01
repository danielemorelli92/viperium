local _, addon = ...
-- The tooltip of the addon's own texts. Those of the items stay on the
-- GameTooltip of the client.
local Theme = addon.Theme
local hex, colors = Theme.hex, Theme.colors

-- The rounded border of the client's tooltips in the colors of the addon; false
-- where the client has no such frame. The client paints it anew when shown.
local function roundedTooltip(tip)
    local slice = tip.NineSlice
    if not slice or not slice.SetCenterColor or not slice.SetBorderColor or not tip.HookScript then
        return false
    end
    local fill, edge = hex("#0E1411", 0.96), colors.frame
    local function paint()
        slice:SetCenterColor(unpack(fill))
        slice:SetBorderColor(edge[1], edge[2], edge[3], 1)
    end
    paint()
    tip:HookScript("OnShow", paint)
    return true
end

-- The same colors on a square frame, for a client without that border.
local function squareTooltip(tip)
    if tip.NineSlice and tip.NineSlice.SetAlpha then
        tip.NineSlice:SetAlpha(0)
    end
    local function clearBackdrop()
        if tip.SetBackdropColor then
            tip:SetBackdropColor(0, 0, 0, 0)
            tip:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
    clearBackdrop()
    if tip.HookScript then
        tip:HookScript("OnShow", clearBackdrop)
    end
    local fill = tip:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(unpack(hex("#0E1411", 0.96)))
    Theme.outline(tip, colors.frame, 1, 0, "BORDER")
end

--- The addon's own tooltip for its texts (item tooltips stay on the real
--- GameTooltip): a dark well with a rounded gold frame. Falls back to
--- GameTooltip where the client cannot create one.
function Theme.tooltip()
    if Theme.ownTooltip == nil then
        local ok, tip = pcall(CreateFrame, "GameTooltip", "ViperiumTooltip", UIParent, "GameTooltipTemplate")
        if ok and type(tip) == "table" and type(tip.SetOwner) == "function" and tip.CreateTexture then
            if not roundedTooltip(tip) then
                squareTooltip(tip)
            end
            Theme.ownTooltip = tip
        else
            Theme.ownTooltip = false
        end
    end
    return Theme.ownTooltip or _G.GameTooltip
end

--- `lines` holds sentences and { name, value } rows, as a click and what it
--- does; a sentence alone will do.
function Theme.showTooltip(owner, title, lines, anchor)
    local tip = Theme.tooltip()
    if not tip or not title then
        return
    end
    if type(lines) == "string" then
        lines = { lines }
    end
    tip:SetOwner(owner, anchor or "ANCHOR_TOP")
    tip:SetText(title, colors.goldTitle[1], colors.goldTitle[2], colors.goldTitle[3])
    if type(tip.AddLine) == "function" then
        local text, gold = colors.text, colors.gold
        for _, line in ipairs(lines or {}) do
            if type(line) == "string" then
                tip:AddLine(line, text[1], text[2], text[3], true)
            elseif type(tip.AddDoubleLine) == "function" then
                tip:AddDoubleLine(line[1], line[2], gold[1], gold[2], gold[3], text[1], text[2], text[3])
            else
                tip:AddLine(line[1] .. ": " .. line[2], text[1], text[2], text[3], true)
            end
        end
    end
    tip:Show()
end

function Theme.hideTooltip()
    local tip = Theme.ownTooltip or _G.GameTooltip
    if tip then
        tip:Hide()
    end
end

-- The words of each control and why it is off, by control.
local hints = setmetatable({}, { __mode = "k" })
local reasons = setmetatable({}, { __mode = "k" })

local function showHint(control)
    local hint = hints[control]
    local title, lines = hint.title, hint.lines
    if type(title) == "function" then
        title, lines = title(control)
    end
    local reason = reasons[control]
    if reason then
        title, lines = title or control:GetText(), { reason }
    end
    Theme.showTooltip(control, title, lines)
end

--- Adds a handler to a script of a control, after the one it may have.
function Theme.listen(control, event, handler)
    if control.GetScript and control:GetScript(event) then
        control:HookScript(event, handler)
    else
        control:SetScript(event, handler)
    end
end

--- Shows a tooltip while the pointer is on a control; called again, it changes
--- the words. `title` can be a function of the control that returns the title
--- and the lines, or nothing when there is nothing to say.
function Theme.hint(control, title, lines)
    if not hints[control] then
        Theme.listen(control, "OnEnter", showHint)
        Theme.listen(control, "OnLeave", Theme.hideTooltip)
    end
    hints[control] = { title = title, lines = lines }
end

--- Why a button is off, or nothing.
function Theme.whyOff(control)
    return reasons[control]
end

--- Why a button is off, shown in place of its hint; nothing takes it away.
function Theme.offReason(control, reason)
    reasons[control] = reason
    if reason then
        if not hints[control] then
            Theme.hint(control)
        end
        -- The game says nothing of a button that is off unless asked to.
        control:SetMotionScriptsWhileDisabled(true)
    end
end
