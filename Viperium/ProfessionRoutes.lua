local _, addon = ...
local Routes = {}
addon.ProfessionRoutes = Routes

-- Leveling routes 1-300 of the crafting professions without their own guided
-- path. The steps and the average number of crafts come from the community
-- guides of Wowhead for WoW Forever (stored copies of 22 December 2026): the
-- totals are averages, never a promise of skill points.

-- Recipe sources: UI map, and the spot when the vendor's page reports one.
-- Pexmit is a rare that moves around Mount Hyjal, which has no map here.
-- https://www.wowhead.com/forever/npc=<id>
local npcs = {
    Pestlezugg = { npc = "Alchemist Pestlezugg", map = 1446, x = 51, y = 28 }, -- 5594
    Algernon = { npc = "Algernon", map = 1458, x = 51.8, y = 74.4 }, -- 4610
    Renferrel = { npc = "Apothecary Renferrel", map = 1421 },
    Magnus = { npc = "Magnus Frostwake", map = 1422 }, -- 11278, Caer Darrow
    Pexmit = { npc = "Pexmit", place = "hyjal" }, -- 266901
    Kulwia = { npc = "Kulwia", map = 1442, x = 45.4, y = 59.4 }, -- 12043
    Kania = { npc = "Kania", map = 1451 }, -- 15419, Cenarion Hold
    Bartlett = { npc = "Daniel Bartlett", map = 1458 }, -- 4561
    Lorelae = { npc = "Lorelae Wintersong", map = 1450 }, -- 12022
    Gordok = { npc = "Gordok Mage-Lord", map = 1444 }, -- Dire Maul North
    Sovik = { npc = "Sovik", map = 1454, x = 56.8, y = 56.2 }, -- 3413
    Xizzer = { npc = "Xizzer Fizzbolt", map = 1452 }, -- 11185, Everlook
    Darnall = { npc = "Darnall", map = 1450, x = 51, y = 33 }, -- 7940
    Meilosh = { npc = "Meilosh", map = 1448, note = "timbermaw" }, -- 11557
    Mishta = { npc = "Mishta", map = 1451 }, -- 15179, Cenarion Hold
}

