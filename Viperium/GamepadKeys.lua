local _, addon = ...
-- The joystick in use and the pictures of its buttons, which the client ships
-- for each kind (Blizzard_SharedXML, InputIconTexture.lua).
local Keys = { strength = 0.5, length = 0.25 }
addon.GamepadKeys = Keys

-- By the name the client gives to the letters on the buttons: its own folder of
-- pictures, then what each button is called in it.
local sets = {
    Letters = {
        "gamepad-xbox1-",
        PAD1 = "buttona",
        PAD2 = "buttonb",
        PAD3 = "buttonx",
        PAD4 = "buttony",
        PADLSHOULDER = "trigger-lb",
        PADRSHOULDER = "trigger-rb",
        PADLTRIGGER = "trigger-lt",
        PADRTRIGGER = "trigger-rt",
        PADFORWARD = "menu",
        PADBACK = "view",
        SIDES = "dpadleftright",
        CROSS = "dpadall",
        RIGHT = "stick-r",
    },
    Shapes = {
        "gamepad-ps-",
        PAD1 = "buttoncrox",
        PAD2 = "buttoncircle",
        PAD3 = "buttonsquare",
        PAD4 = "buttontriangle",
        PADLSHOULDER = "triggerl1",
        PADRSHOULDER = "triggerr1",
        PADLTRIGGER = "triggerl2",
        PADRTRIGGER = "triggerr2",
        PADFORWARD = "menu",
        PADBACK = "touchpad",
        SIDES = "dpadleftright",
        CROSS = "dpadall",
        RIGHT = "stickr",
    },
    Reverse = {
        "gamepad-switch-128x-",
        PAD1 = "face-b",
        PAD2 = "face-a",
        PAD3 = "face-y",
        PAD4 = "face-x",
        PADLSHOULDER = "shoulder-l",
        PADRSHOULDER = "shoulder-r",
        PADLTRIGGER = "zl",
        PADRTRIGGER = "zr",
        PADFORWARD = "plus",
        PADBACK = "minus",
        SIDES = "dpad-leftright",
        CROSS = "dpad-all",
        RIGHT = "stick-r",
    },
}

--- The state of the joystick in use, its sticks and the name of its letters,
--- and the functions of the client that read it.
function Keys.device(platform)
    local pads = platform.api.C_GamePad
    if type(pads) ~= "table" then
        return {}
    end
    local id = platform:read(pads.GetActiveDeviceID)
    return platform:read(pads.GetDeviceMappedState, id) or {}, pads
end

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

--- A button inside a sentence, as the client writes it: with its picture on the
--- joystick in use.
function Keys.text(platform, button)
    local text = platform:read(platform.api.GetBindingText, button, true)
    return type(text) == "string" and text ~= "" and text ~= button and text or names[button] or button
end

--- The picture of a button, as an atlas of the client.
function Keys.atlas(platform, button)
    local set = sets[Keys.device(platform).labelStyle] or sets.Letters
    return set[1] .. set[button] .. "-normal"
end

--- A short shake for what runs out, as the loot of a raid: the joystick is felt
--- also by who looks elsewhere. Off in Opzioni of the notices.
function Keys.shake(core)
    local pads = core.platform.api.C_GamePad
    local stored = core.settings and addon.Notifications.preferences(core.settings)
    if not addon.GameWindows.gamepad(core.platform) or stored and stored.vibration == false or not pads then
        return false
    end
    core.platform:read(pads.SetVibration, "Low", Keys.strength)
    C_Timer.After(Keys.length, function()
        core.platform:read(pads.StopVibration)
    end)
    return true
end
