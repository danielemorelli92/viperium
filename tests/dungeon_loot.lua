-- Order of the loot journal, class filter, slot index and starting dungeon.
local addon, _, equal, test = ...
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

test("a raid boss without a published level shows ?? and a dungeon boss a number", function()
    for _, group in ipairs(Catalogue.lootGroups("barrowDeeps").groups) do
        if group.kind == "boss" and group.index then
            equal(group.level, "??")
        end
    end
    for _, group in ipairs(Catalogue.lootGroups("wailingCaverns").groups) do
        assert(group.level == nil or type(group.level) == "number")
    end
end)

test("the class filter follows armor, relic and weapon proficiencies", function()
    local function item(class, subclass, slot)
        return { class = class, subclass = subclass, invType = slot or "INVTYPE_CHEST" }
    end
    assert(Model.forClass(item(4, 1), 8, 60) and not Model.forClass(item(4, 2), 8, 60))
    assert(Model.forClass(item(4, 3), 1, 39) and Model.forClass(item(4, 4), 1, 39))
    assert(Model.forClass(item(4, 3), 1, 46) and not Model.forClass(item(4, 3), 1, 47))
    assert(Model.forClass(item(4, 2), 3, 39) and not Model.forClass(item(4, 2), 3, 40))
    assert(Model.forClass(item(4, 1, "INVTYPE_CLOAK"), 1, 60))
    assert(Model.forClass(item(4, 0, "INVTYPE_FINGER"), 9, 60))
    assert(Model.forClass(item(4, 6, "INVTYPE_SHIELD"), 7, 60))
    assert(not Model.forClass(item(4, 6, "INVTYPE_SHIELD"), 4, 60))
    assert(Model.forClass(item(2, 19), 5, 60) and not Model.forClass(item(2, 8), 5, 60))
    assert(Model.forClass(item(9, 2), 5, 60) and Model.forClass(nil, 5, 60))
end)

