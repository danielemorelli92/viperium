local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- Starts the game with these `options` and gives what the player reads in the
-- chat, the errors of the client and the game.
local function start(options)
    local lines, errors = {}, {}
    function options.before(game)
        function game.env.print(text)
            lines[#lines + 1] = text
        end
        function game.env.geterrorhandler()
            return function(message)
                errors[#errors + 1] = message
            end
        end
    end
    local game = Game.start(addon, World, options)
    game.fire("PLAYER_ENTERING_WORLD")
    return lines, errors, game
end

test("missing files: the start says once to open the game again, without errors", function()
    -- What the first tick needs, what only the loot of a raid does and a page.
    for _, file in ipairs({ "Core.lua", "LootNight.lua", "GuildGearView.lua" }) do
        local lines, errors, game = start({ missing = { [file] = true } })
        equal(#lines, 1)
        equal(lines[1], addon.L.updateNeedsRestart)
        equal(#errors, 0)
        equal(game.ui, nil)
    end
end)

test("missing files: those of ViperiumDB count as the others", function()
    local run = assert(loadfile("Viperium/Database.lua"))
    -- Two of its files did not run; two of Viperium come after this one.
    setfenv(run, { _G = { ViperiumData = { databaseVersion = "1", files = 2 } }, pairs = pairs })
    local runtime = { version = "1", files = 2 }
    run("Viperium", runtime)
    equal(runtime.files, 4)
    equal(runtime.databaseMissing, nil)
end)

test("missing files: a start that fails for another reason says so and stays off", function()
    local lines, _, game = start({
        missing = {},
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
    local without = {}
    for name in
        ([[ DebugLog DebugRole LiveCheckNetwork LiveSurfaceChecks LiveChecks LiveCheckShare ForeverProbe
            DiagnosticsReport DiagnosticsDualSpec DiagnosticsEquipment DiagnosticsBattlegrounds ]]):gmatch(
            "%a+"
        )
    do
        without[name .. ".lua"] = true
    end
    local lines, errors, game = start({ without = without })
    equal(#lines, 0)
    equal(#errors, 0)
    assert(game.ui and game.runtime.releaseBlocked ~= true)
end)
