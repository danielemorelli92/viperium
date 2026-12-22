-- Order of the loot journal, class filter, slot index and starting dungeon.
return function(addon, test, equal)
    local Catalogue, Model, Data = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonData

    test("dungeon loot follows the encounters and keeps every catalogued pair", function()
        for key, entry in pairs(Data.instances) do
            local journal, pairsSeen, last, others = Catalogue.lootGroups(key), 0, 0, false
            for _, group in ipairs(journal.groups) do
                pairsSeen = pairsSeen + #group.items
                if group.index then
                    assert(not others and group.index > last, key)
                    last = group.index
                else
                    others = true
                end
            end
            local expected = #(entry.zoneDrops or {})
            for _, list in ipairs({ entry.bosses or {}, entry.containers or {} }) do
                for _, items in pairs(list) do
                    expected = expected + #items
                end
            end
            equal(pairsSeen, expected)
        end
        local list, raids = Catalogue.journal(), false
        for index, entry in ipairs(list) do
            assert(entry.raid or not raids, entry.key)
            raids = raids or entry.raid
            assert(index == 1 or entry.raid ~= list[index - 1].raid or entry.low >= list[index - 1].low)
        end
        assert(raids)
    end)

    test("the class filter follows armor, relic and weapon proficiencies", function()
        local function item(class, subclass, slot)
            return { class = class, subclass = subclass, invType = slot or "INVTYPE_CHEST" }
        end
        assert(Model.forClass(item(4, 1), 8, 60) and not Model.forClass(item(4, 2), 8, 60))
        assert(Model.forClass(item(4, 3), 1, 39) and Model.forClass(item(4, 4), 1, 39))
        assert(not Model.forClass(item(4, 3), 1, 40))
        assert(Model.forClass(item(4, 1, "INVTYPE_CLOAK"), 1, 60))
        assert(Model.forClass(item(4, 0, "INVTYPE_FINGER"), 9, 60))
        assert(Model.forClass(item(4, 6, "INVTYPE_SHIELD"), 7, 60))
        assert(not Model.forClass(item(4, 6, "INVTYPE_SHIELD"), 4, 60))
        assert(Model.forClass(item(2, 19), 5, 60) and not Model.forClass(item(2, 8), 5, 60))
        assert(Model.forClass(item(9, 2), 5, 60) and Model.forClass(nil, 5, 60))
    end)

    test("sections filter by slot and name and gather the recipes once", function()
        local key = "maraudon"
        local journal = Catalogue.lootGroups(key)
        local recipe, chest = {}, nil
        for index, id in ipairs(journal.items) do
            if index % 4 == 0 then
                recipe[id] = true
            elseif not chest then
                chest = id
            end
        end
        local options = {
            facts = function(id)
                return recipe[id] and { class = 9, subclass = 1 }
                    or { class = 4, subclass = 1, invType = id == chest and "INVTYPE_ROBE" or "INVTYPE_HEAD" }
            end,
            nameKey = function(id)
                return id ~= journal.items[2] and "oggetto " .. id or nil
            end,
        }
        local sections = Model.sections(key, options)
        local last = sections[#sections]
        assert(last.recipes)
        local seen = {}
        for _, row in ipairs(last.rows) do
            assert(recipe[row.id] and not seen[row.id])
            seen[row.id] = true
        end
        for id in pairs(recipe) do
            assert(seen[id])
        end
        for index = 1, #sections - 1 do
            assert(sections[index].group)
        end
        options.slot = "chest"
        sections = Model.sections(key, options)
        equal(sections[1].rows[1].id, chest)
        equal(#sections, #journal.sources[chest])
        options.slot, options.query = nil, "OGGETTO " .. chest
        local loading
        sections, loading = Model.sections(key, options)
        equal(sections[1].rows[1].id, chest)
        equal(loading, true)
        equal(#Model.sections("unknown", options), 0)
        -- The same search in the other dungeons, bounded and without this one.
        options.query = "oggetto"
        local found = 0
        for _, section in ipairs(Model.elsewhere(key, options, 50)) do
            assert(section.dungeon.key ~= key)
            found = found + #section.rows
        end
        equal(found, 50)
        options.query = ""
        equal(#Model.elsewhere(key, options, 50), 0)
    end)

    test("slot items list every catalogued dungeon and the start fits the character", function()
        local map
        local platform = addon.Platform.new({
            C_Item = {
                GetItemInfoInstant = function(id)
                    if id % 5 == 0 then
                        error("unknown item")
                    end
                    return id, nil, "Stoffa", id % 2 == 0 and "INVTYPE_FINGER" or "INVTYPE_HEAD", 1, 4, 1
                end,
            },
            GetInstanceInfo = function()
                return "x", "party", 1, "", 5, 0, false, map
            end,
        })
        local heads, count = Catalogue.slotItems(platform, "HeadSlot"), 0
        local first = Catalogue.slotItems(platform, "Finger0Slot")
        equal(#first, #Catalogue.slotItems(platform, "Finger1Slot"))
        for _, rows in ipairs({ heads, first }) do
            for _, row in ipairs(rows) do
                count = count + 1
                assert(row.id % 5 ~= 0 and #row.dungeons > 0)
            end
        end
        assert(count > 1000, count)
        equal(#Catalogue.slotItems(platform, "TabardSlot"), 0)
        map = Data.instances.maraudon.map
        equal(Model.initial(platform, 10, "scholomance"), "maraudon")
        map = nil
        equal(Model.initial(platform, 10, "scholomance"), "scholomance")
        local low = Data.instances[Model.initial(platform, 12)]
        assert(not low.raid and low.level[1] <= 14)
    end)
end
