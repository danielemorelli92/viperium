local _, addon = ...
local L, Theme, Shell = addon.L, addon.Theme, addon.Shell
local colors = Theme.colors

-- A trial of the joystick wheel, started from Opzioni while the client shows
-- its gamepad interface. It answers, in the game, what the code of the client
-- does not tell: do the two keys with LT reach the addon, does a frame of ours
-- hear the joystick, does everything go back to the game. To remove it, delete
-- this file, its row in ReleaseView and its keys in
-- Bindings.xml and Main.
--
-- One frame hears the buttons, and only while the wheel is open or a page has
-- the joystick. The client's own navigation is never touched
-- (docs/ADDON-RULES.md). Nothing is saved: a /reload ends the trial.
local Wheel = { hold = 1, beat = 0.25, push = 0.5, rest = 0.2 }
addon.GamepadWheel = Wheel

-- The wheel stands where the client's own does and is drawn with the same
-- pieces of its art, in the same places (Blizzard_Gamepad, GamepadRadial.xml):
-- the disc 540 wide, the lit segment 150 from the middle, the sign 100, the
-- name further out. Only the signs and the names are ours.
local WIDTH, HEIGHT, SEGMENT, SIGN = 400, 590, 150, 100
-- From the sign to its name, clockwise from the top; at the sides there is
-- less room for it.
local labels = {
    { 0, 60, 112 },
    { 30, 45, 80 },
    { 60, 0, 80 },
    { 30, -45, 80 },
    { 0, -60, 112 },
    { -30, -45, 80 },
    { -60, 0, 80 },
    { -30, 45, 80 },
}
-- The two buttons that turn the wheel, as the joystick in use names them.
local shoulders = {
    Letters = { "gamepad-xbox1-trigger-lb-normal", "gamepad-xbox1-trigger-rb-normal" },
    Shapes = { "gamepad-ps-triggerl1-normal", "gamepad-ps-triggerr1-normal" },
    Reverse = { "gamepad-switch-128x-shoulder-l-normal", "gamepad-switch-128x-shoulder-r-normal" },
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

local function native(name, ...)
    local run = Wheel.ui.core.platform.api[name]
    if type(run) == "function" then
        return Wheel.ui.core.platform:read(run, ...)
    end
end

-- A button as the client writes it: with its picture on the joystick in use.
local function sign(button)
    local text = native("GetBindingText", button, true)
    return type(text) == "string" and text ~= "" and text ~= button and text or names[button] or button
end

local function fighting()
    return native("InCombatLockdown") ~= false
end

-- The sounds of the client's own wheel.
local function sound(name)
    local kit = Wheel.ui.core.platform.api.SOUNDKIT
    local id = type(kit) == "table" and kit["GAMEPAD_RADIAL_MENU_" .. name]
    if type(id) == "number" then
        native("PlaySound", id)
    end
end

-- The joystick in use: its sticks and how its buttons are named.
local function device()
    local pads = Wheel.ui.core.platform.api.C_GamePad
    if type(pads) ~= "table" then
        return {}
    end
    local platform = Wheel.ui.core.platform
    local id = platform:read(pads.GetActiveDeviceID)
    return platform:read(pads.GetDeviceMappedState, id) or {}, pads
end

-- Whether the right stick is pushed now.
local function pushed()
    local state, pads = device()
    for index, stick in ipairs(type(state.sticks) == "table" and state.sticks or {}) do
        if Wheel.ui.core.platform:read(pads.StickIndexToConfigName, index - 1) == "Camera" then
            return stick.x * stick.x + stick.y * stick.y >= Wheel.rest * Wheel.rest
        end
    end
    return false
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

-- What each stick said while the wheel was open, by the name the client gives
-- it. It closed once by itself, and only the game can tell why: the report of
-- Diagnostica carries this (Wheel.trace).
local function note(stick, x, y)
    local told = Wheel.heard[stick] or { count = 0, far = 0 }
    Wheel.heard[stick] = told
    told.count, told.last = told.count + 1, math.sqrt(x * x + y * y)
    told.far = math.max(told.far, told.last)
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
        -- The client tells each move several times: of the stick as it is, of
        -- "Camera", which has the dead zone taken off, and of others that stay
        -- at rest. Two of them together look like a stick pushed and let go, so
        -- only the one that the client's own wheel reads counts. On a page it
        -- turns the camera.
        local open = Wheel.mode == "wheel"
        local ours = open and stick == "Camera"
        if open then
            note(stick, x, y)
        end
        if ours then
            Wheel.point(x, y)
        end
        return answer(frame, ours)
    end)
    ear:SetScript("OnEvent", function()
        Wheel.release("combat")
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

--- Everything back to the game; an open page stays on screen. `by` is what
--- closed the wheel, for the report.
function Wheel.release(by)
    Wheel.mode, Wheel.held = nil, {}
    if Wheel.ear then
        Wheel.ear:UnregisterEvent("PLAYER_REGEN_DISABLED")
        Wheel.ear:Hide()
    end
    if Wheel.frame and Wheel.frame:IsShown() then
        Wheel.frame:Hide()
        Wheel.closed = by or "other"
        sound("CLOSE")
    end
    if Wheel.strip then
        Wheel.strip:Hide()
    end
end

-- The wheel -------------------------------------------------------------------

-- A piece of the client's art. The large ones take their size from the client,
-- as in its own wheel; the numbers are then only for the previews.
local function piece(frame, atlas, width, height, level, large)
    local texture = frame:CreateTexture(nil, "BACKGROUND", nil, level or 0)
    texture:SetSize(width, height)
    texture:SetAtlas(atlas, large)
    return texture
end

local function direction(index, distance)
    local angle = (index - 1) * math.pi / 4
    return math.sin(angle) * distance, math.cos(angle) * distance
end

local function buildSegment(frame, index)
    local segment = CreateFrame("Frame", nil, frame)
    segment:SetSize(60, 60)
    segment:SetPoint("CENTER", frame.disc, "CENTER", direction(index, SIGN))
    segment.icon = Theme.icon(segment, "overview", 46)
    segment.icon:SetPoint("CENTER")
    local x, y, width = unpack(labels[index])
    segment.label = Theme.text(segment, "meta", colors.goldTitle)
    segment.label:SetSize(width, 40)
    segment.label:SetPoint("CENTER", x, y)
    segment.label:SetJustifyH("CENTER")
    segment.label:SetJustifyV("MIDDLE")
    segment.badge = Theme.countBadge(segment)
    segment.badge:SetPoint("CENTER", 22, 20)
    return segment
end

local function buildWheel()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("FULLSCREEN")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER", 312, 0)
    frame.disc = piece(frame, "gamepad-radial-menu-wheelbg", 540, 541, 0, true)
    frame.disc:SetPoint("CENTER", 0, 10)
    frame.lit = piece(frame, "gamepad-radial-menu-selected", 169, 165, 2, true)
    frame.segments = {}
    for index = 1, 8 do
        frame.segments[index] = buildSegment(frame, index)
    end
    -- In the middle what A opens with nothing lit.
    frame.emblem = frame:CreateTexture(nil, "ARTWORK")
    frame.emblem:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    frame.emblem:SetSize(58, 58)
    frame.emblem:SetPoint("CENTER", frame.disc, "CENTER", 0, 10)
    frame.home = Theme.text(frame, "meta", colors.goldTitle)
    frame.home:SetPoint("CENTER", frame.disc, "CENTER", 0, -32)
    frame.title = Theme.text(frame, "bar", colors.text)
    frame.title:SetPoint("BOTTOM", frame, "TOP", 0, 25)
    local top = piece(frame, "gamepad-radial-menu-toptext", 487, 75, -1, true)
    top:SetPoint("TOP", frame.title, "BOTTOM", 0, 4)
    frame.dots, frame.shoulders = {}, {}
    for face = 1, 2 do
        local side = face == 1 and -1 or 1
        frame.dots[face] = piece(frame, "gamepad-radialgamemenu-cursorbg-inactive", 15, 15, 3)
        frame.dots[face]:SetPoint("TOP", frame.title, "BOTTOM", 10 * side, -24)
        frame.shoulders[face] = piece(frame, shoulders.Letters[face], 26, 26, 3)
        frame.shoulders[face]:SetPoint("CENTER", frame.dots[face], "CENTER", 28 * side, -2)
    end
    local bottom = piece(frame, "gamepad-radial-menu-bottomtext", 570, 151, -1, true)
    bottom:SetPoint("CENTER", frame, "BOTTOM", 0, -5)
    frame.help = Theme.text(frame, "meta", colors.goldTitle)
    frame.help:SetPoint("CENTER", bottom, "CENTER", 0, 0)
    frame.help:SetJustifyH("CENTER")
    frame.help:SetSpacing(6)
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

-- As in the wheel of the client the light jumps from a segment to the next,
-- with a sound, and nothing else moves.
local function light()
    local lit, index = Wheel.frame.lit, Wheel.chosen
    lit:SetShown(index ~= nil)
    if index then
        lit:ClearAllPoints()
        lit:SetPoint("CENTER", Wheel.frame.disc, "CENTER", direction(index, SEGMENT))
        -- The picture points down; the client turns it the other way round.
        lit:SetRotation(math.pi - (index - 1) * math.pi / 4)
    end
end

local function draw()
    local frame = Wheel.frame
    local named = shoulders[device().labelStyle] or shoulders.Letters
    frame.title:SetText(L.gamepadWheel.faces[Wheel.face])
    frame.home:SetText(sign("PAD1") .. " " .. Shell.caption(groups.home))
    frame.help:SetText(L.gamepadWheel.help:format(sign("PAD2"), sign("PADFORWARD")))
    for face = 1, 2 do
        local shown = face == Wheel.face and "neutral" or "inactive"
        frame.dots[face]:SetAtlas("gamepad-radialgamemenu-cursorbg-" .. shown)
        frame.shoulders[face]:SetAtlas(named[face])
    end
    for index, segment in ipairs(frame.segments) do
        local entry = Wheel.faces[Wheel.face][index]
        local group = groups[entry.group]
        segment.label:SetText(group and Shell.caption(group) or L[entry.page])
        Theme.setIcon(segment.icon, group and group.icon or entry.icon, colors.goldTitle)
        Theme.setCountBadge(segment.badge, count(group))
    end
    light()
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
    -- A stick already pushed when the wheel opens chooses nothing until it rests.
    Wheel.face, Wheel.chosen, Wheel.aiming, Wheel.ignored = 1, nil, false, pushed()
    Wheel.heard, Wheel.closed = {}, nil
    draw()
    Wheel.frame:Show()
    sound("OPEN")
    listen("wheel")
end

local function choose(index)
    if index ~= Wheel.chosen then
        Wheel.chosen = index
        light()
        if index then
            sound("HIGHLIGHT")
        end
    end
end

-- The right stick, with the distances of the client's own wheel: past half way
-- it lights a segment, which then stays lit; back near the middle it opens it.
function Wheel.point(x, y)
    local length = math.sqrt(x * x + y * y)
    if length < Wheel.rest then
        Wheel.ignored = false
        if Wheel.aiming then
            Wheel.aiming = false
            Wheel.enter("stick")
        end
    elseif length > Wheel.push and not Wheel.ignored then
        Wheel.aiming = true
        choose(Wheel.segment(x, y))
    end
end

--- Opens the lit page, or Panoramica when none is.
function Wheel.enter(by)
    local ui, entry = Wheel.ui, Wheel.chosen and Wheel.faces[Wheel.face][Wheel.chosen]
    Wheel.release(by)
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
    strip.key = Theme.text(strip, "panel", colors.goldTitle)
    strip.key:SetPoint("RIGHT", -16, 0)
    strip:Hide()
    return strip
end

--- Gives the joystick to the window, opened again where it was.
function Wheel.take(by)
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
    Wheel.release(by)
    Wheel.strip = Wheel.strip or buildStrip()
    Wheel.strip.key:SetText("")
    Wheel.strip.help:SetText(
        L.gamepadWheel.page:format(
            sign("PAD2"),
            sign("PADLSHOULDER"),
            sign("PADRSHOULDER"),
            sign("PADFORWARD"),
            sign("PADBACK")
        )
    )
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
        for name, arrow in pairs(cross) do
            if Wheel.held[name] then
                x, y = x + arrow[1], y + arrow[2]
            end
        end
        if x ~= 0 or y ~= 0 then
            choose(Wheel.segment(x, y))
        end
    elseif button == "PAD1" then
        Wheel.enter(button)
    elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        -- The same place stays lit: the stick may still point to it.
        Wheel.face = 3 - Wheel.face
        draw()
        sound("TAB_OVER")
    elseif button == "PADRSTICK" then
        -- Changed their mind: nothing opens when the stick comes back.
        Wheel.aiming, Wheel.ignored = false, pushed()
        choose(nil)
    elseif button == "PAD2" and Wheel.back then
        Wheel.take(button)
    elseif button == "PAD2" or button == "PADBACK" then
        Wheel.release(button)
    elseif button == "PADFORWARD" then
        -- On to the game, which opens its own wheel; with LT it is the key that
        -- opened ours, and would open it again.
        Wheel.release(button)
        return native("IsKeyDown", "PADLTRIGGER") == true
    end
    return true
end

local function pressPage(button)
    Wheel.strip.key:SetText(
        L.gamepadWheel.pressed:format(cross[button] and L.gamepadWheel.cross or sign(button))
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
    -- The clicks of the sticks stay with the game (run, ping), but for the
    -- right one on the wheel, which takes the choice back as on the client's.
    local click = button == "PADLSTICK" or button == "PADRSTICK" and Wheel.mode ~= "wheel"
    if not Wheel.mode or click or fighting() or addon.releaseBlocked then
        return false
    end
    Wheel.held[button] = true
    return (Wheel.mode == "wheel" and pressWheel or pressPage)(button)
end

-- The trial -------------------------------------------------------------------

--- What its row in Opzioni says.
function Wheel.about()
    local words = L.gamepadWheel
    if not Wheel.active then
        return words.hint
    end
    local held = sign("PADLTRIGGER")
    return Wheel.complete and words.ready:format(held, sign("PADFORWARD"), held, sign("PADBACK"))
        or words.sticks:format(held)
end

--- What the wheel heard the last time it was open and what closed it, a line of
--- the report in Diagnostica.
function Wheel.trace()
    if not Wheel.heard then
        return "WHEEL-01 | not_opened"
    end
    local sticks = {}
    for name, told in pairs(Wheel.heard) do
        sticks[#sticks + 1] = ("%s last=%.2f far=%.2f count=%d"):format(name, told.last, told.far, told.count)
    end
    table.sort(sticks)
    return ("WHEEL-01 | pad=%s closed_by=%s | %s"):format(
        device().labelStyle or "unknown",
        Wheel.closed or "still_open",
        sticks[1] and table.concat(sticks, ", ") or "no_stick"
    )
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
