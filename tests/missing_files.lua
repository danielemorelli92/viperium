local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- What the player reads in the chat and the errors of the client, when it does
-- not see some files of a version installed while it was open.
local function start(...)
    local missing, lines, errors = {}, {}, {}
    for _, file in ipairs({ ... }) do
        missing[file] = true
    end
    local game = Game.start(addon, World, {
        missing = missing,
        before = function(game)
            function game.env.print(text)
                lines[#lines + 1] = text
            end
            function game.env.geterrorhandler()
                return function(message)
                    errors[#errors + 1] = message
                end
            end
        end,
    })
    game.fire("PLAYER_ENTERING_WORLD")
    return lines, errors, game
end

test("missing files: the start says once to open the game again, without errors", function()
    for _, file in ipairs({
        "MainEvents.lua",
        "UIMinimap.lua",
        "PrivateInventory.lua",
        "Core.lua",
        "Theme.lua",
        "Platform.lua",
    }) do
        local lines, errors, game = start(file)
        equal(#lines, 1)
        equal(lines[1], addon.L.updateNeedsRestart)
        equal(#errors, 0)
        equal(game.ui, nil)
    end
end)

test("missing files: a start that fails for another reason says so and stays off", function()
    local lines = {}
    local game = Game.start(addon, World, {
        missing = {},
        before = function(made)
            function made.env.print(text)
                lines[#lines + 1] = text
            end
        end,
        loaded = function(made)
            function made.runtime.UI.new()
                error("a page is missing")
            end
        end,
    })
    equal(#lines, 1)
    equal(lines[1], addon.L.startFailed)
    equal(game.runtime.releaseBlocked, true)
end)

-- The published package leaves out the files of the debug builds.
test("missing files: a version without the files of the debug builds starts", function()
    local lines, errors, game = start(
        "DebugLog.lua",
        "DebugRole.lua",
        "LiveCheckNetwork.lua",
        "LiveSurfaceChecks.lua",
        "LiveChecks.lua",
        "LiveCheckShare.lua",
        "ForeverProbe.lua",
        "DiagnosticsReport.lua",
        "DiagnosticsDualSpec.lua",
        "DiagnosticsEquipment.lua",
        "DiagnosticsBattlegrounds.lua"
    )
    equal(#lines, 0)
    equal(#errors, 0)
    assert(game.ui and game.runtime.releaseBlocked ~= true)
end)
