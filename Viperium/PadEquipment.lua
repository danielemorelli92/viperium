local _, addon = ...
local L, Theme, Widgets, Parts = addon.L, addon.Theme, addon.Widgets, addon.PadParts

-- Equipaggiamento with the joystick: every slot in a grid on the left and, large
-- beside it, the comparison of the one where the choice stands. LT and RT go
-- through its choices. The board is that of the mouse (EquipmentBoard.lua), with
-- larger units and placed otherwise: the page reads the bags and the guild while
-- it is open, and two of them would do it twice.
local Equipment = { zoom = 1.35 }
addon.PadEquipment = Equipment

local columns, cellWidth, between, barHeight = 6, 58, 18, 40

local function choices(board)
    local bar = Parts.names(board.scroll.content, board.core.platform, barHeight, function(index)
        local choice = board.shown[index]
        board.picked, board.pickedID = choice.link, choice.id
        board:render()
    end)
    bar.far = true
    bar:SetScale(1 / Equipment.zoom)
    return bar
end

--- Follows the window on the whole screen and back; true when it changed.
function Equipment.dress(board)
    local ui = addon.GamepadPage.ui
    local staged = ui ~= nil and ui.stage ~= nil
    if staged == (board.staged or false) then
        return false
    end
    board.staged = staged
    board.frame:SetScale(staged and Equipment.zoom or 1)
    board.choices = board.choices or choices(board)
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
    bar:SetShown(#names > 1)
    if #names < 2 then
        return 0
    end
    bar:SetPoint("TOPLEFT", left * Equipment.zoom, 0)
    bar:set(names, at, width * Equipment.zoom)
    Theme.fitText(bar.now, L.padEquipment.place:format(at, #names), "padHead")
    return barHeight / Equipment.zoom
end

--- Places the board in `width` of its own units.
function Equipment.arrange(board, width)
    local left = columns * cellWidth
    local height = board:arrangeStrip(left, columns)
    if board.begins then
        -- The joystick starts on the slot that the page opened.
        board.begins = nil
        for _, cell in ipairs(board.cells) do
            if cell.slot == board.slot then
                addon.GamepadPage.ui.frame.begin = cell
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
    board:arrangeDungeons(math.max(height, top + own) + 16, width)
end
