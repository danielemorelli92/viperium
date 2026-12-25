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

    test("The comparison counts right, missing and other points", function()
        local right, missing, elsewhere = Guide.compare({ [1] = 5, [2] = 3 }, { [1] = 2, [2] = 4, [9] = 1 })
        equal(right, 5)
        equal(missing, 3)
        equal(elsewhere, 2)
    end)

    test("The statistics of a guide are the weights of Equipaggiamento", function()
        eachBuild(function(classID, build, where)
            local rows, _, caps = Guide.stats(classID, build.id)
            local context =
                addon.Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. build.id)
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
        eachBuild(function(_, build, where)
            local rotation = build.rotation
            local events, length = Guide.timeline(rotation)
            equal(#events, #rotation.steps)
            local last, ready = 0, {}
            for index, event in ipairs(events) do
                local spell = rotation.spells[event.key]
                assert(event.at >= last and event.lands >= event.at and event.lands < length, where)
                assert(event.had >= (event.free and 0 or spell.cost or 0) - 0.001, where .. index)
                assert(event.at >= (ready[event.key] or 0), where .. " cooldown " .. event.key)
                assert(not spell.finish or event.used >= 4, where .. " finisher " .. index)
                ready[event.key] = event.at + (spell.cooldown or 0)
                last = event.at
                -- What the page shows at that moment is the same state.
                local at, resource = Guide.moment(rotation, events, event.lands)
                assert(at >= index, where)
                assert(resource <= (rotation.maximum or 100) and resource >= -0.001, where)
            end
            for _, key in ipairs(rotation.track) do
                assert(rotation.spells[key].lasts, where .. " " .. key)
            end
        end)
        local cat = Guide.build(11, "feralCat").rotation
        for _, event in ipairs((Guide.timeline(cat))) do
            if event.key == "bite" then
                assert(event.state.effects.rip.to - event.at >= 4, "Ferocious Bite only with Rip running")
            end
        end
    end)

    test("The texts of a guide are short and name spells and items that exist", function()
        local Diagram = addon.DungeonGuideDiagram
        local function text(value, where)
            assert(type(value) == "string" and #value > 0 and #value <= 180, where .. ": " .. tostring(value))
        end
        local platform = { api = {} }
        eachBuild(function(_, build, where)
            assert(L.upgradeManualModelNames[build.id], where)
            text(build.about, where)
            equal(#build.rules, 3)
            for _, list in ipairs({ build.rules, build.mistakes }) do
                for _, line in ipairs(list) do
                    text(line, where)
                end
            end
            local function spell(id, advice)
                assert(Guide.spell(platform, id) ~= "", where .. " spell " .. tostring(id))
                text(advice, where)
            end
            for _, row in ipairs(build.spells) do
                spell(row[1], row[3])
            end
            for _, row in ipairs(build.priority) do
                spell(row[1], row[2])
            end
            for _, row in ipairs(build.why) do
                spell(row[1], row[2])
            end
            for _, row in pairs(build.rotation.spells) do
                spell(row[1], "x")
            end
            for _, step in ipairs(build.rotation.steps) do
                assert(step[2] and #step[2] <= 130, where .. " note")
            end
            for _, row in ipairs(build.kit) do
                assert(addon.Profile.id(row[1]), where)
                text(row[2], where)
            end
            for _, note in pairs(build.statNotes) do
                text(note, where)
            end
            for _, part in ipairs(build.play) do
                for _, line in ipairs(part) do
                    text(line, where)
                end
                for _, token in ipairs(part.draw and part.draw.tokens or {}) do
                    assert(Diagram.known("token", token[1]) or Diagram.known("glyph", token[1]), token[1])
                end
                for _, shape in ipairs(part.draw and part.draw.shapes or {}) do
                    assert(Diagram.known("shape", shape[1]) or Diagram.known("glyph", shape[1]), shape[1])
                    assert(Diagram.known("tint", shape[6]), shape[6])
                end
            end
        end)
        for _, classID in ipairs(Guide.classes()) do
            assert(L.classGuideClassNames[classID] and #L.classGuideTrees[classID] == 3)
        end
    end)
end
