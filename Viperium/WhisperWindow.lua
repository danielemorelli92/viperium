local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- The line to write to a player, with the gamepad interface. There an addon
-- that opens the chat of the client leaves its mark on which chat line is
-- active; the client reads it as it gives the chat the focus, and from then on
-- refuses its own actions and blames the addon until a /reload. So the player
-- writes here, and the message leaves without opening the chat
-- (GameWindows.lua, docs/ADDON-RULES.md).
local Window = {}
addon.WhisperWindow = Window

local WIDTH, PAD, HEADER = 460, 16, 34
-- What the client takes in one message.
local LONGEST = 255

local function build()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(WIDTH, HEADER + PAD + 34 + 10 + 32 + PAD)
    frame:SetPoint("CENTER")
    frame:EnableMouse(true)
    Theme.solid(frame)
    Theme.rectangle(frame, colors.window, "BACKGROUND"):SetAllPoints()
    Theme.outline(frame, colors.frame)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Window.close = Theme.iconButton(header, "close", L.guildLinkClose, 22, function()
        frame:Hide()
    end)
    Window.close:SetPoint("RIGHT", -5, 0)
    Window.title = Theme.text(header, "panel", colors.goldTitle)
    Window.title:SetPoint("LEFT", PAD, 0)
    Window.title:SetPoint("RIGHT", Window.close, "LEFT", -8, 0)
    Window.title:SetJustifyH("LEFT")
    Window.title:SetWordWrap(false)
    local field = Theme.textField(frame, WIDTH - 2 * PAD, L.whisperHint, LONGEST)
    field:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    field:SetPoint("TOPRIGHT", -PAD, -(HEADER + PAD))
    field:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    field:SetScript("OnEnterPressed", Window.send)
    Window.button = Theme.actionButton(frame, "primary", L.whisperSend, 120, Window.send, 32)
    Window.button:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    Window.status = Theme.text(frame, "body", colors.goldTitle)
    Window.status:SetPoint("LEFT", frame, "BOTTOMLEFT", PAD, PAD + 16)
    Window.status:SetPoint("RIGHT", Window.button, "LEFT", -10, 0)
    Window.status:SetJustifyH("LEFT")
    Window.status:SetWordWrap(false)
    frame:SetScript("OnHide", function()
        field:ClearFocus()
    end)
    Window.frame, Window.field = frame, field
end

--- Opens the line to `name`, with `text` already written when there is one.
function Window.open(platform, name, text)
    if not Window.frame then
        build()
    end
    Window.platform, Window.name = platform, name
    Theme.setText(Window.title, L.whisperTo:format(name))
    Theme.setText(Window.status, "")
    Window.frame:Show()
    Window.field:SetText(text or "")
    -- Taking the focus from the chat would run the client's code inside ours:
    -- then the player presses the field.
    local focused = platform.api.GetCurrentKeyBoardFocus
    if type(focused) ~= "function" or platform:read(focused) == nil then
        Window.field:SetFocus()
    end
end

--- Enter or the button: the message leaves, and the chat shows it by itself.
function Window.send()
    local text = (Window.field:GetText() or ""):match("^%s*(.-)%s*$")
    if text == "" then
        return
    end
    local chat = Window.platform.api.C_ChatInfo
    local send = chat and chat.SendChatMessage or Window.platform.api.SendChatMessage
    local locked = chat and chat.InChatMessagingLockdown
    if
        type(send) ~= "function"
        or locked and Window.platform:read(locked) == true
        or not pcall(send, text, "WHISPER", nil, Window.name)
    then
        Theme.setText(Window.status, L.whisperFailed)
        return
    end
    Window.field:SetText("")
    Window.frame:Hide()
end
