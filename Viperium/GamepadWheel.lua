local _, addon = ...
local L, Theme, Shell = addon.L, addon.Theme, addon.Shell
local Keys, Page = addon.GamepadKeys, addon.GamepadPage
local Boards = addon.GamepadBoards
local colors = Theme.colors

-- Viperium for who plays with the joystick alone: a wheel of its pages in place
-- of the side menu, and the one frame that hears the buttons. Inside a page
-- they go to GamepadPage.lua. It works while the client shows its gamepad
-- interface, unless the player turns it off in Opzioni.
--
-- One frame hears the buttons while the wheel is open or a page has the
-- joystick; while the game has it another only waits for the two keys and keeps
-- nothing else. The client's own navigation is never touched
-- (docs/ADDON-RULES.md).
local Wheel =
    { hold = 1, beat = 0.5, push = 0.5, rest = 0.2, ours = {}, watched = setmetatable({}, { __mode = "k" }) }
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

-- The two things that bring Viperium while playing, each with two keys together: the
-- one held, the one pressed then, and the binding for who plays without the gamepad
-- interface. The player may choose others in Opzioni (`Wheel.choose`).
local keys = {
    wheel = { "PADLTRIGGER", "PADFORWARD", "VIPERIUM_WHEEL" },
    take = { "PADLTRIGGER", "PADBACK", "VIPERIUM_TAKE" },
}
-- What can be chosen: with a trigger held the game gives nothing to do to these
-- buttons, while the cross and the letters are its action bars.
local held, pressed = { "PADLTRIGGER", "PADRTRIGGER" }, { "PADFORWARD", "PADBACK", "PADLSTICK", "PADRSTICK" }
local cross = { PADDUP = { 0, 1 }, PADDRIGHT = { 1, 0 }, PADDDOWN = { 0, -1 }, PADDLEFT = { -1, 0 } }

local function native(name, ...)
    local run = Wheel.ui.core.platform.api[name]
    if type(run) == "function" then
        return Wheel.ui.core.platform:read(run, ...)
    end
end

local function sign(button)
    return Keys.text(Wheel.ui.core.platform, button)
end

local function fighting(ui)
    local platform = (ui or Wheel.ui).core.platform
    return platform:read(platform.api.InCombatLockdown) ~= false
end

-- The sounds of the client's own wheel.
local function sound(name)
    local kit = Wheel.ui.core.platform.api.SOUNDKIT
    local id = type(kit) == "table" and kit["GAMEPAD_RADIAL_MENU_" .. name]
    if type(id) == "number" and addon.Sounds.heard(Wheel.ui.core, "wheel") then
        native("PlaySound", id)
    end
end

local function stored(name)
    local settings = Wheel.ui and Wheel.ui.core.settings
    local own = type(settings) == "table" and settings.joystickKeys
    local value = type(own) == "table" and own[name]
    for _, first in ipairs(held) do
        for _, second in ipairs(pressed) do
            if value == first .. "+" .. second then
                return first, second, value
            end
        end
    end
end

--- The two keys of "wheel" or "take": the one held and the one pressed.
function Wheel.chord(name)
    local first, second = stored(name)
    if first then
        return first, second
    end
    first, second = keys[name][1], keys[name][2]
    -- Where Share opens the wheel, its own keys may have been chosen for the window.
    if name == "wheel" then
        local other, button = stored("take")
        if other == first and button == second then
            return keys.take[1], keys.take[2]
        end
    end
    return first, second
end

-- Whether a trigger is down, LT unless it is named, as a key or as the modifier it
-- makes.
local function holding(key)
    key = key or "PADLTRIGGER"
    if not Wheel.ui then
        return false
    elseif native("IsKeyDown", key) == true then
        return true
    end
    local made = Wheel.made and Wheel.made[key]
    return made and native("Is" .. made .. "KeyDown") == true or false
end

-- How far a stick is pushed now, the right one unless it is named.
local function pushed(name)
    local state, pads = Keys.device(Wheel.ui.core.platform)
    for index, stick in ipairs(type(state.sticks) == "table" and state.sticks or {}) do
        if Wheel.ui.core.platform:read(pads.StickIndexToConfigName, index - 1) == (name or "Camera") then
            return math.sqrt(stick.x * stick.x + stick.y * stick.y)
        end
    end
    return 0
end

