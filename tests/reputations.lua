local addon, _, equal, test = ...
local L, Guide, Advice = addon.L, addon.ReputationGuide, addon.HomeAdvice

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
    equal(tailor.steps[3].count, 23)
    -- A quest already done is passed over.
    local done = Guide.status(faction, standing(4, 0), {
        level = 50,
        skills = {},
        completed = function(id)
            return id == 8460
        end,
    })
    equal(done.steps[1].state, "done")
    equal(done.step.index, 2)
    equal(Guide.status(faction, standing(8, 42000), { level = 60, skills = {} }).complete, true)
end)

test("a reputation is under way once it moved from the standing it starts from", function()
    local function earned(id, row)
        return Guide.earned(Guide.status(Guide.faction(id), row, { level = 60, skills = {} }))
    end
    -- Timbermaw Hold starts at Unfriendly: the points up to Neutral count.
    equal(earned(576, standing(3, -3000)), 0)
    equal(earned(576, standing(3, -1000)), 2000)
    -- Gelkis starts with 2,000 points: nothing was earned yet.
    equal(earned(92, standing(4, 2000)), 0)
    equal(earned(21, standing(4, 300)), 300)
    equal(earned(21, standing(3, -500)), -500)
    equal(earned(21, nil), 0)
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

test("reward prices belong to listed rewards and a merchant's own price replaces them", function()
    local Prices = addon.ReputationPrices
    local rewards = Prices.tracked()
    for item, copper in pairs(Prices.published) do
        assert(rewards[item], item)
        assert(addon.isInteger(copper, 1, 10000000), item)
    end
    local copper, seen = Prices.money(nil, 19325)
    equal(copper, 755555)
    equal(seen, false)
    local learned = {
        reward = function(_, item)
            return item == 19325 and 680000 or nil
        end,
    }
    copper, seen = Prices.money(learned, 19325)
    equal(copper, 680000)
    equal(seen, true)
    -- Every reward says what it takes, at every level, before anybody sees a merchant.
    for _, faction in ipairs(Guide.factions) do
        for _, reward in ipairs(faction.rewards) do
            for _, version in ipairs(reward.versions or { { 0, reward.item } }) do
                local item = version[2]
                assert(
                    Prices.money(nil, item) or Prices.token(faction, reward) or Prices.quest(item),
                    faction.name .. " " .. item
                )
            end
            -- A lower level never costs more than a higher one.
            local above
            for _, version in ipairs(reward.versions or {}) do
                local price = Prices.money(nil, version[2])
                assert(not (above and price) or price <= above, faction.name .. " " .. version[2])
                above = price
            end
        end
    end
    -- Vendors that take their own item instead of money.
    local barkskin = Guide.faction(2747)
    for _, reward in ipairs(barkskin.rewards) do
        local item, count = Prices.token(barkskin, reward)
        equal(item, 263439)
        assert(count > 0)
    end
    equal(select(2, Prices.token(Guide.faction(92), Guide.faction(92).rewards[1])), 15)
    equal(Prices.token(Guide.faction(529), Guide.faction(529).rewards[1]), nil)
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

-- A character of level 60 before a client that knows the kind of `items`
-- (slot, class, subclass) and the classes that their tooltips name.
local function wearer(classID, className, items, classes, upgrades)
    local client = {
        api = {
            ITEM_CLASSES_ALLOWED = "Classi: %s",
            UnitLevel = function()
                return 60
            end,
            UnitClass = function()
                return className, className:upper(), classID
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
    local ok, rows, context = pcall(Guide.readNow, {
        platform = client,
        character = "A",
        roster = { members = { A = { guid = "A", classID = classID, level = 60 } } },
        upgrades = upgrades,
    })
    addon.ProfileReader.professions = original
    assert(ok, rows)
    return context, rows
end

test("the class filter reads item types and the classes a trinket names", function()
    local context = wearer(11, "Druido", {
        [272060] = { "INVTYPE_TRINKET", 4, 0 },
        [272061] = { "INVTYPE_TRINKET", 4, 0 },
        [272103] = { "INVTYPE_SHOULDER", 4, 1 },
        [272105] = { "INVTYPE_SHOULDER", 4, 2 },
        [272107] = { "INVTYPE_SHOULDER", 4, 4 },
    }, { [272060] = "Classi: Mago, Druido", [272061] = "Classi: Mago, Prete" })
    -- What the client says of an item is kept for the session, and another suite
    -- may have asked a client of its own about these.
    local Catalogue, use = addon.DungeonCatalogue, {}
    local original = Catalogue.itemFacts
    Catalogue.itemFacts = function(platform, id)
        local item, _, _, slot, _, class, subclass = platform.api.C_Item.GetItemInfoInstant(id)
        return item and { invType = slot, class = class, subclass = subclass }
    end
    for _, reward in ipairs(Guide.faction(2798).rewards) do
        use[reward.item] = Guide.usable(reward, context)
    end
    Catalogue.itemFacts = original
    equal(use[272060], "yes")
    equal(use[272061], "no")
    equal(use[272103], "no")
    equal(use[272105], "yes")
    equal(use[272107], "no")
end)

test("a lighter reward counts when the suggestions of equipment may propose it", function()
    -- The four shoulders of one reputation: cloth, leather, mail and plate.
    local shoulders = {
        [272103] = { "INVTYPE_SHOULDER", 4, 1 },
        [272105] = { "INVTYPE_SHOULDER", 4, 2 },
        [272106] = { "INVTYPE_SHOULDER", 4, 3 },
        [272107] = { "INVTYPE_SHOULDER", 4, 4 },
    }
    local rewards = {}
    for _, reward in ipairs(Guide.faction(2798).rewards) do
        rewards[reward.item] = reward
    end
    -- What fits, from cloth to plate, for the builds of a character.
    local function fitting(classID, active, second)
        local service = { personalRevision = 1 }
        function service.loadoutBoth()
            service.asked = (service.asked or 0) + 1
            return { context = active, second = second and { loadout = { context = second } } }
        end
        local context, rows = wearer(classID, "Prova", shoulders, {}, service)
        local result = {}
        for index, item in ipairs({ 272103, 272105, 272106, 272107 }) do
            result[index] = Guide.usable(rewards[item], context) == "yes" and "x" or "-"
        end
        return table.concat(result), service, context, rows
    end
    local healer = { preferredArmor = 2, scale = "HEALER" }
    local cat = { preferredArmor = 2, scale = "feralCat" }
    equal(fitting(11, cat), "-x--")
    equal(fitting(11, healer), "xx--")
    -- One of two builds is enough.
    equal(fitting(11, cat, healer), "xx--")
    equal(fitting(3, { preferredArmor = 3, scale = "physical" }), "-xx-")
    equal(fitting(1, { preferredArmor = 4, scale = "TANK" }), "--xx")
    -- Before the equipment is read the class alone answers.
    equal(fitting(3), "--x-")
    -- Asked once for each reading, and again after a change of build.
    local text, service, context, rows = fitting(11, cat)
    equal(text, "-x--")
    equal(service.asked, 1)
    function service.loadoutBoth()
        return { context = healer }
    end
    equal(Guide.usable(rewards[272103], context), "no")
    service.personalRevision = 2
    equal(Guide.usable(rewards[272103], context), "yes")
    -- Home compares it and proposes it.
    local compared = {}
    for _, item in ipairs(Guide.candidates(rows, context)) do
        compared[item] = true
    end
    assert(compared[272103] and compared[272105] and not compared[272107])
end)

test("every picture of a profession, a competition or an event ships with the addon", function()
    local toc = assert(io.open("Viperium/Viperium.toc", "rb"))
    local listed = toc:read("*a")
    toc:close()
    local Art = addon.Art
    local names = { "GuildFire", "EventTrophy" }
    for _, set in ipairs({ Art.professionPictures, Art.competitionPictures }) do
        for _, name in pairs(set) do
            names[#names + 1] = name
        end
    end
    for _, name in ipairs(names) do
        assert(listed:find("\\" .. name .. ".blp", 1, true), name)
        assert(io.open("Viperium/" .. name .. ".blp", "rb"), name):close()
    end
    equal(#Art.competitionPictures, #L.competitionKinds)
    -- An unknown profession or competition still has a picture.
    equal(Art.professionPicture(1), Art.picture("GuildFire"))
    equal(Art.competitionPicture(99), Art.picture("EventTrophy"))
end)

local Journey = addon.ReputationJourney

test("every reputation has a complete guide whose data and Italian texts match", function()
    local toc = assert(io.open("Viperium/Viperium.toc", "rb"))
    local listed = toc:read("*a")
    toc:close()
    for _, faction in ipairs(Guide.factions) do
        local data = assert(Journey.get(faction.id), faction.name)
        local text = assert(L.reputationJourney[faction.id], faction.name)
        assert(listed:find(data.cover .. ".blp", 1, true), data.cover)
        local file = assert(io.open("Viperium/" .. data.cover .. ".blp", "rb"), data.cover)
        file:close()
        equal(#text.people, #data.people)
        equal(#text.phases, #data.phases)
        equal(#text.sources, #data.sources)
        assert(#text.tips >= 3, faction.name)
        local ends
        local used = {}
        for _, phase in ipairs(data.phases) do
            assert(phase.from < phase.to and phase.to <= 8, faction.name)
            -- The way up has no holes.
            assert(ends == nil or phase.from == ends, faction.name)
            ends = phase.to
            for _, use in ipairs(phase.use) do
                used[use] = true
                local source = assert(data.sources[use], faction.name)
                assert(not source.upTo or source.upTo > phase.from, faction.name)
            end
        end
        -- The page shows a source only in its stages.
        for index in ipairs(data.sources) do
            assert(used[index], faction.name .. ": " .. text.sources[index][1])
        end
        local seen = {}
        for _, quest in ipairs(data.quests) do
            assert(quest.name ~= "" and not seen[quest.id or quest.name], quest.name)
            seen[quest.id or quest.name] = true
            assert(not quest.group or L.reputationQuestGroups[quest.group], quest.name)
        end
        for _, row in ipairs({ data.people, data.sources, data.quests }) do
            for _, place in ipairs(row) do
                assert(not place.x or place.map and place.x <= 100 and place.y <= 100, faction.name)
            end
        end
    end
    for id in pairs(L.reputationJourney) do
        assert(Guide.faction(id), id)
    end
end)

test("the guide sorts quests by what can be done now and counts what is left", function()
    local done = { [8460] = true }
    local context = {
        level = 50,
        skills = {},
        completed = function(id)
            return done[id] == true
        end,
    }
    local rows, totals = Journey.quests(576, 4, context)
    equal(totals.done, 1)
    equal(rows[#rows].quest.id, 8460)
    equal(rows[1].state, "open")
    assert(totals.solo > 0 and totals.points >= totals.soloPoints)
    -- Too low a level for any of them.
    context.level = 1
    totals = select(2, Journey.quests(576, 4, context))
    equal(totals.solo, 0)
    -- A quest that excludes one already done is over too.
    equal(Journey.questState({ id = 1, other = 8460 }, 4, context), "done")
    -- Without an ID the client cannot answer.
    context.level = 60
    equal(Journey.questState({ name = "X", level = 10 }, 4, context), "unknown")
    -- A quest with a copy for each range of levels: one of them is enough.
    local copies = { id = 1, versions = { [10] = 1, [40] = 8460, [60] = 3 }, level = 10 }
    equal(Journey.questState(copies, 4, context), "done")
    equal(Journey.questId(copies, 50), 8460)
    equal(Journey.questId(copies, 12), 1)
    equal(Journey.questId({ id = 7 }, 50), 7)
end)

test("the three quests of Dokimi follow the quest log", function()
    local done = { [98248] = true }
    local status = Guide.status(Guide.faction(2587), standing(4, 2000), {
        level = 20,
        skills = {},
        completed = function(id)
            return done[id] == true
        end,
    })
    equal(status.steps[1].state, "done")
    equal(status.step.index, 2)
end)

test("the step of the one-time quests follows the quest log", function()
    local faction, all = Guide.faction(59), false
    local context = {
        level = 60,
        skills = {},
        completed = function()
            return all
        end,
    }
    local status = Guide.status(faction, standing(4, 0), context)
    equal(status.steps[1].state, "open")
    assert(status.steps[1].gain > 0)
    equal(status.steps[1].count, nil)
    all = true
    status = Guide.status(faction, standing(4, 0), context)
    equal(status.steps[1].state, "done")
    equal(status.step.index, 2)
end)

test("Powderfuse goes on with the quests of the other goblin towns", function()
    local done, faction = {}, Guide.faction(2827)
    local context = {
        level = 60,
        skills = {},
        completed = function(id)
            return done[id] == true
        end,
    }
    local function finish(id)
        for _, quest in ipairs(Journey.get(id).quests) do
            done[quest.id] = true
        end
    end
    finish(2827)
    local status = Guide.status(faction, standing(4, 2360), context)
    equal(status.step.index, 3)
    local points = 0
    for _, id in ipairs({ 21, 369, 577, 470 }) do
        points = points + select(2, Journey.quests(id, 4, context)).soloPoints
    end
    equal(status.steps[3].gain, math.floor(points / 2))
    for _, id in ipairs({ 21, 369, 577, 470 }) do
        finish(id)
    end
    status = Guide.status(faction, standing(5, 6000), context)
    equal(status.steps[3].state, "done")
    equal(status.step.index, 4)
    -- State Secrets handed in at Orgrimmar closes the goblin version.
    done = { [96376] = true }
    for _, row in ipairs((Journey.quests(2827, 4, context))) do
        assert(row.quest.id ~= 96379 or row.state == "done")
    end
end)

test("the centaur clans start above Neutral and exclude each other", function()
    local context = { level = 40, skills = { [333] = 150 } }
    context.completed = function(id)
        return id == 94872
    end
    local status = Guide.status(Guide.faction(92), nil, context)
    equal(status.standing, 2000)
    equal(status.target, 6)
    -- An enchanter gets the recipes sooner with the Gelkis.
    equal(Guide.status(Guide.faction(93), nil, context).target, 8)
    for _, row in ipairs((Journey.quests(92, 4, context))) do
        if row.quest.id == 94873 then
            equal(row.state, "done")
        end
    end
end)

test("phases follow the standing and count the completions left in each", function()
    local context = { level = 60, skills = {} }
    local status = Guide.status(Guide.faction(576), standing(4, 1850), context)
    local states = {}
    for index, row in ipairs(Journey.phases(status)) do
        states[index] = row.state
    end
    equal(table.concat(states, " "), "done done now ahead ahead")
    local source = { gain = 100, need = 5 }
    local count, items = Journey.completions(source, status, { from = 4, to = 5 })
    equal(count, 12)
    equal(items, 60)
    -- A later phase counts from its own start.
    equal(Journey.completions(source, status, { from = 5, to = 6 }), 60)
    equal(Journey.completions({ gain = 5, upTo = 4 }, status, { from = 4, to = 5 }), nil)
    -- Cloth is accepted only below Neutral.
    equal(Guide.status(Guide.faction(21), standing(4, 0), context).steps[1].state, "done")
    equal(Guide.status(Guide.faction(21), standing(3, -500), context).step.index, 1)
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
    equal(#advice(1, {
        hidden = {
            leveling = true,
            professions = true,
            gear = true,
            extras = true,
            reputations = true,
        },
    }), 0)
end)

-- Every wearable reward of a level as an improvement of `delta` points.
local function gainsFor(level, delta)
    local context = { level = level, skills = {} }
    local rows, gains = plan(level), {}
    for _, item in ipairs(Guide.candidates(rows, context)) do
        gains[item] = { name = "Oggetto " .. item, delta = delta or 5 }
    end
    return gains, context, rows
end

test("the advice gives every subject one place and keeps each subject together", function()
    local gains, context, rows = gainsFor(50)
    local snapshot = {
        hasProfessions = true,
        reputationGains = gains,
        zones = {
            { name = "Feralas", low = 40, high = 50, readyCount = 0, active = 2 },
            { name = "The Hinterlands", low = 42, high = 52, readyCount = 0, available = 3 },
        },
    }
    local fields = { snapshot = snapshot, skills = {}, reputations = rows, context = context, gains = gains }
    local list = advice(50, fields)
    equal(#list, 4)
    equal(list[1].section, "leveling")
    equal(list[2].section, "leveling")
    equal(list[3].section, "professions")
    equal(list[3].title, L.homeProfessionFirst)
    equal(list[4].section, "reputations")
    fields.hidden = { leveling = true }
    for _, row in ipairs(advice(50, fields)) do
        assert(row.section ~= "leveling")
    end
    -- An unread profession list must not claim that a profession is missing.
    fields.skills, fields.hidden = nil, nil
    for _, row in ipairs(advice(50, fields)) do
        assert(row.section ~= "professions")
    end
    -- Without an item that improves the character, no reputation at all.
    fields.gains = {}
    for _, row in ipairs(advice(50, fields)) do
        assert(row.section ~= "reputations")
    end
end)

test("a reputation suggestion is an item: what can be taken now first, then the closest", function()
    local context = { level = 60, skills = {} }
    local friendly, honored
    local faction = Guide.faction(2798)
    for _, reward in ipairs(faction.rewards) do
        if not reward.skill and not reward.minor then
            if reward.rank == 5 then
                friendly = friendly or reward
            elseif reward.rank > 5 then
                honored = honored or reward
            end
        end
    end
    local target = honored or friendly
    local item = Guide.version(target, 60)
    local gains = { [item] = { name = "Oggetto", delta = 3 } }
    local far = { Guide.status(faction, standing(4, 100), context) }
    local row = Guide.upgrades(far, context, gains)[1]
    equal(row.item, item)
    equal(row.unlocked, false)
    equal(row.missing, Guide.floors[target.rank] - 100)
    local close = { Guide.status(faction, standing(target.rank, Guide.floors[target.rank]), context) }
    equal(Guide.upgrades(close, context, gains)[1].unlocked, true)
    equal(#Guide.upgrades(far, context, {}), 0)
    local both = { far[1], close[1] }
    equal(Guide.upgrades(both, context, gains)[1].unlocked, true)
    -- Recipes and consumables are not equipment to compare.
    for _, id in ipairs(Guide.candidates(far, context)) do
        for _, reward in ipairs(faction.rewards) do
            assert(Guide.version(reward, 60) ~= id or not reward.skill and not reward.minor)
        end
    end
    local shown = Advice.list({
        platform = platform,
        level = 60,
        snapshot = {},
        gains = gains,
        reputations = far,
        context = context,
        hidden = { leveling = true, professions = true, gear = true },
    }, 4)
    equal(#shown, 1)
    equal(shown[1].title, "Oggetto")
    equal(shown[1].target.reward, target)
    assert(shown[1].meta:find(faction.name, 1, true))
end)

test("reputation rewards are compared in steps and the last complete result stays in use", function()
    local context = { level = 50, skills = {} }
    local rows, measured, best = plan(50), 0, nil
    local service = { personalRevision = 1 }
    function service.loadoutOwned()
        return {}
    end
    local clock = 0
    local first = Guide.candidates(rows, context)[1]
    function service.measure(_, item)
        measured = measured + 1
        if item == first and measured == 1 then
            return nil, "upgradeLoading"
        end
        return { slot = "HeadSlot", delta = item == best and 4 or -1 }, nil, { name = "Oggetto" }
    end
    best = first
    local core = {
        character = "A",
        upgrades = service,
        roster = { members = { A = {} } },
        platform = {
            api = {},
            read = function() end,
            time = function()
                clock = clock + 0.5
                return clock
            end,
        },
    }
    local gains = addon.ReputationGains.new(core)
    local function finish()
        for _ = 1, 100 do
            local result, new = gains:step(rows, context)
            if new then
                return result
            end
        end
    end
    -- No result before the first pass is over.
    equal(gains:current(), nil)
    equal(gains:pending(context), true)
    local result = finish()
    equal(gains:pending(context), false)
    equal(gains:current(), result)
    equal(result[first].delta, 4)
    equal(measured, #Guide.candidates(rows, context) + 1)
    gains:step(rows, context)
    equal(measured, #Guide.candidates(rows, context) + 1)
    -- New equipment: another pass, the old rows stay until it ends.
    service.personalRevision, best = 2, nil
    equal(gains:step(rows, context), result)
    equal(next(finish()), nil)
    -- A level-up compares again, the old rows stay until the pass ends.
    local revision = gains.revision
    local higher = { level = 51, skills = {} }
    equal(gains:pending(higher), true)
    equal(gains:step(rows, higher), gains:current())
    assert(gains:current() ~= nil)
    equal(gains.revision, revision)
    -- Another character never sees these rows.
    core.character, core.roster.members.B, best = "B", {}, first
    equal(gains:current(), nil)
    equal(gains:step(rows, context), nil)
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
