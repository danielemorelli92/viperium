local _, addon = ...
-- What the player clicks or writes in: buttons, links, fields, choices,
-- switches. Each one is a `Theme.x` that builds it; where its state changes, a
-- `Theme.setX` or `Theme.selectX` beside it.
local Theme = addon.Theme
local hex, colors, sizes = Theme.hex, Theme.colors, Theme.sizes

-- With the joystick ---------------------------------------------------------

-- A group of adjacent options is one thing for who plays with the joystick
-- (GamepadStops.lua): group.turn(1 or -1) presses the option after or before
-- the chosen one and returns whether there is one. `views` is a row of names
-- that changes what the page shows, and goes round.
function Theme.turning(group, options, chosen, views)
    group.views = views
    function group.turn(step)
        local shown, at = {}, nil
        for _, option in ipairs(options()) do
            if option:IsShown() and option:IsEnabled() then
                shown[#shown + 1] = option
                at = chosen(option) and #shown or at
            end
        end
        local wanted = at and at + step or 1
        if group.views and #shown > 1 then
            wanted = (wanted - 1) % #shown + 1
        end
        if not shown[wanted] or wanted == at then
            return false
        end
        shown[wanted]:Click("LeftButton")
        return true
    end
end

-- Buttons ------------------------------------------------------------------

function Theme.surface(parent, onClick)
    local control = CreateFrame("Button", nil, parent)
    local fill = Theme.rectangle(control, colors.surface)
    fill:SetAllPoints()
    local edge = Theme.rectangle(control, colors.divider, "BORDER")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    Theme.pixelSize(edge, "SetHeight", 1)
    local lip = Theme.rectangle(control, { 0.78, 0.82, 0.60, 0.10 }, "BORDER")
    lip:SetPoint("TOPLEFT", 1, 0)
    lip:SetPoint("TOPRIGHT", -1, 0)
    Theme.pixelSize(lip, "SetHeight", 1)
    local hover = Theme.rectangle(control, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    control:SetHighlightTexture(hover, "BLEND")
    control:SetScript("OnClick", onClick)
    control.fill, control.edge, control.lip, control.hover = fill, edge, lip, hover
    return control
end

function Theme.button(parent, label, width, height, onClick, centered)
    local control = Theme.surface(parent, onClick)
    control:SetSize(width, height)
    local text = Theme.label(control, "GameFontHighlight")
    local inset = centered and 5 or 10
    text:SetPoint("TOPLEFT", inset, 0)
    text:SetPoint("BOTTOMRIGHT", -inset, 0)
    if centered then
        text:SetJustifyH("CENTER")
    end
    text:SetWordWrap(false)
    control:SetFontString(text)
    control:SetNormalFontObject("GameFontHighlight")
    control:SetDisabledFontObject("GameFontDisable")
    control:SetText(label)
    control.label = text
    return control
end

-- Button kinds: primary (gold gradient, dark bold text), secondary (dark
-- green with a gold border) and red. `chosen` is an answer already given,
-- `waiting` one that something else has to confirm, `remove` a secondary button
-- that takes something away, `plain` a word without a box, for the second
-- action of a row. `off` is the look of all of them while they do nothing.
Theme.buttonStyles = {
    primary = { fill = hex("#C59A55"), top = hex("#F1D9A0"), edge = hex("#2A1F0E"), text = hex("#1A140A") },
    secondary = { fill = hex("#1B2A24"), edge = hex("#9C7F48"), text = hex("#F4EEDC") },
    red = { fill = hex("#7E2219"), edge = hex("#C0533F"), text = hex("#FFFFFF") },
    chosen = { fill = colors.selected, edge = colors.selectedEdge, text = colors.selectedText },
    waiting = { fill = hex("#3A3018"), edge = hex("#C1A36A"), text = hex("#F1DDA8") },
    remove = { fill = hex("#1B2A24"), edge = hex("#9C7F48"), text = colors.dangerText },
    plain = { text = colors.goldTitle },
    off = { fill = hex("#121A16"), edge = colors.divider, text = colors.placeholder },
}

-- Draws a button as its kind, or as one that is off.
local function paint(control)
    local styles = Theme.buttonStyles
    local style = styles[control.kind] or styles.secondary
    local boxed = style.fill ~= nil
    if not control:IsEnabled() then
        style = styles.off
    end
    if boxed and style.top then
        Theme.gradient(control.fill, style.fill, style.top)
    else
        -- The shades of a gradient stay on the texture until they are replaced.
        control.fill:SetVertexColor(1, 1, 1, 1)
        control.fill:SetColorTexture(unpack(boxed and style.fill or { 0, 0, 0, 0 }))
    end
    if boxed then
        if control.edges then
            Theme.setOutline(control.edges, style.edge)
        else
            control.edges = Theme.roundLine(control, style.edge, control:GetHeight())
        end
    end
    if control.edges then
        Theme.showOutline(control.edges, boxed)
    end
    control.edge:Hide()
    control.lip:SetShown(boxed and style.top ~= nil)
    control.label:SetTextColor(unpack(style.text))
end

-- The buttons that paint themselves again when they are turned on or off.
local painted = setmetatable({}, { __mode = "k" })

function Theme.styleButton(control, kind, keepFont)
    if not keepFont then
        Theme.buttonFont(control, "button")
    end
    control.kind = kind
    if not painted[control] then
        Theme.roundFill(control.fill, control:GetHeight())
        Theme.roundFill(control.hover, control:GetHeight())
        control.lip:SetPoint("TOPLEFT", 5, 0)
        control.lip:SetPoint("TOPRIGHT", -5, 0)
        painted[control] = true
        Theme.listen(control, "OnEnable", paint)
        Theme.listen(control, "OnDisable", paint)
    end
    paint(control)
    return control
end

--- Turns a button on or off. `reason`, one sentence, says under the pointer
--- why it is off and what turns it on.
function Theme.allow(control, allowed, reason)
    control:SetEnabled(allowed and true or false)
    Theme.offReason(control, not allowed and reason or nil)
end

-- A token button: 36 high by default, compact buttons pass 28 to 32.
function Theme.actionButton(parent, kind, caption, width, onClick, height)
    local control = Theme.button(parent, caption, width, height or sizes.button, onClick, true)
    return Theme.styleButton(control, kind)
end

function Theme.primaryButton(parent, caption, width, onClick)
    local control = Theme.button(parent, caption, width, 34, onClick, true)
    Theme.styleButton(control, "primary", true)
    control:SetNormalFontObject("GameFontBlack")
    return control
end

function Theme.iconButton(parent, name, caption, size, onClick)
    local control = Theme.button(parent, "", size, size, onClick, true)
    control.tooltip = caption
    -- What B presses (GamepadPage.lua).
    control.leadsBack = name == "close" and "close" or nil
    Theme.roundFill(control.fill, size)
    Theme.roundFill(control.hover, size)
    control.edge:Hide()
    control.lip:Hide()
    control.icon = Theme.icon(control, name, size - 7)
    control.icon:SetPoint("CENTER")
    local function dim(button)
        button.icon:SetAlpha(button:IsEnabled() and 1 or 0.35)
    end
    control:SetScript("OnEnable", dim)
    control:SetScript("OnDisable", dim)
    Theme.hint(control, function(button)
        return button.tooltip
    end)
    return control
end

-- Links --------------------------------------------------------------------

-- A bare text button in title gold, for breadcrumbs and "open" links.
function Theme.link(parent, caption, onClick)
    local control = Theme.button(parent, caption, 80, 24, onClick)
    control.fill:SetColorTexture(0, 0, 0, 0)
    control.edge:Hide()
    control.lip:Hide()
    control.hover:SetColorTexture(0, 0, 0, 0)
    control.label:ClearAllPoints()
    control.label:SetPoint("LEFT")
    Theme.buttonFont(control, "body")
    control.label:SetTextColor(unpack(colors.goldTitle))
    control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 4)
    return control
end

function Theme.setLink(control, caption)
    control:SetText(caption)
    Theme.setText(control.label, caption)
    control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 4)
