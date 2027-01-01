local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Parts, Road = Theme.colors, addon.WishParts, addon.GearRoad
-- Percorso BIS › Cosa mi manca: the character sheet. Each place says which
-- piece it wants and where it is, or that it has it. In the middle, for the
-- place chosen, what is worn now, the piece before the raids and the one with
-- them, and the steps to get the one chosen.
local View = {}
View.__index = View
addon.BisGearView = View

local columns = {
    {
        "HeadSlot",
        "NeckSlot",
        "ShoulderSlot",
        "BackSlot",
        "ChestSlot",
        "WristSlot",
        "MainHandSlot",
        "SecondaryHandSlot",
        "RangedSlot",
    },
    {
        "HandsSlot",
        "WaistSlot",
        "LegsSlot",
        "FeetSlot",
        "Finger0Slot",
        "Finger1Slot",
        "Trinket0Slot",
        "Trinket1Slot",
    },
}
local cellHeight, cellGap, cellIcon, smallCell = 57, 8, 38, 44
local panelHeight, stepGap, title = 122, 8, 30
local dark = Theme.hex("#10150F")

-- An icon that says whether its piece is there: a green edge and a check, or
-- the picture faded.
local function gear(parent, size)
    local slot = Parts.icon(parent, size)
    slot.tick = CreateFrame("Frame", nil, slot)
    slot.tick:SetSize(18, 18)
    slot.tick:SetPoint("CENTER", slot, "BOTTOMRIGHT", -1, 1)
    Theme.disc(slot.tick, 18, dark, "ARTWORK", 0):SetPoint("CENTER")
    Theme.disc(slot.tick, 15, colors.success, "ARTWORK", 1):SetPoint("CENTER")
    local sign = Theme.icon(slot.tick, "check", 10, dark)
    sign:SetDrawLayer("OVERLAY")
    sign:SetPoint("CENTER")
    function slot.state(_, id, done, faded)
        slot:set(id)
        slot.tick:SetShown(done)
        if done then
            Theme.setOutline(slot.edges, colors.success)
        end
        if slot.itemIcon.SetDesaturated then
            slot.itemIcon:SetDesaturated(faded)
        end
        slot.itemIcon:SetAlpha(faded and 0.5 or 1)
    end
    return slot
end

local function buildCell(self, slot)
    local cell = CreateFrame("Button", nil, self.scroll.content)
    cell.edges = select(2, Theme.roundBox(cell, Parts.ground, colors.panelEdge))
    Theme.roundHover(cell)
    cell.glow = Theme.roundGlow(cell, colors.goldBright)
    cell.icon = gear(cell, cellIcon)
    cell.label = Theme.textLine(cell, "label", colors.muted)
    cell.label:SetPoint("TOPLEFT", 60, -7)
    cell.name = Theme.textLine(cell, "body", colors.text)
    cell.name:SetPoint("TOPLEFT", 60, -20)
    cell.text = Theme.textLine(cell, "meta", colors.secondary)
    cell.text:SetPoint("TOPLEFT", 60, -37)
    local function choose()
        self.slot, self.kind = slot, nil
        self:draw()
    end
    cell:SetScript("OnClick", choose)
    Widgets.setItemClick(cell.icon, choose)
    return cell
end

-- One of the three pieces of the place: worn now, before the raids, with them.
local function buildFace(self, index)
    local face = CreateFrame("Button", nil, self.panel)
    face.label = Theme.textLine(face, "meta", colors.muted)
    face.label:SetPoint("TOP", 0, -10)
    face.icon = gear(face, 42)
    face.icon:SetPoint("TOP", 0, -30)
    face.name = Theme.text(face, "meta", colors.text)
    face.name:SetWordWrap(true)
    face.name:SetMaxLines(2)
    face.name:SetJustifyH("CENTER")
    face.name:SetPoint("TOP", 0, -80)
    face.arrow = Theme.icon(face, "right", 16, colors.gold)
    face.arrow:SetPoint("CENTER", face, "TOPLEFT", 0, -51)
    face.arrow:SetShown(index > 1)
    local function choose()
        if face.kind then
            self.kind = face.kind
            self:draw()
        end
    end
    face:SetScript("OnClick", choose)
    Widgets.setItemClick(face.icon, choose)
    return face
