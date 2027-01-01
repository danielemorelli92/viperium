local _, addon = ...
local L, Theme, Shell = addon.L, addon.Theme, addon.Shell
local colors = Theme.colors

-- A trial of the joystick wheel, started from Opzioni while the client shows
-- its gamepad interface. It answers, in the game, what the code of the client
-- does not tell: do the two keys with LT reach the addon, does a frame of ours
-- hear the joystick, does everything go back to the game. To remove it, delete
-- this file, its two pictures, its row in ReleaseView and its keys in
-- Bindings.xml and Main.
--
-- One frame hears the buttons, and only while the wheel is open or a page has
-- the joystick. The client's own navigation is never touched
-- (docs/ADDON-RULES.md). Nothing is saved: a /reload ends the trial.
local Wheel = { hold = 1, beat = 0.25, push = 0.5, rest = 0.25, settle = 0.15 }
addon.GamepadWheel = Wheel

local SIZE, RADIUS, TOP_RADIUS = 560, 200, 214
local art = {
    wedge = "Interface\\AddOns\\Viperium\\WheelWedge.tga",
    edge = "Interface\\AddOns\\Viperium\\WheelEdge.tga",
}

-- Clockwise from the top: an entry of the menu, or a page of the bar. The
-- places never move.
Wheel.faces = {
    {
        { group = "equipment" },
        { group = "bis" },
        { group = "professions" },
        { group = "class" },
        { group = "dungeons" },
        { group = "reputations" },
        { group = "quests" },
        { group = "discoveries" },
    },
    {
        { group = "events" },
        { group = "goals" },
        { group = "help" },
        { group = "crafting" },
        { group = "guild" },
        { page = "options", icon = "options" },
        { page = "notifications", icon = "notifications" },
        { page = "search", icon = "search" },
    },
}

local groups = {}
for _, group in ipairs(Shell.groups) do
    groups[group.key] = group
end

-- The keys of the trial: the button pressed with LT and what it does.
local keys = { { "PADFORWARD", "VIPERIUM_WHEEL" }, { "PADBACK", "VIPERIUM_TAKE" } }
local names = {
    PAD1 = "A",
    PAD2 = "B",
    PAD3 = "X",
    PAD4 = "Y",
    PADLSHOULDER = "LB",
    PADRSHOULDER = "RB",
    PADLTRIGGER = "LT",
    PADRTRIGGER = "RT",
    PADFORWARD = "Menu",
    PADBACK = "View",
}
local cross = { PADDUP = { 0, 1 }, PADDRIGHT = { 1, 0 }, PADDDOWN = { 0, -1 }, PADDLEFT = { -1, 0 } }
-- The clicks of the sticks stay with the game (run, ping).
local passed = { PADLSTICK = true, PADRSTICK = true }

local function native(name, ...)
    local run = Wheel.ui.core.platform.api[name]
    if type(run) == "function" then
        return Wheel.ui.core.platform:read(run, ...)
    end
end

local function fighting()
    return native("InCombatLockdown") ~= false
end

-- The client makes Shift, Ctrl or Alt of a held trigger, so LT with a button is
-- a key of its own. Which of the three is a setting of the client.
local function trigger()
    local cvars = Wheel.ui.core.platform.api.C_CVar
    local read = type(cvars) == "table" and cvars.GetCVar
    for _, modifier in ipairs({ "Shift", "Ctrl", "Alt" }) do
        if Wheel.ui.core.platform:read(read, "GamePadEmulate" .. modifier) == "PADLTRIGGER" then
            return modifier:upper() .. "-"
        end
    end
end

-- What a key does now: under the overrides of the addons, for the client, and
-- in the separate set of keys of its gamepad interface.
local function purpose(chord)
    local enum = Wheel.ui.core.platform.api.Enum
    local contexts = type(enum) == "table" and enum.BindingContext
    local set = type(contexts) == "table" and contexts.GamepadModeInGameCore
    local action = native("GetBindingAction", chord, true)
    if (not action or action == "") and set then
        action = native("GetBindingAction", chord, true, set)
    end
    return action or ""
end

-- Gives the two keys until the trial ends. They are laid over the keys of the
-- player, which stay as they are: the client never saves these, not even when
-- the player changes a key meanwhile. A key that does something already is left
-- alone. Returns whether both are ours.
local function assign()
    local held, both = trigger(), true
    Wheel.owner = Wheel.owner or CreateFrame("Frame", nil, UIParent)
    for _, key in ipairs(keys) do
        local chord = held and held .. key[1]
        if chord and purpose(chord) == "" then
            native("SetOverrideBinding", Wheel.owner, true, chord, key[2])
        end
        both = both and chord ~= nil and purpose(chord) == key[2]
    end
    return both
end

