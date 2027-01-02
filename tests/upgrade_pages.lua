-- The pages Equipaggiamento and Obiettivi in the whole addon: the real window
-- in the guild of the previews (tests/game.lua), driven as a player and the
-- events of the game do. The addon starts once; every test opens the page
-- again.
local addon, World, equal, test = ...

local client, world, env, runtime, ui, core, views
local fire, tick
local L, view

local function settled()
    return (view.pending or 0) == 0 and view.inventory ~= nil and not view.inventory.worker
end

-- Until the reading of the character is over and its list is on screen.
local function settle()
    for _ = 1, 80 do
        tick(1)
        if settled() then
            break
        end
    end
    assert(settled(), "the reading never ends")
    tick(1)
end

-- The character with its talents and gear read, as after a login in the game:
-- the fixture has neither, and its comparisons would all be incomplete.
local function commitBuild()
    local profiles, at = core.profiles, core.platform:serverTime()
    local profile = profiles:localProfile(core.character)
    profile.combat = profile.combat or { role = "DAMAGER" }
    profile.combat.observedAt = at
    profile.talents = { values = { { spellID = 12294, rank = 1, entryID = 12294 } }, observedAt = at }
    profiles.buildSnapshot = { talents = profile.talents, combat = profile.combat }
    profiles.buildStatus, profiles.buildTransition = "committed", nil
    profiles.equipmentComparisonPending = nil
    local service = core.upgrades
    for _, name in ipairs({ "measure", "measureBoth" }) do
        local original = service[name]
        service[name] = function(...)
            local result, reason, candidate = original(...)
            if type(result) == "table" and result.item then
                result.dataConfidence, result.partial, result.deltaPartial = "observed", nil, nil
                result.contractVersion = result.contractVersion or 1
            end
            return result, reason, candidate
        end
    end
end

local function boot()
    local game = assert(loadfile("tests/game.lua"))().start(addon, World, { guild = true })
    client, world, env, runtime = game.client, game.world, game.env, game.runtime
    ui, core, views = game.ui, game.core, game.views()
    fire, tick, L = game.fire, game.tick, runtime.L
    commitBuild()
end

-- Opens the page anew, on the worn pieces, with the list of the character. A
-- reading still good is handed on, so that only the first test waits for it.
local function open(width, height)
    if not views then
        boot()
    end
    client.errors = {}
    ui:show()
    ui.preferredWidth, ui.preferredHeight = width or 1120, height or 720
    ui:applyWindowBounds()
    local reading = view and view.inventory
    views["progressione-equipaggiamento"].open()
    view = ui.upgrades
    view.inventory, view.lastRevision = reading, nil
    settle()
    assert(view:onBoard() and view.boardModel)
end

local function noErrors()
    equal(client.errors[1], nil)
end

local function visible(region)
    return region ~= nil and region:IsVisible()
end

-- What the long list has on screen: its table, its switches, its rows.
local function listOnScreen()
    local shown = visible(view.table) or visible(view.groupingBar) or visible(view.chips)
    for _, row in ipairs(view.rows) do
        shown = shown or visible(row.control) or visible(row.band) or visible(row.action)
    end
    return shown
end

-- The choices of the first look, over every slot.
local function choices()
    local count = 0
    for _, row in ipairs(view.boardModel.slots) do
        count = count + #row.choices
    end
    return count
end

-- Presses an entry of a dropdown menu.
local function choose(menu, data)
    for _, entry in ipairs(menu:menuEntries()) do
        if entry.kind == "radio" and entry.data == data then
            entry.callback(data)
            client.settle()
            return
        end
    end
    error("not in the menu: " .. tostring(data))
end

local function wheel(notches)
    view.table._scripts.OnMouseWheel(view.table, -notches)
end

local function press(button)
    button._scripts.OnClick(button)
    client.settle()
end

-- Puts a piece on in place of the worn one, which it returns.
local function wear(slot, piece)
    local profile, at = core.profiles:localProfile(core.character), core.platform:serverTime()
    local old = profile.equipment[slot]
    profile.equipment = runtime.copy(profile.equipment)
    profile.equipment[slot] = piece
            and { id = piece.id, link = piece.link, observedAt = at, linkObservedAt = at }
        or nil
    core.upgrades:dirty(true)
    return old
end

-- The choice of the first look for an item, over every slot.
local function choiceOf(id)
    for _, row in ipairs(view.boardModel.slots) do
        for _, choice in ipairs(row.all) do
            if choice.id == id then
                return choice
            end
        end
    end
end

