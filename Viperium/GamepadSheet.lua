local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- «Altro», the sheet that Y opens from the right: first what can be done with
-- the chosen row, whose buttons the cross does not visit one by one, then the
-- choices of the page, without the answers that are all there to see (`inSight`). Its rows press the controls of the page or turn them, so
-- it adds nothing of its own. It lies over the window like every other board,
-- and the joystick moves in it the same way.
local Sheet = { width = 360, row = 44, most = 9 }
addon.GamepadSheet = Sheet

-- The words of the chosen row: the first of its texts on the left.
local function title(stop)
    local best, left
    for _, region in ipairs({ stop.control:GetRegions() }) do
        if region:GetObjectType() == "FontString" and region:IsShown() then
            local text, at = region:GetText(), region:GetLeft()
            if text and text ~= "" and at and (not left or at < left - 1) then
                best, left = text, at
            end
        end
    end
    return best
end

local function selected(control)
    return control.selected
end

-- { caption, control, value } of what the sheet offers now.
local function entries()
    local Page = addon.GamepadPage
    local found, stop = Page.found, Page.chosen
    local own, page, gold = {}, {}, Page.golden()
    if Page.covered or Page.ui.board or not found then
        return own, page
    end
    local inner = stop and stop.inner or {}
    for _, other in ipairs(stop and stop.on and found.stops or {}) do
        -- From one button of a row, all those of the row.
        inner = other.control == stop.on and other.inner or inner
    end
    for _, control in ipairs(inner) do
        local caption = Page.caption(control)
        if control ~= gold and caption then
            own[#own + 1] = { caption, control }
        end
    end
    for _, other in ipairs(found.stops) do
        local control = other.control
        if
            not other.scroll
            and not other.on
            and other ~= stop
            and control ~= gold
            and not control.inSight
        then
            local caption = Page.caption(control)
            if control.viperiumChoices and caption then
                page[#page + 1] = { caption, control, turned = true }
            elseif control.caption and control.GetChecked then
                page[#page + 1] = { control.caption:GetText(), control, checked = control.GetChecked }
            elseif caption and type(control.selected) == "boolean" then
                page[#page + 1] = { caption, control, checked = selected }
            elseif caption then
                page[#page + 1] = { caption, control }
            end
        end
    end
    -- What a page made for the joystick keeps only here; `own` is of the chosen row.
    local view = Page.ui.activeView
    local more = view and view.more
    for _, entry in ipairs(type(more) == "function" and more(view) or more or {}) do
        local part = entry.own and own or page
        part[#part + 1] = entry
    end
    while #own + #page > Sheet.most and page[1] do
        table.remove(page)
    end
    return own, page
end

--- Whether there is anything to show.
function Sheet.any()
    local own, page = entries()
    return own[1] ~= nil or page[1] ~= nil
end

local function write(row, entry)
    local control = entry[2]
    row.entry, row.control = entry, control
    Theme.setText(row.label, entry.turned and addon.GamepadPage.caption(control) or entry[1])
    local value = ""
    if entry.turned then
        value = "‹  ›"
    elseif entry.checked then
        value = entry.checked(control) and L.gamepadPage.on or L.gamepadPage.off
    end
    Theme.setText(row.value, value)
    row.turn = entry.turned
            and function(step)
                local moved = addon.ChoiceList.turn(control, step)
                write(row, entry)
                return moved
            end
        or nil
end

local function press(row)
    local entry, control = row.entry, row.control
    if entry.checked then
        control:Click("LeftButton")
        return write(row, entry)
    end
    Sheet.shade:Hide()
    addon.GamepadPage.click(control)
end

local function build(window)
    local shade = CreateFrame("Frame", nil, window)
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.shadeWindow(shade)
    local card = CreateFrame("Frame", nil, shade)
    card:SetPoint("TOPRIGHT", -Theme.sizes.frame, -Theme.sizes.frame)
    card:SetPoint("BOTTOMRIGHT", -Theme.sizes.frame, Theme.sizes.frame)
    card:SetWidth(Sheet.width)
    Theme.raise(card, colors.window)
    card.title = Theme.text(card, "bar", colors.goldBright)
    card.title:SetPoint("TOPLEFT", 20, -20)
    card.title:SetPoint("RIGHT", -20, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.page = Theme.text(card, "panel", colors.muted)
    card.page:SetText(L.gamepadPage.page)
    card.rows = {}
    shade:Hide()
    shade:SetScript("OnHide", function()
        shade:Hide()
    end)
    -- Always from the first answer: on another page the same row does something else.
    shade.fresh = true
    Sheet.shade, Sheet.card = shade, card
end

local function rowAt(index)
    local card = Sheet.card
    local row = card.rows[index]
    if not row then
        row = Theme.surface(card, press)
        row.verb = L.gamepadPage.choose
        row:SetSize(Sheet.width - 32, Sheet.row)
        Theme.roundSurface(row, colors.divider)
        row.value = Theme.text(row, "body", colors.goldTitle)
        row.value:SetPoint("RIGHT", -12, 0)
        row.label = Theme.text(row, "body", colors.text)
        row.label:SetPoint("LEFT", 12, 0)
        row.label:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        card.rows[index] = row
    end
    return row
end

--- Takes it away with the joystick.
function Sheet.close()
    if Sheet.shade then
        Sheet.shade:Hide()
    end
end

--- Opens it, when there is something in it.
function Sheet.open()
    local own, page = entries()
    if not own[1] and not page[1] then
        return
    end
    local Page = addon.GamepadPage
    if not Sheet.shade then
        build(Page.ui.frame)
    end
    local card, y = Sheet.card, 62
    local _, stop = Page.current()
    local data = stop and stop.control.data
    Theme.setText(card.title, own[1] and (title(stop) or data and data.name) or L.gamepadPage.more)
    card.page:SetShown(own[1] ~= nil and page[1] ~= nil)
    local index = 0
    for part, list in ipairs({ own, page }) do
        if part == 2 and own[1] and list[1] then
            card.page:ClearAllPoints()
            card.page:SetPoint("TOPLEFT", 20, -(y + 10))
            y = y + 38
        end
        for _, entry in ipairs(list) do
            index = index + 1
            local row = rowAt(index)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 16, -y)
            write(row, entry)
            row:Show()
            y = y + Sheet.row + 6
        end
    end
    for extra = index + 1, #card.rows do
        card.rows[extra]:Hide()
    end
    Sheet.shade:Show()
end
