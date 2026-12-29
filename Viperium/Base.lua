local _, addon = ...

addon.version = "3.54.0"
addon.minimumVersion = "3.0.0"
addon.configuredGuildHash = nil
-- The addon administrator configures permissions and the release floor. The
-- packager may replace this character name (VIPERIUM_ADMINISTRATOR).
addon.administratorName = "Muzio Visconti"
addon.debugBuild = true
addon.project = 18 -- Camelot (Forever)
addon.prefix = "VIPERIUM"

-- Every page is part of the normal build (owner, 2026-12-21). Diagnostics is
-- the guild technician's tool: only the administrator sees it, or anyone on a
-- debug build. The guide of the game's events exists only while one runs.
function addon.pageAvailable(page)
    if page == "diagnostics" then
        local core = addon.activeCore
        return addon.debugBuild == true or (core ~= nil and core:localAdministrator())
    end
    if page == "worldEvents" then
        local core = addon.activeCore
        return core ~= nil and #addon.WorldEvents.active(core.platform:serverTime()) > 0
    end
    return true
end

function addon.isInteger(value, minimum, maximum)
    return type(value) == "number" and value >= minimum and value <= maximum and value % 1 == 0
end

--- True on the same client version with a build at least `minimum`: data
--- verified on one build of a client stays valid on its later builds.
function addon.buildAtLeast(client, version, minimum)
    if type(client) ~= "table" or client.version ~= version then
        return false
    end
    local build = client.build
    if type(build) == "number" then
        build = tostring(build)
    end
    if type(build) ~= "string" or not build:match("^%d+$") then
        return false
    end
    return tonumber(build) >= minimum
end

function addon.isGUID(value)
    return type(value) == "string" and #value <= 32 and value:match("^Player%-%d+%-%x+$") ~= nil
end

function addon.isHex(value, length)
    return type(value) == "string" and #value == length and value:match("^[0-9a-f]+$") ~= nil
end

function addon.trim(value)
    return (value:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""))
end

--- A whole number as the guild reads it: 12.345 for 12345.
function addon.grouped(value)
    local text = tostring(math.floor(value))
    local changed
    repeat
        text, changed = text:gsub("^(%d+)(%d%d%d)", "%1.%2")
    until changed == 0
    return text
end

function addon.asciiLower(value)
    return (value:gsub("[A-Z]", function(letter)
        return string.char(letter:byte() + 32)
    end))
end

-- The client hears of a message once: a broken part can fail at every tick.
local told, messages = {}, 0
local function tellClient(issue)
    local handler = type(_G.geterrorhandler) == "function" and _G.geterrorhandler()
    issue = tostring(issue)
    if handler and not told[issue] and messages < 50 then
        told[issue], messages = true, messages + 1
        handler(issue)
    end
end

--- Reports an error that was caught where the code goes on without the result:
--- in the log of a debug build, otherwise to the client as any other error.
function addon.fault(issue)
    if addon.DebugLog then
        addon.DebugLog.capture(issue, true)
    else
        tellClient(issue)
    end
end

--- Runs one part of the addon: its failure is told to the client and does not
--- stop the parts after it. Gives back the first result, nil after a failure.
--- Not around code that calls `breathe`: Lua 5.1 cannot yield across pcall.
function addon.guard(run, ...)
    local ok, result = pcall(run, ...)
    if ok then
        return result
    end
    tellClient(result)
end

--- A new table with the same fields; the values are not copied.
function addon.copy(source)
    local result = {}
    for key, value in pairs(source) do
        result[key] = value
    end
    return result
end

--- How many entries a table has, whatever its keys.
function addon.count(rows)
    local size = 0
    for _ in pairs(rows) do
        size = size + 1
    end
    return size
end

--- Whether a list has a value; no list has none.
function addon.contains(list, value)
    for _, entry in ipairs(list or {}) do
        if entry == value then
            return true
        end
    end
    return false
end

--- The parts of `text` between one-character separators, the empty ones too.
function addon.fields(text, separator)
    local result = {}
    for value in (text .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
        result[#result + 1] = value
    end
    return result
end

addon.privateCollaudoTree = nil
