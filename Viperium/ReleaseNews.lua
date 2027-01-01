local _, addon = ...
-- The "Novità" window: what changed in the running version, over whatever page
-- the main window shows. The notes stand under the entry of the menu they are
-- about, each with what it is (new, better, fixed), and lead to their page.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local News = {}
addon.ReleaseNews = News

--- Notes of the newest release of the running major version, and which one.
function News.current(release)
    local current, parse = release.current, addon.Release and addon.Release.parse
    for _, entry in ipairs(parse and L.releaseChanges or {}) do
        local version = parse(entry.version)
        if version and current and version.code <= current.code and version.major == current.major then
            return entry, entry.version
        end
    end
end

local function versionTitle(version)
    local short = type(version) == "string" and version:match("^(%d+%.%d+)")
    return short and L.releaseWhatsNewTitle:format(short) or L.releaseWhatsNew
end

local kinds = { "new", "better", "fixed" }
local chips = { new = "green", better = "gold", fixed = "grey" }

--- The notes by entry of the menu, in its order, then the app and what is
--- everywhere. In each the new things come first, the latest version before.
--- A note about a page that is not open to this member (`tabs` of the interface)
--- is left out. Gives { { key, title, icon, notes } }, how many there are of each
--- kind and in all.
function News.digest(notes, tabs)
    local areas, found, counts, total = {}, {}, {}, 0
    for _, kind in ipairs(kinds) do
        for _, note in ipairs(notes) do
            local tab = tabs and tabs[note[1]]
            if note[2] == kind and (not tab or tab.available) then
                local group = addon.Shell.groupOf(note[1])
                local key = group and group.key or note[1]
                if not found[key] then
                    found[key] = { key = key, group = group, notes = {} }
                end
                table.insert(found[key].notes, note)
                counts[kind] = (counts[kind] or 0) + 1
                total = total + 1
            end
        end
    end
    for _, group in ipairs(addon.Shell.groups) do
        areas[#areas + 1] = found[group.key]
    end
    areas[#areas + 1] = found.app
    areas[#areas + 1] = found.addon
    for _, area in ipairs(areas) do
        local group = area.group
        area.title = group and addon.Shell.caption(group) or L.releaseAreas[area.key]
        area.icon = group and (group.icon or group.emblem and "overview")
            or area.key == "app" and "publicCopies"
            or "options"
    end
    return areas, counts, total
end

local function summary(counts)
    local words = {}
    for _, kind in ipairs(kinds) do
        if counts[kind] then
            words[#words + 1] = Widgets.counted(L.releaseCounts[kind], counts[kind])
        end
    end
    return table.concat(words, " · ")
end

-- A window over a dimmed page: wider than tall, with its title and its buttons
-- always in sight and the notes scrolling between them.
local newsWidth, newsHeight, newsEdge = 780, 540, 30
local newsTop, newsFoot, newsPad = 76, 66, 20
-- The column of the kinds, and the right side of a row, for its arrow.
local kindWidth, arrowWidth = 92, 24
-- After many skipped versions an area shows its first notes, the others on a click.
local manyNotes, firstNotes = 12, 3

local function inCombat()
    return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() == true
end

local function buildShade(frame)
    local shade = CreateFrame("Frame", nil, frame)
    shade:Hide()
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.rectangle(shade, { 0.02, 0.031, 0.027, 0.72 }):SetAllPoints()
    return shade
end

local function buildCard(shade, dismiss)
    local card = CreateFrame("Frame", nil, shade)
    card:SetPoint("CENTER")
    card:EnableMouse(true)
    local fill = card:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    Theme.gradient(fill, colors.window, Theme.hex("#1E3128"))
    Theme.outline(card, colors.selectedEdge)
    card.title = Theme.text(card, "page", colors.goldBright)
    card.title:SetPoint("TOPLEFT", newsPad, -18)
    card.title:SetPoint("TOPRIGHT", -48, -18)
    card.summary = Theme.text(card, "meta", colors.muted)
    card.summary:SetPoint("TOPLEFT", newsPad, -46)
    local close = Theme.iconButton(card, "close", L.releaseNewsClose, 26, dismiss)
    close:SetPoint("TOPRIGHT", -14, -14)
    local done = Theme.actionButton(card, "primary", L.releaseGotIt, 120, dismiss, 34)
    done:SetPoint("BOTTOMRIGHT", -newsPad, 16)
    card.scroll = Widgets.scrollFrame(card)
    card.scroll:ClearAllPoints()
    card.scroll:SetPoint("TOPLEFT", newsPad, -newsTop)
    card.scroll:SetPoint("BOTTOMRIGHT", -newsPad - 20, newsFoot)
    Theme.styleScrollBar(card.scroll)
    return card
end

local function buildArea(shade)
    local head = CreateFrame("Frame", nil, shade.scroll.content)
    head.icon = Theme.icon(head, "overview", 22)
    head.icon:SetPoint("LEFT")
    head.title = Theme.text(head, "panel", colors.goldTitle)
    head.title:SetPoint("LEFT", 30, 0)
    Theme.line(head, "BOTTOM", colors.divider)
    return head
end

-- One note: its kind, the thing it names and under it what it gives.
local function buildNote(shade)
    local row = CreateFrame("Button", nil, shade.scroll.content)
    row.hover = Theme.rectangle(row, colors.hover, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.kind = Theme.chip(row, "grey")
    row.kind:SetPoint("TOPLEFT", 0, -6)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("TOPLEFT", kindWidth, -8)
    row.detail = Theme.text(row, "meta", colors.secondary)
    row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    for _, text in ipairs({ row.title, row.detail }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
    end
    row.arrow = Theme.icon(row, "right", 12, colors.gold)
    row.arrow:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function()
        shade:Hide()
        shade.ui:openTab(row.page)
    end)
    return row
end

-- "Mostra altre 5", under the first notes of an area.
local function buildMore(shade)
    local more
    more = Theme.link(shade.scroll.content, "", function()
        shade.opened[more.area] = true
        shade.draw()
    end)
    return more
end

local builders = { area = buildArea, note = buildNote, more = buildMore }

-- The next region of a sort, made the first time it is needed.
local function take(shade, sort)
    local pool = shade.pools[sort]
    pool.used = pool.used + 1
    local region = pool[pool.used] or builders[sort](shade)
    pool[pool.used] = region
    region:Show()
    return region
end

local function fillNote(shade, row, note)
    local tab = shade.ui.tabs and shade.ui.tabs[note[1]]
    row.page = note[1]
    Theme.setChip(row.kind, chips[note[2]], L.releaseKinds[note[2]])
    Theme.setText(row.title, note[3])
    Theme.setText(row.detail, note[4])
    -- The app and what is everywhere have no page to lead to.
    local leads = tab ~= nil and tab.available == true
    row:EnableMouse(leads)
    row.arrow:SetShown(leads)
end

-- Places the areas from the top and returns the height they take.
local function layNotes(shade, width)
    local y = 0
    local function place(region, x, room, height)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", x, -y)
        region:SetSize(room, height)
        y = y + height
    end
    for _, pool in pairs(shade.pools) do
        pool.used = 0
    end
    for index, area in ipairs(shade.areas) do
        y = index > 1 and y + 14 or y
        local head = take(shade, "area")
        Theme.setIcon(head.icon, area.icon)
        Theme.setText(head.title, area.title)
        place(head, 0, width, 30)
        y = y + 4
        local shown = #area.notes
        -- One or two more are shown at once: the link would take their place.
        if shade.total > manyNotes and shown > firstNotes + 1 and not shade.opened[area.key] then
            shown = firstNotes
        end
        for position = 1, shown do
            local row = take(shade, "note")
            fillNote(shade, row, area.notes[position])
            -- The height of a text is known only once it has its width.
            local room = width - kindWidth - arrowWidth
            row.title:SetWidth(room)
            row.detail:SetWidth(room)
            local height = (row.title:GetStringHeight() or 14) + (row.detail:GetStringHeight() or 12)
            place(row, 0, width, math.ceil(height) + 20)
        end
        if shown < #area.notes then
            local more = take(shade, "more")
            more.area = area.key
            Theme.setLink(more, L.releaseMore:format(#area.notes - shown))
            place(more, kindWidth, more:GetWidth(), 24)
        end
    end
    for _, pool in pairs(shade.pools) do
        for index = pool.used + 1, #pool do
            pool[index]:Hide()
        end
    end
    return y
end

-- The window takes the height of its notes, up to what the page allows.
local function arrange(shade)
    if not shade.areas then
        return
    end
    local width = math.min(newsWidth, (shade:GetWidth() or newsWidth) - 2 * newsEdge)
    local inner = width - 2 * newsPad - 20
    local y = layNotes(shade, inner)
    local tallest = math.min(newsHeight, (shade:GetHeight() or newsHeight) - 2 * newsEdge)
    shade.card:SetSize(width, math.min(tallest, newsTop + y + newsFoot))
    shade.scroll.content:SetWidth(inner)
    Widgets.fitScroll(shade.scroll, y)
end

-- Escape closes this window and leaves the page. In combat the client does not
-- let an addon keep a key, so there Escape closes both.
local function closeOnEscape(shade, dismiss)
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
end

local function build(frame)
    local shade = buildShade(frame)
    local function dismiss()
        shade:Hide()
    end
    -- A click beside the window closes it, as Escape does.
    shade:SetScript("OnMouseDown", dismiss)
    shade:SetScript("OnHide", dismiss)
    shade.card = buildCard(shade, dismiss)
    shade.title, shade.scroll = shade.card.title, shade.card.scroll
    shade.pools = { area = {}, note = {}, more = {} }
    shade.draw = function()
        arrange(shade)
    end
    shade:SetScript("OnSizeChanged", shade.draw)
    closeOnEscape(shade, dismiss)
    return shade
end

--- Opens the window over whatever page the interface is showing, unless no note
--- is for this member.
function News.show(ui, notes, version)
    local areas, counts, total = News.digest(notes, ui.tabs)
    if total == 0 then
        return
    end
    local shade = ui.frame.newsWindow or build(ui.frame)
    ui.frame.newsWindow = shade
    shade.ui, shade.opened, shade.areas, shade.total = ui, {}, areas, total
    Theme.setText(shade.title, versionTitle(version))
    Theme.setText(shade.card.summary, summary(counts))
    shade:Show()
    shade.scroll:SetVerticalScroll(0)
    shade.draw()
end

--- The notes that Opzioni opens: those of the update installed since the last
--- time, for the whole session, else those of the running version. Nil when none
--- is for this member.
function News.available(ui)
    local notes = ui.releaseNotes or News.current(ui.core.release)
    return notes and select(3, News.digest(notes, ui.tabs)) > 0 and notes or nil
end

--- The notes of an update, titled after the newest release among them.
function News.showUpdate(ui, notes)
    local _, version = News.current(ui.core.release)
    News.show(ui, notes, version)
end
