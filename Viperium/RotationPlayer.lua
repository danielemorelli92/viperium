local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Guide = Theme.colors, addon.ClassGuide
-- A rotation that plays by itself, one ability at a time. On top the phases
-- of the fight, then every ability in order: a click on either goes there.
-- Below, the ability of the moment with what to know, the next one, and the
-- resource, the points and the effects as they would be. The client plays no
-- video or GIF in an addon, and this weighs nothing: the icons are the
-- client's, the timing is computed (ClassGuide.timeline). It moves only
-- while it is on screen.
local Player = {}
Player.__index = Player
addon.RotationPlayer = Player

local margin = 14
local phaseHeight, stripIcon, largeIcon, nextIcon = 28, 34, 60, 38
local effectHeight, controlsHeight = 24, 40
local controlWidth, againWidth = 84, 104
-- Each ability stays for the time its note takes to read.
local charactersPerSecond, leastSeconds = 20, 2.6

local resourceColors = {
    energy = Theme.hex("#D9B93A"),
    rage = Theme.hex("#C2412F"),
}
local effectColors = { Theme.hex("#B5503C"), Theme.hex("#C98A3A"), Theme.hex("#5E8FA8") }

-- An icon of the client in a frame.
local function picture(parent, size)
    local icon = CreateFrame("Button", nil, parent)
    icon:SetSize(size, size)
    icon.edge = Theme.rectangle(icon, colors.frame, "BORDER")
    icon.edge:SetPoint("TOPLEFT", -2, 2)
    icon.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetAllPoints()
    icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return icon
end

function Player.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local self = setmetatable(
        { pane = pane, tabs = {}, icons = {}, dots = {}, effects = {}, phase = 0, time = 0 },
        Player
    )
    Theme.rectangle(pane, colors.surface):SetAllPoints()
    Theme.outline(pane, colors.divider)
    self.ground = Theme.rectangle(pane, colors.well, "BORDER")
    self.ground:SetPoint("TOPLEFT", 1, -1)
    self.ground:SetPoint("TOPRIGHT", -1, -1)
    self.bracket = Theme.rectangle(pane, colors.gold, "ARTWORK")
    self.bracket:SetHeight(2)
    self.progress = Theme.rectangle(pane, colors.goldBright, "OVERLAY")
    self.progress:SetHeight(4)
    self.large = picture(pane, largeIcon)
    self.large:EnableMouse(false)
    self.large.edge:SetColorTexture(unpack(colors.goldBright))
    self.name = Theme.text(pane, "panel", colors.goldBright)
    self.name:SetWordWrap(false)
    self.note = Theme.text(pane, "body", colors.text)
    self.note:SetWordWrap(true)
    self.following = picture(pane, nextIcon)
    self.following:SetScript("OnClick", function()
        self:step(1)
    end)
    self.followingName = Theme.text(pane, "meta", colors.secondary)
    self.followingName:SetWordWrap(false)
    self.bar = Theme.progress(pane, 14)
    self.amount = Theme.text(self.bar, "label", colors.text, "OVERLAY")
    self.amount:SetPoint("CENTER")
    self.resourceName = Theme.text(pane, "meta", colors.secondary)
    self.pointsName = Theme.text(pane, "meta", colors.secondary)
    self.previous = Theme.actionButton(pane, "secondary", L.classGuidePrevious, controlWidth, function()
        self:step(-1)
    end, 26)
    self.play = Theme.actionButton(pane, "primary", L.classGuidePause, controlWidth, function()
        self:setPaused(not self.paused)
    end, 26)
    self.play:SetPoint("LEFT", self.previous, "RIGHT", 6, 0)
    self.next = Theme.actionButton(pane, "secondary", L.classGuideNext, controlWidth, function()
        self:step(1)
    end, 26)
    self.next:SetPoint("LEFT", self.play, "RIGHT", 6, 0)
    self.again = Theme.actionButton(pane, "secondary", L.classGuideAgain, againWidth, function()
        self:openPhase(self.phase)
    end, 26)
    self.again:SetPoint("LEFT", self.next, "RIGHT", 6, 0)
    pane:SetScript("OnUpdate", function(_, elapsed)
        if self.rotation and not self.paused then
            -- A long pause of the client does not skip abilities.
            self:show(self.time + math.min(elapsed, 0.1) * self.speed)
        end
    end)
    return self
end

