local _, addon = ...
local Theme, Art = addon.Theme, addon.Art
local colors, sizes = Theme.colors, Theme.sizes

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
function Parts.band(parent, core, height, dim)
    local band = CreateFrame("Frame", nil, parent)
    band:SetHeight(height)
    band.art = Art.banner(band, core.platform, shade, true, dim)
    Theme.inside(band.art, band)
    band.top = CreateFrame("Frame", nil, band)
    band.top:SetAllPoints()
    band.top:SetFrameLevel((band:GetFrameLevel() or 1) + 4)
    band.edges = Theme.roundLine(band.top, colors.frame)
    --- Draws a picture that ships with Viperium; the same one is kept.
    function band.show(_, file)
        if band.file ~= file then
            band.file = file
            band.art:set({ file = file })
        end
    end
    return band
end

Parts.chaptersHeight = 38
local chapterPad = 16

--- The chapters of a guide in one row under its band: names alone, the one on
--- screen underlined. set({ { key, name, count, about } }) says which, select(key)
--- the one open; `side` is a control at the right end of the row.
function Parts.chapters(parent, onChoose)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(Parts.chaptersHeight)
    Theme.line(strip, "BOTTOM", colors.dividerStrong)
    strip.tabs, strip.items = {}, {}
    Theme.turning(strip, function()
        return strip.tabs
    end, function(tab)
        return tab.key == strip.chosen
    end, true)
    strip.chapters = true
    local function build(index)
        local tab = Theme.surface(strip, function(control)
            onChoose(control.key)
        end)
        tab:SetHeight(Parts.chaptersHeight)
        tab.edge:Hide()
        tab.lip:Hide()
        tab.fill:SetColorTexture(0, 0, 0, 0)
        tab.name = Theme.text(tab, "body", colors.text)
        tab.name:SetWordWrap(false)
        tab.count = Theme.text(tab, "meta", colors.muted)
        tab.count:SetPoint("LEFT", tab.name, "RIGHT", 7, 0)
        tab.marker = Theme.rectangle(tab, colors.gold, "ARTWORK")
        tab.marker:SetPoint("BOTTOMLEFT")
        tab.marker:SetPoint("BOTTOMRIGHT")
        tab.marker:SetHeight(3)
        Theme.hint(tab, function(control)
            return control.about and control.name:GetText(), { control.about }
        end)
        strip.tabs[index] = tab
        return tab
    end
    local function measure(font)
        local words = 0
        for index, item in ipairs(strip.items) do
            local tab = strip.tabs[index] or build(index)
            tab.key, tab.about = item[1], item[4]
            Theme.font(tab.name, font)
            Theme.setText(tab.name, item[2])
            Theme.setText(tab.count, item[3] and tostring(item[3]) or "")
            tab.words = math.ceil(Theme.textWidth(tab.name, 7))
                + (item[3] and math.ceil(Theme.textWidth(tab.count, 6)) + 7 or 0)
            words = words + tab.words
        end
        return words
    end
    --- Places the names, smaller when they must, in the width left by `side`.
    function strip.arrange(_, width)
        local side, used = strip.side, #strip.items
        local room = width - (side and side:IsShown() and side:GetWidth() + 12 or 0)
        local words = measure("body")
        if words + used * 12 > room then
            words = measure("meta")
        end
        local pad = math.max(4, math.min(chapterPad, (room - words) / math.max(1, used) / 2))
        local x = 0
        for index, tab in ipairs(strip.tabs) do
            tab:SetShown(index <= used)
            if index <= used then
                local chosen = tab.key == strip.chosen
                tab.name:ClearAllPoints()
                tab.name:SetPoint("LEFT", pad, 0)
                tab.name:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
                tab.count:SetTextColor(unpack(chosen and colors.goldTitle or colors.muted))
                tab.marker:SetShown(chosen)
                tab:SetWidth(tab.words + 2 * pad)
                tab:ClearAllPoints()
                tab:SetPoint("TOPLEFT", x, 0)
                x = x + tab:GetWidth()
            end
        end
        if side then
            side:ClearAllPoints()
            side:SetPoint("RIGHT", 0, 0)
        end
    end
    function strip.set(_, items, chosen)
        strip.items, strip.chosen = items, chosen
    end
    return strip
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
    Theme.roundHover(control)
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
        Theme.fitText(row.title, data.title, "panel")
        Theme.fitText(row.meta, data.meta or "", "meta")
        Theme.fitText(row.extra, data.extra or "", "meta")
    end
    return row
end

