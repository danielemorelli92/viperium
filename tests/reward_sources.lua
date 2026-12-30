-- Recovered from the 2.18 equipment checkpoint (tests/recovered_c16.lua).
local addon, World, equal, test = ...
local model = addon.RewardExperience
test("Guardian Gloves require an observed learned recipe and preserve unknown bag stock", function()
    local open, learned = false, false
    local function no()
        return false
    end
    local function owner()
        return { professionID = 165, professionName = "Leatherworking" }
    end
    local function reagent(id, quantity)
        return { required = true, quantityRequired = quantity, reagents = { { itemID = id } } }
    end
    local platform = addon.Platform.new({
        GetProfessions = function()
            return 1, 2
        end,
        GetProfessionInfo = function(i)
            if i == 1 then
                return "Leatherworking", nil, 165, 225, 0, 0, 165
            end
            return "Skinning", nil, 225, 300, 0, 0, 393
        end,
        C_TradeSkillUI = {
            IsTradeSkillReady = function()
                return open
            end,
            IsTradeSkillLinked = no,
            IsTradeSkillGuild = no,
            IsTradeSkillGuildMember = no,
            IsNPCCrafting = no,
            GetChildProfessionInfo = owner,
            GetProfessionInfoByRecipeID = owner,
            GetAllRecipeIDs = function()
                return { 7156 }
            end,
            GetRecipeInfo = function()
                return { name = "Guardian Gloves", learned = learned, relativeDifficulty = 1 }
            end,
            GetRecipeSchematic = function(id)
                return {
                    recipeID = id,
                    quantityMin = 1,
                    quantityMax = 1,
                    outputItemID = 5966,
                    reagentSlotSchematics = { reagent(4234, 4), reagent(4236, 1), reagent(4291, 1) },
                }
            end,
        },
        C_Item = {
            GetItemCount = function(id, bank)
                assert(bank == false)
                if id == 4234 then
                    return 4
                end
                if id == 4236 then
                    return 0
                end
                assert(id == 4291)
            end,
        },
    })
    local observed = {}
    local function scan()
        return addon.RecipeReader.scan(platform, 1, nil, function(skill, recipes)
            observed[skill] = addon.ProfessionAdvice.capture(platform, skill, recipes)
        end)
    end
    local function option()
        local rows = addon.ProfessionAdvice.plan(platform, observed, 41, "Horde", function() end)
        for _, row in ipairs(rows) do
            if row.id == 165 then
                return row.options and row.options[1]
            end
        end
        error("missing Leatherworking")
    end
    learned = true
    equal(scan(), nil)
    equal(option(), nil)
    open, learned = true, false
    equal(scan(), nil)
    equal(option(), nil)
    learned = true
    equal(scan()[165].values[7156].output.item, 5966)
    local best = assert(option())
    equal(best.recipe.id, 7156)
    equal(best.recipe.item, 5966)
    equal(best.recipe.skillUpConfirmed, false)
    equal(best.availabilityKnown, false)
    equal(best.materials[1].missing, 0)
    equal(best.materials[2].missing, 1)
    equal(best.materials[3].missing, nil)
end)