-- { first rank, recipe spell, name, average crafts of the whole step,
--   materials of one craft }; source defaults to the profession's trainer.
local routes = {
    -- Alchemy: https://www.wowhead.com/forever/profession-leveling-guides/alchemy
    [171] = {
        { 1, 1245250, "Elixir of Minor Force", 11, { { 765, 1 }, { 3371, 1 } }, source = "known" },
        {
            12,
            7183,
            "Elixir of Minor Defense",
            43,
            { { 765, 1 }, { 2447, 1 }, { 3371, 1 } },
            source = "known",
        },
        { 55, 2331, "Minor Mana Potion", 10, { { 785, 1 }, { 2447, 1 }, { 3371, 1 } } },
        { 65, 2334, "Elixir of Minor Fortitude", 26, { { 2449, 2 }, { 2447, 1 }, { 3371, 1 } } },
        { 90, 3171, "Elixir of Wisdom", 30, { { 785, 1 }, { 2450, 2 }, { 3371, 1 } } },
        { 120, 3173, "Lesser Mana Potion", 43, { { 785, 1 }, { 3820, 1 }, { 3371, 1 } } },
        { 160, 3452, "Mana Potion", 38, { { 3820, 1 }, { 3356, 1 }, { 3372, 1 } } },
        { 195, 11449, "Elixir of Agility", 10, { { 3820, 1 }, { 3821, 1 }, { 3372, 1 } } },
        { 205, 11448, "Greater Mana Potion", 20, { { 3358, 1 }, { 3821, 1 }, { 3372, 1 } } },
        {
            225,
            11459,
            "Philosopher's Stone",
            1,
            { { 3575, 4 }, { 9262, 1 }, { 8831, 4 }, { 4625, 4 } },
            source = "vendor",
            pattern = 9303,
            npc = npcs.Pestlezugg,
        },
        { 226, 11448, "Greater Mana Potion", 20, { { 3358, 1 }, { 3821, 1 }, { 3372, 1 } } },
        { 240, 11460, "Draught of Detect Undead", 23, { { 8836, 1 }, { 8925, 1 } } },
        {
            260,
            17553,
            "Superior Mana Potion",
            10,
            { { 8838, 1 }, { 8839, 1 }, { 8925, 1 } },
            source = "vendor",
            pattern = 13477,
            npc = npcs.Algernon,
        },
        {
            270,
            1231583,
            "Major Discolored Healing Potion",
            31,
            { { 8925, 1 }, { 13466, 1 }, { 730, 1 } },
            source = "quest",
            npc = npcs.Renferrel,
        },
    },
    -- Blacksmithing: https://www.wowhead.com/forever/profession-leveling-guides/blacksmithing
    [164] = {
        { 1, 2660, "Rough Sharpening Stone", 32, { { 2835, 1 } }, source = "known" },
        { 30, 3320, "Rough Grinding Stone", 42, { { 2835, 2 } } },
        { 65, 2661, "Copper Chain Belt", 10, { { 2840, 6 } } },
        { 75, 19666, "Silver Skeleton Key", 5, { { 2842, 1 }, { 3470, 1 } } },
        { 80, 2668, "Rough Bronze Leggings", 10, { { 2841, 6 } } },
        { 90, 2666, "Runed Copper Belt", 13, { { 2840, 10 } } },
        { 100, 2674, "Heavy Sharpening Stone", 5, { { 2838, 1 } } },
        { 105, 2666, "Runed Copper Belt", 10, { { 2840, 10 } } },
        { 110, 2668, "Rough Bronze Leggings", 15, { { 2841, 6 } } },
        { 125, 8768, "Iron Buckle", 6, { { 3575, 1 } } },
        { 129, 9985, "Bronze Warhammer", 11, { { 2841, 8 }, { 3466, 1 }, { 2319, 1 } } },
        { 140, 2672, "Patterned Bronze Bracers", 17, { { 2841, 5 }, { 3478, 2 } } },
        { 147, 3501, "Green Iron Bracers", 8, { { 3575, 6 }, { 2605, 1 } } },
        { 155, 3506, "Green Iron Leggings", 12, { { 3575, 8 }, { 3486, 1 }, { 2605, 1 } } },
        { 165, 3501, "Green Iron Bracers", 31, { { 3575, 6 }, { 2605, 1 } } },
        { 183, 9928, "Heavy Mithril Gauntlet", 7, { { 3860, 6 }, { 4338, 4 } } },
        { 190, 7223, "Golden Scale Bracers", 16, { { 3859, 5 }, { 3486, 2 } } },
        { 200, 9928, "Heavy Mithril Gauntlet", 5, { { 3860, 6 }, { 4338, 4 } } },
        { 205, 9931, "Mithril Plate Pants", 5, { { 3860, 12 } } },
        { 210, 9928, "Heavy Mithril Gauntlet", 12, { { 3860, 6 }, { 4338, 4 } } },
        { 215, 9959, "Heavy Mithril Breastplate", 10, { { 3860, 16 } } },
        { 225, 16640, "Dense Weightstone", 15, { { 12365, 1 } } },
        { 235, 9961, "Mithril Coif", 12, { { 3860, 10 }, { 4338, 6 } } },
        { 240, 9968, "Heavy Mithril Boots", 17, { { 3860, 14 }, { 4304, 4 } } },
        {
            246,
            10001,
            "Big Black Mace",
            12,
            { { 3860, 16 }, { 7971, 1 }, { 1210, 4 }, { 7966, 1 }, { 4304, 2 } },
        },
        { 250, 19669, "Arcanite Skeleton Key", 10, { { 12360, 1 }, { 12644, 1 } } },
        {
            257,
            10013,
            "Ebon Shiv",
            20,
            { { 3860, 12 }, { 6037, 6 }, { 7910, 2 }, { 7966, 1 }, { 4304, 2 } },
            source = "vendor",
            pattern = 8030,
            npc = npcs.Magnus,
        },
        {
            270,
            1252365,
            "Bold Dirk",
            5,
            { { 12359, 30 }, { 7082, 4 }, { 249726, 10 }, { 8170, 4 } },
            source = "vendor",
            pattern = 251468,
            npc = npcs.Pexmit,
        },
        {
            275,
            16969,
            "Ornate Thorium Handaxe",
            4,
            { { 12359, 20 }, { 12799, 2 }, { 12644, 2 }, { 8170, 4 } },
            source = "vendor",
            pattern = 12819,
            npc = npcs.Magnus,
        },
        {
            279,
            1252365,
            "Bold Dirk",
            24,
            { { 12359, 30 }, { 7082, 4 }, { 249726, 10 }, { 8170, 4 } },
            source = "vendor",
            pattern = 251468,
            npc = npcs.Pexmit,
        },
    },
    -- Enchanting: https://www.wowhead.com/forever/profession-leveling-guides/enchanting
    [333] = {
        { 1, 7421, "Runed Copper Rod", 1, { { 6217, 1 }, { 247786, 1 } }, source = "known" },
        { 2, disenchant = true },
        { 20, 14293, "Lesser Magic Wand", 59, { { 4470, 1 }, { 10938, 1 } } },
        { 79, 7426, "Enchant Chest - Minor Absorption", 11, { { 10938, 1 } } },
        { 90, 7457, "Enchant Bracer - Minor Stamina", 10, { { 10940, 2 } } },
        { 100, 7795, "Runed Silver Rod", 1, { { 6338, 1 }, { 10940, 3 }, { 10938, 4 }, { 1210, 1 } } },
        { 101, 14807, "Greater Magic Wand", 9, { { 4470, 1 }, { 10938, 2 } } },
        {
            110,
            13419,
            "Enchant Cloak - Minor Agility",
            25,
            { { 10998, 1 } },
            source = "vendor",
            pattern = 11039,
            npc = npcs.Kulwia,
        },
        { 135, 13501, "Enchant Bracer - Lesser Stamina", 20, { { 11083, 1 } } },
        { 155, 13628, "Runed Golden Rod", 1, { { 11128, 1 }, { 5500, 1 }, { 11082, 1 }, { 11083, 1 } } },
        {
            156,
            13536,
            "Enchant Bracer - Lesser Strength",
            36,
            { { 11083, 1 } },
            source = "vendor",
            pattern = 11101,
            npc = npcs.Kulwia,
        },
        { 185, 13661, "Enchant Bracer - Strength", 15, { { 11137, 1 } } },
        { 200, 13702, "Runed Truesilver Rod", 1, { { 11144, 1 }, { 7971, 1 }, { 11135, 1 }, { 11137, 1 } } },
        { 201, 13661, "Enchant Bracer - Strength", 26, { { 11137, 1 } } },
        { 220, 13746, "Enchant Cloak - Greater Defense", 5, { { 11137, 1 } } },
        { 225, 13815, "Enchant Gloves - Agility", 5, { { 11137, 1 } } },
        { 230, 13836, "Enchant Boots - Stamina", 5, { { 11137, 2 } } },
        { 235, 13858, "Enchant Chest - Superior Stamina", 16, { { 11137, 3 } } },
        {
            250,
            25127,
            "Lesser Mana Oil",
            15,
            { { 11176, 1 }, { 8831, 1 }, { 8925, 1 } },
            source = "vendor",
            pattern = 20754,
            npc = npcs.Kania,
        },
        {
            265,
            20017,
            "Enchant Shield - Greater Stamina",
            30,
            { { 11176, 6 } },
            source = "vendor",
            pattern = 16217,
            npc = npcs.Bartlett,
        },
        {
            294,
            20051,
            "Runed Arcanite Rod",
            1,
            { { 16206, 1 }, { 13926, 1 }, { 16204, 10 }, { 16203, 4 }, { 14343, 4 }, { 14344, 2 } },
            source = "vendor",
            pattern = 16243,
            npc = npcs.Lorelae,
        },
        {
            295,
            20015,
            "Enchant Cloak - Superior Defense",
            5,
            { { 16204, 8 } },
            source = "drop",
            pattern = 16224,
            npc = npcs.Gordok,
        },
    },
    -- Engineering: https://www.wowhead.com/forever/profession-leveling-guides/engineering
    [202] = {
        { 1, 3918, "Rough Blasting Powder", 32, { { 2835, 1 } }, source = "known" },
        { 30, 3922, "Handful of Copper Bolts", 20, { { 2840, 1 } } },
        { 50, 7430, "Arclight Spanner", 1, { { 2840, 6 } } },
        { 51, 3923, "Rough Copper Bomb", 29, { { 2840, 1 }, { 4359, 1 }, { 4357, 2 }, { 2589, 1 } } },
        { 75, 3929, "Coarse Blasting Powder", 16, { { 2836, 1 } } },
        { 90, 3931, "Coarse Dynamite", 15, { { 4364, 3 }, { 2589, 1 } } },
        { 100, 3973, "Silver Contact", 5, { { 2842, 1 } } },
        { 105, 3938, "Bronze Tube", 25, { { 2841, 2 }, { 2880, 1 } } },
        { 125, 3978, "Standard Scope", 10, { { 4371, 1 }, { 1206, 1 } } },
        { 135, 3942, "Whirring Bronze Gizmo", 23, { { 2841, 2 }, { 2592, 1 } } },
        { 150, 3953, "Bronze Framework", 12, { { 2841, 2 }, { 2319, 1 }, { 2592, 1 } } },
        { 160, 3955, "Explosive Sheep", 15, { { 4382, 1 }, { 4375, 1 }, { 4377, 2 }, { 2592, 2 } } },
        { 175, 12585, "Solid Blasting Powder", 51, { { 7912, 2 } } },
        { 194, 12590, "Gyromatic Micro-Adjustor", 1, { { 3859, 4 } } },
        { 195, 12589, "Mithril Tube", 5, { { 3860, 3 } } },
        { 200, 12591, "Unstable Trigger", 18, { { 3860, 1 }, { 4338, 1 }, { 10505, 1 } } },
        { 215, 12599, "Mithril Casing", 33, { { 3860, 3 } } },
        { 238, 12619, "Hi-Explosive Bomb", 15, { { 10561, 2 }, { 10560, 1 }, { 10505, 2 } } },
        { 250, 19788, "Dense Blasting Powder", 27, { { 12365, 2 } } },
        {
            260,
            19791,
            "Thorium Widget",
            25,
            { { 12359, 3 }, { 14047, 1 } },
            source = "vendor",
            pattern = 16042,
            npc = npcs.Sovik,
        },
        {
            285,
            19795,
            "Thorium Tube",
            15,
            { { 12359, 6 } },
            source = "vendor",
            pattern = 16047,
            npc = npcs.Xizzer,
        },
    },
    -- Tailoring: https://www.wowhead.com/forever/profession-leveling-guides/tailoring
    [197] = {
        { 1, 2963, "Bolt of Linen Cloth", 54, { { 2589, 2 } }, source = "known" },
        { 43, 2385, "Brown Linen Vest", 2, { { 2996, 1 }, { 2320, 1 } } },
        { 45, 8776, "Linen Belt", 33, { { 2996, 1 }, { 2320, 1 } } },
        { 70, 2397, "Reinforced Linen Cape", 7, { { 2996, 2 }, { 2320, 3 } } },
        { 75, 2964, "Bolt of Woolen Cloth", 12, { { 2592, 3 } } },
        { 81, 2402, "Woolen Cape", 27, { { 2997, 1 }, { 2321, 1 } } },
        { 100, 3839, "Bolt of Silk Cloth", 10, { { 4306, 4 } } },
        { 110, 3848, "Double-stitched Woolen Shoulders", 19, { { 2997, 3 }, { 2321, 2 } } },
        { 125, 8760, "Azure Silk Hood", 7, { { 4305, 2 }, { 6260, 2 }, { 2321, 1 } } },
        { 132, 6690, "Lesser Wizard's Robe", 8, { { 4305, 2 }, { 2321, 2 }, { 3182, 2 } } },
        { 139, 3871, "Formal White Shirt", 1, { { 4305, 3 }, { 2324, 2 }, { 2321, 1 } } },
        { 140, 3865, "Bolt of Mageweave", 11, { { 4338, 5 } } },
        { 149, 8764, "Earthen Vest", 11, { { 4305, 3 }, { 7067, 1 }, { 2321, 2 } } },
        {
            160,
            8770,
            "Robe of Power",
            10,
            { { 4339, 2 }, { 7067, 2 }, { 7070, 2 }, { 7068, 2 }, { 7069, 2 }, { 4291, 2 } },
        },
        { 170, 12048, "Black Mageweave Vest", 10, { { 4339, 2 }, { 4291, 3 } } },
        { 180, 12061, "Orange Mageweave Shirt", 11, { { 4339, 1 }, { 6261, 1 }, { 8343, 1 } } },
        { 190, 12053, "Black Mageweave Gloves", 17, { { 4339, 2 }, { 8343, 2 } } },
        { 205, 18401, "Bolt of Runecloth", 11, { { 14047, 5 } } },
        { 214, 18402, "Runecloth Belt", 21, { { 14048, 3 }, { 14341, 1 } } },
        {
            234,
            18409,
            "Runecloth Cloak",
            18,
            { { 14048, 4 }, { 14227, 1 }, { 14341, 1 } },
            source = "vendor",
            pattern = 14472,
            npc = npcs.Darnall,
        },
        {
            250,
            18423,
            "Runecloth Boots",
            12,
            { { 14048, 4 }, { 14227, 2 }, { 8170, 4 }, { 14341, 1 } },
            source = "vendor",
            pattern = 14488,
            npc = npcs.Darnall,
        },
        {
            260,
            1257487,
            "Runecloth Cuffs",
            25,
            { { 14048, 5 }, { 14227, 1 }, { 14341, 1 } },
            source = "vendor",
            pattern = 254124,
            npc = npcs.Pexmit,
        },
        {
            280,
            23662,
            "Wisdom of the Timbermaw",
            8,
            { { 14048, 8 }, { 7076, 3 }, { 12803, 3 }, { 14227, 2 } },
            source = "vendor",
            pattern = 19215,
            npc = npcs.Meilosh,
        },
        {
            285,
            1297120,
            "Venomspew Gloves",
            7,
            { { 14048, 4 }, { 14343, 1 }, { 7082, 3 }, { 14341, 6 } },
            source = "vendor",
            pattern = 275580,
            npc = npcs.Mishta,
        },
        {
            292,
            1297121,
            "Venomspew Cord",
            9,
            { { 14048, 6 }, { 14343, 1 }, { 7082, 3 }, { 14341, 6 } },
            source = "vendor",
            pattern = 275581,
            npc = npcs.Mishta,
        },
        {
            299,
            1297122,
            "Venomspew Footpads",
            4,
            { { 14048, 5 }, { 14343, 1 }, { 7082, 3 }, { 14341, 6 } },
            source = "vendor",
            pattern = 275582,
            npc = npcs.Mishta,
        },
    },
}

