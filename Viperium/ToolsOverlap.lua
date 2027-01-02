local _, addon = ...
-- What World of Tools and Viperium both do, and which of the two the player keeps.
-- Nothing of that addon changes without a press: whoever draws the choices calls
-- `choose`, `named`, `undo`. World of Tools offers no function for this, so the values
-- of its saved settings are written. It reads them each time it needs them, except
-- where `reload` says that they count from the next /reload (seen in 1.4.2; to be
-- seen in the game). Only a value that is there and is true or false is written: in
-- another version a name that is gone takes its row away, and nothing breaks.
local Overlap = {}
addon.ToolsOverlap = Overlap

-- `module` is a tool of World of Tools, `off` whether it starts off; `theirs` are the
-- switches that show the same thing as Viperium, `ours` the setting of Viperium. A row
-- without `theirs` turns the whole tool off, and needs a /reload.
Overlap.rows = {
    { key = "gear", module = "gear", theirs = { "bagsScoreTip" }, ours = "gainRows" },
    { key = "dungeon", module = "journal", theirs = { "journalBookAuto" }, ours = "dungeonWalk" },
    { key = "professions", module = "profession", theirs = { "professionBeside", "professionLine" } },
    { key = "levelling", module = "journey", off = true },
}
-- With it on, World of Tools' arrow says the names of the places Viperium sends.
local NAMES = "arrowTomTom"

local function rowOf(key)
    for _, row in ipairs(Overlap.rows) do
        if row.key == key then
            return row
        end
    end
end

-- The settings in use: of the account, or of the character where the player asked
-- World of Tools for that.
local function theirSettings(core)
    local api = core.platform.api
    if type(api.WorldOfToolsAPI) ~= "table" or type(api.WorldOfToolsDB) ~= "table" then
        return nil
    end
    local own = api.WorldOfToolsCharDB
    if type(own) == "table" and own.useChar and type(own.settings) == "table" then
        return own.settings, core.character
    end
    return api.WorldOfToolsDB, "account"
end

local function toolOf(settings, module)
    local tools = type(settings.modules) == "table" and settings.modules
    return tools and type(tools[module]) == "table" and tools[module] or nil
end

local function running(settings, row)
    local tool = toolOf(settings, row.module)
    local enabled = tool and tool.enabled
    if enabled == nil then
        return not row.off
    end
    return enabled == true
end

local function known(settings, row)
    for _, name in ipairs(row.theirs or {}) do
        if type(settings[name]) ~= "boolean" then
            return false
        end
    end
    return true
end

local function theirsOn(settings, row)
    if not running(settings, row) then
        return false
    elseif not row.theirs then
        return true
    end
    for _, name in ipairs(row.theirs) do
        if settings[name] then
            return true
        end
    end
    return false
end

local function oursOn(core, row)
    return not row.ours or core.settings[row.ours] ~= false
end

-- What the values were before the first press, kept to put them back.
local function before(core, scope, make)
    local saved = core.settings.toolsBefore
    if type(saved) ~= "table" then
        if not make then
            return nil
        end
        saved = {}
        core.settings.toolsBefore = saved
    end
    if make and type(saved[scope]) ~= "table" then
        saved[scope] = {}
    end
    return type(saved[scope]) == "table" and saved[scope] or nil
end

-- What counts only from a /reload, as it was when World of Tools started.
local started = {}
local function note(scope, name, value)
    local id = scope .. "|" .. name
    if started[id] == nil then
        started[id] = value
    end
    return started[id]
end

local function namesOn(settings)
    return settings[NAMES] == true
end

--- Reads what counts from a /reload before anything changes it: once for each session,
--- called again at every loading screen.
function Overlap.attach(core)
    if started.core == core then
        return
    end
    started = { core = core }
    local settings, scope = theirSettings(core)
    if settings then
        for _, row in ipairs(Overlap.rows) do
            note(scope, row.module, running(settings, row))
        end
        note(scope, NAMES, namesOn(settings))
    end
end

