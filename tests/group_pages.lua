-- The pages and the cards of the groups in the whole addon: the real window on
-- the simulated client (tests/preview_client.lua), inside the guild of the
-- previews. The addon starts once; every test leaves the board as it found it.
local addon, World, equal, test = ...

local client, world, env, runtime, ui, core, page
local previews = {}

-- Seconds of game time: the ticks of the addon and of the other members.
local function tick(seconds)
    for _ = 1, seconds * 2 do
        world.now = world.now + 0.5
        for _, ticker in ipairs(client.tickers) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        world:deliver()
        for _, peer in ipairs(world.players) do
            if peer.core and peer.core ~= core then
                peer.core:tick()
            end
        end
    end
    client.settle()
end

local function boot()
    if ui then
        return
    end
    local Client = assert(loadfile("tests/preview_client.lua"))()
    local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()
    client, world = Client.new({ width = 1600, height = 1000 }), World.new()
    local player = world:administrator(world:player("Muzio Visconti", 1))
    env = world:api(player)
    for key, value in pairs(client.env) do
        env[key] = value
    end
    setmetatable(env, { __index = _G })
    env._G, env.SlashCmdList, env.ViperiumDB = env, {}, nil
    env.print = function() end
    env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
    env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
    env.GetCursorPosition = function()
        return 0, 0
    end
    local context = fixtures.prepare(world, player, env, addon)
    runtime = {}
    context.runtime = runtime
    assert(loadfile("tests/database.lua"))()(env)
    for file in io.lines("Viperium/Viperium.toc") do
        if file:match("%.lua$") then
            setfenv(assert(loadfile("Viperium/" .. file)), env)("Viperium", runtime)
            if file == "Base.lua" then
                runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
                runtime.administratorName = player.name
            elseif file == "UI.lua" then
                local construct = runtime.UI.new
                runtime.UI.new = function(...)
                    local made = construct(...)
                    ui = ui or made
                    return made
                end
            end
        end
    end
    local root
    for _, object in ipairs(client.objects) do
        root = object._events.PLAYER_ENTERING_WORLD and object or root
    end
    for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "GUILD_ROSTER_UPDATE" }) do
        if event == "ADDON_LOADED" or root._events[event] then
            root._scripts.OnEvent(root, event, event == "ADDON_LOADED" and "Viperium" or nil)
        end
    end
    core = ui.core
    player.core = core
    tick(3)
    fixtures.populate(context, core, tick)
    for _ = 1, 120 do
        if core.preload.finished then
            break
        end
        tick(1)
    end
    assert(core:ready(), "the fixture guild is ready")
    for _, view in ipairs(fixtures.views(ui, client)) do
        previews[view.name] = view
    end
    ui:show()
    ui:navigate("groups")
    client.settle()
    page = ui.groups
end