local function describe(id, route, index)
    local row = route[index]
    local following = route[index + 1]
    local step = {
        index = index,
        last = #route,
        minimum = row[1],
        target = following and following[1] or 300,
        disenchant = row.disenchant,
    }
    if not row.disenchant then
        step.recipe = {
            id = row[2],
            name = row[3],
            source = row.source or "trainer",
            pattern = row.pattern,
            npc = row.npc and row.npc.npc,
        }
        step.crafts, step.materials = row[4], row[5]
        step.place = row.npc
    end
    step.skill = id
    return step
end

-- The taught recipes of every route, { [spell] = English name }, and the
-- patterns its vendors sell, { [item] = true }.
function Routes.learnable()
    local taught, patterns = {}, {}
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            if not row.disenchant and not row.source then
                taught[row[2]] = row[3]
            elseif row.source == "vendor" and row.pattern then
                patterns[row.pattern] = true
            end
        end
    end
    return taught, patterns
end

-- Calls visit(source, npc, pattern item, recipe spell) for every route recipe
-- learned from a vendor, a creature or a quest giver.
function Routes.recipeSources(visit)
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            if row.npc and row.source and row.source ~= "trainer" and row.source ~= "known" then
                visit(row.source, row.npc, row.pattern, row[2])
            end
        end
    end
