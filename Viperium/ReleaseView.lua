local _, addon = ...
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

-- Notes of the newest release of the running major version.
local function currentNotes(release)
    local current, parse = release.current, addon.Release and addon.Release.parse
    for _, entry in ipairs(parse and L.releaseChanges or {}) do
        local version = parse(entry.version)
        if version and current and version.code <= current.code and version.major == current.major then
            return entry.lines, entry.version
        end
    end
end

local function versionTitle(version)
    local short = type(version) == "string" and version:match("^(%d+%.%d+)")
    return short and L.releaseWhatsNewTitle:format(short) or L.releaseWhatsNew
end

-- The "Novità" window over a dimmed page: wider than tall, with its title and
-- its buttons always in sight and the notes scrolling between them.
local newsWidth, newsHeight, newsEdge = 760, 470, 30
local newsTop, newsFoot, newsPad = 58, 66, 20
local function inCombat()
    return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() == true
end

local function buildNews(frame)
    local shade = CreateFrame("Frame", nil, frame)
    shade:Hide()
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.rectangle(shade, { 0.02, 0.031, 0.027, 0.72 }):SetAllPoints()
    local function dismiss()
        shade:Hide()
    end
    -- A click beside the window closes it, as Escape does.
    shade:SetScript("OnMouseDown", dismiss)
    shade:SetScript("OnHide", dismiss)
    local card = CreateFrame("Frame", nil, shade)
    card:SetPoint("CENTER")
    card:EnableMouse(true)
    local fill = card:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    Theme.gradient(fill, colors.window, Theme.hex("#1E3128"))
    Theme.outline(card, colors.selectedEdge)
    local title = Theme.text(card, "page", colors.goldBright)
    title:SetPoint("TOPLEFT", newsPad, -18)
    title:SetPoint("TOPRIGHT", -48, -18)
    local close = Theme.iconButton(card, "close", L.releaseNewsClose, 26, dismiss)
    close:SetPoint("TOPRIGHT", -14, -14)
    local done = Theme.actionButton(card, "primary", L.releaseGotIt, 120, dismiss, 34)
    done:SetPoint("BOTTOMRIGHT", -newsPad, 16)
    local scroll = addon.Widgets.scrollFrame(card)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", newsPad, -newsTop)
    scroll:SetPoint("BOTTOMRIGHT", -newsPad - 20, newsFoot)
    Theme.styleScrollBar(scroll)
    shade.card, shade.title, shade.scroll, shade.rows, shade.count = card, title, scroll, {}, 0
    local function arrange()
        local width = math.min(newsWidth, (shade:GetWidth() or newsWidth) - 2 * newsEdge)
        local inner = width - 2 * newsPad - 20
        local y = 0
        for index = 1, shade.count do
            local row = shade.rows[index]
            -- The height of a text is known only once it has its width.
            row.text:SetWidth(inner - 20)
            local height = math.ceil(row.text:GetStringHeight() or 14)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetSize(inner, height)
            y = y + height + 12
        end
        local tallest = math.min(newsHeight, (shade:GetHeight() or newsHeight) - 2 * newsEdge)
        card:SetSize(width, math.min(tallest, newsTop + y + newsFoot))
        scroll.content:SetWidth(inner)
        addon.Widgets.fitScroll(scroll, y)
    end
    shade:SetScript("OnSizeChanged", arrange)
    -- Escape closes this window and leaves the page. In combat the client does
    -- not let an addon keep a key, so there Escape closes both.
    shade:SetScript("OnShow", function()
        local free = not inCombat()
        shade:EnableKeyboard(free)
        if free then
            shade:SetPropagateKeyboardInput(true)
        end
    end)
    shade:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then
            if not inCombat() then
                shade:SetPropagateKeyboardInput(false)
            end
            dismiss()
        end
    end)
    function shade.set(lines, caption)
        Theme.setText(title, caption)
        for index, line in ipairs(lines) do
            local row = shade.rows[index]
            if not row then
                row = CreateFrame("Frame", nil, scroll.content)
                Theme.disc(row, 6, colors.goldTitle):SetPoint("TOPLEFT", 2, -5)
                row.text = Theme.text(row, "body", colors.text)
                row.text:SetPoint("TOPLEFT", 20, 0)
                row.text:SetJustifyH("LEFT")
                row.text:SetWordWrap(true)
                shade.rows[index] = row
            end
            Theme.setText(row.text, line)
            row:Show()
        end
        for index = #lines + 1, #shade.rows do
            shade.rows[index]:Hide()
        end
        shade.count = #lines
        shade:Show()
        scroll:SetVerticalScroll(0)
        arrange()
    end
    return shade
