-- Every class and every profile its Per me build menu offers (the automatic
-- build and each profile chosen by hand) gets suggestions from the catalogue
-- (armor, rings, trinkets and a weapon of a kind the class trains), from a
-- journal quest reward, an artisan offer and a guild listing when better
-- items exist for that role. PROFILE_REPORT=1 prints the count per source.
local addon, World, equal, test = ...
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
                        item.class or 4,
                        item.subclass,
                        2
                end
            end,
            GetItemInfoInstant = function(query)
                local item = configured(query)
                if item then
                    return item.id, nil, nil, item.slot, nil, item.class or 4, item.subclass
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
            -- No oil or stone on the worn weapon.
            GetWeaponEnchantInfo = function()
                return { { hasEnchant = false } }
            end,
        }
        api.Enum.ItemWeaponSubclass = { Mace1H = 4, Dagger = 15 }
        api.Enum.WeaponSlot = { MainHand = 0, OffHand = 1 }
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

    -- A one-hand weapon each class trains: a mace for Paladins, a dagger
    -- for the others.
    local weaponKind = { [2] = 4 }
    local handIndex = { MainHandSlot = 16, SecondaryHandSlot = 17 }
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
    local weaponWorn = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 }
    local weaponBetter = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 30 }
    for key, value in pairs(better) do
        weaponBetter[key] = value
    end
    -- The other sources, each in a slot the catalogue does not cover.
    local sourceSlots = { quest = "WaistSlot", artisan = "FeetSlot", guild = "HandsSlot" }
    local sourceTypes = { WaistSlot = "INVTYPE_WAIST", FeetSlot = "INVTYPE_FEET", HandsSlot = "INVTYPE_HAND" }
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
    -- `options` (rating fixtures): `stats` replaces the catalogue candidates'
    -- stats, `keys` limits the profiles compared, `conversions` makes the
    -- client answer rating conversions and the current hit and expertise,
    -- `played` wears enchanted gear, as a character that has been played.
    local function run(classID, options)
        local world = World.new()
        local player = world:player("Profiles" .. classID, 1)
        local artisan = world:player("Artisan" .. classID, 2)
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
        local played = options and options.played
        local items, worn, candidates = {}, {}, {}
        local id = 7000
        for slot, invType in pairs(slots) do
            local subclass = invType == "INVTYPE_CHEST" and armor[classID] or 0
            id = id + 1
            items[id] = item(id, invType, subclass, { ITEM_MOD_STAMINA_SHORT = 1 }, "Worn")
            worn[slot] = id
            id = id + 1
            items[id] = item(id, invType, subclass, options and options.stats or better, "Catalogue")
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
        -- The worn main hand and a better one of the same kind.
        id = id + 1
        local weapon = item(id, "INVTYPE_WEAPONMAINHAND", weaponKind[classID] or 15, weaponWorn, "Worn")
        weapon.class, items[id], worn.MainHandSlot = 2, weapon, id
        id = id + 1
        local betterWeapon =
            item(id, "INVTYPE_WEAPONMAINHAND", weaponKind[classID] or 15, weaponBetter, "Catalogue")
        betterWeapon.class, items[id] = 2, betterWeapon
        candidates.MainHandSlot = {
            {
                id = id,
                sources = {
                    {
                        key = "dungeon:maraudon:boss:" .. id,
                        kind = "dungeon",
                        dungeon = "maraudon",
                        name = "Boss",
                    },
                },
            },
        }
        local extra = {}
        for kind, slot in pairs(sourceSlots) do
            local invType = sourceTypes[slot]
            id = id + 1
            items[id] = item(id, invType, armor[classID], { ITEM_MOD_STAMINA_SHORT = 1 }, "Worn")
            worn[slot] = id
            id = id + 1
            items[id] = item(id, invType, armor[classID], better, kind)
            extra[kind] = id
        end
        if played then
            for _, wornID in pairs(worn) do
                local link = items[wornID].link
                items[wornID].link = link:gsub("(|Hitem:%d+):0:", "%1:1891:")
            end
        end
        itemAPI(core, items)
        local api = core.platform.api
        api.C_PaperDollInfo = api.C_PaperDollInfo or {}
        api.C_PaperDollInfo.GetInventorySlotInfo = function(slot)
            return handIndex[slot]
        end
        api.GetInventoryItemID = function(_, index)
            local wornID = index == 16 and worn.MainHandSlot or nil
            return wornID
        end
        api.GetInventoryItemLink = function(_, index)
            return index == 16 and items[worn.MainHandSlot].link or nil
        end
        api.UnitLevel = function()
            return 50
        end
        if options and options.conversions then
            -- The client's level-50 conversions (rating per 1%), the
            -- character pane's hit and expertise: 1% hit, no expertise.
            api.CR_HIT_MELEE, api.CR_HIT_RANGED, api.CR_HIT_SPELL = 6, 7, 8
            api.CR_CRIT_MELEE, api.CR_HASTE_MELEE, api.CR_EXPERTISE, api.CR_DODGE = 9, 18, 24, 3
            local perPercent =
                { [6] = 7.7, [7] = 7.7, [8] = 7.7, [9] = 10.8, [18] = 7.7, [24] = 7.7, [3] = 9.2 }
            api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
                return perPercent[rating] and value / perPercent[rating]
            end
            api.GetCombatRatingBonus = function()
                return 1
            end
            api.GetHitModifier = function()
                return 0
            end
            api.GetRangedHitModifier = api.GetHitModifier
            api.GetSpellHitModifier = api.GetHitModifier
            api.GetExpertise = function()
                return 0
            end
        end
        -- A journal quest whose choice is the better belt, an artisan who
        -- makes the better boots, a guild listing of the better gloves.
        local questRow =
            { id = 880001, name = "Fixture quest", kind = "quest", rewards = { choice = { extra.quest } } }
        core.activities.result = { quests = {}, dungeons = {}, rewardQuests = { questRow } }
        local artisanProfile = {
            recipes = {
                [197] = {
                    values = {
                        [880002] = {
                            name = "Fixture recipe",
                            output = {
                                item = extra.artisan,
                                minimum = 1,
                                maximum = 1,
                                requirementsKnown = true,
                            },
                        },
                    },
                },
            },
        }
        core.visibleMembers = function()
            return { core.roster.members[artisan.guid] }
        end
        core.crafting.isArtisan = function(_, guid)
            return guid == artisan.guid
        end
        core.crafting.eligible = function(_, guid)
            return guid == artisan.guid
        end
        local memberProfile = core.profiles.memberProfile
        core.profiles.memberProfile = function(self, guid, ...)
            if guid == artisan.guid then
                return artisanProfile
            end
            return memberProfile(self, guid, ...)
        end
        local listing = {
            owner = artisan.guid,
            id = extra.guild,
            variant = items[extra.guild].link,
            state = "A",
            expires = core.platform:serverTime() + 3600,
        }
        core.gearOffers.outbox = core.gearOffers.outbox or {}
        local listings = { listing }
        core.gearOffers.list = function()
            return listings
        end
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
            -- `played` covers every entry of the menu, not one per role.
            for _, row in
                ipairs(played and addon.Upgrade.manualProfiles(member) or View.buildProfiles(member))
            do
                offered[#offered + 1] = row
            end
            if options and options.keys then
                offered = { { key = "auto" } }
                for _, key in ipairs(options.keys) do
                    offered[#offered + 1] = { key = key }
                end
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
                local found, estimates, count, sources =
                    {}, {}, 0, { catalogue = 0, weapon = 0, quest = 0, artisan = 0, guild = 0 }
                for slot, group in pairs(scan.rows.pilot or {}) do
                    for _, option in ipairs(group.verificationOptions or {}) do
                        estimates[slot] = option.comparison
                    end
                    for _, variant in ipairs(group.cache) do
                        local result = variant.comparison
                        if result and result.deltaPartial then
                            estimates[slot] = result
                        end
                        if
                            result
                            and service:currentPersonalResult(result, selection)
                            and addon.Upgrade.isRecommendation(result)
                            and (not selection or Suggestions.manualEstimate(service, result, selection))
                        then
                            found[slot] = true
                            count = count + 1
                            if slot == "MainHandSlot" then
                                sources.weapon = sources.weapon + 1
                            else
                                sources.catalogue = sources.catalogue + 1
                            end
                        end
                    end
                end
                if selection then
                    local _, acquire = Suggestions.manualRows(service, scan.rows, selection)
                    for _, entry in ipairs(acquire) do
                        sources[entry.kind] = sources[entry.kind] + 1
                    end
                else
                    -- The automatic build's own scans of the same sources.
                    local loadout = service:loadout(member)
                    if addon.Upgrade.isRecommendation(service:measure(extra.quest, loadout)) then
                        sources.quest = sources.quest + 1
                    end
                    sources.artisan = #service:offers()
                    local gear
                    for _ = 1, 50 do
                        gear = core.gearOffers:options(gear, core.platform:serverTime())
                        if not gear.worker then
                            break
                        end
                    end
                    for _, option in ipairs(gear.rows or {}) do
                        if option.comparison and addon.Upgrade.isRecommendation(option.comparison) then
                            sources.guild = sources.guild + 1
                        end
                    end
                end
                local entry = { key = row.key, count = count, found = found, sources = sources }
                entry.estimates, entry.pilot = estimates, scan.rows.pilot
                if options then
                    -- The neck candidate measured directly, listed or not.
                    local loadout = service:loadout(member, nil, nil, nil, selection)
                    entry.neck = service:measure(candidates.NeckSlot[1].id, loadout)
                    entry.loadout = loadout
                    entry.selection = selection
                    entry.service = service
                    entry.remote =
                        service:loadout(core.roster.members[artisan.guid], nil, nil, nil, selection)
                    -- The same conversions keep the pass; new ones (a
                    -- level-up read) retire its comparisons.
                    local now = core.platform:time() or 0
                    entry.kept = Suggestions.inventory(service, scan, now, true, selection) == scan
                    service:setRatingFactors(nil, nil)
                    entry.retired = Suggestions.inventory(service, scan, now, true, selection) ~= scan
                end
                results[#results + 1] = entry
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
                    local n = result.sources
                    lines[#lines + 1] = ("%s=%d (catalogue %d, weapon %d, quest %d, artisan %d, guild %d)"):format(
                        result.key,
                        result.count,
                        n.catalogue,
                        n.weapon,
                        n.quest,
                        n.artisan,
                        n.guild
                    )
                    for _, kind in ipairs({ "weapon", "quest", "artisan", "guild" }) do
                        assert(
                            n[kind] >= 1,
                            ("%s %s: missing %s suggestion"):format(names[classID], result.key, kind)
                        )
                    end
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
                    print(names[classID] .. ":\n  " .. table.concat(lines, "\n  "))
                end
            end
        )
    end
    -- An enchant on the worn item leaves its comparison incomplete. The
    -- automatic build lists the gain as "stima parziale"; every profile
    -- chosen by hand, the one of the active build included, must too.
    for _, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        test(names[classID] .. ": every profile chosen by hand lists gains over enchanted gear", function()
            for _, result in ipairs(run(classID, { played = true })) do
                local label = names[classID] .. " " .. result.key
                for _, slot in ipairs({ "NeckSlot", "BackSlot", "ChestSlot", "MainHandSlot" }) do
                    local estimate = assert(result.estimates[slot], label .. ": nothing listed in " .. slot)
                    assert(estimate.deltaPartial and estimate.delta > 0, label .. ": " .. slot)
                    equal(estimate.manualSelection, result.selection)
                end
                assert(result.estimates.Finger0Slot or result.estimates.Finger1Slot, label .. ": ring")
                assert(result.estimates.Trinket0Slot or result.estimates.Trinket1Slot, label .. ": trinket")
            end
        end)
    end
    -- Rating conversions for hand-picked builds (3.1.0): at level 50 the
    -- client's conversion values a rating change for a build chosen by hand
    -- as for the automatic one, so items with ratings are listed estimates.
    local ratingStats = {
        ITEM_MOD_STAMINA_SHORT = 4,
        ITEM_MOD_DODGE_RATING_SHORT = 10,
        ITEM_MOD_HIT_RATING_SHORT = 8,
        ITEM_MOD_CRIT_RATING_SHORT = 10,
        ITEM_MOD_HASTE_RATING_SHORT = 8,
        ITEM_MOD_EXPERTISE_RATING_SHORT = 6,
    }
    local ratingCases = {
        { 11, "model:feralBear", "Bear" },
        { 11, "model:feralCat", "Cat" },
        { 1, "generic:TANK", "Warrior tank" },
        { 2, "generic:TANK", "Paladin tank" },
        { 4, "generic:physical", "Rogue physical" },
    }
    for _, case in ipairs(ratingCases) do
        local classID, key, label = case[1], case[2], case[3]
        test(
            label .. " chosen by hand at level 50 lists items with ratings through the client conversion",
            function()
                local results = run(classID, { stats = ratingStats, keys = { key }, conversions = true })
                for _, result in ipairs(results) do
                    local neck = assert(result.neck, label .. " " .. result.key .. ": neck not measured")
                    assert(
                        not neck.ratingPartial
                            and not neck.capUnknown
                            and not neck.deltaPartial
                            and neck.delta > 0,
                        ("%s %s: rating change left partial"):format(label, result.key)
                    )
                    assert(neck.changes.dodge or neck.changes.hit, label .. ": no rating valued")
                    assert(result.kept and result.retired, label .. ": the pass ignores the conversion state")
                    if result.selection then
                        assert(next(result.loadout.context.ratingFactors), label .. ": no client conversion")
                        assert(result.loadout.context.capState.hit, label .. ": hit cap state missing")
                        assert(Suggestions.manualEstimate(result.service, neck, result.selection))
                        -- Another member is never compared with a build chosen by hand.
                        assert(result.remote == nil)
                    end
                    assert(
                        result.found.NeckSlot and result.found.BackSlot and result.found.ChestSlot,
                        ("%s %s: rating items not listed"):format(label, result.key)
                    )
                end
            end
        )
        -- Without the client's conversions and combat state the level-60
        -- table converts, but the current hit is unknown: capped changes stay partial.
        test(
            label .. " chosen by hand without the client's combat state keeps capped changes partial",
            function()
                local results = run(classID, { stats = ratingStats, keys = { key } })
                local manual = results[2]
                local neck = assert(manual.neck)
                assert(neck.ratingPartial or neck.capUnknown, label .. ": partial mark missing")
                assert(not Suggestions.manualEstimate(manual.service, neck, manual.selection))
                assert(not manual.found.NeckSlot, label .. ": a partial rating estimate was listed")
            end
        )
    end
    -- One defense rating is one defense point at every level (3.2.1 probe:
    -- CR_DEFENSE_SKILL per100 = 100 at level 50). Until the pending in-game
    -- test, tanks keep their sourced per-rating defense weight; with
    -- Upgrade.defensePerPoint set they value the avoidance a point gives.
    -- Either way a defense change is no longer partial below level 60.
    test("Bear and Warrior tank value defense rating below level 60, defense flag off and on", function()
        local Upgrade = addon.Upgrade
        local stats = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 12 }
        local expected = {
            -- Sourced weights: Bear 1.77, Warrior tank 1.0 per rating.
            off = { [11] = 1.77, [1] = 1 },
            -- 0.04% per point of miss, dodge and crit taken at the Bear dodge
            -- weight (2.2 per 1%); the Warrior adds parry and block (16.8
            -- per 1% for miss, dodge, parry and crit taken, 5.6 for block).
            on = { [11] = 0.04 * 2.2 * 3, [1] = 0.04 * (16.8 * 4 + 5.6) },
        }
        local confirmed = Upgrade.defensePerPoint
        for _, flag in ipairs({ "off", "on" }) do
            Upgrade.defensePerPoint = flag == "on" and confirmed or nil
            local ok, err = pcall(function()
                for _, case in ipairs({ { 11, "model:feralBear" }, { 1, "generic:TANK" } }) do
                    local results = run(case[1], { stats = stats, keys = { case[2] }, conversions = true })
                    local manual = results[2]
                    local neck = assert(manual.neck, case[2] .. " " .. flag)
                    assert(not neck.ratingPartial and not neck.deltaPartial, case[2] .. " " .. flag)
                    local weight = expected[flag][case[1]]
                    assert(
                        math.abs(neck.changes.defense.points - 12 * weight) < 1e-6,
                        ("%s %s: defense %s"):format(case[2], flag, tostring(neck.changes.defense.points))
                    )
                    assert(manual.found.NeckSlot, case[2] .. " " .. flag .. ": defense item not listed")
                end
            end)
            Upgrade.defensePerPoint = confirmed
            if not ok then
                error(err, 0)
            end
        end
    end)
end