-- Which of the two was asked for by this button, with what is held now.
local function asked(button)
    for name in pairs(keys) do
        local first, second = Wheel.chord(name)
        if button == second and holding(first) then
            return name
        end
    end
end

-- The client makes Shift, Ctrl or Alt of a held trigger, so LT with a button is
-- a key of its own. Which of the three is a setting of the client.
local function trigger(key)
    local cvars = Wheel.ui.core.platform.api.C_CVar
    local read = type(cvars) == "table" and cvars.GetCVar
    for _, modifier in ipairs({ "Shift", "Ctrl", "Alt" }) do
        if Wheel.ui.core.platform:read(read, "GamePadEmulate" .. modifier) == key then
            return modifier:upper() .. "-", modifier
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

-- Finds which of the two keys are free. In the gamepad interface LT is a key as
-- the others and Menu always arrives alone, also while the setting of the client
-- still says that LT makes Shift (GamePadEmulateShift): the owner's joystick,
-- 2027-01-01. So the press is heard by a frame (buildGate). Outside of it the
-- chord is a key of its own, which may do something already and is then left
-- alone; else ours are laid over the keys of the player, which stay as they are:
-- the client never saves these. Returns whether both are free.
local function assign()
    local both = true
    Wheel.made, Wheel.free = {}, {}
    for _, key in ipairs(held) do
        Wheel.made[key] = select(2, trigger(key))
    end
    Wheel.owner = Wheel.owner or CreateFrame("Frame", nil, UIParent)
    native("ClearOverrideBindings", Wheel.owner)
    for name, key in pairs(keys) do
        local first, second = Wheel.chord(name)
        local before = trigger(first)
        local chord = before and before .. second
        if chord and purpose(chord) == "" then
            native("SetOverrideBinding", Wheel.owner, true, chord, key[3])
        end
        Wheel.free[name] = not chord or purpose(chord) == key[3]
        both = both and Wheel.free[name]
    end
    Wheel.joystick, Wheel.chosenKeys = Keys.style(Wheel.ui.core.platform), Wheel.written()
    Wheel.single = Keys.share(Wheel.ui.core.platform) and not stored("wheel") and purpose("PADSOCIAL") == ""
    return both
end

--- The choice of the player in one text, to see that it changed.
function Wheel.written()
    return (select(3, stored("wheel")) or "") .. "/" .. (select(3, stored("take")) or "")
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
    -- Of who was listening: the button may have been the one that turns all of
    -- this off in Opzioni.
    if not fighting(frame.ui) then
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

-- Nobody walks behind a window that covers the game: the left stick moves the
-- choice as the cross does. One already pushed when the window opened stays with
-- the game until it rests, or the character would never hear that it was let go.
-- The client tells it under two names and each rests for itself: "Movement" has
-- the dead zone taken off, "Left" has not. Returns whether the stick is ours.
local function steer(stick, x, y)
    if Wheel.walking[stick] then
        local far = math.sqrt(x * x + y * y)
        if far == 0 or stick == "Left" and far < Wheel.rest then
            Wheel.walking[stick] = nil
        end
        return false
    elseif stick == "Movement" and Wheel.mode == "page" then
        Page.lean(x, y)
    end
    return true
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
        button = button:match("PAD%w+$") or button
        -- Share is read by its state (readShare).
        local kept = button ~= "PADSOCIAL" and Wheel.press(Keys.plain(frame.ui.core.platform, button))
        Wheel.ours[button] = kept or nil
        return answer(frame, kept)
    end)
    ear:SetScript("OnGamePadButtonUp", function(frame, button)
        button = button:match("PAD%w+$") or button
        Wheel.held[button] = nil
        if Wheel.mode == "page" then
            Page.release(button)
        end
        -- One that the game saw go down, as a run held since before, must come
        -- up for it too.
        local kept = Wheel.ours[button]
        Wheel.ours[button] = nil
        return answer(frame, kept)
    end)
    ear:SetScript("OnGamePadStick", function(frame, stick, x, y)
        -- The client tells each move several times: of the stick as it is, of
        -- "Camera", which has the dead zone taken off, and of others that stay
        -- at rest. Two of them together look like a stick pushed and let go, so
        -- only the one that the client's own wheel reads counts. On a page it
        -- scrolls.
        if Wheel.mode == "wheel" then
            note(stick, x, y)
        end
        if Wheel.walking and (stick == "Movement" or stick == "Left") then
            return answer(frame, steer(stick, x, y))
        end
        local ours = Wheel.mode ~= nil and stick == "Camera"
        if ours and Wheel.mode == "wheel" then
            Wheel.point(x, y)
        elseif ours then
            Page.stick(y)
        end
        return answer(frame, ours)
    end)
    ear:SetScript("OnUpdate", function(_, elapsed)
        if Wheel.mode == "page" then
            Page.tick(elapsed)
        end
    end)
    ear:SetScript("OnEvent", function()
        Wheel.release("combat")
        -- In the middle of the screen, where in a fight the joystick cannot
        -- reach them: LT and View bring them back afterwards.
        for _, window in ipairs(Theme.windows) do
            window:Hide()
        end
        if Wheel.ui and Wheel.ui:onScreen() then
            Wheel.ui.frame:Hide()
        end
    end)
    return ear
