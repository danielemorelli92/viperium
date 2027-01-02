local addon, _, equal, test = ...
local Overlap = addon.ToolsOverlap

-- World of Tools as it starts on a character that never touched it.
local function client(change)
    local settings = {
        bagsScoreTip = true,
        journalBookAuto = true,
        professionBeside = true,
        professionLine = true,
        arrowTomTom = false,
    }
    local api = {
        WorldOfToolsAPI = { version = 1 },
        WorldOfToolsDB = settings,
        WorldOfToolsCharDB = {},
    }
    if change then
        change(api, settings)
    end
    local core = { platform = addon.Platform.new(api), settings = {}, character = "Player-1-1" }
    Overlap.attach(core)
    return core, settings, api
end

local function choices(core)
    local found = {}
    for _, row in ipairs(Overlap.list(core)) do
        found[#found + 1] = row.key .. "=" .. row.choice .. (row.changed and "*" or "")
    end
    return table.concat(found, " ")
end

test("without World of Tools there is nothing to choose", function()
    local core = client(function(api)
        api.WorldOfToolsAPI, api.WorldOfToolsDB = nil, nil
    end)
    equal(#Overlap.list(core), 0)
    equal(Overlap.choose(core, "gear", "viperium"), false)
    equal(Overlap.undo(core, "gear"), false)
    equal(Overlap.named(core), nil)
    equal(Overlap.setNamed(core, true), false)
    equal(Overlap.waiting(core), false)
    equal(next(core.settings), nil)
end)

test("one of the two is kept, and everything can go back as it was", function()
    local core, settings = client()
    equal(choices(core), "gear=both dungeon=both professions=worldOfTools")
    equal(Overlap.choose(core, "gear", "viperium"), true)
    equal(settings.bagsScoreTip, false)
    equal(core.settings.gainRows, true)
    equal(choices(core), "gear=viperium* dungeon=both professions=worldOfTools")
    equal(Overlap.choose(core, "gear", "worldOfTools"), true)
    equal(settings.bagsScoreTip, true)
    equal(core.settings.gainRows, false)
    equal(Overlap.undo(core, "gear"), true)
    equal(settings.bagsScoreTip, true)
    equal(core.settings.gainRows, nil)
    equal(settings.modules, nil)
    equal(Overlap.undo(core, "gear"), false)
    equal(Overlap.waiting(core), false)
    equal(Overlap.choose(core, "gear", "both"), false)
    equal(Overlap.choose(core, "other", "viperium"), false)
end)

test("a choice of the player made before the first press comes back too", function()
    local core, settings = client(function(_, settings)
        settings.professionLine = false
    end)
    core.settings.dungeonWalk = false
    equal(choices(core), "gear=both dungeon=worldOfTools professions=worldOfTools")
    Overlap.choose(core, "professions", "viperium")
    equal(settings.professionBeside, false)
    Overlap.choose(core, "professions", "worldOfTools")
    equal(settings.professionLine, true)
    Overlap.undo(core, "professions")
    equal(settings.professionBeside, true)
    equal(settings.professionLine, false)
    Overlap.choose(core, "dungeon", "viperium")
    equal(core.settings.dungeonWalk, true)
    Overlap.undo(core, "dungeon")
    equal(core.settings.dungeonWalk, false)
end)

test("the levelling guide shows only where it is on, and asks for a reload", function()
    local core, settings = client(function(_, settings)
        settings.modules = { journey = { enabled = true, kept = 1 } }
    end)
    equal(choices(core), "gear=both dungeon=both professions=worldOfTools levelling=worldOfTools")
    Overlap.choose(core, "levelling", "viperium")
    equal(settings.modules.journey.enabled, false)
    equal(settings.modules.journey.kept, 1)
    equal(Overlap.waiting(core), true)
    equal(choices(core), "gear=both dungeon=both professions=worldOfTools levelling=viperium*")
    Overlap.undo(core, "levelling")
    equal(settings.modules.journey.enabled, true)
    equal(Overlap.waiting(core), false)
end)

test("a tool turned off whole starts again when the player prefers it", function()
    local core, settings = client(function(_, settings)
        settings.modules = { gear = { enabled = false } }
    end)
    equal(choices(core), "gear=viperium dungeon=both professions=worldOfTools")
    Overlap.choose(core, "gear", "worldOfTools")
    equal(settings.modules.gear.enabled, true)
    equal(Overlap.waiting(core), true)
    Overlap.undo(core, "gear")
    equal(settings.modules.gear.enabled, false)
end)

test("the settings of a character are changed where that character has its own", function()
    local own = { bagsScoreTip = true, journalBookAuto = true, arrowTomTom = false }
    local core, settings = client(function(api)
        api.WorldOfToolsCharDB = { useChar = true, settings = own }
    end)
    -- Names this copy does not have take their row away.
    equal(choices(core), "gear=both dungeon=both")
    equal(Overlap.choose(core, "professions", "viperium"), false)
    Overlap.choose(core, "gear", "viperium")
    equal(own.bagsScoreTip, false)
    equal(settings.bagsScoreTip, true)
    equal(core.settings.toolsBefore["Player-1-1"].gear ~= nil, true)
end)

test("its arrow says the names of our places when the player asks, from a reload", function()
    local core, settings = client()
    equal(Overlap.named(core), false)
    equal(Overlap.setNamed(core, true), true)
    equal(settings.arrowTomTom, true)
    equal(Overlap.named(core), true)
    -- A loading screen does not forget how the session began.
    Overlap.attach(core)
    equal(Overlap.waiting(core), true)
    Overlap.setNamed(core, false)
    equal(Overlap.waiting(core), false)
    -- With TomTom itself, or with the arrow off, there is nothing to choose.
    core = client(function(api)
        api.C_AddOns = {
            IsAddOnLoaded = function(name)
                return name == "TomTom"
            end,
        }
    end)
    equal(Overlap.named(core), nil)
    core = client(function(_, theirs)
        theirs.modules = { navigation = { enabled = false } }
    end)
    equal(Overlap.named(core), nil)
    -- Another version, with other names.
    core = client(function(_, theirs)
        theirs.arrowTomTom, theirs.bagsScoreTip, theirs.journalBookAuto = nil, "yes", nil
    end)
    equal(Overlap.named(core), nil)
    equal(choices(core), "professions=worldOfTools")
end)

test("the panel beside the character, the roll and the bags go with the numbers on the items", function()
    local core, settings = client(function(_, settings)
        settings.bagsScoreRoll, settings.gearBisPanel = true, true
    end)
    equal(Overlap.opens(core, "gearBisPanel"), true)
    equal(Overlap.opens(core, "gearOther"), false)
    Overlap.choose(core, "gear", "viperium")
    equal(settings.bagsScoreRoll, false)
    equal(settings.gearBisPanel, false)
    equal(Overlap.opens(core, "gearBisPanel"), false)
    for _, name in ipairs({ "gainRows", "gearBeside", "rollHint", "bagMarks" }) do
        equal(core.settings[name], true, name)
    end
    Overlap.choose(core, "gear", "worldOfTools")
    equal(settings.gearBisPanel, true)
    equal(core.settings.gearBeside, false)
    Overlap.undo(core, "gear")
    equal(settings.bagsScoreRoll, true)
    equal(settings.gearBisPanel, true)
    for _, name in ipairs({ "gainRows", "gearBeside", "rollHint", "bagMarks" }) do
        equal(core.settings[name], nil, name)
    end
end)

test("a version without the panel has nothing written in its place", function()
    local core, settings = client()
    equal(Overlap.opens(core, "gearBisPanel"), false)
    Overlap.choose(core, "gear", "viperium")
    equal(settings.gearBisPanel, nil)
    equal(settings.bagsScoreRoll, nil)
end)
