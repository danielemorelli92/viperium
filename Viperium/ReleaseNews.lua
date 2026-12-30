local _, addon = ...
-- The "Novità" window: what changed in the running version, over whatever page
-- the main window shows.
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
            return entry.lines, entry.version
        end
    end
end

local function versionTitle(version)
    local short = type(version) == "string" and version:match("^(%d+%.%d+)")
    return short and L.releaseWhatsNewTitle:format(short) or L.releaseWhatsNew
end

-- A window over a dimmed page: wider than tall, with its title and its buttons
-- always in sight and the notes scrolling between them.
local newsWidth, newsHeight, newsEdge = 760, 470, 30
local newsTop, newsFoot, newsPad = 58, 66, 20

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

-- One note with its dot.
local function buildLine(parent)
    local row = CreateFrame("Frame", nil, parent)
    Theme.disc(row, 6, colors.goldTitle):SetPoint("TOPLEFT", 2, -5)
    row.text = Theme.text(row, "body", colors.text)
    row.text:SetPoint("TOPLEFT", 20, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(true)
    return row
end

-- The window takes the height of its notes, up to what the page allows.
local function arrange(shade)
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
    shade.title, shade.scroll, shade.rows, shade.count = shade.card.title, shade.card.scroll, {}, 0
    shade:SetScript("OnSizeChanged", function()
        arrange(shade)
    end)
    closeOnEscape(shade, dismiss)
    return shade
end

--- Opens the window over whatever page the frame is showing.
function News.show(frame, lines, version)
    local shade = frame.newsWindow or build(frame)
    frame.newsWindow = shade
    Theme.setText(shade.title, versionTitle(version))
    for index, line in ipairs(lines) do
        shade.rows[index] = shade.rows[index] or buildLine(shade.scroll.content)
        Theme.setText(shade.rows[index].text, line)
        shade.rows[index]:Show()
    end
    for index = #lines + 1, #shade.rows do
        shade.rows[index]:Hide()
    end
    shade.count = #lines
    shade:Show()
    shade.scroll:SetVerticalScroll(0)
    arrange(shade)
end

--- The notes of an update, titled after the newest release among them.
function News.showUpdate(frame, release, lines)
    local _, version = News.current(release)
    News.show(frame, lines, version)
end