test("profession advice prioritizes known material availability only on equal scores", function()
    local platform = addon.Platform.new({})
    local api = platform.api

    api.GetProfessions = function()
        return 1
    end

    api.GetProfessionInfo = function(index)
        assert(index == 1)
        return "Leatherworking", nil, 220, 225, 0, 0, 165
    end

    local recipes = {
        {
            id = 100,
            item = 1000,
            difficulty = "optimal",
            materials = {
                { quantity = 20, options = { { id = 1001 } } },
            },
        },
        {
            id = 200,
            item = 2000,
            difficulty = "optimal",
            materials = {
                { quantity = 20, options = { { id = 2001 } } },
            },
        },
    }

    local stock = { [2001] = 0 }

    api.C_Item = {}
    api.C_Item.GetItemCount = function(id, bank)
        assert(bank == false)
        return stock[id]
    end

    local function plan()
        local capture = addon.ProfessionAdvice.capture(platform, 165, recipes)
        assert(capture ~= nil)

        local rows = addon.ProfessionAdvice.plan(platform, { [165] = capture }, 41, "Horde", function() end)

        assert(rows[1] ~= nil)
        local options = rows[1].options
        assert(#options == 2)
        assert(options[1].score == options[2].score)

        return options
    end

    local options = plan()
    assert(options[1].recipe.id == 200)
    assert(options[2].recipe.id == 100)

    local originalScore = options[1].score

    stock[1001] = 0

    options = plan()
    assert(options[1].recipe.id == 100)
    assert(options[2].recipe.id == 200)
    assert(options[1].score == originalScore)
    assert(options[2].score == originalScore)
end)

test("C Nightscape crafting source explains missing evidence without reading recipes", function()
    local reader = addon.RewardEquipmentReader
    local platform = addon.Platform.new({})
    local materials = addon.RewardRecipeMaterials
    local original = materials.canReadCrafts
    local names = addon.L.professionNames
    local name, checks = names[165], 0

    -- As with QuestIT translating the interface.
    names[165] = "Conciatura"
    materials.canReadCrafts = function(p, id)
        equal(p, platform)
        equal(id, 165)
        checks = checks + 1
        return true
    end

    local ok, err = pcall(function()
        local function source(profile)
            local result = reader.leatherworkingSource(profile, platform)
            equal(result.key, "craft:165:10507")
            equal(result.name, "Conciatura")
            equal(result.kind, "craft")
            equal(result.state, "unknown")
            equal(result.detail, addon.L.rewardCraftRequirementsUnknown)
            return result
        end

        local partial = source({
            professions = {
                values = {
                    { id = 164, name = "Blacksmithing" },
                },
            },
        })

        local unknownHint = addon.RewardEvidence.profession(false, nil, false, nil)

        equal(type(partial.hint), type(unknownHint))
        if unknownHint then
            equal(partial.hint.action, unknownHint.action)
            equal(partial.hint.reason, unknownHint.reason)
        end
        equal(checks, 0)

        local profile = {
            professions = {
                values = {
                    { id = 165, name = "Leatherworking" },
                },
            },
        }

        local missing = source(profile)
        assert(missing.hint)
        equal(missing.hint.action, "rewardOpenProfession")
        equal(checks, 1)

        profile.recipes = {
            [165] = {
                values = {},
            },
        }

        local scanned = source(profile)
        assert(not scanned.hint or scanned.hint.action ~= "rewardOpenProfession")
        equal(checks, 1)

        profile.recipes[165].values[10507] = {
            output = { item = 8176 },
        }

        local observed = source(profile)
        equal(observed.hint, nil)
        equal(checks, 1)

        profile.professions.removed = { [165] = true }

        local removed = source(profile)
        local removedHint = addon.RewardEvidence.profession(false, false, false, nil)

        assert(removed.hint)
        assert(removedHint)
        equal(removed.hint.reason, removedHint.reason)
        equal(removed.hint.action, removedHint.action)
        assert(removed.hint.action ~= "rewardOpenProfession")
        equal(checks, 1)
    end)

    materials.canReadCrafts, names[165] = original, name

    if not ok then
        error(err, 0)
    end
end)

test("a head piece of the reviewed ones obeys the canonical minimum level gate", function()
    local reader = addon.RewardEquipmentReader

    local function run(level)
        local world = World.new()
        local player = world:player("HeadFixture", 1)
        player.classID, player.level = 11, level
        player.equipment = {}

        local core = world:connect(player)
        local api = core.platform.api
        local link = "|cff1eff00|Hitem:8176|h[Nightscape Headband]|h|r"

        api.C_Item = api.C_Item or {}
        local getItemInfo = api.C_Item.GetItemInfo
        api.C_Item.GetItemInfo = function(item, ...)
            if item == 8176 or item == link or item == "item:8176" then
                return "Nightscape Headband", link, 2, 41, 36, nil, nil, 1, "INVTYPE_HEAD", nil, nil, 4, 2, 2
            end
            if getItemInfo then
                return getItemInfo(item, ...)
            end
        end

        local getItemStats = api.C_Item.GetItemStats
        api.C_Item.GetItemStats = function(item, ...)
            if item == 8176 or item == link or item == "item:8176" then
                return {
                    ITEM_MOD_AGILITY_SHORT = 12,
                    ITEM_MOD_STAMINA_SHORT = 11,
                }
            end
            if getItemStats then
                return getItemStats(item, ...)
            end
        end

        api.C_Item.GetItemUniquenessByID = function()
            return false
        end

        api.C_PlayerInfo = api.C_PlayerInfo or {}
        api.C_PlayerInfo.CanUseItem = function()
            return true
        end

        api.Enum.TooltipDataLineType =
            { None = 0, ItemSpellTriggerOnEquip = 45, UsageRequirement = 43, ErrorLine = 41 }
        api.Enum.TooltipDataUsageRequirementType = { Level = 5 }
        api.C_TooltipInfo = api.C_TooltipInfo or {}
        api.C_TooltipInfo.GetHyperlink = function()
            return { lines = { { type = 0 } } }
        end

        world:step(4)

        local service = core.upgrades
        local loadout = assert(service:loadout(core.roster.members[core.character]))
        equal(loadout.equipment.HeadSlot, false)
        local _, _, candidate = service:measure(link, loadout, false)
        assert(candidate and candidate.eligibility)
        equal(candidate.eligibility.state, "known")
        equal(candidate.eligibility.value, level >= 36)

        for _, entry in ipairs(reader.headCandidates(core)) do
            if entry.id == 8176 then
                return entry
            end
        end

        error("Nightscape Headband missing from the candidates")
    end

    equal(#run(41).sources, 1)
    equal(#run(35).sources, 1)
end)

test("C pilot Serpent Shoulders obeys the canonical minimum level gate", function()
    local reader = addon.RewardEquipmentReader
    local function run(level)
        local world = World.new()
        local player = world:player("ShoulderFixture", 1)
        player.classID, player.level = 11, level
        player.equipment = {}

        local core = world:connect(player)
        local api = core.platform.api
        local link = "|cff0070dd|Hitem:5404|h[Serpent's Shoulders]|h|r"

        local function matches(item)
            return item == 5404 or item == link or item == "item:5404"
        end

        api.C_Item = api.C_Item or {}
        local originalInfo = api.C_Item.GetItemInfo
        api.C_Item.GetItemInfo = function(item, ...)
            if matches(item) then
                return "Serpent's Shoulders",
                    link,
                    3,
                    23,
                    18,
                    nil,
                    nil,
                    1,
                    "INVTYPE_SHOULDER",
                    nil,
                    nil,
                    4,
                    2,
                    2
            end
            if originalInfo then
                return originalInfo(item, ...)
            end
        end

        local originalStats = api.C_Item.GetItemStats
        api.C_Item.GetItemStats = function(item, ...)
            if matches(item) then
                return {
                    ITEM_MOD_AGILITY_SHORT = 5,
                    ITEM_MOD_SPIRIT_SHORT = 7,
                }
            end
            if originalStats then
                return originalStats(item, ...)
            end
        end

        api.C_Item.GetItemUniquenessByID = function()
            return false
        end

        api.C_PlayerInfo = api.C_PlayerInfo or {}
        api.C_PlayerInfo.CanUseItem = function()
            return true
        end

        api.Enum = api.Enum or {}
        api.Enum.TooltipDataLineType = {
            None = 0,
            UsageRequirement = 43,
            ErrorLine = 41,
            ItemSpellTriggerOnEquip = 45,
        }

        api.Enum.TooltipDataUsageRequirementType = { Level = 5 }
        api.C_TooltipInfo = api.C_TooltipInfo or {}
        api.C_TooltipInfo.GetHyperlink = function()
            return { lines = { { type = 0 } } }
        end

        world:step(4)

        local trace = {}
        local result = reader.pilotShoulder(core, trace)
        assert(result ~= nil)

        for _, entry in ipairs(trace) do
            if entry.id == 5404 then
                return entry
            end
        end

        error("Serpent's Shoulders missing from pilot trace")
    end

    local eligible = run(41)
    local ineligible = run(17)

    assert(eligible.outcome ~= nil)
    assert(eligible.outcome ~= "excluded")
    equal(ineligible.outcome, "excluded")

    local sources = reader.dungeonSources("wailingCaverns", 5404, "unknown")

    local found = false

    for _, source in ipairs(sources) do
        equal(source.state, "unknown")

        if source.key == "dungeon:wailingCaverns:boss:3671" then
            found = true
        end
    end

    assert(found, "Lady Anacondra source missing")
end)

test("the slots without a list of their own have one reviewed piece and its boss", function()
    local reader = addon.RewardEquipmentReader
    local cases = {
        { "BackSlot", "INVTYPE_CLOAK", 6449, "wailingCaverns", 3674 },
        { "HandsSlot", "INVTYPE_HAND", 5970, "wailingCaverns", 3673 },
        { "WristSlot", "INVTYPE_WRIST", 19508, "scarletCathedral", 4542 },
        { "ChestSlot", "INVTYPE_CHEST", 6473, "wailingCaverns", 3670 },
        { "FeetSlot", "INVTYPE_FEET", 10411, "wailingCaverns", 3673 },
        { "WaistSlot", "INVTYPE_WAIST", 10412, "wailingCaverns", 3671 },
        { "LegsSlot", "INVTYPE_LEGS", 10410, "wailingCaverns", 3669 },
    }
    for _, case in ipairs(cases) do
        local slot, invType, item, dungeon, boss = unpack(case)
        local id, kind, sources = reader.catalogueCandidate(slot)
        equal(id, item)
        equal(kind, invType)
        local found = false
        for _, source in ipairs(sources) do
            equal(source.state, "unknown")
            found = found or source.key == ("dungeon:%s:boss:%d"):format(dungeon, boss)
        end
        assert(found, slot)
    end
    -- Trinkets, rings and weapons come from the catalogue alone.
    local id, kind, sources, candidates = reader.catalogueCandidate("Trinket0Slot")
    equal(id, nil)
    equal(kind, nil)
    equal(#sources, 0)
    equal(candidates, nil)
end)

test("observed Alliance details prioritize ready quests within the detail limit", function()
    local mapReads = 0

    local platform = addon.Platform.new({
        UnitFactionGroup = function()
            return "Alliance"
        end,
        UnitLevel = function()
            return 20
        end,
        C_QuestLog = {
            IsOnQuest = function()
                return true
            end,
        },
        GetQuestUiMapID = function()
            mapReads = mapReads + 1
            return 100
        end,
        C_Map = {
            GetMapInfo = function()
                return { mapID = 100, mapType = 3, name = "Elwynn" }
            end,
        },
        Enum = {
            UIMapType = { Zone = 3, Dungeon = 4 },
        },
    })

    local function check(count, readyFrom, expected)
        local quests = {}
        mapReads = 0

        for i = 1, count do
            quests[i] = {
                id = 99000 + i,
                name = "Quest " .. i,
                kind = "quest",
                goal = "level",
                ready = i >= readyFrom,
                xp = 100,
            }
        end

        local result = model.withObservedAlliance({
            hasJournal = true,
            quests = quests,
        }, platform)

        local rows = model.details(result, 100)

        equal(#rows, #expected)
        assert(mapReads <= 16)

        for index, questIndex in ipairs(expected) do
            local ready = questIndex >= readyFrom

            equal(rows[index].id, 99000 + questIndex)
            equal(rows[index].evidence, ready and "turnIn" or "active")
            equal(rows[index].xp, ready and 100 or nil)
        end
    end

    check(9, 9, { 9, 1, 2, 3, 4, 5, 6, 7 })
    check(10, 9, { 9, 10, 1, 2, 3, 4, 5, 6 })
    check(9, 10, { 1, 2, 3, 4, 5, 6, 7, 8 })
    check(9, 1, { 1, 2, 3, 4, 5, 6, 7, 8 })
end)