--- Which segment a direction points to, 1 at the top and then clockwise.
function Wheel.segment(x, y)
    return math.floor(math.deg(math.atan2(x, y)) / 45 + 0.5) % 8 + 1
end

-- What hears the joystick -----------------------------------------------------

-- The client tells a frame of each press before its own bindings, and takes it
-- for itself only when this switch says so. It is refused in combat; by then
-- the frame is hidden and hears nothing.
local function answer(frame, kept)
    if not fighting() then
        frame:SetPropagateKeyboardInput(not kept)
    end
    return not kept
end

local function buildEar()
    local ear = CreateFrame("Frame", nil, UIParent)
    -- Above the client's own listeners, which take the right stick while the
    -- bags, the map or its wheel are open.
    ear:SetFrameStrata("TOOLTIP")
    ear:SetSize(1, 1)
    ear:SetPoint("TOPLEFT")
    ear:Hide()
    ear:EnableGamePadButton(true)
    ear:EnableGamePadStick(true)
    ear:SetScript("OnGamePadButtonDown", function(frame, button)
        return answer(frame, Wheel.press(button:match("PAD%w+$") or button))
    end)
    ear:SetScript("OnGamePadButtonUp", function(_, button)
        Wheel.held[button:match("PAD%w+$") or button] = nil
        return false
    end)
    ear:SetScript("OnGamePadStick", function(frame, stick, x, y)
        -- The left one walks; on a page the right one turns the camera.
        local ours = Wheel.mode == "wheel" and stick ~= "Movement" and stick ~= "Left"
        if ours then
            Wheel.point(x, y)
        end
        return answer(frame, ours)
    end)
    ear:SetScript("OnEvent", function()
        Wheel.release()
    end)
    return ear
end

local function listen(mode)
    Wheel.mode, Wheel.held = mode, {}
    -- What the client refuses from here on is written with this beside it.
    addon.GameWindows.did(Wheel.ui.core.platform, "wheel")
    Wheel.ear = Wheel.ear or buildEar()
    Wheel.ear:RegisterEvent("PLAYER_REGEN_DISABLED")
    Wheel.ear:Show()
end

--- Everything back to the game; an open page stays on screen.
function Wheel.release()
    Wheel.mode, Wheel.held = nil, {}
    if Wheel.ear then
        Wheel.ear:UnregisterEvent("PLAYER_REGEN_DISABLED")
        Wheel.ear:Hide()
    end
    if Wheel.frame then
        Wheel.frame:Hide()
    end
    if Wheel.strip then
        Wheel.strip:Hide()
    end
end

-- The wheel -------------------------------------------------------------------

local function buildSegment(frame, index)
    local angle = (index - 1) * math.pi / 4
    local segment = CreateFrame("Frame", nil, frame)
    segment:SetSize(SIZE, SIZE)
    segment:SetPoint("CENTER")
    for _, part in ipairs({ "wedge", "edge" }) do
        local texture = segment:CreateTexture(nil, part == "wedge" and "BACKGROUND" or "BORDER")
        texture:SetAllPoints()
        texture:SetTexture(art[part])
        -- The client turns the other way round.
        texture:SetRotation(-angle)
        segment[part] = texture
    end
    local radius = index == 1 and TOP_RADIUS or RADIUS
    local x, y = math.sin(angle) * radius, math.cos(angle) * radius
    segment.icon = Theme.icon(segment, "overview", 44)
    segment.icon:SetPoint("CENTER", x, y + 12)
    segment.label = Theme.text(segment, "panel", colors.text)
    segment.label:SetPoint("TOP", segment, "CENTER", x, y - 14)
    segment.badge = Theme.countBadge(segment)
    segment.badge:SetPoint("CENTER", segment, "CENTER", x + 26, y + 30)
    return segment
end

-- A line above or below the wheel, readable over any place of the game.
local function buildLine(frame, role, color, side, height)
    local line = Theme.text(frame, role, color)
    line:SetPoint("CENTER", frame, side, 0, side == "TOP" and -height / 2 or height / 2)
    local ground = Theme.rectangle(frame, colors.window, "BACKGROUND")
    ground:SetPoint("TOPLEFT", line, "TOPLEFT", -18, 8)
    ground:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 18, -8)
    return line
end

