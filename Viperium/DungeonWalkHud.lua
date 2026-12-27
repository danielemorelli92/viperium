local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.dungeonWalk
local Walk, Guide, Diagram = addon.DungeonWalk, addon.DungeonGuide, addon.DungeonGuideDiagram
-- The window that follows the group in a dungeon: the step, where to go, the
-- map with the room the player is in and, near a boss, its strategy. During a
-- fight only the abilities stay. It presents DungeonWalk and never acts.
local Hud = {}
Hud.__index = Hud
addon.DungeonWalkHud = Hud

local WIDTH, HEADER, PAD, FACE, ROW = 320, 26, 10, 38, 26
local ABILITIES = 4

function Hud.new(ui)
    return setmetatable({ ui = ui, core = ui.core, room = "" }, Hud)
end

-- The character's private data; without it the run lasts until the reload.
function Hud:record()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    self.loose = self.loose or {}
    return record or self.loose
end

function Hud:saved()
    local record = self:record()
    if type(record.dungeonWalkHud) ~= "table" then
        record.dungeonWalkHud = {}
    end
    return record.dungeonWalkHud
end

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Hud:place()
    local card = self.card
    if card.dragging then
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local saved = self:saved()
    -- By default at the left, under the group's frames.
    local x = (fraction(saved.x) or -0.5) * width
    local top = (fraction(saved.y) or 0.12) * height
    local side = math.max(0, width / 2 - WIDTH / 2 - 16)
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", math.max(-side, math.min(side, x)), top)
end

-- The window ----------------------------------------------------------------

local function button(card, caption, tip, action)
    local control = Theme.button(card, caption, 80, 22, action, true)
    Theme.buttonFont(control, "meta")
    Theme.styleButton(control, "secondary", true)
    control:SetScript("OnEnter", function(owner)
        Theme.showTooltip(owner, tip)
    end)
    control:SetScript("OnLeave", Theme.hideTooltip)
    return control
end

local function buildHeader(self, card)
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:RegisterForDrag("LeftButton")
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    header:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, texts.move)
    end)
    header:SetScript("OnLeave", Theme.hideTooltip)
    local badge = Theme.icon(header, "dungeon", 14, colors.goldTitle)
    badge:SetPoint("LEFT", 8, 0)
    card.close = Theme.iconButton(header, "close", texts.close, 20, function()
        self:dismiss()
    end)
    card.close:SetPoint("RIGHT", -4, 0)
    card.collapse = Theme.iconButton(header, "down", texts.collapse, 20, function()
        local saved = self:saved()
        saved.collapsed = not saved.collapsed or nil
        self:refresh()
    end)
    card.collapse:SetPoint("RIGHT", card.close, "LEFT", -2, 0)
    card.count = Theme.text(header, "meta", colors.text)
    card.count:SetPoint("RIGHT", card.collapse, "LEFT", -6, 0)
    card.heading = Theme.text(header, "panel", colors.goldTitle)
    card.heading:SetPoint("LEFT", badge, "RIGHT", 6, 0)
    card.heading:SetPoint("RIGHT", card.count, "LEFT", -6, 0)
    card.heading:SetWordWrap(false)
    card.bar = Theme.progress(card, 3, colors.success)
    card.bar:SetPoint("TOPLEFT", 1, -(HEADER + 1))
    local function finishDrag()
        if not card.dragging then
            return
        end
        card:StopMovingOrSizing()
        card.dragging = false
        local x = card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local top, width, height = card:GetTop(), UIParent:GetWidth(), UIParent:GetHeight()
        if x and cx and top and width > 0 and height > 0 then
            local saved = self:saved()
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
            saved.y = math.max(-0.5, math.min(0.5, (top - cy) / height))
        end
        self:place()
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    card:SetScript("OnHide", finishDrag)
end

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    Theme.solid(card)
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetWidth(WIDTH)
    Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.94 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(card, colors.frame)
    buildHeader(self, card)
    card.kind = Theme.text(card, "label", colors.goldTitle)
    -- In the green of the ring around the same room on the map.
    card.room = Theme.text(card, "meta", colors.successText)
    card.room:SetJustifyH("RIGHT")
    card.room:SetWordWrap(false)
    card.face = addon.BossPortrait.new(card, FACE)
    card.title = Theme.text(card, "body", colors.goldBright)
    card.title:SetWordWrap(false)
    card.way = Theme.text(card, "body", colors.text)
    card.way:SetWordWrap(true)
    card.map = Diagram.new(card)
    card.summary = Theme.text(card, "body", colors.text)
    card.summary:SetWordWrap(true)
    card.role = Theme.text(card, "meta", colors.text)
    card.role:SetWordWrap(true)
    card.aside = Theme.text(card, "meta", colors.secondary)
    card.aside:SetWordWrap(true)
    card.asideTag = Theme.text(card, "label", colors.sky)
    Theme.setText(card.asideTag, texts.aside)
    card.divider = Theme.rectangle(card, colors.divider, "ARTWORK")
    card.divider:SetHeight(1)
    card.abilities, card.ticks = {}, {}
    card.back = button(card, texts.back, texts.backTip, function()
        self:back()
    end)
    card.guide = button(card, texts.guide, texts.guideTip, function()
        self:openGuide()
    end)
    card.done = button(card, texts.done, texts.doneTip, function()
        self:finish()
    end)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:SetScript("OnEvent", function()
        self:place()
    end)
    card:Hide()
    self.card = card
    return card
