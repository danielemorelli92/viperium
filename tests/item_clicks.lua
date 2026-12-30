-- The clicks on the picture of an item: Shift puts its link in the open chat line,
-- Ctrl opens the dressing room, the others are of the page. That every page does so
-- is checked on its preview (Lint.items in tests/preview_lint.lua).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

local known, unknown = 11815, 11816
local whole = "|cffa335ee|Hitem:11815::::::::60|h[Mano della Giustizia]|h|r"

-- A game whose client has read `known` and holds a dressing room.
local function start()
    local said = { asked = {}, printed = {} }
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local env = game.env
            function env.IsModifiedClick(action)
                return said.held == action
            end
            function env.HandleModifiedItemClick(link)
                said.asked[#said.asked + 1] = link
                if said.held == "DRESSUP" then
                    env.DressUpFrame:Show()
                end
            end
            function env.InCombatLockdown()
                return said.fighting == true
            end
            function env.print(text)
                said.printed[#said.printed + 1] = text
            end
            env.C_Item = setmetatable({
                GetItemInfo = function(query)
                    if tostring(query):find(tostring(known), 1, true) then
                        return "Mano della Giustizia", whole
                    end
                end,
            }, { __index = env.C_Item })
            env.DressUpFrame = env.CreateFrame("Frame", nil, env.UIParent)
            env.DressUpFrame:Hide()
        end,
    })
    --- What the game was asked by a click made with `held`.
    function said.click(control, held)
        said.held, said.asked, said.printed = held, {}, {}
        control:Click()
        said.held = nil
        return said.asked[1]
    end
    return game, said
end

test("items: a click with Shift links the item, one with Ctrl tries it on", function()
    local game, said = start()
    local Theme, env = game.runtime.Theme, game.env
    local chosen = 0
    local row = Theme.tableRow(env.UIParent, function()
        chosen = chosen + 1
    end)
    local slot = Theme.itemSlot(row, 30)
    Theme.setItemSlot(slot, known)
    equal(said.click(slot, "CHATLINK"), whole)
    equal(said.click(slot, "DRESSUP"), whole)
    equal(#said.asked, 1)
    equal(chosen, 0)
    -- The dressing room comes in front of our window, until it is closed.
    equal(env.DressUpFrame:GetFrameStrata(), "FULLSCREEN")
    env.DressUpFrame:Hide()
    equal(env.DressUpFrame:GetFrameStrata(), "MEDIUM")
    said.click(slot, "DRESSUP")
    equal(env.DressUpFrame:GetFrameStrata(), "FULLSCREEN")
    env.DressUpFrame:Hide()
    -- The other clicks are of the row the picture stands on, when it is on.
    equal(said.click(slot), nil)
    equal(said.click(slot, "PICKUPACTION"), nil)
    equal(chosen, 2)
    row:SetEnabled(false)
    said.click(slot)
    equal(chosen, 2)
    -- A link that is already whole goes as it is.
    Theme.setItemSlot(slot, known, "|cffffffff|Hitem:11815:911|h[Mano]|h|r")
    equal(said.click(slot, "CHATLINK"), "|cffffffff|Hitem:11815:911|h[Mano]|h|r")
end)

test("items: a piece the client has not read yet is tried on, not linked", function()
    local game, said = start()
    local Theme, env = game.runtime.Theme, game.env
    local slot = Theme.itemSlot(env.UIParent, 30)
    Theme.setItemSlot(slot, unknown)
    equal(said.click(slot, "CHATLINK"), nil)
    equal(said.click(slot, "DRESSUP"), "item:11816")
    -- A closed dressing room does not open in a fight; an open one works.
    said.fighting = true
    equal(said.click(slot, "DRESSUP"), "item:11816")
    env.DressUpFrame:Hide()
    equal(said.click(slot, "DRESSUP"), nil)
    equal(#said.printed, 1)
    assert(said.printed[1]:find(game.runtime.L.why.combat, 1, true))
    equal(said.click(slot, "CHATLINK"), nil)
    equal(#said.printed, 0)
end)

test("items: the page keeps its own click, on buttons and on plain frames", function()
    local game, said = start()
    local Theme, Widgets, env = game.runtime.Theme, game.runtime.Widgets, game.env
    local opened = {}
    -- A row made with its click, one that gets it later and one without an item.
    local before = Theme.surface(env.UIParent, function(_, mouse)
        opened[#opened + 1] = mouse or "before"
    end)
    Widgets.itemIcon(before, 28, 4)
    Widgets.setItem(before, known)
    local later = Theme.itemSlot(env.UIParent, 28)
    Widgets.setItemClick(later, function(control)
        opened[#opened + 1] = control
    end)
    Widgets.setItem(later, known)
    equal(said.click(before, "CHATLINK"), whole)
    equal(said.click(later, "CHATLINK"), whole)
    equal(#opened, 0)
    said.click(before)
    said.click(later)
    equal(#opened, 2)
    equal(opened[2], later)
    Widgets.setItem(before, nil)
    equal(said.click(before, "CHATLINK"), nil)
    equal(#opened, 3)
    -- A line that is not a button.
    local line = env.CreateFrame("Frame", nil, env.UIParent)
    Widgets.itemIcon(line, 22, 0)
    Widgets.setItem(line, known)
    said.held, said.asked = "CHATLINK", {}
    line:GetScript("OnMouseUp")(line, "LeftButton")
    equal(said.asked[1], whole)
end)
