local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Guide = Theme.colors, addon.ClassGuide
-- A rotation that plays by itself: the abilities run on a belt towards the
-- moment they are used, with the resource, the points and the effects on the
-- enemy as they would be. The client plays no video or GIF in an addon, and
-- this weighs nothing: the icons are the client's, the timing is computed
-- (ClassGuide.timeline). It moves only while it is on screen.
local Player = {}
Player.__index = Player
addon.RotationPlayer = Player

local beltHeight, iconSize, nowAt = 64, 42, 86
local perSecond = 46
-- Slower than the game, to have the time to read.
local speed = 0.6
local controlsHeight, effectHeight = 40, 24

local resourceColors = {
    energy = Theme.hex("#D9B93A"),
    rage = Theme.hex("#C2412F"),
}
local effectColors = { Theme.hex("#B5503C"), Theme.hex("#C98A3A"), Theme.hex("#5E8FA8") }

function Player.new(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ pane = pane, icons = {}, dots = {}, effects = {}, time = 0 }, Player)
    Theme.rectangle(pane, colors.surface):SetAllPoints()
    Theme.outline(pane, colors.divider)
    self.belt = CreateFrame("Frame", nil, pane)
    self.belt:SetPoint("TOPLEFT", 1, -1)
    self.belt:SetPoint("TOPRIGHT", -1, -1)
    self.belt:SetHeight(beltHeight)
    if self.belt.SetClipsChildren then
        self.belt:SetClipsChildren(true)
    end
    Theme.rectangle(self.belt, colors.well):SetAllPoints()
    local now = Theme.rectangle(self.belt, colors.goldBright, "BORDER")
    now:SetSize(iconSize + 8, iconSize + 8)
    now:SetPoint("CENTER", self.belt, "LEFT", nowAt, 0)
    local hole = Theme.rectangle(self.belt, colors.well, "ARTWORK")
    hole:SetSize(iconSize + 4, iconSize + 4)
    hole:SetPoint("CENTER", now)
    self.name = Theme.text(pane, "body", colors.goldTitle)
    self.name:SetPoint("TOPLEFT", 14, -beltHeight - 10)
    self.name:SetPoint("RIGHT", -14, 0)
    self.name:SetWordWrap(false)
    self.note = Theme.text(pane, "body", colors.text)
    self.note:SetPoint("TOPLEFT", 14, -beltHeight - 29)
    self.note:SetWordWrap(true)
    self.bar = Theme.progress(pane, 14)
    self.amount = Theme.text(self.bar, "label", colors.text, "OVERLAY")
    self.amount:SetPoint("CENTER")
    self.resourceName = Theme.text(pane, "meta", colors.secondary)
    self.pointsName = Theme.text(pane, "meta", colors.secondary)
    self.previous = Theme.actionButton(pane, "secondary", L.classGuidePrevious, 104, function()
        self:step(-1)
    end, 26)
    self.previous:SetPoint("BOTTOMLEFT", 14, 8)
    self.play = Theme.actionButton(pane, "secondary", L.classGuidePause, 84, function()
        self:setPaused(not self.paused)
    end, 26)
    self.play:SetPoint("LEFT", self.previous, "RIGHT", 8, 0)
    self.next = Theme.actionButton(pane, "secondary", L.classGuideNext, 104, function()
        self:step(1)
    end, 26)
    self.next:SetPoint("LEFT", self.play, "RIGHT", 8, 0)
    pane:SetScript("OnUpdate", function(_, elapsed)
        if self.rotation and not self.paused then
            -- A long pause of the client does not skip steps.
            self:show(self.time + math.min(elapsed, 0.1) * speed)
        end
    end)
    return self
end

function Player:setPaused(paused)
    self.paused = paused
    Theme.setText(self.play.label, paused and L.classGuidePlay or L.classGuidePause)
end

--- Goes to the ability before or after the current one and stops there.
function Player:step(direction)
    local index = Guide.moment(self.rotation, self.events, self.time) + direction
    index = index < 1 and #self.events or index > #self.events and 1 or index
    self:setPaused(true)
    self:show(self.events[index].lands)
end

