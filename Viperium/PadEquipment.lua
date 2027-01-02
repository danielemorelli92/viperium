local _, addon = ...
local L, Theme, Widgets, Parts = addon.L, addon.Theme, addon.Widgets, addon.PadParts

-- Equipaggiamento with the joystick: every slot in a grid on the left and, large
-- beside it, the comparison of the one where the choice stands. LT and RT go
-- through its choices. The board is that of the mouse (EquipmentBoard.lua), only
-- placed otherwise: the page reads the bags and the guild while it is open, and
-- two of them would do it twice. The window makes it larger.
local Equipment = {}
addon.PadEquipment = Equipment

local columns, cellWidth, between, barHeight = 6, 58, 18, 40

local function choices(board)
    local bar = Parts.names(board.scroll.content, board.core.platform, barHeight, function(index)
        local choice = board.shown[index]
        board.picked, board.pickedID = choice.link, choice.id
        board:render()
    end)
    bar.far = true
    bar:SetScale(1 / addon.GamepadStage.zoom)
    return bar
end

--- The joystick goes to the slot of the board at the next drawing.
function Equipment.begin(board)
    board.begins = board.staged
end

--- Follows the window on the whole screen and back; true when the board has to
--- be drawn again.
function Equipment.dress(board)
    local ui = addon.GamepadPage.ui
    local staged = ui ~= nil and ui.stage ~= nil
    if staged == (board.staged or false) then
        return board.begins == true
    end
    board.staged = staged
    if not board.choices then
        board.choices = choices(board)
        -- Back from another page, on the slot left there.
        board.frame:HookScript("OnShow", function()
            Equipment.begin(board)
        end)
    end
    board.choices:Hide()
    -- There the cross goes through the slots, which are in a grid.
    local strip = board.strip
    strip.turnSlots = strip.turnSlots or strip.turn
    strip.turn = not staged and strip.turnSlots or nil
    board.begins = staged
    return true
end

local function nameOf(choice)
    local cached = choice.entry.cached
    return cached and cached.name or Widgets.display(addon.GameNames.item(choice.result.item.name))
end

-- The choices of the slot: where the one shown stands between its neighbours.
local function placeChoices(board, left, width)
    local bar, names, at = board.choices, {}, 1
    for index, choice in ipairs(board.shown) do
        names[index] = { index, nameOf(choice) }
        at = choice == board.chosen and index or at
    end
    if bar:IsShown() ~= (#names > 1) then
        -- LT and RT have something to turn, or no longer.
        bar:SetShown(#names > 1)
        addon.GamepadPage.settling = true
    end
    if #names < 2 then
        return 0
    end
    bar:SetPoint("TOPLEFT", left * addon.GamepadStage.zoom, 0)
    bar:set(names, at, width * addon.GamepadStage.zoom)
    Theme.fitText(bar.now, L.padEquipment.place:format(at, #names), "padHead")
    return barHeight / addon.GamepadStage.zoom
end

--- Places the board in `width` of its own units.
function Equipment.arrange(board, width)
    local left = columns * cellWidth
    local height = board:arrangeStrip(left, columns)
    local ui = addon.GamepadPage.ui
    if board.begins and ui then
        -- The joystick stands on the slot that the page shows.
        board.begins = nil
        for _, cell in ipairs(board.cells) do
            if cell:IsShown() and cell.slot == board.slot then
                ui.frame.begin, addon.GamepadPage.settling = cell, true
            end
        end
    end
    for _, row in ipairs(board.options) do
        row:Hide()
    end
    board.filters:Hide()
    left = left + between
    local room = width - left
    local top = placeChoices(board, left, room)
    board.panel:ClearAllPoints()
    board.panel:SetPoint("TOPLEFT", left, -top)
    local own = board:arrangeChosen(room - 18)
    board.panel:SetSize(room, math.max(own, height - top))
    -- The cards under it are never cut by the end of the screen: when they do not
    -- fit their title alone closes it, and the cross goes down to them.
    local below, screen = math.max(height, top + own) + 16, board.scroll:GetHeight()
    if below + 32 < screen and below + 32 + board.cardHeight > screen then
        below = screen - 32
        board.panel:SetHeight(below - 16 - top)
    end
    board:arrangeDungeons(below, width)
end