--- A small heading inside a panel: gold caption and a rule up to the edge.
function Parts.heading(parent, text)
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(20)
    heading.label = Theme.text(heading, "panel", colors.goldTitle)
    heading.label:SetPoint("LEFT")
    heading.label:SetText(text)
    heading.rule = Theme.rectangle(heading, colors.divider, "BORDER")
    heading.rule:SetHeight(1)
    heading.rule:SetPoint("LEFT", heading.label, "RIGHT", 10, 0)
    heading.rule:SetPoint("RIGHT")
    return heading
end

--- One choice among pictures. items = { { file, caption }, ... };
--- tiles:arrange(width, columns, height) returns the height they take.
function Parts.tiles(parent, core, items, onSelect)
    local tiles = CreateFrame("Frame", nil, parent)
    tiles.buttons = {}
    local function draw(index)
        local tile = tiles.buttons[index]
        local chosen = index == tiles.selected
        Theme.setOutline(tile.edges, (chosen or tile.hovered) and colors.gold or colors.panelEdge)
        tile.mark:SetShown(chosen)
        tile.art:SetAlpha((chosen or tile.hovered) and 1 or 0.55)
        tile.control.label:SetTextColor(unpack(chosen and colors.goldBright or colors.railText))
    end
    for index, item in ipairs(items) do
        local tile = Parts.band(tiles, core, 66)
        local control = Theme.surface(tile.top, function()
            onSelect(index)
        end)
        control:SetAllPoints()
        Theme.roundSurface(control)
        control.fill:SetColorTexture(0, 0, 0, 0)
        control.label = Theme.text(control, "meta", colors.railText)
        control.label:SetPoint("BOTTOMLEFT", 8, 7)
        control.label:SetPoint("BOTTOMRIGHT", -6, 7)
        control.label:SetWordWrap(false)
        control:SetFontString(control.label)
        control.label:SetText(item[2])
        tile.mark = Theme.rectangle(control, colors.gold, "OVERLAY")
        tile.mark:SetPoint("BOTTOMLEFT", 5, 0)
        tile.mark:SetPoint("BOTTOMRIGHT", -5, 0)
        tile.mark:SetHeight(3)
        control:SetScript("OnEnter", function()
            tile.hovered = true
            draw(index)
        end)
        control:SetScript("OnLeave", function()
            tile.hovered = nil
            draw(index)
        end)
        tile.control = control
        tile:show(item[1])
        tiles.buttons[index] = tile
    end
    function tiles.select(_, selected)
        tiles.selected = selected
        for index in ipairs(tiles.buttons) do
            draw(index)
        end
    end
    function tiles.arrange(_, width, columns, height)
        local size = math.floor((width - (columns - 1) * 8) / columns)
        for index, tile in ipairs(tiles.buttons) do
            tile:ClearAllPoints()
            tile:SetPoint(
                "TOPLEFT",
                (index - 1) % columns * (size + 8),
                -math.floor((index - 1) / columns) * (height + 8)
            )
            tile:SetSize(size, height)
        end
        local total = math.ceil(#tiles.buttons / columns) * (height + 8) - 8
        tiles:SetSize(width, total)
        return total
    end
    tiles:select(nil)
    return tiles
end

--- Builds the screens of a page only when they are first needed: a page has up
--- to three thousand widgets and a member opens one or two of its screens.
--- `builders` maps the field of each screen to the method that makes it. Code
--- that fills a screen before showing it calls `self:need(name)` first.
function Parts.lazy(View, builders)
    function View:need(name)
        if builders[name] and not self[name] then
            self[builders[name]](self)
        end
    end

    -- Shows the screen `name`, or none, and hides the others built so far.
    function View:showBuilt(name)
        self:need(name)
        for key in pairs(builders) do
            local part = self[key]
            if part then
                part = part.frame or part
                part:SetShown(key == name)
            end
        end
    end
end

--- A question over a page, for the steps that cannot be undone. It covers
--- `parent`, so nothing under it can be pressed meanwhile.
--- box:ask{ title, text, back, actions = { { caption, kind, onClick }, ... } }
--- shows it; any answer closes it.
function Parts.confirm(parent)
    local box = CreateFrame("Frame", nil, parent)
    -- Over the scroll bars too, which reach outside the page.
    box:SetPoint("TOPLEFT", -4, 4)
    box:SetPoint("BOTTOMRIGHT", 10, -4)
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    Theme.solid(box)
    box:Hide()
    Theme.rectangle(box, shade):SetAllPoints()
    local card = Theme.dialog(box, "")
    card:SetPoint("CENTER", 0, 10)
    card.title:SetPoint("RIGHT", -sizes.dialogPadding, 0)
    card.title:SetWordWrap(false)
    box.text = Theme.text(card.body, "body", colors.text)
    box.text:SetPoint("TOPLEFT")
    box.text:SetPoint("TOPRIGHT")
    box.text:SetWordWrap(true)
    box.text:SetJustifyV("TOP")
    box.card, box.buttons = card, {}
    -- With the joystick always from the first answer.
    box.fresh = true
    for index = 1, 3 do
        box.buttons[index] = Theme.actionButton(card.body, "secondary", "", 120, function()
            local action = box.actions[index]
            box:Hide()
            if action and action[3] then
                action[3]()
            end
        end, 34)
        box.buttons[index].leadsBack = index == 1 and "close" or nil
    end
    function box.ask(_, data)
        box.actions = { { data.back or addon.L.eventKeep, "secondary" } }
        for _, action in ipairs(data.actions) do
            box.actions[#box.actions + 1] = action
        end
        Theme.setText(card.title, data.title)
        local room = number(parent:GetWidth())
        local width = math.min(520, room > 0 and room - 24 or 520)
        local inner = width - 2 * sizes.dialogPadding
        card:SetWidth(width)
        box.text:SetWidth(inner)
        box.text:SetText(data.text)
        -- The way back on the left, the answers on the right, or one under
        -- the other when the window is narrow.
        local total = 0
        for index, control in ipairs(box.buttons) do
            local action = box.actions[index]
            control:SetShown(action ~= nil)
            if action then
                Theme.setText(control, action[1])
                Theme.styleButton(control, action[2])
                control:SetWidth(math.max(110, math.ceil(Theme.textWidth(control.label, 7)) + 28))
                total = total + control:GetWidth() + 8
            end
        end
        local stacked = total - 8 > inner
        local x, y = 0, 0
        for index = #box.actions, 1, -1 do
            local control = box.buttons[index]
            control:ClearAllPoints()
            if stacked then
                control:SetWidth(inner)
                control:SetPoint("BOTTOMLEFT", 0, y + (#box.actions - index) * 40)
            elseif index == 1 then
                control:SetPoint("BOTTOMLEFT")
            else
                control:SetPoint("BOTTOMRIGHT", -x, 0)
                x = x + control:GetWidth() + 8
            end
        end
        local foot = stacked and #box.actions * 40 - 6 or 34
        local height = math.max(20, number(box.text:GetStringHeight()))
        card:SetHeight(sizes.panelHeader + 2 * sizes.dialogPadding + height + 18 + foot)
        box:Show()
    end
    return box
end

-- Where the rows of an aside start, under its picture and its title.
local asideRows = 156

--- The panel beside a form: the picture of the race, its title and a short
--- list of names with their values. aside:set{ file, title, meta, caption,
--- rows = { { name, value, color }, ... }, note }.
function Parts.aside(parent, core)
    local aside = Theme.plate(parent)
    local band = Parts.band(aside, core, 84)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    aside.band = band
    aside.title = Theme.text(aside, "panel", colors.goldBright)
    aside.title:SetPoint("TOPLEFT", 12, -94)
    aside.title:SetPoint("TOPRIGHT", -12, -94)
    aside.title:SetWordWrap(false)
    aside.meta = Theme.text(aside, "meta", colors.railText)
    aside.meta:SetPoint("TOPLEFT", 12, -114)
    aside.meta:SetPoint("TOPRIGHT", -12, -114)
    aside.meta:SetWordWrap(false)
    aside.caption = Theme.text(aside, "label", colors.muted)
    aside.caption:SetPoint("TOPLEFT", 12, -140)
    aside.rows = {}
    for index = 1, 10 do
        local row = CreateFrame("Frame", nil, aside)
        row:SetHeight(28)
        row:SetPoint("TOPLEFT", 12, -asideRows - (index - 1) * 28)
        row:SetPoint("TOPRIGHT", -12, -asideRows - (index - 1) * 28)
        Theme.line(row, "BOTTOM", colors.divider)
        row.value = Theme.text(row, "body", colors.goldBright)
        row.value:SetPoint("RIGHT")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("LEFT")
        row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        row.name:SetWordWrap(false)
        aside.rows[index] = row
    end
    aside.note = Theme.text(aside, "meta", colors.secondary)
    aside.note:SetPoint("BOTTOMLEFT", 12, 12)
    aside.note:SetPoint("BOTTOMRIGHT", -12, 12)
    aside.note:SetWordWrap(true)
    aside.note:SetJustifyV("BOTTOM")

    function aside.set(_, data)
        band:show(data.file)
        Theme.setText(aside.title, data.title or "")
        Theme.setText(aside.meta, data.meta or "")
        Theme.setText(aside.caption, (data.caption or ""))
        Theme.setText(aside.note, data.note or "")
        local height = number(aside:GetHeight())
        local room = height - asideRows - 20 - (data.note and number(aside.note:GetStringHeight()) or 0)
        local size = height > 0 and math.max(0, math.floor(room / 28)) or #aside.rows
        local rows = data.rows or {}
        for index, row in ipairs(aside.rows) do
            local value = index <= size and rows[index] or nil
            row:SetShown(value ~= nil)
            if value then
                Theme.setText(row.value, value[2] or "")
                Theme.setText(row.name, value[1])
                row.name:SetTextColor(unpack(value[3] or colors.text))
            end
        end
    end
    return aside
end

--- Splits a page between a form and its aside: the aside leaves when the
--- page is narrow. Returns the width of the form.
function Parts.beside(form, aside, width, top, bottom)
    local wide = width >= 620
    local side = wide and math.max(230, math.min(300, math.floor(width * 0.34))) or 0
    aside:SetShown(wide)
    aside:ClearAllPoints()
    aside:SetPoint("TOPRIGHT", 0, -top)
    aside:SetPoint("BOTTOMRIGHT", 0, bottom)
    aside:SetWidth(math.max(1, side))
    form:ClearAllPoints()
    form:SetPoint("TOPLEFT", 0, -top)
    form:SetPoint("BOTTOMRIGHT", wide and -(side + sizes.gap) or 0, bottom)
    return width - (wide and side + sizes.gap or 0)
end

local medals = { Theme.hex("#D9A441"), Theme.hex("#B9C2C6"), Theme.hex("#B0713F") }

--- A standings row: medal, portrait, name with a meta line, share of the
--- leader's points, points and the prize of the place. The caller places it
--- and gives it its height.
function Parts.standing(parent, onClick)
    local row = onClick and Theme.tableRow(parent, onClick) or CreateFrame("Frame", nil, parent)
    row:SetHeight(44)
    if not onClick then
        Theme.line(row, "BOTTOM", colors.divider)
    end
    row.highlight = Theme.rectangle(row, colors.selected)
    row.highlight:SetPoint("TOPLEFT", 0, 0)
    row.highlight:SetPoint("BOTTOMRIGHT", 0, Theme.roundFill(row.highlight) and Theme.cornerUnit or 1)
    row.highlight:Hide()
    row.badge = Theme.disc(row, 26, colors.well, "ARTWORK")
    row.badge:SetPoint("LEFT", 12, 0)
    row.rank = Theme.text(row, "body", colors.text)
    row.rank:SetPoint("CENTER", row.badge)
    row.avatar = Theme.roundAvatar(row, 30)
    row.avatar:SetPoint("LEFT", 48, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetWordWrap(false)
    row.prize = Theme.text(row, "meta", colors.goldTitle)
    row.prize:SetPoint("RIGHT", -12, 0)
    row.prize:SetWidth(44)
    row.prize:SetJustifyH("RIGHT")
    row.points = Theme.text(row, "body", colors.goldBright)
    row.points:SetWidth(66)
    row.points:SetJustifyH("RIGHT")
    row.bar = CreateFrame("Frame", nil, row)
    row.bar:SetHeight(8)
    row.bar:SetPoint("RIGHT", row.points, "LEFT", -12, 0)
    Theme.roundBox(row.bar, Theme.hex("#26342D"), colors.dividerStrong, 8, "OVERLAY")
    row.barFill = Theme.rectangle(row.bar, colors.gold, "ARTWORK")
    row.barFill:SetPoint("TOPLEFT", 1, -1)
    row.barFill:SetPoint("BOTTOMLEFT", 1, 1)

    --- data: rank, name, color, member (for the portrait), meta, points,
    --- share (0-1), prize, own; `plain` numbers the row without a medal;
    --- `letters` is the length of the longest meta line of the list; width is
    --- the room of the row.
    function row.set(_, data, width)
        local medal = not data.plain and medals[data.rank] or nil
        row.badge:SetVertexColor(unpack(medal or colors.well))
        row.rank:SetTextColor(unpack(medal and Theme.hex("#1A140A") or colors.goldTitle))
        Theme.setText(row.rank, data.rank and tostring(data.rank) or "–")
        -- A narrow panel keeps the names and the points.
        local narrow = width < 280
        local portrait = data.member ~= nil and not narrow
        row.avatar:SetShown(portrait)
        if portrait then
            Theme.setRoundAvatar(
                row.avatar,
                data.member.target,
                data.color or colors.gold,
                data.member.presence and data.member.presence == "memberStatusOnline" or nil
            )
            Art.setPortrait(row.avatar, data.member.classID)
        end
        row.name:SetTextColor(unpack(data.color or colors.text))
        Theme.setText(row.points, data.points or "")
        Theme.setText(row.prize, not narrow and data.prize or "")
        local right = data.prize and not narrow and 62 or 12
        row.points:ClearAllPoints()
        row.points:SetPoint("RIGHT", -right, 0)
        local left = portrait and 88 or 48
        -- The bar takes what is left once the name and its line have room.
        -- The same room in every row of a list, or the bars would not compare.
        local words = math.max(150, 6 * (data.letters or 0))
        local bar = data.share and math.min(200, width - left - right - 66 - 12 - 8 - words) or 0
        row.bar:SetShown(bar >= 60)
        if bar >= 60 then
            row.bar:SetWidth(bar)
            row.barFill:SetWidth(math.max(1, math.floor((bar - 2) * math.max(0, math.min(1, data.share)))))
            row.barFill:SetColorTexture(unpack(medal or colors.gold))
        end
        local edge = bar >= 60 and row.bar or row.points
        local two = data.meta ~= nil and data.meta ~= ""
        row.name:ClearAllPoints()
        row.name:SetPoint(two and "TOPLEFT" or "LEFT", left, two and -6 or 0)
        row.name:SetPoint("RIGHT", edge, "LEFT", -8, 0)
        row.meta:ClearAllPoints()
        row.meta:SetPoint("TOPLEFT", left, -25)
        row.meta:SetPoint("RIGHT", edge, "LEFT", -8, 0)
        Theme.fitText(row.name, data.name, "body")
        Theme.fitText(row.meta, data.meta or "", "meta")
        row.highlight:SetShown(data.own == true)
    end
    return row
end

--- Sets page controls ({ prev, next, count }) for `total` rows, `size` on a page:
--- hidden when one page holds everything. Returns `page`, kept between the first
--- and the last one, and the rows that come before it.
function Parts.turnPages(controls, page, total, size)
    local pages = math.max(1, math.ceil(total / size))
    page = math.max(1, math.min(page, pages))
    controls.prev:SetShown(pages > 1)
    controls.next:SetShown(pages > 1)
    controls.prev:SetEnabled(page > 1)
    controls.next:SetEnabled(page < pages)
    Theme.setText(controls.count, pages > 1 and ("%d / %d"):format(page, pages) or "")
    return page, (page - 1) * size
end

--- Page controls in the lower right corner of a panel: "1 / 3  ‹  ›".
--- `turn(step)` runs when one is pressed; pager:set(page, total, size) draws them
--- as turnPages does.
function Parts.pager(parent, turn)
    local pager = { set = Parts.turnPages }
    local function control(caption, step)
        return addon.Widgets.button(parent, caption, 30, function()
            turn(step)
        end)
    end
    pager.next = control("›", 1)
    pager.next:SetPoint("BOTTOMRIGHT")
    pager.prev = control("‹", -1)
    pager.prev:SetPoint("RIGHT", pager.next, "LEFT", -4, 0)
    pager.count = Theme.text(parent, "meta", colors.muted)
    pager.count:SetPoint("RIGHT", pager.prev, "LEFT", -8, 0)
    return pager
end

--- The size of the pane of `view`; before the first layout, the room that the
--- window (`view.parent`) leaves to a page.
function Parts.size(view)
    local width, height = view.pane:GetWidth(), view.pane:GetHeight()
    if type(width) ~= "number" or width <= 0 then
        width = (view.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    if type(height) ~= "number" or height <= 0 then
        height = (view.parent:GetHeight() or sizes.window[2])
            - sizes.contentTop
            - sizes.padBottom
            - sizes.frame
    end
    return width, height
end

--- Whether the refresh of every half second (`quiet`) finds `view` drawn in this
--- same second of the server, `at`, and with the same size: nothing on a page
--- changes more often, and what the others send can wait for the next second.
function Parts.settled(view, at, quiet)
    local width, height = view.pane:GetWidth(), view.pane:GetHeight()
    if quiet and at and view.drawnAt == at and view.drawnWidth == width and view.drawnHeight == height then
        return true
    end
    view.drawnAt, view.drawnWidth, view.drawnHeight = at, width, height
    return false
end
