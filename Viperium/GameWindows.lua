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
local Windows = { limit = 20, recent = 600, delay = 1, every = 10, refusals = 0 }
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
    { "GamepadMode.FrameControlsManager", "fallThroughCatcherActive" },
    -- A popup of the client born inside our code shows here first.
    { "GamepadMode.PopupHandler", "visiblePopups" },
    { "GamepadMode.PopupHandler", "activePopup" },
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
local lists = { shownFrames = true, bindingSetStack = true, visiblePopups = true }
-- What the client reads in each entry of a list.
local fields = { bindingSetStack = "treatBindsAsCore", visiblePopups = "skipGamepadAutoFocus" }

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
                    local entry = holder[key][index]
                    found = found
                        or marked(api, holder[key], index)
                        or fields[key] and type(entry) == "table" and marked(api, entry, fields[key])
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
    Windows.seen, Windows.events, Windows.beats, Windows.keyboard = {}, {}, 0, nil
end

-- Escape and the commands ------------------------------------------------------

-- Both reach the client through a list that it reads in its own code, and with
-- the gamepad interface both leave a mark there: the client closes the windows
-- of UISpecialFrames with Escape, at the death of the player, at a loading
-- screen and when it opens a large window of its own, and its chat closes
-- after it has run a command of ours. So with that interface neither list has
-- anything of Viperium. B, the wheel and the cross close its windows, and a
-- command is heard as one the client does not know.
local escapes = {}
local aliases = { "/viperium", "/vm" }

local function listEscape(api, name, on)
    local special = api.UISpecialFrames
    if type(special) ~= "table" then
        return
    end
    for index, entry in pairs(special) do
        if entry == name then
            if not on then
                special[index] = nil
            end
            return
        end
    end
    if on then
        special[#special + 1] = name
    end
end

--- Escape closes the window with this name, with mouse and keyboard.
function Windows.closeOnEscape(name)
    escapes[name] = true
    if Windows.keyboard then
        listEscape(Windows.core.platform.api, name, true)
    end
end

local function registerCommands(api)
    if Windows.run and type(api.SlashCmdList) == "table" then
        api.SLASH_VIPERIUM1, api.SLASH_VIPERIUM2 = aliases[1], aliases[2]
        api.SlashCmdList.VIPERIUM = Windows.run
    end
end

--- Takes the commands away. What was never there is not written: a name set to
--- nothing keeps the mark of who did it.
function Windows.dropCommands()
    local api = Windows.core and Windows.core.platform.api
    if not api or not api.SLASH_VIPERIUM1 then
        return
    end
    api.SLASH_VIPERIUM1, api.SLASH_VIPERIUM2, api.SlashCmdList.VIPERIUM = nil, nil, nil
    local known = api.hash_SlashCmdList
    for _, alias in ipairs(aliases) do
        if type(known) == "table" and known[alias:upper()] then
            known[alias:upper()] = nil
        end
    end
end

--- "/vm" and "/viperium" run `run(input)`. Without them in the client's list, its
--- chat answers that it does not know the command while the line still has the
--- words: they are read there and run a moment later, out of the chat's call.
function Windows.commands(platform, run)
    Windows.run = run
    local api = platform.api
    local chat, timer = api.ChatFrameUtil, api.C_Timer
    if
        type(api.hooksecurefunc) ~= "function"
        or type(chat) ~= "table"
        or type(chat.DisplayHelpTextSimple) ~= "function"
        or type(timer) ~= "table"
        or type(timer.After) ~= "function"
    then
        return
    end
    platform:read(api.hooksecurefunc, chat, "DisplayHelpTextSimple", function(frame)
        local field = type(frame) == "table" and frame.editBox
        local text = type(field) == "table" and platform:plain(platform:read(field.GetText, field))
        local command, input = (type(text) == "string" and text or ""):match("^(/%S+)%s*(.-)%s*$")
        command = command and addon.asciiLower(command)
        if Windows.run and (command == aliases[1] or command == aliases[2]) then
            timer.After(0, function()
                Windows.run(input)
            end)
        end
    end)
end

--- Once at the login and each time the player changes interface. `style` is the
--- new one as the event tells it: the client may still answer with the old.
function Windows.sync(platform, style)
    local styles = style ~= nil and platform.api.Enum and platform.api.Enum.InputDeviceInterfaceType
    local pad = Windows.gamepad(platform)
    if styles and styles.Gamepad ~= nil then
        pad = style == styles.Gamepad
    end
    local keyboard = not pad
    if not Windows.core or addon.releaseBlocked or keyboard == Windows.keyboard then
        return
    end
    local before = Windows.keyboard
    Windows.keyboard = keyboard
    for name in pairs(escapes) do
        listEscape(platform.api, name, keyboard)
    end
    if keyboard then
        registerCommands(platform.api)
    else
        Windows.dropCommands()
        -- What the client has already read can keep the mark.
        if before then
            addon.Widgets.printLine(addon.L.blockedReload)
        end
    end
end

--- What of Viperium the client would read with the gamepad interface: nothing.
function Windows.listed(platform)
    local api, result = platform.api, {}
    for _, name in pairs(type(api.UISpecialFrames) == "table" and api.UISpecialFrames or {}) do
        if escapes[name] then
            result[#result + 1] = name
        end
    end
    if type(api.SlashCmdList) == "table" and api.SlashCmdList.VIPERIUM then
        result[#result + 1] = aliases[1]
    end
    return result
end

-- The record -------------------------------------------------------------------

-- Who was running, the nearest first: "File.lua:12". Only the names of files.
local function callers(api)
    if type(api.debugstack) ~= "function" then
        return ""
    end
    local ok, stack = pcall(api.debugstack, 3, 20, 0)
    local found = {}
    for file, line in (ok and type(stack) == "string" and stack or ""):gmatch("([%w_]+%.lua)%W-:(%d+)") do
        if #found < 4 and file ~= "GameWindows.lua" and file ~= "MainEvents.lua" and file ~= "Main.lua" then
            found[#found + 1] = file .. ":" .. line
        end
    end
    return table.concat(found, ",")
end

--- What happened in the game, for the record: a mark can come from the client's
--- own answer to it. A loss of control closes its windows, and so does a death.
function Windows.happened(what)
    local now = Windows.core and Windows.core.platform:time() or 0
    if Windows.events then
        Windows.events[what] = now
    end
end

-- The things of the last minute, the nearest first: "control:3,loot:20".
local function events(now)
    local found = {}
    for what, at in pairs(Windows.events or {}) do
        if now - at <= 60 then
            found[#found + 1] = { what, math.floor(now - at) }
        end
    end
    table.sort(found, function(left, right)
        return left[2] < right[2] or left[2] == right[2] and left[1] < right[1]
    end)
    for index, entry in ipairs(found) do
        found[index] = entry[1] .. ":" .. entry[2]
    end
    return table.concat(found, ",")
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
    row.from = event ~= "marked" and callers(platform.api) or ""
    row.events = events(now)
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

-- A mark is told once, with what was on the screen when it appeared.
local function look(platform)
    for _, name in ipairs(Windows.marks(platform)) do
        if not Windows.seen[name] then
            Windows.seen[name] = true
            record("marked", name)
        end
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
            look(platform)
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

--- Every beat: the new lines leave with the differences of the data. With the
--- gamepad interface the values are read every few seconds too, because a mark
--- can come from what no button of ours does.
function Windows.tick()
    local core = Windows.core
    if core and Windows.keyboard == false then
        Windows.beats = (Windows.beats + 1) % Windows.every
        if Windows.beats == 0 then
            look(core.platform)
        end
    end
    local pending = Windows.pending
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