-- The first test: the page has just been made.
test("equipment pages: the rows of the lists are made when they are first shown", function()
    open()
    equal(#view.rows, 0)
    view:showLists()
    tick(1)
    equal(#view.rows, view.maxRows)
    assert(listOnScreen())
    local row = view.rows[1]
    view:showBoard()
    assert(not listOnScreen())
    view:showLists()
    equal(view.rows[1], row)
    equal(#view.rows, view.maxRows)
    noErrors()
end)

test("equipment pages: the source chosen in the lists does not empty the first look", function()
    open()
    local before = choices()
    assert(before > 40, before)
    view:showLists()
    choose(view.pilotSourceMenu, "reputation")
    local listed = view.scrollRows
    view:showBoard()
    tick(1)
    equal(choices(), before)
    -- A list read again with the choice still on is kept whole for the login.
    local record = core.private:record()
    record.upgradeSnapshot = nil
    core.upgrades:dirty(true)
    settle()
    equal(view.pilotKind, "reputation")
    equal(#record.upgradeSnapshot.rows, before)
    -- The lists are where the player left them.
    view:showLists()
    tick(1)
    equal(view.scrollRows, listed)
    noErrors()
end)

test("equipment pages: an event of the game never draws the list over the first look", function()
    open()
    local drawn = 0
    local refreshList = view.refreshList
    view.refreshList = function(...)
        drawn = drawn + 1
        return refreshList(...)
    end
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "UPDATE_FACTION" }) do
        fire(event)
        assert(not listOnScreen(), event)
        settle()
    end
    -- Nor does the grip of the window.
    ui.preferredWidth = 1040
    ui:applyWindowBounds()
    client.settle(1)
    assert(not listOnScreen(), "a new size")
    equal(drawn, 0)
    -- Where the list is on screen it still follows both at once.
    view:showLists()
    tick(1)
    drawn = 0
    fire("BAG_UPDATE_DELAYED")
    equal(drawn, 1)
    assert(listOnScreen())
    ui.preferredWidth = 1120
    ui:applyWindowBounds()
    client.settle(1)
    assert(drawn > 1)
    noErrors()
end)

test("equipment pages: a loot with the window closed costs the page nothing", function()
    open()
    view:showLists()
    tick(1)
    local drawn, built = 0, 0
    local refreshList, personalPilotPages = view.refreshList, view.personalPilotPages
    view.refreshList = function(...)
        drawn = drawn + 1
        return refreshList(...)
    end
    view.personalPilotPages = function(...)
        built = built + 1
        return personalPilotPages(...)
    end
    ui:toggle()
    assert(not view.pane:IsVisible())
    fire("BAG_UPDATE_DELAYED")
    tick(1)
    fire("BAG_UPDATE_DELAYED")
    equal(drawn, 0)
    equal(built, 0)
    -- The list is read again as soon as the window is back.
    ui:toggle()
    settle()
    assert(drawn > 0 and listOnScreen())
    assert(runtime.UpgradeSuggestions.activePilotCurrent(core.upgrades, view.inventory))
    noErrors()
end)

test("equipment pages: what only the guild has is asked for from the first look and its guide", function()
    open()
    local service, gear, at = core.upgrades, core.gearOffers, core.platform:serverTime()
    -- A piece for the legs that nothing in the catalogue of the game gives.
    local id, other = 4, nil
    local link = select(2, core.platform.api.C_Item.GetItemInfo(id)):match("item:[%d:%-]+")
    for _, member in ipairs(core:visibleMembers()) do
        if member.guid ~= core.character then
            other = member
            break
        end
    end
    local asked = {}
    local chat, offersChunk, canOrder = core.platform.api.ChatFrameUtil, service.offersChunk, service.canOrder
    core.platform.api.ChatFrameUtil = {
        SendTell = function(name)
            asked[#asked + 1] = name
        end,
    }
    view.openOrder = function(offer)
        asked[#asked + 1] = offer.member
    end
    service.canOrder = function()
        return true
    end
    local function offers()
        local own = service:loadoutBoth(core.roster.members[core.character])
        local offer = { guid = other.guid, member = other.target, item = id, profession = 165, recipe = 1 }
        offer.comparison = service:measureBoth(link, own)
        offer.comparison.item.transferable = true
        return { offer }
    end
    local listing = { owner = other.guid, id = id, variant = link, state = "A", revision = 1 }
    listing.changed, listing.expires = at, at + 80000
    local listings, key = gear:data(true), other.guid .. "/" .. id
    for _, case in ipairs({
        { caption = L.itemStepWriteAction, listing = listing },
        { caption = L.itemStepOrderAction, offers = offers },
    }) do
        listings[key], gear.cache = case.listing, nil
        service.offersChunk = function()
            return nil, case.offers and case.offers() or {}, 0
        end
        service:dirty()
        settle()
        local choice, board = assert(choiceOf(id), case.caption), view.board
        equal(choice.effort, "guild")
        equal(choice.ways[1].who, other.target)
        board:select(choice.slot)
        press(board.filters.buttons.guild)
        for index, option in ipairs(board.shown) do
            if option == choice then
                press(board.options[index])
            end
        end
        equal(board.chosen, choice)
        equal(board.action.label:GetText(), case.caption)
        press(board.action)
        equal(asked[#asked], other.target)
        -- The first step of its guide does the same.
        press(board.guide)
        local step = view.guide.data.steps[1]
        equal(#step.buttons, 1)
        equal(step.buttons[1][1], case.caption)
        step.buttons[1][2]()
        view:showBoard()
    end
    equal(#asked, 4)
    listings[key], gear.cache = nil, nil
    core.platform.api.ChatFrameUtil, service.offersChunk, service.canOrder = chat, offersChunk, canOrder
    service:dirty()
    noErrors()
end)

test("equipment pages: a better piece of the bags is put on from the page", function()
    open()
    local board, items, asked = view.board, core.platform.api.C_Item, {}
    local equip = items.EquipItemByName
    function items.EquipItemByName(piece, slot)
        asked[#asked + 1] = { piece, runtime.Profile.slots[slot] }
    end
    local Theme = runtime.Theme
    local showTooltip, said = Theme.showTooltip, nil
    function Theme.showTooltip(_, title, lines)
        said = title and lines and lines[1]
    end
    local function button(caption, enabled, why)
        equal(board.guide.label:GetText(), caption)
        equal(board.guide:IsEnabled(), enabled)
        said = nil
        local point = board.guide:GetScript("OnEnter")
        if point then
            point(board.guide)
        end
        equal(said, why)
    end
    -- It opens on the piece at hand that gains most, and counts them all.
    local ready = view.boardModel.ready
    assert(ready > 1, ready)
    local slot, choice = board.slot, board.chosen
    equal(choice, view.boardModel.bySlot[slot].wear)
    equal(board.counts[1]:GetText(), L.equipmentReady[2]:format(ready))
    equal(board.place:GetText(), L.equipmentAtHand)
    local tags = 0
    for _, cell in ipairs(board.cells) do
        tags = tags + (visible(cell.tag) and 1 or 0)
    end
    equal(tags, ready)
    button(L.equipmentWear, true)
    -- Asked once, with the very piece and its slot.
    press(board.guide)
    equal(#asked, 1)
    equal(asked[1][1], choice.link)
    equal(asked[1][2], slot)
    button(L.equipmentWear, false, L.why.wearing)
    -- The client did nothing: the page says what to do and tries another way.
    tick(4)
    button(L.equipmentWear, true)
    equal(board.place:GetText(), L.equipmentNotWorn)
    press(board.guide)
    equal(asked[2][1], choice.id)
    button(L.equipmentWear, false, L.why.wearing)
    -- In a fight nothing is put on.
    world.players[1].combat = true
    tick(1)
    button(L.equipmentWear, false, L.why.combat)
    board:wear()
    equal(#asked, 2)
    world.players[1].combat = nil
    -- Once it is on the page goes to the next one.
    local old = wear(slot, choice)
    settle()
    equal(view.boardModel.ready, ready - 1)
    equal(board.asked, nil)
    assert(board.slot ~= slot and board.chosen.held)
    button(L.equipmentWear, true)
    -- While the client reads what was just put on, the others stay on screen.
    local rows = view:readyPieces()
    core.profiles.equipmentComparisonPending = true
    equal(view:readyPieces(), rows)
    core.profiles.equipmentComparisonPending, core.private.due.bags = nil, math.huge
    core.upgrades:dirty(true)
    equal(view:readyPieces(), rows)
    core.private.due.bags = nil
    assert(view:readyPieces() ~= rows)
    settle()
    -- What is to get has its guide.
    board:select("NeckSlot")
    button(L.equipmentGuide, true)
    assert(visible(board.guide) and visible(board.effort))
    equal(board.getTitle:GetText(), L.equipmentGet)
    -- What is in the bank has not: the page says where it is.
    local kept = board.chosen
    local place = kept.place
    kept.owned, kept.place = "bank", L.upgradePilotSourceKinds.bank
    board:render()
    assert(not visible(board.guide) and not visible(board.effort) and not visible(board.action))
    equal(board.getTitle:GetText(), L.equipmentWhere)
    equal(board.place:GetText(), L.equipmentInBank)
    equal(board.options[1].meta:GetText(), L.upgradePilotSourceKinds.bank)
    kept.owned, kept.place = nil, place
    board:render()
    assert(visible(board.guide) and visible(board.effort))
    -- Its chips never reach "Cosa cambia", whatever they say and at any width.
    local mark, effort = kept.bis, kept.effort
    local function box(region)
        local _, _, _, x, y = region:GetPoint(1)
        return x, y, x + region:GetWidth()
    end
    local beside, under
    for _, words in ipairs({ "now", "short", "long", "guild" }) do
        for _, list in ipairs({ false, "pre", "raid", "both" }) do
            kept.effort, kept.bis = words, list or nil
            board:render()
            for width = 300, 900, 20 do
                board:arrangeChosen(width)
                local _, titleTop = box(board.getTitle)
                local split = width - 18 >= 460 and #board.changed > 0
                local limit = split and box(board.changes) or width
                local right = 0
                for _, chip in ipairs({ board.effort, board.bis }) do
                    if visible(chip) then
                        local x, y, finish = box(chip)
                        assert(finish <= limit, ("%s %s %d"):format(words, tostring(list), width))
                        assert(x >= right or y < titleTop - 15)
                        right = finish
                        beside, under = beside or y > titleTop - 15, under or y < titleTop - 15
                    end
                end
            end
        end
    end
    assert(beside and under)
    kept.bis, kept.effort = mark, effort
    board:render()
    -- And so has everything where an addon may not put pieces on.
    local go = board.go.wear
    board.go.wear = nil
    board:select(nil)
    equal(board.chosen.held, true)
    button(L.equipmentGuide, true)
    equal(board.place:GetText(), L.equipmentAtHand)
    board.go.wear, items.EquipItemByName, Theme.showTooltip = go, equip, showTooltip
    wear(slot, old)
    noErrors()
end)

test("equipment pages: the guide of a piece of the bags ends with putting it on", function()
    open()
    local items, asked = core.platform.api.C_Item, {}
    local equip = items.EquipItemByName
    function items.EquipItemByName(piece, slot)
        asked[#asked + 1] = { piece, runtime.Profile.slots[slot] }
    end
    local choice = view.board.chosen
    -- From the page it goes in the slot it is advised for, from elsewhere
    -- wherever the client puts it.
    for index, from in ipairs({ choice, false }) do
        view:openGuide(choice.id, from or nil)
        if not from then
            view.guideChoice, view.guide.choice = nil, nil
            view.guide:refresh()
        end
        local steps = view.guide.data.steps
        local last = steps[#steps]
        equal(last.title, L.itemStepWear)
        equal(last.buttons[1][1], L.equipmentWear)
        last.buttons[1][2]()
        equal(#asked, index)
    end
    equal(asked[1][1], choice.link)
    equal(asked[1][2], choice.slot)
    equal(asked[2][1], choice.id)
    equal(asked[2][2], nil)
    world.players[1].combat = true
    view.guide:refresh()
    equal(#view.guide.data.next.buttons, 0)
    world.players[1].combat = nil
    items.EquipItemByName = equip
    view:showBoard()
    noErrors()
end)

test("equipment pages: the open guide of a piece follows the gear that changes", function()
    open()
    local row = view.boardModel.bySlot.LegsSlot
    local first, second = row.choices[1], row.choices[2]
    local function gain()
        local choice = assert(view:choiceFor(first.id))
        return L.itemGuideGain:format(
            L.equipmentSlots.LegsSlot,
            runtime.ComparisonPresentation.worth({ delta = choice.value, percent = choice.percent })
        )
    end
    view:openGuide(first.id, first)
    local before = view.guide.gain:GetText()
    equal(before, gain())
    local old = wear("LegsSlot", second)
    settle()
    assert(view.guideID == first.id and visible(view.guide.frame))
    assert(gain() ~= before)
    equal(view.guide.gain:GetText(), gain())
    wear("LegsSlot", old)
    noErrors()
end)

test("equipment pages: a ring keeps its place in the open guide", function()
    open()
    local slot
    for _, name in ipairs({ "Finger0Slot", "Finger1Slot" }) do
        slot = #view.boardModel.bySlot[name].choices > 0 and name or slot
    end
    local choice = view.boardModel.bySlot[assert(slot)].choices[1]
    local other = slot == "Finger0Slot" and "Finger1Slot" or "Finger0Slot"
    -- The same item is offered for the other finger too, and comes first.
    local twin = setmetatable({ slot = other }, { __index = choice })
    table.insert(view.boardModel.slots, 1, { slot = other, all = { twin }, choices = { twin } })
    equal(view:choiceFor(choice.id), twin)
    equal(view:choiceFor(choice.id, slot), choice)
    table.remove(view.boardModel.slots, 1)
    -- An item left only on the other finger is still found.
    equal(view:choiceFor(choice.id, other), choice)
    equal(view:choiceFor(0, slot), nil)
end)

test("equipment pages: a piece made while the page of the crafts is open appears on it", function()
    open()
    local service = core.upgrades
    local made = service.crafted
    service.crafted = {}
    view:load("crafts")
    for index, id in ipairs({ 34, 35, 47 }) do
        service.crafted[index] =
            { id = id, link = "item:" .. id .. ":0", at = core.platform:serverTime(), notified = true }
        service:dirty()
        tick(2)
        equal(view.scrollRows, index)
        assert(visible(view.rows[index].control))
    end
    service.crafted = made
    view:showBoard()
    noErrors()
end)

test("equipment pages: the members a craft helps stay on screen while they are read again", function()
    open()
    local service, made = core.upgrades, core.upgrades.crafted
    local id, link = 11924, "item:11924:0"
    local comparison = service:measureBoth(link, service:loadoutBoth(core.roster.members[core.character]))
    local recipientRows, readings, members = service.recipientRows, 0, 40
    service.recipientRows = function(_, _, step)
        for _ = 1, members do
            step()
        end
        readings = readings + 1
        local rows = {}
        for _, member in ipairs(core:visibleMembers()) do
            if member.guid ~= core.character and #rows < 5 then
                rows[#rows + 1] = {
                    guid = member.guid,
                    member = member.target,
                    comparison = comparison,
                    rankLevel = 1,
                    rankAge = 60,
                }
            end
        end
        return rows
    end
    service.crafted = { { id = id, link = link, at = core.platform:serverTime(), notified = true } }
    service:dirty()
    view:load("crafts")
    tick(2)
    view:openEntry(view.visible[1])
    for _ = 1, 40 do
        tick(0.5)
        if readings > 0 then
            break
        end
    end
    tick(1)
    equal(view.screen, "recipients")
    for half = 1, 90 do
        tick(0.5)
        for index = 1, 5 do
            assert(visible(view.rows[index].control), "empty after " .. half / 2 .. " s")
        end
    end
    -- One reading for each quarter of a minute, as long as it is on screen.
    assert(readings >= 3 and readings <= 5, readings)
    view:showBoard()
    local before = readings
    tick(20)
    equal(readings, before)
    service.recipientRows, service.crafted = recipientRows, made
    service:dirty()
    noErrors()
end)

test("equipment pages: the detail beside the list keeps its buttons while the list scrolls", function()
    open()
    view:showLists()
    tick(1)
    local detail = view.itemDetail
    local entry = detail.entry
    assert(view.wide and visible(detail.pane) and detail.compare:IsEnabled())
    wheel(4)
    tick(1)
    for _, shown in pairs(view.visible) do
        assert(shown ~= entry, "the row is still on screen")
    end
    equal(detail.entry, entry)
    assert(detail.compare:IsEnabled())
    -- What is not in the list has no action.
    equal(
        view:personalSourceCurrent({}, view.personalProjection, view.pilotKind, view.pilotProjection),
        false
    )
    press(detail.compare)
    equal(view.screen, "compare")
    equal(view.result, entry.comparisonResult)
    noErrors()
end)

test("equipment pages: the panel is drawn again only when what it shows changes", function()
    open()
    view:showLists()
    tick(1)
    local detail = view.itemDetail
    local entry, saved, callbacks, shown = detail.entry, detail.saved, detail.callbacks, detail.shown
    callbacks.isCurrent = function()
        return true
    end
    -- The same row from a list made again.
    local again = setmetatable({}, { __index = entry })
    assert(detail:open(again, saved, callbacks))
    equal(detail.entry, again)
    equal(detail.shown, shown)
    -- The same piece, worth more.
    local result = detail.result
    local better = setmetatable({ gainPercent = result.gainPercent + 5 }, { __index = result })
    assert(detail:open(setmetatable({ comparisonResult = better }, { __index = entry }), saved, callbacks))
    equal(detail.result, better)
    assert(detail.shown ~= shown and detail.shown.gain ~= shown.gain)
    equal(detail.gain:GetText(), detail.shown.gain)
    noErrors()
end)

test("equipment pages: a gain of reputation keeps the source chosen in the lists", function()
    open()
    view:showLists()
    choose(view.pilotSourceMenu, "dungeon")
    local caption = view.pilotSourceMenu.selection
    fire("UPDATE_FACTION")
    equal(view.pilotKind, "dungeon")
    settle()
    equal(view.pilotKind, "dungeon")
    equal(view.pilotSourceMenu.selection, caption)
    -- Also while the window is closed.
    ui:toggle()
    fire("UPDATE_FACTION")
    tick(1)
    ui:toggle()
    settle()
    equal(view.pilotKind, "dungeon")
    -- A source that no longer has a piece is left.
    view.pilotKind, view.pilotProjection = "event", nil
    view:refreshList()
    equal(view.pilotKind, nil)
    noErrors()
end)

test("equipment pages: the report says which source the list on screen shows", function()
    open()
    local function filter()
        local lines = {}
        view:appendPersonalDiagnostic(lines, core.profiles:localProfile(core.character))
        return lines[1]:match("filter=(.*)$")
    end
    equal(filter(), "all")
    view:showLists()
    local offered = 0
    for source in pairs(view.pilotKinds) do
        choose(view.pilotSourceMenu, source)
        equal(filter(), source)
        offered = offered + 1
    end
    assert(offered > 5, offered)
    -- The first look is of every source, whatever the lists are on.
    view:showBoard()
    assert(view.pilotKind)
    equal(filter(), "all")
    noErrors()
end)

test("equipment pages: a slot with nothing to compare is not called good, nor at the next login", function()
    open()
    local suggestions, record = runtime.UpgradeSuggestions, core.private:record()
    local candidates = suggestions.catalogueCandidates
    local old = wear("RangedSlot", view.boardModel.bySlot.RangedSlot.choices[1])
    suggestions.catalogueCandidates = function(slot, ...)
        local list, invType, quests = candidates(slot, ...)
        return slot == "RangedSlot" and {} or list, invType, quests
    end
    record.upgradeSnapshot = nil
    settle()
    suggestions.catalogueCandidates = candidates
    local function level()
        local row = view.boardModel.bySlot.RangedSlot
        assert(row.worn and #row.choices == 0)
        return row.level
    end
    equal(level(), nil)
    view.snapshotPages = assert(view:savedSnapshot())
    view:refreshBoard()
    equal(level(), nil)
    view.snapshotPages = nil
    core.upgrades:dirty(true)
    settle()
    -- With the worn piece itself in the catalogue, it was compared.
    equal(level(), "fine")
    wear("RangedSlot", old)
    noErrors()
end)

test("equipment pages: a look at the lists keeps the list saved for the next login", function()
    open()
    local record = core.private:record()
    record.upgradeSnapshot = nil
    core.upgrades:dirty(true)
    settle()
    local saved = record.upgradeSnapshot
    local pieces, before = view:preRaidPieces(), 0
    for _, row in ipairs(saved.rows) do
        before = before + (pieces[row.id] and 1 or 0)
    end
    assert(before > 0, "no piece of the pre-raid list to lose")
    view:showLists()
    tick(2)
    equal(record.upgradeSnapshot, saved)
    -- With other gear on, the list on screen is what there is to keep.
    local old = wear("LegsSlot", choiceOf(saved.rows[1].id))
    settle()
    assert(record.upgradeSnapshot ~= saved and record.upgradeSnapshot.key ~= saved.key)
    equal(record.upgradeSnapshot.first, nil)
    -- And the first look puts its own back.
    view:showBoard()
    tick(1)
    equal(record.upgradeSnapshot.first, true)
    wear("LegsSlot", old)
    noErrors()
end)

test("equipment pages: the tooltip says where the item comes from also after the wheel", function()
    open()
    view:showLists()
    local tip = env.GameTooltip
    local lines, addLine, setHyperlink = 0, rawget(tip, "AddLine"), rawget(tip, "SetHyperlink")
    tip.AddLine = function()
        lines = lines + 1
    end
    tip.SetHyperlink = function()
        lines = 0
    end
    -- A row that has sources before and after a notch of the wheel.
    local row
    for top = 1, view.scrollRows do
        view.page, view.topIdentity = top, nil
        view:refreshList()
        for index = 1, view.scrollSize - 2 do
            local now, later = view.rows[index].control, view.rows[index + 2].control
            if visible(now) and now.sourceDetails and visible(later) and later.sourceDetails then
                row = row or now
            end
        end
        if row then
            break
        end
    end
    row._scripts.OnEnter(row)
    local item = row.itemLink
    assert(lines > 0)
    wheel(1)
    assert(row.itemLink ~= item and tip:IsOwned(row))
    assert(lines > 0, "the tooltip lost its sources")
    -- Drawn again with the same item, nothing is added twice.
    local after = lines
    view:refreshList()
    equal(lines, after)
    row._scripts.OnLeave(row)
    tip.AddLine, tip.SetHyperlink = addLine, setHyperlink
    noErrors()
end)

test("equipment pages: a detail over the list hides it at every width of the window", function()
    for _, width in ipairs({ 760, 820, 860, 1120 }) do
        open(width, 700)
        view:showLists()
        tick(1)
        if not visible(view.itemDetail and view.itemDetail.pane) then
            for _, entry in ipairs(view.visible) do
                if not entry.section then
                    view:openEntry(entry)
                    break
                end
            end
        end
        tick(1)
        assert(visible(view.itemDetail.pane), width)
        equal(listOnScreen(), view.wide)
        equal(visible(view.scrollThumb), view.wide)
        equal(view.wide, width == 1120)
    end
    noErrors()
end)

test("equipment pages: the first look does not make its menu again at every refresh", function()
    open()
    local shown = 0
    view.pilotBuildMenu:HookScript("OnShow", function()
        shown = shown + 1
    end)
    tick(5)
    equal(shown, 0)
    -- In the lists it hides under a detail and comes back with them.
    view:openGuide(view.boardModel.bySlot.LegsSlot.choices[1].id)
    assert(not visible(view.pilotBuildMenu))
    view:showBoard()
    assert(visible(view.pilotBuildMenu))
    equal(shown, 1)
    noErrors()
end)

test("equipment pages: one slice of the reading for each frame, the list in the next one", function()
    open()
    local Suggestions = runtime.UpgradeSuggestions
    local inventory, slices, most, ended = Suggestions.inventory, 0, 0, nil
    Suggestions.inventory = function(service, scan, ...)
        local working = scan and scan.worker
        slices = slices + (working and 1 or 0)
        local result = inventory(service, scan, ...)
        ended = ended or working and not result.worker and view.personalProjection or nil
        return result
    end
    core.upgrades:dirty(true)
    for frame = 1, 400 do
        world.now = world.now + 0.02
        slices = 0
        if frame % 25 == 0 then
            for _, ticker in ipairs(client.tickers) do
                ticker.fn(ticker)
            end
        end
        client.settle(1)
        most = math.max(most, slices)
        if ended then
            break
        end
    end
    Suggestions.inventory = inventory
    equal(most, 1)
    -- The frame of the last slice leaves the old list, the next one draws.
    equal(view.personalProjection, assert(ended))
    world.now = world.now + 0.02
    client.settle(1)
    assert(view.personalProjection ~= ended)
    noErrors()
end)

test("bis road: the pieces are read again when something changed, else every three seconds", function()
    open()
    ui:navigate("bisRoad")
    tick(1)
    local page, gear = ui.bisRoad, ui.bisRoad.pages.gear
    local reads, refresh = 0, gear.refresh
    gear.refresh = function(...)
        reads = reads + 1
        return refresh(...)
    end
    page.bis:dirty()
    page:open("gear")
    equal(reads, 1)
    for _ = 1, 5 do
        world.now = world.now + 0.5
        page:refresh()
    end
    equal(reads, 1)
    world.now = world.now + 0.5
    page:refresh()
    equal(reads, 2)
    -- A new comparison of the player is on screen at once.
    local fit = page.squads.fit
    page.squads.fit = function()
        return { state = "level", build = "warriorFury" }
    end
    page:refresh()
    equal(reads, 3)
    -- Every place of the build can be chosen, with its steps.
    for _, stop in ipairs(page.bis.road.stops) do
        gear.cells[stop.slot]:Click()
        equal(gear.slot, stop.slot)
        assert(gear.stepCount > 0, stop.slot)
        for index = 2, gear.faceCount do
            gear.faces[index]:Click()
            assert(gear.stepCount > 0, stop.slot)
        end
    end
    -- Without a build the page says what to do.
    page.squads.fit = function()
        return { state = "build" }
    end
    page:refresh()
    assert(gear.note:IsShown() and gear.lead:IsShown() and not gear.panel:IsShown())
    page:open("todo")
    assert(page.pages.todo.note:IsShown() and not page.pages.todo.next:IsShown())
    page.squads.fit = fit
    noErrors()
end)

test("bis road: the menu shows the road of another build and nothing else follows it", function()
    open()
    ui:navigate("bisRoad")
    tick(1)
    local page, active = ui.bisRoad, runtime.BisRoad.of(core)
    local fit = page.squads.fit
    page.squads.fit = function()
        return { state = "level", build = "warriorFury" }
    end
    page.bis:dirty()
    page:refresh()
    local own = active.road
    equal(own.build, "warriorFury")
    local entries = {}
    page.builds._menuGenerator(page.builds, {
        CreateRadio = function(_, _, chosen, pick, value)
            entries[#entries + 1] = { chosen = chosen, pick = pick, value = value }
        end,
        CreateTitle = function() end,
    })
    -- The one in play, then the three of the class.
    equal(#entries, 4)
    assert(entries[1].chosen(entries[1].value))
    for index = 2, 4 do
        local entry = entries[index]
        entry.pick(entry.value)
        assert(entry.chosen(entry.value) and not entries[1].chosen(entries[1].value))
        for _, tab in ipairs({ "todo", "gear" }) do
            page:open(tab)
            equal(page.drawn.build, entry.value)
            assert(page.drawn.other and #page.drawn.stops > 0)
        end
        assert(page.builds:GetText():find(runtime.PreRaid.buildName(entry.value), 1, true))
        equal(active.road.build, "warriorFury")
    end
    -- The goal is one for all of them.
    page:open("todo")
    page.pages.todo.goals[2]:Click()
    equal(page.drawn.mode, "raid")
    equal(active:mode(), "raid")
    entries[1].pick(entries[1].value)
    equal(page.drawn.build, "warriorFury")
    assert(not page.drawn.other)
    core.settings.wishMode = nil
    page.squads.fit = fit
    page.bis:dirty()
    noErrors()
end)

test("bis road: every card of every build has its detail, whole and closed again", function()
    open()
    ui:navigate("bisRoad")
    tick(1)
    local page, todo = ui.bisRoad, ui.bisRoad.pages.todo
    local member, owned = core.roster.members[core.character], runtime.ItemSteps.owned
    local class, mode = member.classID, core.settings.wishMode
    runtime.ItemSteps.owned = function() end
    local opened, kinds = 0, {}
    for _, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        member.classID = classID
        for _, build in ipairs(runtime.BisRoad.builds(core)) do
            for _, goal in ipairs({ "pre", "raid" }) do
                core.settings.wishMode = goal
                page:chooseBuild(nil)
                page:chooseBuild(build)
                page:open("todo")
                local road = page.drawn
                equal(road.build, build)
                local keys = {}
                for _, step in ipairs(road.steps) do
                    keys[#keys + 1] = runtime.BisDetail.key(step)
                end
                for _, row in ipairs(road.meanwhile) do
                    if row.group then
                        keys[#keys + 1], kinds[row.group] = runtime.BisDetail.key(row), true
                    end
                end
                for _, key in ipairs(keys) do
                    todo:showDetail(key)
                    local detail = todo.detail
                    assert(detail.frame:IsShown() and not todo.scroll:IsShown(), key)
                    assert(detail.data.title ~= "" and detail.data.meta ~= "", key)
                    assert(#detail.data.steps > 0, key)
                    for _, piece in ipairs(detail.data.pieces) do
                        assert(#piece.lines > 0, key)
                        for _, text in ipairs(piece.lines) do
                            assert(text ~= "" and not text:find("Bottino generico", 1, true), key)
                        end
                    end
                    for _, note in ipairs(detail.data.notes) do
                        assert(note[1] ~= "" and note[2] and note[2] ~= "", key)
                    end
                    opened = opened + 1
                end
                todo:closeDetail()
                assert(todo.scroll:IsShown() and not todo.detail.frame:IsShown())
            end
        end
    end
    assert(opened > 300, opened)
    for _, kind in ipairs({ "chain", "reals", "standing", "craft" }) do
        assert(kinds[kind], kind)
    end
    -- A click on the first card opens it, another tab closes it. The client
    -- says the size of what appears before Show returns, the first time too.
    local make = runtime.BisDetailView.new
    todo.detail = nil
    runtime.BisDetailView.new = function(...)
        local detail = make(...)
        local show = detail.frame.Show
        detail.frame.Show = function(frame)
            show(frame)
            detail.scroll:GetScript("OnSizeChanged")(detail.scroll, 900, 500)
        end
        return detail
    end
    for _, step in ipairs(page.drawn.steps) do
        todo.next.step = step.dungeon and step or todo.next.step
    end
    todo.next:Click()
    runtime.BisDetailView.new = make
    assert(todo.detail.frame:IsShown() and #todo.detail.pieces > 0)
    page:open("gear")
    page:open("todo")
    assert(not todo.detail.frame:IsShown())
    member.classID, core.settings.wishMode, runtime.ItemSteps.owned = class, mode, owned
    page:chooseBuild(nil)
    noErrors()
end)
