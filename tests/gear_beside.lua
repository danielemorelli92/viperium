-- The panel beside the character window (GearBeside, GearBesideView).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- Lets time pass with a frame for each half second: what the windows do in their
-- OnUpdate is done as in the game.
local function pass(game, seconds)
    for _ = 1, seconds * 2 do
        game.tick(0.5)
    end
end

-- A client with its character window, closed.
local function start(change)
    local window, sheet
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local client, env = game.client, game.env
            window = client.new("Frame", env.UIParent, { _name = "CharacterFrame" })
            window:SetSize(398, 484)
            window:SetPoint("TOPLEFT", 16, -116)
            window:Hide()
            sheet = client.new("Frame", window, { _name = "PaperDollFrame" })
            sheet:SetAllPoints()
            env.CharacterFrame, env.PaperDollFrame = window, sheet
            if change then
                change(env, game)
            end
        end,
    })
    return game, game.ui.gearBeside, window, sheet
end

-- The player as one who plays the Fury at the last level.
local function fury(game)
    local core = game.core
    local me = core.roster.members[core.character]
    me.level = 60
    core.platform.api.UnitLevel = function()
        return 60
    end
    core.upgrades.chosenProfile =
        { owner = core.character, classID = me.classID, key = "model:warriorFury", name = "Fury" }
    core.upgrades:dirty(true)
end

test("the panel opens and closes with the sheet of the character", function()
    local game, beside, window, sheet = start()
    equal(beside.panel, nil)
    window:Show()
    pass(game, 2)
    assert(beside.panel:IsVisible(), "it opens with the window")
    equal(beside.tab:IsShown(), false)
    sheet:Hide()
    equal(beside.panel:IsShown(), false, "another page of the window")
    sheet:Show()
    equal(beside.panel:IsShown(), true)
    window:Hide()
    equal(beside.panel:IsShown(), false)
    -- Closed, it stays closed until its button is pressed.
    window:Show()
    game.press(beside.panel.close)
    equal(beside.panel:IsShown(), false)
    window:Hide()
    window:Show()
    equal(beside.panel:IsShown(), false)
    game.press(beside.tab)
    equal(beside.panel:IsShown(), true)
    equal(beside.tab:IsShown(), false)
    game.core.settings.gearBeside = false
    beside:follow()
    equal(beside.panel:IsShown(), false)
    equal(beside.tab:IsShown(), false, "off in Opzioni: not even its button")
end)

test("what is in the bags is put on from the panel, in its place", function()
    local game, beside, window = start()
    local asked = {}
    game.core.platform.canWear = function()
        return true
    end
    game.core.platform.wear = function(_, piece, slot)
        asked[#asked + 1] = { piece, slot }
        return true
    end
    window:Show()
    pass(game, 4)
    local row = beside.rows[1]
    local data = row.data
    equal(data.held, "bags")
    local ready = game.runtime.OwnedGear.toWear(game.core)
    local found
    for _, piece in ipairs(ready) do
        found = found or piece.item.id == data.id and piece
    end
    equal(found.slot, data.slot)
    equal(found.result.gainPercent, data.percent)
    game.press(row.wear)
    equal(asked[1][1], data.link)
    equal(asked[1][2], data.slot)
    equal(row.wear:IsEnabled(), false, "just asked")
    pass(game, 4)
    equal(row.text:GetText(), addon.L.beside.notWorn, "the game did not put it on")
    game.press(row.wear)
    equal(asked[2][1], data.id, "the second time by its number")
    game.core.platform.inCombat = function()
        return true
    end
    pass(game, 1)
    equal(row.wear:IsEnabled(), false, "not in a fight")
end)

test("the numbers are those of Percorso BIS and of Equipaggiamento", function()
    local game, beside, window = start()
    fury(game)
    window:Show()
    game.wait(function()
        return beside.state and beside.state.percent and not beside.state.pending
    end, 60)
    local state, files = beside.state, game.runtime
    local known = files.Squads.of(game.core):fitOf("warriorFury", game.world.now)
    equal(state.percent, known.fit.percent)
    equal(beside.panel.percent:GetText(), known.fit.percent .. "%")
    local road = files.BisRoad.new(game.core, "warriorFury"):read()
    equal(state.done, road.goals.pre.done)
    equal(state.total, road.goals.pre.total)
    local best = 0
    for _, slot in ipairs(state.slots) do
        best = best + (slot.tone == "best" and 1 or 0)
    end
    equal(best, state.done, "as many green places as the count says")
    local gaps = {}
    for _, gap in ipairs(known.fit.gaps) do
        gaps[gap.id] = gap.percent
    end
    assert(#state.next > 0 and #state.next <= files.GearBeside.limit)
    for index, row in ipairs(state.next) do
        equal(row.percent, gaps[row.id])
        assert(row.place ~= "", "where it is got")
        assert(index == 1 or state.next[index - 1].rank <= row.rank, "the easiest first")
    end
end)

test("a piece of the bank is said and has no button", function()
    local game, beside, window = start()
    window:Show()
    pass(game, 4)
    beside.state = {
        slots = {},
        next = {},
        wear = { { slot = "BackSlot", id = 50, held = "bank", percent = 2 } },
    }
    beside.look = function() end
    beside:render()
    equal(beside.rows[1].wear:IsShown(), false)
    equal(beside.rows[1].text:GetText(), "In banca · +2%")
    equal(beside.rows[2] and beside.rows[2]:IsShown() or false, false)
end)

test("the panel of Gear+ stays alone until the player keeps one", function()
    local game, beside, window = start(function(env)
        env.WorldOfToolsAPI = { version = 1 }
        env.WorldOfToolsDB = { bagsScoreTip = true, bagsScoreRoll = true, gearBisPanel = true }
        env.WorldOfToolsCharDB = {}
    end)
    local theirs = game.env.WorldOfToolsDB
    window:Show()
    equal(beside.panel, nil)
    game.press(beside.tab)
    equal(beside.panel:IsShown(), true)
    pass(game, 2)
    game.press(beside.panel.keep)
    equal(theirs.gearBisPanel, false)
    equal(theirs.bagsScoreTip, false)
    equal(beside.panel.theirs:GetText(), addon.L.beside.kept)
    window:Hide()
    window:Show()
    equal(beside.panel:IsShown(), true)
    equal(beside.panel.theirs:IsShown(), false)
    -- And back, from Opzioni.
    equal(game.runtime.ToolsOverlap.undo(game.core, "gear"), true)
    equal(theirs.gearBisPanel, true)
    equal(game.core.settings.gearBeside, nil)
end)

test("with the joystick nothing stands beside the client's window", function()
    local game, beside, window = start()
    game.runtime.GameWindows.gamepad = function()
        return true
    end
    window:Show()
    equal(beside.panel, nil)
    equal(beside.tab, nil)
end)
