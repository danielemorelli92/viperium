-- The line under the window of a loot roll (RollHint).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- Lets time pass with a frame for each half second: what the windows do in their
-- OnUpdate is done as in the game.
local function pass(game, seconds)
    for _ = 1, seconds * 2 do
        game.tick(0.5)
    end
end

local function start()
    local windows, links = {}, {}
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local client, env = game.client, game.env
            for index = 1, 4 do
                local window = client.new("Frame", env.UIParent, { _name = "GroupLootFrame" .. index })
                window:SetSize(277, 67)
                window:SetPoint("BOTTOM", 0, 100 * index)
                window:Hide()
                windows[index], env["GroupLootFrame" .. index] = window, window
            end
            function env.GetLootRollItemLink(id)
                return links[id]
            end
        end,
    })
    local function roll(index, link)
        local id = #links + 1
        links[id], windows[index].rollID = link, id
        windows[index]:Show()
        pass(game, 2)
        return game.ui.rollHint.boxes[index]
    end
    return game, roll, windows
end

local function linkOf(game, id)
    return (select(2, game.env.C_Item.GetItemInfo(id)))
end

-- A piece of the dungeons that the tooltip judges so.
local function piece(game, tone)
    local files = game.runtime
    for key in pairs(files.DungeonData.instances) do
        for _, id in ipairs(files.DungeonCatalogue.equipment(key) or {}) do
            local entry = game.ui.wishCapture.gains:read(linkOf(game, id), id)
            if
                entry
                and entry.text
                and entry.tone == tone
                and files.LootFit.usable(game.core.platform, id, 1)
                and not files.ItemSteps.owned(game.core, id)
            then
                return id, entry
            end
        end
    end
end

test("the line says what the tooltip says, and goes with its window", function()
    local game, roll, windows = start()
    game.env.C_Item.GetItemCount = function()
        return 0
    end
    local id, entry = piece(game, "gain")
    local box = roll(1, linkOf(game, id))
    assert(box:IsShown())
    equal(box.you:GetText(), "Per te " .. entry.text)
    local worse = piece(game, "less")
    equal(roll(2, linkOf(game, worse)).you:GetText(), addon.L.rollHint.less)
    windows[1]:Hide()
    equal(box:IsShown(), false)
    equal(game.ui.rollHint.boxes[2]:IsShown(), true)
    windows[2]:Hide()
    equal(game.ui.rollHint.clock:IsShown(), false, "nothing runs without a roll")
end)

test("who of the guild in the group gains more is named", function()
    local game, _ = start()
    local files, core, hint = game.runtime, game.core, game.ui.rollHint
    local id, entry = piece(game, "gain")
    local link, other = linkOf(game, id), core.roster.namedMembers[2]
    files.LootGroup.members = function()
        return { { guid = core.character }, { guid = other.guid }, { guid = "Player-9-00000009" } }
    end
    local gain = 5.4
    core.upgrades.loadout = function(_, member)
        return member.guid == other.guid and { equipment = {}, context = {} } or nil
    end
    core.upgrades.measure = function()
        return { delta = 1, gainPercent = gain, item = {} }
    end
    files.LootFit.usable = function()
        return true
    end
    hint.gains = {
        read = function()
            return entry
        end,
    }
    gain = entry.percent + 1
    local line = hint:read(link)
    equal(line.group, "A " .. addon.Widgets.memberName(other) .. " serve di più")
    equal(line.gain, addon.ComparisonPresentation.percent(gain))
    gain = entry.percent - 0.1
    line = hint:read(link)
    equal(line.group, addon.L.rollHint.nobody)
    equal(line.gain, nil)
end)

test("nothing for what is not worn, when it is off and with the joystick", function()
    local game, roll = start()
    local id = piece(game, "gain")
    game.core.settings.rollHint = false
    equal(roll(1, linkOf(game, id)), nil)
    game.core.settings.rollHint = nil
    game.runtime.GameWindows.gamepad = function()
        return true
    end
    equal(roll(2, linkOf(game, id)), nil)
    equal(next(game.ui.rollHint.open), nil)
end)

test("a fight keeps the answer until it is over", function()
    local game, roll = start()
    local id = piece(game, "gain")
    local fighting = true
    game.core.platform.inCombat = function()
        return fighting
    end
    equal(roll(1, linkOf(game, id)), nil)
    fighting = false
    pass(game, 2)
    equal(game.ui.rollHint.boxes[1]:IsShown(), true)
end)
