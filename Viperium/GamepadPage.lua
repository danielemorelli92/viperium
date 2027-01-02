local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Keys, Stops, Trail = addon.GamepadKeys, addon.GamepadStops, addon.GamepadTrail
local colors = Theme.colors

-- The window in the hands of the joystick: one thing is chosen, in a gold
-- frame, and each button does the same in every page. The cross moves, A
-- presses, B goes one step back, X presses the golden button of the page, Y
-- opens «Altro» (GamepadSheet.lua), LB RB and LT RT turn the rows of names, the
-- right stick scrolls. GamepadWheel.lua hears the buttons and calls in here.
--
-- What can be chosen is read from the frames at each press (GamepadStops.lua).
-- Times in seconds.
local Page = {
    again = 0.4, -- the cross held: the first repeat, then each of the others
    every = 0.12,
    slide = 0.08, -- of the gold frame, from a place to the next
    rest = 0.3, -- before the words of what is chosen appear
    glance = 0.15, -- the same where the page itself tells them
    guard = 0.3, -- after a list opens, when A does nothing
    hold = 1, -- of A, for what cannot be undone
    look = 0.2, -- between two looks at what the page did by itself
    speed = 900, -- of the right stick all the way, in units a second
    line = 44, -- the line of the buttons under a board
}
addon.GamepadPage = Page

local cross = { PADDUP = { 0, 1 }, PADDRIGHT = { 1, 0 }, PADDDOWN = { 0, -1 }, PADDLEFT = { -1, 0 } }
-- What A does to each kind of control; the others say it with their own words.
local verbs = { CheckButton = "change", DropdownButton = "choose", EditBox = "write" }

-- The gold frame --------------------------------------------------------------

local function buildGlow()
    local glow = CreateFrame("Frame", nil, UIParent)
    Theme.roundGlow(glow, colors.goldBright)
    local halo = CreateFrame("Frame", nil, glow)
    halo:SetPoint("TOPLEFT", -2, 2)
    halo:SetPoint("BOTTOMRIGHT", 2, -2)
    halo:SetAlpha(0.35)
    Theme.roundGlow(halo, colors.goldBright)
    -- How long A has been held, along the lower side.
    glow.held = Theme.rectangle(glow, colors.goldBright, "OVERLAY")
    glow.held:SetPoint("BOTTOMLEFT", 3, 3)
    glow.held:SetHeight(4)
    glow.held:Hide()
    glow:Hide()
    return glow
end

local function settle(control)
    Page.sliding = nil
    Page.glow:ClearAllPoints()
    Page.glow:SetPoint("TOPLEFT", control, "TOPLEFT", -2, 2)
    Page.glow:SetPoint("BOTTOMRIGHT", control, "BOTTOMRIGHT", 2, -2)
end

-- From where it is to the chosen thing, so that the eye follows it.
local function surround(stop, from)
    local glow = Page.glow
    local control = stop.control
    glow:SetFrameStrata(control:GetFrameStrata())
    glow:SetFrameLevel(math.min(9000, control:GetFrameLevel() + 30))
    glow:Show()
    local to = Stops.place(control)
    if from and to then
        Page.sliding = { from = from, to = to, since = 0 }
    else
        settle(control)
    end
end

local function slide(elapsed)
    local move, glow = Page.sliding, Page.glow
    move.since = move.since + elapsed
    local part = move.since / Page.slide
    if part >= 1 then
        return settle(Page.chosen.control)
    end
    local scale, at = glow:GetEffectiveScale(), {}
    for side = 1, 4 do
        at[side] = (move.from[side] + (move.to[side] - move.from[side]) * part) / scale
    end
    glow:ClearAllPoints()
    glow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at[1] - 2, at[2] - 2)
    glow:SetSize(at[3] - at[1] + 4, at[4] - at[2] + 4)
end

-- The words that the pointer would show ----------------------------------------

-- How much of what the cross stops on a box covers, in the page as it stands.
local function covers(box)
    local count = 0
    for _, stop in ipairs(Page.found and Page.found.stops or {}) do
        local at = stop.place
        if at[1] < box[3] and at[3] > box[1] and at[2] < box[4] and at[4] > box[2] then
            count = count + (stop.control == Page.entered and 100 or 1)
        end
    end
    return count
end

-- On the whole screen nothing is beside the window: where it is, or in the corner
-- at the foot that covers less.
local function corner(tip, own)
    local compared = _G.ShoppingTooltip1
    local least, frame = covers(own), Page.ui.frame
    if least == 0 or compared and compared:IsShown() then
        return
    end
    local window, wide, high = Stops.place(frame), own[3] - own[1], own[4] - own[2]
    local margin = 16 * frame:GetEffectiveScale()
    local point
    for _, side in ipairs({ "RIGHT", "LEFT" }) do
        local left = side == "RIGHT" and window[3] - margin - wide or window[1] + margin
        local count = covers({ left, window[2] + margin, left + wide, window[2] + margin + high })
        if count < least then
            least, point = count, side
        end
    end
    if point then
        local away = margin / tip:GetEffectiveScale()
        tip:ClearAllPoints()
        tip:SetPoint("BOTTOM" .. point, frame, "BOTTOM" .. point, point == "RIGHT" and -away or away, away)
    end
end

