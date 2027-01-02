-- The pages of races, tournaments, Tesoro and Registro in the whole window:
-- what a player reads and what the buttons do (tests/preview_world.lua).
local addon, World, equal, test = ...
local Model, L = addon.CompetitionModel, addon.L

local day, hour = 86400, 3600
-- The window opens once, for the first test that needs it.
local stage
-- What a test changes in the guild is put back after it.
local records =
    { "competitions", "competitionResults", "pointLedger", "tournaments", "adjustments", "awardLog" }
local replaced = {}

-- `owner[key]` for this test only.
local function replace(owner, key, value)
    replaced[#replaced + 1] = { owner, key, owner[key] }
    owner[key] = value
end

local function page(name, run)
    test(name, function()
        stage = stage or assert(loadfile("tests/preview_world.lua"))()(addon, World)
        local core, ui, client = stage.core, stage.ui, stage.client
        local guild, before = core.guild, {}
        for _, key in ipairs(records) do
            before[key] = guild[key]
        end
        core.competitions.history = nil
        stage.resize(1120, 720)
        -- New pages: nothing stays open or chosen from the test before.
        ui:navigate("overview")
        for _, key in ipairs({ "competitions", "tournaments", "treasury", "awardLog" }) do
            ui[key] = nil
        end
        local ok, problem = xpcall(function()
            run(core, ui)
        end, debug.traceback)
        local reported = client.errors[1]
        while replaced[1] do
            local row = table.remove(replaced)
            row[1][row[2]] = row[3]
        end
        client.focus, client.errors = nil, {}
        for _, key in ipairs(records) do
            guild[key] = before[key]
        end
        core.competitions.history = nil
        if not core:ready() then
            stage.tick(4)
        end
        if not ok then
            error(problem, 0)
        end
        equal(reported, nil)
    end)
end

local function others(core)
    local list = {}
    for guid in pairs(core.roster.members) do
        if guid ~= core.character then
            list[#list + 1] = guid
        end
    end
    table.sort(list)
    return list
end

-- The next result of `record`: `points` for `guid`, enrolled if they were not.
local function give(record, guid, points, at)
    local event, sequence = record.event, record.head + 1
    local id = ("%016x"):format(sequence)
    record.players[guid] = record.players[guid] or { at = event.created, team = 0, revision = 1 }
    record.ledger[sequence] = {
        id = id,
        sequence = sequence,
        actor = guid,
        target = guid,
        rule = event.rules[1].id,
        amount = 1,
        delta = points,
        source = "N",
        zone = event.zone,
        observed = at,
        at = at,
        reason = "",
    }
    record.index[id], record.head = sequence, sequence
end

-- A fishing race of the player, begun ten minutes ago. `results` are rows of
-- member and points, in their order.
local function race(core, letter, changes, results)
    local at, me = core.platform:serverTime(), core.character
    local event = {
        id = letter:rep(16),
        owner = me,
        title = "Gara " .. letter,
        description = "",
        prize = "",
        created = at - 2 * day,
        start = at - 600,
        duration = 120,
        kind = 1,
        zone = 1411,
        teams = 0,
        minimum = 0,
        maximum = 0,
        hidden = false,
        rules = { { id = 6291, points = 2 } },
    }
    for key, value in pairs(changes or {}) do
        event[key] = value
    end
    local record = {
        event = event,
        players = { [me] = { at = at - day, team = 0, revision = 1 } },
        ledger = {},
        index = {},
        pending = {},
        receipts = {},
        duels = {},
        head = 0,
    }
    for _, row in ipairs(results or {}) do
        give(record, row[1], row[2], event.start + 60)
    end
    return Model.key(event), record
end

-- The organizer closes `record`: the seal and the outcome kept by the guild.
local function close(core, record)
    local players = 0
    for _ in pairs(record.players) do
        players = players + 1
    end
    record.seal = {
        packet = "F",
        owner = record.event.owner,
        id = record.event.id,
        sequence = record.head,
        players = players,
        reason = "",
        at = Model.finish(record.event),
        roster = Model.rosterDigest(record.players),
    }
    core.guild.competitionResults = core.guild.competitionResults or {}
    core.competitions.history = nil
    return assert(core.competitions:storeOutcome(record))
end

-- An outcome kept in the history, won by the player.
local function outcome(core, letter, title, days, changes)
    local me = core.character
    local key = me .. ":" .. letter:rep(16)
    local result = {
        id = key,
        kind = "competition",
        at = core.platform:serverTime() - days * day,
        participants = { [me] = { team = 0, attended = true, won = true } },
        title = title,
        hidden = false,
        competitionKind = 1,
        teams = 0,
        owner = me,
    }
    for name, value in pairs(changes or {}) do
        result[name] = value
    end
    return key, result
end

local function open(ui, name, key)
    ui:navigate(name, nil, key)
    stage.client.settle()
    return ui[name]
end

page("the empty calendar is announced on the board and never over an open race", function(core, ui)
    local key, record = race(
        core,
        "a",
        { start = core.platform:serverTime() - day, prizes = { 30, 20, 10 } },
        {
            { core.character, 6 },
        }
    )
    core.guild.competitions, core.guild.competitionResults = { [key] = record }, {}
    close(core, record)
    local view = open(ui, "competitions", key)
    equal(view.screen, "detail")
    equal(view.heroTitle:GetText(), "Gara a")
    equal(view.noRows:IsVisible(), false)
    record.seal, record.cancelled = nil, { actor = core.character, at = record.event.start, reason = "x" }
    view:open(key)
    equal(view.noRows:IsVisible(), false)
    view:show("board")
    equal(view.noRows:IsVisible(), true)
    equal(view.noRows.title:GetText(), L.competitionEmpty)
end)

page("a closed race shows the Scaglie that its members really received", function(core, ui)
    local me, rival, third = core.character, others(core)[1], others(core)[2]
    local prizes = { 300, 150, 75 }
    local earlier, won = outcome(core, "1", "Prima", 20, { prizes = { 100, 0, 0 } })
    won.standings = { { rank = 1, members = { me } } }
    core.guild.adjustments = nil
    -- Two share the first place: who held more Scaglie took the first prize.
    local start = core.platform:serverTime() - day
    local key, record = race(
        core,
        "a",
        { start = start, prizes = prizes },
        { { me, 20 }, { rival, 20 }, { third, 6 } }
    )
    core.guild.competitions, core.guild.competitionResults = { [key] = record }, { [earlier] = won }
    close(core, record)
    local view = open(ui, "competitions", key)
    local function shown()
        local list = {}
        for _, row in ipairs(view.standingRows) do
            if row:IsVisible() then
                list[row.name:GetText()] = row.prize:GetText()
            end
        end
        return list
    end
    equal(shown()[view:member(me)], "+300")
    equal(shown()[view:member(rival)], "+150")
    equal(shown()[view:member(third)], "+75")
    equal(addon.Scaglie.raceAwards(core, "c:" .. key)[rival].amount, 150)
end)

page("the name of the creature of a hunt outlives who chose it", function(core, ui)
    local api = core.platform.api
    local guid, name = api.UnitGUID, api.UnitName
    replace(api, "UnitGUID", function(unit)
        return unit == "target" and "Creature-0-1-1-1-3099-0000000001" or guid(unit)
    end)
    replace(api, "UnitName", function(unit)
        return unit == "target" and "Dire Mottled Boar" or name(unit)
    end)
    local view = open(ui, "competitions")
    view:openForm()
    view.kind = 3
    view:show("lootRules")
    view:chooseRule()
    equal(view.lootPick, 3099)
    -- The race window and the next session read the name again.
    equal(stage.runtime.CompetitionRuleDraft.new(core):name(3, 3099), "Dire Mottled Boar")
    equal(core.fieldData:npc(3099).name, "Dire Mottled Boar")
end)

page("the points of a battleground rule stay as typed until they are complete", function(_, ui)
    local view = open(ui, "competitions")
    view:openForm()
    view.kind = Model.battleground
    view:refresh()
    local row = view.battlegroundRows[1]
    local function points()
        local _, value = view.rules:find(Model.battleground, 1)
        return value
    end
    equal(row.points:GetText(), "1")
    stage.type(row.points, "")
    stage.tick(1)
    equal(row.points:GetText(), "")
    stage.type(row.points, "5")
    equal(points(), 5)
    equal(view.status:GetText(), "")
    -- A number that no rule may have is refused aloud.
    stage.type(row.points, "2000")
    equal(points(), 5)
    equal(view.status:GetText(), L.lootPointsInvalid)
    stage.tick(1)
    equal(view.status:GetText(), L.lootPointsInvalid)
    row.points:ClearFocus()
    stage.tick(1)
    equal(row.points:GetText(), "5")
end)

page("the notice of a result opens its own race in the history", function(core, ui)
    local first, monday = outcome(core, "9", "Gara di lunedi", 5)
    local second, today = outcome(core, "8", "Gara di oggi", 0)
    core.guild.competitionResults = { [first] = monday }
    local view = open(ui, "competitions")
    view:show("history")
    stage.press(view.historyList[1].control)
    equal(view.historyHero.title:GetText(), "Gara di lunedi")
    core.guild.competitionResults[second], core.competitions.history = today, nil
    ui:openNotice({ key = "noticeCompetitionResult", page = "competitions", entity = second })
    equal(view.screen, "history")
    equal(view.historyHero.title:GetText(), "Gara di oggi")
    -- The race of a notice may be gone: the list stands in for it.
    core.guild.competitionResults[second], core.competitions.history = nil, nil
    ui:openNotice({ key = "noticeCompetitionResult", page = "competitions", entity = second })
    equal(view.historyEntry, nil)
    equal(view.historyHero.title:GetText(), L.competitionHistory)
end)

page("a race deleted for the guild leaves the history of who is reading it", function(core, ui)
    local first, yesterday = outcome(core, "9", "Pesca di ieri", 1)
    local second, before = outcome(core, "8", "Pesca di due giorni fa", 2)
    core.guild.competitionResults, core.guild.pointLedger = { [first] = yesterday, [second] = before }, {}
    local view = open(ui, "competitions")
    view:show("history")
    stage.press(view.historyList[1].control)
    equal(view.historyHero.title:GetText(), "Pesca di ieri")
    equal(view.historyRemove:IsVisible(), true)
    core.competitions.removals:store("C", first, others(core)[1], core.platform:serverTime())
    stage.tick(1)
    equal(view.historyHero.title:GetText(), L.competitionHistory)
    equal(view.historyRemove:IsVisible(), false)
    equal(view.historyList[1].title:GetText(), "Pesca di due giorni fa")
end)

page("the page of a race asks for the names of its items and the race window learns them", function(core, ui)
    local items, loaded, requests = core.platform.api.C_Item, false, 0
    local name = items.GetItemNameByID
    replace(items, "GetItemNameByID", function(id)
        return (id ~= 6289 or loaded) and name(id) or nil
    end)
    replace(items, "RequestLoadItemDataByID", function(id)
        requests = requests + (id == 6289 and 1 or 0)
    end)
    local key, record = race(core, "a", { rules = { { id = 6289, points = 2 } } })
    core.guild.competitions = { [key] = record }
    -- The page alone, as whoever takes part has it: no form was opened before.
    local view = open(ui, "competitions", key)
    stage.tick(2)
    equal(requests, 1)
    equal(view.cardFacts[1].value:GetText(), L.lootItemScore:format(L.pickerUnknownItem, 2))
    local function catch()
        give(record, core.character, 2, core.platform:serverTime())
        stage.tick(1)
        return ui.raceHud.card.lines[1]:GetText()
    end
    local before = catch()
    assert(before:find(L.pickerUnknownItem, 1, true), before)
    loaded = true
    stage.fire("GET_ITEM_INFO_RECEIVED", 6289, true)
    stage.tick(1)
    equal(view.cardFacts[1].value:GetText(), L.lootItemScore:format(name(6289), 2))
    local after = catch()
    assert(after:find(name(6289), 1, true), after)
    equal(requests, 1)
end)

page("a result by hand that is refused says what is wrong", function(core, ui)
    local at = core.platform:serverTime()
    local enrolled, stranger = others(core)[1], others(core)[2]
    local function try(fill)
        local key, record = race(core, "a", nil, nil)
        record.players[enrolled] = { at = at - 300, team = 0, revision = 1 }
        core.guild.competitions = { [key] = record }
        local view = open(ui, "competitions", key)
        stage.press(view.manual)
        view.scoreFields.target:SetText(view:member(enrolled))
        view.scoreFields.amount:SetText("3")
        view.scoreFields.reason:SetText("Pesca vista da me")
        fill(view)
        stage.press(view.scoreSave)
        return view.status:GetText(), view.screen
    end
    local text, screen = try(function() end)
    equal(text, L.competitionSaved)
    equal(screen, "detail")
    text, screen = try(function(view)
        view.scoreFields.reason:SetText("")
    end)
    equal(text, L.adjustReason)
    equal(screen, "score")
    equal(
        try(function(view)
            view.scoreFields.target:SetText(view:member(stranger))
        end),
        L.adjustNotEnrolled
    )
    equal(
        try(function(view)
            view.useNow = false
            view.observed:set(at - 420)
        end),
        L.competitionBeforeEnrolment
    )
end)

page("'Registra risultato' is there from the start of the race to its closing", function(core, ui)
    local at = core.platform:serverTime()
    local key, record = race(core, "a", { start = at + hour })
    core.guild.competitions = { [key] = record }
    local view = open(ui, "competitions", key)
    equal(view.manual:IsVisible(), false)
    record.event.start = at
    view:refresh()
    equal(view.manual:IsVisible(), true)
    record.event.start = at - 3 * hour
    view:refresh()
    equal(view.manual:IsVisible(), true)
    record.seal = { actor = core.character, at = at, sequence = 0, reason = "" }
    view:refresh()
    equal(view.manual:IsVisible(), false)
end)

page("a race that cannot be published names the duration and the levels too", function(core, ui)
    local view = open(ui, "competitions")
    core.guild.competitions = {}
    for _, case in ipairs({ { "duration", "3" }, { "duration", "" }, { "minimum", "40" } }) do
        view:openForm()
        view.rules.drafts[1] = { { id = 6291, points = 1 } }
        view.formFields.title:SetText("Pesca del sabato")
        view.formFields.maximum:SetText("20")
        view.formFields[case[1]]:SetText(case[2])
        stage.press(view.publishControl)
        equal(view.screen, "form")
        equal(view.status:GetText(), L.competitionInvalid)
    end
    assert(L.competitionInvalid:find("da 5 a 1440 minuti", 1, true))
    assert(L.competitionInvalid:find("livelli", 1, true))
    equal(next(core.guild.competitions), nil)
end)

page("'Cambia i punti' names the item and not its number", function(core, ui)
    local key, result = outcome(core, "9", "Pesca di ieri", 1)
    core.guild.competitionResults = { [key] = result }
    core.guild.pointLedger = {
        [key] = {
            a = { target = core.character, originalDelta = 10, amount = 5, rule = 6291, source = "N" },
        },
    }
    local view = open(ui, "competitions")
    view:show("history")
    stage.press(view.historyList[1].control)
    stage.press(view.historyRepriceAction)
    local name = view.rules:name(1, 6291)
    equal(view.repriceRule:GetText(), L.competitionRepriceRule:format(name, 2))
    view.repriceInput:SetText("7")
    stage.press(view.repriceReview)
    equal(view.repriceSummary:GetText(), L.competitionRepriceSummary:format(name, 2, 7))
    equal(view.repriceSummary:GetText():find("6291", 1, true), nil)
end)

page("Tesoro keeps its numbers and its form while the client reads the members again", function(core, ui)
    local key, result = outcome(core, "1", "Pesca di ieri", 1, { prizes = { 120, 60, 30 } })
    result.standings = { { rank = 1, members = { core.character } } }
    core.guild.competitionResults, core.guild.adjustments = { [key] = result }, nil
    local reader = stage.runtime.RosterReader
    local read, blind = reader.read, false
    replace(reader, "read", function(...)
        return not blind and read(...) or nil
    end)
    -- Somebody leaves the guild and the game does not give its list at once.
    local function gap()
        blind = true
        stage.fire("CLUB_MEMBER_REMOVED", core.identity.clubId, 999)
        stage.tick(1)
        equal(core:ready(), false)
    end
    local function over()
        blind = false
        stage.tick(4)
        equal(core:ready(), true)
    end
    local view = open(ui, "treasury")
    equal(view.balance:GetText(), "120")
    gap()
    equal(view.balance:GetText(), "120")
    equal(view.movementsEmpty:IsVisible(), false)
    over()
    stage.press(view.give)
    view.adjustment.reason:SetText("Aiuto dato in banca")
    gap()
    equal(view.adjusting, true)
    equal(view.adjustment.frame:IsVisible(), true)
    over()
    equal(view.adjusting, true)
    equal(view.adjustment.reason:GetText(), "Aiuto dato in banca")
end)

page("'Assegna Scaglie' reads the ledger of the guild once in a redraw", function(core, ui)
    local key, result = outcome(core, "1", "Pesca di ieri", 1, { prizes = { 120, 60, 30 } })
    result.standings = { { rank = 1, members = { core.character } } }
    core.guild.competitionResults, core.guild.adjustments = { [key] = result }, nil
    local view = open(ui, "treasury")
    stage.press(view.give)
    view.adjustment.target = core.character
    local scaglie, read = stage.runtime.Scaglie, 0
    local ledger = scaglie.ledger
    replace(scaglie, "ledger", function(...)
        read = read + 1
        return ledger(...)
    end)
    view:refresh()
    equal(read, 1)
    equal(view.adjustment.held:GetText(), L.awardLogScaglieAmount:format("120"))
end)

page("'Termina ora' ends only the race it was asked for", function(core, ui)
    local first, asked = race(core, "a", { duration = 120 })
    local second, other = race(core, "b", { duration = 240 })
    core.guild.competitions = { [first] = asked, [second] = other }
    local view = open(ui, "competitions", first)
    stage.menu(view.manage, L.eventEndNow)()
    -- Somebody deletes that race while the question is open.
    core.guild.competitions[first] = nil
    stage.tick(1)
    equal(view.heroTitle:GetText(), "Gara b")
    stage.press(view.confirm.buttons[2])
    equal(core.guild.competitions[second].event.duration, 240)
    -- Without a surprise it ends the race.
    view:open(second)
    stage.menu(view.manage, L.eventEndNow)()
    stage.press(view.confirm.buttons[2])
    assert(core.guild.competitions[second].event.duration < 240)
end)

page("a race that is over stays on the board until somebody closes it", function(core, ui)
    local at, me, rival = core.platform:serverTime(), core.character, others(core)[1]
    local function over(id, owner)
        return race(core, id, { owner = owner, start = at - 5 * hour, duration = 60 })
    end
    local mine, own = over("a", me)
    local theirs, other = over("b", rival)
    local empty, nobody = over("c", me)
    nobody.players = {}
    local next, coming = race(core, "d", { start = at + hour, duration = 60 })
    core.guild.competitions = { [mine] = own, [theirs] = other, [empty] = nobody, [next] = coming }
    replace(core.policy, "displayManagesRaces", function()
        return false
    end)
    local view = open(ui, "competitions")
    local seen = {}
    for _, card in ipairs(view.cards) do
        if card:IsVisible() then
            seen[#seen + 1] = card.title:GetText() .. ": " .. card.kind:GetText()
        end
    end
    -- What the player has to close, what comes, what somebody else closes.
    equal(
        table.concat(seen, ", "),
        table.concat({
            "Gara a: " .. L.competitionStateToClose,
            "Gara d: " .. L.competitionStateScheduled,
            "Gara b: " .. L.competitionStateEnded,
        }, ", ")
    )
    equal(view.key, mine)
    equal(view.detailText:GetText():find(L.competitionCloseIt, 1, true) ~= nil, true)
    view:open(theirs)
    equal(view.detailText:GetText():find(L.competitionAwaitsClosing, 1, true) ~= nil, true)
    equal(view.seal:IsVisible(), false)
end)

page("what an organizer does on a race is in one menu, always in the same order", function(core, ui)
    local first, asked = race(core, "a", { duration = 120 })
    local second, other = race(core, "b", { duration = 240 })
    core.guild.competitions = { [first] = asked, [second] = other }
    local view = open(ui, "competitions", first)
    equal(view.manage:GetText(), L.competitionManage)
    equal(
        table.concat(stage.captions(view.manage), ", "),
        table.concat(
            { L.competitionEdit, L.adjust, L.eventEndNow, L.competitionDuplicate, L.eventRemove },
            ", "
        )
    )
    -- What everybody does stays in sight.
    equal(view.join:IsVisible() or view.leave:IsVisible(), true)
    equal(view.manual:IsVisible(), true)
    -- An entry acts on the race it was opened for, not on the one that took
    -- its place on the page.
    local remove = stage.menu(view.manage, L.eventRemove)
    core.guild.competitions[first] = nil
    stage.tick(1)
    equal(view.heroTitle:GetText(), "Gara b")
    remove()
    equal(view.confirm:IsVisible(), false)
    stage.menu(view.manage, L.eventRemove)()
    equal(view.confirm:IsVisible(), true)
    stage.press(view.confirm.buttons[1])
    -- A member with nothing to manage has no menu.
    replace(view, "managed", function()
        return {}
    end)
    view:refresh()
    equal(view.manage:IsVisible(), false)
end)

page("the row of a catch does not move while its points are being typed", function(core, ui)
    local items, loaded = core.platform.api.C_Item, false
    local name = items.GetItemNameByID
    replace(items, "GetItemNameByID", function(id)
        return loaded and name(id) or nil
    end)
    local view = open(ui, "competitions")
    local loot
    -- The catches of the Barrens with the names to come, or with them.
    local function list(known)
        loaded = known
        view:openForm()
        view.formZone = 1413
        view:show("fishingLoot")
        loot = view.fishingLoot
        loot.closed.junk, loot.dirty = nil, true
        view:refresh()
        local ids = {}
        for index, row in ipairs(loot.rows) do
            ids[index] = row:IsVisible() and row.id or false
        end
        return ids
    end
    local named, unnamed, moving = list(true), list(false), nil
    for index, id in ipairs(unnamed) do
        moving = moving or id and named[index] ~= id and index
    end
    local row, id = loot.rows[moving], unnamed[moving]
    stage.type(row.points, "1")
    loaded = true
    for item in pairs(view.rules.names) do
        view:itemInfoUpdated(item)
    end
    stage.tick(1)
    equal(row.id, id)
    stage.type(row.points, "12")
    local _, points = view.rules:find(1, id)
    equal(points, 12)
    -- The rows take their order as soon as the field is left.
    row.points:ClearFocus()
    stage.tick(1)
    assert(row.id ~= id)
end)

page("who left the guild has no name in a tournament, and never a code", function(core, ui)
    local service, at = core.competitions.tournaments, core.platform:serverTime()
    local gone = others(core)[1]
    core.guild.tournaments = {}
    local _, key = service:create("Torneo", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    local _, id = service:addStage(service:get(key), "Tappa", at - day)
    service:setScores(service:get(key), id, { [core.character] = 3, [gone] = 9 })
    service:confirm(service:get(key), id)
    local member = core.roster.members[gone]
    core.roster.members[gone] = nil
    local view = open(ui, "tournaments")
    view:select(service:get(key))
    local name = view.standingRows[1].name:GetText()
    view.stageID = id
    view:open("stage")
    local texts = {}
    for _, object in ipairs(stage.client.visibleTree(view.pane)) do
        texts[#texts + 1] = object._kind == "FontString" and object._text or nil
    end
    core.roster.members[gone] = member
    equal(name, L.none)
    equal(table.concat(texts, "\n"):find("Player%-"), nil)
end)

page("every stage and every place of a long tournament can be reached", function(core, ui)
    local service, at, members = core.competitions.tournaments, core.platform:serverTime(), others(core)
    members[#members + 1] = core.character
    core.guild.tournaments = {}
    local _, key = service:create("Torneo lungo", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    for index = 1, 12 do
        local _, id = service:addStage(service:get(key), "Tappa " .. index, at - (13 - index) * day)
        local scores = {}
        for place, guid in ipairs(members) do
            scores[guid] = 100 - place
        end
        service:setScores(service:get(key), id, scores)
    end
    local view = open(ui, "tournaments")
    -- The names on every page of a list, in their order.
    local function read(rows, pages)
        local names = {}
        while true do
            for _, row in ipairs(rows) do
                names[#names + 1] = row:IsVisible() and row.name:GetText() or nil
            end
            if not pages.next:IsVisible() or not pages.next:IsEnabled() then
                return table.concat(names, "|"), #names
            end
            stage.press(pages.next)
        end
    end
    local stages = {}
    for index = 1, 12 do
        stages[index] = "Tappa " .. index
    end
    for _, size in ipairs({ { 1120, 720 }, { 724, 542 }, { 1600, 1000 } }) do
        stage.resize(size[1], size[2])
        view:select(service:get(key))
        equal(read(view.stageRows, view.stagePages), table.concat(stages, "|"))
        local names, places = read(view.standingRows, view.standingPages)
        equal(places, #members)
        for _, guid in ipairs(members) do
            assert(names:find(view:member(guid), 1, true), view:member(guid))
        end
    end
    -- The newest stage opens, and "Indietro" gives back the page it was on.
    stage.resize(1120, 720)
    view:select(service:get(key))
    equal(view.stagePages.count:GetText(), "1 / 2")
    stage.press(view.stagePages.next)
    equal(view.stageRows[4].number:GetText(), "12")
    stage.press(view.stageRows[4])
    equal(view.title:GetText(), "Tappa 12")
    stage.press(ui.backButton)
    equal(view.stageRows[4].name:GetText(), "Tappa 12")
    -- A list that holds everything has no page controls.
    _, key = service:create("Torneo breve", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    service:addStage(service:get(key), "Tappa", at - day)
    view:select(service:get(key))
    equal(view.stageRows[1].name:GetText(), "Tappa")
    equal(view.stagePages.next:IsVisible(), false)
    equal(view.standingPages.next:IsVisible(), false)
    equal(view.stagePages.count:GetText(), "")
end)

page("a tournament on a small screen has its prizes in the band", function(core, ui)
    local service, at, client = core.competitions.tournaments, core.platform:serverTime(), stage.client
    core.guild.tournaments = {}
    local _, key = service:create("Torneo stretto", at - day, at + day, { 300, 150, 75 })
    local view, screen, shown = open(ui, "tournaments"), client.screenWidth, {}
    for _, width in ipairs({ 600, screen }) do
        client.screenWidth = width
        stage.resize(width, 542)
        view:select(service:get(key))
        shown[#shown + 1] = view.summary:GetText()
    end
    assert(shown[1]:find("300", 1, true), shown[1])
    equal(shown[1], shown[2])
end)

page("'Prossima gara con premi' counts a hidden race too", function(core, ui)
    local at = core.platform:serverTime()
    local key, record = race(core, "a", { hidden = true, start = at + hour, prizes = { 30, 20, 10 } })
    core.guild.competitions, core.guild.tournaments = { [key] = record }, {}
    local view = open(ui, "treasury")
    equal(view:nextPrize(at).title, "Gara a")
    equal(view.nextRace:IsVisible(), true)
end)

page("the form of an edited race goes back to that race", function(core, ui)
    local at = core.platform:serverTime()
    local current, running = race(core, "a", { title = "Gara in corso" })
    local tomorrow, later = race(core, "b", { title = "Gara di domani", start = at + day })
    core.guild.competitions = { [current] = running, [tomorrow] = later }
    local view = open(ui, "competitions", tomorrow)
    for _, control in ipairs({ view.discard, ui.backButton }) do
        view:open(tomorrow)
        stage.menu(view.manage, L.competitionEdit)()
        equal(view.screen, "form")
        stage.press(control)
        equal(view.screen, "detail")
        equal(view.heroTitle:GetText(), "Gara di domani")
    end
    -- A new race has none: back to the board.
    stage.press(view.new)
    stage.press(ui.backButton)
    equal(view.heroTitle:GetText(), "Gara in corso")
end)

page("a race deleted while its form is open closes the form and says so", function(core, ui)
    local at = core.platform:serverTime()
    local key, record = race(core, "a", { start = at + day })
    core.guild.competitions = { [key] = record }
    local view = open(ui, "competitions", key)
    stage.menu(view.manage, L.competitionEdit)()
    view.formFields.title:SetText("Titolo scritto a mano")
    core.guild.competitions[key] = nil
    stage.tick(1)
    equal(view.screen, "board")
    equal(view.status:GetText(), L.competitionRemoved)
    equal(view.editing, nil)
    equal(view.form:IsVisible(), false)
end)

page("a deleted tournament takes away the list of members of 'Assegna o togli'", function(core, ui)
    local service, at = core.competitions.tournaments, core.platform:serverTime()
    core.guild.tournaments = {}
    local _, key = service:create("Torneo", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    local _, id = service:addStage(service:get(key), "Tappa", at - day)
    service:setScores(service:get(key), id, { [core.character] = 3 })
    local view = open(ui, "tournaments")
    view:select(service:get(key))
    stage.tick(1)
    stage.press(view.adjust)
    view.adjustment:chooseMember()
    equal(view.adjustment.picker.pane:IsVisible(), true)
    core.competitions.removals:store("T", key, others(core)[1], at)
    stage.tick(1)
    equal(view.screen, "list")
    equal(view.adjustment.frame:IsVisible(), false)
    equal(view.adjustment.picker.pane:IsVisible(), false)
end)

page("'Inserisci punti' says which line is wrong and selects it", function(core, ui)
    local service, at = core.competitions.tournaments, core.platform:serverTime()
    core.guild.tournaments = {}
    local _, key = service:create("Torneo", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    local _, id = service:addStage(service:get(key), "Tappa", at - day)
    local view = open(ui, "tournaments")
    view:select(service:get(key))
    view.stageID = id
    view:open("points")
    local input = view.batchInput
    local selected
    replace(input, "HighlightText", function(_, first, last)
        selected = input:GetText():sub(first + 1, last)
    end)
    local names = {}
    for index, guid in ipairs(others(core)) do
        names[index] = core.roster.members[guid].target
    end
    local function wrong(line, number, problem)
        input:SetText(("%s = 5\n\n%s\n%s = 3"):format(names[1], line, names[2]))
        stage.press(view.submit)
        equal(view.screen, "points")
        equal(selected, line)
        equal(view.status:GetText(), L.tournamentRowWrong:format(number, problem))
        equal(next(service:get(key).stages[id].scores), nil)
    end
    wrong("Nessuno Qui = 4", 3, L.tournamentRowUnknown:format("Nessuno Qui"))
    wrong(names[1] .. " = 4", 3, L.tournamentRowTwice:format(names[1]))
    wrong(names[3] .. " 4", 3, L.tournamentRowShape)
    wrong(names[3] .. " = 4,5", 3, L.tournamentRowPoints)
    input:SetText("  ")
    stage.press(view.submit)
    equal(view.status:GetText(), L.tournamentNoScores)
    -- Every line right: the points are saved, also below zero.
    input:SetText(("%s = 5\n%s = -3\n"):format(names[1], names[2]))
    stage.press(view.submit)
    equal(view.screen, "stage")
    equal(service:get(key).stages[id].scores[others(core)[1]], 5)
    equal(service:get(key).stages[id].scores[others(core)[2]], -3)
end)

page("the texts of the pages know the number one", function(core, ui)
    local at, me, rival = core.platform:serverTime(), core.character, others(core)[1]
    local rules = {}
    for index, id in ipairs({ 6291, 6289, 6358, 6308, 6303 }) do
        rules[index] = { id = id, points = index }
    end
    local key, record = race(core, "a", { rules = rules })
    core.guild.competitions = { [key] = record }
    local view = open(ui, "competitions", key)
    equal(view.standings.count:GetText(), "1 iscritto")
    assert(view.cards[1].info:GetText():find("1 iscritto", 1, true))
    -- The fifth rule has its own line, in place of "+1 altre".
    local _, lines = view.cardFacts[1].value:GetText():gsub("\n", "")
    equal(lines, 4)
    equal(view.cardFacts[1].value:GetText():find("+1", 1, true), nil)
    -- The race window, one point behind the first.
    give(record, me, 4, at)
    give(record, rival, 5, at)
    stage.tick(1)
    equal(ui.raceHud.card.gap:GetText(), "1 punto dal 1°")
    equal(view.standings.count:GetText(), L.competitionPlayers:format(2))
    -- The history.
    local past, result = outcome(core, "9", "Pesca di ieri", 1)
    core.guild.competitionResults, core.competitions.history = { [past] = result }, nil
    view:show("history")
    assert(view.historyList[1].meta:GetText():find("1 iscritto", 1, true))
    -- One special item among the points of a fishing race.
    view:openForm()
    view.formZone, view.rules.drafts[1] = 1413, {}
    view:show("fishingLoot")
    view.fishingLoot:setPoints(next(view.fishingLoot.special), 50)
    assert(view.fishingLoot.note:GetText():find("1 speciale,", 1, true), view.fishingLoot.note:GetText())
    -- One stage confirmed out of two.
    local service = core.competitions.tournaments
    core.guild.tournaments = {}
    local _, cup = service:create("Torneo", at - 20 * day, at + 20 * day, { 300, 150, 75 })
    for index = 1, 2 do
        local _, id = service:addStage(service:get(cup), "Tappa " .. index, at - index * day)
        service:setScores(service:get(cup), id, { [me] = 3 })
        if index == 1 then
            service:confirm(service:get(cup), id)
        end
    end
    local board = open(ui, "tournaments")
    board:select(service:get(cup))
    equal(board.chips[2].label:GetText(), "1 tappa su 2")
    -- One point in a stage, and in the whole tournament.
    local _, id = service:addStage(service:get(cup), "Terza", at - 3 * day)
    local scores = {}
    for index, guid in ipairs(others(core)) do
        scores[guid] = index <= 10 and 11 - index or nil
    end
    service:setScores(service:get(cup), id, scores)
    stage.resize(1600, 1000)
    board.stageID = id
    board:open("stage")
    equal(board.rows[9].meta:GetText(), "2 punti nella gara")
    equal(board.rows[10].meta:GetText(), "1 punto nella gara")
    board.memberID = others(core)[10]
    board:open("member")
    equal(board.summary:GetText(), "Totale del periodo: 1 punto")
    board.memberID = others(core)[1]
    board:open("member")
    equal(board.summary:GetText(), "Totale del periodo: 10 punti")
end)

page("the last line of a cut list never counts one line only", function(core, ui)
    local key, result = outcome(core, "1", "Pesca", 1, { prizes = { 120, 60, 30 } })
    result.standings = { { rank = 1, members = { core.character } } }
    core.guild.competitionResults, core.guild.awardLog = { [key] = result }, nil
    core.guild.pointLedger = {
        [key] = {
            a = {
                target = core.character,
                actor = core.character,
                at = result.at,
                originalDelta = 10,
                delta = 10,
                amount = 5,
                rule = 6291,
                source = "M",
                reason = "",
            },
        },
    }
    core.awardLog:sync()
    local view = open(ui, "awardLog")
    view:choose(core.character)
    local row = view.log:movements(core.character)[1]
    local function lines(count)
        local entries = {}
        for index = 1, count do
            entries[index] = { actor = core.character, at = result.at, delta = 1, source = "M" }
        end
        replace(view.log, "evidence", function()
            return { entries = entries, stages = {}, hands = {} }
        end)
        local shown, last = 0, nil
        for _, fact in ipairs(view:explain(row)) do
            shown = shown + (type(fact) == "table" and fact[1] == L.awardLogFacts.manual and 1 or 0)
            last = fact
        end
        return shown, last
    end
    equal(lines(60), 60)
    equal(lines(61), 61)
    local shown, last = lines(62)
    equal(shown, 60)
    equal(last, "Altre 2 righe")
end)

page("the suggested points stand on half an hour while the duration is not valid", function(_, ui)
    local view = open(ui, "competitions")
    local function suggested(minutes)
        view:openForm()
        view.formZone = 1413
        view.formFields.duration:SetText(minutes)
        view:show("fishingLoot")
        view.fishingLoot:useSuggested()
        local list = {}
        for index, rule in ipairs(view.rules.drafts[1]) do
            list[index] = rule.id .. "=" .. rule.points
        end
        return table.concat(list, " "), view.fishingLoot.preview:GetText()
    end
    local points, preview = suggested("30")
    assert(#points > 0 and preview:find("30 minuti", 1, true), preview)
    for _, minutes in ipairs({ "", "3", "2000" }) do
        local same, text = suggested(minutes)
        equal(same, points)
        equal(text, preview)
    end
    assert(select(2, suggested("240")):find("240 minuti", 1, true), "a valid duration counts")
end)

page("Registro finds a character by a name with accents", function(core, ui)
    local first, second = others(core)[1], others(core)[2]
    local results = {}
    for index, guid in ipairs({ first, second }) do
        local key, result = outcome(core, tostring(index), "Pesca", index, { prizes = { 120, 60, 30 } })
        result.standings = { { rank = 1, members = { guid } } }
        results[key] = result
    end
    core.guild.competitionResults, core.guild.awardLog = results, nil
    replace(core.roster.members[first], "target", "Thérion")
    replace(core.roster.members[first], "name", "Thérion")
    core.awardLog:sync()
    local view = open(ui, "awardLog")
    local function found(query)
        stage.type(view.search, query)
        local names = {}
        for _, row in ipairs(view.peopleRows) do
            names[#names + 1] = row:IsVisible() and row.name:GetText() or nil
        end
        return table.concat(names, ", ")
    end
    for _, query in ipairs({ "Thérion", "THÉRION", "therion", "Théri" }) do
        equal(found(query), "Thérion")
    end
    equal(found("zzz"), "")
    equal(view.peopleEmpty:IsVisible(), true)
end)

page("a page that nobody touches is drawn once a second, and at once for the player", function(core, ui)
    local key, record = race(core, "a", nil, { { core.character, 4 } })
    core.guild.competitions = { [key] = record }
    local drawn = 0
    local function counts(owner, method)
        local run = owner[method]
        replace(owner, method, function(...)
            drawn = drawn + 1
            return run(...)
        end)
    end
    local function during(seconds)
        drawn = 0
        stage.tick(seconds)
        return drawn
    end
    counts(core.competitions, "touch")
    local view = open(ui, "competitions", key)
    equal(during(3), 3)
    drawn = 0
    view:refresh()
    view:refresh()
    equal(drawn, 2)
    -- A result sent by another member is there within the second.
    equal(view.standingRows[1].points:GetText(), "4 pt")
    give(record, core.character, 6, core.platform:serverTime())
    stage.tick(1)
    equal(view.standingRows[1].points:GetText(), "10 pt")
    -- The half second shows what the search of the loot finds.
    view:openForm()
    view.formZone = 1413
    view:show("fishingLoot")
    equal(during(3), 6)
    view = open(ui, "treasury")
    counts(view.table, "set")
    equal(during(3), 3)
    counts(core.awardLog, "update")
    open(ui, "awardLog")
    equal(during(3), 3)
    -- With another size of the window it is laid out at the next half second.
    stage.resize(900, 640)
    drawn = 0
    ui:refresh(nil, true)
    ui:refresh(nil, true)
    equal(drawn, 1)
end)

page("a long title leaves room for the state, 'Nascosta' and the time left", function(core, ui)
    local key, record = race(core, "a", { hidden = true, title = ("Gara lunga "):rep(6) })
    core.guild.competitions = { [key] = record }
    local view = open(ui, "competitions", key)
    for _, width in ipairs({ 360, 480, 640, 800 }) do
        local state = view:raceState(record, core.platform:serverTime())
        local room = width - view:drawTimer(state)
        view:drawTitle(state, width)
        for index = 1, 2 do
            local chip = view.cardChips[index]
            local _, _, _, x = chip:GetPoint(1)
            equal(chip:IsShown(), true)
            assert(x + chip:GetWidth() <= room, ("%d: %d of %d"):format(width, x + chip:GetWidth(), room))
        end
    end
end)
