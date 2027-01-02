local _, addon = ...
local L, Theme, Keys = addon.L, addon.Theme, addon.GamepadKeys
local colors = Theme.colors

-- What Viperium shows over the game with its window closed, for the joystick:
-- the loot to choose, a whisper, a notice, the campaign, Seguimi, Guidami. None
-- of them hears anything until the player asks for it with LT + View; then it
-- has the joystick, and the choice gives it back to the game.
--
-- A board is { frame, verb, pad, keep, size }: `verb` is there when it waits for
-- an answer, `pad` are the buttons with a meaning of their own, as { caption,
-- run, leaves } by button, the others work as in a page. With `keep` B only
-- gives the joystick back, because the board is there to stay.
local Boards = { step = 12 }
addon.GamepadBoards = Boards

local words = L.gamepadBoards

local function visible(frame)
    return type(frame) == "table" and frame.IsVisible and frame:IsVisible() and frame:GetRect() ~= nil
end

-- What each of them answers ---------------------------------------------------

-- On the same buttons as the roll of the client: A Need, X Greed, B Pass.
local function rollPad(roll)
    local parts, pad = roll.parts, {}
    for button, key in pairs({ PAD1 = "N", PAD3 = "G", PAD2 = "P" }) do
        local part = parts[key]
        if part and part:IsShown() then
            pad[button] = {
                addon.LootRollView.choiceName(key),
                function()
                    part:Click("LeftButton")
                end,
                leaves = true,
            }
        end
    end
    return pad.PAD1 and pad or nil
end

local function alertPad(alert)
    local card = alert.card
    local function press(control)
        return function()
            control:Click("LeftButton")
        end
    end
    local offer = alert:offering()
    local pad = {
        PAD2 = {
            words.later,
            function()
                if offer then
                    alert:refuse()
                else
                    alert:finish()
                end
            end,
            leaves = true,
        },
        PADRSHOULDER = offer and {
            L.groupAlertMute,
            function()
                alert:mute()
            end,
            leaves = true,
        } or nil,
        PAD4 = {
            alert.expanded and words.less or words.more,
            function()
                alert:expand(not alert.expanded)
            end,
        },
    }
    if alert.answerable then
        pad.PAD1 = {
            card.primary:GetText(),
            function()
                alert:accept()
            end,
            leaves = true,
        }
    end
    if card.second:IsShown() or card.second.label:GetText() and alert.person then
        pad.PAD3 = { L.groupsWhisper, press(card.second) }
    end
    if not pad.PAD1 then
        pad.PAD1 = { card.details:GetText(), press(card.details), leaves = true }
    end
    return pad
end

local function noticePad(ui, card)
    local pad = {
        PAD2 = {
            L.gamepadPage.close,
            function()
                ui:closeNotice(card)
            end,
            leaves = true,
        },
        PAD4 = {
            words.options,
            function()
                if ui.core.openNoticeOptions then
                    ui.core.openNoticeOptions()
                end
            end,
            leaves = true,
        },
    }
    if card.hint == L.noticeOpen then
        pad.PAD1 = {
            L.gamepadPage.open,
            function()
                card:Click("LeftButton")
            end,
            leaves = true,
        }
    end
    return pad
end

-- At the door of a raid with others: nothing is asked, it is only read.
local function elsewherePad(elsewhere)
    local function answer(see)
        return function()
            elsewhere:answer(see)
        end
    end
    local texts = L.raidElsewhere
    return {
        PAD1 = { texts.done, answer(), leaves = true },
        PAD2 = { texts.done, answer(), leaves = true },
        PAD3 = { texts.see, answer(true), leaves = true },
    }
end

-- Seguimi: the step before and the one after beside the other buttons.
local function walkPad(walk)
    local pad = {}
    -- Also in a low window, where their buttons are not shown; not on a folded one or a list.
    local able = walk.sized and walk.able or {}
    if able.back then
        pad.PADLSHOULDER = {
            words.before,
            function()
                walk:back()
            end,
        }
    end
    if able.skip then
        pad.PADRSHOULDER = {
            words.after,
            function()
                walk:skip()
            end,
        }
    end
    return pad
end

-- The arrow has no buttons of its own: with the mouse it goes with a right click.
local function pointerPad(pointer)
    return {
        PADRSHOULDER = {
            L.pointerClose,
            function()
                pointer:clear()
            end,
            leaves = true,
        },
    }
end

-- The faces of the roll that wait for a press of the player (LootRollView.lua).
local asks = { choose = true, lost = true, gone = true }

-- Which there are -------------------------------------------------------------

local function addLoot(desk, add)
    add(desk.roll.frame, {
        keep = true,
        verb = asks[desk.roll.face] and words.choose or nil,
        pad = function()
            return rollPad(desk.roll)
        end,
    })
    add(desk.picker.frame, { verb = words.choose })
    local master = desk.strip
    add(master, { keep = true, verb = master and master.button:IsShown() and words.answer or nil })
    add(desk.list.frame)
    add(desk.roll.strip)