local function noErrors()
    equal(#client.errors, 0, client.errors[1])
end

local function publish(input)
    local status, key = core.groups:publish(input)
    equal(status, "signalPublished")
    return assert(key)
end

local dungeon = { kind = "dungeon", activity = 101, roles = 1, xp = true, loot = true }

-- The first `count` members who can answer a search, each with a role.
local function answer(key, count)
    local row, given = core.groups:get(key), {}
    local members = {}
    for guid, member in pairs(core.roster.members) do
        if guid ~= core.character and runtime.SignalModel.fitsLevel(row, member.level) then
            members[#members + 1] = guid
        end
    end
    table.sort(members)
    for _, guid in ipairs(members) do
        if #given < count and core.groups:acceptInterest(key, 1, true, guid) then
            core.groups:acceptInterestRoles(key, 1, 4, guid)
            given[#given + 1] = guid
        end
    end
    equal(#given, count)
    return given
end

local function close(key)
    core.groups:withdraw(key)
    core.guild.signals[key] = nil
    page:open()
    tick(1)
end

-- The outside page of the previews, with its invented finder.
local function outside(name, run)
    local preview = previews[name]
    preview.open()
    tick(2)
    equal(page.screen, "outside")
    run(page.outside, core.outside)
    preview.after()
    tick(1)
    noErrors()
end

test("groups: the choice of the quests closes with its form", function()
    boot()
    local key = publish(dungeon)
    tick(2)
    local activity = runtime.SignalReader.activity(core.platform, 101)
    local function choose()
        page:open()
        page:begin("dungeon", activity)
        page:pickQuests()
        tick(1)
        equal(page.questChoice.pane:IsVisible(), true)
    end
    choose()
    ui.groupHud:open(key)
    tick(1)
    equal(page.screen, "outside")
    equal(page.questChoice.pane:IsVisible(), false)
    choose()
    page:openShellTab("help")
    tick(1)
    equal(page.screen, "help")
    equal(page.questChoice.pane:IsVisible(), false)
    close(key)
    noErrors()
end)

test("groups: every interested member has a row", function()
    boot()
    local key = publish({ kind = "pvp", activity = runtime.SignalModel.pvp.battleground })
    local given = answer(key, 11)
    page:select(key)
    tick(1)
    equal(page.screen, "details")
    local shown, last = {}, nil
    for _, row in ipairs(page.others) do
        if row:IsVisible() then
            shown[row.person.guid], last = true, row
        end
    end
    equal(addon.count(shown), #given)
    for _, guid in ipairs(given) do
        equal(shown[guid], true)
    end
    assert(last:GetTop() < page.others[1]:GetTop(), "one row under the other")
    -- A row hidden and shown again under the mouse would lose the click.
    local hidden = 0
    page.others[1]:HookScript("OnHide", function()
        hidden = hidden + 1
    end)
    tick(3)
    equal(hidden, 0)
    core.groups:acceptInterest(key, 2, false, given[1])
    tick(1)
    equal(last:IsVisible(), false)
    close(key)
    noErrors()
end)

test("groups: the places on the board stay still while it is refreshed", function()
    boot()
    local key = publish(dungeon)
    page:open()
    tick(1)
    local slots
    for _, row in ipairs(page.table.rows) do
        if row:IsVisible() and row.entry and row.entry.key == key then
            slots = row.slots
        end
    end
    equal(slots:IsVisible(), true)
    local hidden = 0
    slots:HookScript("OnHide", function()
        hidden = hidden + 1
    end)
    tick(3)
    equal(hidden, 0)
    equal(slots:IsVisible(), true)
    close(key)
    noErrors()
end)

-- An own search with the card of its first interested member on screen.
local function interested()
    ui.pendingNotices = nil
    if ui.groupAlert then
        ui.groupAlert:finish()
    end
    local key = publish(dungeon)
    local guid = answer(key, 1)[1]
    tick(3)
    local card = ui.groupAlert
    equal(card:shown(), true)
    equal(card.notice, "noticeGroupInterest")
    equal(card.person.guid, guid)
    return key, guid, card
end

test("groups: the card of who wants to join closes when the member withdraws", function()
    boot()
    local key, guid, card = interested()
    equal(card.answerable, true)
    core.groups:acceptInterest(key, 2, false, guid)
    tick(1)
    equal(card:shown(), false)
    close(key)
    noErrors()
end)

test("groups: a notice that waits is not shown for a member who withdrew meanwhile", function()
    boot()
    local key, first, card = interested()
    local second
    for guid, member in pairs(core.roster.members) do
        if
            guid ~= core.character
            and guid ~= first
            and runtime.SignalModel.fitsLevel(core.groups:get(key), member.level)
        then
            second = guid
        end
    end
    core.groups:acceptInterest(key, 1, true, second)
    tick(3)
    equal(card.person.guid, first)
    equal(#ui.pendingNotices, 1)
    local entry = ui.pendingNotices[1].entry
    equal(entry.key, "noticeGroupInterest")
    equal(runtime.Notifications.visible(core, entry), true)
    core.groups:acceptInterest(key, 2, false, second)
    equal(runtime.Notifications.visible(core, entry), false)
    local shown = 0
    local show = ui.showNotice
    ui.showNotice = function(...)
        shown = shown + 1
        return show(...)
    end
    card:finish()
    ui.showNotice = nil
    equal(shown, 0)
    equal(#ui.pendingNotices, 0)
    close(key)
    noErrors()
end)

test("groups: the card of who wants to join closes with the guild and stops nothing else", function()
    boot()
    local key, _, card = interested()
    local guild, ready = core.guild, core.ready
    core.guild, core.ready = nil, function()
        return false
    end
    local passed, problem = pcall(ui.refreshFloating, ui)
    core.guild, core.ready = guild, ready
    assert(passed, problem)
    equal(card:shown(), false)
    close(key)
    noErrors()
end)

test("groups: one player found, one quest and one more are told in the singular", function()
    boot()
    outside("fuori-gilda", function(view, service)
        assert(#service:players() > 1)
        local kept = service:players()[1]
        service.listings = { [kept.id] = kept }
        page:refresh()
        local label = core.groups:label(core.groups:get(view.key))
        equal(view.count:GetText(), "1 giocatore adatto cerca " .. label)
    end)
    outside("fuori-gilda-gruppi", function(view, service)
        assert(#service:groupsOpen() > 1)
        local kept = service:groupsOpen()[1]
        service.listings = { [kept.id] = kept }
        view.message = nil
        page:refresh()
        local label = core.groups:label(core.groups:get(view.key))
        equal(view.count:GetText(), "1 gruppo con posto per " .. label)
    end)
    local card = previews["missioni-da-condividere"]
    card.open()
    local share = ui.dungeonShare
    local quest = share.offers[1]
    for _, expected in ipairs({ { 6, "e un’altra" }, { 7, "e altre 2" } }) do
        share.offers = {}
        for index = 1, expected[1] do
            share.offers[index] = { id = 90000 + index, name = quest.name, to = quest.to }
        end
        share:show()
        equal(share.card.frame.more:GetText(), expected[2])
    end
    card.after()
    -- The search for quest companions of who has one quest.
    local key = publish({ kind = "questing" })
    core.groups:data()[key].quests = { 7067 }
    page:select(key)
    tick(1)
    equal(page.wants[1].text:GetText(), "1 missione nel diario")
    close(key)
    noErrors()
end)

test("groups: the outside page is drawn again only when something in it changes", function()
    boot()
    outside("fuori-gilda", function(view, service)
        local View, drawn = runtime.OutsideView, 0
        local draw = View.draw
        View.draw = function(...)
            drawn = drawn + 1
            return draw(...)
        end
        tick(1)
        drawn = 0
        tick(5)
        assert(drawn <= 1, "drawn " .. drawn .. " times in ten quiet passes")
        -- An answer of the guild shows at the next pass.
        local row, member = core.groups:get(view.key), nil
        for guid, each in pairs(core.roster.members) do
            local known = (core.groups:interests()[view.key] or {})[guid]
            if guid ~= core.character and not known and runtime.SignalModel.fitsLevel(row, each.level) then
                member = guid
            end
        end
        drawn = 0
        equal(core.groups:acceptInterest(view.key, 1, true, member), true)
        tick(1)
        equal(drawn, 1)
        -- A listing that changes in the finder waits for the next pass.
        local id = next(service.listings)
        drawn = 0
        for _ = 1, 5 do
            ui:outsideEvent("LFG_LIST_SEARCH_RESULT_UPDATED", id)
        end
        equal(drawn, 0)
        tick(1)
        equal(drawn, 1)
        -- A whisper shows at once.
        drawn = 0
        local _, listing = next(service.listings)
        ui:outsideEvent("CHAT_MSG_WHISPER", "ci sono", listing.name)
        equal(drawn, 1)
        View.draw = draw
    end)
end)

test("groups: a long answer of the finder makes only the rows in sight", function()
    boot()
    outside("fuori-gilda", function(view, service)
        local model = service:players()[1]
        for index = 1, 60 do
            local copy = {}
            for field, value in pairs(model) do
                copy[field] = value
            end
            copy.id, copy.key, copy.name = 1000 + index, "nome prova " .. index, "Nome Prova " .. index
            service.listings[copy.id] = copy
        end
        page:refresh()
        client.settle()
        local results = view.results
        local total = #service:players()
        assert(total > 60)
        assert(#results.rows < 14, #results.rows .. " rows made")
        local function sight()
            local seen = {}
            for _, row in ipairs(results.rows) do
                if row:IsVisible() then
                    seen[row.listing.key] = true
                end
            end
            return seen
        end
        local ordered = service:players()
        equal(sight()[ordered[1].key], true)
        equal(sight()[ordered[total].key], nil)
        results.scroll:SetVerticalScroll(results.scroll:GetVerticalScrollRange())
        client.settle()
        equal(sight()[ordered[total].key], true)
        equal(sight()[ordered[1].key], nil)
        assert(#results.rows < 14, #results.rows .. " rows made")
        -- A shorter answer leaves no row of the longer one.
        service.listings = { [model.id] = model }
        page:refresh()
        -- The template of the game keeps the scroll inside what is left.
        results.scroll:SetVerticalScroll(results.scroll:GetVerticalScrollRange())
        client.settle()
        equal(addon.count(sight()), 1)
        equal(sight()[model.key], true)
    end)
end)

-- Drags a floating window: its middle and its top go there, in units of the
-- screen from its middle.
local function drag(card, handle, x, top, stop)
    handle._scripts.OnDragStart(handle, "LeftButton")
    card:ClearAllPoints()
    card:SetPoint("TOP", env.UIParent, "CENTER", x, top)
    stop()
    client.settle()
end

local function placed(card, x, top)
    local centerX, centerY = env.UIParent:GetCenter()
    local cardX = card:GetCenter()
    assert(math.abs(cardX - centerX - x) < 0.01, ("%s across, not %s"):format(cardX - centerX, x))
    local cardTop = card:GetTop()
    assert(math.abs(cardTop - centerY - top) < 0.01, ("%s high, not %s"):format(cardTop - centerY, top))
end

test("groups: the small windows stay where the player puts them, on every screen", function()
    boot()
    local screen = env.UIParent
    local width, height = screen:GetWidth(), screen:GetHeight()
    local function resize(across, down)
        client.screenWidth, client.screenHeight = across, down
        for _, object in ipairs(client.objects) do
            for _, event in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
                if object._events[event] and object._scripts.OnEvent then
                    object._scripts.OnEvent(object, event)
                end
            end
        end
        client.settle()
    end
    local function near(value, expected)
        assert(math.abs(value - expected) < 1e-6, ("%s, not %s"):format(value, expected))
    end
    local function check(name, card, saved, byDefault, limit)
        previews[name].open()
        card = card()
        equal(card:IsVisible(), true)
        placed(card, byDefault(width, height))
        local function stop()
            card.header._scripts.OnDragStop(card.header)
        end
        drag(card, card.header, 0.2 * width, -0.1 * height, stop)
        near(saved().x, 0.2)
        near(saved().y, -0.1)
        placed(card, 0.2 * width, -0.1 * height)
        -- A closing in the middle of a drag keeps the place too.
        drag(card, card.header, -0.25 * width, 0.3 * height, function()
            card:Hide()
        end)
        card:Show()
        near(saved().x, -0.25)
        near(saved().y, 0.3)
        -- It never leaves the screen, and goes back in its place with it.
        drag(card, card.header, 0.7 * width, 0.8 * height, stop)
        near(saved().x, 0.5)
        near(saved().y, 0.5)
        placed(card, limit(0.5 * width, width), 0.5 * height)
        resize(1000, 700)
        placed(card, limit(500, 1000), 350)
        resize(width, height)
        placed(card, limit(0.5 * width, width), 0.5 * height)
        previews[name].after()
    end
    check("gruppo-riquadro", function()
        return ui.groupHud.card
    end, function()
        return core.private:record().groupHud
    end, function(across, down)
        return across / 2 - 270 / 2 - 16, down / 2 - 340 / math.max(680, down) * down
    end, function(x, across)
        return math.min(x, across / 2 - 270 / 2 - 16)
    end)
    check("missioni-da-condividere", function()
        return ui.dungeonShare.card.frame
    end, function()
        return core.settings.dungeonShareCard
    end, function(_, down)
        return 0, 0.26 * down
    end, function(x)
        return x
    end)
    check("dungeon-seguimi-ingresso", function()
        return ui.dungeonWalk.card
    end, function()
        return ui.dungeonWalk:saved()
    end, function(across, down)
        return 264 / 2 + 16 - across / 2, 0.12 * down
    end, function(x, across)
        return math.min(x, across / 2 - 264 / 2 - 16)
    end)
    check("entrata-chiave", function()
        return ui.entrance.card.frame
    end, function()
        return ui.entrance:record().entranceCard
    end, function(_, down)
        return 0, 0.26 * down
    end, function(x)
        return x
    end)
    core.private:record().groupHud, core.settings.dungeonShareCard = nil, nil
    ui.dungeonWalk:record().dungeonWalkHud, ui.entrance:record().entranceCard = nil, nil
    noErrors()
end)
