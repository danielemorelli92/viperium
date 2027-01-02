-- The arrow on the pieces of the bags to put on (BagMarks), and the weights given to
-- the bags of World of Tools (ToolsWeights).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- Lets time pass with a frame for each half second: what the windows do in their
-- OnUpdate is done as in the game.
local function pass(game, seconds)
    for _ = 1, seconds * 2 do
        game.tick(0.5)
    end
end

-- The bag of the game, one window for all, with a button for each item in the bags.
local function start(change)
    local bag
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local client, env = game.client, game.env
            bag = client.new("Frame", env.UIParent, { _name = "ContainerFrameCombinedBags" })
            bag:SetSize(300, 300)
            bag:SetPoint("BOTTOMRIGHT")
            bag:Hide()
            bag.places = {}
            function bag.EnumerateValidItems()
                return ipairs(bag.places)
            end
            function bag.UpdateItems() end
            env.ContainerFrameCombinedBags = bag
            function env.hooksecurefunc(owner, name, after)
                if type(owner) ~= "table" then
                    return
                end
                local before = owner[name]
                owner[name] = function(...)
                    before(...)
                    after(...)
                end
            end
            if change then
                change(env, game)
            end
        end,
    })
    local container = game.env.C_Container
    for index = 0, 4 do
        for slot = 1, container.GetContainerNumSlots(index) or 0 do
            local button = game.client.new("Button", bag, {})
            button:SetSize(37, 37)
            button:SetPoint("TOPLEFT", 40 * (slot % 7), -40 * math.floor(slot / 7))
            function button.GetBagID()
                return index
            end
            function button.GetID()
                return slot
            end
            bag.places[#bag.places + 1] = button
        end
    end
    local function open()
        bag:Show()
        bag:UpdateItems()
        pass(game, 3)
    end
    local function marked()
        local list = {}
        for _, mark in ipairs(game.ui.bagMarks.marks) do
            if mark:IsVisible() then
                local button = mark:GetParent()
                list[container.GetContainerItemID(button:GetBagID(), button:GetID())] = true
            end
        end
        return list
    end
    return game, bag, open, marked
end

test("one arrow for each place, on the piece of Equipaggiamento", function()
    local game, bag, open, marked = start()
    open()
    local count, ready = 0, game.runtime.OwnedGear.toWear(game.core)
    local found = marked()
    for _, row in ipairs(ready) do
        assert(found[row.item.id], "an arrow on " .. row.item.id)
        count = count + 1
    end
    equal(addon.count(found), count)
    assert(count > 0)
    game.core.settings.bagMarks = false
    bag:UpdateItems()
    pass(game, 1)
    equal(addon.count(marked()), 0)
    bag:Hide()
    pass(game, 3)
    equal(game.ui.bagMarks.clock:IsShown(), false, "nothing runs with the bags closed")
end)

test("the arrows follow their pieces in a fight, without reading again", function()
    local game, bag, open, marked = start()
    open()
    local before = addon.count(marked())
    game.core.platform.inCombat = function()
        return true
    end
    game.core.upgrades:bagChanged()
    local read = false
    game.ui.bagMarks.read = function()
        read = true
        return {}
    end
    table.remove(bag.places, 1)
    bag:UpdateItems()
    pass(game, 2)
    equal(read, false)
    assert(addon.count(marked()) <= before)
end)

test("the weights are written as World of Tools reads them", function()
    local list, role = addon.ToolsWeights.of({
        scale = "physical",
        weights = { strength = 2, agility = 1.5, attackPower = 1, weaponDps = 6.12345, crit = 1.9, hit = 2 },
        percentWeights = { crit = 26.6, hit = 20 },
        ratingFactors = {},
    })
    equal(role, "melee_str")
    equal(list.str, 2)
    equal(list.dps, 6.123)
    equal(list.crit, 26.6)
    equal(list.hit, 20)
    equal(list.heal, nil)
    list, role = addon.ToolsWeights.of({
        scale = "HEALER",
        role = "HEALER",
        weights = { spellPower = 1, healing = 0.9, intellect = 0.5, mana = 2, crit = 0.7 },
        percentWeights = { crit = 9.8 },
    })
    equal(role, "healer")
    equal(list.heal, 0.9)
    equal(list.sdmg, nil, "Spell Power counts once")
    equal(list.spellcrit, 9.8)
    equal(list.crit, nil)
    equal(list.mp5, 2)
    equal(addon.ToolsWeights.of(nil), nil)
end)

test("Backpack+ follows our weights after the choice, and the old ones after the way back", function()
    local game = start(function(env)
        env.WorldOfToolsAPI = { version = 1 }
        env.WorldOfToolsDB = {
            bagsScoreTip = true,
            bagsScales = { Mia = { id = "mine", w = { str = 1 }, base = "melee_str" } },
        }
        env.WorldOfToolsCharDB = { bagsScaleId = "mine" }
    end)
    local Overlap, core, env = game.runtime.ToolsOverlap, game.core, game.env
    local theirs, own = env.WorldOfToolsDB, env.WorldOfToolsCharDB
    pass(game, 2)
    equal(Overlap.choose(core, "gear", "viperium"), true)
    local id = own.bagsScaleId
    assert(id ~= "mine")
    local ours
    for name, entry in pairs(theirs.bagsScales) do
        ours = entry.id == id and { name = name, entry = entry } or ours
    end
    assert(ours.name:find("^Viperium"))
    assert(ours.entry.w.str > 0)
    equal(theirs.bagsScales.Mia.w.str, 1, "the player's own scale is not touched")
    equal(Overlap.waiting(core), true, "it counts from the next /reload")
    equal(Overlap.undo(core, "gear"), true)
    equal(own.bagsScaleId, "mine")
    equal(theirs.bagsScales[ours.name], nil)
    equal(Overlap.waiting(core), false)
    -- Another scale chosen by hand meanwhile is the player's.
    Overlap.choose(core, "gear", "viperium")
    own.bagsScaleId = "mine"
    Overlap.weigh(core)
    equal(own.bagsScaleId, "mine")
end)