end

local function addNotices(ui, add)
    local alert = ui.groupAlert
    if alert and alert:shown() then
        add(alert.card, {
            verb = words.answer,
            pad = function()
                return alertPad(alert)
            end,
        })
    end
    for _, card in ipairs(ui.toasts or {}) do
        if card ~= ui.whisperCard or not addon.WhisperWindow.waiting() then
            add(card, {
                verb = card.hint == L.noticeOpen and L.gamepadPage.open or nil,
                pad = function()
                    return noticePad(ui, card)
                end,
            })
        end
    end
end

local function addStanding(ui, add)
    local recruit, walk, group = ui.recruitHud, ui.dungeonWalk, ui.groupHud
    if recruit then
        local card = recruit.card
        add(
            card and card.frame,
            { keep = true, verb = words.answer, says = card and card.frame and card:says() or nil }
        )
        add(recruit.menu, { keep = true })
        add(recruit.shown)
    end
    add(ui.dungeonShare and ui.dungeonShare.card and ui.dungeonShare.card.frame)
    add(walk and walk.card, {
        keep = true,
        pad = function()
            return walkPad(walk)
        end,
    })
    add(ui.guidamiObjective)
    add(ui.pointer and ui.pointer.card, {
        keep = true,
        pad = function()
            return pointerPad(ui.pointer)
        end,
    })
    add(ui.gatheringMap and ui.gatheringMap.frame)
    add(ui.entrance and ui.entrance.card and ui.entrance.card.frame)
    local elsewhere = ui.raidElsewhere
    add(elsewhere and elsewhere.card, {
        verb = words.answer,
        pad = function()
            return elsewherePad(elsewhere)
        end,
    })
    add(ui.tourCard and ui.tourCard.frame, { keep = true })
    add(ui.groupQuick and ui.groupQuick.card, {})
    add(group and group.card)
    add(ui.raceHud and ui.raceHud.card)
end

-- The rehearsal of Diagnostica that runs, whose boards are of its own.
local function played(ui)
    local view = ui.diagnostics and ui.diagnostics.rehearsals
    local stage = view and view.rehearsal
    return stage and stage.case and stage or nil
end