end

--- The ways back that pages show (ShellBack.lua), and what is told when one of
--- them comes or goes.
Theme.backLinks, Theme.backChanged = {}, nil

function Theme.leadsBack(control, page)
    local function tell()
        if Theme.backChanged then
            Theme.backChanged()
        end
    end
    control.leadsBack = "link"
    table.insert(Theme.backLinks, control)
    local watched = page or control
    watched:HookScript("OnShow", tell)
    watched:HookScript("OnHide", tell)
    return control
end

--- A breadcrumb: a gold back link with an arrow glyph, then "/ title".
--- The link keeps `caption` as its text; set the trail with setText.
function Theme.backLink(parent, caption, onClick, page)
    local link = Theme.button(parent, caption, 90, 24, onClick)
    link.fill:SetColorTexture(0, 0, 0, 0)
    link.edge:Hide()
    link.lip:Hide()
    link.glyph = Theme.icon(link, "left", 12, colors.goldTitle)
    link.glyph:SetPoint("LEFT", 0, 0)
    link.label:ClearAllPoints()
    link.label:SetPoint("LEFT", 15, 0)
    Theme.buttonFont(link, "body")
    link.label:SetTextColor(unpack(colors.goldTitle))
    link:SetWidth(math.ceil(Theme.textWidth(link.label, 7)) + 20)
    link.page = page
    Theme.leadsBack(link, page and parent)
    link.trail = Theme.text(parent, "body", colors.text)
    link.trail:SetPoint("LEFT", link, "RIGHT", 6, 0)
    link.trail:SetWordWrap(false)
    return link