end

--- The patterns of the routes: { skill, pattern, spell, name, rank, cost,
--- place }. Without a place a pattern can only come from the auction house: it
--- is a drop, or its merchant asks for a reputation.
function Routes.patterns()
    local rows, seen = {}, {}
    for skill, route in pairs(routes) do
        for _, row in ipairs(route) do
            if row.pattern and not seen[row.pattern] then
                seen[row.pattern] = true
                local place = row.source == "vendor" and row.npc and not row.npc.note and row.npc or nil
                rows[#rows + 1] = {
                    skill = skill,
                    pattern = row.pattern,
                    spell = row[2],
                    name = row[3],
                    rank = row[1],
                    cost = place and addon.ProfessionCosts.pattern(row.pattern) or nil,
                    place = place,
                }
            end
        end
    end
    return rows
end

-- Adds the item IDs of every route's materials to `ids`.
function Routes.materials(ids)
    for _, route in pairs(routes) do
        for _, row in ipairs(route) do
            for _, reagent in ipairs(row[5] or {}) do
                ids[reagent[1]] = true
            end
        end
    end
end

function Routes.available(skill, faction)
    return type(skill) == "table"
        and routes[skill.id] ~= nil
        and faction == "Horde"
        and addon.isInteger(skill.maximum, 1, 300)
        and addon.isInteger(skill.rank, 1, skill.maximum)
