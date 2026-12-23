local _, addon = ...
local Theme = addon.Theme
local L = addon.L
local colors = Theme.colors
local View = {}
View.__index = View
addon.LoadingView = View

-- Pulses the placeholder bars while a message is shown.
local function pulse(self)
    self.pane:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = (self.elapsed + elapsed) % 1.2
        local phase = math.floor(self.elapsed / 0.4) + 1
        if phase ~= self.phase then
            self.phase = phase
            for index, line in ipairs(self.lines) do
                line:SetAlpha(index == phase and 0.95 or 0.4)
            end
        end
    end)
end

-- An inline placeholder for a list that is still being read: a panel with
-- one status line and three pulsing bars.
function View.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local panel = Theme.plate(pane)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("TOPRIGHT")
    panel:SetHeight(108)
    local icon = Theme.icon(panel, "activities", 20, colors.gold)
    icon:SetPoint("TOPLEFT", 12, -10)
    local text = Theme.text(panel, "body", colors.secondary)
    text:SetPoint("TOPLEFT", 40, -13)
    text:SetPoint("TOPRIGHT", -12, -13)
    text:SetWordWrap(false)
    local lines = {}
    for index = 1, 3 do
        local line = Theme.rectangle(panel, colors.dividerStrong, "ARTWORK")
        line:SetPoint("TOPLEFT", 14, -42 - (index - 1) * 18)
        line:SetPoint("TOPRIGHT", -18 - (index - 1) * 60, -42 - (index - 1) * 18)
        line:SetHeight(8)
        lines[index] = line
    end
    local self = setmetatable({ pane = pane, text = text, elapsed = 0, lines = lines }, View)
    pane:Hide()
    return self
end

function View:set(message, steps, title)
    if self.steps then
        self:setSteps(steps)
        if message then
            Theme.setText(self.text, title or message)
        end
    end
    if self.message == message then
        return
    end
    self.message = message
    if not message then
        self.pane:SetScript("OnUpdate", nil)
        self.pane:Hide()
        return
    end
    self.elapsed, self.phase = 0, nil
    if not self.steps then
        Theme.setText(self.text, message)
        pulse(self)
    end
    self.pane:Show()
end

-- The loading screen of the mockup: the emblem, the guild name, a progress
-- bar and a short checklist. Steps are { label = text, state = "done" |
-- "active" | "todo" | "partial" | "skipped" } (the login preload has seven).
-- `onEnter`, when given, adds the "Entra subito" button under the list: it
-- leaves the screen while the preload goes on (3.2.4).
local stepCount, barWidth = 7, 380
function View.screen(parent, onEnter)
    local pane = CreateFrame("Frame", nil, parent)
    local column = CreateFrame("Frame", nil, pane)
    column:SetSize(barWidth, 112 + 14 + 26 + 24 + 8 + 18 + stepCount * 26 + (onEnter and 46 or 0))
    column:SetPoint("CENTER", 0, 10)
    local emblem = column:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(112, 112)
    emblem:SetPoint("TOP")
    emblem:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    local name = Theme.text(column, "page", colors.goldTitle)
    name:SetPoint("TOP", emblem, "BOTTOM", 0, -14)
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    local track = Theme.rectangle(column, colors.divider, "ARTWORK")
    track:SetPoint("TOP", name, "BOTTOM", 0, -24)
    track:SetSize(barWidth, 8)
    local edges = CreateFrame("Frame", nil, column)
    edges:SetAllPoints(track)
    Theme.outline(edges, colors.panelEdge)
    local fill = column:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    fill:SetHeight(6)
    Theme.gradient(fill, colors.gold, colors.goldBright)
    local rows = {}
    for index = 1, stepCount do
        local row = CreateFrame("Frame", nil, column)
        row:SetSize(barWidth, 22)
        row:SetPoint("TOP", track, "BOTTOM", 0, -18 - (index - 1) * 26)
        -- A check box: a check when done, an ellipsis while reading.
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(22, 22)
        box:SetPoint("LEFT", 60, 0)
        Theme.rectangle(box, colors.well):SetAllPoints()
        box.edges = Theme.outline(box, colors.panelEdge)
        local check = Theme.icon(box, "check", 14, colors.successText)
        check:SetPoint("CENTER")
        local mark = Theme.text(box, "meta", colors.goldTitle)
        mark:SetPoint("CENTER", 0, 2)
        mark:SetJustifyH("CENTER")
        local caption = Theme.text(row, "body", colors.text)
        caption:SetPoint("LEFT", box, "RIGHT", 10, 0)
        caption:SetPoint("RIGHT")
        caption:SetWordWrap(false)
        row.box, row.check, row.mark, row.caption = box, check, mark, caption
        rows[index] = row
    end
    -- Steps over out of the total and the step under way, right of the bar.
    local progress = Theme.text(column, "meta", colors.secondary)
    progress:SetPoint("BOTTOMRIGHT", track, "TOPRIGHT", 0, 4)
    progress:SetJustifyH("RIGHT")
    progress:SetWordWrap(false)
    local enter
    if onEnter then
        enter = Theme.button(column, L.preloadEnterNow, 160, 30, onEnter, true)
        Theme.styleButton(enter, "secondary")
        enter:SetPoint("TOP", rows[stepCount], "BOTTOM", 0, -16)
    end
    local self = setmetatable({
        pane = pane,
        text = name,
        elapsed = 0,
        lines = {},
        steps = rows,
        fill = fill,
        progress = progress,
        enter = enter,
    }, View)
    pane:Hide()
    return self
end

--- The progress caption of the screen: steps over, the total and the label
--- of the step under way.
function View:setProgress(done, total, label)
    if not self.progress then
        return
    end
    local text = ""
    if total and total > 0 then
        text = label and L.preloadProgress:format(done, total, label)
            or L.preloadProgressCount:format(done, total)
    end
    Theme.setText(self.progress, text)
end

local marks = {
    done = { "", "success", "successText" },
    active = { "…", "goldTitle", "goldTitle" },
    todo = { "", "panelEdge", "muted" },
    -- Over without all of its data (it keeps loading on the page).
    partial = { "!", "goldTitle", "secondary" },
    skipped = { "–", "panelEdge", "muted" },
}
local finished = { done = 1, partial = 1, skipped = 1, active = 0.5 }
function View:setSteps(steps)
    steps = steps or {}
    local done = 0
    for index, row in ipairs(self.steps) do
        local step = steps[index]
        row:SetShown(step ~= nil)
        if step then
            local style = marks[step.state] or marks.todo
            row.check:SetShown(step.state == "done")
            Theme.setText(row.mark, style[1])
            Theme.setOutline(row.box.edges, colors[style[2]])
            Theme.setText(row.caption, step.label)
            row.caption:SetTextColor(unpack(colors[style[3]]))
            done = done + (finished[step.state] or 0)
        end
    end
    local share = #steps > 0 and done / #steps or 0
    self.fill:SetWidth(math.max(1, math.floor((barWidth - 2) * share)))
    self.fill:SetShown(share > 0)
end