function Player:setPaused(paused)
    self.paused = paused
    Theme.setText(self.play.label, paused and L.classGuidePlay or L.classGuidePause)
end

--- Goes to an ability and stops there.
function Player:openStep(index)
    self:setPaused(true)
    self:show(self.events[index].lands)
end

--- The ability before or after the current one, round at the ends.
function Player:step(direction)
    self:openStep((self.shown + direction - 1) % #self.events + 1)
end

--- Plays from the first ability of a phase.
function Player:openPhase(index)
    self:setPaused(false)
    self:show(self.events[self.phases[index].first].lands)
end

-- Layout ---------------------------------------------------------------------

function Player:tab(index)
    local tab = self.tabs[index]
    if not tab then
        tab = Theme.surface(self.pane, function()
            self:openPhase(index)
        end)
        tab:SetHeight(phaseHeight)
        tab.edge:Hide()
        tab.lip:Hide()
        tab.edges = Theme.outline(tab, colors.divider)
        tab.label = Theme.text(tab, "meta", colors.secondary)
        tab.label:SetPoint("LEFT", 4, 0)
        tab.label:SetPoint("RIGHT", -4, 0)
        tab.label:SetJustifyH("CENTER")
        tab.label:SetWordWrap(false)
        self.tabs[index] = tab
    end
    return tab
end

-- The phases fill the width, on more rows of about as many when their names
-- need them.
function Player:layoutPhases(y)
    local room, widths = self.width - 2 * margin, {}
    local row, taken = {}, 0
    local function place()
        local x, extra = margin, (room - taken - (#row - 1) * 4) / #row
        for _, index in ipairs(row) do
            local tab = self.tabs[index]
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", x, -y)
            tab:SetWidth(widths[index] + extra)
            x = x + widths[index] + extra + 4
        end
        y = y + phaseHeight + 4
    end
    local total = 0
    for index, phase in ipairs(self.phases) do
        local tab = self:tab(index)
        Theme.setText(tab.label, index .. ". " .. phase.name)
        widths[index] = math.min(room, math.ceil(Theme.textWidth(tab.label, 6)) + 16)
        total = total + widths[index] + 4
    end
    local most = math.ceil(#self.phases / math.ceil((total - 4) / room))
    for index in ipairs(self.phases) do
        local tab = self.tabs[index]
        if #row == most or #row > 0 and taken + widths[index] + #row * 4 > room then
            place()
            row, taken = {}, 0
        end
        row[#row + 1] = index
        taken = taken + widths[index]
        tab:Show()
    end
    place()
    for index = #self.phases + 1, #self.tabs do
        self.tabs[index]:Hide()
    end
    return y
end

-- Every ability in order, with a wider space where a phase ends.
function Player:layoutStrip(y)
    local room, apart = self.width - 2 * margin, 10
    local cell = math.min(48, (room - (#self.phases - 1) * apart) / #self.events)
    local size = math.floor(math.min(stripIcon, cell - 5))
    local x, phase = margin + 2, 0
    for index, event in ipairs(self.events) do
        local icon = self.icons[index]
        if not icon then
            icon = picture(self.pane, size)
            icon:SetScript("OnClick", function()
                self:openStep(index)
            end)
            icon:HookScript("OnEnter", function(control)
                Theme.showTooltip(control, self.looks[self.events[index].key].name)
            end)
            icon:HookScript("OnLeave", Theme.hideTooltip)
            self.icons[index] = icon
        end
        if event.phase then
            phase = phase + 1
            x = index > 1 and x + apart or x
            self.phases[phase].x = x
        end
        self.phases[phase].width = x + size - self.phases[phase].x
        event.x, event.group = x, phase
        icon:SetSize(size, size)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", x, -y)
        icon.texture:SetTexture(self.looks[event.key].texture)
        icon:Show()
        x = x + cell
    end
    for index = #self.events + 1, #self.icons do
        self.icons[index]:Hide()
    end
    self.iconSize, self.lineY = size, y + size + 6
    return y + size + 14
end

-- The ability of the moment and, on the right when there is room, the next.
function Player:layoutNow(y)
    local left = margin + largeIcon + 16
    local aside = self.width >= 520 and 116 or 0
    local width = self.width - left - margin - aside
    self.large:ClearAllPoints()
    self.large:SetPoint("TOPLEFT", margin + 2, -y - 2)
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", left, -y)
    self.name:SetWidth(width)
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", left, -y - 24)
    self.note:SetWidth(width)
    self.following:SetShown(aside > 0)
    self.followingName:SetShown(aside > 0)
    if aside > 0 then
        self.following:ClearAllPoints()
        self.following:SetPoint(
            "TOPRIGHT",
            self.pane,
            "TOPRIGHT",
            -margin - (aside - 16 - nextIcon) / 2,
            -y - 20
        )
        self.followingName:ClearAllPoints()
        self.followingName:SetPoint("TOPRIGHT", self.pane, "TOPRIGHT", -margin, -y)
        self.followingName:SetWidth(aside - 16)
        self.followingName:SetJustifyH("CENTER")
    end
    -- Room for the longest note, so nothing jumps while it plays.
    local tallest = 0
    for _, event in ipairs(self.events) do
        Theme.setText(self.note, event.note)
        tallest = math.max(tallest, math.ceil(self.note:GetStringHeight() or 0))
    end
    return y + math.max(largeIcon + 4, 24 + tallest) + 14
end

function Player:effect(index)
    local row = self.effects[index]
    if not row then
        row = CreateFrame("Frame", nil, self.pane)
        row:SetHeight(18)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT")
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Theme.text(row, "meta", colors.secondary)
        row.name:SetPoint("LEFT", 26, 0)
        row.name:SetWidth(112)
        row.name:SetWordWrap(false)
        row.bar = Theme.progress(row, 10)
        row.bar:SetPoint("LEFT", 144, 0)
        row.left = Theme.text(row, "meta", colors.text)
        row.left:SetPoint("LEFT", row.bar, "RIGHT", 8, 0)
        self.effects[index] = row
    end
    return row
end

function Player:layoutPoints(y)
    local points = self.rotation.points
    self.pointsName:SetShown(points ~= nil)
    for index = 1, math.max(#self.dots, points and points.maximum or 0) do
        local dot = self.dots[index]
        if not dot then
            dot = Theme.disc(self.pane, 14, colors.gold, "ARTWORK", 0)
            self.dots[index] = dot
        end
        dot:ClearAllPoints()
        dot:SetPoint("TOPLEFT", 158 + (index - 1) * 20, -y)
        dot:SetShown(points ~= nil and index <= points.maximum)
    end
    if not points then
        return y
    end
    self.pointsName:SetPoint("TOPLEFT", margin, -y)
    Theme.setText(self.pointsName, L.classGuidePoints[points.name])
    return y + effectHeight
end

function Player:layoutMeters(y)
    local rotation = self.rotation
    self.meter = self.width - 172
    -- Room for "15 s ×5" and "59 min" after the bar.
    self.effectMeter = self.meter - 52
    self.bar:SetShown(rotation.resource ~= nil)
    self.resourceName:SetShown(rotation.resource ~= nil)
    if rotation.resource then
        self.resourceName:ClearAllPoints()
        self.resourceName:SetPoint("TOPLEFT", margin, -y)
        Theme.setText(self.resourceName, L.classGuideResources[rotation.resource])
        self.bar:ClearAllPoints()
        self.bar:SetPoint("TOPLEFT", 158, -y)
        self.bar:SetWidth(self.meter)
        y = y + effectHeight
    end
    self.pointsName:ClearAllPoints()
    y = self:layoutPoints(y)
    for index = 1, math.max(#self.effects, #rotation.track) do
        local row, key = self:effect(index), rotation.track[index]
        row:SetShown(key ~= nil)
        if key then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", margin, -y)
            row:SetWidth(self.width - 2 * margin)
            row.icon:SetTexture(self.looks[key].texture)
            Theme.setText(row.name, self.looks[key].name)
            row.bar:SetWidth(self.effectMeter)
            y = y + effectHeight
        end
    end
    return y
end

--- Starts a rotation on a width; returns the height it takes. The same one
--- on the same width goes on playing.
function Player:set(platform, rotation, width)
    if self.rotation == rotation and self.width == width then
        return self.height
    end
    local restart = self.rotation ~= rotation
    self.rotation, self.width = rotation, width
    self.events, self.length = Guide.timeline(rotation)
    self.phases, self.looks = Guide.phases(self.events), {}
    for key, spell in pairs(rotation.spells) do
        local name, texture = Guide.spell(platform, spell[1])
        self.looks[key] = { name = name, texture = texture }
    end
    local y = self:layoutPhases(margin - 4)
    y = self:layoutStrip(y + 8)
    self.ground:SetHeight(y)
    y = self:layoutNow(y + 12)
    -- The controls stay above the meters, in sight in a small window too.
    self.previous:ClearAllPoints()
    self.previous:SetPoint("TOPLEFT", margin, -y)
    local fit = math.min(1, (width - 2 * margin - 18) / (3 * controlWidth + againWidth))
    for _, control in ipairs({ self.previous, self.play, self.next }) do
        control:SetWidth(math.floor(controlWidth * fit))
    end
    self.again:SetWidth(math.floor(againWidth * fit))
    self.height = self:layoutMeters(y + controlsHeight) + 8
    self.pane:SetSize(width, self.height)
    self.shown = nil
    if restart then
        self.time = 0
        self:setPaused(false)
    end
    self:show(self.time)
    return self.height
end

-- Playing --------------------------------------------------------------------

-- What changes only with the ability: texts, icons and the phase.
function Player:arrive(index)
    if self.shown == index then
        return
    end
    self.shown = index
    local event, following = self.events[index], self.events[index % #self.events + 1]
    local look = self.looks[event.key]
    self.speed = ((index < #self.events and following.lands or self.length) - event.lands)
        / math.max(leastSeconds, #event.note / charactersPerSecond)
    self.large.texture:SetTexture(look.texture)
    Theme.setText(self.name, event.free and L.classGuideFree:format(look.name) or look.name)
    Theme.setText(self.note, event.note)
    self.following.texture:SetTexture(self.looks[following.key].texture)
    Theme.setText(self.followingName, L.classGuideThen)
    for position, icon in ipairs(self.icons) do
        icon:SetAlpha(position < index and 0.4 or position == index and 1 or 0.8)
        icon.edge:SetColorTexture(unpack(position == index and colors.goldBright or colors.divider))
    end
    self.progress:ClearAllPoints()
    self.progress:SetPoint("TOPLEFT", event.x, -self.lineY + 1)
    local phase = self.phases[event.group]
    self.phase = event.group
    self.bracket:ClearAllPoints()
    self.bracket:SetPoint("TOPLEFT", phase.x, -self.lineY)
    self.bracket:SetWidth(phase.width)
    for position, tab in ipairs(self.tabs) do
        local current = position == event.group
        tab.fill:SetColorTexture(unpack(current and colors.selected or colors.surface))
        Theme.setOutline(tab.edges, current and colors.selectedEdge or colors.divider)
        tab.label:SetTextColor(unpack(current and colors.selectedText or colors.secondary))
    end
end

--- Draws the moment `time` of the rotation, starting again after the end.
function Player:show(time)
    local rotation, events = self.rotation, self.events
    if time >= self.length or time < events[1].lands then
        time = events[1].lands
    end
    self.time = time
    local index, resource, points, effects = Guide.moment(rotation, events, time)
    self:arrive(index)
    local from, to = events[index].lands, events[index + 1] and events[index + 1].lands or self.length
    self.progress:SetWidth(math.max(1, self.iconSize * (time - from) / (to - from)))
    if rotation.resource then
        local maximum = rotation.maximum or 100
        Theme.setProgress(self.bar, resource / maximum, self.meter, resourceColors[rotation.resource])
        Theme.setText(self.amount, tostring(math.floor(resource + 0.5)))
    end
    for position = 1, rotation.points and rotation.points.maximum or 0 do
        self.dots[position]:SetVertexColor(unpack(position <= points and colors.goldBright or colors.divider))
    end
    for position, key in ipairs(rotation.track) do
        local row, effect = self.effects[position], effects[key]
        local left = effect and effect.to - time or 0
        Theme.setProgress(
            row.bar,
            left > 0 and left / (effect.to - effect.from) or 0,
            self.effectMeter,
            effectColors[position]
        )
        local text = "–"
        if left > 120 then
            text = L.classGuideMinutes:format(math.floor(left / 60))
        elseif left > 0 then
            text = L.classGuideSeconds:format(math.ceil(left))
        end
        if left > 0 and rotation.spells[key].stacks then
            text = L.classGuideStacks:format(text, effect.stacks)
        end
        Theme.setText(row.left, text)
        row.icon:SetAlpha(left > 0 and 1 or 0.4)
    end
end
