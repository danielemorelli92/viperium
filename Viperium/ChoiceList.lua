local _, addon = ...
local Theme, Widgets = addon.Theme, addon.Widgets
local colors = Theme.colors

-- The dropdowns of the addon. They are the client's own control; with the
-- gamepad interface, where a menu of the client opened by an addon ends in a
-- refused action (GameWindows.lua), the same choices open in a list of ours.
-- The pages describe a menu once, in the client's way, and both show it.
local List = { row = 26, widest = 340, tallest = 320 }
addon.ChoiceList = List

local clear = { 0, 0, 0, 0 }

-- Takes down what a page writes in a menu: the part of the client's
-- description that the addon uses.
local function collect(generate, control)
    local entries, description = {}, {}
    local function add(kind, text, act, data, chosen)
        entries[#entries + 1] = { kind = kind, text = text, act = act, data = data, chosen = chosen }
    end
    function description.CreateTitle(_, text)
        add("title", text)
    end
    function description.CreateButton(_, text, act, data)
        add("button", text, act, data)
    end
    function description.CreateRadio(_, text, chosen, act, data)
        add("radio", text, act, data, chosen)
    end
    function description.CreateCheckbox(_, text, chosen, act, data)
        add("checkbox", text, act, data, chosen)
    end
    -- The list always scrolls when it is long.
    function description.SetScrollMode() end
    generate(control, description)
    return entries
end

local function build()
    local screen = CreateFrame("Button")
    screen:SetScript("OnClick", List.close)
    -- The window closed with the list open: it does not come back with it.
    screen:SetScript("OnHide", List.close)
    -- The page may go away under the open list. `host`: the page of a control that
    -- is never in sight, which only «Altro» opens.
    screen:SetScript("OnUpdate", function()
        local owner = List.owner
        if not owner or not (owner.host or owner):IsVisible() then
            List.close()
        end
    end)
    local menu = CreateFrame("Frame", nil, screen)
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    Theme.roundGround(menu, colors.flyout)
    -- Over the rows, whose grounds reach the corners.
    local over = CreateFrame("Frame", nil, menu)
    over:SetAllPoints()
    over:SetFrameLevel((menu:GetFrameLevel() or 1) + 6)
    Theme.roundLine(over, colors.frame)
    menu.scroll = Widgets.scrollFrame(menu)
    Theme.styleScrollBar(menu.scroll)
    -- On the whole screen there is no bar: the last row fades when others follow.
    menu.fade = over:CreateTexture(nil, "OVERLAY")
    menu.fade:SetPoint("BOTTOMLEFT", 2, 2)
    menu.fade:SetPoint("BOTTOMRIGHT", -2, 2)
    menu.fade:SetHeight(List.row * 1.4)
    Theme.gradient(menu.fade, colors.flyout, { colors.flyout[1], colors.flyout[2], colors.flyout[3], 0 })
    menu.scroll:HookScript("OnVerticalScroll", List.follow)
    screen:Hide()
    List.screen, List.menu, List.rows = screen, menu, {}
end

--- Whether more of it is under what is shown.
function List.follow()
    local menu = List.menu
    local below = menu.scroll.content:GetHeight()
        - (menu.scroll:GetVerticalScroll() or 0)
        - (menu.scroll:GetHeight() or 0)
    menu.fade:SetShown(menu.scroll.ScrollBar:GetAlpha() == 0 and below > 4)
end

local function pick(row)
    local control, entry = List.owner, row.entry
    if not control or not entry.act then
        return
    end
    if entry.kind ~= "checkbox" then
        List.close()
    end
    entry.act(entry.data)
    if control.GenerateMenu then
        control:GenerateMenu()
    end
    if entry.kind == "checkbox" and List.owner == control then
        List.show(control)
    end
end

local function rowAt(index)
    local row = List.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, List.menu.scroll.content)
    row:SetHeight(List.row)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * List.row)
    row:SetPoint("TOPRIGHT", 0, -(index - 1) * List.row)
    row.fill = Theme.rectangle(row, clear)
    row.fill:SetAllPoints()
    local hover = Theme.rectangle(row, colors.railHover, "HIGHLIGHT")
    hover:SetAllPoints()
    row.label = Theme.text(row, "body", colors.text)
    row.label:SetPoint("LEFT", 10, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", pick)
    row.verb = addon.L.gamepadPage.choose
    List.rows[index] = row
    return row
end

-- The window the control is in: a list inside a scrolled page would be cut.
local function window(control)
    local top = control
    while true do
        local parent = top:GetParent()
        if not parent or parent == UIParent then
            return top
        end
        top = parent
    end
end

function List.show(control)
    if not List.screen then
        build()
    end
    local entries = collect(control.viperiumChoices, control)
    if not entries[1] then
        return
    end
    local screen, menu = List.screen, List.menu
    local home, width, first = window(control), control:GetWidth() or 0, nil
    for index, entry in ipairs(entries) do
        local row = rowAt(index)
        local chosen = entry.chosen ~= nil and entry.chosen(entry.data) and true or false
        row.entry = entry
        Theme.setText(row.label, entry.text)
        row.label:SetTextColor(
            unpack(
                entry.kind == "title" and colors.goldTitle or chosen and colors.selectedText or colors.text
            )
        )
        row.fill:SetColorTexture(unpack(chosen and colors.selected or clear))
        row:EnableMouse(entry.kind ~= "title")
        row:Show()
        width = math.max(width, (Theme.textWidth(row.label, 14) or 0) + 48)
        first = first or chosen and index or nil
    end
    for index = #entries + 1, #List.rows do
        List.rows[index]:Hide()
    end
    -- On the whole screen, for the joystick, as large as the rest of the page.
    local stage = addon.GamepadStage
    local zoom = home == addon.GameWindows.ui.frame and addon.GameWindows.ui.stage and stage.zoom or 1
    -- A row of a form opens it over what stands beside the rows (PadForm.lua).
    local over = zoom > 1 and control.listOver
    menu:SetScale(zoom)
    width = over and over:GetWidth() / zoom or math.min(width / zoom, List.widest)
    local height = #entries * List.row
    local visible = math.min(height, over and over:GetHeight() / zoom - 8 or List.tallest)
    -- Room for the scroll bar only when there is one.
    local bar = height > visible and zoom == 1 and 24 or 4
    menu.scroll.ScrollBar:SetAlpha(zoom == 1 and 1 or 0)
    screen:SetParent(home)
    screen:SetFrameStrata("FULLSCREEN_DIALOG")
    screen:ClearAllPoints()
    screen:SetAllPoints(home)
    menu:SetFrameLevel((screen:GetFrameLevel() or 1) + 5)
    menu:SetSize(width, visible + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", over or control, over and "TOPLEFT" or "BOTTOMLEFT", 0, over and 0 or -2)
    menu.scroll:ClearAllPoints()
    menu.scroll:SetPoint("TOPLEFT", 4, -4)
    menu.scroll:SetPoint("BOTTOMRIGHT", -bar, 4)
    menu.scroll.content:SetSize(width - bar - 4, height)
    local again = List.owner == control
    List.owner = control
    if not again then
        -- The joystick begins on what is chosen now: A pressed twice changes nothing.
        menu.begin = first and List.rows[first] or nil
    end
    screen:Show()
    if not again then
        menu.scroll:SetVerticalScroll(
            math.max(0, math.min(height - visible, (first or 0) * List.row - visible / 2))
        )
    end
    List.follow()
end

function List.close()
    List.owner = nil
    if List.screen then
        List.screen:Hide()
    end
end

--- Takes the choice after or before the one of `control`, without the list;
--- returns false when there is none.
function List.turn(control, step)
    local entries, at = {}, nil
    for _, entry in ipairs(collect(control.viperiumChoices, control)) do
        if entry.kind == "radio" then
            entries[#entries + 1] = entry
            at = entry.chosen(entry.data) and #entries or at
        end
    end
    local entry = entries[at and at + step or 1]
    if not entry then
        return false
    end
    entry.act(entry.data)
    if control.GenerateMenu then
        control:GenerateMenu()
    end
    return true
end

--- A dropdown of the client inside `parent`: SetupMenu, SetDefaultText and the
--- rest are its own.
function List.dropdown(parent)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    local setup, open = control.SetupMenu, control.SetMenuOpen
    function control:SetupMenu(generate)
        self.viperiumChoices = generate
        return setup(self, generate)
    end
    -- What a press calls, and how the client closes its menu.
    function control:SetMenuOpen(shown)
        local platform = addon.GameWindows.core and addon.GameWindows.core.platform
        if platform and addon.GameWindows.gamepad(platform) then
            if List.owner == self then
                List.close()
            elseif self:IsEnabled() and self.viperiumChoices then
                List.show(self)
            end
        elseif open then
            addon.GameWindows.last = platform and { action = "menu", at = platform:time() or 0 } or nil
            return open(self, shown)
        end
    end
    return control
end