end

-- While the game has the joystick, and only while the trigger of one of the two is
-- held: every press goes on to the game, but for those two. Blizzard's own frames
-- let a press go on by returning true (FlyoutRadial.lua); the switch says the same.
local function buildGate()
    local gate = CreateFrame("Frame", nil, UIParent)
    gate:SetFrameStrata("TOOLTIP")
    gate:SetSize(1, 1)
    gate:SetPoint("TOPLEFT")
    gate:Hide()
    gate:EnableGamePadButton(true)
    gate:RegisterEvent("PLAYER_REGEN_DISABLED")
    gate:SetScript("OnEvent", function()
        gate:Hide()
    end)
    gate:SetScript("OnGamePadButtonDown", function(frame, button)
        if Wheel.mode or not Wheel.active or fighting() then
            return true
        end
        local heard = button:match("PAD%w+$") or button
        local name = asked(Keys.plain(Wheel.ui.core.platform, heard))
        local ours = name ~= nil and Wheel.free[name] == true
        if name then
            Wheel.pressed = heard .. (Wheel.chord(name) == "PADLTRIGGER" and "+lt" or "+rt")
        end
        if ours and name == "wheel" then
            Wheel.open()
        elseif ours then
            Wheel.answer()
        end
        -- Last: what opens hides this frame, and the press is still on its way.
        frame:SetPropagateKeyboardInput(not ours)
        return not ours
    end)
    return gate
end

-- Share of a PlayStation joystick opens the wheel and closes it, with LT it goes
-- to the window. Its state is only read, here and nowhere else, so nothing is
-- taken from the game: heard by a frame as well, the press that opens the wheel
-- would also close it if the client tells of it after its state.
local function readShare()
    local down = native("IsKeyDown", "PADSOCIAL") == true
    local new = down and not Wheel.share
    Wheel.share = down
    if not (new and Wheel.single) then
        return
    end
    Wheel.pressed = "PADSOCIAL"
    local name = holding() and "take" or "wheel"
    local button = keys[name][2]
    if Wheel.mode then
        Wheel.press(button, name)
    elseif button == "PADFORWARD" then
        Wheel.open()
    else
        Wheel.answer()
    end
end

--- Each frame, while the joystick is served: the keys that bring Viperium.
function Wheel.watch()
    if not Wheel.active then
        return
    end
    if not fighting() then
        readShare()
    end
    local wait = not Wheel.mode
        and not fighting()
        and (holding((Wheel.chord("wheel"))) or holding((Wheel.chord("take"))))
    if wait then
        Wheel.gate = Wheel.gate or buildGate()
        if not Wheel.gate:IsShown() then
            Wheel.gate:SetPropagateKeyboardInput(true)
            Wheel.gate:Show()
        end
    elseif Wheel.gate then
        Wheel.gate:Hide()
    end
end

local function listen(mode)
    Wheel.mode, Wheel.held, Wheel.ours = mode, {}, {}
    -- What the client refuses from here on is written with this beside it.
    addon.GameWindows.did(Wheel.ui.core.platform, "wheel")
    Wheel.ear = Wheel.ear or buildEar()
    Wheel.ear.ui = Wheel.ui
    Wheel.ear:RegisterEvent("PLAYER_REGEN_DISABLED")
    Wheel.ear:Show()
    if Wheel.gate then
        Wheel.gate:Hide()
    end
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
    Page.stop()
    if Wheel.ui and Wheel.ui.sample then
        Wheel.ui, Wheel.real = Wheel.real, nil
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

-- Beside the wheel, on the side the client leaves free: what the lit page is and
-- what waits there now, so that none is opened for nothing.
local CARD, LINES = 290, 3

