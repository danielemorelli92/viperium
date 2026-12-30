local addon, _, equal, test = ...
local N = addon.Notifications
local me, at = "Player-1-A", 1800000000

test("every produced notice key has one registered category, tier and Italian text", function()
    local tiers = { high = true, medium = true, low = true }
    for _, file in ipairs({ "Viperium/Viperium.toc" }) do
        local toc = assert(io.open(file, "r"))
        for line in toc:lines() do
            local skip = { ["Notifications.lua"] = true, ["InboxView.lua"] = true }
            if line:match("%.lua$") and not line:match("^Locale") and not skip[line] then
                local source = assert(io.open("Viperium/" .. line, "r"))
                local text = source:read("*a")
                source:close()
                for key in text:gmatch('"(notice%u%w*)"') do
                    if type(addon.L[key]) == "string" and key ~= "noticeTop" and key ~= "noticeBottom" then
                        assert(N.known(key), key .. " is produced but not registered")
                    end
                end
            end
        end
        toc:close()
    end
    local categories = {}
    for _, category in ipairs(N.categories) do
        categories[category] = true
        equal(type(addon.L.noticeCategories[category]), "string")
    end
    for _, key in ipairs({ "noticeGroup", "noticeSignalPvp", "noticeCompetitionEnd", "noticeCalendarEnd" }) do
        assert(N.known(key))
    end
    for key in pairs(addon.L) do
        if N.known(key) then
            assert(tiers[N.tier(key)], key)
            assert(categories[N.category(key)], key)
        end
    end
    equal(N.tier("noticeOrder"), "high")
    equal(N.tier("noticeRecipeAvailable"), "high")
    equal(N.tier("noticeCalendarChanged"), "high")
    equal(N.tier("noticeAnnouncement"), "high")
    -- Technical faults left the center for the technical log (owner, 2026-12-21).
    for _, key in ipairs({ "noticeAccess", "noticeChat", "noticeSend" }) do
        equal(N.known(key), false)
    end
    equal(N.tier("noticeCompatibleOrder"), "medium")
    equal(N.tier("noticeRecipeUpgrade"), "medium")
    equal(N.tier("noticeSignalHelp"), "medium")
    equal(N.tier("noticeCompetition"), "medium")
    equal(N.tier("noticeCraftOpportunity"), "low")
    equal(N.tier("noticeEvent"), "low")
    equal(N.tier("noticeCompetitionResult"), "low")
    equal(N.tier("noticeSignalQuesting"), "low")
    -- Unknown keys stay quiet and are never stored.
    equal(N.tier("noticeFuture"), "low")
    equal(N.add({}, me, "noticeFuture", at), false)
end)