end

local function drawTrail(link)
    local title = link.title or ""
    Theme.setText(link.trail, (title == "" or link.barred) and title or "|cffb3bfb0/|r  " .. title)
end

function Theme.setTrail(link, title)
    link.title = title
    drawTrail(link)
end

--- The link back of a whole page. In the window "Indietro" of the bar takes its
--- place and only the title is left. Where the page has the same title under it, the
--- page moves up by `lift` into its row; `top` is where it stands without the bar.
function Theme.pageBack(parent, caption, onClick, lift, top)
    local link = Theme.backLink(parent, caption, onClick, true)
    link.lift, link.top = lift, top or 0
    return link
end

-- The link, its title and its page as the bar leaves them.
local function placeBack(link)
    local barred, lifted = link.barred or false, link.barred and link.lift
    link:SetShown(not barred and not link.off)
    if lifted or link.raised then
        link:GetParent():SetPoint("TOPLEFT", 0, link.top + (lifted or 0))
        link.raised = lifted
    end
    link.trail:SetShown(not lifted)
    link.trail:ClearAllPoints()
    link.trail:SetPoint("LEFT", link, barred and "LEFT" or "RIGHT", barred and 0 or 6, 0)
    drawTrail(link)
end

--- A page whose first look has no way back turns its link off there.
function Theme.showBack(link, shown)
    link.off = not shown
    link:SetShown(shown and not link.barred)
    if Theme.backChanged then
        Theme.backChanged()
    end
end

--- How much the page moves up now: none where the row of the link holds more.
function Theme.liftBack(link, lift)
    if link.lift ~= lift then
        link.lift = lift
        placeBack(link)
    end
end

function Theme.hideBack(link, barred)
    if (link.barred or false) ~= barred then
        link.barred = barred
        placeBack(link)
    end
end

-- Fields -------------------------------------------------------------------

-- A letter with an accent takes two bytes: the services count bytes, and a
-- field that counts only letters would accept a text they refuse. One byte
-- more, because the client may count the end of the text too.
local function limitBytes(field, limit)
    field.letterLimit = limit
    if field.SetMaxBytes then
        field:SetMaxBytes(limit + 1)
    end
end
Theme.limitBytes = limitBytes

--- A window of ours that opens over a page or over the game and takes the
--- clicks for itself: the joystick moves in the one that is open
--- (GamepadPage.lua).
Theme.windows = {}

