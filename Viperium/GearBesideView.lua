local _, addon = ...
-- The panel beside the character window of the game: it opens and closes with the
-- sheet of the character, and once closed it stays closed until its button is
-- pressed. GearBeside says what is in it. It is a window of ours that stands next
-- to the client's one, never inside it, and it is not there with the joystick.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.beside
local Presentation = addon.ComparisonPresentation
local View = {}
View.__index = View
addon.GearBesideView = View

local WIDTH, PAD, HEADER = 336, 16, 32
local ROW, GAP, ICON = 50, 4, 36
local CELL, COLUMNS = 30, 9
-- From the edge of the client's window: its tabs stand there, 64 wide.
local BESIDE, TOP = 66, 0
-- Pieces at hand shown, seconds between two looks and for a piece to be put on.
local AT_HAND, PERIOD, PATIENCE = 2, 0.5, 3
-- What is still being compared is read again at most this often.
local AGAIN = 5

local tones = { best = "success", better = "gold" }

--- `go` = { page(), piece(row), wear(row, again), canWear() }.
function View.new(core, go)
    return setmetatable(
        { core = core, go = go, model = addon.GearBeside.new(core), rows = {}, cells = {} },
        View
    )
end

local function build(self)
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetWidth(WIDTH)
    Theme.raise(panel, colors.railSolid)
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER)
    Theme.shape(Theme.roundGround(header, colors.header), "top")
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    panel.title = Theme.textLine(header, "panel", colors.goldTitle)
    panel.title:SetPoint("LEFT", PAD - 2, 0)
    panel.title:SetText(texts.title)
    panel.close = Theme.iconButton(header, "close", texts.close, 20, function()
        self:shut(true)
    end)
    panel.close:SetPoint("RIGHT", -6, 0)
    panel.percent = Theme.textLine(panel, "banner", colors.successText)
    panel.name = Theme.textLine(panel, "body", colors.text)
    panel.meta = Theme.textLine(panel, "meta", colors.secondary)
    panel.bar = Theme.progress(panel, 7, colors.goldTitle)
    panel.heads = {}
    for index, color in ipairs({ colors.successText, colors.goldTitle, colors.goldTitle }) do
        panel.heads[index] = Theme.textLine(panel, "body", color)
    end
    panel.more = Theme.textLine(panel, "meta", colors.secondary)
    panel.none = Theme.text(panel, "meta", colors.secondary)
    panel.none:SetWidth(WIDTH - 2 * PAD)
    panel.best = Theme.textLine(panel, "meta", colors.secondary, true)
    -- Over the title of the places: what their colors say.
    panel.legend = CreateFrame("Frame", nil, panel)
    panel.legend:SetSize(WIDTH - 2 * PAD, 20)
    Theme.hint(panel.legend, texts.places, texts.colors)
    panel.open = Theme.actionButton(panel, "secondary", texts.open, WIDTH - 2 * PAD, function()
        self.go.page()
    end, 30)
    -- While Gear+ of World of Tools opens its own panel in the same place.
    panel.theirs = Theme.text(panel, "meta", colors.goldBright)
    panel.theirs:SetWidth(WIDTH - 2 * PAD)
    panel.keep = Theme.actionButton(panel, "secondary", texts.keep, WIDTH - 2 * PAD, function()
        if addon.ToolsOverlap.choose(self.core, "gear", "viperium") then
            self.kept = true
            self:render()
        end
    end, 26)
    panel.since = 0
    panel:SetScript("OnUpdate", function(_, elapsed)
        panel.since = panel.since + elapsed
        if panel.since >= PERIOD then
            panel.since = 0
            self:look()
        end
    end)
    panel:Hide()
    self.panel = panel
    return panel
end

local function newRow(self)
    local row = CreateFrame("Button", nil, self.panel)
    row:SetSize(WIDTH - 2 * (PAD - 4), ROW)
    Theme.roundBox(row, colors.surface, colors.divider)
    Theme.roundHover(row)
    local function open()
        if row.data then
            self.go.piece(row.data)
        end
    end
    row:SetScript("OnClick", open)
    row.slot = Theme.itemSlot(row, ICON)
    row.slot.compareTooltip = true
    row.slot:SetPoint("LEFT", 6, 0)
    Widgets.setItemClick(row.slot, open)
    row.name = Theme.textLine(row, "body", colors.text)
    row.text = Theme.textLine(row, "meta", colors.secondary)
    row.gain = Theme.textLine(row, "body", colors.successText, true)
    row.gain:SetPoint("RIGHT", -10, 0)
    row.wear = Theme.actionButton(row, "primary", L.equipmentWear, 74, function()
        self:wear(row.data)
    end, 26)
    row.wear:SetPoint("RIGHT", -8, 0)
    return row