end

local function abilityRow(card, index)
    local row = card.abilities[index]
    if not row then
        row = CreateFrame("Frame", nil, card)
        row:SetHeight(ROW)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT")
        row.chip = Theme.chip(row, "grey")
        row.chip:SetPoint("RIGHT")
        row.name = Theme.text(row, "meta", colors.text)
        row.name:SetPoint("LEFT", 28, 0)
        row.name:SetPoint("RIGHT", row.chip, "LEFT", -6, 0)
        row.name:SetWordWrap(false)
        row:SetScript("OnEnter", function(control)
            Theme.showTooltip(control, control.title, control.advice)
        end)
        row:SetScript("OnLeave", Theme.hideTooltip)
        card.abilities[index] = row
    end
    return row
end

-- A boss that only the player can tick.
local function tickRow(self, index)
    local card = self.card
    local row = card.ticks[index]
    if not row then
        row = Theme.surface(card, function(control)
            self:tick(control.boss)
        end)
        row:SetHeight(24)
        row.edge:Hide()
        row.lip:Hide()
        row.edges = Theme.outline(row, colors.divider)
        row.mark = Theme.icon(row, "check", 14, colors.successText)
        row.mark:SetPoint("LEFT", 6, 0)
        row.ring = Theme.icon(row, "ring", 14, colors.gold)
        row.ring:SetPoint("LEFT", 6, 0)
        row.name = Theme.text(row, "meta", colors.text)
        row.name:SetPoint("LEFT", 26, 0)
        row.name:SetPoint("RIGHT", -4, 0)
        row.name:SetWordWrap(false)
        row:HookScript("OnEnter", function(control)
            Theme.showTooltip(control, control.dead and texts.untick or texts.tick)
        end)
        row:HookScript("OnLeave", Theme.hideTooltip)
        card.ticks[index] = row
    end
    return row
end

-- What it shows --------------------------------------------------------------

function Hud:now()
    return self.core.platform:serverTime() or 0
end

function Hud:group(creature)
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups(self.key).groups) do
        if group.id == creature then
            return group
        end
    end
end

