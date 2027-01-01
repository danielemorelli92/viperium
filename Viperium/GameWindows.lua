local _, addon = ...

-- What the addon does to the client's own windows, and what the client refuses.
--
-- With Forever's gamepad interface the client keeps, in Lua, which window has
-- the focus and which buttons are bound. Code of an addon that opens one of
-- its windows or menus leaves its mark on those values; the client reads them
-- at each change of target just before SetPreferredGamepadInteractTarget, which
-- is refused and blamed on the addon. Here are the question "is that interface
-- on?", asked by whoever opens a window of the client, and a light record of
-- what was refused, with what the addon had done just before. See
-- docs/ADDON-RULES.md.
local Windows = { limit = 20, recent = 600, delay = 1, refusals = 0 }
addon.GameWindows = Windows

local owners = { Viperium = true, ViperiumDB = true, Viperium_Dati = true }

--- Whether the client shows its gamepad interface. Asked each time: the
--- player can change it while the game runs.
function Windows.gamepad(platform)
    local api = platform.api
    local styles = type(api.Enum) == "table" and api.Enum.InputDeviceInterfaceType
    local style = type(api.C_InputInterfaceStyle) == "table" and api.C_InputInterfaceStyle.GetCurrentStyle
    if type(styles) ~= "table" or type(style) ~= "function" or styles.Gamepad == nil then
        return false
    end
    return platform:read(style) == styles.Gamepad
end

-- The values whose mark the client pays for: { place, key }.
local watched = {
    { "GamepadMode.FrameControlsManager", "focusedFrame" },
    { "GamepadMode.FrameControlsManager", "isUIFocused" },
    { "GamepadMode.FrameControlsManager", "topSuspendedFrame" },
    { "GamepadMode.FrameControlsManager", "shownFrames" },
    { "GamepadSharedUtility.InputBindingManager", "bindingSetStack" },
    { "GamepadSharedUtility.InputBindingManager", "currentCoreBindingActive" },
    { "GamepadSharedUtility.InputBindingManager", "assumeCoreBindingsUsable" },
    -- Which chat line is active: read each time the chat takes the focus, just
    -- before its buttons join the list above.
    { "", "LAST_ACTIVE_CHAT_EDIT_BOX" },
    { "", "ACTIVE_CHAT_EDIT_BOX" },
}
-- Lists whose single entries carry a mark as well, and so does the empty place
-- after the last one: a loop over the list reads it, and an entry taken away
-- leaves its mark there.
local lists = { shownFrames = true, bindingSetStack = true }

local function marked(api, holder, key)
    local ok, secure, owner = pcall(api.issecurevariable, holder, key)
    return ok and not secure and owners[owner] == true
end