end

local function buildStep(self)
    local step = CreateFrame("Frame", nil, self.scroll.content)
    step.edges = select(2, Theme.roundBox(step, Parts.ground, colors.panelEdge))
    step.glow = Theme.roundGlow(step, colors.success)
    step.badge = Parts.badge(step, 26)
    step.badge:SetPoint("LEFT", 12, 0)
    step.title = Theme.text(step, "body", colors.text)
    step.title:SetWordWrap(true)
    step.title:SetPoint("TOPLEFT", 50, -10)
    step.meta = Theme.text(step, "meta", colors.secondary)
    step.meta:SetWordWrap(true)
    step.meta:SetPoint("TOPLEFT", step.title, "BOTTOMLEFT", 0, -4)
    step.button = Theme.actionButton(step, "secondary", "", 90, function()
        step.run()
    end, 28)
    step.button:SetPoint("RIGHT", -12, 0)
    return step
end

--- `top` is the height of the row of the tabs.
function View.new(core, parent, top, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local self = setmetatable({ core = core, go = go, pane = pane }, View)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -top - 14)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.note = Theme.text(content, "body", colors.secondary)
    self.note:SetWordWrap(true)
    self.lead = Theme.actionButton(content, "secondary", L.bis.toGear, 200, go.equipment, 30)
    self.cells = {}
    for _, list in ipairs(columns) do
        for _, slot in ipairs(list) do
            self.cells[slot] = buildCell(self, slot)
        end
    end
    self.place, self.how = Theme.blockTitle(content, ""), Theme.blockTitle(content, "")
    self.panel = CreateFrame("Frame", nil, content)
    Theme.roundBox(self.panel, Parts.ground, colors.panelEdge)
    self.faces, self.steps = {}, {}
    for index = 1, 3 do
        self.faces[index] = buildFace(self, index)
    end
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

function View:SetShown(shown)
    self.pane:SetShown(shown)
end

--- `road` is the last reading of `bis` (BisRoad).
function View:refresh(road, bis)
    self.road, self.bis = road, bis
    self:draw()
end

-- The piece a place aims at with the goal chosen, whether it is reached, and
-- the piece to show: who wears something better sees that.
local function target(stop, mode)
    if mode == "raid" and stop.raid then
        return stop.raid, stop.raidOwned and true or false, stop.raid
    elseif not stop.pre then
        return stop.raid, stop.raidOwned and true or false, stop.raid
    end
    local done = stop.state ~= "missing"
    local shown = stop.preOwned and stop.pre or stop.raidOwned and stop.raid or done and stop.worn
    return stop.pre, done, shown or stop.pre
end

--- What a place shows: its piece, whether it is there and a few words on it.
function View:shows(stop)
    local mode = self.road.mode
    local _, done, id = target(stop, mode)
    local better = done and id == stop.worn and id ~= stop.pre and id ~= stop.raid
    return id,
        done,
        done and (better and L.bis.better or L.bis.have) or Parts.short(
            self.core,
            self.bis:facts(id, mode == "raid")
        )
end

function View:drawCell(cell, stop)
    local id, done, text = self:shows(stop)
    cell.icon:state(id, done, not done and stop.slot ~= self.slot)
    Theme.setText(cell.label, L.equipmentSlots[stop.slot])
    cell.words = {
        Parts.name(self.core, id),
        text,
    }
    cell.name:SetTextColor(unpack(Parts.quality(id)))
    cell.text:SetTextColor(unpack(done and colors.successText or colors.secondary))
    Theme.setOutline(cell.edges, done and colors.success or colors.panelEdge)
    Theme.showOutline(cell.glow, stop.slot == self.slot)
end

local function face(self, index, label, id, kind, done)
    local view = self.faces[index]
    view.kind = kind
    view:Show()
    Theme.setText(view.label, label)
    view.icon:SetShown(id ~= nil)
    if id then
        view.icon:state(id, done, false)
    end
    view.words = id and Parts.name(self.core, id) or L.goalsEmpty
    view.name:SetTextColor(unpack(id and Parts.quality(id) or colors.muted))
    local chosen = kind ~= nil and kind == self.kind
    view.label:SetTextColor(unpack(chosen and colors.successText or colors.muted))
    if id and chosen then
        Theme.setOutline(view.icon.edges, colors.success)
    end