-- Beside the window at the height of what is chosen, where it covers nothing.
local function aside(tip, control)
    if not tip or not tip:IsShown() or not tip:IsOwned(control) then
        return
    end
    local window, screen = Stops.place(Page.ui.frame), Stops.place(UIParent)
    local at, own = Stops.place(control), Stops.place(tip)
    if not (window and screen and at and own) then
        return
    end
    if Page.ui.stage then
        return corner(tip, own)
    end
    local scale, width = tip:GetEffectiveScale(), own[3] - own[1] + 12
    local top = math.min(0, at[4] - window[4]) / scale
    if window[3] + width <= screen[3] then
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", Page.ui.frame, "TOPRIGHT", 10, top)
    elseif window[1] - width >= screen[1] then
        tip:ClearAllPoints()
        tip:SetPoint("TOPRIGHT", Page.ui.frame, "TOPLEFT", -10, top)
    end
end

local function script(control, name)
    local run = control:GetScript(name)
    if run then
        run(control)
    end
end

local function leave()
    local control = Page.entered
    Page.entered, Page.since = nil, 0
    if control then
        script(control, "OnLeave")
    end
end

local function enter()
    local control = Page.chosen.control
    Page.entered = control
    script(control, "OnEnter")
    aside(Theme.ownTooltip, control)
    aside(_G.GameTooltip, control)
end

local function light(control, on)
    if control.LockHighlight then
        control[on and "LockHighlight" or "UnlockHighlight"](control)
    end
end

-- The field that A gave the keyboard to has it until something else is chosen.
local function stopWriting()
    local field = Page.field
    Page.field = nil
    if field then
        field:ClearFocus()
    end
end

-- The choice ------------------------------------------------------------------

local function choose(stop)
    local last = Page.chosen
    if stop and stop.entry ~= nil then
        -- Its row may show something else since the page was read.
        stop.entry = stop.control.entry
    end
    if last and stop and last.control == stop.control and last.entry == stop.entry then
        Page.chosen = stop
        return
    end
    local from = last and last.control:IsVisible() and Stops.place(last.control)
    leave()
    stopWriting()
    Page.pressing = nil
    Page.glow.held:Hide()
    if last then
        light(last.control, false)
    end
    Page.chosen = stop
    Page.kept[Page.root] = stop
    if stop then
        light(stop.control, true)
        surround(stop, from)
    else
        Page.glow:Hide()
    end
end

-- The same thing after the page was drawn again: what stood on a row may now
-- stand on another.
local function same(stops, wanted)
    local found
    for _, stop in ipairs(stops) do
        if wanted.entry ~= nil and stop.entry == wanted.entry and stop.scroll == wanted.scroll then
            return stop
        elseif stop.control == wanted.control and stop.onEntry == wanted.onEntry then
            found = stop
        end
    end
    return found
end

-- The buttons with a meaning of their own in what the joystick moves in.
local function ownPad()
    local root, host = Page.root, Page.ui
    local pad = root and root.pad or root == host.frame and host.pad
    if type(pad) == "function" then
        pad = pad()
    end
    return pad or nil
end

-- The window of ours that is open over the page or over the game.
local function floating()
    if addon.Letters.field then
        return addon.Letters.shade
    end
    local map
    for _, frame in ipairs(Theme.windows) do
        if frame:IsVisible() then
            -- A map over the whole page lies under what opens after it.
            if not frame.signed then
                return frame
            end
            map = frame
        end
    end
    return map
end

-- What the joystick moves in now, and whether it lies over a page.
local function scope()
    local ui = Page.ui
    local without = {}
    for _, name in ipairs({ "rail", "titleBar", "flyout" }) do
        if ui[name] then
            without[ui[name]] = true
        end
    end
    if addon.ChoiceList.owner then
        return addon.ChoiceList.menu, true, without
    end
    local cover = floating() or Stops.cover(ui.frame, without)
    if cover then
        return cover, true, without
    elseif ui.loading and ui.loading.pane:IsVisible() then
        -- The page that is coming, not a board over it.
        return ui.loading.pane, false, without
    end
    return ui.frame, false, without
end

-- The steps of the path that have other places beside them.
local function places()
    local ui = Page.ui
    for index = #ui.crumbs, 1, -1 do
        local crumb = ui.crumbs[index]
        if crumb:IsShown() and crumb.menu then
            return crumb
        end
    end
end

local function tabbed()
    return not Page.covered and #(Page.ui.shownTabs or {}) > 1 and Page.ui.tabStrip:IsVisible()
end