end

local function nameOf(core, id)
    return Widgets.display(addon.NameCatalog.itemName(core.platform, id) or L.pickerUnknownItem)
end

-- Where the button of a piece of the bags stands: "ready", "combat", "asked" (just
-- pressed) or "late" (pressed, and still not worn).
function View:wearState(row)
    if self.core.platform:inCombat() then
        return "combat"
    end
    local asked = self.asked
    if asked and asked.slot == row.slot and addon.EquipmentChoices.same(asked, row) then
        local since = (self.core.platform:time() or 0) - asked.at
        return since >= 0 and since < PATIENCE and "asked" or "late"
    end
    return "ready"
end

function View:wear(row)
    local state = self:wearState(row)
    if state ~= "ready" and state ~= "late" then
        return
    end
    self.go.wear(row, state == "late")
    self.asked = { id = row.id, link = row.link, slot = row.slot, at = self.core.platform:time() or 0 }
    self:render()
end

local function handText(core, row, state)
    if state == "late" then
        return texts.notWorn
    end
    local parts = { texts[row.held] }
    if row.with then
        parts[#parts + 1] = texts.with:format(nameOf(core, row.with))
    end
    parts[#parts + 1] = Presentation.percent(row.percent)
    return table.concat(parts, " · ")
end

-- A row at `y`: a piece at hand with its button, or one still to get with its gain.
local function setRow(self, index, data, y, hand)
    local row = self.rows[index] or newRow(self)
    self.rows[index], row.data = row, data
    row:SetPoint("TOPLEFT", PAD - 4, y)
    row:Show()
    local color = Theme.setItemSlot(row.slot, data.id, data.link)
    row.name:SetTextColor(unpack(color))
    local state = hand and data.held == "bags" and self.go.canWear() and self:wearState(data) or nil
    local text, side
    if hand then
        text = handText(self.core, data, state)
        side = state and row.wear:GetWidth() + 8 or 0
    else
        local gain = Presentation.percent(data.percent)
        row.gain:SetText(gain or "")
        side = gain and math.ceil(Theme.textWidth(row.gain, 7)) + 10 or 0
        text = data.place ~= "" and data.detail .. " · " .. data.place or data.detail
    end
    row.gain:SetShown(not hand)
    row.wear:SetShown(state ~= nil)
    if state then
        Theme.allow(
            row.wear,
            state == "ready" or state == "late",
            state == "asked" and L.why.wearing or L.why[state]
        )
    end
    local room = row:GetWidth() - ICON - 16 - side - 8
    for region, place in pairs({ [row.name] = 9, [row.text] = -9 }) do
        region:ClearAllPoints()
        region:SetPoint("LEFT", ICON + 16, place)
        region:SetWidth(room)
    end
    Theme.fitText(row.name, nameOf(self.core, data.id), "body", room)
    Theme.fitText(row.text, text, "meta", room)
    return y - ROW - GAP
end

local function setCell(self, index, data, x, y)
    local cell = self.cells[index]
    if not cell then
        cell = Theme.itemSlot(self.panel, CELL)
        cell.mark = Theme.betterMark(cell, 18)
        cell.mark:SetPoint("BOTTOMRIGHT", 3, -3)
        cell.mark:SetFrameLevel(cell:GetFrameLevel() + 2)
        Widgets.setItemClick(cell)
        Theme.hint(cell, function()
            if not cell.itemLink then
                return L.equipmentSlots[cell.place], cell.itemNote and { cell.itemNote } or nil
            end
        end)
        self.cells[index] = cell
    end
    cell.place = data.slot
    Theme.setItemSlot(cell, data.id, data.link)
    if not data.id then
        local empty = addon.EquipmentBoard.slotTexture(self.core, data.slot)
        cell.itemIcon:SetTexture(empty or nil)
        cell.itemIcon:SetShown(empty ~= nil)
    end
    cell.itemIcon:SetAlpha(data.id and 1 or 0.5)
    Theme.setOutline(cell.edges, data.tone and colors[tones[data.tone]] or colors.dividerStrong)
    cell.itemNote = data.ready and (data.ready == "bank" and L.equipmentInBank or L.equipmentAtHand)
        or data.tone and texts.tones[data.tone]
        or nil
    cell.mark:SetShown(data.ready ~= nil)
    cell:SetPoint("TOPLEFT", x, y)
    cell:Show()
end

local function head(panel, index, text, y)
    local region = panel.heads[index]
    region:SetShown(text ~= nil)
    if text then
        region:SetText(text)
        region:SetPoint("TOPLEFT", PAD, y)
    end
end

-- How close the set is, or what the build is called while that is not said.
local function drawTop(panel, state, y)
    local share = state.percent and ("%d%%"):format(state.percent) or nil
    panel.percent:SetShown(share ~= nil)
    panel.bar:SetShown(share ~= nil)
    local x = PAD
    if share then
        panel.percent:SetText(share)
        panel.percent:SetPoint("TOPLEFT", PAD, y - 2)
        x = PAD + math.ceil(Theme.textWidth(panel.percent, 16)) + 10
    end
    local name = state.name and Widgets.display(state.name) or ""
    panel.name:SetPoint("TOPLEFT", x, y)
    panel.meta:SetPoint("TOPLEFT", x, y - 18)
    local room = WIDTH - PAD - x
    panel.name:SetWidth(room)
    panel.meta:SetWidth(room)
    Theme.fitText(panel.name, share and texts.ofBest or texts.now, "body", room)
    local below = name ~= "" and (share and texts.before or texts.build):format(name) or ""
    Theme.fitText(panel.meta, state.reading and texts.reading or below, "meta", room)
    y = y - 40
    if share then
        panel.bar:SetPoint("TOPLEFT", PAD, y)
        panel.bar:SetWidth(WIDTH - 2 * PAD)
        Theme.setProgress(panel.bar, state.percent / 100, WIDTH - 2 * PAD)
        y = y - 17
    end
    return y
end

--- Draws the last reading again, with the buttons as they are now.
function View:render()
    local panel, state = self.panel, self.state
    if not panel or not state then
        return
    end
    local y, used = drawTop(panel, state, -HEADER - 12), 0
    local wear, coming = state.wear or {}, state.next or {}
    local shown = math.min(AT_HAND, #wear)
    head(panel, 1, wear[1] and texts.wear, y)
    if wear[1] then
        y = y - 20
        for index = 1, shown do
            used = used + 1
            y = setRow(self, used, wear[index], y, true)
        end
    end
    local left = #wear - shown
    panel.more:SetShown(left > 0)
    if left > 0 then
        panel.more:SetText(left == 1 and texts.more[1] or texts.more[2]:format(left))
        panel.more:SetPoint("TOPLEFT", PAD, y)
        y = y - 16
    end
    y = wear[1] and y - 6 or y
    head(panel, 2, coming[1] and (state.raids and texts.nextRaids or texts.next), y)
    if coming[1] then
        y = y - 20
        for _, data in ipairs(coming) do
            used = used + 1
            y = setRow(self, used, data, y)
        end
        y = y - 6
    end
    panel.none:SetShown(not coming[1] and not state.reading and not state.percent)
    if panel.none:IsShown() then
        panel.none:SetText(texts.none)
        panel.none:SetPoint("TOPLEFT", PAD, y)
        y = y - math.ceil(panel.none:GetStringHeight()) - 10
    end
    for index = used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    local slots = state.slots or {}
    head(panel, 3, slots[1] and texts.places, y)
    panel.legend:SetShown(slots[1] ~= nil)
    panel.best:SetShown(slots[1] ~= nil and state.total ~= nil)
    if slots[1] then
        panel.legend:SetPoint("TOPLEFT", PAD, y)
        if state.total then
            panel.best:SetText(texts.best:format(state.done, state.total))
            panel.best:SetPoint("TOPRIGHT", -PAD, y - 1)
        end
        y = y - 21
        for index, data in ipairs(slots) do
            local column, line = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
            setCell(self, index, data, PAD + column * (CELL + GAP), y - line * (CELL + GAP + 2))
        end
        y = y - math.ceil(#slots / COLUMNS) * (CELL + GAP + 2) - 6
    end
    for index = #slots + 1, #self.cells do
        self.cells[index]:Hide()
    end
    local theirs = self.kept or self:theirs()
    panel.theirs:SetShown(theirs)
    panel.keep:SetShown(theirs and not self.kept)
    if theirs then
        panel.theirs:SetText(self.kept and texts.kept or texts.theirs)
        panel.theirs:SetPoint("TOPLEFT", PAD, y)
        y = y - math.ceil(panel.theirs:GetStringHeight()) - 6
        if not self.kept then
            panel.keep:SetPoint("TOPLEFT", PAD, y)
            y = y - 32
        end
    end
    panel.open:SetPoint("TOPLEFT", PAD, y)
    panel:SetHeight(30 - y + PAD)
end

--- Whether Gear+ opens its own panel in the same place.
function View:theirs()
    return addon.ToolsOverlap.opens(self.core, "gearBisPanel")
end

-- Reads again in slices when something changed, and now and then what is pending.
function View:look(now)
    local core = self.core
    if not core:ready() or addon.releaseBlocked then
        return
    end
    local time = core.platform:time() or 0
    local stamp = self.model:stamp()
    local due = not self.read
        or not addon.GearBeside.same(stamp, self.read)
        or self.state.pending and time >= self.readAt + AGAIN
        or self.state.reading and time >= self.readAt + 1
    if due and not core.platform:inCombat() and not core.slices:busy("beside") then
        core.slices:run("beside", function()
            return self.model:read()
        end, function(state)
            self.state, self.read, self.readAt = state, self.model:stamp(), core.platform:time() or 0
            self:afterWearing()
            self:render()
        end)
    elseif now or self.asked or self.fighting ~= core.platform:inCombat() then
        self.fighting = core.platform:inCombat()
        self:render()
    end
end

-- What was asked for and is now worn is no longer waited for.
function View:afterWearing()
    local asked = self.asked
    for _, row in ipairs(asked and self.state.wear or {}) do
        if row.slot == asked.slot and addon.EquipmentChoices.same(row, asked) then
            return
        end
    end
    self.asked = nil
end

-- With the client's window -----------------------------------------------------------

function View:wanted()
    local core = self.core
    return core.settings.gearBeside ~= false
        and not addon.releaseBlocked
        and core:ready()
        and not addon.GameWindows.gamepad(core.platform)
end

--- Shows or hides the panel and its button as the sheet of the character is now.
function View:follow()
    local sheet = self.sheet
    local open = sheet ~= nil and sheet:IsVisible() and self:wanted()
    -- Until the player says which one to keep, the panel of Gear+ stays alone.
    local shut = self.core.settings.gearBesideShut
    if shut == nil then
        shut = self:theirs()
    end
    if open and not self.tab then
        self:addTab()
    end
    if self.tab then
        self.tab:SetShown(open and shut)
    end
    if open and not shut then
        self:present()
    elseif self.panel then
        self.panel:Hide()
    end
end

--- Shows the panel beside the client's window, alone on the screen in a rehearsal.
function View:present()
    if not self.panel then
        build(self)
        if self.window then
            self.panel:SetPoint("TOPLEFT", self.window, "TOPRIGHT", BESIDE, TOP)
        else
            self.panel:SetPoint("CENTER", 0, 40)
        end
    end
    self.state, self.kept = self.state or { reading = true }, nil
    self.panel:Show()
    self.panel:SetFrameLevel(1)
    self:look(true)
end

--- Closes the panel, or opens it again: the choice stays.
function View:shut(closed)
    self.core.settings.gearBesideShut = closed
    self:follow()
end

-- The button that opens the panel again, over the tabs of the client's window.
function View:addTab()
    local tab = Theme.iconButton(UIParent, "upgrades", texts.show, 24, function()
        self:shut(false)
    end)
    tab.fill:SetColorTexture(unpack(colors.railSolid))
    tab.edge:Show()
    tab:SetFrameStrata("MEDIUM")
    tab:SetPoint("TOPLEFT", self.window, "TOPRIGHT", 4, -2)
    self.tab = tab
end

--- Follows the sheet of the character; `before` is what an earlier call gave. Without
--- the sheet, or with the joystick, whose navigation reads what stands by the client's
--- windows, nothing is made.
function View.attach(ui, before)
    if before and before.window then
        before:follow()
        return before
    end
    local core = ui.core
    local platform = core.platform
    local api = platform.api
    local self = View.new(core, {
        page = function()
            ui:show()
            ui:navigate("upgrades")
        end,
        piece = function(row)
            ui:show()
            ui:navigate(row.page or "upgrades", nil, row.page and row.target or { guide = row.id })
        end,
        wear = function(row, again)
            platform:wear(not again and row.link or row.id, row.slot)
        end,
        canWear = function()
            return platform:canWear()
        end,
    })
    local window, sheet = api.CharacterFrame, api.PaperDollFrame
    if addon.GameWindows.gamepad(platform) or type(window) ~= "table" or type(sheet) ~= "table" then
        return self
    end
    self.window, self.sheet = window, sheet
    local function follow()
        self:follow()
    end
    if type(sheet.HookScript) == "function" then
        platform:read(sheet.HookScript, sheet, "OnShow", follow)
        platform:read(sheet.HookScript, sheet, "OnHide", follow)
    end
    self:follow()
    return self
end