local function buildCard(frame)
    local card = CreateFrame("Frame", nil, frame)
    Theme.raise(card, colors.window)
    card:SetPoint("RIGHT", frame.disc, "LEFT", -6, 0)
    card.title = Theme.text(card, "panel", colors.goldBright)
    card.title:SetPoint("TOPLEFT", 18, -16)
    card.about = Theme.text(card, "meta", colors.secondary)
    card.about:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -6)
    card.about:SetWidth(CARD - 36)
    card.about:SetJustifyH("LEFT")
    card.about:SetWordWrap(true)
    card.lines = {}
    for index = 1, LINES do
        local line = Theme.text(card, "body", colors.mint)
        line:SetPoint("TOPLEFT", index == 1 and card.about or card.lines[index - 1], "BOTTOMLEFT", 0, -10)
        line:SetWidth(CARD - 36)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
        card.lines[index] = line
    end
    return card
end

local function buildWheel()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("FULLSCREEN")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER", 312, 0)
    frame.disc = piece(frame, "gamepad-radial-menu-wheelbg", 540, 541, 0, true)
    frame.disc:SetPoint("CENTER", 0, 10)
    frame.lit = piece(frame, "gamepad-radial-menu-selected", 169, 165, 2, true)
    frame.card = buildCard(frame)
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
    -- The names of both faces, each on the side of its key: with the one in sight
    -- alone nobody knew that there was another.
    local top = piece(frame, "gamepad-radial-menu-toptext", 487, 75, -1, true)
    top:SetPoint("TOP", frame, "TOP", 0, 29)
    frame.names, frame.dots, frame.shoulders = {}, {}, {}
    for face = 1, 2 do
        local side = face == 1 and -1 or 1
        frame.dots[face] = piece(frame, "gamepad-radialgamemenu-cursorbg-inactive", 15, 15, 3)
        frame.dots[face]:SetPoint("TOP", frame, "TOP", 10 * side, 1)
        local name = Theme.text(frame, "bar", colors.text)
        frame.names[face] = name
        frame.shoulders[face] = piece(frame, "gamepad-xbox1-trigger-lb-normal", 26, 26, 3)
        frame.shoulders[face]:SetPoint(
            face == 1 and "RIGHT" or "LEFT",
            name,
            face == 1 and "LEFT" or "RIGHT",
            10 * side,
            0
        )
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

