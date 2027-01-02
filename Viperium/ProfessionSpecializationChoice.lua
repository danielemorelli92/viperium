local _, addon = ...
-- The first moment of the chapter "Specializzazione": the paths of a profession
-- side by side, whom each is for, what it makes, what is left to do for it and
-- what it ties to, and the button that opens its guide. The choice is only
-- about the guide: the one of the game is made with the last quest.
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local Card, Spec = addon.PictureCard, addon.Specializations
local colors = Theme.colors
local T = L.specialization
local Names = addon.GameNames

local Choice = {}
Choice.__index = Choice
addon.ProfessionSpecializationChoice = Choice

local gap, pad, pictureHeight, widest, tightest = 12, 14, 96, 480, 290
local iconSize, iconGap, iconLimit, factHeight = 34, 6, 12, 20

--- `act` = { choose(key), back(), change(key) }.
function Choice.new(parent, core, act)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:Hide()
    local self = setmetatable({ frame = frame, core = core, act = act, columns = {} }, Choice)
    self.title = Theme.text(frame, "bar", colors.goldTitle)
    self.lead = Theme.text(frame, "body", colors.secondary)
    self.lead:SetWordWrap(true)
    self.lead:SetSpacing(3)
    self.back = Theme.actionButton(frame, "secondary", T.backToGuide, 170, function()
        act.back()
    end, 30)
    -- B of the joystick goes back to the guide too.
    self.back.leadsBack = "link"
    return self
end

