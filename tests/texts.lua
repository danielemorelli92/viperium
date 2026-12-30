local addon, _, equal, test = ...
local L = addon.L

-- A region of the client that keeps its text.
local function region()
    local text = ""
    return {
        GetText = function()
            return text
        end,
        SetText = function(_, value)
            text = value
        end,
        SetShown = function() end,
    }
end

local function list(count)
    local rows = {}
    for index = 1, count do
        rows[index] = {}
    end
    return rows
end

test("a text is written in one file only, and the files of the texts come before the others", function()
    local home, others = {}, false
    for line in io.lines("Viperium/Viperium.toc") do
        local file = line:match("^(Locale%a*)%.lua")
        if file then
            assert(not others, file .. " comes after Terms.lua")
            for text in io.lines("Viperium/" .. file .. ".lua") do
                local key = text:match("^L%.([%w_]+) = ")
                assert(
                    not key or not home[key],
                    ("L.%s is in %s and in %s"):format(key or "", home[key] or "", file)
                )
                home[key or ""] = file
            end
        end
        others = others or line:match("^Terms%.lua") ~= nil
    end
    assert(others and home.title == "Locale" and home.releaseChanges == "LocaleReleases")
end)

test("one quest, one item and one member are not written with a plural", function()
    local better
    local loot = {
        key = "dungeon",
        upgrades = {
            best = function()
                return better
            end,
        },
    }
    local function dungeon(quests, items)
        better = list(items)
        return addon.ActivitiesView.summary(loot, { plan = { total = quests, found = {}, deliver = {} } })
    end
    equal(dungeon(1, 1), L.activityQuestOne .. " · " .. L.activityUpgradeOne)
    equal(dungeon(2, 3), L.activityQuestCount:format(2) .. " · " .. L.activityUpgradeCount:format(3))

    -- Who knows a recipe: the player, a member by name and how many others.
    local function known(own, members)
        local recipe = { spell = 1, professionName = "Alchemy", own = own, members = list(members) }
        for _, member in ipairs(recipe.members) do
            member.name = "Mira"
        end
        return addon.SearchView:detail(recipe)
    end
    equal(known(true, 0), L.searchRecipe:format("Alchemy", L.searchKnownOwn))
    equal(known(true, 1), L.searchRecipe:format("Alchemy", L.searchKnownOwnMoreOne))
    equal(known(true, 2), L.searchRecipe:format("Alchemy", L.searchKnownOwnMore:format(2)))
    equal(known(nil, 1), L.searchRecipe:format("Alchemy", L.searchKnownOne:format("Mira")))
    equal(known(nil, 2), L.searchRecipe:format("Alchemy", L.searchKnownMoreOne:format("Mira")))
    equal(known(nil, 3), L.searchRecipe:format("Alchemy", L.searchKnownMore:format("Mira", 2)))
end)

test("one talent point, one material and one event have their own words", function()
    local guide = { level = 10, core = { platform = { api = {} } } }
    local layout = { order = { { 5176, 5 } } }
    assert(addon.ClassGuideView.talentAdvice(guide, layout):find(L.classGuidePointsAtOne:format(10), 1, true))
    guide.level = 11
    assert(addon.ClassGuideView.talentAdvice(guide, layout):find(L.classGuidePointsAt:format(11, 2), 1, true))

    local order = {
        assignee = "me",
        owner = "you",
        status = "materials",
        revision = 1,
        service = true,
        quantity = 1,
        sent = 0,
        received = 0,
        expires = 86400,
        materials = { { item = 1, needed = 5, promised = 5, received = 4, returned = 0 } },
    }
    local crafting = setmetatable({
        core = {
            character = "me",
            platform = {
                serverTime = function()
                    return 0
                end,
            },
        },
        service = {
            pendingFor = function() end,
            deliverySuggestions = function()
                return {}
            end,
            canDraft = function() end,
        },
        itemName = function()
            return "Thorium Bar"
        end,
    }, { __index = addon.CraftingView })
    equal(crafting:nextStep(order).text, L.craftStepMissingOne:format("Thorium Bar"))
    order.materials[1].received = 2
    equal(crafting:nextStep(order).text, L.craftStepMissing:format(3, "Thorium Bar"))

    -- The events changed while the player was away: five have a button.
    local changes
    local calendar = {
        offline = region(),
        offlineTitle = region(),
        offlineMore = region(),
        offlineButtons = { region() },
        service = {
            offlineChanges = function()
                return changes
            end,
        },
    }
    local function others(count)
        changes = {}
        for index = 1, count do
            changes[index] = { event = { title = "Raid", start = 1800000000 } }
        end
        addon.CalendarView.refreshOffline(calendar)
        return calendar.offlineMore:GetText()
    end
    equal(others(1), "")
    equal(others(2), L.calendarOfflineMoreOne)
    equal(others(3), L.calendarOfflineMore:format(2))
end)

test("one completion of a reputation is written as one", function()
    local Guide, Detail = addon.ReputationGuide, addon.ReputationDetailView
    local context = { level = 60, skills = {} }
    local function lines(missing, chapter)
        local standing = { rank = 6, standing = Guide.floors[7] - missing }
        local texts = {}
        Detail[chapter]({
            status = Guide.status(Guide.faction(576), standing, context),
            context = context,
            mapped = function() end,
        }, function(card)
            for _, line in ipairs(card.lines or {}) do
                texts[#texts + 1] = line.text
                texts[#texts + 1] = line.right
            end
        end)
        return table.concat(texts, "\n")
    end
    local revered = addon.HomeAdvice.standingName(7)
    assert(lines(1, "pathCards"):find(L.reputationTimesShortOne, 1, true))
    assert(lines(1, "sourceCards"):find(L.reputationSourceTimesOne:format(revered), 1, true))
    assert(lines(500, "pathCards"):find(L.reputationTimesShort:format("100"), 1, true))
    assert(lines(500, "sourceCards"):find(L.reputationSourceTimes:format("100", revered), 1, true))
end)
