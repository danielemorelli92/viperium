local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The whole addon as a member of a small guild sees it: the window, the menu
-- and the notices, with real frames and clicks.
local function boot(options)
    options = options or {}
    options.alone, options.frames = true, 1
    local game = Game.start(addon, World, options)
    game.tick(3)
    assert(game.core:ready(), "the guild is read")
    return game
end

-- What the client's error handler hears; `limit` stops a page made for ever.
local function listen(game, limit)
    local heard = {}
    game.env.geterrorhandler = function()
        return function(problem)
            heard[#heard + 1] = problem
            assert(#heard <= limit, "the page is made again and again")
        end
    end
    return heard
end

test("a link of a floating card opens its page before the window was ever opened", function()
    local game = boot()
    local ui = game.ui
    equal(ui.frame, nil)
    ui:openFromOutside("rewardAccess", "scholomance")
    assert(ui:onScreen())
    equal(ui.page, "rewardAccess")
    equal(ui.rewardAccess.target, "scholomance")
    -- The page belongs to the window, so it goes away with it.
    equal(ui.rewardAccess.pane:GetParent(), ui.frame)
    ui.frame:Hide()
    assert(not ui.rewardAccess.pane:IsVisible())
end)

test("a page that cannot be made stays closed, and Home gives way to the text of the window", function()
    local game = boot()
    local ui, runtime = game.ui, game.runtime
    local heard = listen(game, 3)
    ui:show()
    game.world.now = game.world.now + 60
    -- An error while Home is made: the window opens on its own text.
    runtime.Dashboard.new = function()
        error("home")
    end
    game.tick(60)
    equal(#heard, 1)
    equal(ui.page, "overview")
    assert(ui.body:IsShown() and ui.body:GetText():find(runtime.L.authorized, 1, true))
    -- The other pages still open, and a broken one leads back there.
    runtime.RewardAccessView.new = function()
        error("access")
    end
    ui:navigate("options")
    equal(ui.activeView, ui.options)
    ui:navigate("rewardAccess", nil, "scholomance")
    ui:navigate("rewardAccess", nil, "scholomance")
    equal(#heard, 2)
    equal(ui.page, "overview")
    assert(ui.body:IsShown())
end)

test("Home that breaks after it was made closes too", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    equal(ui.activeView, ui.dashboard)
    local drawn = 0
    ui.dashboard.refresh = function(view)
        drawn = drawn + 1
        assert(drawn < 5, "Home is drawn again and again")
        view.failed = true
    end
    game.tick(1)
    equal(drawn, 1)
    equal(ui.activeView, nil)
    assert(ui.body:IsShown())
end)

local function cards(ui)
    local titles, bottoms = {}, {}
    for _, card in ipairs(ui.toasts) do
        if card:IsShown() then
            titles[#titles + 1], bottoms[#bottoms + 1] = card.title:GetText(), card:GetBottom()
        end
    end
    return titles, bottoms
end

test("the notices on screen and the waiting ones come back after a loading screen", function()
    local game = boot()
    local ui, core, env = game.ui, game.ui.core, game.env
    local names = game.runtime.L.noticeCardTitles
    ui:notify("noticeCalendarStart", "Prova")
    ui:notify("noticeOrder")
    ui:notify("noticeCalendarEnd", "Prova")
    ui:notify("noticeAnnouncement", "Altro")
    local before = cards(ui)
    equal(#before, 3)
    equal(#ui.pendingNotices, 1)
    -- After a loading screen the client names no guild for two seconds.
    local guild = env.C_Club and env.C_Club.GetGuildClubId
    local info = env.GetGuildInfo
    env.C_Club.GetGuildClubId, env.GetGuildInfo = function() end, function() end
    game.fire("PLAYER_ENTERING_WORLD", false, false)
    game.tick(2)
    assert(not core:ready())
    equal(#cards(ui), 0)
    -- The end of a fight meanwhile gives none of them up.
    game.fire("PLAYER_REGEN_ENABLED")
    equal(#ui.pendingNotices, 4)
    env.C_Club.GetGuildClubId, env.GetGuildInfo = guild, info
    game.tick(6)
    assert(core:ready())
    local after = cards(ui)
    equal(table.concat(after, ","), table.concat(before, ","))
    equal(#ui.pendingNotices, 1)
    ui:closeNotice(ui.toasts[1])
    equal(#cards(ui), 3)
    equal(cards(ui)[1], names.noticeAnnouncement)
end)

test("the notices keep their column while the whole interface is hidden", function()
    local game = boot()
    local ui, env = game.ui, game.env
    ui:notify("noticeCalendarStart", "Prova")
    ui:notify("noticeOrder")
    game.client.settle(1)
    local _, before = cards(ui)
    assert(before[1] ~= before[2])
    -- A cinematic, or Alt+Z.
    env.UIParent:Hide()
    env.UIParent:Show()
    local _, after = cards(ui)
    equal(table.concat(after, ","), table.concat(before, ","))
    ui:notify("noticeAnnouncement", "Altro")
    local _, three = cards(ui)
    assert(three[3] ~= three[1] and three[3] ~= three[2])
    -- One closed meanwhile leaves its place to the others.
    env.UIParent:Hide()
    ui:closeNotice(ui.toasts[1])
    env.UIParent:Show()
    ui:notify("noticeCalendarEnd", "Prova")
    local titles, last = cards(ui)
    equal(#titles, 3)
    equal(last[2], before[1])
    assert(last[1] ~= last[2] and last[2] ~= last[3] and last[1] ~= last[3])
end)

test("a minor notice does not take the place of the important ones that wait", function()
    local game = boot()
    local ui, env = game.ui, game.env
    local combat = true
    env.InCombatLockdown = function()
        return combat
    end
    ui:notify("noticeCompatibleOrder")
    for index = 1, 5 do
        ui:notify("noticeCalendarStart", tostring(index))
    end
    -- The important ones go before the minor one that was waiting.
    equal(#ui.pendingNotices, 5)
    equal(ui.pendingNotices[1].subject, "1")
    ui:notify("noticeCompatibleOrder")
    equal(ui.pendingNotices[1].subject, "1")
    equal(ui.pendingNotices[5].key, "noticeCalendarStart")
    -- A sixth important one takes the place of the oldest.
    ui:notify("noticeCalendarStart", "6")
    equal(ui.pendingNotices[1].subject, "2")
    equal(ui.pendingNotices[5].subject, "6")
    combat = false
    game.fire("PLAYER_REGEN_ENABLED")
    equal(#cards(ui), 3)
end)

local function run(control, script, ...)
    return control._scripts[script](control, ...)
end

test("the window closed while it is dragged is let go and keeps its place", function()
    local game = boot()
    local ui, settings = game.ui, game.ui.core.settings
    ui:show()
    local held
    function ui.frame.StartMoving()
        held = true
    end
    function ui.frame.StartSizing()
        held = true
    end
    function ui.frame.StopMovingOrSizing()
        held = false
    end
    run(ui.titleBar, "OnDragStart")
    ui.frame:ClearAllPoints()
    ui.frame:SetPoint("CENTER", 120, -40)
    ui.frame:Hide()
    equal(held, false)
    equal(settings.window.x, 120)
    equal(settings.window.y, -40)
    -- The corner: the size reached is the one chosen.
    ui:show()
    run(ui.resizeHandle, "OnDragStart")
    ui.frame:SetSize(900, 600)
    ui.frame:Hide()
    equal(held, false)
    equal(settings.window.width, 900)
    equal(settings.window.height, 600)
    -- Closed at rest it saves nothing, and a drag ends as before.
    settings.window = nil
    ui:show()
    ui.frame:Hide()
    equal(settings.window, nil)
    ui:show()
    run(ui.titleBar, "OnDragStart")
    run(ui.titleBar, "OnDragStop")
    equal(settings.window.width, 900)
end)

test("the lists of the bar and of the menu close with the window", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    ui:navigate("rewardAccess")
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    game.tick(1)
    ui:showPathMenu(ui.crumbs[2])
    assert(ui.pathMenu.screen:IsVisible())
    ui:showFlyout(ui.crumbs[1], "Menu", "")
    ui.frame:Hide()
    ui:show()
    assert(not ui.pathMenu.screen:IsVisible() and not ui.flyout:IsVisible())
end)

test("dragging the minimap button takes its tooltip away", function()
    local game = boot()
    local ui, env = game.ui, game.env
    local tip = env.CreateFrame("GameTooltip", nil, env.UIParent)
    function tip.SetOwner() end
    game.runtime.Theme.ownTooltip = tip
    run(ui.minimap, "OnEnter")
    assert(tip:IsShown())
    run(ui.minimap, "OnDragStart")
    assert(not tip:IsShown())
end)

test("a table brings the detail of its last row into sight after a longer list", function()
    local game = boot()
    local env, open = game.env, nil
    local host = env.CreateFrame("Frame", nil, env.UIParent)
    host:SetPoint("CENTER")
    host:SetSize(600, 240)
    local list = game.runtime.ListTable.new(host, {
        columns = { { key = "name", share = 1 } },
        headless = true,
        rowHeight = 40,
        draw = function(row, entry)
            row:put("name", entry.name)
        end,
        detail = env.CreateFrame("Frame", nil, host),
        openDetail = function()
            return 100
        end,
    })
    list.frame:SetAllPoints()
    local function show(count)
        local rows = {}
        for index = 1, count do
            rows[index] = { name = index }
        end
        list:set(rows, function(entry)
            return entry.name == open
        end)
        game.client.settle(1)
    end
    show(30)
    open = 6
    show(6)
    list:reveal()
    -- Six rows of 40 and a detail of 100 in a room of 240.
    equal(list.scroll:GetVerticalScroll(), 100)
    open = 2
    show(6)
    list.scroll:SetVerticalScroll(0)
    list:reveal()
    equal(list.scroll:GetVerticalScroll(), 0)
end)

test("a button that is enabled again keeps its color", function()
    local game = boot()
    local Theme, ui = game.runtime.Theme, game.ui
    local gold = Theme.colors.goldTitle
    local stepper = Theme.stepper(game.env.UIParent, function() end)
    local function color(label)
        local red, green, blue = label:GetTextColor()
        return ("%.2f %.2f %.2f"):format(red, green, blue)
    end
    local wanted = ("%.2f %.2f %.2f"):format(gold[1], gold[2], gold[3])
    equal(color(stepper.less.label), wanted)
    Theme.setStepper(stepper, 0, 0, 5)
    assert(not stepper.less:IsEnabled() and color(stepper.less.label) ~= wanted)
    Theme.setStepper(stepper, 1, 0, 5)
    equal(color(stepper.less.label), wanted)
    -- The last step of a path has nothing to open, then it has a list: gold is
    -- only what leads to a page.
    ui:show()
    game.tick(60)
    local function open() end
    ui:layoutPath({ { text = "Dungeon", open = open }, { text = "Maraudon" } })
    equal(color(ui.crumbs[1].label), wanted)
    local plain = color(ui.crumbs[2].label)
    assert(plain ~= wanted)
    ui:layoutPath({ { text = "Dungeon", open = open }, { text = "Maraudon", menu = open } })
    equal(color(ui.crumbs[2].label), plain)
end)

test("a name that does not fit goes down to the largest type that shows it whole", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local line = Theme.text(game.env.UIParent, "body")
    line:SetWordWrap(false)
    local name = "Alcaz Operative Insignia"
    local function used(room)
        local style = Theme.fitText(line, name, "body", room)
        equal(line:GetText(), name)
        equal(select(2, line:GetFont()), Theme.textStyles[style][2])
        return style
    end
    equal(used(1000), "body")
    Theme.font(line, "meta")
    local small = math.ceil(Theme.textWidth(line))
    equal(used(small), "meta")
    equal(used(small - 1), "label")
    equal(used(10), "label")
    -- In a wider space it is large again.
    equal(used(1000), "body")
    -- On more lines what counts is whether all of it is in sight.
    local box = Theme.text(game.env.UIParent, "body")
    box:SetWordWrap(true)
    box:SetMaxLines(2)
    box:SetWidth(100)
    equal(Theme.fitText(box, "Una frase", "body"), "body")
    assert(Theme.fitText(box, ("Una frase lunga "):rep(3), "body") ~= "body")
end)

test("a page that fits has no scroll bar from the start", function()
    local game = boot()
    local env, client = game.env, game.client
    local function scrolling(height)
        local scroll = env.CreateFrame("ScrollFrame", nil, env.UIParent, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("CENTER")
        scroll:SetSize(200, 100)
        local child = env.CreateFrame("Frame", nil, scroll)
        child:SetSize(180, height)
        scroll:SetScrollChild(child)
        local bar = game.runtime.Theme.styleScrollBar(scroll)
        client.settle()
        return bar, child
    end
    local bar, child = scrolling(80)
    equal(bar:IsShown(), false)
    child:SetHeight(300)
    client.settle()
    equal(bar:IsShown(), true)
    child:SetHeight(90)
    client.settle()
    equal(bar:IsShown(), false)
    equal(scrolling(300):IsShown(), true)
end)

test("the button of a guide says whether it is in Panoramica, and goes off when there is no place", function()
    local game = boot()
    local runtime, core = game.runtime, game.core
    local guides, Theme, signs = runtime.Guides.of(core), runtime.Theme, {}
    local setIcon = Theme.setIcon
    function Theme.setIcon(texture, name, ...)
        signs[texture] = name
        return setIcon(texture, name, ...)
    end
    local button = runtime.FollowButton.new(game.env.UIParent, core)
    local set = runtime.FollowButton.set
    core.settings.followed = { [core.character] = {} }
    local function look()
        return button.label:GetText() .. " " .. signs[button.sign]
    end
    set(button, "access:ubrs")
    equal(look(), "In Panoramica ring")
    -- A press puts it there, another one takes it away.
    button:Click()
    assert(guides:follows("access:ubrs"))
    equal(look(), "In Panoramica check")
    button:Click()
    equal(guides:follows("access:ubrs"), nil)
    equal(look(), "In Panoramica ring")
    -- With a full list the button is off, but not the one of a guide of the list.
    local count = 0
    function guides.full()
        return count >= 8
    end
    count = 8
    set(button, "access:ubrs")
    equal(button:IsEnabled(), false)
    core.settings.followed[core.character] = { "access:ubrs" }
    set(button, "access:ubrs")
    equal(button:IsEnabled(), true)
    -- Coming back to its page finds the place made elsewhere.
    core.settings.followed[core.character] = {}
    set(button, "access:ubrs")
    button:Hide()
    count = 7
    equal(button:IsEnabled(), false)
    button:Show()
    equal(button:IsEnabled(), true)
end)

test("the page of a boss begins with the player's own role", function()
    local game = boot()
    local core, ui = game.core, game.ui
    ui:show()
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    local view = ui.dungeonGuide
    for _, stop in ipairs(view.stops) do
        if stop.name == "Princess Theradras" then
            view:choose(stop)
        end
    end
    -- The roles from top to bottom, with a star on the panel.
    local function roles(offered)
        core.groups:chooseRoles(offered)
        view:layoutPage()
        game.client.settle()
        local rows, names = {}, {}
        for _, step in ipairs(view.blocks.pools.step) do
            if step:IsVisible() and step.label:GetText() ~= "" then
                rows[#rows + 1] = step
            end
        end
        table.sort(rows, function(a, b)
            return a:GetTop() > b:GetTop()
        end)
        for index, step in ipairs(rows) do
            names[index] = step.label:GetText() .. (step.panel:IsShown() and "*" or "")
        end
        return table.concat(names, " ")
    end
    -- The others wait in one line, and a click opens them.
    equal(roles(2), "Healer*")
    local fold = view.blocks.pools.fold[1]
    equal(fold.note:GetText(), "Tank · DPS")
    fold:Click()
    equal(roles(2), "Healer* Tank DPS")
    equal(roles(5), "Tank* DPS* Healer")
    -- Nothing stands out when the role can be any.
    equal(roles(7), "Tank Healer DPS")
end)

test("a drop says on its card how much it improves the player", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    ui:navigate("dungeonLoot", nil, { key = "maraudon" })
    local view = ui.dungeonLoot
    game.tick(1)
    view.audience.buttons.all:Click()
    game.tick(1)
    local row = view.itemRows[1]
    local id = assert(row and row.item.id)
    local function card(value)
        view.upgrades.values = { [id] = value }
        view:draw()
        return row.gain:IsShown() and row.gain.label:GetText() .. " " .. row.gain.style or nil
    end
    equal(card(false), nil)
    equal(card({ kind = "gain", delta = 8.9, percent = 11.9 }), "+11,9% green")
    equal(card({ kind = "estimate", delta = 8.9, percent = 11.9 }), "+11,9% gold")
    equal(card({ kind = "gain", delta = 8.9 }), "+8,9 punti green")
    -- The name ends before it.
    assert(row.name:GetRight() <= row.gain:GetLeft())
end)

test("a button that is off has one look, whatever its kind, and says why", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local styles = Theme.buttonStyles
    local function shade(color)
        return ("%.2f %.2f %.2f"):format(color[1], color[2], color[3])
    end
    local function look(control)
        return shade({ control.label:GetTextColor() })
    end
    local pressed = 0
    for _, kind in ipairs({ "primary", "secondary", "red", "plain" }) do
        local control = Theme.actionButton(game.env.UIParent, kind, "Iscriviti", 120, function()
            pressed = pressed + 1
        end)
        equal(look(control), shade(styles[kind].text))
        Theme.allow(control, false, "Serve il livello 44.")
        equal(control:IsEnabled(), false)
        equal(look(control), shade(styles.off.text))
        -- Painted again by its page while it is off, it stays off.
        Theme.styleButton(control, kind)
        equal(look(control), shade(styles.off.text))
        equal(control.edges ~= nil and control.edges.TOP:IsShown() or false, kind ~= "plain")
        Theme.allow(control, true, "Serve il livello 44.")
        equal(look(control), shade(styles[kind].text))
    end
    equal(pressed, 0)
    -- The pointer reads the reason in place of the hint, and only while it holds.
    local control = Theme.actionButton(game.env.UIParent, "primary", "Iscriviti", 120)
    local said
    Theme.ownTooltip = {
        SetOwner = function() end,
        SetText = function(_, title)
            said = title
        end,
        AddLine = function(_, line)
            said = said .. ": " .. line
        end,
        Show = function() end,
        Hide = function()
            said = nil
        end,
    }
    Theme.allow(control, false, "Serve il livello 44.")
    run(control, "OnEnter")
    equal(said, "Iscriviti: Serve il livello 44.")
    run(control, "OnLeave")
    equal(said, nil)
    Theme.allow(control, true)
    run(control, "OnEnter")
    equal(said, nil)
    Theme.hint(control, "La gara", "Vince chi pesca di più.")
    run(control, "OnEnter")
    equal(said, "La gara: Vince chi pesca di più.")
    Theme.allow(control, false, "La gara è finita.")
    run(control, "OnEnter")
    equal(said, "La gara: La gara è finita.")
end)

test("the first opening makes Home alone, the other pages when they are asked for", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    equal(ui.activeView, ui.dashboard)
    equal(ui.members, nil)
    ui:navigate("members")
    equal(ui.activeView, ui.members)
    -- Losing the guild takes the open profile away, also before that page was made.
    ui.members.memberGuid = game.player.guid
    ui.core.state = "denied"
    ui:refresh()
    equal(ui.members.memberGuid, nil)
    ui.members = nil
    ui:refresh()
end)

test("the menu is laid out again only when something in it changes", function()
    local game = boot()
    local ui = game.ui
    ui.core.settings.railWide = nil
    ui:show()
    game.tick(60)
    local home = ui.railItems.overview or ui.railItems.home
    local item
    for _, each in pairs(ui.railItems) do
        item = each ~= home and each:IsShown() and each.group.section and each or item
    end
    local moved = 0
    local set = item.SetPoint
    function item.SetPoint(...)
        moved = moved + 1
        return set(...)
    end
    game.tick(3)
    equal(moved, 0)
    -- The page, the counts, the height and the width each draw it again.
    ui:openGroup(item.group)
    assert(moved > 0 and item.marker:IsShown())
    moved = 0
    ui.railCountCache = { expires = math.huge, character = ui.core.character, values = {} }
    ui.railCountCache.values[item.group.pages[1]] = 7
    game.tick(1)
    assert(moved > 0 and item.badge:IsShown() and item.badge.label:GetText() == "7")
    moved = 0
    ui.frame:SetSize(900, 560)
    game.tick(1)
    assert(moved > 0)
    moved = 0
    ui.core.settings.railWide = true
    ui:refresh()
    assert(moved > 0 and item.label:IsShown())
end)

test("the menu starts with its names at the first installation, and an update leaves it alone", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    ui.frame:SetSize(1120, 720)
    game.tick(1)
    assert(not ui.railCollapsed and ui.railItems.events.label:IsShown())
    ui.frame:SetSize(879, 720)
    game.tick(1)
    assert(ui.railCollapsed and not ui.railToggle:IsShown())
    local Store = game.runtime.Store
    equal(Store.open(nil)["local"].railWide, true)
    equal(Store.open({ schemaVersion = Store.schema, ["local"] = {}, guilds = {} })["local"].railWide, nil)
end)

test("an entry with a number opens the page that counts, and stays there", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    local item = ui.railItems.help
    local function count(values)
        ui.railCountCache = { expires = math.huge, character = ui.core.character, values = values }
        ui:refresh()
    end
    -- Without a number the entry opens its first page.
    count({})
    item:Click()
    equal(ui:currentTab(), "groups#help")
    -- With one, the page it belongs to; who is in the entry does not move.
    ui:navigate("overview")
    count({ groups = 2 })
    item:Click()
    equal(ui:currentTab(), "groups")
    ui:openTab("groups#help")
    item:Click()
    equal(ui:currentTab(), "groups#help")
    -- Not the page open there the last time.
    ui:navigate("tournaments")
    ui:navigate("overview")
    count({ calendar = 1 })
    ui.railItems.events:Click()
    equal(ui.page, "calendar")
end)

test("the one-pixel lines are sized again only when their scale or the screen changes", function()
    local game = boot()
    local env, Theme = game.env, game.runtime.Theme
    local sized, height = 0, 1440
    env.GetPhysicalScreenSize = function()
        return 2560, height
    end
    env.PixelUtil = {
        SetHeight = function(region)
            sized = sized + 1
            region:SetHeight(768 / height / region:GetEffectiveScale())
        end,
        SetWidth = function() end,
    }
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    local line = Theme.line(frame, "TOP", Theme.colors.gold)
    local other = Theme.line(frame, "BOTTOM", Theme.colors.gold)
    local scale = 1
    function line.GetEffectiveScale()
        return scale
    end
    equal(line:GetHeight(), 768 / 1440)
    Theme.refreshLines()
    sized = 0
    Theme.refreshLines()
    equal(sized, 0)
    scale = 2
    Theme.refreshLines()
    equal(sized, 1)
    equal(line:GetHeight(), 768 / 1440 / 2)
    equal(other:GetHeight(), 768 / 1440)
    height = 1080
    Theme.refreshLines()
    equal(line:GetHeight(), 768 / 1080 / 2)
    equal(other:GetHeight(), 768 / 1080)
end)

test("Membri says where who is online is, and who is in the same zone", function()
    local people = { { "Aldo", 1, "Orgrimmar" }, { "Bice", 4, "Tanaris" }, { "Carla", 3, "Tanaris" } }
    local game = boot({
        before = function(game)
            game.player.presence, game.player.zone = 1, "Tanaris"
            for _, row in ipairs(people) do
                local member = game.world:player(row[1], 6)
                member.presence, member.zone = row[2], row[3]
            end
        end,
        loaded = function(game)
            game.runtime.administratorName = game.player.name
        end,
    })
    local ui, L = game.ui, game.runtime.L
    ui:show()
    game.tick(60)
    ui:navigate("members")
    game.tick(1)
    local view = ui.members
    local function places()
        local found = {}
        for _, row in ipairs(view.table.rows) do
            if row:IsShown() then
                local name = row.cells.name:GetText():match("^%a+")
                local place, note = row.cells.place:GetText(), row.metas.place:GetText()
                found[#found + 1] = name .. " " .. place .. (note ~= "" and " " .. note or "")
            end
        end
        return table.concat(found, ", ")
    end
    equal(places(), "Aldo Orgrimmar, Bice Tanaris vicino, Muzio Tanaris")
    game.press(view.needChips.near)
    equal(places(), "Bice Tanaris vicino")
    game.press(view.needChips.near)
    -- The list is asked for while the page is open, and who moves is followed.
    local asked, aldo = game.player.rosterRequests or 0, game.world.players[2]
    game.tick(61)
    equal(game.player.rosterRequests, asked + 2)
    aldo.zone = "Tanaris"
    game.fire("GUILD_ROSTER_UPDATE")
    game.tick(1)
    equal(places(), "Aldo Tanaris vicino, Bice Tanaris vicino, Muzio Tanaris")
    view:openMember(aldo.guid)
    equal(view.profileView.status:GetText(), L.memberStatusOnline .. " · Tanaris")
    -- No room for all of it: class and race come first.
    view.profileView:render(view.profileView.selected, 360)
    equal(view.profileView.status:GetText(), L.memberStatusOnline)
    view:clearSelection()
    ui.frame:Hide()
    asked = game.player.rosterRequests
    game.tick(61)
    equal(game.player.rosterRequests, asked)
    -- A client that tells no zone: the page is the one of before.
    ui.frame:Show()
    for _, member in ipairs(game.world.players) do
        member.zone = nil
    end
    game.fire("GUILD_ROSTER_UPDATE")
    game.tick(1)
    equal(places(), "Aldo Online, Bice Online, Muzio Online")
end)

test("a skill-up starts the advice again only when a profession has a new rank", function()
    local game = boot()
    local core, player = game.ui.core, game.player
    local staves = { skillID = 136, name = "Bastoni", isHeader = false, rank = 40, maxRank = 45 }
    player.combatRole, player.weaponSkills = "DAMAGER", { [136] = staves }
    player.professions = { [9] = { id = 164, name = "Forgiatura", rank = 20, maximum = 150 } }
    player.professionSlots = { 9 }
    game.fire("SKILL_LINES_CHANGED")
    game.tick(3)
    local saved = core.profiles:localProfile(player.guid)
    equal(saved.professions.values[1].rank, 20)
    local function marks()
        core.guidamiInputsChanged = nil
        return ("%d %d %d"):format(
            core.activities.recommendationRevision,
            core.upgrades.revision,
            core.crafting.catalogueRevision
        )
    end
    -- Weapons and defense: the client says the same each time.
    local before, read = marks(), saved.professions.observedAt
    for _ = 1, 3 do
        staves.rank = staves.rank + 1
        game.fire("SKILL_LINES_CHANGED")
        game.tick(3)
    end
    equal(marks(), before)
    assert(saved.professions.observedAt > read, "the professions are read all the same")
    player.professions[9].rank = 21
    game.fire("SKILL_LINES_CHANGED")
    game.tick(3)
    equal(saved.professions.values[1].rank, 21)
    local advice, comparisons, catalogue = marks():match("(%d+) (%d+) (%d+)")
    local oldAdvice, oldComparisons, oldCatalogue = before:match("(%d+) (%d+) (%d+)")
    assert(tonumber(advice) > tonumber(oldAdvice), "the advice")
    assert(tonumber(comparisons) > tonumber(oldComparisons), "the comparisons")
    assert(tonumber(catalogue) > tonumber(oldCatalogue), "the catalogue")
end)

test("the talents of one's own profile are asked for again only when they are not whole", function()
    local game = boot()
    local ui, profiles = game.ui, game.ui.core.profiles
    ui:show()
    game.tick(60)
    ui:navigate("members")
    ui.members:openMember(game.player.guid)
    game.tick(3)
    local asked = 0
    function profiles.markProfileDirty(_, category)
        asked = asked + (category == "talents" and 1 or 0)
    end
    for index, status in ipairs({ "committed", "incomplete" }) do
        profiles.buildStatus = status
        ui.members.profileView:selectTab("summary")
        ui.members.profileView:selectTab("talents")
        equal(asked, index - 1, status)
    end
end)

test("a rounded box keeps its picture when its color changes", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local fill, edges = Theme.roundBox(game.env.UIParent, { 0.1, 0.2, 0.3, 1 }, { 1, 1, 1, 1 })
    local picture = fill:GetTexture()
    assert(picture:find("CornerFill.tga", 1, true))
    fill:SetColorTexture(0.5, 0.6, 0.7)
    equal(fill:GetTexture(), picture)
    equal(table.concat({ fill:GetVertexColor() }, " "), "0.5 0.6 0.7 1")
    Theme.setOutline(edges, { 0.2, 0.4, 0.6, 0.5 })
    assert(edges.TOP:GetTexture():find("CornerLine.tga", 1, true))
    equal(table.concat({ edges.TOP:GetVertexColor() }, " "), "0.2 0.4 0.6 0.5")
    Theme.showOutline(edges, false)
    equal(edges.TOP:IsShown(), false)
end)

test("only the ends of adjacent buttons are rounded, also when one is hidden", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local control = Theme.segmented(
        game.env.UIParent,
        { { "a", "A" }, { "b", "B" }, { "c", "C" } },
        function() end
    )
    local function shapes()
        local list = {}
        for index, option in ipairs(control.order) do
            list[index] = option:IsShown() and option.fill.corners or "-"
        end
        return table.concat(list, " ")
    end
    equal(shapes(), "left straight right")
    control.order[3]:Hide()
    control.layout()
    equal(shapes(), "left right -")
    control.select("b")
    equal(control.order[2].fill.corners, "right")
end)

test("without the parts of the client the boxes keep their straight corners", function()
    local game = boot()
    local Theme, Region = game.runtime.Theme, getmetatable(game.env.UIParent).__index
    local saved = Region.SetTextureSliceMargins
    Region.SetTextureSliceMargins = nil
    local ok, problem = pcall(function()
        local control = Theme.actionButton(game.env.UIParent, "primary", "Iscriviti", 120)
        assert(control.edges.TOP and control.edges.LEFT)
        equal(control.fill.corners, nil)
        local _, edges = Theme.raise(game.env.UIParent, { 0, 0, 0, 1 })
        assert(edges.BOTTOM)
    end)
    Region.SetTextureSliceMargins = saved
    assert(ok, problem)
end)

test("a chosen row is straight where its mark is and hides its line", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local row = Theme.tableRow(game.env.UIParent, function() end)
    Theme.selectRow(row, true)
    equal(row.fill.corners, "right")
    equal(row.edge:IsShown(), false)
    Theme.selectRow(row, false)
    equal(row.fill.corners, "straight")
    equal(row.edge:IsShown(), true)
end)

test("the border of an item leaves with its picture", function()
    local game = boot()
    local Widgets = game.runtime.Widgets
    local row = game.env.CreateFrame("Button", nil, game.env.UIParent)
    Widgets.itemIcon(row, 28, 6, true)
    Widgets.setItem(row, 2589)
    equal(row.itemEdge:IsShown(), true)
    equal(row.itemEdge.corners, "line")
    Widgets.setItem(row, nil)
    equal(row.itemEdge:IsShown(), false)
end)

test("a bar too low for two corners keeps its straight line", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local function rounded(height)
        local count = 0
        for _, region in ipairs({ Theme.progress(game.env.UIParent, height):GetRegions() }) do
            count = count + (region.corners and 1 or 0)
        end
        return count
    end
    equal(rounded(5), 0)
    equal(rounded(6), 2)
end)

test("a row has its color from the first time it is drawn", function()
    local game = boot()
    local Theme = game.runtime.Theme
    local function drawn(selected)
        local row = Theme.tableRow(game.env.UIParent, function() end)
        Theme.selectRow(row, selected)
        return table.concat({ row.fill:GetVertexColor() }, " ")
    end
    local red, green, blue = unpack(Theme.colors.selected)
    equal(drawn(true), table.concat({ red, green, blue, 1 }, " "))
    equal(drawn(false), "0 0 0 0")
end)

test("the frame of the main window is rounded and stands over its pages", function()
    local game = boot()
    game.ui:build()
    local frame = game.ui.frame
    local line = frame.raised:GetRegions()
    equal(line.corners, "window")
    assert(line:GetTexture():find("CornerWindow.tga", 1, true))
    for _, child in ipairs({ frame:GetChildren() }) do
        if child ~= frame.raised and child:GetFrameStrata() == frame:GetFrameStrata() then
            assert(child:GetFrameLevel() < frame.raised:GetFrameLevel())
        end
    end
end)

-- The way back of the mouse ---------------------------------------------------

local function press(control)
    assert(control:IsVisible() and control:IsEnabled(), "the button can be pressed")
    control:GetScript("OnClick")(control, "LeftButton")
end

test("Indietro leads to the page one came from, then up the path, and leaves on a first page", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    assert(not ui.backButton:IsShown(), "Panoramica has nothing before it")
    -- From a link: the dungeon, then its guide.
    ui:navigate("activities", nil, { dungeonKey = "maraudon" })
    game.tick(1)
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    game.tick(1)
    -- The loot and back to the guide is not a way longer.
    ui:navigate("dungeonLoot", nil, { key = "maraudon" })
    game.tick(1)
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    game.tick(1)
    press(ui.backButton)
    equal(ui.page, "activities")
    press(ui.backButton)
    equal(ui.page, "overview")
    assert(not ui.backButton:IsShown())
    -- A name of the path goes up: what was below is no way back.
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    game.tick(1)
    press(ui.crumbs[2])
    equal(ui.page, "activities")
    press(ui.backButton)
    equal(ui.page, "dungeonLoot")
    assert(not ui.backButton:IsShown(), "the list is the first page")
    -- The arrow beside a name opens the list alone.
    ui:navigate("dungeonGuide", nil, { key = "maraudon" })
    game.tick(1)
    press(ui.crumbs[2].more)
    assert(ui.pathMenu.screen:IsVisible() and ui.page == "dungeonGuide")
    ui.pathMenu.screen:Hide()
    -- The menu is a new beginning.
    press(ui.railItems.class)
    assert(ui.page ~= "dungeonGuide" and not ui.backButton:IsShown())
end)

test("Indietro takes the place of the link of a page, and its tab leads out of it too", function()
    local game = boot()
    local ui = game.ui
    ui:show()
    game.tick(60)
    ui:navigate("groups")
    game.tick(1)
    local view = ui:viewOf("groups")
    view:begin("quests")
    game.tick(1)
    assert(view.form:IsVisible() and not view.formBack:IsShown(), "only the title is left of its link")
    press(ui.backButton)
    assert(not view.form:IsVisible() and ui.page == "groups", "first out of the form")
    press(ui.backButton)
    equal(ui.page, "overview")
    -- A link straight to something inside goes back to where it was pressed.
    ui:navigate("groups")
    view:begin("quests")
    ui:refresh()
    game.tick(1)
    local tab = ui.tabs.groups
    press(tab)
    assert(not view.form:IsVisible() and ui.page == "groups")
    assert(not tab:IsEnabled(), "nothing more to leave")
end)