-- The followed path and the advised one before the others: with more than a row
-- of columns they are in sight at once.
local function inOrder(view)
    local first, others = {}, {}
    for _, key in ipairs(view.keys) do
        local ahead = key == view.following or not view.following and view.advised[key] ~= nil
        table.insert(ahead and first or others, key)
    end
    for _, key in ipairs(others) do
        first[#first + 1] = key
    end
    return first
end

local function text(parent, style, color)
    local region = Theme.text(parent, style, color)
    region:SetWordWrap(true)
    region:SetSpacing(2)
    return region
end

local function newColumn(self)
    local box = CreateFrame("Frame", nil, self.frame)
    Theme.roundBox(box, colors.surface, colors.divider)
    local column = { box = box, icons = {}, facts = {} }
    column.picture = Card.new(box, self.core.platform, function()
        column.press()
    end)
    column.picture:SetPoint("TOPLEFT", 0, 0)
    column.edges = Theme.roundLine(box, colors.goldBright)
    column.whom = text(box, "body", colors.text)
    column.makes = Theme.blockTitle(box, T.creates)
    column.cost = Theme.blockTitle(box, T.toGet)
    column.gold = Theme.actionButton(box, "primary", "", 100, function()
        column.press()
    end, 34)
    column.plain = Theme.actionButton(box, "secondary", "", 100, function()
        column.press()
    end, 34)
    return column
end

-- A line "name: value" of what is left to do.
local function fact(column, index, row, y, width)
    local line = column.facts[index]
    if not line then
        line =
            { name = Theme.text(column.box, "body", colors.railText), value = Theme.text(column.box, "body") }
        line.value:SetJustifyH("RIGHT")
        column.facts[index] = line
    end
    line.name:SetShown(row ~= nil)
    line.value:SetShown(row ~= nil)
    if row then
        Theme.setText(line.name, row[1])
        Theme.setText(line.value, row[2])
        line.value:SetTextColor(unpack(row[3] and colors.successText or colors.text))
        line.name:ClearAllPoints()
        line.name:SetPoint("TOPLEFT", pad, -y)
        line.value:ClearAllPoints()
        line.value:SetPoint("TOPRIGHT", column.box, "TOPLEFT", pad + width, -y)
    end
end

local function drawIcons(column, products, y, width)
    local across = math.max(1, math.floor((width + iconGap) / (iconSize + iconGap)))
    local count = math.min(#products, iconLimit)
    for index = 1, math.max(count, #column.icons) do
        local id, icon = index <= count and products[index] or nil, column.icons[index]
        if id and not icon then
            icon = Theme.itemSlot(column.box, iconSize)
            column.icons[index] = icon
        end
        icon:SetShown(id ~= nil)
        if id then
            Theme.setItemSlot(icon, id)
            icon:ClearAllPoints()
            icon:SetPoint(
                "TOPLEFT",
                pad + (index - 1) % across * (iconSize + iconGap),
                -y - math.floor((index - 1) / across) * (iconSize + iconGap)
            )
        end
    end
    return math.ceil(count / across) * (iconSize + iconGap)
end

-- The parts of a column down to what it ties to; the height they reach.
local function fill(column, guide, width, view)
    local key, path = guide.key, guide.path
    local reason = view.advised[key]
    local inner = width - 2 * pad
    column.box:SetWidth(width)
    column.picture:SetSize(width, pictureHeight)
    local kind, tone = view.standing(guide)
    Card.set(column.picture, {
        kind = kind,
        tone = tone,
        title = guide.name,
        info = T.paths[key],
        subject = { file = Art.specializationPicture(key, path.profession) },
    })
    for _, line in pairs(column.edges) do
        line:SetShown(reason ~= nil)
    end
    local y = pictureHeight + 10
    local function put(region, value, space)
        Theme.setText(region, value)
        region:SetWidth(inner)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", pad, -y)
        y = y + math.ceil(region:GetStringHeight() or 16) + space
    end
    put(column.whom, Names.prose(reason and T.reasons[reason] or T.suits[key]), 12)
    return y, inner
end

--- Draws the choice from `top`. `view` = { keys, advised, following, standing };
--- the height reached.
function Choice:draw(view, width, top)
    local keys = view.keys
    self.frame:Show()
    local changing = view.following ~= nil
    Theme.setText(self.title, changing and T.changeTitle or T.chooseTitle)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 0, -top - 8)
    self.back:SetShown(changing)
    self.back:ClearAllPoints()
    self.back:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", width, -top - 3)
    Theme.setText(
        self.lead,
        Names.prose(T.chooseText .. "\n" .. (T.ties[keys[1]] or T.ties[view.profession]))
    )
    self.lead:SetWidth(width)
    self.lead:ClearAllPoints()
    self.lead:SetPoint("TOPLEFT", 0, -top - 38)
    top = top + 38 + math.ceil(self.lead:GetStringHeight() or 16) + 14

    local across = math.max(1, math.min(#keys, math.floor((width + gap) / (tightest + gap))))
    local wide = math.min(widest, math.floor((width - (across - 1) * gap) / across))
    keys = across < #keys and inOrder(view) or keys
    -- X of the joystick presses the golden button of the column it stands on.
    local joystick = addon.GameWindows.gamepad(self.core.platform)
    self.begin = nil
    for index = 1, math.max(#keys, #self.columns) do
        local key = keys[index]
        if key and not self.columns[index] then
            self.columns[index] = newColumn(self)
        end
        self.columns[index].box:SetShown(key ~= nil)
    end
    for first = 1, #keys, across do
        -- The parts of a row stand at the same height in every column.
        local heads, icons, facts, guides = 0, 0, 0, {}
        local last = math.min(#keys, first + across - 1)
        for index = first, last do
            local guide = Spec.read(self.core, keys[index])
            guides[index] = guide
            heads = math.max(heads, (fill(self.columns[index], guide, wide, view)))
        end
        local inner = wide - 2 * pad
        for index = first, last do
            local column, guide = self.columns[index], guides[index]
            column.makes:ClearAllPoints()
            column.makes:SetPoint("TOPLEFT", pad, -heads)
            icons = math.max(icons, drawIcons(column, guide.path.products, heads + 24, inner))
        end
        local y = heads + 24 + icons + 10
        for index = first, last do
            local column, guide = self.columns[index], guides[index]
            column.cost:ClearAllPoints()
            column.cost:SetPoint("TOPLEFT", pad, -y)
            local rows = Spec.costs(self.core, guide)
            for line = 1, math.max(#rows, #column.facts) do
                fact(column, line, rows[line], y + 26 + (line - 1) * factHeight, inner)
            end
            facts = math.max(facts, 26 + #rows * factHeight)
        end
        y = y + facts + 10
        for index = first, last do
            local column, guide, key = self.columns[index], guides[index], keys[index]
            local mine = key == view.following
            column.press = function()
                if mine then
                    self.act.back()
                else
                    self.act.choose(key)
                end
            end
            local gold = joystick or mine or not changing and view.advised[key] ~= nil
            if mine or not changing and view.advised[key] or not self.begin then
                self.begin = column.picture
            end
            for control, shown in pairs({ [column.gold] = gold, [column.plain] = not gold }) do
                control:SetShown(shown)
                control:SetWidth(inner)
                control:ClearAllPoints()
                control:SetPoint("TOPLEFT", pad, -y)
                Theme.setText(
                    control.label,
                    mine and T.backToGuide or guide.state == "closed" and T.howToChange or T.choose
                )
            end
            column.box:SetHeight(y + 34 + pad)
            column.box:ClearAllPoints()
            column.box:SetPoint("TOPLEFT", (index - first) * (wide + gap), -top)
        end
        top = top + y + 34 + pad + gap
    end
    return top
end
