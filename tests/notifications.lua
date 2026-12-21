local addon, equal, test = ...
local N = addon.Notifications
local me, at = "Player-1-A", 1800000000

test("every produced notice key has one registered category, tier and Italian text", function()
    local tiers = { high = true, medium = true, low = true }
    for _, file in ipairs({ "Viperium/Viperium.toc" }) do
        local toc = assert(io.open(file, "r"))
        for line in toc:lines() do
            local skip = { ["Locale.lua"] = true, ["Notifications.lua"] = true, ["InboxView.lua"] = true }
            if line:match("%.lua$") and not skip[line] then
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
    -- Technical notices stay in the center by default (owner, 2026-12-21).
    equal(N.tier("noticeAccess"), "low")
    equal(N.tier("noticeChat"), "low")
    equal(N.presentation({}, "noticeAccess"), "center")
    equal(N.presentation({ noticePreferences = { technical = "popup" } }, "noticeChat"), "toast")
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
    equal(prefs.technical, "center")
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

test("toast duration preference accepts only the offered values", function()
    equal(N.duration({}), 5)
    equal(N.duration({ noticePreferences = { duration = 12 } }), 12)
    equal(N.duration({ noticePreferences = { duration = 7 } }), 5)
end)
