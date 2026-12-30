local addon, _, equal, test = ...

local function instance(enabled)
    local time, forwarded, handler = 1800000000, 0
    handler = function(message)
        forwarded = forwarded + 1
        return message
    end
    local env = {
        GetServerTime = function()
            return time
        end,
        geterrorhandler = function()
            return handler
        end,
        seterrorhandler = function(nextHandler)
            handler = nextHandler
        end,
        debugstack = function()
            return "Interface\\AddOns\\Viperium\\Core.lua:88: private player\nInterface/AddOns/Foreign.lua:14"
        end,
    }
    env._G = env
    setmetatable(env, { __index = _G })
    local runtime = { version = addon.version, debugBuild = enabled, isInteger = addon.isInteger }
    setfenv(assert(loadfile("Viperium/DebugLog.lua")), env)("Viperium", runtime)
    return runtime.DebugLog,
        function(message)
            return handler(message)
        end,
        function()
            return forwarded
        end
end

test("debug logging scopes the native error hook and preserves the previous handler", function()
    local log, report, forwarded = instance(true)
    log.event("loaded")
    local native = "Interface/AddOns/Viperium/Calendar.lua:111: attempt to index a nil value (Player Fixture)"
    equal(report(native), native)
    report('[string "@Interface\\AddOns\\Viperium\\Main.lua"]:12: bad argument (#1 to unknown)')
    report("Interface/AddOns/AnotherAddon/DebugLog.lua:10: protected")
    report("Interface/AddOns/Viperium/PrivateFixture.lua:11: private data")
    equal(forwarded(), 4)
    local text = log.export()
    assert(text:find("EVENT loaded", 1, true))
    assert(text:find("ERROR nil_value [calendar.lua:111]", 1, true))
    assert(text:find("ERROR arguments [main.lua:12]", 1, true))
    assert(text:find("core.lua:88", 1, true))
    for _, private in ipairs({
        "Player Fixture",
        "private player",
        "private data",
        "AnotherAddon",
        "Foreign.lua",
    }) do
        assert(not text:find(private, 1, true))
    end
    local disabled, originalReport, originalCount = instance(false)
    equal(disabled, nil)
    originalReport(native)
    equal(originalCount(), 1)
end)

test("an error of any file of the addon is recorded, and read again after a reload", function()
    local files = 0
    for line in io.lines("Viperium/Viperium.toc") do
        local file = line:match("^([^#]+)%.lua%s*$")
        if file then
            local log, report = instance(true)
            local saved = log.attach(nil)
            report(("Interface/AddOns/Viperium/%s.lua:7: attempt to index a nil value"):format(file))
            local site = "[" .. file:lower() .. ".lua:7]"
            assert(log.export():find(site, 1, true), file .. ".lua is not recorded: letters and digits only")
            local later = instance(true)
            later.attach(saved)
            assert(later.export():find(site, 1, true), file .. ".lua is lost at the reload")
            files = files + 1
        end
    end
    assert(files > 300)
end)

test("debug logs restore bounded sanitized entries and retain errors under event traffic", function()
    local log, report = instance(true)
    local saved = log.attach({
        format = 1,
        entries = {
            {
                at = 1800000000,
                count = 1,
                code = "lua",
                site = "calendar.lua:9",
                stack = "fixture,core.lua:8",
                version = "0.6.0-alpha.1",
            },
            { at = 1800000000, count = 1, code = "Private fixture" },
        },
    })
    report("Viperium/Main.lua:999: secret value")
    report("Viperium/Main.lua:999: secret value")
    for index = 1, 300 do
        log.event(index % 2 == 0 and "loaded" or "entering_world")
    end
    equal(#saved.entries, 160)
    local text = log.export()
    assert(text:find("calendar.lua:9", 1, true))
    assert(text:find("| addon 0.6.0-alpha.1", 1, true))
    assert(text:find("restricted [main.lua:999] x2", 1, true))
    assert(not text:find("fixture", 1, true))

    local focused = {}
    assert(log.appendErrors(focused, 1800000000, 1800000000))
    equal(#focused, 1)
    assert(focused[1]:find("restricted [main.lua:999] x2", 1, true))
    assert(not log.appendErrors({}, 1800000001, 1800000010))
    assert(not log.appendErrors({}, 1799999990, 1799999999))
end)