--- The watched values that now carry the mark of Viperium, by name.
function Windows.marks(platform)
    local api, result = platform.api, {}
    if type(api.issecurevariable) ~= "function" then
        return result
    end
    for _, place in ipairs(watched) do
        local first, second = place[1]:match("^(%w+)%.(%w+)$")
        local holder = not first and api or type(api[first]) == "table" and api[first][second]
        local key = place[2]
        if type(holder) == "table" then
            local found = marked(api, holder, key)
            if not found and lists[key] and type(holder[key]) == "table" then
                for index = 1, #holder[key] + 1 do
                    found = found or marked(api, holder[key], index)
                end
            end
            if found then
                result[#result + 1] = key
            end
        end
    end
    return result
end

local function clean(text, limit)
    text = type(text) == "string" and text:gsub("[^%w_%.:]", "") or ""
    return text ~= "" and text:sub(1, limit) or "unknown"
end

--- Whether the keyboard is in the chat of the client, with the gamepad
--- interface. Taking it away from there runs the client's code inside ours,
--- which leaves the same mark as opening the chat.
function Windows.chatFocused()
    local platform = Windows.core and Windows.core.platform
    local focused = platform and platform.api.GetCurrentKeyBoardFocus
    if type(focused) ~= "function" or not Windows.gamepad(platform) then
        return false
    end
    local field = platform:read(focused)
    return type(field) == "table" and field.chatFrame ~= nil
end

--- Binds the record to the running addon.
function Windows.start(core, ui)
    Windows.core, Windows.ui, Windows.known = core, ui, {}
    Windows.last, Windows.pending, Windows.checking = nil, nil, nil
end

-- One line for each thing that went wrong, however often it repeats: the client
-- may refuse the same call thousands of times in a row.
local function record(event, method)
    local core = Windows.core
    local platform = core.platform
    local now, last = platform:time() or 0, Windows.last
    local after = last and now - last.at <= Windows.recent and last.action or "none"
    local ui = Windows.ui
    local open = ui and ui:onScreen() and ui.page
    local row = {
        event = event,
        method = clean(method, 60),
        page = clean(open or "none", 24),
        after = clean(after, 16),
        gamepad = Windows.gamepad(platform),
        combat = platform:inCombat() == true,
    }
    local key = table.concat({ row.event, row.method, row.page, row.after, tostring(row.gamepad) }, " ")
    local settings = core.settings
    local known = Windows.known[key]
    if known then
        known.count = math.min(known.count + 1, 99999)
        return
    end
    row.at, row.version, row.count = platform:serverTime(), addon.version, 1
    row.marks = table.concat(Windows.marks(platform), ",")
    Windows.known[key] = row
    if type(settings) == "table" then
        local saved = type(settings.blockedActions) == "table" and settings.blockedActions or {}
        settings.blockedActions = saved
        saved[#saved + 1] = row
        while #saved > Windows.limit do
            table.remove(saved, 1)
        end
    end
    -- Told out of the client's own call, once for each different line.
    Windows.pending = Windows.pending or {}
    if #Windows.pending < Windows.limit then
        Windows.pending[#Windows.pending + 1] = row
    end
end

--- ADDON_ACTION_FORBIDDEN and ADDON_ACTION_BLOCKED.
function Windows.refused(event, owner, method)
    if Windows.core and owners[owner] then
        Windows.refusals = Windows.refusals + 1
        record(event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked", method)
    end
end

--- The addon just used a window or a menu of the client. With the gamepad
--- interface its values are read a moment later: a mark is found at the action
--- that left it, before the client refuses anything.
function Windows.did(platform, action)
    if not Windows.core then
        return
    end
    Windows.last = { action = action, at = platform:time() or 0 }
    local timer = platform.api.C_Timer
    if Windows.checking or not Windows.gamepad(platform) then
        return
    elseif type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    Windows.checking = true
    timer.After(Windows.delay, function()
        Windows.checking = nil
        if not addon.releaseBlocked then
            for _, name in ipairs(Windows.marks(platform)) do
                record("marked", name)
            end
        end
    end)
end

--- Opens a whisper to `name`, for the player to write it: in the chat, or in a
--- line of ours with the gamepad interface (WhisperWindow.lua). `text` is there
--- to read, change and send; `about` is the place it comes from (Phrases.lua).
function Windows.whisper(platform, name, text, about)
    if Windows.gamepad(platform) then
        addon.WhisperWindow.open(platform, name, text, about)
        return
    end
    local chat = platform.api.ChatFrameUtil
    if type(chat) == "table" and type(chat.SendTell) == "function" then
        platform:read(chat.SendTell, name)
        Windows.did(platform, "whisper")
        local box = text and platform:read(chat.GetActiveWindow)
        if type(box) == "table" and type(box.Insert) == "function" then
            platform:read(box.Insert, box, text)
        end
    end
end

--- A command of the chat runs inside the client's own chat window, and nothing
--- an addon does can avoid its mark there: once a session, the player learns
--- the way that leaves none.
function Windows.command(platform)
    Windows.did(platform, "command")
    if not Windows.advised and Windows.gamepad(platform) then
        Windows.advised = true
        addon.Widgets.printLine(addon.L.blockedCommand)
    end
end

--- Every beat: the new lines leave with the differences of the data.
function Windows.tick()
    local core, pending = Windows.core, Windows.pending
    if not pending or not core or not core:ready() or core.platform:inCombat() then
        return
    end
    Windows.pending = nil
    for _, row in ipairs(pending) do
        core.dataReports:blocked(row)
    end
end

--- What was refused on this account, the newest first.
function Windows.list()
    local settings, result = Windows.core and Windows.core.settings, {}
    local saved = type(settings) == "table" and settings.blockedActions
    for index = type(saved) == "table" and #saved or 0, 1, -1 do
        if type(saved[index]) == "table" and type(saved[index].method) == "string" then
            result[#result + 1] = saved[index]
        end
    end
    return result
end