--- The boards on screen, the most urgent first.
function Boards.list(ui)
    local list, stage = {}, played(ui)
    local function add(frame, board)
        if visible(frame) then
            board = board or { keep = true }
            board.frame = frame
            list[#list + 1] = board
        end
    end
    if ui.lootDesk then
        addLoot(ui.lootDesk, add)
    end
    if stage then
        addLoot(stage.ui.lootDesk, add)
    end
    local message = addon.WhisperWindow.frame
    if visible(message) then
        add(message, { verb = words.answer })
    elseif addon.WhisperWindow.waiting() then
        list[#list + 1] = { whisper = true, verb = words.answer, frame = ui.whisperCard }
    end
    addNotices(ui, add)
    addStanding(ui, add)
    if stage then
        addNotices(stage.ui, add)
        addStanding(stage.ui, add)
        add(stage.window, { keep = true, verb = words.choose })
        add(stage.strip, { keep = true, verb = words.choose })
    end
    return list
end

--- The one that LT + View gives the joystick to: what waits for an answer, else
--- what stands on the screen when the window is closed.
function Boards.first(ui)
    local list = Boards.list(ui)
    for _, board in ipairs(list) do
        if board.verb then
            return board
        end
    end
    return not ui:onScreen() and list[1] or nil
end

-- The joystick on a board -------------------------------------------------------

-- The buttons of a board that stays can also move it: nobody else can without
-- a mouse.
local function withMove(board)
    return function()
        local pad = board.pad and board.pad() or not board.pad and {} or nil
        if board.keep and board.frame.nudge and not (pad and pad.PAD4) then
            pad = pad or {}
            pad.PAD4 = {
                words.move,
                function()
                    addon.GamepadPage.moving = true
                end,
            }
        end
        return pad and next(pad) and pad or nil
    end
end

--- What GamepadPage.lua takes in place of the window.
function Boards.host(ui, board)
    local frame = board.frame
    -- Its time does not run while the player reads it.
    frame.held = true
    return {
        core = ui.core,
        frame = frame,
        board = board,
        keep = board.keep,
        pad = withMove(board),
        crumbs = {},
        onScreen = function()
            return frame:IsVisible()
        end,
        toggle = function()
            local close = addon.GamepadPage.found.back.close
            if board.keep then
                addon.GamepadWheel.leave()
            elseif close then
                close:Click("LeftButton")
            else
                frame:Hide()
            end
        end,
        left = function()
            frame.held = nil
        end,
        beside = function(x, y)
            return Boards.beside(ui, frame, x, y)
        end,
    }
end

--- Gives the joystick to a board. Returns whether it has it.
function Boards.take(ui, board)
    local wheel = addon.GamepadWheel
    if board.whisper then
        if ui.whisperCard then
            ui:closeNotice(ui.whisperCard)
        end
        if not addon.WhisperWindow.answer() then
            return false
        end
        board = { frame = addon.WhisperWindow.frame }
    end
    wheel.take(nil, Boards.host(ui, board))
    return wheel.mode == "page"
end

--- Opens the quick panel of the group search and gives it the joystick, which
--- starts from what is already chosen.
function Boards.search(ui)
    local quick = ui.groupQuick
    if not quick or not quick:open() then
        return false
    end
    quick.card.begin = quick:chosenRow()
    return Boards.take(ui, { frame = quick.card })
end

--- The board next to one, towards (x, y): the cross goes there from the last
--- thing of the first.
function Boards.beside(ui, from, x, y)
    local stops, own = {}, nil
    for _, board in ipairs(Boards.list(ui)) do
        if board.frame then
            local stop =
                { control = board.frame, place = addon.GamepadStops.place(board.frame), board = board }
            own = board.frame == from and stop or own
            stops[#stops + 1] = stop
        end
    end
    local next = own and addon.GamepadStops.next(stops, own, x, y)
    if next then
        Boards.take(ui, next.board)
    end
    return next ~= nil
end

-- The line that says how to answer -----------------------------------------------

local function build()
    local sign = CreateFrame("Frame", nil, UIParent)
    sign:SetFrameStrata("FULLSCREEN")
    sign:SetHeight(32)
    sign:SetClampedToScreen(true)
    Theme.raise(sign, colors.window)
    sign.icons = {}
    for index = 1, 2 do
        sign.icons[index] = sign:CreateTexture(nil, "ARTWORK")
        sign.icons[index]:SetSize(22, 22)
        sign.icons[index]:SetPoint("LEFT", 10 + (index - 1) * 36, 0)
    end
    sign.plus = Theme.text(sign, "body", colors.secondary)
    sign.plus:SetText("+")
    sign.plus:SetPoint("LEFT", 35, 0)
    sign.text = Theme.text(sign, "body", colors.text)
    sign.text:SetWordWrap(false)
    sign:Hide()
    return sign
end

--- Each half second: under what waits for an answer, how to give it. With the
--- two keys taken by something else it is both sticks held down.
function Boards.tick(ui, listening, keys)
    listening = listening and not ui.core.platform:inCombat()
    if listening then
        -- One that came in a fight, or behind another.
        Boards.whispered(ui)
    end
    local board = listening and Boards.first(ui)
    board = board and board.verb and visible(board.frame) and board or nil
    if not board then
        if Boards.sign then
            Boards.sign:Hide()
        end
        return
    end
    local sign = Boards.sign or build()
    Boards.sign = sign
    for index, button in ipairs({ addon.GamepadWheel.chord("take") }) do
        sign.icons[index]:SetShown(keys)
        sign.icons[index]:SetAtlas(Keys.atlas(ui.core.platform, button))
    end
    sign.plus:SetShown(keys)
    Theme.setText(sign.text, keys and board.verb or words.sticks:format(board.verb))
    sign.text:SetPoint("LEFT", keys and 76 or 12, 0)
    sign:SetWidth(math.ceil(Theme.textWidth(sign.text, 7)) + (keys and 90 or 24))
    sign:ClearAllPoints()
    -- The notices stand in a column: beside them it covers none.
    if board.frame.present then
        sign:SetPoint("LEFT", board.frame, "RIGHT", 8, 0)
    else
        sign:SetPoint("TOP", board.frame, "BOTTOM", 0, -8)
    end
    sign:Show()
end

--- A whisper arrived: a notice with who wrote and how to answer, once, outside
--- of a fight. The chat shows the whisper as always.
function Boards.whispered(ui)
    local wait = addon.GamepadWheel.active and addon.WhisperWindow.waiting()
    if not wait or wait.told or ui.core.platform:inCombat() then
        return
    end
    local shown = visible(ui.whisperCard) and ui.whisperCard
    local card = shown or ui:noticeSlot({ key = "whisper" })
    if not card then
        return
    end
    if shown and ui.whispered then
        -- The one before goes back behind this.
        ui.whispered.told = nil
    end
    ui.whisperCard, ui.whispered, card.notice = card, wait, nil
    wait.told = true
    card:present({
        kicker = words.whisper,
        title = addon.Widgets.display(wait.name:match("^[^%-]+") or wait.name),
        detail = addon.Widgets.display(wait.text),
        icon = "members",
        accent = colors.goldTitle,
        seconds = 20,
    })
end