--- What waits on the pages of an entry, a line each. With nothing lit it is
--- Panoramica, which has them all.
function Wheel.news(entry)
    local ui, lines = Wheel.ui, {}
    local core, words, pages = ui.core, L.gamepadWheel.news, {}
    local group = entry and groups[entry.group]
    for _, page in ipairs(group and group.pages or {}) do
        pages[page] = true
    end
    if entry and entry.page == "notifications" then
        local unread = ui:unreadNotices()
        lines[1] = unread > 0 and (unread == 1 and words.unread[1] or words.unread[2]:format(unread)) or nil
        return lines
    end
    for _, row in ipairs(Wheel.waiting or {}) do
        if not entry or pages[row.page] then
            lines[#lines + 1] = row.title
        end
    end
    for _, page in ipairs({ "groups", "crafting", "recruiting" }) do
        local value = pages[page] and core:ready() and (ui.pageCounts or {})[page]
        if type(value) == "number" and value > 0 then
            lines[#lines + 1] = value == 1 and words[page][1] or words[page][2]:format(value)
        end
    end
    return lines
end

local function drawCard()
    local frame = Wheel.frame
    local card, entry = frame.card, Wheel.chosen and Wheel.faces[Wheel.face][Wheel.chosen]
    local group = groups[entry and entry.group or not entry and "home"]
    card.title:SetText(group and Shell.caption(group) or L[entry.page])
    card.about:SetText(group and L.navigationAbout[group.key] or L.gamepadWheel.pages[entry.page] or "")
    local lines = Wheel.news(entry)
    local height = 16 + card.title:GetStringHeight() + 6 + card.about:GetStringHeight()
    for index, line in ipairs(card.lines) do
        line:SetText(lines[index] or "")
        line:SetShown(lines[index] ~= nil)
        height = height + (lines[index] and 10 + line:GetStringHeight() or 0)
    end
    card:SetSize(CARD, math.ceil(height + 18))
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
    drawCard()
end

-- An entry that the character does not have yet keeps its place, dimmed, and says
-- from which level it opens: empty it looked like a fault.
local function missing(index)
    local entry = Wheel.faces[Wheel.face][index]
    return not addon.pageAvailable(entry.page or groups[entry.group].pages[1])
end

local function draw()
    local frame = Wheel.frame
    frame.home:SetText(sign("PAD1") .. " " .. Shell.caption(groups.home))
    local turns = sign(Wheel.face == 1 and "PADRSHOULDER" or "PADLSHOULDER")
    frame.help:SetText(
        L.gamepadWheel.help:format(
            turns,
            L.gamepadWheel.faces[3 - Wheel.face],
            sign("PAD4"),
            sign("PAD2"),
            sign("PADFORWARD")
        )
    )
    for face = 1, 2 do
        local here = face == Wheel.face
        frame.names[face]:SetText(L.gamepadWheel.faces[face])
        frame.names[face]:SetTextColor(unpack(here and colors.goldBright or colors.secondary))
        local shown = here and "neutral" or "inactive"
        frame.dots[face]:SetAtlas("gamepad-radialgamemenu-cursorbg-" .. shown)
        local button = face == 1 and "PADLSHOULDER" or "PADRSHOULDER"
        frame.shoulders[face]:SetAtlas(Keys.atlas(Wheel.ui.core.platform, button))
    end
    -- The two names together stand in the middle, whichever is the longer.
    local aside = (Theme.textWidth(frame.names[1]) - Theme.textWidth(frame.names[2])) / 2
    for face, name in ipairs(frame.names) do
        name:ClearAllPoints()
        name:SetPoint(
            face == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT",
            frame,
            "TOP",
            aside + (face == 1 and -20 or 20),
            25
        )
    end
    for index, segment in ipairs(frame.segments) do
        local entry = Wheel.faces[Wheel.face][index]
        local group = groups[entry.group]
        local open = not missing(index)
        local name = group and Shell.caption(group) or L[entry.page]
        segment.label:SetText(open and name or L.gamepadWheel.later:format(name, addon.BisRoad.level))
        Theme.setIcon(segment.icon, group and group.icon or entry.icon, colors.goldTitle)
        Theme.setCountBadge(segment.badge, count(group))
        segment.label:SetAlpha(open and 1 or 0.6)
        segment.icon:SetAlpha(open and 1 or 0.3)
    end
    light()
end

--- Opens the wheel, always on the first face. In combat it only says why not.
--- `sample` is what a rehearsal shows in place of the guild, until it closes: it
--- opens no page.
function Wheel.open(sample)
    local ui = sample or Wheel.ui
    if not ui or addon.releaseBlocked then
        return
    elseif fighting(ui) then
        addon.Widgets.printLine(L.gamepadWheel.combat)
        return
    end
    -- Opened over a board, B goes back to it. The window closes instead (owner): it is
    -- kept as it was for who takes it again.
    local back = not sample and Wheel.mode == "page" and Page.ui or nil
    Wheel.release()
    if back and not back.board then
        back.frame:Hide()
        back = nil
    end
    if sample then
        Wheel.real, Wheel.ui = Wheel.ui, sample
    end
    Wheel.back = back
    Wheel.frame = Wheel.frame or buildWheel()
    -- A stick already pushed when the wheel opens chooses nothing until it rests.
    Wheel.face, Wheel.chosen, Wheel.aiming = 1, nil, false
    Wheel.ignored = pushed() >= Wheel.rest
    Wheel.heard, Wheel.closed = {}, nil
    local core, at = Wheel.ui.core, Wheel.ui.core.platform:serverTime()
    Wheel.waiting = at and core:ready() and core.settings and addon.HomeWaiting.list(core, at) or {}
    Wheel.style = Keys.device(Wheel.ui.core.platform).labelStyle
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
        local index = Wheel.segment(x, y)
        -- Towards an empty place nothing is lit, so letting go opens nothing.
        Wheel.aiming = not missing(index)
        choose(Wheel.aiming and index or nil)
    end
end

-- Opens the window on the whole screen at once, so that no page is drawn twice.
local function show(ui)
    if not ui.core.release.blocked and not ui.frame then
        ui:build()
        ui.frame:Hide()
    end
    if ui.frame then
        Page.grow(ui)
    end
    ui:show()
end

--- Opens the lit page, or Panoramica when none is.
function Wheel.enter(by)
    local ui, entry = Wheel.ui, Wheel.chosen and Wheel.faces[Wheel.face][Wheel.chosen]
    Wheel.release(by)
    -- The rehearsal has no window to open.
    if ui.sample then
        return
    elseif not ui:onScreen() then
        show(ui)
    end
    if not ui:onScreen() then
        return
    elseif entry and entry.page then
        ui:navigate(entry.page)
    else
        ui:openGroup(groups[entry and entry.group or "home"])
    end
    addon.GamepadTrail.clear()
    Wheel.take()
end

-- A page with the joystick ----------------------------------------------------

--- Leaves what stands over the game: back to the window when it is open, else
--- to the game.
function Wheel.leave()
    Wheel.release()
    if Wheel.ui and Wheel.ui:onScreen() then
        Wheel.take()
    end
end

-- The window has closed, or has its own size again: the left stick moves the
-- character.
local function uncovered()
    Page.restore()
    Wheel.walking = nil
end

--- Gives the joystick to the window, opened again where it was.
function Wheel.take(by, board)
    local ui = board or Wheel.ui
    if not ui or addon.releaseBlocked then
        return
    elseif fighting() then
        if ui:onScreen() then
            -- Left open before the fight, now in the way.
            ui.frame:Hide()
        else
            addon.Widgets.printLine(L.gamepadWheel.combat)
        end
        return
    end
    if not board and not ui:onScreen() then
        show(ui)
    end
    if not ui:onScreen() then
        return
    end
    Wheel.release(by)
    if not Wheel.watched[ui.frame] then
        Wheel.watched[ui.frame] = true
        -- Closed with the mouse or with Esc, or a board that did its part:
        -- nothing of ours hears any more.
        ui.frame:HookScript("OnHide", function(frame)
            if Wheel.mode == "page" and Page.ui and Page.ui.frame == frame then
                Wheel.leave()
            end
            if Page.grown and Page.grown.frame == frame then
                uncovered()
            end
        end)
    end
    local settings = not board and Wheel.active and ui.core.settings
    if settings and not settings.joystickTaught then
        settings.joystickTaught = true
        addon.GamepadLesson.open(ui.core.platform, ui.frame)
    end
    if not board and not Wheel.walking then
        local walks = pushed("Movement") > 0 or nil
        Wheel.walking = { Movement = walks, Left = walks }
    end
    listen("page")
    Page.start(ui)
end

--- The window was opened with the button of the minimap: with the gamepad
--- interface it has the joystick at once, whatever the keys do.
function Wheel.clicked(ui)
    if Wheel.active and ui:onScreen() and not fighting() then
        Wheel.take()
    end
end

--- The key that gives the joystick to Viperium: to what waits for an answer,
--- else to the window where it was.
function Wheel.answer()
    local board = Wheel.ui and not fighting() and not addon.releaseBlocked and Boards.first(Wheel.ui)
    if not (board and Boards.take(Wheel.ui, board)) then
        Wheel.take()
    end
end

-- The joystick goes back to the game: a page left on the whole screen would
-- hide what it moves.
local function uncover()
    if Page.grown and Page.grown:onScreen() then
        Page.grown.frame:Hide()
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
            local index = Wheel.segment(x, y)
            choose(not missing(index) and index or nil)
        end
    elseif button == "PAD1" then
        Wheel.enter(button)
    elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        -- The same place stays lit: the stick may still point to it.
        Wheel.face = 3 - Wheel.face
        if Wheel.chosen and missing(Wheel.chosen) then
            Wheel.chosen, Wheel.aiming = nil, false
        end
        draw()
        sound("TAB_OVER")
    elseif button == "PADRSTICK" then
        -- Changed their mind: nothing opens when the stick comes back.
        Wheel.aiming, Wheel.ignored = false, pushed() >= Wheel.rest
        choose(nil)
    elseif button == "PAD2" and Wheel.back then
        -- What it was opened over may have gone meanwhile.
        local board = Wheel.back.board
        Wheel.release(button)
        if not (board and board.frame:IsVisible() and Boards.take(Wheel.ui, board)) then
            Wheel.leave()
        end
    elseif button == "PAD2" or button == "PADBACK" then
        Wheel.release(button)
        uncover()
    elseif button == "PAD4" then
        -- The quick panel of the group search, over the game.
        Wheel.release(button)
        uncover()
        Boards.search(Wheel.ui)
    elseif button == "PADFORWARD" then
        -- On to the game, which opens its own wheel; the keys that opened ours
        -- would open it again.
        Wheel.release(button)
        uncover()
        return Wheel.asked == "wheel"
    end
    return true
end

local function pressPage(button)
    if button == "PADFORWARD" then
        Wheel.open()
    elseif button == "PADBACK" and Wheel.asked == "take" and not Page.ui.board and Boards.first(Wheel.ui) then
        -- The same keys as from the game: something arrived meanwhile.
        Wheel.answer()
    elseif button == "PADBACK" and not Page.ui.board then
        -- The page is over the whole game: back to it means closing the page,
        -- which the keys of the window open again where it was.
        Wheel.ui.frame:Hide()
    elseif button == "PADBACK" then
        Wheel.release()
        uncover()
    else
        Page.press(button)
    end
    return true
end

--- A button of the joystick; returns whether the game must not have it. `name` is
--- the one of the two it stands for, when it is not seen from what is held.
function Wheel.press(button, name)
    if not Wheel.mode or fighting() or addon.releaseBlocked then
        return false
    end
    -- The two keys chosen by the player do what LT with Menu and with View do.
    Wheel.asked = name or asked(button)
    if Wheel.asked then
        -- The trigger is not let go alone any more: the page does not turn.
        Wheel.held[button], Page.alone = true, button
        button = keys[Wheel.asked][2]
        local kept = (Wheel.mode == "wheel" and pressWheel or pressPage)(button)
        Wheel.asked = nil
        return kept
    end
    -- The clicks of the sticks stay with the game (run, ping), but for the
    -- right one on the wheel, which takes the choice back as on the client's.
    local click = button == "PADLSTICK" or button == "PADRSTICK" and Wheel.mode ~= "wheel"
    if click then
        return false
    end
    Wheel.held[button] = true
    return (Wheel.mode == "wheel" and pressWheel or pressPage)(button)
end

-- Listening -------------------------------------------------------------------

--- What its row in Opzioni says: how it opens, with the keys there are.
function Wheel.about()
    local words = L.gamepadWheel
    if not Wheel.active then
        return words.hint
    end
    return Wheel.complete and words.ready:format(Wheel.caption("wheel"), Wheel.caption("take"))
        or words.sticks
end

local function caption(first, second)
    return sign(first) .. " + " .. sign(second)
end

--- The keys of one of the two in a sentence, and the value that stands for them in
--- the list of `Wheel.offers`.
function Wheel.caption(name)
    return name == "wheel" and Wheel.single and sign("PADSOCIAL") or caption(Wheel.chord(name))
end

function Wheel.choice(name)
    return select(3, stored(name)) or "default"
end

-- As it is without a choice, whatever is chosen now.
local function usual(name)
    local share = name == "wheel" and Keys.share(Wheel.ui.core.platform) and purpose("PADSOCIAL") == ""
    return share and sign("PADSOCIAL") or caption(keys[name][1], keys[name][2]), not share
end

--- What can be chosen for one of the two, { value, caption }: first as it is from
--- the start, then the keys that nothing else uses.
function Wheel.offers(name)
    local first, same = usual(name)
    local list = { { "default", first } }
    for _, key in ipairs(held) do
        local before = trigger(key)
        for _, button in ipairs(pressed) do
            local does = before and purpose(before .. button) or ""
            local own = does == "" or does == keys.wheel[3] or does == keys.take[3]
            if own and not (same and key == keys[name][1] and button == keys[name][2]) then
                list[#list + 1] = { key .. "+" .. button, caption(key, button) }
            end
        end
    end
    return list
end

--- Another choice for one of the two. The keys of the other one change places with
--- these, so that none is left without.
function Wheel.choose(name, value)
    local settings = Wheel.ui.core.settings
    local other = name == "wheel" and "take" or "wheel"
    local was, before = table.concat({ Wheel.chord(name) }, "+"), table.concat({ Wheel.chord(other) }, "+")
    local own = type(settings.joystickKeys) == "table" and settings.joystickKeys or {}
    local _, same = usual(name)
    local now = value ~= "default" and value or same and keys[name][1] .. "+" .. keys[name][2] or nil
    own[name] = value ~= "default" and value or nil
    -- Share needs no place of its own.
    if now == before and not (other == "wheel" and Wheel.single) then
        own[other] = was ~= keys[other][1] .. "+" .. keys[other][2] and was or nil
    end
    settings.joystickKeys = next(own) and own or nil
    Wheel.tick(Wheel.ui)
end

--- What the wheel heard the last time it was open and what closed it, a line of
--- the report in Diagnostica.
function Wheel.trace()
    local free, written = Wheel.free or {}, Wheel.written()
    local waits = ("lt=%s menu=%s view=%s share=%s pressed=%s keys=%s"):format(
        Wheel.active and (Wheel.made and Wheel.made.PADLTRIGGER or "plain") or "off",
        free.wheel and "free" or "taken",
        free.take and "free" or "taken",
        Wheel.single and "free" or "no",
        Wheel.pressed or "none",
        written ~= "/" and written or "default"
    )
    if not Wheel.heard then
        return "WHEEL-01 | " .. waits .. " | not_opened"
    end
    local sticks = {}
    for name, told in pairs(Wheel.heard) do
        sticks[#sticks + 1] = ("%s last=%.2f far=%.2f count=%d"):format(name, told.last, told.far, told.count)
    end
    table.sort(sticks)
    return ("WHEEL-01 | %s | pad=%s closed_by=%s | %s"):format(
        waits,
        Wheel.style or "unknown",
        Wheel.closed or "still_open",
        sticks[1] and table.concat(sticks, ", ") or "no_stick"
    )
end

local function start(ui)
    Wheel.ui, Wheel.held = ui, {}
    Wheel.active, Wheel.complete, Wheel.since = true, assign(), 0
    if not Wheel.clock then
        Wheel.clock = CreateFrame("Frame", nil, UIParent)
        Wheel.clock:SetScript("OnUpdate", Wheel.watch)
    end
    Wheel.clock:Show()
    local settings = ui.core.settings
    if not settings.joystickGreeted then
        settings.joystickGreeted = true
        addon.Widgets.printLine(Wheel.about())
    end
end

--- Ends it: the two keys do what they did before.
function Wheel.stop()
    if not Wheel.active or fighting() then
        return
    end
    Wheel.release()
    uncovered()
    native("ClearOverrideBindings", Wheel.owner)
    Boards.tick(Wheel.ui, false)
    Wheel.active, Wheel.complete, Wheel.ui = nil, nil, nil
    Wheel.clock:Hide()
    if Wheel.gate then
        Wheel.gate:Hide()
    end
end

-- The other way in, whatever the keys do: both sticks held down for a second.
-- Nothing is kept from the game, the state is only read.
local function watchSticks()
    local both = not Wheel.mode and native("IsKeyDown", "PADLSTICK") and native("IsKeyDown", "PADRSTICK")
    Wheel.since = both and Wheel.since + Wheel.beat or 0
    if Wheel.since >= Wheel.hold then
        Wheel.since = 0
        if fighting() then
            -- A window left open before the fight, now in the way.
            if Wheel.ui:onScreen() then
                Wheel.ui.frame:Hide()
            end
            return
        end
        -- One gesture for both: what waits for an answer comes first.
        local board = Boards.first(Wheel.ui)
        if board and board.verb then
            Boards.take(Wheel.ui, board)
        else
            Wheel.open()
        end
    end
end

-- Another joystick was connected while playing, or other keys chosen: its own buttons
-- everywhere.
local function changed(ui)
    Wheel.complete = assign()
    if Wheel.mode == "wheel" then
        draw()
    elseif Wheel.mode == "page" then
        Page.pictures()
    end
    addon.GamepadLesson.pictures(ui.core.platform)
    if ui:onScreen() then
        -- Opzioni writes the keys.
        ui:refresh()
    end
end

--- Each half second (Main.lua): the joystick is served while the client shows
--- its gamepad interface, which the player can change while the game runs, and
--- the switch in Opzioni is on.
function Wheel.tick(ui)
    local settings = ui.core.settings
    local wanted = type(settings) == "table"
        and UIParent
        and settings.joystickOff ~= true
        and not addon.releaseBlocked
        and addon.GameWindows.gamepad(ui.core.platform)
    if wanted and not Wheel.active then
        Wheel.ui = ui
        if not fighting() then
            start(ui)
        end
    elseif Wheel.active and not wanted then
        Wheel.stop()
    elseif Wheel.active then
        local other = Keys.style(ui.core.platform) ~= Wheel.joystick or Wheel.written() ~= Wheel.chosenKeys
        if other and not fighting() then
            changed(ui)
        end
        watchSticks()
    end
    if Wheel.active then
        Boards.tick(ui, not Wheel.mode, Wheel.complete)
    end
end
