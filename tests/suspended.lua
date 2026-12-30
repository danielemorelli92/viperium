-- Standalone: lua tests/suspended.lua (run by scripts/check.sh).
-- A version that the owner suspended boots into its notice alone: no service,
-- no command, saved data untouched.
bit = require("bit")
local Client = assert(loadfile("tests/preview_client.lua"))()
local Game = assert(loadfile("tests/game.lua"))()

local function boot(suspended, database)
    local client = Client.new({ width = 1600, height = 1000 })
    local env = setmetatable(client.env, { __index = _G })
    env._G = env
    env.SlashCmdList = {}
    env.print = function() end
    env.ViperiumDB = { untouched = true }
    env.ViperiumDesktop = { format = 1, suspended = suspended }
    if database ~= false then
        assert(loadfile("tests/database.lua"))()(env)
        env.ViperiumData.databaseVersion = database or env.ViperiumData.databaseVersion
    end
    local game = Game.load({ env = env })
    game.fire = Game.sender(client)
    game.fire("ADDON_LOADED", "Viperium")
    return game
end

-- The notice is there and nothing else: the saved data stay as they are.
local function onlyTheNotice(game, name)
    local env = game.env
    assert(env[name] and env[name]:IsShown(), "the notice is on screen")
    assert(game.runtime.activeCore == nil and env.SLASH_VIPERIUM1 == nil, "nothing else starts")
    game.fire("PLAYER_ENTERING_WORLD")
    game.fire("PLAYER_LOGOUT")
    assert(
        env.ViperiumDB.untouched and env.ViperiumDB.schemaVersion == nil,
        "the saved data stay as they are"
    )
end

local version
do
    local base = {}
    assert(loadfile("Viperium/Base.lua"))("Viperium", base)
    version = base.version
end
onlyTheNotice(boot({ [version] = "il calendario non si apre" }), "ViperiumSuspended")
-- Without ViperiumDB, or with that of another version, only its notice appears.
for _, database in ipairs({ false, "3.0.0" }) do
    onlyTheNotice(boot(nil, database), "ViperiumWithoutData")
end
print("suspended version: notice only, data untouched")
