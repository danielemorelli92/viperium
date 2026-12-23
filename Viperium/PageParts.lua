local _, addon = ...
local Theme, Art = addon.Theme, addon.Art
local colors = Theme.colors

-- Parts shared by the pages without a layout of their own: the notice of an
-- empty list, a row with its picture and the picture band on top of a page.
local Parts = {}
addon.PageParts = Parts

local shade = Theme.hex("#0A0F0D")

local function number(value)
    return type(value) == "number" and value or 0
end

--- The notice of an empty list: a round emblem, what is missing and, below,
--- how to start. It centers itself in `parent`, `top` units below its top edge.
--- notice:say(text, hint) shows it, notice:say(nil) hides it.
function Parts.notice(parent, icon, top)
    top = top or 0
    local notice = CreateFrame("Frame", nil, parent)
    notice:SetPoint("TOPLEFT", 16, -top)
    notice:SetPoint("BOTTOMRIGHT", -16, 0)
    local ring = Theme.disc(notice, 64, colors.frame, "BORDER", 0)
    local fill = Theme.disc(notice, 60, colors.well, "BORDER", 1)
    fill:SetPoint("CENTER", ring)
    local emblem = Theme.icon(notice, icon, 30, colors.gold)
    emblem:SetPoint("CENTER", ring)
    local title = Theme.text(notice, "body", colors.text)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(true)
    -- Anchored before the first measure, or a long text counts as one line.
    title:SetPoint("TOPLEFT")
    title:SetPoint("TOPRIGHT")
    local hint = Theme.text(notice, "meta", colors.muted)
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -6)
    hint:SetJustifyH("CENTER")
    hint:SetWordWrap(true)
    notice.ring, notice.title, notice.hint, notice.emblem = ring, title, hint, emblem

    local function arrange()
        local height = number(notice:GetHeight())
        local texts = number(title:GetStringHeight()) + number(hint:GetStringHeight()) + 6
        -- A low list keeps the words and drops the emblem.
        local pictured = height == 0 or height >= texts + 64 + 14 + 24
        for _, region in ipairs({ ring, fill, emblem }) do
            region:SetShown(pictured)
        end
        local block = texts + (pictured and 64 + 14 or 0)
        -- No room even for the words: the controls of the list speak alone.
        local fits = height == 0 or height >= texts
        title:SetShown(fits)
        hint:SetShown(fits)
        -- A little above the middle, where the eye lands first.
        local y = math.max(10, math.floor((height - block) * 0.42))
        ring:ClearAllPoints()
        ring:SetPoint("TOP", 0, -y)
        title:ClearAllPoints()
        local titleTop = -(y + (pictured and 64 + 14 or 0))
        title:SetPoint("TOPLEFT", 0, titleTop)
        title:SetPoint("TOPRIGHT", 0, titleTop)
    end

    function notice.say(_, text, detail)
        local shown = text ~= nil and text ~= ""
        notice:SetShown(shown)
        Theme.setText(title, shown and text or "")
        Theme.setText(hint, shown and detail or "")
        if shown then
            arrange()
        end
    end

    notice:SetScript("OnSizeChanged", function()
        if notice:IsShown() then
            arrange()
        end
    end)
    notice:Hide()
    return notice
end

--- Places chips from the left edge, on more lines when `width` ends. Returns
--- the height they take.
function Parts.flowChips(chips, x, y, width)
    local left, line, any = 0, 0, false
    for _, chip in ipairs(chips) do
        if chip:IsShown() then
            local size = chip:GetWidth()
            if left > 0 and left + size > width then
                left, line = 0, line + 1
            end
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", x + left, y - line * 26)
            left, any = left + size + 6, true
        end
    end
    return any and (line + 1) * 26 - 6 or 0
end

--- A picture band: band.top holds texts and controls over the picture.
function Parts.band(parent, core, height)
    local band = CreateFrame("Frame", nil, parent)
    band:SetHeight(height)
    band.art = Art.banner(band, core.platform, shade, true)
    band.art:SetPoint("TOPLEFT", 1, -1)
    band.art:SetPoint("BOTTOMRIGHT", -1, 1)
    band.top = CreateFrame("Frame", nil, band)
    band.top:SetAllPoints()
    band.top:SetFrameLevel((band:GetFrameLevel() or 1) + 4)
    band.edges = Theme.outline(band.top, colors.frame)
    --- Draws a picture that ships with Viperium; the same one is kept.
    function band.show(_, file)
        if band.file ~= file then
            band.file = file
            band.art:set({ file = file })
        end
    end
    return band
end

Parts.rowHeight = 72

--- A list row over its picture: title, meta line, a second line for the
--- prizes, and chips on the right.
function Parts.pictureRow(parent, core, onClick)
    local row = Parts.band(parent, core, Parts.rowHeight)
    Theme.setOutline(row.edges, colors.panelEdge)
    local control = CreateFrame("Button", nil, row.top)
    control:SetAllPoints()
    control:SetScript("OnClick", onClick)
    local hover = Theme.rectangle(control, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    control:SetScript("OnEnter", function()
        Theme.setOutline(row.edges, colors.gold)
    end)
    control:SetScript("OnLeave", function()
        Theme.setOutline(row.edges, colors.panelEdge)
    end)
    row.control = control
    row.title = Theme.text(control, "panel", colors.goldBright)
    row.title:SetPoint("TOPLEFT", 16, -11)
    row.title:SetWordWrap(false)
    row.meta = Theme.text(control, "meta", colors.railText)
    row.meta:SetPoint("TOPLEFT", 16, -31)
    row.meta:SetWordWrap(false)
    row.extra = Theme.text(control, "meta", colors.text)
    row.extra:SetPoint("TOPLEFT", 16, -49)
    row.extra:SetWordWrap(false)
    row.chips = { Theme.chip(control, "grey", ""), Theme.chip(control, "grey", "") }
    row.chips[1]:SetPoint("TOPRIGHT", -14, -12)
    row.chips[2]:SetPoint("TOPRIGHT", row.chips[1], "BOTTOMRIGHT", 0, -6)

    --- data: file, title, meta, extra and up to two chips { style, text }.
    function row.set(_, data)
        row:show(data.file)
        Theme.setText(row.title, data.title)
        Theme.setText(row.meta, data.meta or "")
        Theme.setText(row.extra, data.extra or "")
        local room = 0
        for index, chip in ipairs(row.chips) do
            local value = data.chips and data.chips[index]
            chip:SetShown(value ~= nil)
            if value then
                Theme.setChip(chip, value[1], value[2])
                room = math.max(room, chip:GetWidth())
            end
        end
        for _, text in ipairs({ row.title, row.meta, row.extra }) do
            text:SetPoint("RIGHT", control, "RIGHT", -(room + 26), 0)
        end
    end
    return row
end
