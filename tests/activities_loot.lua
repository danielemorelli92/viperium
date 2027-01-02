local addon, World, equal, test = ...
-- What a dungeon gives the character of the advice, also with two talent groups.
local activity = World.activity

test("standalone dungeon loot ranks usable upgrades and refreshes when item data arrives", function()
    local world = World.new()
    local player = world:player("Scout", 1)
    player.level = 37
    local core = world:connect(player)
    local api = core.platform.api
    local drowned = activity("Città sommersa", 35, 42)
    local classic = activity("Caverne dei Lamenti", 17, 26)
    classic.mapID = 43
    api.UnitLevel = function()
        return player.level
    end
    api.C_LFGList = {
        GetAvailableActivities = function()
            return { 31, 32, 33 }
        end,
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetActivityInfoTable = function(id)
            return ({ classic, drowned, activity("Altra spedizione", 36, 39) })[id - 30]
        end,
    }
    api.C_Map = {
        GetAreaInfo = function(id)
            return id == 16550 and "Città sommersa" or nil
        end,
    }
    api.C_QuestLog = {
        GetNumQuestLogEntries = function()
            return 0
        end,
        GetInfo = function() end,
        IsOnQuest = function()
            return false
        end,
    }
    world:step(2)
    local calls = {}
    local cached = false
    local choices = {
        [274598] = {
            contractVersion = 1,
            comparisonMetric = "score",
            slot = "MainHandSlot",
            delta = 9,
            deltaRaw = 9,
            item = { id = 274598, name = "Oggetto 274598" },
        },
        [274603] = { slot = "MainHandSlot", delta = 8 },
        [274599] = { slot = "WristSlot", delta = 4 },
        [274600] = { slot = "WristSlot", delta = -2 },
        [286658] = { slot = "WaistSlot", delta = 15, partial = true },
    }
    core.upgrades.loadout = function()
        return {}
    end
    core.upgrades.measure = function(_, id)
        calls[id] = (calls[id] or 0) + 1
        if id == 286658 and not cached then
            return nil, "upgradeLoading"
        end
        if choices[id] then
            return choices[id], nil, { name = "Oggetto " .. id }
        end
        return nil, "upgradeIneligible", { name = "Oggetto " .. id }
    end
    local function read()
        for _ = 1, 25 do
            world:step(0.5)
            local result, loading = core.activities:snapshot()
            if result and not loading then
                return result
            end
        end
    end
    local result = assert(read())
    equal(#result.dungeons, 2)
    equal(result.dungeons[1].id, 32)
    equal(result.dungeons[2].loot, nil)
    local loot = result.dungeons[1].loot
    equal(loot.pending, true)
    equal(#loot.upgrades, 2)
    equal(loot.upgrades[1].id, 274598)
    equal(loot.upgrades[1].comparisonResult, choices[274598])
    equal(loot.upgrades[2].id, 274599)
    local measured = 0
    for _, count in pairs(calls) do
        equal(count, 1)
        measured = measured + 1
    end
    equal(measured, #addon.DungeonCatalogue.equipment("drownedCity"))

    cached = true
    core.activities:itemChanged(286658)
    equal(core.activities.items[286658], nil)
    local due = core.activities.nextRead
    core.activities:itemChanged(286658)
    core.activities:itemChanged(999999)
    equal(core.activities.nextRead, due)
    world:step(1)
    result = assert(read())
    loot = result.dungeons[1].loot
    equal(loot.pending, nil)
    equal(#loot.upgrades, 3)
    equal(loot.upgrades[1].name, "Oggetto 286658")
    equal(loot.upgrades[1].partial, true)
    world:step(90)
    local reopened, loading = core.activities:snapshot()
    equal(reopened, result)
    equal(loading, false)

    -- Exercise the real loot coroutine, including its second publish boundary.
    -- Force a deterministic timer yield after native-style measurements begin.
    local service = core.upgrades
    local originalMeasure = service.measure
    local timer, measuredInJob, capacity = 0, 0, false
    local offset, revisions = 0, {}
    service.measure = function(self, id, loadout)
        timer, measuredInJob = timer + 3, measuredInJob + 1
        revisions[self.personalRevision or 0] = true
        local comparison, problem, candidate = originalMeasure(self, id, loadout)
        if comparison then
            local canonical = {}
            for key, value in pairs(comparison) do
                canonical[key] = value
            end
            canonical.contractVersion = 1
            canonical.comparisonMetric = capacity and id == 286658 and "capacity" or "score"
            canonical.metric = canonical.comparisonMetric
            canonical.delta = canonical.delta + offset
            canonical.deltaRaw = canonical.delta
            canonical.item = canonical.item or { id = id, name = candidate.name }
            self:stampPersonalResult(canonical, { own = true })
            return canonical, problem, candidate
        end
        return comparison, problem, candidate
    end
    local activities = core.activities
    local function replacement(old)
        api.debugprofilestop = nil
        for _ = 1, 100 do
            world:step(0.5)
            local nextResult, busy = activities:snapshot()
            if nextResult and nextResult ~= old and not busy then
                return nextResult
            end
        end
        error("deferred replacement did not finish")
    end
    local function startLootScan(old)
        timer, measuredInJob, revisions = 0, 0, {}
        api.debugprofilestop = function()
            return timer
        end
        activities:invalidate()
        world:step(1)
        local previous, running = activities:snapshot()
        equal(previous, old)
        assert(running and activities.job)
        for _ = 1, 100 do
            if measuredInJob > 0 then
                break
            end
            world:step(0.5)
        end
        assert(measuredInJob > 0 and activities.job)
        equal(coroutine.status(activities.job), "suspended")
        equal(activities.result, old)
        return activities.job
    end
    local function finishJob(job, old, rejected)
        for _ = 1, 100 do
            if not activities.job then
                break
            end
            equal(activities.job, job)
            world:step(0.5)
            if rejected then
                equal(activities.result, old)
            end
        end
        equal(activities.job, nil)
        if rejected then
            equal(activities.result, old)
            assert(activities.nextRead)
        else
            assert(activities.result ~= old)
        end
        return activities.result
    end
    activities:invalidate()
    result = replacement(result)
    local oldScore = result.dungeons[1].loot.upgrades[1].comparisonResult
    assert(service:currentPersonalResult(oldScore))
    local job = startLootScan(result)
    local oldRevision = service.personalRevision or 0
    assert(revisions[oldRevision])
    service:dirty(true)
    offset = 2
    assert(not service:currentPersonalResult(oldScore))
    finishJob(job, result, true)
    assert(revisions[oldRevision + 1])
    result = replacement(result)
    local newScore = result.dungeons[1].loot.upgrades[1].comparisonResult
    assert(service:currentPersonalResult(newScore))
    equal(newScore.deltaRaw, oldScore.deltaRaw + 2)

    -- An ordinary bag signal does not retire score-only scans or evidence.
    job = startLootScan(result)
    service:bagChanged()
    assert(service:currentPersonalResult(newScore))
    result = finishJob(job, result, false)
    equal(activities.nextRead, nil)

    -- A capacity dependency, even if discovered later in the same scan, does
    -- require the captured bag revision to match at the publish boundary.
    capacity = true
    activities:invalidate()
    result = replacement(result)
    local oldCapacity = result.dungeons[1].loot.upgrades[1].comparisonResult
    local unaffected = result.dungeons[1].loot.upgrades[2].comparisonResult
    equal(oldCapacity.comparisonMetric, "capacity")
    equal(unaffected.comparisonMetric, "score")
    job = startLootScan(result)
    service:bagChanged()
    assert(not service:currentPersonalResult(oldCapacity))
    assert(service:currentPersonalResult(unaffected))
    finishJob(job, result, true)
    result = replacement(result)
    assert(service:currentPersonalResult(result.dungeons[1].loot.upgrades[1].comparisonResult))

    -- Simulate an owner transition before the session reset, without ticking
    -- unrelated services against the deliberately mismatched identity.
    job = startLootScan(result)
    local owner = core.character
    core.character = "other-owner-fixture"
    for _ = 1, 100 do
        if not activities.job then
            break
        end
        equal(activities.job, job)
        world.now = world.now + 0.5
        activities:continueScan(core.platform:time())
        equal(activities.result, result)
    end
    equal(activities.job, nil)
    assert(activities.nextRead)
    core.character = owner
    result = replacement(result)
    assert(service:currentPersonalResult(result.dungeons[1].loot.upgrades[1].comparisonResult))

    local catalogue = addon.DungeonCatalogue
    local keys = catalogue.forActivities(core.platform, {
        { id = 31, name = "Nome locale", mapID = 43 },
        { id = 32, name = "The Drowned City" },
        { id = 33, name = "The Drowned City outskirts" },
    })
    equal(#catalogue.sources(keys[31], 6447), 1)
    equal(catalogue.sources(keys[31], 6447)[1].id, 3653)
    equal(catalogue.sources(keys[32], 274598)[1].id, 258905)
    equal(keys[33], nil)
    local downs =
        catalogue.forActivities(core.platform, { { id = 42, name = "Razorfen Downs", mapID = 129 } })
    equal(downs[42], "razorfenDowns")
    local drops = {}
    for _, id in ipairs(catalogue.drops(downs[42])) do
        equal(drops[id], nil)
        drops[id] = true
    end
    equal(drops[274385], true)
    equal(drops[10776], true)
end)

test("expedition loot lists partial gains, the companion role and the profile chosen by hand", function()
    local world = World.new()
    local player = world:player("Looter", 1)
    local core = world:connect(player)
    local Loot = addon.DungeonLoot
    local member = { guid = core.character, classID = 11, level = 50 }
    local selection = { owner = member.guid, classID = 11, key = "model:feralBear", name = "Orso" }
    local service = {
        chosenProfile = nil,
        loadoutOwned = function(_, _, mode, _, _, chosen)
            return {
                mode = chosen and "chosen" or mode,
                equipment = {},
                context = { scale = mode or "feralCat" },
            }
        end,
        measure = function(_, id, loadout)
            equal(loadout.mode, "chosen")
            return { delta = id, slot = "LegsSlot", gainPercent = id }, nil, { name = "Item " .. id }
        end,
    }
    local function result(slot, delta, extra)
        local row =
            { contractVersion = 1, slot = slot, delta = delta, gainPercent = delta, item = {}, equipped = {} }
        for key, value in pairs(extra or {}) do
            row[key] = value
        end
        return row
    end
    local loot = {
        [1] = result("LegsSlot", 3),
        [2] = result("NeckSlot", 5, { deltaPartial = true, partial = true }),
        [3] = result("HeadSlot", -2, { item = { bear = 4 } }),
        [4] = result("HeadSlot", -2, { item = { bear = -1 } }),
        [5] = result("BackSlot", 6, { deltaPartial = true, armorConditional = true, item = { bear = -1 } }),
        [6] = result("LegsSlot", 2),
        [7] = result("LegsSlot", 1),
    }
    local function measure(id)
        if id == 8 then
            return nil, nil, "upgradeLoading"
        end
        return loot[id], "Item " .. id
    end
    local compare, positive = addon.Upgrade.compare, addon.UpgradeSuggestions.positive
    addon.Upgrade.compare = function(item, _, context)
        equal(context.scale, "TANK")
        return { slot = "HeadSlot", delta = item.bear or 0, gainPercent = item.bear }
    end
    addon.UpgradeSuggestions.positive = function(_, _, chosen)
        return chosen == selection
    end
    local builds = Loot.builds(service, member)
    equal(builds.label, addon.L.upgradeRoleDruid.physical)
    equal(builds.other.label, addon.L.upgradeRoleDruid.TANK)
    local rows, pending = Loot.useful({ 1, 2, 3, 4, 5, 6, 7, 8 }, service, builds, measure, function() end)
    equal(pending, true)
    local seen = {}
    for _, row in ipairs(rows) do
        seen[#seen + 1] = row.id .. row.kind
    end
    -- Sure gains first (two per slot), then the estimate, then the Bear's.
    equal(table.concat(seen, " "), "1gain 6gain 2estimate 3role")
    equal(rows[4].role, addon.L.upgradeRoleDruid.TANK)
    -- The profile chosen in Per me replaces the active build.
    service.chosenProfile = selection
    builds = Loot.builds(service, member)
    equal(builds.label, "Orso")
    equal(builds.other, nil)
    rows = Loot.useful({ 9 }, service, builds, measure, function() end)
    equal(rows[1].kind, "gain")
    -- A profile chosen on another character does not count.
    selection.owner = "other"
    equal(Loot.builds(service, member).selection, nil)
    addon.Upgrade.compare, addon.UpgradeSuggestions.positive = compare, positive
end)

-- A Druid with two talent groups: Feral in play, `second` in the other. The
-- trees are the three groups of the talent window.
local function dualDruid(second, options)
    options = options or {}
    local world = World.new()
    local player = world:player("Dual", 1)
    player.classID, player.combatRole, player.primaryStat, player.talentGroup = 11, "DAMAGER", 2, 1
    local function config(spell, group, inactive)
        return {
            nodeIDs = { 10, 20 },
            nodes = {
                [10] = {
                    ID = 10,
                    activeRank = inactive and 0 or 5,
                    ranksPurchased = 5,
                    activeEntry = not inactive and { entryID = spell } or nil,
                    entryIDsWithCommittedRanks = { spell },
                    groupIDs = { group, 900 },
                },
                [20] = { ID = 20, activeRank = 0, ranksPurchased = 0, groupIDs = { 71 } },
            },
        }
    end
    player.talentConfigs = { config(16929, 72), config(second.spell, second.group, true) }
    local api = world:api(player)
    local specs = api.C_SpecializationInfo
    local rows = { { "Balance", "DAMAGER", 4 }, { "Feral", "DAMAGER", 2 }, { "Restoration", "HEALER", 4 } }
    api.GetNumSpecGroups = function()
        return options.groups or 2
    end
    -- A client that ignores the talent group answers for the active build.
    specs.GetSpecialization = function(_, _, group)
        return group == 2 and options.native or 2
    end
    specs.GetSpecializationInfo = function(index)
        local row = rows[index]
        return 100 + index, row[1], nil, nil, row[2], row[3]
    end
    api.C_Traits.GetGroupDisplayInfoByTreeID = not options.noTrees
            and function()
                return {
                    { groupID = 73, orderIndex = 3 },
                    { groupID = 71, orderIndex = 1 },
                    { groupID = 72, orderIndex = 2 },
                }
            end
        or nil
    return addon.Platform.new(api), player, api
end

test("the second talent group is read with the role of its own tree", function()
    local read = addon.ProfileReader.otherBuild
    local platform = dualDruid({ spell = 17003, group = 73 })
    local other = assert(read(platform, 42, { skills = { [54] = { rank = 1 } } }))
    equal(other.buildStatus, "committed")
    equal(other.talents.group, 2)
    equal(other.talents.values[1].spellID, 17003)
    equal(other.talents.values[1].rank, 5)
    equal(other.combat.role, "HEALER")
    equal(other.combat.name, "Restoration")
    equal(other.combat.skills[54].rank, 1)
    local function refused(expected, second, options, change)
        local client, owner = dualDruid(second or { spell = 17003, group = 73 }, options)
        if change then
            change(owner)
        end
        local build, reason = read(client, 42)
        equal(build, nil)
        equal(reason, expected)
    end
    refused("single", nil, { groups = 1 })
    -- Without tree data an answer equal to the active one proves nothing.
    refused("unknown-specialization", nil, { noTrees = true })
    refused("staged", nil, nil, function(owner)
        owner.talentConfigs[2].staged = true
    end)
    refused("empty", nil, nil, function(owner)
        owner.talentConfigs[2].nodes[10].ranksPurchased = 0
    end)
    platform = dualDruid({ spell = 17003, group = 73 }, { noTrees = true, native = 3 })
    equal(assert(read(platform, 42)).combat.role, "HEALER")
    -- Two Feral groups.
    platform = dualDruid({ spell = 16929, group = 72 })
    equal(assert(read(platform, 42)).combat.name, "Feral")
end)

test("loot is valued for both builds of a dual specialization", function()
    local Loot = addon.DungeonLoot
    local member = { guid = "own", classID = 11, level = 50 }
    local second = { combat = { name = "Restoration" } }
    local profiles = {
        buildSnapshot = { combat = { name = "Feral" } },
        otherBuild = second,
        memberProfile = function() end,
    }
    local values = {
        [1] = { cat = 3 },
        [2] = { heal = 5 },
        [3] = { cat = 2, heal = 6 },
        [4] = { cat = -1, heal = -1 },
        [5] = { heal = 4, partial = true },
    }
    local scale = "HEALER"
    local service = {
        core = { profiles = profiles },
        chosenProfile = { owner = "own", classID = 11, key = "model:feralBear", name = "Orso" },
        loadoutOwned = function(_, _, mode, _, _, selection, build)
            equal(selection, nil)
            return { equipment = {}, context = { scale = mode or build and scale or "feralCat" } }
        end,
        measure = function(_, id, loadout)
            local value = values[id]
            local delta = value[loadout.context.scale == "feralCat" and "cat" or "heal"] or -1
            return {
                contractVersion = 1,
                slot = "Slot" .. id,
                delta = delta,
                gainPercent = delta,
                partial = value.partial,
                deltaPartial = value.partial,
                item = {},
                equipped = {},
            },
                nil,
                { name = "Item " .. id }
        end,
    }
    local builds = Loot.builds(service, member)
    equal(Loot.caption(builds), "Cat e Healer")
    equal(builds.other, nil)
    equal(builds.selection, nil)
    local steps = 0
    local rows = Loot.useful({ 1, 2, 3, 4, 5 }, service, builds, function(id)
        return service:measure(id, builds.active), "Item " .. id
    end, function()
        steps = steps + 1
    end)
    equal(steps, 5)
    local seen = {}
    for _, row in ipairs(rows) do
        seen[#seen + 1] = row.id .. " " .. Loot.note(row, true)
    end
    equal(table.concat(seen, ", "), "2 Healer, 1 Cat, 3 Cat e Healer, 5 Healer")
    -- Good for both: the number is that of the build in play, as in Equipaggiamento.
    equal(rows[3].percent, 2)
    equal(rows[3].builds[2].percent, 6)
    equal(Loot.note(rows[2], false), nil)
    -- Two groups valued alike: the Bear stays a companion role.
    scale, second.combat.name = "feralCat", "Feral"
    service.chosenProfile = nil
    builds = Loot.builds(service, member)
    equal(builds.second, nil)
    equal(builds.other.label, addon.L.upgradeRoleDruid.TANK)
    equal(Loot.caption(builds), "Cat")
    -- Two damage trees of one class are told apart by name.
    member.classID, second.combat.name, profiles.buildSnapshot.combat.name = 1, "Fury", "Arms"
    scale = "physical"
    service.loadoutOwned = function()
        return { equipment = {}, context = { scale = "physical" } }
    end
    equal(Loot.caption(Loot.builds(service, member)), "Arms e Fury")
end)

test("a character with two builds compares with both loadouts and drops the second on a change", function()
    local _, source, api = dualDruid({ spell = 17003, group = 73 })
    local world = World.new()
    local player = world:player("Dual", 1)
    for key, value in pairs({ classID = 11, combatRole = "DAMAGER", primaryStat = 2, talentGroup = 1 }) do
        player[key] = value
    end
    player.talentConfigs, player.equipment = source.talentConfigs, {}
    local core = world:connect(player)
    local own = core.platform.api
    own.GetNumSpecGroups = api.GetNumSpecGroups
    own.C_SpecializationInfo.GetSpecialization = api.C_SpecializationInfo.GetSpecialization
    own.C_SpecializationInfo.GetSpecializationInfo = api.C_SpecializationInfo.GetSpecializationInfo
    own.C_Traits.GetGroupDisplayInfoByTreeID = api.C_Traits.GetGroupDisplayInfoByTreeID
    core.profiles:markProfileDirty("talents")
    world:step(1)
    local member = core.roster.members[core.character]
    local builds = addon.DungeonLoot.builds(core.upgrades, member)
    equal(addon.DungeonLoot.caption(builds), "Cat e Healer")
    equal(builds.active.context.scale, "feralCat")
    equal(builds.second.loadout.context.scale, "HEALER")
    equal(builds.second.loadout.context.buildIdentity.group, 2)
    equal(addon.UpgradeView.secondBuildLabel(core), "Healer")
    -- Quest rewards, Per me and the guild offers take the better build.
    local service = core.upgrades
    local both = service:loadoutBoth(member)
    equal(both.activeLabel, "Cat")
    local original, gains = service.measure, { cat = -1, heal = 4 }
    service.measure = function(_, _, loadout)
        local delta = loadout == both and gains.cat or gains.heal
        return { delta = delta }, nil, { name = "Item" }
    end
    local note = addon.ComparisonPresentation.buildNote
    local result = service:measureBoth(1, both)
    equal(result.delta, 4)
    equal(note(result), "Healer")
    gains.cat = 1
    result = service:measureBoth(1, both)
    equal(result.delta, 1)
    equal(note(result), "Cat e Healer")
    gains.heal = -2
    equal(note((service:measureBoth(1, both))), "Cat")
    gains.cat = -3
    result = service:measureBoth(1, both)
    equal(result.delta, -3)
    equal(note(result), nil)
    service.measure = original
    core.profiles:markProfileDirty("talents")
    equal(core.profiles.otherBuild, nil)
    equal(addon.DungeonLoot.builds(core.upgrades, member).second, nil)
end)
