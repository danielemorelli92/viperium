-- Standalone: lua tests/suspended.lua (run by scripts/check.sh).
-- A version that the owner suspended boots into its notice alone: no service,
-- no command, saved data untouched.
bit = require("bit")
local Client = assert(loadfile("tests/preview_client.lua"))()

local function boot(suspended, database)
    local client = Client.new({ width = 1600, height = 1000 })
    local env = setmetatable(client.env, { __index = _G })
    env._G = env
    env.SlashCmdList = {}
    env.print = function() end
    env.ViperiumDB = { untouched = true }
    env.ViperiumDesktop = { format = 1, suspended = suspended }
    local runtime = {}
    if database ~= false then
        assert(loadfile("tests/database.lua"))()(env)
        env.ViperiumData.databaseVersion = database or env.ViperiumData.databaseVersion
    end
    for line in io.lines("Viperium/Viperium.toc") do
        if line:match("%.lua$") then
            local chunk = assert(loadfile("Viperium/" .. line))
            setfenv(chunk, env)("Viperium", runtime)
        end
    end
    local root
    for _, object in ipairs(client.objects) do
        if object._events.PLAYER_ENTERING_WORLD then
            root = object
        end
    end
    root._scripts.OnEvent(root, "ADDON_LOADED", "Viperium")
    return root, env, runtime
end

local version
do
    local base = {}
    assert(loadfile("Viperium/Base.lua"))("Viperium", base)
    version = base.version
end
local root, env, runtime = boot({ [version] = "il calendario non si apre" })
assert(env.ViperiumSuspended and env.ViperiumSuspended:IsShown(), "the notice is on screen")
assert(runtime.activeCore == nil and env.SLASH_VIPERIUM1 == nil, "nothing else starts")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }) do
    root._scripts.OnEvent(root, event)
end
assert(env.ViperiumDB.untouched and env.ViperiumDB.schemaVersion == nil, "the saved data stay as they are")

-- Without ViperiumDB, or with that of another version, only its notice appears.
for _, database in ipairs({ false, "3.0.0" }) do
    root, env, runtime = boot(nil, database)
    assert(env.ViperiumWithoutData and env.ViperiumWithoutData:IsShown(), "the notice is on screen")
    assert(runtime.activeCore == nil and env.SLASH_VIPERIUM1 == nil, "nothing else starts")
    root._scripts.OnEvent(root, "PLAYER_LOGOUT")
    assert(
        env.ViperiumDB.untouched and env.ViperiumDB.schemaVersion == nil,
        "the saved data stay as they are"
    )
end
print("suspended version: notice only, data untouched")