function Theme.overPages(frame)
    Theme.windows[#Theme.windows + 1] = frame
end

--- Whether the text of a field changed by hand: with the keyboard, which the
--- client tells, or with the letters of the joystick (Letters.lua).
function Theme.typed(field, typed)
    local joystick = field.byJoystick
    field.byJoystick = nil
    return typed or joystick or false
end

--- Puts the keyboard in a field of ours: the one way to do it. While the
--- player has the chat open with the gamepad interface the field waits for a
--- press (GameWindows.chatFocused). With the joystick in the window there is no
--- keyboard: the letters open instead.
function Theme.focus(field)
    local page = addon.GamepadPage
    if page and page.ui and page.write(field) then
        return
    elseif not addon.GameWindows.chatFocused() then
        field:SetFocus()
    end
end

-- A flat dark text field with an optional placeholder.
function Theme.textField(parent, width, placeholder, limit)
    local field = CreateFrame("EditBox", nil, parent)
    field:SetSize(width or 120, 34)
    field:SetAutoFocus(false)
    field:SetMaxLetters(limit or 80)
    limitBytes(field, limit or 80)
    field:SetFontObject(Theme.fontObject("body") or "GameFontHighlight")
    if field.SetTextInsets then
        field:SetTextInsets(10, 8, 0, 0)
    end
    field.edges = select(2, Theme.roundBox(field, colors.content, hex("#6B5A36")))
    field.placeholder = Theme.text(field, "body", hex("#7F8A80"))
    field.placeholder:SetPoint("LEFT", 10, 0)
    field.placeholder:SetText(placeholder or "")
    field:HookScript("OnTextChanged", function(box)
        field.placeholder:SetShown((box:GetText() or "") == "")
    end)
    field:SetScript("OnEscapePressed", field.ClearFocus)
    field:SetScript("OnEnterPressed", field.ClearFocus)
    return field
end

function Theme.input(parent, width, limit, height)
    local input = CreateFrame("EditBox", nil, parent)
    input:SetSize(width or 120, height or 30)
    input.fill, input.edges = Theme.roundBox(input, colors.well, colors.wellEdge, height)
    input:SetFontObject(Theme.fontObject("body") or "ChatFontNormal")
    input:SetTextColor(unpack(colors.text))
    if input.SetTextInsets then
        input:SetTextInsets(9, 9, 0, 0)
    end
    input:SetAutoFocus(false)
    input:SetMaxLetters(limit or 80)
    limitBytes(input, limit or 80)
    input:EnableMouse(true)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEditFocusGained", function()
        Theme.setOutline(input.edges, colors.selectedEdge)
    end)
    input:SetScript("OnEditFocusLost", function()
        Theme.setOutline(input.edges, colors.wellEdge)
    end)
    return input
end

--- A - value + stepper. `onStep(delta)` receives -1 or 1.
function Theme.stepper(parent, onStep, width)
    local stepper = CreateFrame("Frame", nil, parent)
    function stepper.turn(delta)
        local control = delta < 0 and stepper.less or stepper.more
        local able = control:IsEnabled() and true or false
        control:Click("LeftButton")
        return able
    end
    stepper:SetSize(width or 96, 30)
    Theme.roundFill(Theme.rectangle(stepper, colors.well))
    local function side(caption, delta, point)
        local control = Theme.button(stepper, caption, 30, 30, function()
            onStep(delta)
        end, true)
        control.edge:Hide()
        control.lip:Hide()
        control.label:SetTextColor(unpack(colors.goldTitle))
        control:SetPoint(point)
        return control
    end
    stepper.less = side("-", -1, "LEFT")
    stepper.more = side("+", 1, "RIGHT")
    Theme.roundEnds({ stepper.less, stepper.more })
    stepper.less.fill:SetColorTexture(unpack(colors.header))
    stepper.more.fill:SetColorTexture(unpack(colors.header))
    -- One box with two lines in it, over the two buttons.
    local frame = CreateFrame("Frame", nil, stepper)
    frame:SetAllPoints()
    frame:SetFrameLevel((stepper.less:GetFrameLevel() or 1) + 2)
    Theme.roundLine(frame, colors.wellEdge)
    Theme.line(stepper.less, "RIGHT", colors.wellEdge, 1, "ARTWORK")
    Theme.line(stepper.more, "LEFT", colors.wellEdge, 1, "ARTWORK")
    stepper.value = Theme.text(stepper, "body", colors.text)
    stepper.value:SetPoint("CENTER")
    stepper.value:SetJustifyH("CENTER")
    return stepper
end

function Theme.setStepper(stepper, value, minimum, maximum)
    local function allow(side, allowed)
        side:SetEnabled(allowed)
        if allowed then
            side.label:SetTextColor(unpack(colors.goldTitle))
        end
    end
    Theme.setText(stepper.value, tostring(value))
    allow(stepper.less, minimum == nil or value > minimum)
    allow(stepper.more, maximum == nil or value < maximum)
