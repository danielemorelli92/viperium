local addon, _, equal, test = ...
local Guide, Catalogue, L = addon.DungeonGuide, addon.DungeonCatalogue, addon.L
local Data = addon.DungeonData

test("Every instance has a guide and every encounter a strategy", function()
    for _, entry in ipairs(Catalogue.journal()) do
        local guide = assert(Guide.get(entry.key), entry.key)
        assert(#(guide.parts or guide.route) > 0, entry.key)
        for _, id in ipairs(Data.instances[entry.key].encounters) do
            assert(Guide.boss(entry.key, id), entry.key .. " " .. id)
        end
    end
end)

test("A boss has the same number and the same neighbours in its guide and in its loot", function()
    for _, entry in ipairs(Catalogue.journal()) do
        local bosses, order = {}, Guide.get(entry.key).order or {}
        for _, group in ipairs(Catalogue.lootGroups(entry.key).groups) do
            if group.index then
                bosses[#bosses + 1] = group
                equal(group.index, #bosses, entry.key)
                equal(group.id, order[#bosses] or group.id, entry.key .. ": the order of the way")
            end
        end
        local stops, count = addon.DungeonRoute.stops(entry.key)
        equal(count, #bosses, entry.key)
        for _, stop in ipairs(stops) do
            if stop.kind == "boss" then
                equal(stop.group, bosses[stop.position], entry.key .. " " .. stop.name)
            end
        end
    end
end)

test("Guides name only encounters, plans and actions that exist", function()
    local function check(card, where)
        assert(Guide.actions[card.action], where .. " action " .. tostring(card.action))
        assert(type(card.name) == "string" and card.name ~= "", where)
        assert(type(card.advice) == "string" and #card.advice > 0 and #card.advice <= 170, where)
        assert(card.spell == nil or addon.Profile.id(card.spell), where)
        local icon = card.icon
        assert(card.spell or icon, where .. " has no icon: " .. card.name)
        assert(icon == nil or addon.Profile.id(icon) or tostring(icon):find("^%a+_[%w_]+$"), where)
    end
    for _, entry in ipairs(Catalogue.journal()) do
        local guide, encounters = Guide.get(entry.key), {}
        for _, id in ipairs(Data.instances[entry.key].encounters) do
            encounters[id] = true
        end
        for _, mob in ipairs(guide.mobs) do
            check(mob, entry.key .. " " .. tostring(mob.name))
        end
        for id, boss in pairs(guide.bosses) do
            local where = entry.key .. " " .. id
            assert(encounters[id], where)
            assert(L.dungeonGuidePlans[boss.plan], where)
            assert(#boss.summary > 0 and #boss.summary <= 170, where)
            for _, ability in ipairs(boss.abilities) do
                check(ability, where)
            end
        end
    end
end)

-- What the page of a boss can ask of a role against the line of its plan
-- (L.dungeonGuidePlans): with these words that role has a line of its own.
local against = {
    tank = {
        range = { "parete", "angolo", "muro", "fuori dalla" },
        spread = { "parete", "angolo", "muro" },
        move = { "Tienilo al centro" },
        kite = { "tank tiene", "tank li tiene", "tank lo gira" },
        adds = { "tank tiene", "tank porta", "tank lo porta" },
        swap = { "primo tank" },
    },
    damage = {
        control = { "colpitelo" },
        adds = { "colpitelo fino", "abbatte lei", "Uccidi prima lui", "Uccidi prima %s" },
    },
}

test("A role never reads the opposite of what the page of the boss says", function()
    for _, entry in ipairs(Catalogue.journal()) do
        for id, boss in pairs(Guide.get(entry.key).bosses) do
            local texts = { boss.summary, unpack(boss.steps or {}) }
            for _, ability in ipairs(boss.abilities) do
                texts[#texts + 1] = ability.advice
            end
            local page, name = table.concat(texts, "\n"), Data.bossNames[id]
            for role, plans in pairs(against) do
                for _, words in ipairs(not boss.roles[role] and plans[boss.plan] or {}) do
                    words = words:format(name)
                    assert(not page:find(words, 1, true), name .. ", " .. role .. ": " .. words)
                end
            end
        end
    end
end)

test("The drawings of a complete guide use known shapes, grounds and encounters", function()
    local Diagram, drawn = addon.DungeonGuideDiagram, 0
    local function check(drawing, encounters, where)
        drawn = drawn + 1
        assert(Diagram.known("ground", drawing.ground or "stone"), where)
        for _, row in ipairs(drawing.shapes) do
            assert(Diagram.known("shape", row[1]) or Diagram.known("glyph", row[1]), where)
            assert(type(row[6]) == "table" or Diagram.known("tint", row[6]), where)
        end
        for _, row in ipairs(drawing.tokens) do
            local kind = row[1]
            assert(encounters[kind] or Diagram.known("token", kind) or Diagram.known("glyph", kind), where)
            assert(row.color == nil or Diagram.known("tint", row.color), where)
            assert(row[4] == nil or Diagram.known("glyph", row[4]), where)
            assert(row[2] > 0 and row[2] < 1 and row[3] > 0 and row[3] < 1, where)
        end
    end
    for _, drawing in pairs(Diagram.scenes) do
        check(drawing, {}, "plan")
    end
    for _, entry in ipairs(Catalogue.journal()) do
        local guide, encounters = Guide.get(entry.key), {}
        for _, id in ipairs(Data.instances[entry.key].encounters) do
            encounters[id] = true
        end
        for _, id in ipairs(guide.order or {}) do
            assert(encounters[id] and Data.bossPortraits[id], entry.key)
        end
        equal(
            #(guide.order or guide.route),
            guide.order and #Data.instances[entry.key].encounters or #guide.route
        )
        for _, part in ipairs(guide.parts or {}) do
            assert(#part > 1, entry.key)
            check(part.draw, encounters, entry.key)
        end
        for id, boss in pairs(guide.bosses) do
            if boss.draw then
                check(boss.draw, encounters, entry.key .. id)
            end
            for _, phase in ipairs(boss.phases or {}) do
                check(phase.draw, encounters, entry.key .. id)
            end
        end
    end
    assert(drawn > 13 + 10)
end)

test("Plans and actions have their texts", function()
    for _, plan in ipairs(Guide.plans) do
        equal(#L.dungeonGuidePlans[plan], 4)
    end
    for action in pairs(Guide.actions) do
        assert(L.dungeonGuideActions[action], action)
    end
end)

test("A spell takes the client's name and icon, and keeps its own without them", function()
    local known = { name = "Frost Nova", spell = 15531 }
    local platform = {
        api = {
            C_Spell = {
                GetSpellName = function(id)
                    return "Spell " .. id
                end,
                GetSpellTexture = function()
                    return 135848
                end,
            },
        },
        read = function(_, call, ...)
            return call(...)
        end,
    }
    local name, icon = Guide.spell(platform, known)
    equal(name, "Spell 15531")
    equal(icon, 135848)
    equal(Guide.spell(platform, { name = "Cura" }), "Cura")
    -- What follows the name stays, a creature keeps its own name.
    equal(Guide.spell(platform, { name = "Hurricane · Sendariel", spell = 7 }), "Spell 7 · Sendariel")
    name, icon = Guide.spell(platform, { name = "Guardia", icon = 3391 })
    equal(name, "Guardia")
    equal(icon, 135848)
    name, icon = Guide.spell(platform, { name = "Murloc", icon = "INV_Shield_05" })
    equal(name, "Murloc")
    equal(icon, "Interface\\Icons\\INV_Shield_05")
    platform.api.C_Spell = nil
    name, icon = Guide.spell(platform, known)
    equal(name, "Frost Nova")
    equal(icon, nil)
end)