end

function View.new(core, frame, heading, openHomeSettings, onGuidamiPreference, window)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({ core = core, pane = pane, frame = frame, window = window, rows = {} }, View)
    local plate = CreateFrame("Frame", nil, pane)
    plate:SetAllPoints()
    -- The rows scroll inside the panel when the window is short.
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

    local function section(caption)
        local strip = CreateFrame("Frame", nil, panel)
        strip:SetHeight(#self.rows == 0 and 32 or 46)
        local title = Theme.text(strip, "bar", colors.goldTitle)
        title:SetPoint("BOTTOMLEFT", 0, 6)
        title:SetText(caption)
        self.rows[#self.rows + 1] = { strip = strip }
        return strip
    end
    -- A name, what it changes when the name does not say it, and its control.
    local function row(caption, make, hint)
        local line = CreateFrame("Frame", nil, panel)
        line:SetHeight(hint and 54 or 46)
        Theme.divider(line)
        line.caption = Theme.text(line, "body", colors.text)
        line.caption:SetPoint("LEFT", 12, hint and 9 or 0)
        line.caption:SetText(caption)
        local control = make and make(line)
        if control then
            control:ClearAllPoints()
            control:SetPoint("RIGHT", -12, 0)
            line.caption:SetPoint("RIGHT", control, "LEFT", -12, hint and 9 or 0)
        end
        if hint then
            line.hint = Theme.text(line, "meta", colors.muted)
            line.hint:SetPoint("LEFT", 12, -10)
            line.hint:SetPoint("RIGHT", control, "LEFT", -12, -10)
            line.hint:SetWordWrap(false)
            line.hint:SetText(hint)
        end
        line.control = control
        self.rows[#self.rows + 1] = { line = line }
        return line
    end

    section(L.optionsWindow)
    self.menuRow = row(L.optionsMenu, function(line)
        self.menuToggle = Theme.toggle(line, function(checked)
            if core.settings and self.window then
                core.settings.railWide = checked and true or nil
                self.window.menu()
            end
        end)
        return self.menuToggle
    end, L.optionsMenuHint)
    local presets = {}
    for _, preset in ipairs(View.windowPresets) do
        presets[#presets + 1] = { preset[1], L.optionsWindowSizes[preset[1]] }
    end
    self.windowRow = row(L.optionsWindowSize, function(line)
        self.windowSize = Theme.segmented(line, presets, function(key)
            for _, preset in ipairs(View.windowPresets) do
                if preset[1] == key and self.window then
                    self.window.resize(preset[2], preset[3])
                end
            end
            self:refresh()
        end, 32)
        return self.windowSize
    end, L.optionsWindowHint)
    self.bindingRow = row(L.optionsShortcut, function(line)
        self.binding = Theme.text(line, "body", colors.goldTitle)
        self.binding:SetJustifyH("RIGHT")
        return self.binding
    end)
    self.minimapRow = row(L.optionsMinimap, function(line)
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

    self.homeSection = section(L.optionsHome)
    self.layoutRow = row(L.optionsHomeCards, function(line)
        self.layout = Theme.actionButton(line, "secondary", L.optionsHomeCustomize, 120, openHomeSettings, 30)
        return self.layout
    end, L.optionsHomeHint)

    if core.settings then
        section(L.optionsPlay)
        row(L.raceHudPreference, function(line)
            self.racePreference = Theme.toggle(line, function(checked)
                core.settings.raceHud = checked and true or false
            end)
            return self.racePreference
        end, L.raceHudHint)
        row(L.pointerPreference, function(line)
            self.pointerPreference = Theme.toggle(line, function(checked)
                core.settings.pointer = checked and true or false
                local pointer = addon.WorldMap.pointer
                if pointer and not checked then
                    pointer:clear()
                end
            end)
            return self.pointerPreference
        end, L.pointerHint)
        self.entranceRow = row(L.entrance.option, function(line)
            return Theme.actionButton(line, "secondary", L.entrance.optionReset, 130, function()
                core.settings.entranceHidden = nil
                self:refresh()
            end, 30)
        end, L.entrance.optionHint)
        row(L.guidamiPreference, function(line)
            self.guidamiPreference = Theme.toggle(line, function(checked)
                core.settings.guidamiEnabled = not not checked
                onGuidamiPreference(core.settings.guidamiEnabled)
            end)
            return self.guidamiPreference
        end, L.guidamiHint)
        row(L.dungeonWalk.preference, function(line)
            self.dungeonWalkPreference = Theme.toggle(line, function(checked)
                core.settings.dungeonWalk = checked and true or false
            end)
            return self.dungeonWalkPreference
        end, L.dungeonWalk.preferenceHint)
        row(L.dungeonShare.preference, function(line)
            self.dungeonSharePreference = Theme.toggle(line, function(checked)
                core.settings.dungeonShare = checked and true or false
            end)
            return self.dungeonSharePreference
        end, L.dungeonShare.preferenceHint)
    end

    section(L.optionsVersion)
    self.versionRow = row("", function(line)
        self.news = Theme.actionButton(line, "secondary", L.releaseNews, 96, function()
            local lines, version = currentNotes(core.release)
            if lines then
                View.showNews(self.frame, lines, version)
            end
        end, 30)
        return self.news
    end)
    self.summary = self.versionRow.caption
    self.preferenceRow = row(L.releaseShowChanges, function(line)
        self.preference = Theme.toggle(line, function(checked)
            core.settings.hideReleaseNotes = not checked
        end)
        return self.preference
    end)
    return self
end

-- Opens the "Novità" window over whatever page the frame is showing.
function View.showNews(frame, lines, version)
    frame.newsWindow = frame.newsWindow or buildNews(frame)
    frame.newsWindow.set(lines, versionTitle(version))
end

-- The notes of an update, titled after the newest release among them.
function View.showUpdate(frame, release, lines)
    local _, version = currentNotes(release)
    View.showNews(frame, lines, version)
end

function View:arrange()
    local y = 0
    for _, entry in ipairs(self.rows) do
        local region = entry.strip or entry.line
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

function View:refresh()
    local core, release = self.core, self.core.release
    Theme.setText(
        self.summary,
        L.releaseInstalled:format(
            release.current.text,
            release.mode == "D" and L.releaseDebug or L.releaseOperational
        )
    )
    self.news:SetShown(currentNotes(release) ~= nil)
    local settings = core.settings
    self.preferenceRow:SetShown(settings ~= nil)
    self.preference:SetChecked(settings and settings.hideReleaseNotes ~= true)
    if self.racePreference then
        self.racePreference:SetChecked(settings.raceHud ~= false)
    end
    if self.pointerPreference then
        self.pointerPreference:SetChecked(settings.pointer ~= false)
    end
    if self.entranceRow then
        self.entranceRow:SetShown(type(settings.entranceHidden) == "table")
    end
    if self.guidamiPreference then
        self.guidamiPreference:SetChecked(settings.guidamiEnabled ~= false)
    end
    if self.dungeonWalkPreference then
        self.dungeonWalkPreference:SetChecked(settings.dungeonWalk ~= false)
    end
    if self.dungeonSharePreference then
        self.dungeonSharePreference:SetChecked(settings.dungeonShare ~= false)
    end
    local ready = core:ready()
    self.layout:SetShown(ready)
    self.layoutRow:SetShown(ready)
    self.homeSection:SetShown(ready)
    self.windowRow:SetShown(self.window ~= nil)
    self.menuRow:SetShown(self.window ~= nil and settings ~= nil)
    self.menuToggle:SetChecked(settings and settings.railWide == true)
    if self.window then
        local width, height = self.window.size()
        local selected
        for _, preset in ipairs(View.windowPresets) do
            if preset[2] == width and preset[3] == height then
                selected = preset[1]
            end
        end
        self.windowSize.select(selected)
    end
    local getKey = _G.GetBindingKey
    local key = type(getKey) == "function" and getKey("VIPERIUM_TOGGLE")
    local getText = _G.GetBindingText
    if type(key) == "string" and type(getText) == "function" then
        key = getText(key, "KEY_") or key
    end
    Theme.setText(self.binding, type(key) == "string" and key or L.optionsShortcutNone)
    self.binding:SetTextColor(unpack(type(key) == "string" and colors.goldTitle or colors.muted))
    self.minimapRow:SetShown(self.window ~= nil and self.window.hasMinimap())
    self.minimapToggle:SetChecked(not (settings and settings.minimapHidden))
    self:arrange()
end
