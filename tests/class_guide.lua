return function(addon, test, equal)
    local Guide, L = addon.ClassGuide, addon.L

    local function eachBuild(check)
        for _, classID in ipairs(Guide.classes()) do
            for _, build in ipairs(Guide.get(classID).builds) do
                check(classID, build, classID .. " " .. build.id)
            end
        end
    end

    -- The talents of a class by spell ID, with their tree.
    local function talents(classID)
        local list = {}
        for tree, rows in ipairs(addon.ClassTalents[classID]) do
            for _, row in ipairs(rows) do
                list[row[1]] = { tree = tree, row = row[3], maximum = row[5], needs = row[6] }
            end
        end
        return list
    end

    -- Whether the client would let these ranks be bought.
    local function legal(classID, ranks, where)
        local known, spent = talents(classID), {}
        for spell, rank in pairs(ranks) do
            local talent = assert(known[spell], where .. " unknown talent " .. spell)
            assert(rank <= talent.maximum, where .. " too many ranks " .. spell)
            local needed = talent.needs
            assert(not needed or ranks[needed] == known[needed].maximum, where .. " requirement of " .. spell)
            local tree = spent[talent.tree] or {}
            spent[talent.tree] = tree
            tree[talent.row] = (tree[talent.row] or 0) + rank
        end
        for _, tree in pairs(spent) do
            local above = 0
            for row = 1, 7 do
                assert(not tree[row] or above >= 5 * (row - 1), where .. " row " .. row)
                above = above + (tree[row] or 0)
            end
        end
    end

    local function count(ranks)
        local sum = 0
        for _, rank in pairs(ranks) do
            sum = sum + rank
        end
        return sum
    end

    test("The talents of every guide can be bought, at each level", function()
        eachBuild(function(classID, build, where)
            for _, layout in ipairs(build.layouts) do
                local name = where .. " " .. layout[1]
                equal(count(Guide.ranks(classID, layout, 60)), 51)
                for level = layout.order and 9 or 60, 60 do
                    local ranks = Guide.ranks(classID, layout, level)
                    legal(classID, ranks, name .. " at " .. level)
                    if layout.order then
                        equal(count(ranks), Guide.points(level))
                        local following = Guide.nextTalent(layout, level)
                        equal(following == nil, level == 60)
                        if following then
                            local after = Guide.ranks(classID, layout, level + 1)
                            equal(after[following], (ranks[following] or 0) + 1)
                        end
                    end
                end
            end
            for _, reason in ipairs(build.why) do
                local taken = false
                for _, layout in ipairs(build.layouts) do
                    taken = taken or Guide.ranks(classID, layout, 60)[reason[1]] ~= nil
                end
                assert(taken, where .. " explains a talent nobody takes " .. reason[1])
            end
        end)
    end)

    test("Only the guide of the player's own class is built", function()
        local before = _G.UnitClass
        _G.UnitClass = function()
            return "Mago", "MAGE", 8
        end
        local mage, rogue = Guide.wanted(8), Guide.wanted(4)
        _G.UnitClass = nil
        local unknown = Guide.wanted(4)
        _G.UnitClass = before
        assert(mage and not rogue and unknown)
    end)

    test("The comparison counts right, missing and other points", function()
        local right, missing, elsewhere = Guide.compare({ [1] = 5, [2] = 3 }, { [1] = 2, [2] = 4, [9] = 1 })
        equal(right, 5)
        equal(missing, 3)
        equal(elsewhere, 2)
    end)

    test("The statistics of a guide are the weights of Equipaggiamento", function()
        eachBuild(function(classID, build, where)
            if not build.model then
                -- Against players: an order by hand, each with its reason.
                assert(#build.stats >= 5, where)
                for _, row in ipairs(build.stats) do
                    assert(L.classGuideStatNames[row[1]] or L.upgradeStats[row[1]], where .. row[1])
                    assert(#row[2] > 0, where)
                end
                return
            end
            local rows, _, caps = Guide.stats(classID, build.model)
            local context =
                addon.Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. build.model)
            assert(#rows >= 3, where)
            equal(rows[1].share, 1)
            local shown = {}
            for index, row in ipairs(rows) do
                shown[row.stat] = true
                assert(L.classGuideStatNames[row.stat] or L.upgradeStats[row.stat], where .. row.stat)
                assert(index == 1 or row.share <= rows[index - 1].share, where)
                if not (context.percentWeights or {})[row.stat] then
                    equal(row.weight, context.weights[row.stat])
                end
            end
            for stat in pairs(build.statNotes) do
                assert(shown[stat] or stat == "weaponDps", where .. " note without a row: " .. stat)
            end
            assert(not caps.hit or caps.hit == addon.Upgrade.hitCaps[caps.kind], where)
        end)
    end)

    test("An animated rotation spends only what it has and keeps its own rules", function()
        local function check(rotation, where)
            local events, length = Guide.timeline(rotation)
            equal(#events, #rotation.steps)
            local last, ready = 0, {}
            for index, event in ipairs(events) do
                local spell = rotation.spells[event.key]
                assert(
                    index == 1 or event.lands > events[index - 1].lands,
                    where .. " lands with the one before " .. index
                )
                assert(event.at >= last and event.lands >= event.at and event.lands < length, where)
                assert(event.had >= (event.free and 0 or spell.cost or 0) - 0.001, where .. index)
                assert(event.at >= (ready[event.key] or 0), where .. " cooldown " .. event.key)
                -- Slice and Dice only has to stay up: few points are enough.
                local enough = event.key == "slice" and 2 or 4
                assert(not spell.finish or event.used >= enough, where .. " finisher " .. index)
                ready[event.key] = event.at + (spell.cooldown or 0)
                last = event.at
                -- What the page shows at that moment is the same state.
                local at, resource, points = Guide.moment(rotation, events, event.lands)
                equal(at, index)
                equal(points, event.state.points)
                assert(resource <= (rotation.maximum or 100) and resource >= -0.001, where)
            end
            for _, key in ipairs(rotation.track) do
                assert(rotation.spells[key].lasts, where .. " " .. key)
            end
            -- The fight has phases, from its first ability.
            local phases = Guide.phases(events)
            assert(#phases >= 3 and #phases <= 7, where .. " phases " .. #phases)
            equal(phases[1].first, 1)
            for _, phase in ipairs(phases) do
                assert(#phase.name <= 24, where .. phase.name)
            end
        end
        eachBuild(function(_, build, where)
            for _, row in ipairs(build.rotations) do
                assert(#row[1] <= 24)
                check(row[2], where .. " " .. row[1])
            end
        end)
        for _, id in ipairs({ "feralCat", "pvpCat" }) do
            for _, event in ipairs((Guide.timeline(Guide.build(11, id).rotations[1][2]))) do
                if event.key == "bite" then
                    assert(event.state.effects.rip.to - event.at >= 4, "Ferocious Bite only with Rip running")
                end
            end
        end
    end)

    test("A character opens the guide of its build and level", function()
        equal(Guide.own(11, "feralCat", 51).id, "druidLeveling")
        equal(Guide.own(11, "feralCat", 60).id, "feralCat")
        equal(Guide.own(11, "feralBear", 51).id, "feralBear")
        equal(Guide.own(11, "druidRestoration", 60).id, "druidRestoration")
        equal(Guide.own(11, nil, 60).id, Guide.get(11).builds[1].id)
        -- Survival from afar has no build of its own at 60: the melee one.
        equal(Guide.own(3, "hunterSurvival", 60).id, "hunterMelee")
        equal(Guide.own(3, "hunterSurvival", 45).below, 60)
        -- The builds against players are chosen, never proposed as one's own.
        eachBuild(function(_, build, where)
            assert((build.mode == "pve") == (build.model ~= nil), where)
            assert(build.mode == "pve" or build.suits, where)
        end)
    end)

    test("The texts of a guide are short and name spells and items that exist", function()
        local Diagram = addon.DungeonGuideDiagram
        local function text(value, where)
            assert(type(value) == "string" and #value > 0 and #value <= 180, where .. ": " .. tostring(value))
        end
        local platform = { api = {} }
        local ids = {}
        eachBuild(function(classID, build, where)
            assert(not ids[build.id], where)
            ids[build.id] = true
            assert((build.mode == "pve" or build.mode == "pvp") and #build.name <= 16, where)
            text(build.about, where)
            equal(#build.rules, 3)
            assert(build.spells or build.ladder, where)
            local function spell(id, advice)
                assert(Guide.spell(platform, id) ~= "", where .. " spell " .. tostring(id))
                text(advice, where)
            end
            local function flow(steps)
                assert(#steps >= 3 and #steps <= 5, where .. " flow")
                for _, step in ipairs(steps) do
                    assert(#step[2] <= 34, where .. ": " .. step[2])
                    if not step.item then
                        for _, id in ipairs(type(step[1]) == "table" and step[1] or { step[1] }) do
                            spell(id, step[2])
                        end
                    end
                end
            end
            spell(build.icon, build.name)
            flow(build.flow)
            for _, row in ipairs(build.rules) do
                spell(row[1], row[2])
                text(row[3], where)
            end
            for _, row in ipairs(build.mistakes) do
                spell(row[1], row[2])
                text(row[3], where)
            end
            local reached = 0
            for _, row in ipairs(build.ladder or {}) do
                assert(row[1] >= reached, where .. " ladder")
                reached = row[1]
                spell(row[2], "x")
            end
            for _, row in ipairs(build.spells or {}) do
                spell(row[1], row[3])
            end
            for _, list in ipairs({ build.priority, build.why }) do
                for _, row in ipairs(list) do
                    spell(row[1], row[2])
                end
            end
            for _, row in ipairs(build.rotations) do
                for _, used in pairs(row[2].spells) do
                    spell(used[1], "x")
                end
                for _, step in ipairs(row[2].steps) do
                    assert(step[2] and #step[2] <= 130, where .. " note")
                end
            end
            for _, row in ipairs(build.kit) do
                for _, id in pairs(type(row[1]) == "table" and row[1] or { row[1] }) do
                    assert(addon.Profile.id(id), where)
                end
                text(row[2], where)
            end
            for _, note in pairs(build.statNotes or {}) do
                text(note, where)
            end
            -- Every situation has a picture.
            for _, part in ipairs(build.play) do
                assert(part.draw and Guide.scenes[part.draw] or part.flow, where .. " " .. part[1])
                if part.flow then
                    flow(part.flow)
                end
                if part.draw then
                    for _, token in ipairs(Guide.scene(part, build).tokens) do
                        if token[1] == "spell" then
                            spell(token.spell, "x")
                            assert(#(token.text or "") <= 24, where .. " caption")
                        end
                    end
                end
                for _, line in ipairs(part) do
                    text(line, where)
                end
            end
            assert((build.versus ~= nil) == (build.mode == "pvp"), where)
            if build.versus then
                local met = {}
                for _, row in ipairs(build.versus) do
                    met[row[1]] = true
                    equal(#row, 2)
                    text(row[2], where)
                end
                for opponent in pairs(L.classGuideClassNames) do
                    assert(met[opponent], where .. " says nothing against " .. opponent)
                end
                equal(#build.versus, 9)
            end
            assert(L.classGuideClassNames[classID])
        end)
        for name, drawing in pairs(Guide.scenes) do
            for _, token in ipairs(drawing.tokens) do
                assert(
                    -- 0: the situation names the ability.
                    token[1] == "spell" and (token.spell == 0 or Guide.spell(platform, token.spell) ~= "")
                        or Diagram.known("token", token[1])
                        or Diagram.known("glyph", token[1]),
                    name .. " " .. token[1]
                )
                assert(token[2] > 0 and token[2] < 1 and token[3] > 0 and token[3] < 1, name)
            end
            for _, shape in ipairs(drawing.shapes) do
                assert(Diagram.known("shape", shape[1]) or Diagram.known("glyph", shape[1]), shape[1])
                assert(Diagram.known("tint", shape[6]), shape[6])
            end
        end
        -- Every class of the game has its guide.
        equal(#Guide.classes(), 9)
        for _, classID in ipairs(Guide.classes()) do
            assert(L.classGuideClassNames[classID] and #L.classGuideTrees[classID] == 3)
            assert(Guide.spell(platform, Guide.threats[classID][1]) ~= "" or Guide.threats[classID][2])
        end
    end)
end
