local _, addon = ...
local Theme, Parts = addon.Theme, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- One thing and what can be done with it, on the whole screen: what it is at the
-- top, what there is to know on the left, which scrolls, and on the right the
-- answers, all there at once. X presses the golden one; what takes something back
-- is left to «Altro». The page of an event and that of a search are made so.
--
-- actions = a list of, from the top: { title = text }, { text = text }, { roles =
-- mask, pick = fn(mask) } for more than one role, { choices = { caption }, at =
-- index, pick = fn(index) } for one, and the buttons, { caption, run, gold, chosen,
-- off = why not, share, key }, two with a `share` of the line being side by side.
-- The `key` tells apart those with the same caption.
local Card = {}
Card.__index = Card
addon.PadCard = Card

local share, between, height, gap, padding = 0.36, 30, 50, 11, 24

-- The controls of the answers, each kind in a pool of its own.
local makers = {}

function makers.title(panel)
    return line(panel, "padHead", colors.goldTitle)
end

function makers.text(panel)
    local text = line(panel, "padNote", colors.secondary)
    text:SetWordWrap(true)
    text:SetSpacing(3)
    return text
end

function makers.roles(panel)
    local holder
    holder = addon.GroupParts.roleChoice(panel, height, function(mask)
        holder.pick(mask)
    end)
    for _, control in ipairs(holder.roles) do
        Theme.font(control.label, "padNote")
        control.inSight = true
    end
    return holder
end

function makers.choices(panel)
    local holder
    holder = Theme.choices(panel, { "", "", "" }, function(index)
        holder.pick(index)
    end, true, height)
    for _, control in ipairs(holder.buttons) do
        Theme.buttonFont(control, "padBody")
        control.inSight = true
    end
    holder.inSight = true
    return holder
end

function makers.button(panel, self)
    local control = Theme.actionButton(panel, "secondary", "", 100, function(button)
        self:press(button, button.action[2])
    end, height)
    Theme.buttonFont(control, "padBody")
    control.inSight = true
    return control
end

local function take(self, kind)
    local pool = self.pools[kind] or { used = 0 }
    self.pools[kind] = pool
    pool.used = pool.used + 1
    pool[pool.used] = pool[pool.used] or makers[kind](self.panel, self)
    pool[pool.used]:Show()
    return pool[pool.used]
end

local function written(region, text, width)
    region:SetWidth(width)
    Theme.setText(region, text)
    return math.ceil(region:GetStringHeight() or 18)
end

