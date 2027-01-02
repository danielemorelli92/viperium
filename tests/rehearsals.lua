-- Standalone: lua tests/rehearsals.lua (run by scripts/check.sh).
-- Runs every in-game rehearsal (Diagnostica > Prove) in the real addon on the
-- simulated client: each one shows what it promises, raises no error, sends
-- nothing and leaves the SavedVariables as they were.
local Game = assert(loadfile("tests/game.lua"))()
local addon, World = Game.library()
local printed = {}
local game = Game.start(addon, World, {
    guild = true,
    before = function(game)
        function game.env.print(text)
            printed[#printed + 1] = tostring(text)
        end
    end,
})
local client, world, env, runtime = game.client, game.world, game.env, game.runtime
local ui, core, fire = game.ui, game.core, game.fire
-- From here on timers follow the clock, so a toast stays for its seconds. With
-- `only`, a ticker, nothing else of the addon goes on.
local timers = {}
env.C_Timer.After = function(seconds, action)
    timers[#timers + 1] = { at = world.now + seconds, action = action }
end
local function tick(seconds, only)
    for _ = 1, seconds * 2 do
        world.now = world.now + 0.5
        local pending = timers
        timers = {}
        for _, timer in ipairs(pending) do
            if world.now >= timer.at then
                timer.action()
            else
                timers[#timers + 1] = timer
            end
        end
        if not only then
            game.beat()
        elseif not only.cancelled then
            only.fn(only)
        end
    end
    client.settle()
end

-- A stable text of a table, to compare it before and after.
local function dump(value, seen)
    if type(value) ~= "table" then
        return tostring(value)
    end
    seen = seen or {}
    if seen[value] then
        return "cycle"
    end
    seen[value] = true
    local parts = {}
    for key, item in pairs(value) do
        if key ~= "itemReads" then
            parts[#parts + 1] = tostring(key) .. "=" .. dump(item, seen)
        end
    end
    seen[value] = nil
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

-- The saved data without the names and item facts the client gave
-- (ReadCache): real ones that any page would have kept.
local function saved()
    local store = env.ViperiumDB["local"]
    local names = store.readNames
    store.readNames = nil
    local text = dump(env.ViperiumDB)
    store.readNames = names
    return text
end

ui:show()
ui:navigate("diagnostics")
local list = ui.diagnostics.rehearsals
ui.diagnostics.mode = "rehearsals"
ui.diagnostics:refresh()
assert(list.frame:IsShown(), "the list is on the page")
client.errors = {}

local Rehearsal = runtime.Rehearsal
local sends = 0
env.C_ChatInfo.SendAddonMessage = function()
    sends = sends + 1
    return 0
end
env.SendChatMessage = env.C_ChatInfo.SendAddonMessage
env.C_PartyInfo = { InviteUnit = env.C_ChatInfo.SendAddonMessage }
local expected = {
    battleground = "toast",
    dungeon = "toast",
    recipeWanted = "toast",
    craftReady = "toast",
    specializationNew = "toast",
    raceNew = "toast",
    scaglie = "toast",
    order = "popup",
}
local function run(id)
    list:start(id)
    assert(list.message == nil, id .. " starts")
    local stage = list.rehearsal
    assert(not ui.frame:IsShown(), id .. " hides the main window")
    local seen, notice = {}, Rehearsal.cases[id].group == "notices"
    assert(not notice or not stage:visible(), id .. " starts from the bare game")
    for _ = 1, 45 do
        tick(1, stage.ticker)
        assert(
            not (notice and stage:visible() and stage.strip:IsShown()),
            id .. " covers nothing of the game"
        )
        seen.strip = seen.strip or stage.strip:IsShown()
        local gathering = stage.ui.gatheringMap
        if gathering and gathering.frame:IsShown() then
            seen.gathering = true
            if stage.ui.gatheringTaken then
                gathering.frame:Hide()
            end
            stage.ui.gatheringTaken = true
        end
        local whisper = runtime.WhisperWindow.frame
        if whisper and whisper:IsShown() then
            seen.whisper = true
            whisper:Hide()
        end
        local lesson = runtime.GamepadLesson.shown
        if lesson and lesson.shade:IsShown() then
            seen.lesson = true
            lesson.shade:Hide()
        end
        local link = stage.ui.linkWindow
        if link and link.frame:IsShown() then
            seen.link = true
            assert(link.field:GetText() == "https://discord.gg/esempio")
            env.IsControlKeyDown = function()
                return true
            end
            link.field:GetScript("OnKeyDown")(link.field, "C")
        end
        for _, card in ipairs(stage.ui.toasts) do
            seen.toast = seen.toast or card:IsShown()
        end
        if stage.ui.groupAlert and stage.ui.groupAlert:shown() then
            seen.alert = true
            -- Every answer of the card stays on this client.
            local alert = stage.ui.groupAlert
            seen.busy = seen.busy or alert.card.kicker:GetText() == runtime.L.groupAlertBusy
            alert.card.second:Click()
            if alert:offering() then
                alert.card.join:Click()
            else
                alert.card.primary:Click()
            end
        end
        if stage.ui.groupQuick and stage.ui.groupQuick:shown() then
            seen.quick = true
            stage.ui.groupQuick.card.go:Click()
        end
        for name, frame in pairs({
            race = stage.ui.raceHud and stage.ui.raceHud.card,
            overtaking = stage.ui.raceHud and stage.ui.raceHud.overtaking,
            search = stage.ui.groupHud and stage.ui.groupHud.card,
            suspended = stage.suspended,
            withoutData = stage.withoutData,
            pointer = stage.ui.pointer.card,
            walk = stage.ui.dungeonWalk.card,
            recruit = stage.ui.recruitHud and stage.ui.recruitHud.shown,
            recruitCard = stage.ui.recruitHud and stage.ui.recruitHud.card.frame,
            recruitLine = stage.ui.recruitHud
                and stage.ui.recruitHud.lineWindow
                and stage.ui.recruitHud.lineWindow.frame,
            entrance = stage.ui.entrance.card and stage.ui.entrance.card.frame,
            elsewhere = stage.ui.raidElsewhere.card,
            tour = stage.ui.tourCard.frame,
            share = stage.ui.dungeonShare.card and stage.ui.dungeonShare.card.frame,
            wish = stage.ui.wishCard and stage.ui.wishCard.toast,
            wishFull = stage.ui.wishCard and stage.ui.wishCard.chooser,
            window = stage.window,
            lootList = stage.ui.lootDesk.list.frame,
            lootRoll = stage.ui.lootDesk.roll.frame,
            lootStrip = stage.ui.lootDesk.roll.strip,
            masterLoot = stage.ui.lootDesk.strip,
            wheel = runtime.GamepadWheel.frame,
            beside = stage.ui.gearBeside and stage.ui.gearBeside.panel,
            rollHint = stage.ui.rollHint and stage.ui.rollHint.panel,
        }) do
            seen[name] = seen[name] or frame:IsShown()
        end
        if id == "gearBeside" and stage.ui.gearBeside and stage.ui.gearBeside.panel:IsShown() then
            local button = stage.ui.gearBeside.rows[1].wear
            if button:IsVisible() and button:IsEnabled() then
                button:Click()
            end
        end
        if id:find("^loot") then
            -- Everything a member can press while the loot is given.
            local desk = stage.ui.lootDesk
            for _, key in ipairs({ "N", "main" }) do
                local button = desk.roll.parts and desk.roll.parts[key]
                if button and button:IsVisible() then
                    button:Click()
                end
            end
            for _, row in ipairs(desk.list.rows or {}) do
                if row.button:IsVisible() then
                    row.button:Click()
                    break
                end
            end
            local names = desk.picker.frame and desk.picker.frame:IsShown() and desk.picker.names
            if names then
                names[1]:Click()
            end
        end
        for _, message in ipairs(client.errors) do
            error(id .. ": " .. message)
        end
    end
    if Rehearsal.cases[id].group == "scenes" then
        assert(stage.window:IsShown(), id .. " opens the page window")
        for page in pairs(stage.window.items) do
            stage:openPage(page)
            tick(1, stage.ticker)
            assert(stage.window.views[page].pane:IsShown(), id .. " shows " .. page)
        end
    end
    for _, message in ipairs(client.errors) do
        error(id .. ": " .. message)
    end
    if expected[id] then
        assert(stage.shown == expected[id], id .. " is shown as " .. tostring(stage.shown))
    end
    if notice then
        assert(stage.strip:IsShown() or stage:visible(), id .. " offers the way back at the end")
        assert(stage.sign:IsShown() ~= stage.strip:IsShown(), id .. " says that the data is invented")
    end
    -- Opening Viperium as usual ends the rehearsal, on the list.
    ui:toggle()
    assert(ui.frame:IsShown() and stage.ticker == nil and stage.case == nil, id .. " ends")
    assert(not stage:visible() and not stage.strip:IsShown() and not stage.sign:IsShown())
    assert(not (stage.window and stage.window:IsShown()))
    assert(list.frame:IsVisible(), id .. " goes back to the list")
    return seen
end

local wanted = {
    pointer = { "pointer" },
    entrance = { "entrance" },
    raidElsewhere = { "elsewhere" },
    dungeonShare = { "share" },
    questTour = { "tour" },
    dungeonWalk = { "walk" },
    dungeonWalkLong = { "walk" },
    dungeonNeeded = { "alert" },
    dungeon = { "alert" },
    battleground = { "alert" },
    questHelp = { "alert" },
    groupBusy = { "alert", "busy" },
    groupQuick = { "quick" },
    groupSearch = { "alert", "search" },
    outsideSearch = { "search" },
    gathering = { "gathering" },
    gearBeside = { "beside" },
    rollHint = { "rollHint" },
    wishSaved = { "wish" },
    wishFull = { "wishFull" },
    guildLink = { "link" },
    whisperLine = { "whisper" },
    whisperAnswer = { "whisper" },
    wheel = { "wheel" },
    gamepadLesson = { "lesson" },
    recruitInvite = { "recruitCard" },
    recruitBox = { "recruitLine" },
    recruitTurn = { "recruit" },
    recruitAnswer = { "recruit", "recruitCard" },
    recruitWelcome = { "recruit", "recruitCard" },
    recruitHelper = { "recruit", "recruitCard" },
    recruitLast = { "recruit", "recruitCard" },
    lootReserved = { "lootList", "lootRoll" },
    lootFree = { "lootList", "lootRoll" },
    lootWatched = { "lootList", "lootStrip" },
    lootMaster = { "lootList", "lootRoll" },
    lootRecord = { "lootList" },
    masterLootOff = { "masterLoot" },
    race = { "race", "overtaking", "toast" },
    raceLate = { "race" },
    suspended = { "suspended" },
    withoutData = { "withoutData" },
}
run("fullGuild")
local before = saved()
sends = 0
local notices, scenes, listed = 0, 0, {}
for _, id in ipairs(Rehearsal.order) do
    assert(not listed[id], id .. " is in the list once")
    listed[id] = true
    local case = assert(Rehearsal.cases[id], id .. " is in the list and has no rehearsal")
    local text = runtime.L.rehearsalCases[case.id]
    assert(type(text) == "table" and text[1] and text[2], case.id .. " has its texts")
    local seen = run(case.id)
    for _, name in ipairs(wanted[case.id] or case.group == "notices" and { "toast" } or { "window" }) do
        assert(seen[name], case.id .. " shows its " .. name .. ": " .. list.rehearsal:status())
    end
    notices = notices + (case.group == "notices" and 1 or 0)
    scenes = scenes + (case.group == "scenes" and 1 or 0)
    -- "Cancella le prove" empties the invented guild and nothing else.
    list.clear:Click()
    assert(list.message ~= runtime.L.rehearsalNothingLeft, case.id .. " had something to remove")
    assert(not dump(list.rehearsal.core.guild):find("Player-0-", 1, true), case.id .. " is removed")
    assert(next(list.rehearsal.core.settings.notices) == nil, case.id .. " leaves no notice")
    list.clear:Click()
    assert(list.message == runtime.L.rehearsalNothingLeft, case.id .. " is removed once")
    assert(saved() == before, case.id .. " leaves the saved data untouched")
    assert(sends == 0, case.id .. " sends nothing")
end
for id in pairs(runtime.L.rehearsalCases) do
    assert(Rehearsal.cases[id], id .. " has texts but no rehearsal")
end
for id in pairs(Rehearsal.cases) do
    assert(listed[id], id .. " has no place in Rehearsal.order")
end

-- Collezione follows the row that is clicked and the names that arrive late.
list:start("collection")
local collection = list.rehearsal.window.views.collection
assert(collection.count:GetText() == runtime.L.specialObtained:format(2, 8))
assert(collection.list:IsShown() and not collection.current and not collection:shellPath())
collection:choose("all")
local function openReward(key)
    collection:select(nil)
    for _, row in ipairs(collection.listRows) do
        if row:IsShown() and row.key == key then
            row:Click()
        end
    end
    assert(collection.current.special.key == key and not collection.list:IsShown(), key)
end
openReward("cortelloBag")
assert(collection.actions[1][1] == runtime.L.experienceTrack)
openReward("compass")
assert(not collection.actions and #collection:shellPath() == 2)
openReward("sleepingBag")
assert(collection.actions[2][1] == runtime.L.questLeadMap.ready)
assert(
    collection.facts:GetText():find("37,4 · 50,7", 1, true)
        or collection.facts:GetText():find("37.4", 1, true)
)
openReward("stopwatch")
assert(collection.current.map ~= nil and collection.actions[2][1] == runtime.L.questLeadMap.active)
openReward("disguise")
assert(collection.status:GetText() == runtime.L.specialPiecesHeld:format(1, 6))
local parts = collection.steps.rows
assert(parts[4]:IsShown() and parts[4].title:GetText():find("6 × ", 1, true) == 1)
assert(parts[3].state:GetText() == runtime.L.stepDone and parts[4].state:GetText() ~= runtime.L.stepDone)
assert(parts[4].meta:GetText() == runtime.L.specialQuests.disguise.pieces)
assert(not collection.actions)
openReward("sleepingBag")
collection.requested[211527] = true
collection:itemInfoUpdated(211527)
assert(collection.name:GetText() == collection:itemName(collection.current))
list.rehearsal:finish(true)

-- Panoramica asks for the raid, the pieces in the bags and the new version. The
-- answer takes its line away, and what is followed there is not followed for real.
do
    list:start("homeWaiting")
    local stage = list.rehearsal
    local home, kept = stage.window.views.overview, saved()
    local function lines()
        local count = 0
        for _, row in ipairs(home.waiting) do
            count = count + (row:IsShown() and 1 or 0)
        end
        return count
    end
    assert(lines() == 3)
    home.guides:follow(runtime.Guides.id("dungeon", "maraudon"), true)
    home.waiting[1].go:Click()
    local calendar = stage.window.views.calendar
    assert(stage.page == "calendar" and calendar.screen == "detail")
    calendar.answers.C:Click()
    stage:openPage("overview")
    home:refresh(true)
    assert(lines() == 2, "the raid has its answer")
    assert(saved() == kept)
    stage:finish(true)
end

-- A new character: the first steps on top, then the zone of its level, whatever
-- it follows; from level 56 the road to the best pieces.
do
    list:start("homeFirst")
    local stage, L, kept = list.rehearsal, runtime.L, saved()
    local home, sandbox = stage.window.views.overview, stage.core
    local function rows(of)
        local titles = {}
        for _, row in ipairs(of) do
            titles[#titles + 1] = row:IsShown() and row.entry.id or nil
        end
        return table.concat(titles, " ")
    end
    assert(rows(home.stepRows) == "bank professions mailbox auction guides discord", rows(home.stepRows))
    assert(rows(home.dataRows) == "" and home.stepHead:IsShown() and not home.dataHead:IsShown())
    assert(not (home.followNone and home.followNone:IsShown()), "the guides are asked for once")
    assert(home.followHead.title:GetText() == L.homeNow and home.lead:IsShown())
    assert(home.lead.data.page == "rewardExperience" and home.lead.data.target.id == 1442)
    assert(home.lead.data.text == "Livelli 15–27 · circa 15 missioni adatte", home.lead.data.text)
    for _, card in ipairs(home.discovered) do
        assert(not card:IsShown() or card.data.target ~= home.lead.data.target, "the zone is there once")
    end
    home.stepRows[6].go:Click()
    assert(rows(home.stepRows) == "bank professions mailbox auction guides")
    home.stepRows[5].go:Click()
    assert(home.settings ~= nil, "the choice of the guides")
    local dungeon = runtime.Guides.id("dungeon", "maraudon")
    home.guides:follow(dungeon, true)
    home:refresh(true)
    assert(rows(home.stepRows) == "bank professions mailbox auction")
    assert(home.followHead.title:GetText() == L.homeFollowing)
    local card = {
        kind = "bis",
        title = "x",
        page = "bisRoad",
        count = runtime.WishParts.progress({ done = 12, total = 17 }),
    }
    assert(card.count == "12 pezzi su 17")
    assert(runtime.WishParts.progress({ done = 1, total = 17 }) == "1 pezzo su 17")
    runtime.BisRoad.of(sandbox).card = function()
        return card
    end
    for _, followed in ipairs({ true, false }) do
        home.guides:follow(dungeon, followed)
        for _, level in ipairs({ 10, 24, 50, 55, 56, 60 }) do
            sandbox.groups.level = function()
                return level
            end
            home:refresh(true)
            assert(home.lead.data.page == (level < 56 and "rewardExperience" or "bisRoad"), level)
            assert(home.followHead.title:GetText() == (followed and L.homeFollowing or L.homeNow))
        end
    end
    -- No zone known: no card, and never the road of level 60.
    sandbox.groups.level = function()
        return 24
    end
    stage:setActivities({ quests = {}, dungeons = {}, zones = {} })
    home:refresh(true)
    assert(not home.lead:IsShown() and not home.followHead:IsShown())
    home.stepHead.link:Click()
    assert(rows(home.stepRows) == "" and not home.stepHead:IsShown())
    assert(rows(home.dataRows) == "bank mailbox auction" and home.dataHead:IsShown())
    assert(home.followNone:IsShown(), "the invitation is back")
    assert(saved() == kept)
    stage:finish(true)
end

-- «Indossa» only pretends: the pieces go on one after the other, the ring that
-- the game refuses stays in the bags and the page says what to do.
do
    local equipped = 0
    env.C_Item.EquipItemByName = function()
        equipped = equipped + 1
    end
    list:start("gearAtHand")
    local stage, L = list.rehearsal, runtime.L
    local board = stage.window.views.upgrades.board
    assert(stage.page == "upgrades" and board.model.ready == 3 and board.model.much == 2)
    local on = {}
    while board.model.ready > 1 do
        local slot = board.slot
        assert(not on[slot] and board.guide.label:GetText() == L.equipmentWear)
        on[slot] = board.chosen.id
        board.guide:Click()
        assert(not board.guide:IsEnabled(), slot .. " is asked for once")
        tick(2, stage.ticker)
        assert(board.slot ~= slot and board.model.bySlot[slot].worn.id == on[slot], slot .. " is on")
    end
    board.guide:Click()
    tick(4, stage.ticker)
    assert(board.slot == "Finger1Slot" and board.guide:IsEnabled() and board.model.ready == 1)
    assert(board.place:GetText() == L.equipmentNotWorn)
    -- The one in the bank has nothing to press.
    board:select("ShoulderSlot")
    assert(board.place:GetText() == L.equipmentInBank and not board.guide:IsShown())
    -- Another try at the same rehearsal starts again from its three pieces.
    stage:open("gearAtHand")
    assert(board.model.ready == 3 and board.slot ~= "Finger1Slot" and board.asked == nil)
    assert(equipped == 0, "no real piece moves")
    stage:finish(true)
end

-- Behind the raid that waits for an answer the agenda has an event for each.
do
    list:start("raidAnswer")
    local calendar, captions = list.rehearsal.window.views.calendar, {}
    assert(calendar.screen == "detail" and calendar.answers.C:IsEnabled())
    calendar.detailBack:Click()
    for index, row in ipairs(calendar.eventButtons) do
        captions[index] = row:IsShown() and row.answer.label:GetText() or nil
    end
    local text = table.concat(captions, ", ")
    assert(text == "Ci sei, Apri la gara, In lista d’attesa, Ci sei, Rispondi", text)
    list.rehearsal:finish(true)
end

-- A new character finds what to learn and the dungeon to aim at.
list:start("specialization")
do
    local view = list.rehearsal.window.views.rewardRecipeMaterials
    local Spec, stage = runtime.Specializations, list.rehearsal.core
    local page = view.specialization
    local guide = Spec.read(stage, "weaponsmith")
    -- First the choice, then the guide of what was chosen, which Guidami follows.
    assert(view.chapter == 2 and not page.key and page.choice.frame:IsShown())
    assert(page.choice.columns[1].box:IsShown() and not view.guidamiState.special)
    page.choice.columns[2].press()
    assert(Spec.followed(stage, 164) == "weaponsmith" and page.key == "weaponsmith")
    assert(not page.choice.frame:IsShown() and view.guidamiState.special == "weaponsmith")
    assert(view.guideToggle:IsShown())
    assert(guide.state == "started" and guide.next.note == runtime.L.guideRank:format(1, 4))
    -- Blacksmithing and Mining share the page: each path opens as it is asked for.
    view:showSkill(186, "darkIron")
    assert(view.chapter == 2 and page.key == "darkIron")
    -- The card of the followed one goes back to it; "Cambia scelta" compares.
    page.cards[1]:Click()
    assert(page.key == "weaponsmith")
    page.change:Click()
    assert(page.choice.frame:IsShown())
    page.choice.back:Click()
    assert(page.key == "weaponsmith")
    -- Another path opens the choice it is in.
    view:showSkill(164, "armorsmith")
    assert(page.choice.frame:IsShown())
    page.choice.columns[1].press()
    assert(page.key == "armorsmith" and view.guidamiState.special == "armorsmith")
end
list.rehearsal:finish(true)

list:start("firstProfession")
local professions = list.rehearsal.window.views.rewardRecipeMaterials
assert(professions.learning.frame:IsShown() and not professions.choiceMessage:IsShown())
assert(professions.learning.rows[1].chip:IsShown() and #professions.learning.rows == 12)
list.rehearsal:finish(true)
list:start("firstDungeon")
local adventures = list.rehearsal.window.views.activities
assert(adventures.key == "ragefireChasm" and adventures.planned.level == 5)
local _, levels = runtime.DungeonCatalogue.forLevel(5)
assert(adventures.subtitle:GetText():find(runtime.L.activityGoalLevels:format(levels[1] - 5), 1, true))
assert(not adventures.empty:IsShown())
list.rehearsal:finish(true)

list:start("dungeonPlan")
adventures = list.rehearsal.window.views.activities
local plan = adventures.selected.plan
assert(plan.steps == 5 and plan.groups[1].done == 2 and #plan.deliver == 1)
assert(adventures.chapter == "quests")
assert(adventures.quests.ready.strip.title:GetText() == runtime.L.planBefore)
assert(adventures.quests.plan == plan and adventures.quests.rows[1].heading)
list.rehearsal:finish(true)

list:start("questPiece")
do
    local guide = list.rehearsal.window.views.upgrades.guide
    local states = runtime.L.dungeonQuestStates
    local now = guide.data.next
    assert(now.note == states.active and now.buttons[1][1] == runtime.L.dungeonQuestGate)
    assert(now.meta:find("Moira Bronzebeard: 0/1", 1, true) and now.meta:find("Blackrock Depths", 1, true))
end
list.rehearsal:finish(true)

list:start("questSpace")
do
    local page = list.rehearsal.window.views.rewardExperience.space
    assert(page.title:GetText() == runtime.L.tours.space.places:format(38, 40))
    assert(page.rows[3]:IsShown() and page.rows[1].mission.id == 8365)
    page.pause = 0
    page.rows[1].drop:Click()
    assert(page.confirm:IsShown())
    page.confirm.buttons[1]:Click()
    assert(page.rows[3]:IsShown() and not page.confirm:IsShown())
    page.rows[1].drop:Click()
    page.confirm.buttons[2]:Click()
    assert(not page.rows[3]:IsShown() and page.rows[1].mission.id == 1707)
    page.pause = nil
end
list.rehearsal:finish(true)

list:start("dungeonQuest")
local quests = list.rehearsal.window.views.dungeonQuests
assert(quests.quest == 7067 and quests.detail:IsShown() and not quests.list:IsShown())
assert(quests.steps.next == 2 and #quests.with == 1 and #quests.without == 1)
quests:choose(nil)
assert(quests.list:IsShown() and #quests.rows > 6)
list.rehearsal:finish(true)

-- The wait of the zone ends by itself: the button that comes on is heard once.
do
    list:start("recruitTurn")
    local stage, played = list.rehearsal, 0
    local api = stage.core.platform.api
    stage:replace(api, "SOUNDKIT", { ALARM_CLOCK_WARNING_3 = 1 })
    stage:replace(api, "PlaySound", function()
        played = played + 1
        return true
    end)
    tick(4, stage.ticker)
    assert(played == 0 and stage.core.recruiting:status().kind == "wait")
    tick(26, stage.ticker)
    assert(played == 1, played)
    list.rehearsal:finish(true)
end

-- The start of a campaign is heard once, by who starts it, and so is each message, unless
-- the sounds are off.
do
    list:start("recruitTurn")
    local stage = list.rehearsal
    tick(3, stage.ticker)
    local hud, service, api = stage.ui.recruitHud, stage.core.recruiting, stage.core.platform.api
    local played, has = {}, true
    stage:replace(api, "SOUNDKIT", { QUEST_SESSION_ACTIVATE = 1, PVP_ENTER_QUEUE = 2 })
    stage:replace(api, "PlaySound", function(id)
        played[#played + 1] = id
        -- Of a sound that it has not the client says nothing.
        return (id ~= 1 or has) or nil
    end)
    hud:setStyle("bar")
    local function start(alone)
        service:leave()
        service.campaign, played = nil, {}
        hud:join(alone)
        assert(service:active())
        return table.concat(played, ",")
    end
    assert(start() == "1")
    hud:join()
    assert(#played == 1, "already in")
    has = false
    assert(start() == "1,2", "the next one where the first is missing")
    assert(start(true) == "1,2", "alone too")
    local style = runtime.NoticeCard.style(stage.core, true)
    style.mute = true
    assert(start() == "", "sounds off")
    style.mute = nil
    -- Another for each message, only when it leaves.
    stage.core.platform.api.SOUNDKIT.UI_MAP_WAYPOINT_CHAT_SHARE = 3
    local answer
    service.send = function()
        return answer
    end
    local status = service.status
    service.status = function(...)
        local state = status(...)
        state.kind, state.left, state.total = "mine", 5, 10
        return state
    end
    hud:tick()
    hud.shown.send:Click()
    assert(table.concat(played, ",") == "3")
    answer = "recruitNotYourTurn"
    hud.shown.send:Click()
    assert(#played == 1, "nothing left")
    -- The button that comes on is heard once for each time that the zone opens.
    api.SOUNDKIT.ALARM_CLOCK_WARNING_3 = 4
    local kind, map = "wait", 1454
    service.status = function(...)
        local state = status(...)
        state.kind, state.map, state.left, state.total = kind, map, 5, 10
        state.last = stage.guests[1]
        state.member = { guid = stage.guests[1] }
        return state
    end
    local function heard(now, where)
        kind, map, played = now, where or map, {}
        hud:tick()
        hud:tick()
        return table.concat(played, ",")
    end
    assert(heard("wait") == "" and heard("mine") == "4", "the wait is over")
    assert(heard("other") == "" and heard("mine") == "", "the turn comes back")
    assert(heard("arriving", 1413) == "" and heard("mine") == "4", "another zone")
    stage.combat = true
    assert(heard("wait") == "" and heard("mine") == "", "a fight")
    stage.combat = false
    assert(heard("mine") == "4", "after the fight")
    service.send, service.status = nil, nil
    list.rehearsal:finish(true)
end

-- The round button moves also while the zone waits, and moving it sends nothing.
do
    list:start("recruitTurn")
    local stage = list.rehearsal
    tick(3, stage.ticker)
    local hud, service = stage.ui.recruitHud, stage.core.recruiting
    hud:setStyle("round")
    local frame, sent = hud.shown, 0
    local handle = frame.handle
    service.send = function()
        sent = sent + 1
    end
    local function press(drag)
        handle:GetScript("OnMouseDown")(handle)
        if drag then
            handle:GetScript("OnDragStart")(handle)
            assert(frame.dragging)
            handle:GetScript("OnDragStop")(handle)
        end
        handle:Click()
    end
    assert(service:status().kind == "wait" and handle:IsEnabled())
    press(true)
    press(false)
    assert(sent == 0, "the zone waits")
    assert(frame.wait:IsShown() and frame.track:IsShown() and not frame.ready:IsShown())
    local status = service.status
    service.status = function(...)
        local state = status(...)
        state.kind, state.left, state.total = "mine", 5, 10
        return state
    end
    hud:tick()
    assert(frame.ready:IsShown() and not frame.wait:IsShown(), "a smooth ring for the turn")
    press(true)
    assert(sent == 0, "a drag sends nothing")
    press(false)
    assert(sent == 1, "a click sends")
    service.send, service.status = nil, nil
    list.rehearsal:finish(true)
end

-- The register of the texts: a line says what that change wrote, also when the same
-- text was changed again later.
do
    list:start("recruitPage")
    local stage = list.rehearsal
    local service, view = stage.core.recruiting, stage.window.views.recruiting
    local edits = service:table("edits")
    local first = edits[1]
    edits[#edits + 1] = {
        key = first.key,
        at = stage.core.platform:serverTime() - 60,
        actor = first.actor,
        text = "a later text",
    }
    view.screen = "changes"
    view:refresh()
    local seen, rows = {}, {}
    for _, row in ipairs(view.tabs.changes.table.rows) do
        if row:IsShown() and row.entry.key == first.key then
            rows[#rows + 1] = row
        end
    end
    assert(#rows == 2 and rows[1].entry.after == "a later text")
    local theme, texts = runtime.Theme, runtime.L.recruit
    local shown = theme.showTooltip
    theme.showTooltip = function(_, title, lines)
        seen = { title, lines[1], lines[2] }
    end
    rows[2]:GetScript("OnEnter")(rows[2])
    assert(seen[1] == texts.registerNames[first.key])
    assert(seen[2] == texts.registerNow:format(first.text))
    assert(seen[3] == texts.registerBefore:format(texts.defaults[first.key]))
    rows[1]:GetScript("OnEnter")(rows[1])
    assert(seen[3] == texts.registerBefore:format(first.text))
    theme.showTooltip = shown
    list.rehearsal:finish(true)
end

-- Who answers waits for the end of a fight or of a dungeon: the button beside the
-- minimap says how many they are.
do
    list:start("recruitAnswer")
    local stage = list.rehearsal
    tick(3, stage.ticker)
    local hud, api = stage.ui.recruitHud, stage.core.platform.api
    local card = hud.card.frame
    assert(card:IsShown() and hud.waiting == 1)
    assert(card:GetFrameStrata() == "FULLSCREEN", "before our window")
    local function during(what, set)
        set(true)
        hud:tick()
        assert(not card:IsShown() and hud.waiting == 1, what)
        set(false)
        hud:tick()
        assert(card:IsShown(), what)
    end
    during("a fight", function(on)
        stage.combat = on
    end)
    -- Lines that arrive in a fight are one card after it, with the last and one sound.
    local service, rings = stage.core.recruiting, 0
    local entry = service:cards()[1].contact
    entry.rung = nil
    stage:replace(api, "SOUNDKIT", { UI_BNET_TOAST = 1 })
    stage:replace(api, "PlaySound", function()
        rings = rings + 1
        return true
    end)
    stage.core.noticeSoundAt = nil
    stage.combat = true
    for _, text in ipairs({ "ciao", "ci siete?", "ultima riga" }) do
        service:whispered(text, entry.name, "", nil, false)
        hud:tick()
    end
    assert(rings == 0 and not card:IsShown())
    stage.combat = false
    hud:tick()
    hud:tick()
    assert(rings == 1 and hud.waiting == 1)
    assert(card.lines[1]:GetText():find("ultima riga", 1, true))
    during("a dungeon", function(on)
        stage:replace(api, "IsInInstance", function()
            return on
        end)
    end)
    tick(10, stage.ticker)
    assert(card.lines[2]:GetText() == runtime.L.recruit.unwritten and card.lines[2]:IsShown())
    -- Who the player talks with is a line above, and who is new the card under them.
    tick(30, stage.ticker)
    local first, second = card.talks[1], card.talks[2]
    assert(first:IsShown() and second:IsShown() and card.box:IsShown() and hud.waiting == 4)
    assert(card.count:GetText() == runtime.L.recruit.more:format(1))
    assert(first.text:GetText() == "" and second.text:GetText() ~= "", "only who came back is quoted")
    -- A fourth conversation has no line: it is in the count, and silent until it has one.
    local at, extra = service.core.platform:serverTime(), nil
    for index, called in ipairs({ "Oren Dusk", "Mira Fen" }) do
        extra = { name = called, state = "written", by = service.core.character, at = at, changed = at }
        extra.from, extra.wrote, extra.talk, extra.again = extra.by, at, at + index, at
        service:contacts()[called:lower()] = extra
    end
    hud:tick()
    assert(card.talks[3]:IsShown() and not extra.rung and hud.waiting == 6)
    assert(card.count:GetText() == runtime.L.recruit.more:format(2))
    service:hide(card.talks[3].contact)
    hud:tick()
    assert(card.talks[3].contact == extra and extra.rung)
    service:hide(extra)
    hud:tick()
    local name = second.contact.name
    first.close:Click()
    assert(first.contact.name == name and not second:IsShown() and card.box:IsShown())
    list.rehearsal:finish(true)
end

-- "Invita" gives the line for the chat: Ctrl+C leaves the keys to the game, and the
-- answer of the game closes the window.
do
    list:start("recruitBox")
    local stage = list.rehearsal
    tick(3, stage.ticker)
    local hud, texts = stage.ui.recruitHud, runtime.L.recruit
    local window, service = hud.lineWindow, stage.core.recruiting
    local contact = hud.inviting.contact
    local text = window.field:GetText()
    assert(text == "/ginvite (" .. contact.name .. ")" and window.frame:IsShown())
    assert(contact.state == "taken" and contact.by == stage.core.character)
    assert(window.hint:GetText() == texts.inviteHint)
    -- Enter before copying, and a key typed by mistake, leave the line as it is.
    window.field:GetScript("OnEnterPressed")(window.field)
    window.field:SetText("x")
    assert(window.frame:IsShown() and window.field:GetText() == text)
    env.IsControlKeyDown = function()
        return true
    end
    window.field:GetScript("OnKeyDown")(window.field, "C")
    tick(3, stage.ticker)
    assert(window.frame:IsShown() and window.hint:GetText() == texts.inviteCopied)
    assert(not window.field:HasFocus(), "Enter opens the chat")
    tick(12, stage.ticker)
    assert(contact.state == "invited" and hud.inviting == nil)
    assert(not window.frame:IsShown())
    -- The game says that they are in another guild.
    stage:replace(stage.core.platform.api, "ERR_ALREADY_IN_GUILD_S", "%s: altra gilda")
    hud:invite(contact)
    tick(2, stage.ticker)
    service:systemLine(contact.name .. ": altra gilda")
    hud:tick()
    assert(window.hint:GetText() == texts.states.otherGuild and window.frame:IsShown())
    tick(2, stage.ticker)
    assert(not window.frame:IsShown())
    -- With the invites to Discord the same window works as before.
    window:open("D", "https://discord.gg/esempio")
    window.field:GetScript("OnKeyDown")(window.field, "C")
    tick(2, stage.ticker)
    assert(not window.frame:IsShown())
    env.IsControlKeyDown = nil
    list.rehearsal:finish(true)
end

-- What a rehearsal invents ends with it: the party, the journal and what the
-- pages were told to show are not there in the next one.
do
    for _, id in ipairs({ "helpMates", "guildBoard", "raidSquad", "dungeonQuest" }) do
        list:start(id)
        list.rehearsal:finish(true)
    end
    list:start("outsideSearch")
    local stage = list.rehearsal
    local views, api = stage.window.views, stage.core.platform.api
    assert(not api.C_QuestLog.IsOnQuest(7067) and api.UnitName == env.UnitName)
    assert(views.groups.help.service.done == nil and #views.groups.help.service.found == 0)
    assert(rawget(views.groups.help.service, "advance") == nil)
    local squads = runtime.Squads.of(stage.core)
    assert(rawget(squads, "advance") == nil and next(squads.fits) == nil)
    -- The two from outside take the last places of the invented party.
    tick(15, stage.ticker)
    local party = stage.core.outside:party()
    assert(#party == 4 and party[4].name == "Rokhan Vale" and party[4].level == 60)
    stage:finish(true)
end

-- Every page can be reached from the rail, also in the smallest window.
do
    local width, height = ui.frame:GetSize()
    for _, size in ipairs({ runtime.Theme.sizes.window, runtime.Theme.sizes.minimumWindow }) do
        ui.frame:SetSize(size[1], size[2])
        list:start("emptyGuild")
        local window = list.rehearsal.window
        for page, item in pairs(window.items) do
            assert(
                item:GetBottom() > window:GetBottom(),
                page .. " is outside a window " .. size[2] .. " high"
            )
        end
        list.rehearsal:finish(true)
    end
    ui.frame:SetSize(width, height)
end

-- A rehearsal that stops with an error still ends with its window.
do
    local case, stage = Rehearsal.cases.emptyGuild, list.rehearsal
    local real = case.run
    function case.run()
        stage:openPage("competitions")
        error("stopped")
    end
    assert(not pcall(list.start, list, "emptyGuild"))
    case.run = real
    assert(stage.window:IsShown() and stage.case == case)
    stage.window:Hide()
    assert(stage.case == nil, "closed with its window")
    ui:show()
end

-- Reputazioni stays behind its panel for the time of the rehearsal.
list:start("reputationsLoading")
local reputations = list.rehearsal.window.views.reputations
for _ = 1, 5 do
    client.settle(1)
end
assert(reputations.loading.pane:IsShown() and reputations.stage:GetAlpha() == 0)
for _ = 1, 60 do
    client.settle(1)
end
assert(reputations.steady and not reputations.loading.pane:IsShown() and reputations.stage:GetAlpha() == 1)
list.rehearsal:finish(true)

-- Notices the player turned off stay off, and the strip says why.
core.settings.noticePreferences.announcements = "off"
list:start("announcement")
tick(8, list.rehearsal.ticker)
assert(list.rehearsal.strip:IsShown())
assert(list.rehearsal:status() == runtime.L.rehearsalShown.off)
core.settings.noticePreferences.announcements = nil
list.rehearsal:finish(true)

-- An option turned off stays off in the rehearsal: the race window is not
-- drawn, and the strip says why.
core.settings.raceHud = false
list:start("race")
assert(list.rehearsal.core.settings.raceHud == false)
tick(8, list.rehearsal.ticker)
assert(list.rehearsal:status() == runtime.L.rehearsalRaceOff)
core.settings.raceHud = nil
list.rehearsal:finish(true)

-- Pointing at an ability of the dungeon window shows its advice.
ui.dungeonWalk:arrive("sunkenTemple", "Lair of the Chosen")
local ability = ui.dungeonWalk.card.abilities[1]
assert(ability:IsShown() and type(ability.advice) == "string")
ability:GetScript("OnEnter")(ability)
ability:GetScript("OnLeave")(ability)
ui.dungeonWalk:leave()

-- The strategy of a boss still to reach takes the place of the map, and back.
do
    local walk = ui.dungeonWalk
    local card = walk.card
    walk:record().dungeonWalk = nil
    walk:arrive("alcazPrison", "")
    assert(card.map.pane:IsShown() and card.peek:IsShown() and not card.abilities[1]:IsShown())
    card.peek:Click()
    assert(card.abilities[1]:IsShown() and card.face:IsShown() and not card.way:IsShown())
    card.peek:Click()
    assert(card.way:IsShown() and not card.abilities[1]:IsShown())
    -- The other floor and its bosses can be looked at from anywhere.
    card.floors[2]:Click()
    assert(walk.floor == "lower" and card.map.pane:IsShown())
    walk.view = 257016
    walk:refresh()
    assert(card.title:GetText() == "Katerina the Cleaner" and card.abilities[1]:IsShown())
    card.peek:Click()
    assert(walk.floor == "lower" and card.map.pane:IsShown())
    card.floors[1]:Click()
    assert(walk.floor == nil)
    card.peek:Click()
    walk:finish()
    assert(card.way:IsShown() and not card.abilities[1]:IsShown(), "the next boss starts from the map")
    for _ = 1, 4 do
        walk:finish()
    end
    assert(walk.plan.step == nil and card.way:IsShown() and not card.peek:IsShown())
    walk:leave()
    walk:record().dungeonWalk = nil
end

-- Old Ironbark: two names side by side are parted, the card says how the step ends, and
-- his words close it. A line the client keeps secret changes nothing.
do
    local walk, card = ui.dungeonWalk, ui.dungeonWalk.card
    walk:record().dungeonWalk = nil
    walk:arrive("direMaulEast", "")
    walk:choose("all")
    for _ = 1, 4 do
        walk:finish()
    end
    walk:refresh()
    assert(walk.plan.step.id == "ironbark" and card.ending:IsShown())
    walk:heard(nil)
    walk:heard("At last... Freed from his cursed grasp!")
    assert(walk.plan.step.id == "ironbark")
    walk:heard("Ironbark the Redeemed bashes the door in.")
    assert(walk.plan.step.id ~= "ironbark" and walk.plan.step.id == "alzzin")
    walk:handed(5525)
    walk:leave()
    walk:record().dungeonWalk = nil
end

-- With the option off the way in opens nothing; the button beside the minimap
-- still does, and the next way in is closed again.
do
    local walk, key = ui.dungeonWalk, "alcazPrison"
    local settings = ui.core.settings
    local chosen = settings.dungeonWalk
    walk:record().dungeonWalk = nil
    settings.dungeonWalk = false
    walk:arrive(key, "Maximum Security")
    walk:pulled(3409)
    walk:ended(3409, nil, false)
    assert(walk.key == key and not walk.card:IsShown(), "opened with the option off")
    walk.look = function() end
    walk:open(key)
    walk.look = nil
    assert(walk.card:IsShown(), "opened by hand")
    walk:leave()
    walk:arrive(key, "")
    assert(not walk.card:IsShown())
    walk:leave()
    settings.dungeonWalk = nil
    walk:arrive(key, "")
    assert(walk.card:IsShown(), "on by default")
    walk:leave()
    settings.dungeonWalk = chosen
    walk:record().dungeonWalk = nil
end

-- A boss with phases: a click shows each, a new fight starts from the first.
do
    local walk = ui.dungeonWalk
    local card, key = walk.card, "alcazPrison"
    walk:record().dungeonWalk = nil
    walk:arrive(key, "Maximum Security")
    walk:pulled(3409)
    local first = card.abilities[1].title
    assert(card.phases[2]:IsShown() and card.phase:IsShown() and not card.phases[3])
    card.phases[2]:Click()
    assert(card.abilities[1].title ~= first and card.phase:GetText():find("Blazeroar", 1, true))
    walk:refresh()
    assert(walk.phase == 2, "an update keeps the phase")
    walk:ended(3409, nil, false)
    walk:pulled(3409)
    assert(card.abilities[1].title == first, "a new fight starts from the first phase")
    walk:ended(3409, nil, true)
    assert(not card.phases[1]:IsShown() and not card.phase:IsShown())
    walk:leave()
    walk:record().dungeonWalk = nil
end

-- The size and the transparency: from the corner and from the line of its own,
-- within their limits, and kept for the next time.
do
    local walk = ui.dungeonWalk
    local card, kept = walk.card, walk:saved()
    local width, clear = kept.width, kept.clear
    kept.width, kept.clear = nil, nil
    walk:arrive("sunkenTemple", "Lair of the Chosen")
    local start = card:GetWidth()
    assert(not card.clearRow:IsShown())
    card.tune:Click()
    assert(card.clearRow:IsShown())
    card.clearRow.more:Click()
    assert(kept.clear == 10)
    for _ = 1, 20 do
        walk:resize(walk:measures() - 20)
        walk:fade((kept.clear or 0) + 10)
    end
    assert(card:GetWidth() == 232 and kept.clear == 70, "the limits")
    assert(not card.clearRow.more:IsEnabled())
    assert(math.abs(card.map.opacity - 0.3) < 0.001 and card.step:GetAlpha() == 0.6)
    walk:fade(0)
    assert(kept.clear == nil and card.map.opacity == 1)
    card.tune:Click()
    assert(not card.clearRow:IsShown())

    -- 60 to the right, then nothing more after the button is up.
    local cursor, x = env.GetCursorPosition, 500
    env.GetCursorPosition = function()
        return x, 300
    end
    local grip, left = card.grip, card:GetLeft()
    grip:GetScript("OnMouseDown")(grip, "LeftButton")
    x = 560
    grip:GetScript("OnUpdate")(grip, 0.02)
    assert(kept.width == 292 and math.abs(card:GetLeft() - left) < 1, "the left side stays")
    grip:GetScript("OnMouseUp")(grip, "LeftButton")
    assert(grip:GetScript("OnUpdate") == nil)
    env.GetCursorPosition = cursor
    walk:leave()
    walk:arrive("sunkenTemple", "")
    assert(card:GetWidth() == 292, "kept")
    grip:GetScript("OnDoubleClick")(grip)
    assert(card:GetWidth() == start and kept.width == nil)
    walk:leave()
    kept.width, kept.clear, walk:record().dungeonWalk = width, clear, nil
end

-- A long dungeon: the way is chosen first, the list and the detours go to a step.
do
    local walk = ui.dungeonWalk
    local card, key = walk.card, "blackrockDepths"
    local function press(control)
        control:GetScript("OnClick")(control)
    end
    walk:record().dungeonWalk = nil
    walk:arrive(key, "Detention Block")
    assert(card.routes[4]:IsShown() and not card.map.pane:IsShown())
    walk:pulled(228)
    assert(card.abilities[1]:IsShown(), "a fight before the choice")
    walk:ended(228, nil, false)
    press(card.routes[3])
    assert(walk.plan.step.id == "lock" and card.map.pane:IsShown() and not card.routes[1]:IsShown())
    press(card.list)
    assert(card.steps[11]:IsShown() and not card.map.pane:IsShown())
    local pages, asked = runtime.DungeonWalkReturn.pages, 0
    runtime.DungeonWalkReturn.pages = function(...)
        asked = asked + 1
        return pages(...)
    end
    walk:refresh()
    walk:fromEntrance()
    assert(asked == 0 and walk.plan.page.level == "prison", "the way from the entrance is looked for once")
    walk:finish()
    assert(asked == 0)
    walk:fromEntrance()
    assert(asked == 1, "and again when something is over")
    runtime.DungeonWalkReturn.pages = pages
    walk:back()
    press(card.list)
    press(card.steps[4])
    assert(walk.plan.step.id == "phalanx" and card.asides[2]:IsShown())
    press(card.asides[1])
    assert(walk.plan.step.id == "ribbly" and card.map.pane:IsShown())
    walk:finish()
    assert(walk.plan.step.id == "lock", "back to where it was")
    walk:pulled(230)
    assert(card.map.pane:IsShown(), "a fight without a strategy keeps the map")
    walk:ended(230, nil, true)
    press(card.list)
    press(card.change)
    assert(card.routes[1]:IsShown() and walk.run.done[9543])
    walk:leave()
    walk:record().dungeonWalk = nil
end

-- The entrance hall after the ring of the statues: the corridors come back by
-- themselves, without another change of room.
do
    local walk, clock = ui.dungeonWalk, 5000
    local now = walk.now
    walk.now = function()
        return clock
    end
    walk:record().dungeonWalk = nil
    walk:arrive("sunkenTemple", "Hall of Serpents")
    walk.run.done[5716] = clock
    for _ = 1, 40 do
        clock = clock + 60
        walk:pass()
    end
    walk:arrive("sunkenTemple", "")
    assert(walk.run.done[5716], "a long stop in a room is the same run")
    walk.run.done[5716] = nil
    walk:pass()
    assert(walk.plan.room == "Hall of Serpents")
    local platform = walk.core.platform
    local fighting = platform.inCombat
    platform.inCombat = function()
        return true
    end
    clock = clock + 100
    walk:pass()
    assert(walk.plan.room == "Hall of Serpents", "a fight in a passage")
    platform.inCombat = fighting
    clock = clock + 50
    walk:pass()
    assert(walk.plan.room == "" and walk.plan.door == 3)
    walk:leave()
    walk:record().dungeonWalk = nil
    walk.now = now
end

-- Coming back in after a wipe the way is what shows, whatever was on the window
-- before; and it leads to the step really in front, also with the window closed.
do
    local walk, key = ui.dungeonWalk, "blackrockDepths"
    local card = walk.card
    walk:record().dungeonWalk = nil
    walk:arrive(key, "")
    walk:choose("emperor")
    walk:finish()
    assert(walk.plan.step.id == "angerforge")
    card.peek:Click()
    assert(card.abilities[1]:IsShown(), "the strategy, asked for")
    walk:leave()
    walk:arrive(key, "Detention Block")
    assert(card.kind:GetText() == runtime.L.dungeonWalk.returning)
    assert(walk.plan.page.level == "prison" and card.way:IsShown() and not card.abilities[1]:IsShown())
    -- The strategy covers the pages: going on shows the next one.
    card.peek:Click()
    assert(card.abilities[1]:IsShown())
    card.forward:Click()
    assert(walk.plan.page.level == "garrison" and card.way:IsShown() and not card.abilities[1]:IsShown())
    walk:turn(#walk.plan.pages + 1)
    assert(walk.plan.page == nil)
    -- Another floor looked at does not stay under the way from the entrance.
    card.floors[1]:Click()
    assert(walk.floor == "prison")
    walk:fromEntrance()
    assert(walk.floor == nil and walk.plan.page.level == "prison")
    walk:turn(#walk.plan.pages + 1)
    card.floors[1]:Click()
    walk:leave()
    walk:arrive(key, "")
    assert(walk.floor == nil)

    walk:turn(#walk.plan.pages + 1)
    walk:dismiss()
    walk:arrive(key, "The Manufactory")
    walk:ended(236, nil, true)
    walk:leave()
    assert(walk:record().dungeonWalk.back.step == "argelmach", "closed, it still knows the step")
    -- Closed in a place without a name, nothing is worked out again and again.
    walk:arrive(key, "The Manufactory")
    walk:dismiss()
    walk:arrive(key, "")
    local arrived = 0
    walk.arrive = function()
        arrived = arrived + 1
    end
    walk:pass()
    walk.arrive = nil
    assert(arrived == 0)
    walk:leave()
    walk:record().dungeonWalk = nil
end

-- While the roster is read again nothing is lost: a change of room is not a way out,
-- and a boss of another part of the instance raises no error.
do
    local walk, api = ui.dungeonWalk, core.platform.api
    local instance, zone = api.GetInstanceInfo, api.GetSubZoneText
    local where, room = 429, ""
    api.GetInstanceInfo = function()
        return "", where and "party" or "none", 0, "", 5, 0, false, where or 1
    end
    api.GetSubZoneText = function()
        return room
    end
    walk:record().dungeonWalk = nil
    runtime.DungeonLootModel.settle("direMaulWest")
    ui:refreshFloating()
    walk:finish()
    local step = walk.plan.step
    core.ready = function()
        return false
    end
    room = "Capital Gardens"
    walk:look()
    assert(walk.key == "direMaulWest" and walk.card:IsShown(), "still inside")
    room = ""
    walk:pulled(362)
    walk:ended(362, nil, true)
    assert(walk.run == nil, "a boss of North: that part waits for the roster")
    core.ready = nil
    runtime.DungeonLootModel.settle("direMaulWest")
    walk:record().dungeonWalk = nil
    ui:refreshFloating()
    walk:finish()
    core.ready = function()
        return false
    end
    walk:look()
    core.ready = nil
    ui:refreshFloating()
    assert(walk.plan.step == step and walk.run.back == nil, "no way back from the middle")
    local state = core.state
    core.state = "denied"
    walk:look()
    assert(walk.key == nil and not walk.card:IsShown(), "out of the guild it goes away")
    core.state = state
    where = nil
    ui:refreshFloating()
    walk:record().dungeonWalk = nil
    api.GetInstanceInfo, api.GetSubZoneText = instance, zone
end

-- A step that an item closes goes on as soon as the item is in the bags.
do
    local walk, api = ui.dungeonWalk, core.platform.api
    local items, count = api.C_Item, api.GetItemCount
    local held = 0
    local function own()
        return held
    end
    api.C_Item = setmetatable({ GetItemCount = own }, { __index = items })
    api.GetItemCount = own
    walk:record().dungeonWalk = nil
    walk:arrive("scarletLibrary", "")
    walk:finish()
    walk:finish()
    assert(walk.plan.step.id == "key")
    held = 1
    fire("BAG_UPDATE_DELAYED")
    assert(walk.plan.step == nil, "the key is in the bags")
    -- The end of the way offers to start again; from the list a step opens again.
    walk.run.target = "doan"
    walk.run.done[6487] = nil
    walk:update()
    walk:back()
    assert(walk.plan.step.id == "doan" and not walk.run.done.key, "Indietro opens it again")
    fire("BAG_UPDATE_DELAYED")
    assert(not walk.run.done.key, "with the key still in the bags")
    walk:back()
    assert(not walk.run.done[3974], "and goes on to the step before")
    walk:leave()
    walk:record().dungeonWalk = nil
    api.C_Item, api.GetItemCount = items, count
end

-- Going in opens the window by itself, going out takes it away with its button
-- beside the minimap one, also when the client is late to say where the player
-- is. Closed inside, it comes back from there and from the page of the dungeon.
do
    local walk, api = ui.dungeonWalk, core.platform.api
    local instance, zone = api.GetInstanceInfo, api.GetSubZoneText
    local where
    api.GetInstanceInfo = function()
        return "", where and "party" or "none", 0, "", 5, 0, false, where or 1
    end
    api.GetSubZoneText = function()
        return ""
    end
    local maps = {}
    for _, entry in ipairs(runtime.DungeonCatalogue.journal()) do
        maps[entry.key] = entry.map
    end
    local function press(control)
        control:GetScript("OnClick")(control)
    end
    local function shown(onScreen)
        ui:refreshFloating()
        assert(walk.minimap:IsShown() == onScreen and walk.card:IsShown() == onScreen)
    end
    ui:attachMinimap()
    ui:navigate("activities", nil, { dungeonKey = "sunkenTemple" })
    local page = ui.activities
    assert(not page.walk:IsShown(), "nothing to open from outside")
    walk:open("sunkenTemple")
    assert(walk.key == nil)

    where = maps.sunkenTemple
    shown(true)
    page:refresh()
    assert(page.walk:IsShown())
    press(walk.card.close)
    walk:look()
    assert(not walk.card:IsShown() and walk.minimap:IsShown(), "closed until asked for")
    press(walk.minimap)
    shown(true)
    press(walk.minimap)
    assert(not walk.card:IsShown())
    press(page.walk)
    shown(true)

    press(walk.card.close)
    where = nil
    shown(false)
    ui:navigate("activities", nil, { dungeonKey = "sunkenTemple" })
    page:refresh()
    assert(not page.walk:IsShown())
    where = maps.alcazPrison
    shown(true)
    assert(walk.key == "alcazPrison")
    page:refresh()
    assert(not page.walk:IsShown(), "another dungeon")
    where = maps.sunkenTemple
    shown(true)
    assert(walk.key == "sunkenTemple", "open again although closed the time before")
    where = nil
    shown(false)
    walk:record().dungeonWalk = nil
    api.GetInstanceInfo, api.GetSubZoneText = instance, zone
end

-- Who gives the loot presses every answer of a roll that is over.
do
    list:start("lootMaster")
    local stage, texts = list.rehearsal, runtime.L.lootNight
    tick(2, stage.ticker)
    local night, desk, guests = stage.core.lootNight, stage.ui.lootDesk, stage.guests
    local read, view = night.systemLine, desk.roll
    -- The numbers are the ones written here: the invented ones are not heard.
    stage:replace(night, "systemLine", function() end)
    local function roll(guid, value)
        read(night, ("%s rolls %d (1-100)"):format(stage.core.roster.members[guid].target, value))
    end
    local function name(guid)
        return (night:nameOf(guid))
    end
    -- What the others choose: nil to pass, false to press nothing.
    local function choose(choices)
        local signal = night.roll.signal
        function night.roll.signal(own, guid, at, choice, after)
            if guid ~= stage.core.character then
                choice = choices[guid] == nil and "P" or choices[guid] or nil
            end
            return signal(own, guid, at, choice, after)
        end
        tick(6, stage.ticker)
    end
    local function press(key, text)
        local control = view.parts[key]
        assert(control:IsShown(), key .. " is not there")
        local caption = (control.label or control.text or control):GetText()
        assert(caption == text, tostring(caption) .. " in place of " .. text)
        control:Click()
    end
    local function more(text)
        press("more", texts.more .. " +")
        for _, entry in ipairs(view.menu.entries) do
            if entry:IsShown() and entry.label:GetText() == text then
                entry:Click()
                return
            end
        end
        error(text .. " is not under " .. texts.more)
    end
    local function wins(guid, how, value)
        local piece = night:data().pieces[night.outcome.given[1]]
        assert(piece.state == "W" and piece.target == guid, name(piece.target) .. " wins")
        assert(piece.how == how and piece.value == value, tostring(piece.value))
        assert(view.frame.about:GetText():find(name(guid), 1, true), view.frame.about:GetText())
    end

    -- Nobody wants a reserved piece: it is free. Nobody wants it at all: the bank.
    desk.list.rows[1].button:Click()
    assert(night.roll.mode == "S")
    local first = night.roll.piece
    choose({})
    tick(14, stage.ticker)
    assert(night.outcome.code == "N" and view.frame.about:GetText() == texts.nobody)
    press("main", texts.start)
    assert(night.roll.mode == "F" and night.roll.piece == first)
    choose({})
    view.parts.P:Click()
    tick(14, stage.ticker)
    press("main", texts.bank)
    assert(night:data().pieces[first].state == "B" and not night.roll)

    -- A number that came late counts when it is accepted; Need and Greed can be
    -- put right, and the winner can be somebody else or nobody.
    assert(night:startRoll(5) == nil and night.roll.mode == "F")
    choose({ [guests[1]] = "N", [guests[2]] = "G", [guests[3]] = false })
    view.parts.P:Click()
    roll(guests[1], 40)
    roll(guests[2], 95)
    tick(12, stage.ticker)
    wins(guests[1], "N", 40)
    roll(guests[3], 88)
    tick(1, stage.ticker)
    wins(guests[1], "N", 40)
    press("quiet", texts.accept:format(runtime.LootKit.name(night, guests[3])))
    wins(guests[3], "N", 88)
    more(texts.turn.N:format(name(guests[3])))
    wins(guests[1], "N", 40)
    more(texts.turn.G:format(name(guests[2])))
    wins(guests[2], "N", 95)
    more(texts.other)
    for _, button in ipairs(desk.picker.names) do
        if button.guid == guests[4] then
            button:Click()
        end
    end
    tick(1, stage.ticker)
    wins(guests[4], "M")

    -- Rolling again and calling a roll off are asked twice.
    local done = night.roll
    more(texts.again)
    press("main", texts.againNo)
    assert(night.roll == done)
    more(texts.again)
    press("quiet", texts.againYes)
    assert(night.roll ~= done and night.roll.piece == 5 and night:data().pieces[5].state == "N")
    choose({ [guests[1]] = "N" })
    view.parts.P:Click()
    press("quiet", texts.cancel)
    press("quiet", texts.cancelYes)
    assert(not night.roll and night:data().pieces[5].state == "N")
    night:startRoll(5)
    choose({ [guests[1]] = "N" })
    view.parts.P:Click()
    roll(guests[1], 7)
    tick(12, stage.ticker)
    wins(guests[1], "N", 7)
    press("main", texts.giveTo:format(name(guests[1])))
    tick(2, stage.ticker)
    assert(night:data().pieces[5].state == "D", "handed over")
    list.rehearsal:finish(true)
end

-- Without a guild there is nothing to stand on.
local roster = core.roster
core.roster = nil
list:start("announcement")
assert(list.message == runtime.L.rehearsalNoGuild and ui.frame:IsShown())
core.roster = roster
print(("rehearsals: %d notices and %d pages shown, nothing sent or saved"):format(notices, scenes))