end

--- The pieces of a place after the worn one, and the kind to begin from.
function View:choices(stop)
    local list = Road.steps(stop)
    if #list == 0 then
        -- Something better is worn and the raids have nothing for the place.
        list[1] = { id = stop.pre, kind = "pre", owned = stop.preOwned }
    end
    local kind = list[#list].kind
    for _, step in ipairs(list) do
        if step.next and (self.road.mode ~= "raid" or step.kind ~= "pre") then
            kind = step.kind
        end
    end
    return list, kind
end

-- The three pieces, and the one whose steps are below.
function View:drawPanel(stop)
    local list, begins = self:choices(stop)
    local known = false
    for _, step in ipairs(list) do
        known = known or step.kind == self.kind
    end
    if not known then
        self.kind = begins
    end
    face(self, 1, self.road.other and L.bis.mine or L.goalsNow, stop.worn, nil, false)
    local id
    for index, step in ipairs(list) do
        local label = step.kind == "both" and L.bis.both or L.bis.modes[step.kind]
        face(self, index + 1, label, step.id, step.kind, step.owned and true or false)
        id = step.kind == self.kind and step.id or id
    end
    self.faceCount = #list + 1
    for index = self.faceCount + 1, #self.faces do
        self.faces[index]:Hide()
    end
    return id
end

-- The button of a step: the entrance of its dungeon, or what the guide of the
-- piece offers for it.
function View:button(step, id)
    for _, action in ipairs(step.actions or {}) do
        if action and action[1] == "dungeon" and addon.DungeonEntrance.data(action[2]) then
            return {
                L.wish.enter,
                function()
                    self.go.enter(action[2])
                end,
            }
        end
    end
    return addon.ItemGuideView.buttons({ go = self.go, id = id }, step)[1]
end

--- What is left to do for a piece; `kind` is "pre", "raid" or "both".
function View.stepsOf(core, id, kind)
    -- Of a piece of the raids, the way through its raid.
    local way = kind ~= "pre" and Road.where(core, id, true)
    local ways = way and way.raid and { way.way } or nil
    local guide, list = addon.ItemSteps.read(core, id, ways), {}
    for _, step in ipairs(guide.steps) do
        if step.state ~= "done" then
            list[#list + 1] = step
        end
    end
    if guide.owned == "worn" then
        list[1] = { title = L.itemGuideWorn }
    end
    return list
end

function View:drawSteps(id)
    local core = self.core
    local list = View.stepsOf(core, id, self.kind)
    Theme.setText(self.how, L.bis.how:format(Parts.name(core, id)))
    self.stepCount = #list
    Parts.pool(self.steps, #list, function()
        return buildStep(self)
    end)
    for index, data in ipairs(list) do
        local step = self.steps[index]
        step.badge:set(index)
        Theme.setText(step.title, data.title)
        Theme.setText(step.meta, data.meta or "")
        Theme.showOutline(step.glow, index == 1)
        local button = self:button(data, id)
        step.button:SetShown(button ~= nil)
        if button then
            step.run = button[2]
            Theme.styleButton(step.button, index == 1 and "primary" or "secondary")
            Theme.setText(step.button, button[1])
            step.button:SetWidth(math.ceil(Theme.textWidth(step.button.label, 7)) + 24)
        end
    end
end

function View:draw()
    local road = self.road
    if not road then
        return
    end
    local stops, at = road.stops, {}
    self.note:SetShown(not stops)
    self.lead:SetShown(not stops)
    for _, region in ipairs({ self.place, self.how, self.panel }) do
        region:SetShown(stops ~= nil)
    end
    for _, stop in ipairs(stops or {}) do
        at[stop.slot] = stop
    end
    if not stops then
        Theme.setText(self.note, L.goalsOwnState[road.state or "reading"])
        Parts.pool(self.steps, 0)
    elseif not at[self.slot] then
        self.slot, self.kind = Road.first(stops, road.fit), nil
    end
    for slot, cell in pairs(self.cells) do
        cell:SetShown(at[slot] ~= nil)
        if at[slot] then
            self:drawCell(cell, at[slot])
        end
    end
    if stops then
        Theme.setText(self.place, L.equipmentSlots[self.slot])
        self:drawSteps(self:drawPanel(at[self.slot]))
    end
    self:arrange()
end

-- A cell in full, or only its icon in a narrow window.
local function arrangeCell(cell, width, small)
    cell:SetSize(width, small and smallCell or cellHeight)
    cell.icon:ClearAllPoints()
    if small then
        cell.icon:SetPoint("CENTER")
        cell.icon:resize(math.min(width, smallCell) - 10)
    else
        cell.icon:SetPoint("LEFT", 10, 0)
        cell.icon:resize(cellIcon)
    end
    for _, region in ipairs({ cell.label, cell.name, cell.text }) do
        region:SetShown(not small)
    end
    if not small then
        Theme.fitText(cell.name, cell.words[1], "body", width - 68)
        Theme.fitText(cell.text, cell.words[2], "meta", width - 68)
        cell.name:SetWidth(width - 68)
        cell.text:SetWidth(width - 68)
    end
end

function View:arrange()
    local width, put = Widgets.layScroll(self.scroll)
    if not width or not self.road then
        return
    end
    if not self.road.stops then
        put(self.note, 0, 4, width)
        local y = 4 + math.ceil(self.note:GetStringHeight() or 20) + 12
        put(self.lead, 0, y)
        self.lead:SetWidth(math.ceil(Theme.textWidth(self.lead.label, 7)) + 32)
        Widgets.fitScroll(self.scroll, y + 40)
        return
    end
    local wide = width >= 780
    local side = wide and math.max(204, math.floor(width * 0.262)) or 0
    local x, main, bottom, top = 0, width, 0, 0
    if wide then
        x, main = side + 16, width - 2 * (side + 16)
        for index, list in ipairs(columns) do
            local y = 0
            for _, slot in ipairs(list) do
                local cell = self.cells[slot]
                if cell:IsShown() then
                    put(cell, index == 1 and 0 or width - side, y)
                    arrangeCell(cell, side, false)
                    y = y + cellHeight + cellGap
                end
            end
            bottom = math.max(bottom, y)
        end
    else
        -- Two rows of icons over the place chosen.
        local each = math.floor((width - 8 * 6) / 9)
        for _, list in ipairs(columns) do
            local at = 0
            for _, slot in ipairs(list) do
                local cell = self.cells[slot]
                if cell:IsShown() then
                    put(cell, at, top)
                    arrangeCell(cell, each, true)
                    at = at + each + 6
                end
            end
            top = top + smallCell + 6
        end
        top = top + 8
    end
    put(self.place, x, top, main)
    put(self.panel, x, top + title, main)
    self.panel:SetHeight(panelHeight)
    local each = math.floor((main - 16) / self.faceCount)
    for index = 1, self.faceCount do
        local view = self.faces[index]
        view:ClearAllPoints()
        view:SetPoint("TOPLEFT", 8 + (index - 1) * each, 0)
        view:SetSize(each, panelHeight)
        view.name:SetWidth(each - 20)
        Theme.fitText(view.name, view.words, "meta", each - 20)
    end
    local y = top + title + panelHeight + 14
    self.how:SetWidth(main)
    Theme.fitText(self.how, self.how:GetText(), "bar", main)
    put(self.how, x, y)
    y = y + title
    for index = 1, self.stepCount do
        local step = self.steps[index]
        local room = main - 50 - (step.button:IsShown() and step.button:GetWidth() + 24 or 14)
        step.title:SetWidth(room)
        step.meta:SetWidth(room)
        local height = 20 + math.ceil(step.title:GetStringHeight() or 16)
        if (step.meta:GetText() or "") ~= "" then
            height = height + 4 + math.ceil(step.meta:GetStringHeight() or 14)
        end
        height = math.max(48, height)
        put(step, x, y, main)
        step:SetHeight(height)
        y = y + height + stepGap
    end
    Widgets.fitScroll(self.scroll, math.max(bottom, y))
end
