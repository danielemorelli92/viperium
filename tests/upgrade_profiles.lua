-- Every class and every profile its Per me build menu offers (the automatic
-- build and each profile chosen by hand) gets suggestions from the catalogue
-- when better items exist for that role.
local addon, World, _, test = ...
do
    local Suggestions, View = addon.UpgradeSuggestions, addon.UpgradeView
    local reader = addon.RewardEquipmentReader

    local function itemAPI(core, items)
        local api = core.platform.api
        local function configured(value)
            local id = addon.Order.item(value)
            return items[type(value) == "number" and value or tonumber(id)]
        end
        api.Enum.ItemClass = { Armor = 4, Weapon = 2 }
        api.Enum.ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4 }
        api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
        api.Enum.TooltipDataLineType =
            { None = 0, ItemSpellTriggerOnEquip = 45, UsageRequirement = 43, ErrorLine = 41 }
        api.Enum.TooltipDataUsageRequirementType = { Level = 5 }
        api.C_Item = {
            GetItemInfo = function(query)
                local item = configured(query)
                if item then
                    return item.name,
                        item.link,
                        3,
                        item.level,
                        1,
                        nil,
                        nil,
                        1,
                        item.slot,
                        nil,
                        nil,
                        4,
                        item.subclass,
                        2
                end
            end,
            GetItemInfoInstant = function(query)
                local item = configured(query)
                if item then
                    return item.id, nil, nil, item.slot, nil, 4, item.subclass
                end
            end,
            GetItemStats = function(query)
                local item = configured(query)
                return item and item.stats
            end,
            GetItemUniquenessByID = function()
                return false
            end,
            RequestLoadItemDataByID = function() end,
        }
        api.C_TooltipInfo = {
            GetHyperlink = function(link)
                local item = configured(link)
                return item and { lines = { { type = 0 } } }
            end,
        }
        api.C_PlayerInfo = {
            CanUseItem = function(id)
                return configured(id) ~= nil
            end,
        }
    end

    -- The armor each class prefers at level 50.
    local armor = { [1] = 4, [2] = 4, [3] = 3, [4] = 2, [5] = 1, [7] = 3, [8] = 1, [9] = 1, [11] = 2 }
    local slots = {
        NeckSlot = "INVTYPE_NECK",
        BackSlot = "INVTYPE_CLOAK",
        Finger0Slot = "INVTYPE_FINGER",
        Finger1Slot = "INVTYPE_FINGER",
        Trinket0Slot = "INVTYPE_TRINKET",
        Trinket1Slot = "INVTYPE_TRINKET",
        ChestSlot = "INVTYPE_CHEST",
    }
    -- A candidate better in every stat a role values; the worn item has a
    -- single point of Stamina.
    local better = {
        ITEM_MOD_STRENGTH_SHORT = 20,
        ITEM_MOD_AGILITY_SHORT = 20,
        ITEM_MOD_STAMINA_SHORT = 20,
        ITEM_MOD_INTELLECT_SHORT = 20,
        ITEM_MOD_SPIRIT_SHORT = 20,
        ITEM_MOD_SPELL_POWER_SHORT = 30,
        ITEM_MOD_ATTACK_POWER_SHORT = 40,
    }
    local function item(id, slot, subclass, stats, name)
        return {
            id = id,
            name = name .. " " .. id,
            link = ("|cff0070dd|Hitem:%d:0:0:0:0:0:0:0|h[%s %d]|h|r"):format(id, name, id),
            level = 50,
            slot = slot,
            subclass = subclass,
            stats = stats,
        }
    end

    -- Primary stat: 1 Strength, 2 Agility, 4 Intellect.
    local specs = {
        [1] = { role = "DAMAGER", primary = 1 },
        [2] = { role = "DAMAGER", primary = 1, talents = { 20375 } },
        [3] = { role = "DAMAGER", primary = 2 },
        [4] = { role = "DAMAGER", primary = 2 },
        [5] = { role = "HEALER", primary = 4 },
        [7] = { role = "DAMAGER", primary = 4 },
        [8] = { role = "DAMAGER", primary = 4 },
        [9] = { role = "DAMAGER", primary = 4 },
        [11] = { role = "DAMAGER", primary = 2, talents = { 16934, 16942, 16972 } },
    }
    local function run(classID)
        local world = World.new()
        local player = world:player("Profiles" .. classID, 1)
        player.classID, player.level = classID, 50
        -- A committed build the engine recognizes: the class's main role and
        -- primary stat, and for Paladin and Druid the talents of their model.
        local spec = specs[classID]
        player.combatRole, player.primaryStat, player.talentGroup = spec.role, spec.primary, 1
        local nodeIDs, nodes = {}, {}
        for index, entryID in ipairs(spec.talents or { 1 }) do
            nodeIDs[index] = index
            nodes[index] =
                { ID = index, activeRank = 5, maxRanks = 5, activeEntry = { entryID = entryID, rank = 5 } }
        end
        player.talentConfigs = { { nodeIDs = nodeIDs, nodes = nodes } }
        local core = world:connect(player)
        world:step(4)
        local items, worn, candidates = {}, {}, {}
        local id = 7000
        for slot, invType in pairs(slots) do
            local subclass = invType == "INVTYPE_CHEST" and armor[classID] or 0
            id = id + 1
            items[id] = item(id, invType, subclass, { ITEM_MOD_STAMINA_SHORT = 1 }, "Worn")
            worn[slot] = id
            id = id + 1
            items[id] = item(id, invType, subclass, better, "Catalogue")
            candidates[slot] = {
                {
                    id = id,
                    sources = {
                        {
                            key = "dungeon:maraudon:boss:" .. id,
                            kind = "dungeon",
                            dungeon = "maraudon",
                            name = "Fixture boss",
                            state = "unknown",
                        },
                    },
                },
            }
        end
        itemAPI(core, items)
        local service, profiles = core.upgrades, core.profiles
        local profile = profiles:localProfile(player.guid)
        local at = core.platform:serverTime()
        profile.equipment = {}
        for _, slot in ipairs(addon.Profile.slots) do
            local wornID = worn[slot]
            profile.equipment[slot] = wornID
                    and { id = wornID, link = items[wornID].link, observedAt = at, linkObservedAt = at }
                or { id = false, observedAt = at }
        end
        core.private:record().bags = { observedAt = at, containers = {} }
        core.private:record().bank = { observedAt = at, containers = {} }
        service:dirty(true)
        assert(profiles.buildSnapshot and not profiles.buildTransition, "fixture build not committed")
        local saved = {}
        for _, key in ipairs({
            "neckCandidates",
            "headCandidates",
            "shoulderCandidates",
            "catalogueCandidate",
        }) do
            saved[key] = reader[key]
        end
        reader.neckCandidates = function()
            return candidates.NeckSlot, {}
        end
        reader.headCandidates = function() end
        reader.shoulderCandidates = function() end
        reader.catalogueCandidate = function(slot)
            if candidates[slot] then
                return nil, nil, {}, candidates[slot]
            end
        end
        local results = {}
        local ok, err = pcall(function()
            local member = core.roster.members[core.character]
            local offered = { { key = "auto" } }
            for _, row in ipairs(View.buildProfiles(member)) do
                offered[#offered + 1] = row
            end
            assert(#offered >= 2, "no profile offered for class " .. classID)
            for _, row in ipairs(offered) do
                local selection = row.key ~= "auto"
                        and { owner = core.character, classID = classID, key = row.key, name = row.key }
                    or nil
                local scan
                for _ = 1, 200 do
                    scan = Suggestions.inventory(service, scan, core.platform:time() or 0, true, selection)
                    if not scan.worker then
                        break
                    end
                end
                assert(not scan.worker and scan.rows, "scan did not finish")
                local found, count = {}, 0
                for slot, group in pairs(scan.rows.pilot or {}) do
                    for _, variant in ipairs(group.cache) do
                        local result = variant.comparison
                        if
                            result
                            and service:currentPersonalResult(result, selection)
                            and addon.Upgrade.isRecommendation(result)
                            and (not selection or Suggestions.manualEstimate(service, result, selection))
                        then
                            found[slot] = true
                            count = count + 1
                        end
                    end
                end
                results[#results + 1] = { key = row.key, count = count, found = found }
            end
        end)
        for key, fn in pairs(saved) do
            reader[key] = fn
        end
        if not ok then
            error(err, 0)
        end
        return results
    end

    local names = {
        [1] = "Warrior",
        [2] = "Paladin",
        [3] = "Hunter",
        [4] = "Rogue",
        [5] = "Priest",
        [7] = "Shaman",
        [8] = "Mage",
        [9] = "Warlock",
        [11] = "Druid",
    }
    for _, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        test(
            names[classID] .. ": the automatic build and every profile chosen by hand get suggestions",
            function()
                local lines = {}
                for _, result in ipairs(run(classID)) do
                    lines[#lines + 1] = ("%s=%d"):format(result.key, result.count)
                    -- Neck, cloak, chest, two rings and two trinkets: the rings
                    -- and trinkets are each compared once, against the weaker copy.
                    assert(
                        result.found.NeckSlot and result.found.BackSlot and result.found.ChestSlot,
                        ("%s %s: missing armor or neck suggestion"):format(names[classID], result.key)
                    )
                    assert(
                        (result.found.Finger0Slot or result.found.Finger1Slot)
                            and (result.found.Trinket0Slot or result.found.Trinket1Slot),
                        ("%s %s: missing ring or trinket suggestion"):format(names[classID], result.key)
                    )
                end
                if os.getenv("PROFILE_REPORT") then
                    print(names[classID] .. ": " .. table.concat(lines, " "))
                end
            end
        )
    end
end