-- The map of a level: the room in green, the boss of the step with a gold
-- ring, the dead ones faded.
function Hud:drawMap(plan, y)
    local step, map = plan.step, self.card.map
    local level = Walk.data(self.key).levels[step.level]
    local shapes, tokens, tied = {}, {}, {}
    local here = level.rooms[self.room]
    for _, shape in ipairs(level.shapes) do
        shapes[#shapes + 1] = shape
    end
    if here then
        shapes[#shapes + 1] = { "ring", here[1], here[2], here[3], here[4], "safe" }
    end
    local wanted = {}
    for _, boss in ipairs(step.bosses) do
        wanted[boss[1]] = not self.run.done[boss[1]]
    end
    for _, token in ipairs(level.tokens) do
        if wanted[token[1]] then
            shapes[#shapes + 1] = { "ring", token[2], token[3], 82, 82, "gold" }
        end
        tokens[#tokens + 1] = token
        tied[token[1]] = token.with
    end
    local height = map:set(
        self.core.platform,
        { ground = level.ground, height = level.height, shapes = shapes, tokens = tokens },
        WIDTH - 2 * PAD,
        nil,
        function(id)
            return self:group(id)
        end
    )
    for _, pool in pairs(map.pools) do
        for _, token in ipairs(pool) do
            local id = token.group and (tied[token.group.id] or token.group.id)
            token:SetAlpha(id and self.run.done[id] and 0.3 or 1)
        end
    end
    map.pane:ClearAllPoints()
    map.pane:SetPoint("TOPLEFT", PAD, -y)
    map.pane:Show()
    return height + 8
end

function Hud:roleText(boss)
    local api = self.core.platform.api
    local role = self.core.platform:read(api.UnitGroupRolesAssigned, "player")
    for index, row in ipairs({
        { "tank", "TANK" },
        { "healer", "HEALER" },
        { "damage", "DAMAGER" },
    }) do
        if role == row[2] then
            local text = boss.roles[row[1]] or L.dungeonGuidePlans[boss.plan][index + 1]
            return L.dungeonGuideRoleNames[row[1]] .. ": " .. text, Theme.roleColors[role]
        end
    end
end

-- A wrapped text below what is there already; returns the space it takes.
local function write(region, text, y, left)
    Theme.setText(region, text)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", left or PAD, -y)
    region:SetWidth(WIDTH - PAD - (left or PAD))
    region:Show()
    return math.max(14, math.ceil(region:GetStringHeight() or 0))
end

function Hud:strategy(boss, y, fighting)
    local card, guide = self.card, Guide.boss(self.key, boss[1])
    if not guide then
        return y
    end
    if not fighting then
        y = y + write(card.summary, guide.summary, y) + 8
    end
    for index = 1, math.min(ABILITIES, #guide.abilities) do
        local ability, row = guide.abilities[index], abilityRow(card, index)
        local name, icon = Guide.spell(self.core.platform, ability)
        row.title, row.advice = Widgets.display(name), ability.advice
        Theme.setText(row.name, row.title)
        if icon then
            row.icon:SetTexture(icon)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon:SetVertexColor(1, 1, 1, 1)
        else
            Diagram.glyph(row.icon, ability.action, colors.goldTitle)
        end
        Theme.setChip(row.chip, Guide.actions[ability.action], L.dungeonGuideActions[ability.action])
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, -y)
        row:SetWidth(WIDTH - 2 * PAD)
        row:Show()
        y = y + ROW
    end
    y = y + 4
    local role, color = self:roleText(guide)
    if role then
        card.role:SetTextColor(unpack(color))
        y = y + write(card.role, role, y) + 8
    end
    return y
end

function Hud:list(step, y)
    local width = (WIDTH - 2 * PAD - 12) / 3
    for index, boss in ipairs(step.bosses) do
        local row, dead = tickRow(self, index), self.run.done[boss[1]] ~= nil
        local column = (index - 1) % 3
        row.boss, row.dead = boss, dead
        row.mark:SetShown(dead)
        row.ring:SetShown(not dead)
        Theme.setText(row.name, boss.name)
        row.name:SetTextColor(unpack(dead and colors.muted or colors.text))
        row:SetWidth(width)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD + column * (width + 6), -(y + math.floor((index - 1) / 3) * 30))
        row:Show()
    end
    return y + math.ceil(#step.bosses / 3) * 30 + 4
end

local function hideAll(card)
    for _, region in ipairs({
        card.face,
        card.way,
        card.map.pane,
        card.summary,
        card.role,
        card.aside,
        card.asideTag,
        card.divider,
        card.back,
        card.guide,
        card.done,
    }) do
        region:Hide()
    end
    for _, list in ipairs({ card.abilities, card.ticks }) do
        for _, row in ipairs(list) do
            row:Hide()
        end
    end
end

local function placeButtons(y, shown)
    local width = (WIDTH - 2 * PAD - 6 * (#shown - 1)) / #shown
    for index, control in ipairs(shown) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", PAD + (index - 1) * (width + 6), -y)
        control:SetWidth(width)
        control:Show()
    end
    return y + 22
end

function Hud:refresh()
    if not self.run then
        return
    end
    local card = self.card or build(self)
    local plan, collapsed = Walk.plan(self.run, self.room), self:saved().collapsed == true
    self.plan = plan
    hideAll(card)
    card.collapse.tooltip = collapsed and texts.expand or texts.collapse
    if card.collapse.icon then
        card.collapse.icon:SetRotation(collapsed and 0 or math.pi)
    end
    Theme.setText(card.heading, Widgets.display(addon.DungeonCatalogue.name(self.core.platform, self.key)))
    Theme.setText(card.count, ("%d/%d"):format(plan.done, plan.total))
    Theme.setProgress(card.bar, plan.total > 0 and plan.done / plan.total or 0, WIDTH - 2)

    local step, fight = plan.step, self.fight
    local boss = fight or plan.boss
    local group = boss and self:group(boss[1])
    local strategy = step and (fight ~= nil or plan.strategy)
    local y = HEADER + 12
    if collapsed then
        -- One line: the name of the boss in a fight or on arrival, else the way.
        local line = not step and texts.overTitle
            or fight == nil and plan.way
            or group and group.name
            or step.title
        y = y + write(card.way, line, y) + PAD
        card.kind:Hide()
        card.room:Hide()
        card.title:Hide()
        return self:settle(y)
    end
    local kind = not step and texts.over
        or fight and texts.fight
        or step.list and plan.arrived and texts.kill
        or plan.way and texts.go
        or texts.here
    write(card.kind, kind, y)
    card.kind:SetWidth(130)
    card.kind:SetTextColor(unpack(fight and colors.danger or colors.goldTitle))
    Theme.setText(card.room, self.room)
    card.room:ClearAllPoints()
    card.room:SetPoint("TOPRIGHT", -PAD, -y)
    card.room:SetWidth(WIDTH - 2 * PAD - 134)
    card.room:Show()
    y = y + 18
    local face = strategy and group
    if face then
        card.face:Show()
        card.face:ClearAllPoints()
        card.face:SetPoint("TOPLEFT", PAD, -y)
        addon.BossPortrait.set(card.face, self.core.platform, group)
        card.face.badge:Hide()
    end
    local title = not step and texts.overTitle or face and Widgets.display(group.name) or step.title
    write(card.title, title, y + (face and 11 or 0), face and PAD + FACE + 8 or PAD)
    y = y + (face and FACE + 8 or 20)
    if not step then
        y = y + write(card.way, texts.overText, y) + 10
    elseif not fight then
        if plan.way then
            y = y + write(card.way, plan.way, y) + 8
        end
        if step.list then
            y = self:list(step, y)
        end
        y = y + self:drawMap(plan, y)
    end
    if strategy then
        y = self:strategy(boss, y, fight ~= nil)
    end
    if not fight and #plan.asides > 0 then
        card.divider:ClearAllPoints()
        card.divider:SetPoint("TOPLEFT", PAD, -y)
        card.divider:SetPoint("TOPRIGHT", -PAD, -y)
        card.divider:Show()
        y = y + 8
        write(card.asideTag, texts.aside, y)
        y = y + 16
        y = y + write(card.aside, plan.asides[1].aside, y) + 8
    end
    if not fight then
        local shown = {}
        if next(self.run.done) then
            shown[1] = card.back
            Theme.setText(card.back.label, step and texts.back or texts.again)
        end
        if step then
            shown[#shown + 1] = card.guide
            shown[#shown + 1] = card.done
        end
        y = placeButtons(y, shown) + PAD
    end
    self:settle(y)
end

function Hud:settle(height)
    local card = self.card
    card:SetHeight(height)
    card.title:SetShown(self:saved().collapsed ~= true)
    self:place()
    card:Show()
end

-- What happens ---------------------------------------------------------------

--- The group is in a room of a dungeon; the window opens if it has a walk.
function Hud:arrive(key, room)
    if not Walk.data(key) then
        self:leave()
        return
    end
    local entered = self.key ~= key
    if entered then
        self.key, self.dismissed, self.fight = key, nil, nil
        addon.BossPortrait.stock(self.core, key)
    end
    self.room = room or ""
    self.run = Walk.run(self:record(), key, self:now())
    local plan = Walk.plan(self.run, self.room)
    Walk.note(self.run, self.room, plan.step and plan.step.id)
    if not self.dismissed then
        self:refresh()
    end
end

function Hud:leave()
    self.key, self.run, self.fight, self.room = nil, nil, nil, ""
    if self.card then
        self.card:Hide()
    end
end

--- Reads the dungeon and the room; called when the client says they changed.
function Hud:look()
    local platform = self.core.platform
    self.pending = not self.core:ready() or nil
    local key = not self.pending and addon.DungeonLootModel.current(platform)
    if not Walk.data(key) then
        if self.key and not self.trial then
            self:leave()
        end
        return
    end
    self.trial = nil
    local room = platform:read(platform.api.GetSubZoneText)
    self:arrive(key, type(room) == "string" and room or "")
end

--- Opens it by hand: from the guide, outside the dungeon too.
function Hud:open(key)
    self:look()
    if self.key ~= key then
        self.trial = true
        self:arrive(key, "")
    end
    self.dismissed = nil
    self:refresh()
end

function Hud:dismiss()
    if self.trial then
        self.trial = nil
        self:leave()
        return
    end
    self.dismissed = true
    self.card:Hide()
end

function Hud:update()
    self.run.at = self:now()
    if not self.dismissed then
        self:refresh()
    end
end

function Hud:pulled(id, name)
    if not self.run or self.trial then
        return
    end
    local step, boss = Walk.encounter(self.key, id, name)
    if step then
        Walk.pull(self.run, id, name, self:now())
        self.fight = boss
        self:update()
    end
end

function Hud:ended(id, name, won)
    if not self.run or self.trial then
        return
    end
    local step, boss = Walk.encounter(self.key, id, name)
    self.fight = nil
    if step and won then
        Walk.kill(self.run, step, boss[1], self:now())
    end
    self:update()
end

--- LOOT_OPENED: the body of a boss proves that it is dead. It is the only sign
--- of those that are not an encounter for the client.
function Hud:looted()
    local platform = self.core.platform
    if not self.run or self.trial then
        return
    end
    local slots, found = platform:read(platform.api.GetNumLootItems), false
    for slot = 1, addon.isInteger(slots, 1, 24) and slots or 0 do
        local source = addon.GatheringSource.read(platform, slot)
        local step, boss = Walk.of(self.key, source and source.kind == "Creature" and source.entry)
        if step and not self.run.done[boss[1]] then
            Walk.kill(self.run, step, boss[1], self:now())
            found = true
        end
    end
    if found then
        self:update()
    end
end

function Hud:tick(boss)
    local done = self.run.done
    done[boss[1]] = not done[boss[1]] and self:now() or nil
    self:update()
end

function Hud:finish()
    local step = self.plan.step
    if step then
        for _, boss in ipairs(step.bosses) do
            Walk.kill(self.run, step, boss[1], self:now())
        end
        self:update()
    end
end

--- Reopens the last step that is over; at the end it starts from the top.
function Hud:back()
    if not self.plan.step then
        self.run.done = {}
    else
        local last, at
        for _, step in ipairs(Walk.data(self.key).steps) do
            if Walk.finished(self.run, step) then
                local latest = 0
                for _, boss in ipairs(step.bosses) do
                    latest = math.max(latest, self.run.done[boss[1]])
                end
                if not at or latest >= at then
                    last, at = step, latest
                end
            end
        end
        for _, boss in ipairs((last or self.plan.step).bosses) do
            self.run.done[boss[1]] = nil
        end
    end
    self:update()
end

function Hud:openGuide()
    local boss = self.plan.boss
    self.ui:navigate("dungeonGuide", nil, { key = self.key, group = boss and self:group(boss[1]) })
    if not self.ui.frame:IsShown() then
        self.ui:show()
    end
end
