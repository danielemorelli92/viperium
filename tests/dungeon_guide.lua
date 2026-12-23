return function(addon, test, equal)
    local Guide, Catalogue, L = addon.DungeonGuide, addon.DungeonCatalogue, addon.L
    local Data = addon.DungeonData

    -- Encounters no published Forever guide describes: the page says so.
    local unknown = {
        [4627] = true, -- Arugal's Voidwalker
        [10080] = true, -- Sandarr Dunereaver
        [10081] = true, -- Dustwraith
        [16059] = true, -- Theldren
        [9217] = true, -- Spirestone Lord Magus
        [16080] = true, -- Mor Grayhoof
        [10263] = true, -- Burning Felguard
        [9718] = true, -- Ghok Bashguud
        [16042] = true, -- Lord Valthalak
        [16097] = true, -- Isalien
        [14516] = true, -- Death Knight Darkreaver
        [16118] = true, -- Kormok
        [16101] = true, -- Jarien and Sothos
        [262716] = true, -- Kroog
        [261993] = true, -- King Op
    }

    test("Every instance has a guide and every encounter a strategy or a known gap", function()
        local gaps, expected = 0, 0
        for _ in pairs(unknown) do
            expected = expected + 1
        end
        for _, entry in ipairs(Catalogue.journal()) do
            local guide = assert(Guide.get(entry.key), entry.key)
            assert(#guide.route > 0, entry.key)
            for _, id in ipairs(Data.instances[entry.key].encounters) do
                local known = Guide.boss(entry.key, id) ~= nil
                assert(known ~= (unknown[id] == true), entry.key .. " " .. id)
                gaps = gaps + (known and 0 or 1)
            end
        end
        equal(gaps, expected)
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