local function buildWheel()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("FULLSCREEN")
    frame:SetSize(860, SIZE + 120)
    frame:SetPoint("CENTER")
    frame.ground = Theme.disc(frame, SIZE + 20, colors.backdrop, "BACKGROUND")
    frame.ground:SetPoint("CENTER")
    frame.ground:SetAlpha(0.72)
    frame.segments = {}
    for index = 1, 8 do
        frame.segments[index] = buildSegment(frame, index)
    end
    frame.rim = Theme.disc(frame, 204, colors.edge, "ARTWORK", 1)
    frame.rim:SetPoint("CENTER")
    frame.middle = Theme.disc(frame, 200, colors.flyout, "ARTWORK", 2)
    frame.middle:SetPoint("CENTER")
    frame.emblem = frame:CreateTexture(nil, "OVERLAY")
    frame.emblem:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    frame.emblem:SetSize(76, 76)
    frame.emblem:SetPoint("CENTER", 0, 14)
    frame.home = Theme.text(frame, "bar", colors.goldTitle)
    frame.home:SetPoint("CENTER", 0, -42)
    frame.home:SetText(Shell.caption(groups.home))
    frame.title = buildLine(frame, "page", colors.goldTitle, "TOP", 40)
    frame.help = buildLine(frame, "panel", colors.text, "BOTTOM", 36)
    frame.help:SetText(L.gamepadWheel.help)
    frame:Hide()
    return frame
end

local function count(group)
    local sum = 0
    for _, page in ipairs(group and group.pages or {}) do
        local value = (Wheel.ui.pageCounts or {})[page]
        sum = sum + (type(value) == "number" and value or 0)
    end
    return sum
end

local function draw()
    local frame = Wheel.frame
    frame.title:SetText(L.gamepadWheel.faces[Wheel.face])
    for index, segment in ipairs(frame.segments) do
        local entry = Wheel.faces[Wheel.face][index]
        local group = groups[entry.group]
        local lit = index == Wheel.chosen
        segment.label:SetText(group and Shell.caption(group) or L[entry.page])
        segment.label:SetTextColor(unpack(lit and colors.selectedText or colors.text))
        Theme.setIcon(
            segment.icon,
            group and group.icon or entry.icon,
            lit and colors.goldTitle or colors.gold
        )
        Theme.setCountBadge(segment.badge, count(group))
        segment.wedge:SetVertexColor(unpack(lit and colors.emerald or colors.flyout))
        segment.edge:SetVertexColor(unpack(lit and colors.goldBright or colors.edge))
    end
end

--- Opens the wheel, always on the first face. In combat it only says why not.
function Wheel.open()
    if not Wheel.ui or addon.releaseBlocked then
        return
    elseif fighting() then
        addon.Widgets.printLine(L.gamepadWheel.combat)
        return
    end
    -- Opened over a page, B goes back to it.
    local back = Wheel.mode == "page"
    Wheel.release()
    Wheel.back = back
    Wheel.frame = Wheel.frame or buildWheel()
    Wheel.face, Wheel.chosen, Wheel.pushed = 1, nil, false
    -- A stick already pushed when the wheel opens chooses nothing until it rests.
    Wheel.opened, Wheel.ignored = native("GetTime") or 0, false
    draw()
    Wheel.frame:Show()
    listen("wheel")
end

local function choose(index)
    if index ~= Wheel.chosen then
        Wheel.chosen = index
        draw()
    end
end

-- The right stick: pushed, it lights a segment; let go, it opens it.
function Wheel.point(x, y)
    local length = math.sqrt(x * x + y * y)
    if length < Wheel.rest then
        Wheel.ignored = false
        if Wheel.pushed then
            Wheel.pushed = false
            Wheel.enter()
        end
    elseif length >= Wheel.push and not Wheel.ignored then
        if not Wheel.pushed and (native("GetTime") or 0) - Wheel.opened < Wheel.settle then
            Wheel.ignored = true
            return
        end
        Wheel.pushed = true
        choose(Wheel.segment(x, y))
    end
end

--- Opens the lit page, or Panoramica when none is.
function Wheel.enter()
    local ui, entry = Wheel.ui, Wheel.chosen and Wheel.faces[Wheel.face][Wheel.chosen]
    Wheel.release()
    -- The rehearsal has no window to open.
    if ui.sample then
        return
    elseif not ui:onScreen() then
        ui:show()
    end
    if not ui:onScreen() then
        return
    elseif entry and entry.page then
        ui:navigate(entry.page)
    else
        ui:openGroup(groups[entry and entry.group or "home"])
    end
    Wheel.take()
end

-- A page with the joystick ----------------------------------------------------

local function buildStrip()
    local strip = CreateFrame("Frame", nil, UIParent)
    strip:SetFrameStrata("FULLSCREEN")
    strip:SetSize(680, 44)
    strip:SetPoint("BOTTOM", 0, 40)
    Theme.raise(strip, colors.window, colors.goldTitle)
    strip.help = Theme.text(strip, "panel", colors.text)
    strip.help:SetPoint("LEFT", 16, 0)
    strip.help:SetText(L.gamepadWheel.page)
    strip.key = Theme.text(strip, "panel", colors.goldTitle)
    strip.key:SetPoint("RIGHT", -16, 0)
    strip:Hide()
    return strip
end

