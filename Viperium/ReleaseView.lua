local _, addon = ...
-- "Opzioni": the window, the first page, what helps while playing, the version.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.ReleaseView = View

-- Window presets of the Dimensione switch, inside the shell's bounds.
View.windowPresets = {
    { "compact", 900, 600 },
    { "normal", 1120, 720 },
    { "large", 1320, 840 },
}

-- The rows scroll inside the panel when the window is short.
function View:addScroll()
    local plate = CreateFrame("Frame", nil, self.pane)
    plate:SetAllPoints()
    local scroll = CreateFrame("ScrollFrame", nil, plate, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    Theme.styleScrollBar(scroll)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetSize(1, 1)
    scroll:SetScrollChild(panel)
    -- The bar sits inside the scroll area, over the room arrange() leaves for
    -- it: the scroll frame itself is anchored once and never moved. Anchoring
    -- it again from its own size event blanked the page after a resize.
    if scroll.ScrollBar then
        scroll.ScrollBar:ClearAllPoints()
        scroll.ScrollBar:SetPoint("TOPRIGHT", plate, "TOPRIGHT", 0, -1)
        scroll.ScrollBar:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", 0, 1)
    end
    scroll:HookScript("OnSizeChanged", function()
        self:arrange()
    end)
    self.panel, self.plate, self.scroll = panel, plate, scroll
end

function View:addSection(caption)
    local strip = CreateFrame("Frame", nil, self.panel)
    strip:SetHeight(#self.rows == 0 and 32 or 46)
    local title = Theme.text(strip, "bar", colors.goldTitle)
    title:SetPoint("BOTTOMLEFT", 0, 6)
    title:SetText(caption)
    strip.section, strip.caption = true, title
    self.rows[#self.rows + 1] = strip
    return strip
end

--- A name, the control that `make` gives and, when the name does not say it,
--- what the control changes.
function View:addRow(caption, make, hint)
    local line = CreateFrame("Frame", nil, self.panel)
    line:SetHeight(hint and 54 or 46)
    Theme.divider(line)
    line.caption = Theme.text(line, "body", colors.text)
    line.caption:SetPoint("LEFT", 12, hint and 9 or 0)
    line.caption:SetText(caption)
    local control = make(line)
    control:ClearAllPoints()
    control:SetPoint("RIGHT", -12, 0)
    line.caption:SetPoint("RIGHT", control, "LEFT", -12, hint and 9 or 0)
    if hint then
        line.hint = Theme.text(line, "meta", colors.muted)
        line.hint:SetPoint("LEFT", 12, -10)
        line.hint:SetPoint("RIGHT", control, "LEFT", -12, -10)
        line.hint:SetWordWrap(false)
        line.hint:SetText(hint)
    end
    line.control = control
    self.rows[#self.rows + 1] = line
    return line
end

-- A preference of the player, on until it is switched off. `mouse` is for what is not
-- there with the joystick.
local function addPreference(self, setting, caption, hint, changed, mouse)
    local toggle
    local row = self:addRow(caption, function(line)
        toggle = Theme.toggle(line, function(checked)
            self.core.settings[setting] = checked and true or false
            if changed then
                changed(checked and true or false)
            end
        end)
        return toggle
    end, hint)
    self.preferences[#self.preferences + 1] = { setting = setting, toggle = toggle, row = row, mouse = mouse }
    return toggle
end

local function addSizes(self, line)
    local presets = {}
    for _, preset in ipairs(View.windowPresets) do
        presets[#presets + 1] = { preset[1], L.optionsWindowSizes[preset[1]] }
    end
    self.windowSize = Theme.segmented(line, presets, function(key)
        for _, preset in ipairs(View.windowPresets) do
            if preset[1] == key and self.window then
                self.window.resize(preset[2], preset[3])
            end
        end
        self:refresh()
    end, 32)
    return self.windowSize
end

-- The keys of the joystick for the wheel and for the window, when others suit better.
local function addKeys(self, name)
    local wheel, words = addon.GamepadWheel, L.gamepadWheel
    local row = self:addRow(words.keys[name], function(line)
        local menu = addon.ChoiceList.dropdown(line)
        menu:SetSize(200, 30)
        menu:SetSelectionText(function()
            return wheel.active and wheel.caption(name) or ""
        end)
        line.menu = menu
        return menu
    end, words.keysHint[name])
    row.choices = function(_, root)
        for _, offer in ipairs(wheel.active and wheel.offers(name) or {}) do
            root:CreateRadio(offer[2], function(value)
                return wheel.choice(name) == value
            end, function(value)
                wheel.choose(name, value)
                row.menu.drawn = value
                self:refresh()
                if self.changed then
                    self.changed()
                end
            end, offer[1])
        end
    end
    row.menu:SetupMenu(row.choices)
    row.key = name
    return row
end

local function addWindowRows(self)
    local core = self.core
    self:addSection(L.optionsWindow)
    self.menuRow = self:addRow(L.optionsMenu, function(line)
        self.menuToggle = Theme.toggle(line, function(checked)
            if core.settings and self.window then
                core.settings.railWide = checked and true or nil
                self.window.menu()
            end
        end)
        return self.menuToggle
    end, L.optionsMenuHint)
    self.windowRow = self:addRow(L.optionsWindowSize, function(line)
        return addSizes(self, line)
    end, L.optionsWindowHint)
    self.shortcutRow = self:addRow(L.optionsShortcut, function(line)
        self.shortcut = addon.ShortcutControl.new(core, line, self.pane)
        return self.shortcut.frame
    end)
    self.wheelRow = self:addRow(L.gamepadWheel.option, function(line)
        self.wheel = Theme.toggle(line, function(checked)
            core.settings.joystickOff = not checked or nil
            addon.GamepadWheel.tick(addon.GameWindows.ui)
            self:refresh()
        end)
        return self.wheel
    end, L.gamepadWheel.hint)
    self.keyRows = {}
    for index, name in ipairs({ "wheel", "take" }) do
        self.keyRows[index] = addKeys(self, name)
    end
    self.lessonRow = self:addRow(L.gamepadWheel.lesson, function(line)
        return Theme.actionButton(line, "secondary", L.gamepadWheel.lessonShow, 120, function()
            addon.GamepadLesson.open(core.platform, addon.GameWindows.ui.frame)
        end, 30)
    end)
    self.minimapRow = self:addRow(L.optionsMinimap, function(line)
        self.minimapToggle = Theme.toggle(line, function(checked)
            if core.settings then
                core.settings.minimapHidden = not checked or nil
            end
            if self.window then
                self.window.minimap(checked)
            end
        end)
        return self.minimapToggle
    end)
end

-- The gear beside the windows of the game, and which addon says it where World of Tools
-- does it too. What it was before the first press can come back.
local function addGearRows(self)
    local core, texts = self.core, L.toolsGear
    local function changed()
        local beside = addon.GameWindows.ui and addon.GameWindows.ui.gearBeside
        if beside then
            beside:follow()
        end
    end
    addPreference(self, "gearBeside", L.beside.preference, L.beside.preferenceHint, function(shown)
        if shown then
            -- Closed with its cross, it would stay so.
            core.settings.gearBesideShut = nil
        end
        changed()
    end, true)
    addPreference(self, "rollHint", L.rollHint.preference, L.rollHint.preferenceHint, nil, true)
    addPreference(self, "bagMarks", L.bagMarks.preference, L.bagMarks.preferenceHint, nil, true)
    self.toolsRow = self:addRow(texts.name, function(line)
        local control = CreateFrame("Frame", nil, line)
        control:SetSize(360, 32)
        self.tools = Theme.segmented(
            control,
            { { "viperium", texts.viperium }, { "worldOfTools", texts.worldOfTools } },
            function(side)
                addon.ToolsOverlap.choose(core, "gear", side)
                changed()
                self:refresh()
            end,
            32
        )
        self.tools:SetPoint("RIGHT")
        self.toolsBack = Theme.link(control, texts.back, function()
            addon.ToolsOverlap.undo(core, "gear")
            changed()
            self:refresh()
        end)
        Theme.hint(self.toolsBack, texts.back, { texts.backHint })
        self.toolsBack:SetPoint("RIGHT", self.tools, "LEFT", -10, 0)
        return control
    end, texts.hint)
end

local function refreshGear(self)
    local pad, found = addon.GameWindows.gamepad(self.core.platform), nil
    for _, row in ipairs(self.preferences) do
        if row.mouse then
            row.row:SetShown(not pad)
        end
    end
    for _, row in ipairs(addon.ToolsOverlap.list(self.core)) do
        found = row.key == "gear" and row or found
    end
    self.toolsRow:SetShown(found ~= nil and not pad)
    if found then
        self.tools.select(found.choice)
        self.toolsBack:SetShown(found.changed)
        local late = addon.ToolsOverlap.waiting(self.core)
        Theme.setText(self.toolsRow.hint, late and L.toolsGear.late or L.toolsGear.hint)
    end
end

-- What helps while playing: windows and arrows outside the addon.
local function addPlayRows(self, onGuidamiPreference)
    self:addSection(L.optionsPlay)
    addPreference(self, "groupButton", L.groupQuick.option, L.groupQuick.optionHint)
    addPreference(self, "raceHud", L.raceHudPreference, L.raceHudHint)
    addPreference(self, "pointer", L.pointerPreference, L.pointerHint, function(shown)
        local pointer = addon.WorldMap.pointer
        if pointer and not shown then
            pointer:clear()
        end
    end)
    self.entranceRow = self:addRow(L.entrance.option, function(line)
        return Theme.actionButton(line, "secondary", L.entrance.optionReset, 130, function()
            self.core.settings.entranceHidden = nil
            self:refresh()
        end, 30)
    end, L.entrance.optionHint)
    self.guidamiPreference =
        addPreference(self, "guidamiEnabled", L.guidamiPreference, L.guidamiHint, onGuidamiPreference)
    addPreference(self, "dungeonWalk", L.dungeonWalk.preference, L.dungeonWalk.preferenceHint)
    addPreference(self, "dungeonShare", L.dungeonShare.preference, L.dungeonShare.preferenceHint)
    addPreference(self, "gainRows", L.gainRows.preference, L.gainRows.preferenceHint)
    addGearRows(self)
    addPreference(self, "makersRow", L.makersRow.preference, L.makersRow.preferenceHint)
    if addon.Wishes.enabled then
        addPreference(self, "wishRow", L.wish.row, L.wish.rowHint)
        addPreference(self, "wishesShared", L.wish.share, L.wish.shareHint, function(shown)
            self.core.wishes:setVisible(shown)
        end)
    end
end

local function addVersionRows(self)
    local core = self.core
    self:addSection(L.optionsVersion)
    local version = self:addRow("", function(line)
        self.news = Theme.actionButton(line, "secondary", L.releaseNews, 96, function()
            self.window.news()
        end, 30)
        return self.news
    end)
    self.summary = version.caption
    self.preferenceRow = self:addRow(L.releaseShowChanges, function(line)
        self.preference = Theme.toggle(line, function(checked)
            core.settings.hideReleaseNotes = not checked
        end)
        return self.preference
    end)
end

function View.new(core, frame, heading, openHomeSettings, onGuidamiPreference, window)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -Theme.sizes.padX, 18)
    local self = setmetatable(
        { core = core, pane = pane, frame = frame, window = window, rows = {}, preferences = {} },
        View
    )
    self:addScroll()
    addWindowRows(self)
    self.homeSection = self:addSection(L.optionsHome)
    self.layoutRow = self:addRow(L.optionsHomeCards, function(line)
        self.layout = Theme.actionButton(line, "secondary", L.optionsHomeCustomize, 120, openHomeSettings, 30)
        return self.layout
    end, L.optionsHomeHint)
    if core.settings then
        addPlayRows(self, onGuidamiPreference)
    end
    addVersionRows(self)
    return self
end

function View:arrange()
    local y = 0
    for _, region in ipairs(self.rows) do
        if region:IsShown() then
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", 0, -y)
            region:SetPoint("TOPRIGHT", 0, -y)
            y = y + region:GetHeight()
        end
    end
    local scroll = self.scroll
    local visible = scroll:GetHeight() or 0
    local overflow = visible > 0 and y > visible + 1
    local width = (self.plate:GetWidth() or 0) - (overflow and 19 or 2)
    self.panel:SetSize(math.max(1, width), math.max(1, y))
    if scroll.ScrollBar then
        scroll.ScrollBar:SetShown(overflow)
    end
    if not overflow and scroll:GetVerticalScroll() > 0 then
        scroll:SetVerticalScroll(0)
    end
end

-- Which of the presets the window has now, if any.
local function currentPreset(window)
    local width, height = window.size()
    for _, preset in ipairs(View.windowPresets) do
        if preset[2] == width and preset[3] == height then
            return preset[1]
        end
    end
    return nil
end

function View:refresh()
    local core, release = self.core, self.core.release
    Theme.setText(
        self.summary,
        L.releaseInstalled:format(
            release.current.text,
            release.mode == "D" and L.releaseDebug or L.releaseOperational
        )
    )
    self.news:SetShown(self.window ~= nil and self.window.hasNews())
    local settings = core.settings
    self.preferenceRow:SetShown(settings ~= nil)
    self.preference:SetChecked(settings and settings.hideReleaseNotes ~= true)
    for _, row in ipairs(self.preferences) do
        row.toggle:SetChecked(settings[row.setting] ~= false)
    end
    if self.toolsRow then
        refreshGear(self)
    end
    if self.entranceRow then
        self.entranceRow:SetShown(type(settings.entranceHidden) == "table")
    end
    local ready = core:ready()
    self.layout:SetShown(ready)
    self.layoutRow:SetShown(ready)
    self.homeSection:SetShown(ready)
    self.windowRow:SetShown(self.window ~= nil)
    self.menuRow:SetShown(self.window ~= nil and settings ~= nil)
    self.menuToggle:SetChecked(settings and settings.railWide == true)
    if self.window then
        self.windowSize.select(currentPreset(self.window))
    end
    self.shortcut:refresh()
    local wheel = addon.GamepadWheel
    self.wheelRow:SetShown(settings ~= nil and addon.GameWindows.gamepad(core.platform))
    self.lessonRow:SetShown(self.wheelRow:IsShown() and not settings.joystickOff)
    for _, row in ipairs(self.keyRows) do
        row:SetShown(self.lessonRow:IsShown() and wheel.active == true)
        if row:IsShown() and row.drawnKeys ~= wheel.caption(row.key) then
            row.drawnKeys = wheel.caption(row.key)
            row.menu:GenerateMenu()
        end
    end
    Theme.setText(self.wheelRow.hint, wheel.about())
    self.wheel:SetChecked(not (settings and settings.joystickOff))
    self.minimapRow:SetShown(self.window ~= nil and self.window.hasMinimap())
    self.minimapToggle:SetChecked(not (settings and settings.minimapHidden))
    self:arrange()
end