-- What LB RB and LT RT turn: the names nearest to the content first. The rows
-- left over are things to choose, turned with left and right.
local function rows(found)
    local bars, chapters, far = {}, nil, nil
    for _, bar in ipairs(found.bars) do
        if bar.chapters and not chapters then
            chapters = bar
        elseif bar.far and not far then
            far = bar
        else
            bars[#bars + 1] = bar
        end
    end
    table.sort(bars, function(a, b)
        return (a:GetTop() or 0) > (b:GetTop() or 0)
    end)
    local near = chapters
    local view = Page.ui.activeView
    if tabbed() then
        if near or view and view.farTabs then
            far = far or Page.ui.tabStrip
        else
            near = Page.ui.tabStrip
        end
    end
    near = near or table.remove(bars, 1)
    far = far or not Page.covered and places() or table.remove(bars, 1)
    Page.near, Page.far = near, far
    for _, bar in ipairs(bars) do
        found.stops[#found.stops + 1] = { control = bar, place = Stops.place(bar), inner = {} }
    end
end

-- The golden button of the page is pressed by X from anywhere, so the cross
-- does not stop there. Where each row has its own they are stops as the others,
-- and X presses the one of the chosen row. Among the answers of a page, which are
-- in sight all together (`inSight`), it is a stop too.
local function golden(found)
    Page.gold = nil
    local pad = ownPad()
    if pad and pad.PAD3 then
        return
    end
    local only, count
    Page.goldIn = nil
    for index, stop in ipairs(found.stops) do
        if stop.control.kind == "primary" then
            only, count = index, (count or 0) + 1
        end
    end
    if count == 1 then
        local stop = found.stops[only]
        if not stop.control.inSight then
            table.remove(found.stops, only)
        end
        Page.gold, Page.goldIn = stop.control, stop.scroll
        if not found.stops[1] then
            found.stops[1] = stop
        end
    end
end

-- The golden button for X: on the chosen row, else the one nearest to it in the
-- page, else the only one; and the scrolled part it is in.
local function wanted()
    local stop, pad = Page.chosen, ownPad()
    if pad and pad.PAD3 then
        return
    end
    for _, control in ipairs(stop and stop.inner or {}) do
        if control.kind == "primary" then
            return control, stop.scroll
        end
    end
    if Page.gold or not stop then
        -- Hidden when the chosen entry has nothing for X.
        if Page.gold and Page.gold:IsVisible() then
            return Page.gold, Page.goldIn
        end
        return
    end
    local parent = stop.control
    while parent do
        for _, other in ipairs(Page.found.stops) do
            local above = other.control.kind == "primary" and other.control
            while above and above ~= parent do
                above = above:GetParent()
            end
            if above then
                return other.control, other.scroll
            end
        end
        parent = parent ~= Page.root and parent:GetParent() or nil
    end
end
Page.golden = wanted

-- The line of the buttons ------------------------------------------------------

local function buildLine()
    local line = CreateFrame("Frame", nil, UIParent)
    line:SetFrameStrata("FULLSCREEN_DIALOG")
    line:SetHeight(Page.line - 4)
    line:SetClampedToScreen(true)
    Theme.raise(line, colors.window, colors.goldTitle)
    line.parts = {}
    line.why = Theme.text(line, "body", colors.secondary)
    line.why:SetWordWrap(false)
    line.news = Theme.textLine(line, "padBody", colors.goldTitle)
    line.bell = Theme.icon(line, "notifications", 24, colors.goldTitle)
    line.newsPlus = Theme.textLine(line, "padBody", colors.secondary)
    Theme.setText(line.newsPlus, "+")
    line.newsKeys = {}
    for index = 1, 2 do
        line.newsKeys[index] = line:CreateTexture(nil, "ARTWORK")
        line.newsKeys[index]:SetSize(26, 26)
    end
    line:Hide()
    return line
end

local function part(line, index)
    local piece = line.parts[index]
    if not piece then
        piece = { icon = line:CreateTexture(nil, "ARTWORK"), text = Theme.text(line, "body", colors.text) }
        piece.icon:SetSize(24, 24)
        piece.text:SetWordWrap(false)
        line.parts[index] = piece
    end
    return piece
end

--- What a control says of itself, in one line.
function Page.caption(control)
    local text = control.GetText and control:GetObjectType() ~= "EditBox" and control:GetText()
    text = text and text ~= "" and text or control.tooltip
    return type(text) == "string" and text:gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|[rR]", "") or nil
end

-- A field of numbers is changed with left and right, like a value between - and +.
local function numbers(control)
    return control:GetObjectType() == "EditBox" and control.IsNumeric and control:IsNumeric() == true
end

local function verb(control)
    local words = L.gamepadPage
    if control.verb then
        return control.verb
    end
    local kind = verbs[control:GetObjectType()] or control.knob and "change"
    if control.viperiumChoices then
        kind = "choose"
    end
    if kind then
        return words[kind]
    end
    -- A row opens; a button says what it does, unless it is long.
    local caption = Page.caption(control)
    return caption and control.label and #caption <= 30 and caption or words.open
end

-- Whether B goes back to something, or closes the window.
local function previous()
    local ui, found = Page.ui, Page.found
    local link = found.back.link
    if Page.covered then
        return found.back.close or link or true
    end
    local step = not ui.board and Trail.last(ui, link ~= nil)
    if step or link then
        return step or link
    end
    local last
    for index = #ui.crumbs, 1, -1 do
        local crumb = ui.crumbs[index]
        if crumb:IsShown() then
            if last and crumb.open then
                return crumb
            end
            last = true
        end
    end
end

-- Under a board the line is as wide as what it says, and stays on the screen.
local function fitLine(line, width)
    local frame, low = Page.ui.frame, Page.low
    local place, screen = Stops.place(frame), UIParent:GetWidth()
    if not place then
        return
    end
    local scale = UIParent:GetEffectiveScale()
    width = math.max((place[3] - place[1]) / scale - 4, width)
    local center = (place[1] + place[3]) / 2 / scale
    local kept = math.max(width / 2 + 8, math.min(screen - width / 2 - 8, center))
    local own = line:GetEffectiveScale() / scale
    line:SetWidth(width)
    line:ClearAllPoints()
    line:SetPoint(
        low and "BOTTOM" or "TOP",
        frame,
        low and "TOP" or "BOTTOM",
        (kept - center) / own,
        low and 6 or -6
    )
end

-- Out of the part of a scrolled page that is in sight.
local function unseen(region, scroll)
    local place = Stops.place(region)
    return not place or Stops.hidden({ scroll = scroll, place = place })
end

-- The corner where the picture of X stands is scrolled away: it would be over what is above.
local function topCut(region, scroll)
    local place, window = Stops.place(region), scroll and Stops.place(scroll)
    return place ~= nil and window ~= nil and place[4] > window[4] + 1
end

-- A picture of a button stands on a corner of what it presses or turns.
local function put(sign, region, button)
    sign:SetFrameStrata(region:GetFrameStrata())
    sign:SetFrameLevel(math.min(9000, region:GetFrameLevel() + 30))
    sign.icon:SetAtlas(Keys.atlas(Page.ui.core.platform, button))
    sign:ClearAllPoints()
    sign:Show()
end

-- The picture of an item that only has words to read.
local function readOnly(control)
    return control.itemLink and (not control:HasScript("OnClick") or control.idle and control.idle())
end

-- Whether the page on screen draws the pictures of A and X on its own buttons.
local function signed()
    local view = Page.ui.activeView
    return Page.root ~= nil and Page.root.signed == true
        or view ~= nil and view.signed == true and Page.root == Page.ui.frame
end

-- How long the choice stands on something before it counts as looked at.
local function patience()
    return (signed() or Page.chosen.control.swift) and Page.glance or Page.rest
end

local SAID = 5

--- What the addon says in chat, which is behind a page on the whole screen: for a few
--- seconds at the foot, in the place of the notices.
function Page.say(message)
    local line = Page.strip
    if Page.ui and line and line.large then
        Page.said, Page.saidUntil = message, (Page.ui.core.platform:time() or 0) + SAID
        Page.late = Page.look
    end
end

-- A notice that came over the page, in the room between the buttons: how to
-- reach it and what it says. Why a button is off comes before it.
local function writeNews(line)
    local first = line.large and addon.GamepadBoards.first(addon.GamepadWheel.ui)
    local news, many = addon.NoticeCard.news(first and first.frame)
    if first and first.says and addon.NoticeCard.behind(first.frame) then
        news, many = first.says, news and many + 1 or 0
    end
    local said = Page.said
    if said and (not line.large or (Page.ui.core.platform:time() or 0) >= Page.saidUntil) then
        Page.said, said = nil, nil
    end
    local left, right, lift, taken = unpack(line.room)
    news, many = said or news, said and 0 or many
    local width = (line:GetWidth() or 0) + right - left
    local shown = news ~= nil and not taken and line.large and width > 220
    for _, region in ipairs({ line.news, line.bell, line.newsPlus, line.newsKeys[1], line.newsKeys[2] }) do
        region:SetShown(shown)
    end
    if not shown then
        return
    end
    local keys = not said and addon.GamepadWheel.complete and true or false
    local before = keys and 92 or 0
    for index, button in ipairs({ addon.GamepadWheel.chord("take") }) do
        line.newsKeys[index]:SetShown(keys)
        line.newsKeys[index]:SetAtlas(Keys.atlas(Page.ui.core.platform, button))
    end
    line.newsPlus:SetShown(keys)
    local text = many > 0 and L.gamepadPage.news:format(news, many) or news
    local room = width - before - 30 - 24
    line.news:SetWidth(room)
    Theme.fitText(line.news, text, "padBody", room)
    -- Against the button of the wheel, away from those of the page.
    local long = math.min(room, math.ceil(Theme.textWidth(line.news, 9)))
    line.news:SetWidth(long)
    line.news:SetPoint("RIGHT", right - 12, lift)
    line.bell:SetPoint("RIGHT", line.news, "LEFT", -8, 0)
    line.newsKeys[2]:SetPoint("RIGHT", line.bell, "LEFT", -12, 0)
    line.newsPlus:SetPoint("RIGHT", line.newsKeys[2], "LEFT", -4, 0)
    line.newsKeys[1]:SetPoint("RIGHT", line.newsPlus, "LEFT", -4, 0)
end

local function legend()
    local line, words, pad = Page.strip, L.gamepadPage, ownPad() or {}
    local moving = Page.moving and L.gamepadBoards
    local stop, gold = Page.chosen, wanted()
    local control, shown = stop and stop.control, {}
    local why = control and not control.turn and control.IsEnabled and not control:IsEnabled()
    why = why and Theme.whyOff(control) or nil
    local function say(button, text)
        shown[#shown + 1] = { button, text }
    end
    if moving then
        say("SIDES", moving.moving)
        say("PAD1", moving.stay)
    elseif control and (control.turn or numbers(control)) then
        say("SIDES", words.change)
    end
    local listed = control and (control.viperiumChoices or control.opens)
    if moving or control and control.turn and not listed then
        why = nil
    elseif pad.PAD1 then
        say("PAD1", pad.PAD1[1])
    elseif control and not why and not readOnly(control) then
        say("PAD1", control.kind == "red" and words.hold:format(verb(control)) or verb(control))
    end
    if gold and gold ~= control then
        say("PAD3", Page.caption(gold) or words.open)
        if not gold:IsEnabled() and not why then
            why = Theme.whyOff(gold)
        end
    end
    for _, button in ipairs({ "PAD3", "PAD4", "PADLSHOULDER", "PADRSHOULDER" }) do
        if pad[button] and not moving then
            say(button, pad[button][1])
        end
    end
    if addon.GamepadSheet.any() then
        say("PAD4", words.more)
    end
    if Page.ui.keep and Page.root == Page.ui.frame and not pad.PAD2 then
        say("PAD2", words.game)
    else
        say("PAD2", pad.PAD2 and pad.PAD2[1] or previous() and words.back or words.close)
    end
    if signed() then
        -- The page has A and X on its own buttons: not said twice. The rows of a form
        -- (PadForm.lua) do not say what A does with them.
        local told = control and control.padTold
        for index = #shown, 1, -1 do
            if shown[index][1] == "PAD1" and not told or shown[index][1] == "PAD3" then
                table.remove(shown, index)
            end
        end
    end
    local left = #shown
    -- A board over the game is narrow: it says only its own.
    if not Page.ui.pad then
        say("PADFORWARD", words.wheel)
    end
    local x, side = line.start, line.large and 30 or 24
    local lift = line.large and 6 or 0
    for index, entry in ipairs(shown) do
        local piece = part(line, index)
        Theme.font(piece.text, line.large and "padBody" or "body")
        piece.icon:SetSize(side, side)
        piece.icon:SetAtlas(Keys.atlas(Page.ui.core.platform, entry[1]))
        piece.text:SetText(entry[2])
        piece.icon:Show()
        piece.text:Show()
        piece.icon:ClearAllPoints()
        piece.text:ClearAllPoints()
        if index <= left then
            piece.icon:SetPoint("LEFT", x, lift)
            piece.text:SetPoint("LEFT", piece.icon, "RIGHT", 6, 0)
            x = x + side + 6 + math.ceil(Theme.textWidth(piece.text, 7)) + (line.large and 28 or 18)
        end
    end
    local right = -line.start
    for index = #shown, left + 1, -1 do
        local piece = part(line, index)
        piece.text:SetPoint("RIGHT", right, lift)
        piece.icon:SetPoint("RIGHT", piece.text, "LEFT", -6, 0)
        right = right - math.ceil(Theme.textWidth(piece.text, 7)) - side - 24
    end
    for index = #shown + 1, #line.parts do
        line.parts[index].icon:Hide()
        line.parts[index].text:Hide()
    end
    if Page.ui.board then
        fitLine(line, x - right + (why and 260 or 0))
    end
    line.why:SetPoint("LEFT", x, lift)
    line.why:SetPoint("RIGHT", right, lift)
    line.why:SetText(why or "")
    line.room = { x, right, lift, why ~= nil }
    writeNews(line)
    local own, scroll = wanted()
    Page.told = own
    Page.goldSign:SetShown(
        own ~= nil and not own.padSigned and not unseen(own, scroll) and not topCut(own, scroll)
    )
    if Page.goldSign:IsShown() then
        put(Page.goldSign, own, "PAD3")
        Page.goldSign:SetPoint("CENTER", own, "TOPRIGHT", 0, 0)
    end
end

-- The pictures of the two buttons beside the names they turn.
local function signs(pair, bar, first, second)
    if bar and (bar.padSigned or unseen(bar, Page.found.within[bar])) then
        bar = nil
    end
    -- The line of the chapters is as wide as the page: beside its last name.
    local last = bar
    for _, tab in ipairs(bar and bar.chapters and bar.tabs or {}) do
        last = tab:IsShown() and tab or last
    end
    for index, button in ipairs({ first, second }) do
        local sign = pair[index]
        sign:SetShown(bar ~= nil)
        if bar then
            put(sign, bar, button)
            if bar ~= Page.ui.tabStrip and not bar.chapters then
                -- On the corner: there is no room beside a row of names.
                sign:SetPoint("CENTER", bar, index == 1 and "TOPLEFT" or "TOPRIGHT", 0, 0)
            elseif index == 1 then
                sign:SetPoint("RIGHT", bar, "LEFT", -2, 0)
            else
                sign:SetPoint("LEFT", last, "RIGHT", 4, 0)
            end
        end
    end
end

local function drawSigns()
    signs(Page.nearSigns, Page.near, "PADLSHOULDER", "PADRSHOULDER")
    signs(Page.farSigns, Page.far, "PADLTRIGGER", "PADRTRIGGER")
end

local function buildSign()
    local sign = CreateFrame("Frame", nil, UIParent)
    sign:SetSize(20, 20)
    sign.icon = sign:CreateTexture(nil, "OVERLAY")
    sign.icon:SetAllPoints()
    sign:Hide()
    return sign
end

-- Reading the page --------------------------------------------------------------

-- On a board over the game: its first button with a name, else its first row,
-- after the signs of its title.
local function worded(stops)
    local row
    for _, stop in ipairs(stops) do
        local control = stop.control
        if control.label and control.GetText and (control:GetText() or "") ~= "" then
            return stop
        end
        row = row or control:GetObjectType() ~= "EditBox" and control:GetWidth() > 60 and stop
    end
    return row
end

--- Reads what is on screen again and keeps the choice on the same thing. With
--- `back` a page seen before starts where it was left.
function Page.read(back)
    local root, covered, without = scope()
    if root ~= Page.root then
        if Page.chosen then
            -- What is under a board stays as it was; the frame leaves it.
            light(Page.chosen.control, false)
            leave()
        end
        if covered or Page.ui.board then
            Page.blocked = Page.guard
        end
        Page.root, Page.covered, Page.chosen = root, covered, nil
        Page.pressing = nil
        back = true
    end
    local found = Stops.read(root, without)
    Page.found = found
    local pad = ownPad()
    if pad and pad.PAD1 then
        -- A has its answer: there is nothing to choose.
        found.stops = {}
    elseif Page.ui.keep and root == Page.ui.frame and found.back.close then
        -- B does not close what is there to stay: its button does.
        local close = found.back.close
        found.stops[#found.stops + 1] = { control = close, place = Stops.place(close), inner = {} }
    end
    Stops.nested(found.stops, Page.ui.board)
    rows(found)
    golden(found)
    local last = Page.chosen
    local stop = last and same(found.stops, last)
    if not stop and last and not back and (not last.scroll or last.scroll:IsVisible()) then
        -- Its row is gone: the one that took its place.
        stop = (last.scroll or root.nearest) and Stops.nearest(found.stops, last.place)
    end
    if not stop and back and not root.fresh then
        for index = #Page.past, 1, -1 do
            stop = stop or same(found.stops, Page.past[index])
        end
        stop = Page.kept[root] and same(found.stops, Page.kept[root]) or stop
    end
    if root.begin then
        -- Where a page asks to begin, once.
        stop = same(found.stops, { control = root.begin }) or stop
        root.begin = nil
    end
    choose(stop or Page.ui.board and worded(found.stops) or Stops.first(found))
    legend()
    drawSigns()
end

-- Brings the choice in sight; a list that draws only the rows in sight puts
-- other things on them.
local function reveal()
    if Page.chosen and Stops.reveal(Page.chosen) then
        Page.read()
    end
end

-- The part that the right stick moves, and the cross where there is nothing
-- more to choose.
local function scrolled()
    if Page.chosen and Page.chosen.scroll then
        return Page.chosen.scroll
    end
    local best, largest
    for _, scroll in ipairs(Page.found.scrolls) do
        local size = (scroll:GetWidth() or 0) * (scroll:GetHeight() or 0)
        if not best or size > largest then
            best, largest = scroll, size
        end
    end
    return best
end

local function go(x, y)
    local from = Page.chosen
    if Page.moving then
        Page.run = (Page.run or 0) + 1
        local far = addon.GamepadBoards.step * (Page.run > 8 and 3 or 1)
        return Page.ui.frame.nudge(x * far, y * far)
    elseif not from then
        local scroll = scrolled()
        if not scroll and Page.ui.beside then
            return Page.ui.beside(x, y)
        end
        return scroll and y ~= 0 and Stops.scroll(scroll, -y * 60)
    elseif x ~= 0 and from.control.turn then
        from.control.turn(x)
        return Page.ui and Page.read()
    elseif x ~= 0 and numbers(from.control) then
        -- Held, it runs.
        Page.run = (Page.run or 0) + 1
        addon.Letters.number(from.control, x, Page.run > 20 and 10 or Page.run > 8 and 5 or 1)
        return Page.read()
    end
    local stops = Page.found.stops
    local stop = Stops.next(stops, from, x, y, y ~= 0 and from.scroll ~= nil)
    -- More of the list may be out of sight, past a title or a picture.
    for _ = 1, 4 do
        if stop or y == 0 or not from.scroll or not Stops.scroll(from.scroll, -y * 60) then
            break
        end
        Page.read()
        from = same(Page.found.stops, from)
        if not from then
            return
        end
        stop = Stops.next(Page.found.stops, from, x, y, true)
    end
    stop = stop or Stops.next(Page.found.stops, from, x, y)
    if stop then
        choose(stop)
        reveal()
        legend()
    elseif y ~= 0 and scrolled() then
        Stops.scroll(scrolled(), -y * 60)
    elseif Page.ui.beside and Page.root == Page.ui.frame then
        Page.ui.beside(x, y)
    end
end

-- The buttons -------------------------------------------------------------------

local function click(control)
    leave()
    if control.viperiumChoices then
        control:SetMenuOpen(true)
    elseif control:GetObjectType() == "EditBox" then
        Page.field = control
        Theme.focus(control)
    elseif control.turn and not control.opens then
        control.turn(1)
    elseif control:IsEnabled() and control:HasScript("OnClick") then
        control:Click("LeftButton")
    end
end

-- What a press did shows now, and once more when the client has measured it.
local function after(back)
    if Page.ui and Page.ui:onScreen() then
        Page.read(back)
        reveal()
        Page.late = 0
    end
end

--- Puts the letters on a field. Those of a window of its own have them already,
--- or are only there to be copied with the keyboard. Returns whether the field
--- has its letters.
function Page.write(field)
    local parent = field
    while parent and parent ~= Page.ui.frame do
        parent = parent:GetParent()
    end
    if parent and not Page.ui.board then
        addon.Letters.open(field, Page.ui.frame)
        return true
    end
    return field == addon.WhisperWindow.field
end

--- Presses a control for the player, as «Altro» does for what stands in it.
function Page.click(control)
    local ui, page = Page.ui, Page.ui.page
    local stop = Page.kept[ui.frame]
    click(control)
    if Page.ui == ui then
        Trail.add(ui, page, stop)
    end
    after()
end

local function accept()
    local stop = Page.chosen
    if not stop or Page.blocked then
        return
    end
    Page.past[#Page.past + 1] = stop
    if #Page.past > 12 then
        table.remove(Page.past, 1)
    end
    if stop.control.kind == "red" and stop.control:IsEnabled() then
        Page.pressing = 0
        return
    end
    Page.click(stop.control)
end

-- One of the buttons with a meaning of their own. An answer gives the joystick
-- back, to the window when it is open.
local function answer(own, button)
    if own.leaves and Page.blocked then
        return
    end
    local ui = Page.ui
    own[2]()
    if own.leaves then
        -- A board that closed has given it back already.
        if Page.ui == ui or not Page.ui then
            addon.GamepadWheel.leave()
        end
        return
    end
    after()
    Page.cross, Page.wait = own.again and button or nil, Page.again
end

local function back()
    if Page.ui.keep and Page.root == Page.ui.frame then
        return Page.ui:toggle()
    end
    local step = previous()
    if not step then
        return Page.ui:toggle()
    elseif addon.ChoiceList.owner then
        addon.ChoiceList.close()
    elseif Page.root.stepBack then
        Page.root.stepBack()
    elseif step == true then
        Page.root:Hide()
    elseif step.from then
        Page.kept[Page.root] = Trail.back(Page.ui)
    elseif step.open then
        step.open()
    else
        step:Click("LeftButton")
    end
    after(true)
end

-- The page before or after the open one in the bar.
local function turnTabs(step)
    local ui, at = Page.ui, 1
    local tabs, open = ui.shownTabs, ui:currentTab()
    for index, tab in ipairs(tabs) do
        at = (tab.key == open or tab.key == ui.page) and index or at
    end
    ui:openTab(tabs[(at - 1 + step) % #tabs + 1].key)
end

local function turnPlaces(crumb, step)
    local list, at = crumb.menu(), nil
    for index, place in ipairs(list) do
        at = place.selected and index or at
    end
    local place = list[at and (at - 1 + step) % #list + 1 or 1]
    if place and place.open then
        place.open()
    end
end

local function turn(bar, step)
    if not bar then
        return
    end
    leave()
    if bar == Page.ui.tabStrip then
        turnTabs(step)
    elseif bar.turn then
        bar.turn(step)
    else
        turnPlaces(bar, step)
    end
    after()
end

-- Whether the page changed by itself, or what is over it.
local function changed()
    local stop = Page.chosen
    return scope() ~= Page.root
        or stop ~= nil
            and (not stop.control:IsVisible() or stop.entry ~= nil and stop.control.entry ~= stop.entry)
end

-- X and Y act on the chosen thing also when they come before the page followed
-- the choice.
local function follow()
    if Page.chosen and not Page.entered then
        enter()
    end
end

--- A button goes down. The cross repeats while it is held, LT and RT wait to be
--- let go: with another button they are not theirs.
function Page.press(button)
    Page.alone = button
    Trail.look(Page.ui)
    if changed() then
        -- The page moved by itself after the last look: what A and X were pressed
        -- for is no longer there.
        Page.read()
        if button == "PAD1" or button == "PAD3" then
            return
        end
    end
    local pad = ownPad()
    if cross[button] then
        Page.cross, Page.wait, Page.run = button, Page.again, 0
        go(unpack(cross[button]))
    elseif Page.moving then
        if button == "PAD1" or button == "PAD2" then
            Page.moving = nil
            after()
        end
    elseif pad and pad[button] then
        answer(pad[button], button)
    elseif Page.held.PADLTRIGGER or Page.held.PADRTRIGGER then
        return
    elseif button == "PAD1" then
        accept()
    elseif button == "PAD2" then
        back()
    elseif button == "PAD3" then
        follow()
        local gold = wanted()
        if not gold then
            -- A list may have written it for the chosen entry after the page was read.
            Page.read()
            gold = wanted()
        end
        if gold and gold:IsEnabled() and not Page.blocked then
            Page.click(gold)
        end
    elseif button == "PAD4" then
        follow()
        addon.GamepadSheet.open()
        after()
    elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        turn(Page.near, button == "PADLSHOULDER" and -1 or 1)
    end
end

--- A button comes up.
function Page.release(button)
    if button == Page.cross then
        Page.cross = nil
    elseif button == "PAD1" then
        Page.pressing = nil
        if Page.glow then
            Page.glow.held:Hide()
        end
    end
end

-- The client may keep LT and RT for its Shift and its Ctrl and not tell of them
-- as buttons: they are read as they are.
local function triggers()
    for button, step in pairs({ PADLTRIGGER = -1, PADRTRIGGER = 1 }) do
        local platform = Page.ui.core.platform
        local down = platform:read(platform.api.IsKeyDown, button) == true
        if down and not Page.held[button] then
            Page.alone = button
        elseif Page.held[button] and not down and Page.alone == button then
            Page.held[button] = nil
            turn(Page.far, step)
            return
        end
        Page.held[button] = down or nil
    end
end

local function holding(elapsed)
    local control, held = Page.chosen.control, Page.glow.held
    Page.pressing = Page.pressing + elapsed
    held:Show()
    held:SetWidth(math.max(1, (control:GetWidth() - 2) * math.min(1, Page.pressing / Page.hold)))
    if Page.pressing >= Page.hold then
        Page.pressing = nil
        held:Hide()
        Page.click(control)
    end
end

--- The left stick, as the cross: one step each time it is pushed, then again
--- and again while it is held.
function Page.lean(x, y)
    local far, button = math.max(math.abs(x), math.abs(y)), nil
    if far >= (Page.leaning and 0.35 or 0.55) then
        if math.abs(x) > math.abs(y) then
            button = x > 0 and "PADDRIGHT" or "PADDLEFT"
        else
            button = y > 0 and "PADDUP" or "PADDDOWN"
        end
    end
    if button ~= Page.leaning then
        local last = Page.leaning
        Page.leaning = button
        if last then
            Page.release(last)
        end
        if button then
            Page.press(button)
        end
    end
end

--- The right stick, up and down.
function Page.stick(y)
    Page.pushed = math.abs(y) > 0.15 and y or nil
end

--- As time passes, while the window has the joystick.
function Page.tick(elapsed)
    Page.blocked = Page.blocked and Page.blocked > elapsed and Page.blocked - elapsed or nil
    if Page.sliding and Page.chosen then
        slide(elapsed)
    end
    triggers()
    if not Page.ui then
        return
    end
    if Page.pressing and Page.chosen then
        holding(elapsed)
    end
    if Page.cross then
        Page.wait = Page.wait - elapsed
        if Page.wait <= 0 then
            Page.wait = Page.every
            if cross[Page.cross] then
                go(unpack(cross[Page.cross]))
            else
                local pad = ownPad()
                if pad and pad[Page.cross] then
                    pad[Page.cross][2]()
                    after()
                end
            end
        end
    end
    if not Page.ui then
        -- What was held closed it.
        return
    end
    if Page.pushed then
        local scroll = scrolled()
        if scroll and Stops.scroll(scroll, -Page.pushed * Page.speed * elapsed) then
            leave()
            legend()
            drawSigns()
        end
    end
    Page.since = Page.since + elapsed
    if Page.chosen and not Page.entered and Page.since >= patience() then
        enter()
        -- A row under the pointer may turn its button golden.
        legend()
    end
    Page.late = (Page.late or 0) + elapsed
    if Page.late >= Page.look then
        Page.late = 0
        if Page.settling or not Page.chosen or changed() then
            Page.settling = nil
            Page.read()
        elseif wanted() ~= Page.told then
            -- The page made another button golden.
            legend()
        elseif Page.strip.large then
            writeNews(Page.strip)
        end
    end
end

-- Taking the joystick and giving it back ---------------------------------------

-- The line of the buttons: under a board a box of its own; in the window the foot
-- of the screen, whose box ends out of sight on three sides.
local function placeLine(staged)
    local line, stage = Page.strip, addon.GamepadStage
    line.start = staged and stage.margin + 12 or 14
    line.large = staged
    line:SetScale(staged and Page.ui.frame:GetScale() or 1)
    line:SetClampedToScreen(not staged)
    line:SetFrameStrata(staged and "HIGH" or "FULLSCREEN_DIALOG")
    line:SetHeight(staged and stage.foot + 12 or Page.line - 4)
    line:ClearAllPoints()
    if staged then
        line:SetPoint("BOTTOMLEFT", UIParent, -12, -12)
        line:SetPoint("BOTTOMRIGHT", UIParent, 12, -12)
    end
    for _, sign in ipairs(Page.allSigns) do
        sign:SetScale(line:GetScale())
        sign:SetSize(staged and stage.sign or 20, staged and stage.sign or 20)
    end
end

--- The window takes the whole screen. It stays so until it closes: shrinking at
--- each look at the wheel would make it jump.
function Page.grow(ui)
    if Page.grown ~= ui then
        Page.grown = ui
        addon.GamepadStage.open(ui)
        if ui:onScreen() then
            ui:refresh()
        end
    end
end

--- The window takes the joystick, or a board over the game (GamepadBoards.lua),
--- with what was chosen the last time.
function Page.start(ui)
    if Page.ui then
        Page.stop()
    end
    Page.ui, Page.held = ui, {}
    Page.past, Page.kept = Page.past or {}, Page.kept or setmetatable({}, { __mode = "k" })
    Page.glow, Page.strip = Page.glow or buildGlow(), Page.strip or buildLine()
    Page.nearSigns = Page.nearSigns or { buildSign(), buildSign() }
    Page.farSigns = Page.farSigns or { buildSign(), buildSign() }
    Page.goldSign = Page.goldSign or buildSign()
    Page.edge = Page.edge or CreateFrame("Frame", nil, ui.frame)
    Page.edge:SetParent(ui.frame)
    Page.edge:SetAllPoints(ui.frame)
    Page.edge:SetFrameStrata(ui.frame:GetFrameStrata())
    Page.edge:SetFrameLevel(math.min(9000, ui.frame:GetFrameLevel() + 60))
    Page.edge.line = Page.edge.line or Theme.roundGlow(Page.edge, colors.goldTitle)
    -- On the whole screen there is nothing around the page to tell it from.
    Page.edge:SetShown(ui.board ~= nil)
    Page.allSigns =
        { Page.goldSign, Page.nearSigns[1], Page.nearSigns[2], Page.farSigns[1], Page.farSigns[2] }
    local line = Page.strip
    if ui.board then
        -- Under the board, or over it at the foot of the screen (fitLine).
        local place = Stops.place(ui.frame)
        Page.low = place ~= nil and place[2] < (Page.line + 8) * UIParent:GetEffectiveScale()
    else
        Page.grow(ui)
    end
    placeLine(not ui.board)
    line:Show()
    Page.since, Page.late, Page.settling, Page.pushed = 0, 0, true, nil
    Page.root, Page.chosen, Page.cross, Page.pressing, Page.blocked = nil, nil, nil, nil, nil
    Page.moving, Page.run, Page.leaning = nil, nil, nil
    Page.read(true)
    reveal()
    -- A page that opens on its field, as Cerca does, opens on the letters.
    local view = not ui.board and ui.activeView
    if view and view.asking then
        view.asking = nil
        Page.write(view.field)
        Page.read()
    end
end

--- Another joystick was connected: the pictures on screen become its own.
function Page.pictures()
    if Page.ui then
        drawSigns()
        legend()
    end
end

--- Everything of ours goes away; the window stays as it is.
function Page.stop()
    local ui = Page.ui
    if not ui then
        return
    end
    leave()
    stopWriting()
    if Page.chosen then
        light(Page.chosen.control, false)
    end
    Page.ui, Page.sliding, Page.cross, Page.pushed = nil, nil, nil, nil
    addon.GamepadSheet.close()
    Page.glow:Hide()
    Page.strip:Hide()
    Page.edge:Hide()
    Page.goldSign:Hide()
    for _, pair in ipairs({ Page.nearSigns, Page.farSigns }) do
        pair[1]:Hide()
        pair[2]:Hide()
    end
    addon.Letters.close()
    if ui.left then
        ui.left()
    end
end

--- The window has closed, or the joystick is off: it has its own size and place
--- again.
function Page.restore()
    local ui = Page.grown
    if ui then
        Page.grown = nil
        Page.strip:Hide()
        addon.GamepadStage.close(ui)
        if ui:onScreen() then
            -- Still open: the page is the one of the mouse again.
            ui:refresh()
        end
    end
end

--- The chosen control, for the tests and for «Altro».
function Page.current()
    return Page.chosen and Page.chosen.control, Page.chosen
end