--- The functions both addons have: { { key, choice, changed } }, empty without World of
--- Tools. `choice` is "viperium", "worldOfTools", "both" or "none"; `changed` says that
--- `undo` has something to put back. What World of Tools does not start by itself
--- and the player never turned on is left out.
function Overlap.list(core)
    local list = {}
    local settings, scope = theirSettings(core)
    if not settings then
        return list
    end
    local saved = before(core, scope)
    for _, row in ipairs(Overlap.rows) do
        local theirs, ours = theirsOn(settings, row), oursOn(core, row)
        local changed = saved ~= nil and saved[row.key] ~= nil
        if known(settings, row) and (theirs or changed or not row.off) then
            local choice = theirs and ours and "both"
                or theirs and "worldOfTools"
                or ours and "viperium"
                or "none"
            -- Viperium has nothing to turn off there: who keeps World of Tools keeps both.
            if choice == "both" and not row.ours then
                choice = "worldOfTools"
            end
            list[#list + 1] = { key = row.key, choice = choice, changed = changed }
        end
    end
    return list
end

local function remember(core, settings, scope, row)
    local saved = before(core, scope, true)
    if saved[row.key] then
        return
    end
    local tool, kept = toolOf(settings, row.module), { theirs = {} }
    -- False is kept apart from "never said".
    kept.enabled = tool and tool.enabled
    for _, name in ipairs(row.theirs or {}) do
        kept.theirs[name] = settings[name]
    end
    kept.ours = row.ours and core.settings[row.ours]
    saved[row.key] = kept
end

local function setTool(settings, module, enabled)
    if type(settings.modules) ~= "table" then
        settings.modules = {}
    end
    if type(settings.modules[module]) ~= "table" then
        settings.modules[module] = {}
    end
    settings.modules[module].enabled = enabled
end

--- Keeps one of the two, "viperium" or "worldOfTools", and turns the other off. Only
--- after a press of the player. Returns whether it was done.
function Overlap.choose(core, key, side)
    local row = rowOf(key)
    local settings, scope = theirSettings(core)
    if not row or not settings or not known(settings, row) then
        return false
    elseif side ~= "viperium" and side ~= "worldOfTools" then
        return false
    end
    remember(core, settings, scope, row)
    local theirs = side == "worldOfTools"
    if not row.theirs or theirs and not running(settings, row) then
        setTool(settings, row.module, theirs)
    end
    for _, name in ipairs(row.theirs or {}) do
        settings[name] = theirs
    end
    if row.ours then
        core.settings[row.ours] = not theirs
    end
    return true
end

--- Puts a function back as it was before the first press, in both addons.
function Overlap.undo(core, key)
    local row = rowOf(key)
    local settings, scope = theirSettings(core)
    local saved = settings and before(core, scope)
    local kept = row and saved and saved[key]
    if type(kept) ~= "table" then
        return false
    end
    if not row.theirs or toolOf(settings, row.module) then
        setTool(settings, row.module, kept.enabled)
    end
    for name, value in pairs(type(kept.theirs) == "table" and kept.theirs or {}) do
        if type(settings[name]) == "boolean" and type(value) == "boolean" then
            settings[name] = value
        end
    end
    if row.ours then
        core.settings[row.ours] = kept.ours
    end
    saved[key] = nil
    return true
end

--- Whether World of Tools' arrow says the names of the places of Viperium: nil where it
--- cannot be chosen, as with TomTom itself or with that arrow off.
function Overlap.named(core)
    local settings = theirSettings(core)
    if not settings or type(settings[NAMES]) ~= "boolean" then
        return nil
    elseif not running(settings, { module = "navigation" }) then
        return nil
    end
    local addons = core.platform.api.C_AddOns
    if type(addons) == "table" and core.platform:read(addons.IsAddOnLoaded, "TomTom") == true then
        return nil
    end
    return namesOn(settings)
end

--- Only after a press of the player.
function Overlap.setNamed(core, on)
    if Overlap.named(core) == nil then
        return false
    end
    theirSettings(core)[NAMES] = on == true
    return true
end

--- Whether something chosen waits for a /reload.
function Overlap.waiting(core)
    local settings, scope = theirSettings(core)
    if not settings then
        return false
    end
    for _, row in ipairs(Overlap.rows) do
        local now = running(settings, row)
        if note(scope, row.module, now) ~= now then
            return true
        end
    end
    local named = namesOn(settings)
    return note(scope, NAMES, named) ~= named
end