--- Gives the joystick to the window, opened again where it was.
function Wheel.take()
    local ui = Wheel.ui
    if not ui or addon.releaseBlocked then
        return
    elseif fighting() then
        addon.Widgets.printLine(L.gamepadWheel.combat)
        return
    end
    if not ui:onScreen() then
        ui:show()
    end
    if not ui:onScreen() then
        return
    end
    Wheel.release()
    Wheel.strip = Wheel.strip or buildStrip()
    Wheel.strip.key:SetText("")
    Wheel.strip:Show()
    if Wheel.watched ~= ui.frame then
        Wheel.watched = ui.frame
        -- Closed with the mouse or with Esc: nothing of ours hears any more.
        ui.frame:HookScript("OnHide", function()
            if Wheel.mode == "page" then
                Wheel.release()
            end
        end)
    end
    listen("page")
end

-- The chapter before or after the open one.
local function turn(step)
    local ui = Wheel.ui
    local group, view = Shell.groupOf(ui.page), ui[ui.page]
    local screen = type(view) == "table" and view.shellTab and view:shellTab()
    local pages, current = {}, 1
    for _, key in ipairs(group and group.pages or {}) do
        if ui.tabs[key].available then
            pages[#pages + 1] = key
            if key == ui.page or screen and key == ui.page .. "#" .. screen then
                current = #pages
            end
        end
    end
    if #pages > 1 then
        ui:openTab(pages[(current - 1 + step) % #pages + 1])
    end
end

local function pressWheel(button)
    if cross[button] then
        local x, y = 0, 0
        for name, direction in pairs(cross) do
            if Wheel.held[name] then
                x, y = x + direction[1], y + direction[2]
            end
        end
        if x ~= 0 or y ~= 0 then
            choose(Wheel.segment(x, y))
        end
    elseif button == "PAD1" then
        Wheel.enter()
    elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        -- The same place stays lit: the stick may still point to it.
        Wheel.face = 3 - Wheel.face
        draw()
    elseif button == "PAD2" and Wheel.back then
        Wheel.take()
    elseif button == "PAD2" or button == "PADBACK" then
        Wheel.release()
    elseif button == "PADFORWARD" then
        -- On to the game, which opens its own wheel; with LT it is the key that
        -- opened ours, and would open it again.
        Wheel.release()
        return native("IsKeyDown", "PADLTRIGGER") == true
    end
    return true
end

local function pressPage(button)
    Wheel.strip.key:SetText(
        L.gamepadWheel.pressed:format(names[button] or cross[button] and L.gamepadWheel.cross or button)
    )
    if button == "PAD2" then
        Wheel.release()
        Wheel.ui:toggle()
    elseif button == "PADLSHOULDER" then
        turn(-1)
    elseif button == "PADRSHOULDER" then
        turn(1)
    elseif button == "PADFORWARD" then
        Wheel.open()
    elseif button == "PADBACK" then
        Wheel.release()
    end
    return true
end

--- A button of the joystick; returns whether the game must not have it.
function Wheel.press(button)
    if not Wheel.mode or passed[button] or fighting() or addon.releaseBlocked then
        return false
    end
    Wheel.held[button] = true
    return (Wheel.mode == "wheel" and pressWheel or pressPage)(button)
end

-- The trial -------------------------------------------------------------------

--- What its row in Opzioni says.
function Wheel.about()
    local words = L.gamepadWheel
    return Wheel.active and (Wheel.complete and words.ready or words.sticks) or words.hint
end

-- Without the keys: both sticks held down for a second. Nothing is kept from
-- the game, the state is only read.
local function watchSticks()
    local timer = Wheel.ui.core.platform.api.C_Timer
    if type(timer) ~= "table" or type(timer.NewTicker) ~= "function" then
        return
    end
    local since = 0
    Wheel.ticker = timer.NewTicker(Wheel.beat, function()
        if
            not Wheel.mode
            and not fighting()
            and native("IsKeyDown", "PADLSTICK")
            and native("IsKeyDown", "PADRSTICK")
        then
            since = since + Wheel.beat
            if since >= Wheel.hold then
                since = 0
                Wheel.open()
            end
        else
            since = 0
        end
    end)
end

--- Starts the trial and opens the wheel. Returns false when it cannot.
function Wheel.start(ui)
    Wheel.ui, Wheel.held = ui, {}
    if Wheel.active or fighting() or not UIParent or not addon.GameWindows.gamepad(ui.core.platform) then
        return false
    end
    Wheel.active, Wheel.complete = true, assign()
    watchSticks()
    Wheel.open()
    return true
end

--- Ends it: the two keys do what they did before.
function Wheel.stop()
    if not Wheel.active or fighting() then
        return
    end
    Wheel.release()
    native("ClearOverrideBindings", Wheel.owner)
    if Wheel.ticker then
        Wheel.ticker:Cancel()
    end
    Wheel.active, Wheel.complete, Wheel.ticker = nil, nil, nil
end