test("a source lists own gear, quest items, other classes and recipes apart", function()
    local group = { items = { 1, 2, 3, 4, 5 } }
    local facts = {
        { class = 9, subclass = 1 },
        { class = 4, subclass = 4, invType = "INVTYPE_HEAD" },
        { class = 4, subclass = 1, invType = "INVTYPE_ROBE" },
        { class = 12, subclass = 0 },
        { class = 4, subclass = 1, invType = "INVTYPE_HEAD" },
    }
    local options = {
        classID = 8,
        level = 50,
        facts = function(id)
            return facts[id]
        end,
        contexts = function()
            return {}
        end,
    }
    local function shape()
        local kinds = {}
        for _, section in ipairs(Model.sections(group, options)) do
            kinds[#kinds + 1] = section.kind .. #section.rows
        end
        return table.concat(kinds, " ")
    end
    equal(shape(), "mine2 other1 recipes1")
    equal(Model.sections(group, options)[1].rows[1].id, 5)
    options.everyone = true
    equal(shape(), "mine2 other1 classes1 recipes1")
    options.classID = nil
    equal(shape(), "mine3 other1 recipes1")
end)

test("lighter armor that may improve a build is listed with the own gear", function()
    -- Battleborn Armbraces, mail of Upper Blackrock Spire: among the best pieces
    -- before the raids for a Fury Warrior.
    local bracers, source = 12936, nil
    for _, group in ipairs(Catalogue.lootGroups("upperBlackrockSpire").groups) do
        for _, id in ipairs(group.items) do
            source = id == bracers and group or source
        end
    end
    local contexts = {}
    local subclass = 3
    local function kind(classID)
        local options = {
            classID = classID,
            level = 60,
            everyone = true,
            facts = function(id)
                return id == bracers and { class = 4, subclass = subclass, invType = "INVTYPE_WRIST" } or nil
            end,
            contexts = function()
                return contexts
            end,
        }
        for _, section in ipairs(Model.sections(source, options)) do
            for _, row in ipairs(section.rows) do
                if row.id == bracers then
                    return section.kind
                end
            end
        end
    end
    equal(kind(1), "classes", "the builds are not read yet")
    contexts = { { preferredArmor = 4, scale = "physical" } }
    equal(kind(1), "mine")
    subclass = 2
    equal(kind(1), "classes", "two kinds lighter")
    subclass, contexts = 3, { { preferredArmor = 2, scale = "physical" } }
    equal(kind(4), "classes", "heavier than the class wears")
    -- The builds are those the gains are made for.
    local one, two, three = {}, {}, {}
    local upgrades = setmetatable({}, addon.DungeonUpgrades)
    equal(#upgrades:contexts(), 0)
    upgrades.builds = { active = { context = one }, other = { loadout = { context = two } } }
    equal(#upgrades:contexts(), 2)
    upgrades.builds.second = { loadout = { context = three } }
    equal(#upgrades:contexts(), 3)
    upgrades.builds = { selection = {}, loadout = { context = three } }
    equal(upgrades:contexts()[1], three)
end)

test("the search finds bosses and items in every dungeon, the open one first", function()
    local options = {
        facts = function() end,
        nameKey = function(id)
            return id % 2 == 0 and "oggetto " .. id or nil
        end,
    }
    local sections, count = Model.search("theradras", "wailingCaverns", options, 50)
    equal(count, 1)
    equal(sections[1].dungeon.key, "maraudon")
    equal(sections[1].groups[1].name, "Princess Theradras")
    sections, count = Model.search("OGGETTO", "maraudon", options, 50)
    equal(sections[1].dungeon.key, "maraudon")
    local listed = 0
    for _, section in ipairs(sections) do
        listed = listed + #section.rows
        for _, row in ipairs(section.rows) do
            assert(row.id % 2 == 0 and row.group)
        end
    end
    equal(listed, 50)
    assert(count > 50)
    equal(#Model.search("", "maraudon", options, 50), 0)
end)

test("every encounter has a portrait and the shelves hold every dungeon", function()
    for key, entry in pairs(Data.instances) do
        for _, id in ipairs(entry.encounters or {}) do
            assert(Data.bossPortraits[id], key .. " " .. id)
        end
    end
    local shelves = Model.shelves(50)
    equal(#shelves[1] + #shelves[2] + #shelves[3], #Catalogue.journal())
    for _, entry in ipairs(shelves[1]) do
        assert(not entry.raid and entry.low <= 52 and entry.high >= 48)
    end
    for _, entry in ipairs(shelves[3]) do
        assert(entry.raid)
    end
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

test("Each wing of Dire Maul is known by its portal, a room, a boss or the player", function()
    local map, x, y, room = nil, nil, nil, ""
    local platform = addon.Platform.new({
        GetInstanceInfo = function()
            return "Dire Maul", "party", 1, "", 5, 0, false, map
        end,
        GetSubZoneText = function()
            return room
        end,
        C_Map = {
            GetPlayerMapPosition = function(zone)
                return zone == 1444
                        and x
                        and {
                            GetXY = function()
                                return x, y
                            end,
                        }
                    or nil
            end,
        },
    })
    local function enter(east, south)
        map, x, y = nil, east, south
        Model.approach(platform)
        equal(Model.current(platform), nil)
        map, x, y = 429, nil, nil
        return Model.current(platform)
    end
    equal(enter(0.6032, 0.297), "direMaulWest")
    equal(Model.current(platform), "direMaulWest", "in every room without a name")
    equal(enter(0.6291, 0.2492), "direMaulNorth")
    equal(enter(0.7651, 0.3587), "direMaulEast", "the back door")
    Model.recall(platform, "direMaulWest")
    equal(Model.current(platform), "direMaulEast", "the portal wins over an old run")
    equal(enter(0.5, 0.5), "direMaulEast", "nothing tells: the first one")
    Model.recall(platform, "sunkenTemple")
    equal(Model.current(platform), "direMaulEast")
    Model.recall(platform, "direMaulNorth")
    equal(Model.current(platform), "direMaulNorth", "after a reload")
    room = "Capital Gardens"
    equal(Model.current(platform), "direMaulWest")
    room = "The Athenaeum"
    equal(Model.current(platform), "direMaulWest", "a room of two wings")
    Model.settle("direMaulNorth")
    equal(Model.current(platform), "direMaulNorth")
    assert(Model.together("direMaulWest", "direMaulNorth"))
    assert(not Model.together("direMaulWest", "upperBlackrockSpire"))
    map = nil
    equal(Model.current(platform), nil)
end)

test("Blackrock Spire is the lower part until a room of the upper one", function()
    local map, room = 229, ""
    local platform = addon.Platform.new({
        GetInstanceInfo = function()
            return "Blackrock Spire", "party", 1, "", 5, 0, false, map
        end,
        GetSubZoneText = function()
            return room
        end,
    })
    for _, seen in ipairs({
        { "", "lowerBlackrockSpire" },
        { "Hordemar City", "lowerBlackrockSpire" },
        { "The Rookery", "upperBlackrockSpire" },
        { "Hordemar City", "upperBlackrockSpire" },
        { "Blackrock Spire", "lowerBlackrockSpire" },
        { "Spire Throne", "upperBlackrockSpire" },
    }) do
        room = seen[1]
        equal(Model.current(platform), seen[2], room)
    end
    map, room = 0, "Hordemar City"
    equal(Model.current(platform), nil)
    map = 229
    equal(Model.current(platform), "lowerBlackrockSpire", "a new way in")
    Model.recall(platform, "upperBlackrockSpire")
    equal(Model.current(platform), "upperBlackrockSpire", "back in after a wipe")
    room = "Mok'Doom"
    equal(Model.current(platform), "lowerBlackrockSpire", "a room is the surer sign")
    assert(Model.joined("lowerBlackrockSpire", "upperBlackrockSpire"))
    assert(not Model.joined("direMaulWest", "direMaulNorth"), "each with doors of its own")
    map = 0
    equal(Model.current(platform), nil)
end)

test("The Scarlet Monastery is the wing of the room, of the map or of the portal", function()
    local map, room, zone, at = 189, "", nil, nil
    local platform = addon.Platform.new({
        GetInstanceInfo = function()
            return "Scarlet Monastery", "party", 1, "", 5, 0, false, map
        end,
        GetSubZoneText = function()
            return room
        end,
        C_Map = {
            GetBestMapForUnit = function()
                return zone
            end,
            GetPlayerMapPosition = function(id)
                equal(id, 1420)
                return at
                    and {
                        GetXY = function()
                            return at[1], at[2]
                        end,
                    }
            end,
        },
    })
    local function enter(x, y)
        map, room, zone, at = 0, "", nil, x and { x, y }
        equal(Model.current(platform), nil)
        Model.approach(platform)
        map = 189
        return Model.current(platform)
    end
    equal(enter(), nil, "no sign yet")
    room = "Huntsman's Cloister"
    equal(Model.current(platform), "scarletLibrary")
    room = ""
    equal(Model.current(platform), "scarletLibrary")
    equal(enter(0.848, 0.303), "scarletGraveyard")
    equal(enter(0.8529, 0.303), "scarletCathedral")
    equal(enter(0.857, 0.3186), "scarletArmory")
    room = "Athenaeum"
    equal(Model.current(platform), "scarletLibrary", "a room is the surer sign")
    equal(enter(0.6, 0.5), nil, "far from every portal")
    zone = 305
    equal(Model.current(platform), "scarletCathedral")
    enter()
end)

test("The raids are known by number, by floor on the map or by name", function()
    local floor, name, kind, number = 248, "Tiefen", "raid", 3052
    local platform = addon.Platform.new({
        GetInstanceInfo = function()
            return name, kind, 1, "", 40, 0, false, number
        end,
        C_Map = {
            GetBestMapForUnit = function()
                return floor
            end,
        },
    })
    equal(Model.current(platform), "barrowDeeps")
    number = 987654
    equal(Model.current(platform), "onyxiasLair")
    floor, name = nil, "Hyjal Summit"
    equal(Model.current(platform), "hyjalSummit")
    name = "The Hyjal Summit"
    equal(Model.current(platform), "hyjalSummit")
    kind = "party"
    equal(Model.current(platform), nil)
end)
