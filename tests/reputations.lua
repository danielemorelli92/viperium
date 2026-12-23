local addon, equal, test = ...
local L, Guide, Advice, Settings = addon.L, addon.ReputationGuide, addon.HomeAdvice, addon.HomeSettings

local function plan(level, standings, skills)
    return Guide.plan(standings or {}, { level = level, skills = skills or {} })
end
local function standing(rank, value)
    return { rank = rank, standing = value }
end
local function position(rows, id)
    for index, row in ipairs(rows) do
        if row.faction.id == id then
            return index, row
        end
    end
end

test("every reputation has Italian texts, reachable steps and rewards of the named profession", function()
    local seen = {}
    for _, faction in ipairs(Guide.factions) do
        assert(not seen[faction.id], faction.name)
        seen[faction.id] = true
        local text = assert(L.reputationGuide[faction.id], faction.name)
        assert(text.summary ~= "")
        equal(#text.steps, #faction.steps)
        assert(#faction.rewards > 0)
        local rank = 0
        for _, reward in ipairs(faction.rewards) do
            assert(reward.rank >= rank and reward.rank <= 8, faction.name)
            rank = reward.rank
            if reward.versions then
                equal(reward.versions[1][2], reward.item)
                for index = 2, #reward.versions do
                    assert(reward.versions[index][1] < reward.versions[index - 1][1], faction.name)
                end
            end
            if reward.skill then
                assert(L.reputationSkills[reward.skill])
            end
            -- Every other skill reward teaches a recipe of that profession.
            if reward.skill and not reward.minor then
                local listed = false
                for _, item in ipairs(addon.RecipeItems[reward.skill]) do
                    listed = listed or item == reward.item
                end
                assert(listed, faction.name .. " " .. reward.item)
            end
        end
    end
    for id in pairs(L.reputationGuide) do
        assert(seen[id], id)
    end
end)

test("a reputation counts the missing points and the completions to the next useful reward", function()
    local faction = Guide.faction(576)
    -- No row from the client: the published starting standing, marked unknown.
    local fresh = Guide.status(faction, nil, { level = 50, skills = {} })
    equal(fresh.known, false)
    equal(fresh.rank, 3)
    -- Without a recipe profession the first useful reward is at Honored.
    equal(fresh.target, 6)
    equal(fresh.missing, 12000)
    local tailor = Guide.status(faction, standing(4, 1850), { level = 50, skills = { [165] = 300 } })
    equal(tailor.known, true)
    equal(tailor.target, 5)
    equal(tailor.missing, 1150)
    equal(tailor.steps[2].count, 23)
    -- A quest already done is passed over.
    local done = Guide.status(faction, standing(4, 0), {
        level = 50,
        skills = {},
        completed = function(id)
            return id == 6131
        end,
    })
    equal(done.steps[1].state, "done")
    equal(done.step.index, 2)
    equal(Guide.status(faction, standing(8, 42000), { level = 60, skills = {} }).complete, true)
end)

test("reputations follow the level, the professions and what was started", function()
    local rows = plan(12)
    local _, supply = position(rows, 2587)
    equal(supply.state, "now")
    local _, dawn = position(rows, 529)
    equal(dawn.state, "later")
    -- The paid zone's reputation is proposed only once begun.
    local _, nightclaw = position(rows, 2758)
    equal(nightclaw.state, "later")
    _, nightclaw = position(plan(12, { [2758] = standing(4, 200) }), 2758)
    equal(nightclaw.state, "now")
    -- A finished one goes last.
    rows = plan(60, { [529] = standing(8, 42000) })
    equal(rows[#rows].faction.id, 529)
    -- The recipes of a profession the character has raise the score.
    local _, plain = position(plan(50), 2787)
    local _, smith = position(plan(50, nil, { [164] = 200 }), 2787)
    equal(plain.state, "later")
    equal(smith.state, "now")
    for level = 10, 60 do
        equal(plan(level)[1].state, "now")
    end
end)

test("no reward item is listed twice in one reputation", function()
    for _, faction in ipairs(Guide.factions) do
        local seen = {}
        for _, reward in ipairs(faction.rewards) do
            for _, version in ipairs(reward.versions or { { 1, reward.item } }) do
                assert(not seen[version[2]], faction.name .. " " .. version[2])
                seen[version[2]] = true
            end
        end
    end
end)

test("a reward with several levels shows the best version the character can use", function()
    local belt = { rank = 6, item = 1, versions = { { 58, 1 }, { 48, 2 }, { 28, 3 } } }
    for _, row in ipairs({ { 60, 1, 58 }, { 50, 2, 48 }, { 48, 2, 48 }, { 30, 3, 28 }, { 10, 3, 28 } }) do
        local item, level = Guide.version(belt, row[1])
        equal(item, row[2])
        equal(level, row[3])
    end
    equal(Guide.usable(belt, { level = 27, skills = {} }), "later")
    equal(Guide.usable(belt, { level = 28, skills = {} }), "yes")
end)

test("the reward filter follows class and professions, and consumables are never a goal", function()
    local faction = {
        rewards = {
            { rank = 5, item = 1, minor = true },
            { rank = 6, item = 2 },
            { rank = 6, item = 3, skill = 165, need = 285 },
            { rank = 7, item = 4 },
        },
    }
    local context = {
        level = 50,
        skills = {},
        fits = function(reward)
            return reward.item ~= 2
        end,
    }
    local sections, total = Guide.rewardSections(faction, context, true)
    equal(total, 2)
    equal(sections[1].rank, 7)
    equal(sections[2].rank, nil)
    equal(sections[2].rows[1].item, 1)
    equal((Guide.nextRewards(faction, 4, context)), 7)
    local everything
    sections, everything = Guide.rewardSections(faction, context, false)
    equal(everything, 4)
    equal(sections[1].rows[1].use, "no")
    context.skills[165] = 200
    equal((Guide.nextRewards(faction, 4, context)), 6)
end)

test("the class filter reads item types and the classes a trinket names", function()
    local items = {
        [272060] = { "INVTYPE_TRINKET", 4, 0 },
        [272061] = { "INVTYPE_TRINKET", 4, 0 },
        [272103] = { "INVTYPE_SHOULDER", 4, 1 },
        [272105] = { "INVTYPE_SHOULDER", 4, 2 },
        [272107] = { "INVTYPE_SHOULDER", 4, 4 },
    }
    local classes = { [272060] = "Classi: Mago, Druido", [272061] = "Classi: Mago, Prete" }
    local fake = {
        api = {
            ITEM_CLASSES_ALLOWED = "Classi: %s",
            UnitLevel = function()
                return 60
            end,
            UnitClass = function()
                return "Druido", "DRUID", 11
            end,
            C_Item = {
                GetItemInfoInstant = function(id)
                    local row = items[id]
                    if row then
                        return id, nil, "Tipo", row[1], nil, row[2], row[3]
                    end
                end,
            },
            C_TooltipInfo = {
                GetHyperlink = function(link)
                    local id = tonumber(link:match("%d+"))
                    return { lines = { { leftText = "Nome" }, { leftText = classes[id] or "Fascia" } } }
                end,
            },
        },
        read = function(_, method, ...)
            if type(method) == "function" then
                return (method(...))
            end
        end,
        plain = function(_, value)
            return value
        end,
        serverTime = function()
            return 10
        end,
    }
    local original = addon.ProfileReader.professions
    addon.ProfileReader.professions = function() end
    local ok, _, context = pcall(Guide.readNow, {
        platform = fake,
        character = "A",
        roster = { members = { A = { classID = 11, level = 60 } } },
    })
    addon.ProfileReader.professions = original
    assert(ok)
    local use = {}
    for _, reward in ipairs(Guide.faction(2798).rewards) do
        use[reward.item] = Guide.usable(reward, context)
    end
    equal(use[272060], "yes")
    equal(use[272061], "no")
    equal(use[272103], "no")
    equal(use[272105], "yes")
    equal(use[272107], "no")
end)

local platform = { api = {} }
local function advice(level, fields)
    local input = { platform = platform, level = level, snapshot = {} }
    for key, value in pairs(fields or {}) do
        input[key] = value
    end
    return Advice.list(input, 4)
end

test("Home always has something to propose, at any level", function()
    for level = 1, 60 do
        local rows = advice(level, { reputations = plan(level) })
        assert(#rows > 0, level)
        for _, row in ipairs(rows) do
            assert(row.title ~= "" and row.page and row.section)
        end
    end
    -- The expedition finder is the last resort, not a guess made too early.
    equal(advice(1)[1].page, "activities")
    equal(#advice(1, { loading = true }), 0)
    equal(
        #advice(1, { hidden = { leveling = true, professions = true, gear = true, reputations = true } }),
        0
    )
end)

test("Home gives every subject one place before a second one, the chosen subject first", function()
    local snapshot = {
        hasProfessions = true,
        zones = {
            { name = "The Barrens", low = 10, high = 25, readyCount = 0, active = 2 },
            { name = "Silverpine Forest", low = 10, high = 20, readyCount = 0, available = 3 },
        },
    }
    local fields = { snapshot = snapshot, skills = {}, reputations = plan(12) }
    local rows = advice(12, fields)
    equal(#rows, 4)
    equal(rows[1].section, "leveling")
    equal(rows[2].section, "professions")
    equal(rows[2].title, L.homeProfessionFirst)
    equal(rows[3].section, "reputations")
    fields.focus = "reputations"
    rows = advice(12, fields)
    equal(rows[1].section, "reputations")
    equal(rows[1].target, plan(12)[1].faction.id)
    fields.focus, fields.hidden = nil, { leveling = true }
    for _, row in ipairs(advice(12, fields)) do
        assert(row.section ~= "leveling")
    end
    -- An unread profession list must not claim that a profession is missing.
    fields.skills, fields.hidden = nil, nil
    for _, row in ipairs(advice(12, fields)) do
        assert(row.section ~= "professions")
    end
end)

test("a corrupt Home layout falls back to everything shown in automatic order", function()
    local layout = { sections = "x", visibility = 3, hidden = false, focus = 12 }
    for _, id in ipairs(Settings.guild) do
        equal(Settings.shown(layout, id), true)
    end
    equal(Settings.lead(layout), nil)
    Settings.show(layout, "orders", false)
    equal(Settings.shown(layout, "orders"), false)
end)

test("a faction reading accepts only the requested, valid row", function()
    local row = {
        factionID = 529,
        name = "Argent Dawn",
        reaction = 5,
        currentReactionThreshold = 3000,
        nextReactionThreshold = 9000,
        currentStanding = 7400,
    }
    local fake = {
        api = {
            C_Reputation = {
                GetFactionDataByID = function()
                    return row
                end,
            },
        },
        read = function(_, fn, ...)
            return fn(...)
        end,
        plain = function(_, value)
            return value
        end,
    }
    equal(addon.ReputationReader.faction(fake, 529, 10).standing, 7400)
    equal(addon.ReputationReader.faction(fake, 576, 10), nil)
    row.reaction = 12
    equal(addon.ReputationReader.faction(fake, 529, 10), nil)
    fake.api = {}
    equal(addon.ReputationReader.faction(fake, 529, 10), nil)
end)