local function writeButton(self, action, x, y, width)
    local control
    if action.gold and not action.off then
        -- The only one with the picture of X, which presses it from anywhere.
        control = self.gold
        self.onGold = action[2]
        Parts.write(self.core.platform, control, action[1])
        control.label.fit = nil
        Theme.fitText(control.label, action[1], "padHead", width - Parts.picture - 46)
    else
        control = take(self, "button")
        control.action = action
        control:SetText(action[1])
        Theme.buttonFont(control, Theme.fitText(control.label, action[1], "padBody", width - 16))
        Theme.allow(control, not action.off, action.off)
        -- Last: the font brings its own color, also to the words of one that is off.
        Theme.styleButton(control, action.chosen and "chosen" or "secondary", true)
    end
    -- The choice stays on the same answer, whatever button it is written on.
    control.entry = action.key or action[1]
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", x, -y)
    control:SetWidth(width)
    self.placed[#self.placed + 1] = { control = control, x = x, y = y }
end

-- Runs what a button does. The answers are written again, each maybe on another
-- button: the choice stays at the place that was pressed.
function Card:press(button, run)
    local from
    for _, place in ipairs(self.placed) do
        from = place.control == button and place or from
    end
    self.left = button.entry
    run()
    -- Nothing else was opened from here.
    self.left = not self.pane:IsVisible() and self.left or nil
    local best, least
    for _, place in ipairs(from and self.pane:IsVisible() and self.placed or {}) do
        local away = math.abs(place.x - from.x) + math.abs(place.y - from.y)
        if not least or away < least then
            best, least = place.control, away
        end
    end
    -- Another page that was opened has its own.
    self.root.begin = best or self.root.begin
end

-- Writes the answers from the top of the panel.
local function writeActions(self, actions, width)
    local y, side = padding - 4, nil
    self.placed = {}
    for _, action in ipairs(actions) do
        if side and not action.share then
            y, side = y + height + gap, nil
        end
        if action.title then
            local title = take(self, "title")
            title:SetPoint("TOPLEFT", padding, -y)
            y = y + written(title, action.title, width) + 8
        elseif action.text then
            local text = take(self, "text")
            text:SetPoint("TOPLEFT", padding, -y)
            y = y + written(text, action.text, width) + 12
        elseif action.roles then
            local holder = take(self, "roles")
            holder.pick = action.pick
            holder:SetPoint("TOPLEFT", padding, -y)
            holder:SetWidth(width)
            holder:set(action.roles)
            y = y + height + 14
        elseif action.choices then
            local holder = take(self, "choices")
            holder.pick = action.pick
            for index, control in ipairs(holder.buttons) do
                control:SetText(action.choices[index])
                Theme.setText(control.label, action.choices[index])
            end
            holder:SetPoint("TOPLEFT", padding, -y)
            Theme.fillChoices(holder, width)
            Theme.selectChoice(holder, action.at)
            y = y + height + 14
        else
            -- Those with a `share` of the line stand side by side.
            local room = action.share and math.floor((width - gap) * action.share) or width
            writeButton(self, action, padding + (side or 0), y, room)
            if action.share and not side then
                side = room + gap
            else
                y, side = y + height + gap, nil
            end
        end
    end
end

--- Draws the page: data = { title, text, subject, chapters, chapter, actions } with
--- what PadFacts.lua writes.
function Card:draw(data)
    local sheet = self.sheet
    sheet:measure()
    if not sheet.width then
        return
    end
    local top = sheet:head({ title = data.title, text = data.text, subject = data.subject })
    sheet.chapters:set(data.chapters or {}, data.chapter)
    sheet:place(top)
    local side = math.floor(sheet.width * share)
    sheet.scroll:SetPoint("BOTTOMRIGHT", 6 - side - between, 12)
    local width = sheet.width - side - between
    sheet:sized(width, self.facts:write(data, 0, 0, width, math.huge))
    for _, pool in pairs(self.pools) do
        pool.used = 0
    end
    self.gold:Hide()
    self.panel:SetPoint("TOPLEFT", sheet.pane, "TOPRIGHT", -side, -top)
    writeActions(self, data.actions, side - 2 * padding)
    for _, pool in pairs(self.pools) do
        for index = pool.used + 1, #pool do
            pool[index]:Hide()
        end
    end
end

--- Another thing begins from its top, with the choice on the golden button, or on
--- the first one. Back from what a button opened, the choice is on that button.
function Card:begin()
    self.sheet:top()
    local begin = self.gold:IsShown() and self.gold or self.placed[1] and self.placed[1].control
    for _, place in ipairs(self.left and self.placed or {}) do
        begin = place.control.entry == self.left and place.control or begin
    end
    self.root.begin, self.left = begin, nil
end

--- `parent` holds the page, which begins under `heading` of the window `frame`.
function Card.new(core, parent, frame, heading, onChapter)
    local self = setmetatable({ core = core, root = frame, pools = {}, placed = {} }, Card)
    local sheet = addon.PadSheet.new(core, parent, heading, onChapter or function() end, function()
        return false
    end)
    self.sheet, self.pane = sheet, sheet.pane
    sheet.pane:SetPoint("BOTTOMRIGHT")
    -- The picture begins at the top of the screen, behind the whole page.
    sheet.art:SetFrameLevel((frame:GetFrameLevel() or 1) + 1)
    sheet.art:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, addon.GamepadStage.top)
    -- What is written here is as large as the rest of the page.
    sheet.zoom = 1
    sheet.content:SetScale(1)
    sheet.content:SetPoint("TOPLEFT", 6, 0)
    self.facts = addon.PadFacts.new(sheet.content)
    -- The golden button is among the answers, not that of the corner.
    sheet:answer(nil)
    local panel = CreateFrame("Frame", nil, sheet.pane)
    panel:SetPoint("BOTTOMRIGHT", 0, 12)
    Theme.roundGround(panel, colors.surface)
    self.panel = panel
    self.gold = Parts.signed(panel, "primary", "PAD3", function()
        self:press(self.gold, self.onGold)
    end)
    self.gold.inSight = true
    return self
end
