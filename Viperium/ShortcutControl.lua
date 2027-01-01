local _, addon = ...
-- The key that opens the window, chosen in Opzioni: "Assegna", a key, and it is
-- saved with the other keys of the game. Esc, a second click, the combat and the
-- page closing all give up.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Control = {}
Control.__index = Control
addon.ShortcutControl = Control

local action = "VIPERIUM_TOGGLE"
-- Alone these are not a key yet.
local modifiers = {
    LSHIFT = true,
    RSHIFT = true,
    LCTRL = true,
    RCTRL = true,
    LALT = true,
    RALT = true,
    LMETA = true,
    RMETA = true,
    UNKNOWN = true,
}

local function native(name, ...)
    local run = _G[name]
    if type(run) == "function" then
        return run(...)
    end
end

-- A key as the client writes it on its own page.
local function written(key)
    return native("GetBindingText", key, "KEY_") or key
end

-- What a key does today, as the client names it on its own page.
local function purpose(binding)
    local name = _G["BINDING_NAME_" .. binding]
    return type(name) == "string" and name or native("GetBindingName", binding) or binding
end

-- The key with the modifiers held, in the order the client wants them.
local function chord(key)
    local held = ""
    for _, modifier in ipairs({ "ALT", "CTRL", "SHIFT" }) do
        local name = modifier == "CTRL" and "IsControlKeyDown"
            or modifier == "ALT" and "IsAltKeyDown"
            or "IsShiftKeyDown"
        held = held .. (native(name) and modifier .. "-" or "")
    end
    return held .. key
end

--- `page` is what the question about a taken key covers.
function Control.new(core, parent, page)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(320, 30)
    local self = setmetatable({ core = core, frame = frame, page = page }, Control)
    self.button = Theme.actionButton(frame, "secondary", L.optionsShortcutSet, 100, function()
        if self.listening then
            self:stop()
        else
            self:listen()
        end
    end, 30)
    self.button:SetPoint("RIGHT")
    self.label = Theme.text(frame, "body", colors.goldTitle)
    self.label:SetPoint("RIGHT", self.button, "LEFT", -12, 0)
    self.label:SetJustifyH("RIGHT")
    self.label:SetWordWrap(false)
    -- It hears the keys only while it is shown.
    local keys = CreateFrame("Frame", nil, frame)
    keys:Hide()
    keys:EnableKeyboard(false)
    keys:SetScript("OnKeyDown", function(_, key)
        self:press(key)
    end)
    keys:SetScript("OnEvent", function()
        self:stop(L.optionsShortcutCombat)
    end)
    frame:SetScript("OnHide", function()
        self:stop()
    end)
    self.keys = keys
    return self
end

function Control:fighting()
    local platform = self.core.platform
    return platform:read(platform.api.InCombatLockdown) ~= false
end

function Control:listen()
    if self:fighting() then
        self:stop(L.optionsShortcutCombat)
        return
    end
    self.listening, self.message = true, nil
    self.keys:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.keys:Show()
    self.keys:EnableKeyboard(true)
    self:refresh()
end

--- Hears no more keys; `message` says why, until the next try.
function Control:stop(message)
    if self.listening then
        self.listening = false
        self.keys:UnregisterEvent("PLAYER_REGEN_DISABLED")
        self.keys:EnableKeyboard(false)
        self.keys:Hide()
    end
    self.message = message
    self:refresh()
end

function Control:press(key)
    if not self.listening or modifiers[key] then
        return
    end
    if key == "ESCAPE" then
        self:stop()
        return
    end
    key = chord(key)
    self:stop()
    local taken = native("GetBindingAction", key)
    if taken == action then
        return
    elseif taken and taken ~= "" then
        self.question = self.question or addon.PageParts.confirm(self.page)
        self.question:ask({
            title = L.optionsShortcutTaken:format(written(key)),
            text = L.optionsShortcutAsk:format(addon.Widgets.display(purpose(taken))),
            actions = {
                {
                    L.optionsShortcutUse,
                    "primary",
                    function()
                        self:assign(key)
                    end,
                },
            },
        })
    else
        self:assign(key)
    end
end

--- Gives the key to the window in place of the one it had.
function Control:assign(key)
    if self:fighting() then
        self:stop(L.optionsShortcutCombat)
        return
    end
    local before = { native("GetBindingKey", action) }
    if not native("SetBinding", key, action) then
        self:stop(L.optionsShortcutRefused)
        return
    end
    for _, old in ipairs(before) do
        if old ~= key then
            native("SetBinding", old)
        end
    end
    native("SaveBindings", native("GetCurrentBindingSet"))
    self:stop()
end

function Control:refresh()
    local key = native("GetBindingKey", action)
    key = type(key) == "string" and written(key) or nil
    local text = self.listening and L.optionsShortcutPress or self.message or key or L.optionsShortcutNone
    Theme.setText(self.label, text)
    self.label:SetTextColor(
        unpack((self.listening or key and not self.message) and colors.goldTitle or colors.muted)
    )
    Theme.setText(self.button, self.listening and L.optionsShortcutStop or L.optionsShortcutSet)
end