function Player:icon(index)
    local icon = self.icons[index]
    if not icon then
        icon = CreateFrame("Frame", nil, self.belt)
        icon:SetSize(iconSize, iconSize)
        icon.texture = icon:CreateTexture(nil, "ARTWORK")
        icon.texture:SetAllPoints()
        icon.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        self.icons[index] = icon
    end
    return icon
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
    self.pointsName:SetPoint("TOPLEFT", 14, -y)
    Theme.setText(self.pointsName, L.classGuidePoints[points.name])
    return y + effectHeight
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
    self.looks = {}
    for key, spell in pairs(rotation.spells) do
        local name, texture = Guide.spell(platform, spell[1])
        self.looks[key] = { name = name, texture = texture }
    end
    -- Room for the longest note, so nothing jumps while it plays.
    self.note:SetWidth(width - 28)
    local tallest = 0
    for _, event in ipairs(self.events) do
        Theme.setText(self.note, event.note)
        tallest = math.max(tallest, math.ceil(self.note:GetStringHeight() or 0))
    end
    local y = beltHeight + 29 + tallest + 14
    self.meter = width - 172
    self.bar:SetShown(rotation.resource ~= nil)
    self.resourceName:SetShown(rotation.resource ~= nil)
    if rotation.resource then
        self.resourceName:ClearAllPoints()
        self.resourceName:SetPoint("TOPLEFT", 14, -y)
        Theme.setText(self.resourceName, L.classGuideResources[rotation.resource])
        self.bar:ClearAllPoints()
        self.bar:SetPoint("TOPLEFT", 158, -y)
        self.bar:SetWidth(self.meter)
        y = y + effectHeight
    end
    y = self:layoutPoints(y)
    for index = 1, math.max(#self.effects, #rotation.track) do
        local row, key = self:effect(index), rotation.track[index]
        row:SetShown(key ~= nil)
        if key then
            row.key = key
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 14, -y)
            row:SetWidth(width - 28)
            row.icon:SetTexture(self.looks[key].texture)
            Theme.setText(row.name, self.looks[key].name)
            row.bar:SetWidth(self.meter - 40)
            y = y + effectHeight
        end
    end
    self.height = y + controlsHeight
    self.pane:SetSize(width, self.height)
    self.shown = nil
    if restart then
        self.time = 0
        self:setPaused(false)
    end
    self:show(self.time)
    return self.height
end

-- The name and the note change only with the ability.
function Player:caption(index)
    if self.shown == index then
        return
    end
    self.shown = index
    local event = self.events[index]
    local name = self.looks[event.key].name
    Theme.setText(self.name, event.free and L.classGuideFree:format(name) or name)
    Theme.setText(self.note, event.note)
end

--- Draws the moment `time` of the rotation, starting again after the end.
function Player:show(time)
    if time >= self.length then
        time = 0
    end
    self.time = time
    local rotation, events = self.rotation, self.events
    local index, resource, points, effects = Guide.moment(rotation, events, time)
    self:caption(math.max(1, index))
    local used = 0
    for position, event in ipairs(events) do
        -- An ability waits in the frame until it lands.
        local distance = time < event.at and event.at - time
            or time <= event.lands and 0
            or event.lands - time
        local x = nowAt + distance * perSecond
        -- The icons fade at the ends of the belt.
        local edge = math.min(1, (x - iconSize / 2) / 30, (self.width - iconSize / 2 - x) / 30)
        if edge > 0 then
            used = used + 1
            local icon = self:icon(used)
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", self.belt, "LEFT", x, 0)
            icon.texture:SetTexture(self.looks[event.key].texture)
            icon:SetAlpha(
                distance < 0 and math.max(0, 0.6 + distance * 0.4) or position == index and 1 or 0.85
            )
            icon:Show()
        end
    end
    for position = used + 1, #self.icons do
        self.icons[position]:Hide()
    end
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
            self.meter - 40,
            effectColors[position]
        )
        local text = left > 0 and L.classGuideSeconds:format(math.ceil(left)) or "–"
        if left > 0 and rotation.spells[key].stacks then
            text = L.classGuideStacks:format(text, effect.stacks)
        end
        Theme.setText(row.left, text)
        row.icon:SetAlpha(left > 0 and 1 or 0.4)
    end
end