end

-- The step of the current rank, or the inspected one. `remaining` is the
-- estimate of the crafts still to do before the step or the rank cap ends,
-- `finish` the rank they reach (nil beyond the cap).
function Routes.step(skill, faction, inspected)
    if not Routes.available(skill, faction) then
        return nil
    end
    local route = routes[skill.id]
    local current = #route
    while skill.rank < route[current][1] do
        current = current - 1
    end
    local index = inspected or current
    if not route[index] then
        return nil
    end
    local step = describe(skill.id, route, index)
    step.current = current
    local start = math.max(skill.rank, step.minimum)
    local finish = math.min(step.target, skill.maximum)
    if start < finish then
        step.finish = finish
        if step.crafts then
            local share = (finish - start) / (step.target - step.minimum)
            step.remaining = math.max(1, math.ceil(step.crafts * share))
        end
    end
    return step
end

-- The steps after `index`, at most `limit`, as { minimum, name, disenchant }.
function Routes.following(id, index, limit)
    local rows = {}
    local route = routes[id] or {}
    for position = index + 1, math.min(#route, index + limit) do
        local row = route[position]
        rows[#rows + 1] = { minimum = row[1], name = row[3], disenchant = row.disenchant }
    end
    return rows
end

-- Where the recipe of a step is learned: its vendor, creature or quest
-- giver, else a trainer of that rank, in the player's city when it has one.
function Routes.learnAt(step, capital)
    if step.place then
        return step.place
    end
    if step.recipe and step.recipe.source == "trainer" then
        local advice = addon.ProfessionAdvice
        local trainer = advice.recipeTrainer(step.skill, step.minimum, nil, capital)
        if trainer or step.minimum < 225 then
            return trainer
        end
        local senior = advice.seniorTrainer(step.skill)
        if senior and step.skill == 333 then
            senior.note = "uldaman"
        end
        return senior
    end
end