end

-- Choices ------------------------------------------------------------------

-- A clickable chip with the same fields as Theme.chip, for filter toggles.
function Theme.chipButton(parent, style, text, onClick)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(sizes.chip + 4)
    chip.fill, chip.edges = Theme.roundBox(chip, colors.content, colors.gold, sizes.chip)
    chip.label = Theme.text(chip, "chip")
    chip.label:SetPoint("CENTER")
    chip.label:SetWordWrap(false)
    chip:SetFontString(chip.label)
    local hover = Theme.rectangle(chip, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    Theme.roundFill(hover, sizes.chip)
    chip:SetHighlightTexture(hover, "BLEND")
    chip:SetScript("OnClick", onClick)
    Theme.setChip(chip, style, text or "")
    chip:SetText(text or "")
    return chip
end

-- A filter toggle drawn as a chip: gold when selected, grey otherwise.
function Theme.filterChip(parent, caption, width, onClick, height)
    local control = Theme.button(parent, caption, width, height or 26, onClick, true)
    control.lip:Hide()
    control.edge:Hide()
    Theme.roundFill(control.fill)
    Theme.roundFill(control.hover)
    control.edges = Theme.roundLine(control, colors.gold)
    Theme.buttonFont(control, "meta")
    Theme.selectFilterChip(control, false)
    return control
end

function Theme.selectFilterChip(control, selected)
    local palette = Theme.chipStyles[selected and "gold" or "grey"]
    control.fill:SetColorTexture(unpack(palette[1]))
    Theme.setOutline(control.edges, palette[2])
    control.label:SetTextColor(unpack(palette[3]))
    control.selected = selected
end

-- A segmented control: adjacent buttons in a gold frame, the current one on
-- the selection fill. items are { key, caption } pairs; captions can change.
function Theme.segmentedBar(parent, height, onSelect)
    local group = CreateFrame("Frame", nil, parent)
    group:SetHeight(height or 34)
    group.edges = Theme.roundLine(group, colors.frame, nil, "OVERLAY")
    group.buttons, group.order = {}, {}
    Theme.turning(group, function()
        local options = {}
        for index, key in ipairs(group.order) do
            options[index] = group.buttons[key]
        end
        return options
    end, function(option)
        return option.selected
    end, true)
    function group.set(_, items)
        local x = 1
        for _, control in pairs(group.buttons) do
            control:Hide()
        end
        group.order = {}
        for index, item in ipairs(items) do
            local key, caption = item[1], item[2]
            local control = group.buttons[key]
            if not control then
                control = Theme.button(group, caption, 60, group:GetHeight() - 2, function()
                    onSelect(key)
                end, true)
                control.edge:Hide()
                control.lip:Hide()
                Theme.buttonFont(control, "body")
                control.separator = Theme.line(control, "RIGHT", hex("#6B5A36"))
                group.buttons[key] = control
            end
            Theme.setText(control.label, caption)
            control:SetText(caption)
            control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 26)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", x, -1)
            control.separator:SetShown(index < #items)
            control:Show()
            x = x + control:GetWidth()
            group.order[index] = key
        end
        local shown = {}
        for index, key in ipairs(group.order) do
            shown[index] = group.buttons[key]
        end
        Theme.roundEnds(shown)
        group:SetWidth(x + 1)
        group:select(group.current)
    end
    function group.select(_, key)
        group.current = key
        for name, control in pairs(group.buttons) do
            local selected = name == key
            control.selected = selected
            control.fill:SetColorTexture(unpack(selected and colors.selected or { 0, 0, 0, 0 }))
            control.label:SetTextColor(unpack(selected and colors.selectedText or colors.secondary))
        end
    end
    return group
end

-- A segmented control: adjacent options in one gold outline, the chosen one
-- on the selection fill. items = { { key, caption }, ... }.
function Theme.segmented(parent, items, onSelect, height)
    local control = CreateFrame("Frame", nil, parent)
    control:SetHeight(height or 34)
    control.edges = Theme.roundLine(control, colors.frame, nil, "OVERLAY")
    control.buttons, control.order = {}, {}
    Theme.turning(control, function()
        return control.order
    end, function(option)
        return option.key == control.selected
    end, true)
    local left = 1
    for _, item in ipairs(items) do
        local key = item[1]
        local option = Theme.button(control, item[2], 60, (height or 34) - 2, function()
            onSelect(key)
        end, true)
        option.edge:Hide()
        option.lip:Hide()
        option.fill:SetColorTexture(0, 0, 0, 0)
        option.key = key
        Theme.buttonFont(option, "body")
        control.buttons[key] = option
        control.order[#control.order + 1] = option
    end
    function control.layout()
        local shown = {}
        left = 1
        for _, option in ipairs(control.order) do
            if option:IsShown() then
                option:SetWidth(math.max(44, math.ceil(Theme.textWidth(option.label, 7)) + 26))
                option:ClearAllPoints()
                option:SetPoint("TOPLEFT", left, -1)
                left = left + option:GetWidth()
                shown[#shown + 1] = option
            end
        end
        Theme.roundEnds(shown)
        control:SetWidth(left + 1)
    end
    function control.select(key)
        control.selected = key
        for optionKey, option in pairs(control.buttons) do
            local chosen = optionKey == key
            option.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
            option.label:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
        end
    end
    function control.rename(key, text)
        local option = control.buttons[key]
        if option and option:GetText() ~= text then
            option:SetText(text)
            control.layout()
        end
    end
    control.layout()
    return control
end

local choicePalette = {
    chip = {
        on = { hex("#3A3018"), hex("#C1A36A"), hex("#F1DDA8") },
        off = { colors.well, hex("#4E5E4C"), colors.secondary },
    },
    joined = {
        on = { colors.selected, colors.selected, colors.selectedText },
        off = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, colors.secondary },
    },
}

--- A group of choices. `joined` draws the segmented strip of the mockup
--- (one gold frame, thin separators) and shrinks the segments to fit;
--- otherwise each choice is a chip and the chips wrap to new rows.
function Theme.choices(parent, captions, onSelect, joined, height)
    local group = CreateFrame("Frame", nil, parent)
    group.joined, group.buttons = joined == true, {}
    group.rowHeight = height or (joined and 32 or 30)
    group:SetHeight(group.rowHeight)
    if group.joined then
        group.frame = Theme.roundLine(group, colors.frame)
    end
    for index, caption in ipairs(captions) do
        local control = Theme.button(group, caption, 60, group.rowHeight, function()
            onSelect(index)
        end, true)
        control.edge:Hide()
        control.lip:Hide()
        if not group.joined then
            Theme.roundFill(control.fill)
            Theme.roundFill(control.hover)
            control.edges = Theme.roundLine(control, colors.divider)
        elseif index > 1 then
            control.separator = Theme.line(control, "LEFT", colors.wellEdge, 1, "ARTWORK")
        end
        Theme.buttonFont(control, "body")
        group.buttons[index] = control
    end
    if group.joined then
        Theme.roundEnds(group.buttons)
    end
    Theme.turning(group, function()
        return group.buttons
    end, function(option)
        return option == group.buttons[group.selected]
    end)
    Theme.selectChoice(group, nil)
    return group
end

function Theme.selectChoice(group, selected)
    group.selected = selected
    local palette = group.joined and choicePalette.joined or choicePalette.chip
    for index, control in ipairs(group.buttons) do
        local style = index == selected and palette.on or palette.off
        control.fill:SetColorTexture(unpack(style[1]))
        if not group.joined then
            Theme.setOutline(control.edges, style[2])
        end
        control.label:SetTextColor(unpack(control:IsEnabled() and style[3] or colors.placeholder))
    end
end

--- Places the choices within `width`; returns the height used.
function Theme.layoutChoices(group, width)
    local natural, shown = {}, {}
    for _, control in ipairs(group.buttons) do
        if control:IsShown() then
            shown[#shown + 1] = control
            natural[#shown] = math.ceil(Theme.textWidth(control.label, 7)) + (group.joined and 26 or 22)
        end
    end
    local gap, x, y, rows = group.joined and 0 or 6, 0, 0, 1
    local total = 0
    for _, value in ipairs(natural) do
        total = total + value
    end
    total = total + gap * math.max(0, #natural - 1)
    local scale = group.joined and width and total > width and width / total or 1
    for index, control in ipairs(shown) do
        local size = math.max(28, math.floor(natural[index] * scale))
        if not group.joined and width then
            size = math.max(28, math.min(size, math.floor(width)))
        end
        if not group.joined and width and x > 0 and x + size > width then
            x, y, rows = 0, y - group.rowHeight - 6, rows + 1
        end
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        control:SetWidth(size)
        x = x + size + gap
    end
    local height = rows * group.rowHeight + (rows - 1) * 6
    group:SetSize(group.joined and math.max(1, x) or (width or x), height)
    return height
end

--- Places the choices on one line that fills `width`, each with the room its
--- words need; where they do not fit, as layoutChoices. Returns the height used.
function Theme.fillChoices(group, width)
    local gap, padding = group.joined and 0 or 6, group.joined and 20 or 14
    local needed, total = {}, gap * (#group.buttons - 1)
    for index, control in ipairs(group.buttons) do
        needed[index] = math.ceil(Theme.textWidth(control.label, 7)) + padding
        total = total + needed[index]
    end
    if total > width then
        return Theme.layoutChoices(group, width)
    end
    local spare, x = (width - total) / #group.buttons, 0
    for index, control in ipairs(group.buttons) do
        local right = index == #group.buttons and width or math.floor(x + needed[index] + spare)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, 0)
        control:SetWidth(right - x)
        x = right + gap
    end
    group:SetSize(width, group.rowHeight)
    return group.rowHeight
end

--- A themed check box: a dark well with a gold check mark. The control is a
--- CheckButton; SetChecked and clicks keep the mark in step.
function Theme.checkbox(parent, size)
    local control = CreateFrame("CheckButton", nil, parent)
    size = size or 18
    control:SetSize(size, size)
    Theme.hideArt(control)
    control.well = Theme.rectangle(control, colors.well, "BORDER")
    control.well:SetAllPoints()
    Theme.roundFill(control.well, size)
    control.edges = Theme.roundLine(control, colors.frame, size, "ARTWORK")
    control.mark = control:CreateTexture(nil, "OVERLAY")
    control.mark:SetSize(size - 4, size - 4)
    Theme.setIcon(control.mark, "check", colors.goldTitle)
    control.mark:SetPoint("CENTER")
    control.mark:Hide()
    local hover = control:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    Theme.roundFill(hover, size)
    hover:SetColorTexture(unpack(colors.railHover))
    local base = control.SetChecked
    function control.SetChecked(self, checked)
        base(self, checked)
        self.mark:SetShown(checked and true or false)
    end
    if control.HookScript then
        control:HookScript("OnClick", function(self)
            self.mark:SetShown(self:GetChecked() and true or false)
        end)
    end
    return control
end

-- An on/off switch, 40 by 22: green with the knob right when on.
function Theme.toggle(parent, onToggle)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(40, 22)
    control.fill = Theme.rectangle(control, colors.content, "BORDER")
    control.fill:SetAllPoints()
    Theme.roundFill(control.fill)
    control.edges = Theme.roundLine(control, colors.frame, nil, "ARTWORK")
    control.knob = Theme.rectangle(control, colors.muted, "OVERLAY")
    local unit = Theme.roundFill(control.knob, 16) and Theme.cornerUnit or 1
    control.knob:SetSize(16 * unit, 16 * unit)
    function control.SetChecked(self, checked)
        self.checked = checked and true or false
        local palette = Theme.chipStyles[self.checked and "green" or "grey"]
        self.fill:SetColorTexture(unpack(palette[1]))
        Theme.setOutline(self.edges, self.checked and colors.success or hex("#6B5A36"))
        self.knob:SetColorTexture(unpack(self.checked and colors.successText or hex("#6B7A70")))
        self.knob:ClearAllPoints()
        self.knob:SetPoint(self.checked and "RIGHT" or "LEFT", (self.checked and -3 or 3) * unit, 0)
    end
    function control.GetChecked(self)
        return self.checked
    end
    control:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if onToggle then
            onToggle(self.checked)
        end
    end)
    control:SetChecked(false)
    return control
end
