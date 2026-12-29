local _, addon = ...
-- Obiettivi › Raid e gilda, who is missing from the raid: a block for each role,
-- with a square for every place, full or still free.
local L, Theme = addon.L, addon.Theme
local colors, roleColors = Theme.colors, Theme.roleColors
local Event = addon.CalendarEvent
local Seats = {}
Seats.__index = Seats
addon.GoalsSeats = Seats

local headHeight, inset, blockGap = 30, 14, 14
-- A block: its words, then lines of squares.
local boxesTop, boxSize, boxStep = 44, 14, 19

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

function Seats.new(parent)
    local self = setmetatable({ frame = CreateFrame("Frame", nil, parent), blocks = {} }, Seats)
    self.title = line(self.frame, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT")
    for index, role in ipairs(Event.roles) do
        local block = CreateFrame("Frame", nil, self.frame)
        Theme.rectangle(block, colors.surface):SetAllPoints()
        block.edges = Theme.outline(block, colors.divider)
        block.role, block.boxes = role, {}
        block.name = line(block, "bar", roleColors[role])
        block.name:SetPoint("TOPLEFT", inset, -11)
        block.name:SetText(L.calendarComingRoles[role])
        block.count = line(block, "body", colors.text)
        block.state = line(block, "body", colors.muted)
        block.state:SetPoint("TOPRIGHT", -inset, -12)
        self.blocks[index] = block
    end
    return self
end

--- Shows a squad (Squads:team), or nothing without one.
function Seats:draw(team)
    self.frame:SetShown(team ~= nil)
    if not team then
        return
    end
    local reserved = 0
    for _, block in ipairs(self.blocks) do
        local quota, count = team.quotas[block.role], team.roles[block.role]
        reserved = reserved + quota
        block.lack = math.max(0, quota - count)
        block.taken, block.places = count, math.max(quota, count)
        Theme.setText(block.count, quota > 0 and L.goalsOf:format(count, quota) or tostring(count))
        Theme.setText(
            block.state,
            quota == 0 and ""
                or block.lack == 0 and L.goalsSeatsFull
                or block.lack == 1 and L.goalsSeatsOne
                or L.goalsSeatsMissing:format(block.lack)
        )
        block.state:SetTextColor(unpack(block.lack > 0 and colors.goldTitle or colors.muted))
        Theme.setOutline(block.edges, block.lack > 0 and colors.gold or colors.divider)
    end
    -- Without places kept for a role nobody is missing: it tells who comes.
    Theme.setText(self.title, reserved > 0 and L.goalsMissing or L.calendarComing)
end

local function placeBoxes(block, width)
    local across = math.max(1, math.floor((width - 2 * inset + boxStep - boxSize) / boxStep))
    for place = 1, math.max(block.places, #block.boxes) do
        local box = block.boxes[place]
        if not box then
            box = Theme.swatch(block, roleColors[block.role], boxSize)
            block.boxes[place] = box
        end
        box:SetShown(place <= block.places)
        if place <= block.places then
            local column, row = (place - 1) % across, math.floor((place - 1) / across)
            Theme.setSwatch(box, roleColors[block.role], place > block.taken)
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", inset + column * boxStep, -boxesTop - row * boxStep)
        end
    end
    return math.max(1, math.ceil(block.places / across))
end

--- Lays the blocks out in `width`, side by side when there is room; the height
--- they take.
function Seats:arrange(width)
    local wide = width >= 560
    local each = wide and math.floor((width - 2 * blockGap) / 3) or width
    -- Where a block has no room for the words, the count itself is in gold.
    local tight, lines = each < 250, 0
    for _, block in ipairs(self.blocks) do
        lines = math.max(lines, placeBoxes(block, each))
        block.state:SetShown(not tight)
        block.count:ClearAllPoints()
        if tight then
            block.count:SetPoint("TOPRIGHT", -inset, -12)
        else
            block.count:SetPoint("LEFT", block.name, "RIGHT", 10, 0)
        end
        block.count:SetTextColor(unpack(tight and block.lack > 0 and colors.goldTitle or colors.text))
    end
    local height = boxesTop + lines * boxStep + inset - (boxStep - boxSize)
    for index, block in ipairs(self.blocks) do
        block:SetSize(each, height)
        block:ClearAllPoints()
        if wide then
            block:SetPoint("TOPLEFT", (index - 1) * (each + blockGap), -headHeight)
        else
            block:SetPoint("TOPLEFT", 0, -headHeight - (index - 1) * (height + blockGap))
        end
    end
    local total = headHeight + (wide and height or 3 * height + 2 * blockGap)
    self.frame:SetSize(width, total)
    return total
end
