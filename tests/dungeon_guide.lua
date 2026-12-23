return function(addon, test, equal)
    local Guide, Catalogue, L = addon.DungeonGuide, addon.DungeonCatalogue, addon.L
    local Data = addon.DungeonData

    test("Every instance has a guide and every encounter a strategy", function()
        for _, entry in ipairs(Catalogue.journal()) do
            local guide = assert(Guide.get(entry.key), entry.key)
            assert(#guide.route > 0, entry.key)
            for _, id in ipairs(Data.instances[entry.key].encounters) do
                assert(Guide.boss(entry.key, id), entry.key .. " " .. id)
            end
        end
    end)

    test("Guides name only encounters, plans and actions that exist", function()
        local function check(card, where)
            assert(Guide.actions[card.action], where .. " action " .. tostring(card.action))
            assert(type(card.name) == "string" and card.name ~= "", where)
            assert(type(card.advice) == "string" and #card.advice > 0 and #card.advice <= 130, where)
            assert(card.spell == nil or addon.Profile.id(card.spell), where)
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
                assert(#boss.summary > 0 and #boss.summary <= 130, where)
                for _, ability in ipairs(boss.abilities) do
                    check(ability, where)
                end
            end
        end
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
        platform.api.C_Spell = nil
        name, icon = Guide.spell(platform, known)
        equal(name, "Frost Nova")
        equal(icon, nil)
    end)
end