test("default presentation follows the tier and shared quests start disabled", function()
    local settings = {}
    N.migrate(settings)
    equal(N.presentation(settings, "noticeOrder"), "popup")
    equal(N.presentation(settings, "noticeCompatibleOrder"), "toast")
    equal(N.presentation(settings, "noticeEvent"), "center")
    equal(N.presentation(settings, "noticeSignalQuesting"), "off")
    equal(N.presentation(settings, "noticeCompetitionPoints"), "toast")
    equal(N.add(settings, me, "noticeOrder", at, nil, "a"), "popup")
    equal(N.add(settings, me, "noticeCompatibleOrder", at, nil, "b"), "toast")
    local shown, stored = N.add(settings, me, "noticeEvent", at, nil, "c")
    equal(shown, false)
    equal(stored, true)
    equal(N.add(settings, me, "noticeSignalQuesting", at, nil, "d"), false)
    equal(#N.list(settings, me, at), 3)
    local prefs = N.preferences(settings, true)
    -- Explicit category choices override the tier; popup keeps the small toast
    -- for non-high keys.
    prefs.events, prefs.orders, prefs.quests = "popup", "center", "popup"
    equal(N.presentation(settings, "noticeEvent"), "toast")
    equal(N.presentation(settings, "noticeOrder"), "center")
    equal(N.presentation(settings, "noticeCompatibleOrder"), "center")
    equal(N.presentation(settings, "noticeSignalQuesting"), "toast")
    prefs.competitions = "off"
    equal(N.presentation(settings, "noticeCompetitionPoints"), "off")
    prefs.competitionPoints = "popup"
    equal(N.presentation(settings, "noticeCompetitionPoints"), "toast")
end)

test("saved notice preferences migrate once without losing explicit choices", function()
    local legacy = {
        noticeMode = "center",
        noticePreferences = { orders = "off", groups = "popup", bottom = true, duration = 8, sound = true },
    }
    -- Unmigrated settings still honour the legacy global mode.
    equal(N.categoryMode(legacy, "recipes"), "center")
    N.migrate(legacy)
    local prefs = legacy.noticePreferences
    equal(prefs.version, N.version)
    equal(prefs.orders, "off")
    equal(prefs.groups, "popup")
    equal(prefs.quests, "popup")
    equal(prefs.recipes, "center")
    equal(prefs.technical, nil)
    equal(prefs.competitionPoints, nil)
    equal(prefs.bottom, true)
    equal(prefs.duration, 8)
    equal(prefs.sound, true)
    equal(legacy.noticeMode, "center")
    -- A second run and later explicit changes are stable.
    prefs.recipes = nil
    N.migrate(legacy)
    equal(prefs.recipes, nil)
    equal(N.categoryMode(legacy, "recipes"), "auto")

    local muted = { noticeMode = "off" }
    N.migrate(muted)
    equal(N.presentation(muted, "noticeOrder"), "off")
    equal(N.presentation(muted, "noticeSignalQuesting"), "off")

    local default = { noticeMode = "popup" }
    N.migrate(default)
    equal(N.presentation(default, "noticeEvent"), "center")
    equal(N.presentation(default, "noticeOrder"), "popup")
    equal(N.preferences(default).quests, nil)

    local future = { noticeMode = "off", noticePreferences = { version = N.version + 1 } }
    N.migrate(future)
    equal(future.noticePreferences.orders, nil)
end)

test("history keeps 30 days with a hard bound and prunes every character privately", function()
    local settings = {}
    N.migrate(settings)
    for index = 1, N.limit + 25 do
        N.add(settings, me, "noticeOrder", at + index, nil, "order-" .. index)
    end
    local rows = N.list(settings, me, at + N.limit + 25)
    equal(#rows, N.limit)
    equal(rows[1].scope, "order-26")
    equal(#N.list(settings, "Player-1-B", at + N.limit), 0)
    -- Entries older than the retention disappear; recent ones and read state stay.
    settings.notices[me] = {
        { key = "noticeOrder", at = at - N.retention - 1, scope = "old" },
        { key = "noticeOrder", at = at - 20 * 86400, scope = "recent", read = true },
    }
    settings.notices["Player-1-B"] = { { key = "noticeOrder", at = at - N.retention - 5 } }
    rows = N.list(settings, me, at)
    equal(#rows, 1)
    equal(rows[1].read, true)
    N.migrate(settings, at)
    equal(#settings.notices[me], 1)
    equal(settings.notices["Player-1-B"], nil)
end)

test("ignored opportunities are not repeated without change while updates still group", function()
    local settings = {}
    N.migrate(settings)
    equal(
        N.add(settings, me, "noticeCompatibleOrder", at, nil, "owner/1", "crafting", "owner/1", "g"),
        "toast"
    )
    equal(
        N.add(settings, me, "noticeCompatibleOrder", at + 3600, nil, "owner/1", "crafting", "owner/1", "g"),
        false
    )
    equal(#N.list(settings, me, at + 3600), 1)
    equal(N.list(settings, me, at + 3600)[1].count, nil)
    -- A changed opportunity (new revision in the scope) is announced again.
    equal(N.add(settings, me, "noticeRecipeWanted", at, "x", "o/1:1", "recipeExchange", "o/1", "g"), "toast")
    equal(
        N.add(settings, me, "noticeRecipeWanted", at + 10, "x", "o/1:2", "recipeExchange", "o/1", "g"),
        "toast"
    )
    -- Updates to an own order group within the cooldown and repeat afterwards.
    equal(N.add(settings, me, "noticeOrder", at, nil, "own", "crafting", "own", "g"), "popup")
    equal(N.add(settings, me, "noticeOrder", at + 10, nil, "own", "crafting", "own", "g"), false)
    equal(N.add(settings, me, "noticeOrder", at + 120, nil, "own", "crafting", "own", "g"), "popup")
    local grouped = 0
    for _, row in ipairs(N.list(settings, me, at + 120)) do
        if row.key == "noticeOrder" then
            grouped = grouped + (row.count or 1)
        end
    end
    equal(grouped, 3)
end)

test("deleting the read notices keeps the unread ones and never brings one back", function()
    local settings = {}
    local function add(key, time, scope, guild, offline, occurred)
        return N.add(settings, me, key, time, nil, scope, nil, nil, guild, offline, occurred)
    end
    add("noticeOrder", at, "order", "g")
    add("noticeCompatibleOrder", at, "offer", "g")
    add("noticeCalendarChanged", at, "event", "g", true, at - 500)
    add("noticeOrder", at, "elsewhere", "other")
    add("noticeOrder", at, "unread", "g")
    for index = 1, 4 do
        settings.notices[me][index].read = true
    end
    equal(N.deleteRead(settings, me, "g", at + 1), 3)
    local left = N.list(settings, me, at + 1)
    equal(#left, 2)
    equal(left[1].scope, "elsewhere")
    equal(left[2].scope, "unread")
    equal(N.deleteRead(settings, me, "g", at + 1), 0)
    -- After a reload the same offer and the same recovered change stay away.
    N.migrate(settings, at + 100)
    equal(add("noticeCompatibleOrder", at + 100, "offer", "g"), false)
    equal(add("noticeCalendarChanged", at + 100, "event", "g", true, at - 500), false)
    equal(#N.list(settings, me, at + 100), 2)
    -- A new fact is told, also right after the deletion of a similar one.
    equal(add("noticeOrder", at + 2, "order", "g"), "popup")
    equal(add("noticeCalendarChanged", at + 2, "event", "g", true, at), "popup")
    equal(#N.list(settings, me, at + 100), 4)
    -- What is kept against a repeat expires with the history.
    N.migrate(settings, at + N.retention + 50)
    equal(settings.notices[me], nil)
end)

test("toast duration preference accepts only the offered values", function()
    equal(N.duration({}), 5)
    equal(N.duration({ noticePreferences = { duration = 12 } }), 12)
    equal(N.duration({ noticePreferences = { duration = 7 } }), 5)
end)

test("a card gets a short title and the rest as its detail", function()
    local L = addon.L
    local kicker, title, detail = N.parts("noticeCompetitionChanged", "Caccia")
    equal(kicker, L.noticeCategories.competitions)
    equal(title, "Gara modificata")
    equal(detail, "Caccia\nControlla orario, zona e regole")
    kicker, title, detail = N.parts("noticeCalendarStart", "Serata", nil, "important")
    equal(kicker, L.noticeCategories.calendar .. " · " .. L.noticeImportant)
    equal(title, L.noticeCalendarStart)
    equal(detail, "Serata")
    title, detail = select(2, N.parts("noticeOrderUnassigned"))
    equal(title, "Un tuo ordine è ancora senza artigiano")
    equal(detail, nil)
    title = select(2, N.parts("noticeCompetitionPoints", "Gara", 1))
    equal(title, L.noticeCompetitionOnePoint)
end)

test("the cards keep the place and size of the player and earlier choices", function()
    local Card = addon.NoticeCard
    equal(Card.placement({}), "left")
    equal(Card.placement({ bottom = true }), "bottom")
    equal(Card.placement({ bottom = true, place = "top" }), "top")
    equal(Card.placement({ place = "custom", x = 0.2, y = -0.1 }), "custom")
    equal(Card.placement({ place = "custom", x = 7, y = 0 }), "left")
    equal(Card.scale({ scale = 1.2 }), 1.2)
    equal(Card.scale({ scale = 9 }), 1)
    -- Upper half: the top edge is kept; lower half: the bottom one, without
    -- the room of the cards before it.
    local x, y = Card.dragged(800, 900, 80, 1600, 1000, 0)
    equal(x, 0)
    equal(y, 0.44)
    x, y = Card.dragged(400, 200, 80, 1600, 1000, 100)
    equal(x, -0.25)
    equal(y, -0.44)
end)

test("a notice makes one quiet sound unless it is turned off", function()
    local Card, played, now = addon.NoticeCard, {}, 100
    local core = {
        settings = {},
        platform = {
            api = {
                PlaySound = function(id)
                    played[#played + 1] = id
                end,
                SOUNDKIT = { UI_BNET_TOAST = 7, MAP_PING = 8 },
            },
            time = function()
                return now
            end,
            read = function(_, call, ...)
                return call(...)
            end,
        },
    }
    equal(Card.sound(core), "UI_BNET_TOAST")
    equal(Card.sound(core), nil)
    now = 120
    equal(Card.sound(core), "UI_BNET_TOAST")
    core.settings.noticePreferences = { sound = false }
    now = 140
    equal(Card.sound(core), nil)
    equal(#played, 2)
    -- The race sounds followed the old switch and now have their own.
    equal(addon.RaceHud.soundsOn({}), false)
    equal(addon.RaceHud.soundsOn({ sound = true }), true)
    equal(addon.RaceHud.soundsOn({ sound = true, raceSounds = false }), false)
end)
