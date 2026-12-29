-- Standalone: lua tests/upgrade_loading.lua [--measure] (run by scripts/check.sh).
--
-- The real addon as the level-49 Feral Druid of tests/druid_world.lua, whose
-- client knows only the worn items yet. Opens Progressione › Equipaggiamento ›
-- Per me and follows the page frame by frame.
--
-- Checks the loading behaviour (one loading phase, then a list that is only
-- updated in place) and the dungeon candidate pool (level-appropriate
-- dungeons of the whole catalogue, named in the "Per fonte" groups).
-- --measure prints the counts instead of failing.
local measure = arg and arg[1] == "--measure"
local Game = assert(loadfile("tests/game.lua"))()
local addon, World = Game.library()
local Data = addon.DungeonData

-- The inventory scans that the page starts and the work of each slice.
local scans, slices, longest = 0, 0, 0
local function countScans(game)
    local Suggestions = game.runtime.UpgradeSuggestions
    local inventory = Suggestions.inventory
    Suggestions.inventory = function(service, scan, ...)
        local before = game.clock()
        local result = inventory(service, scan, ...)
        if result ~= scan and result and result.worker then
            scans = scans + 1
            if os.getenv("DEBUG_LOADING") then
                print(
                    ("scan %d at %.1f passes=%s retries=%s prev=%s bags=%s loadout=%s rev=%s"):format(
                        scans,
                        game.world.now,
                        tostring(result.passes),
                        tostring(result.retries),
                        tostring(scan ~= nil),
                        tostring(scan and scan.bagRevision == result.bagRevision),
                        tostring(scan and scan.loadout == result.loadout),
                        tostring(scan and scan.revision == result.revision)
                    )
                )
            end
        end
        if result and result.worker or result ~= scan then
            slices = slices + 1
        end
        longest = math.max(longest, game.clock() - before)
        return result
    end
end

local Druid = assert(loadfile("tests/druid_world.lua"))()
local game = Druid.start(Game, addon, World, { loaded = countScans })
local client, player, runtime, ui = game.client, game.player, game.runtime, game.ui
local core, fire, frame, stats = game.core, game.fire, game.frame, game.stats
-- This test follows a first open from scratch: the login preload, which
-- would have read Per me before the open, is stopped at once (it has its
-- own test, tests/login_preload.lua).
core.preload:finish("test")
game.tick(5)
assert(core:ready(), "the fixture guild did not become ready: " .. tostring(core.reason))

-- Open Per me and follow it -------------------------------------------------------------

ui:show()
ui:navigate("upgrades")
client.settle()
local view = assert(ui.upgrades, "no Equipaggiamento view")

-- The list the player sees: loading (card or empty list with the reading
-- caption) or rows.
local function listPages()
    return view.snapshotPages
        or view.personalProjection and view:personalPilotPages(view.personalProjection)
        or {}
end
local function shownRows()
    local count = 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            if not entry.section then
                count = count + 1
            end
        end
    end
    return count
end
local function loading()
    if view.initial then
        return true
    end
    if shownRows() > 0 then
        return false
    end
    local inventory = view.inventory
    return (view.pending or 0) > 0
        or core.profiles.buildTransition ~= nil
        or not inventory
        or inventory.worker ~= nil
end

local phases, state, firstList, settledAt = {}, nil, nil, nil
local timeline, lastCount = {}, nil
local sinceOpen = 0
local function observe()
    local count = shownRows()
    if count ~= lastCount then
        timeline[#timeline + 1] = ("%d@%.1f"):format(count, sinceOpen)
        lastCount = count
    end
    local current = loading() and "loading" or "list"
    if current ~= state then
        phases[#phases + 1] = ("%s@%.1f"):format(current, sinceOpen)
        state = current
        if current == "list" and not firstList then
            firstList = sinceOpen
        end
    end
end
local cycles = 0
for _ = 1, 900 do
    frame()
    sinceOpen = sinceOpen + 0.1
    local before = state
    observe()
    if before == "list" and state == "loading" then
        cycles = cycles + 1
    end
    if os.getenv("DEBUG_LOADING") and math.floor(sinceOpen * 10 + 0.5) % 20 == 0 then
        local inv = view.inventory
        print(
            ("t=%.1f worker=%s pending=%s retry=%s offersRetry=%s passes=%s"):format(
                sinceOpen,
                tostring(inv and inv.worker ~= nil),
                tostring(inv and inv.rows and inv.rows.pending),
                tostring(inv and inv.retry),
                tostring(view.personalOffersRetry),
                tostring(inv and inv.passes)
            )
        )
    end
    if not settledAt and state == "list" and (view.pending or 0) == 0 and not next(game.arriving) then
        settledAt = sinceOpen
    end
end

-- The dungeons named in the Per fonte groups of the final list.
local dungeons, rows = {}, 0
for _, page in ipairs(listPages()) do
    for _, entry in ipairs(page) do
        if not entry.section then
            rows = rows + 1
            local seen = {}
            for _, route in ipairs(entry.pilotSources or {}) do
                if route.kind == "dungeon" and route.data and route.data.dungeon then
                    seen[route.data.dungeon] = true
                end
            end
            local source = entry.source
            if type(source) == "table" and type(source.dungeonKey) == "string" then
                seen[source.dungeonKey] = true
            end
            for key in pairs(seen) do
                dungeons[key] = (dungeons[key] or 0) + 1
            end
        end
    end
end
local names = {}
for key, count in pairs(dungeons) do
    names[#names + 1] = ("%s=%d"):format(key, count)
end
table.sort(names)

-- The Per fonte group captions of the final list.
local captions = {}
for _, page in ipairs(view:sourcePages(listPages())) do
    for _, entry in ipairs(page) do
        if entry.group then
            captions[entry.group.caption] = true
        end
    end
end

-- The candidate pool of the ten Per me slots and the dungeons it covers.
local reader = runtime.RewardEquipmentReader
local pool, poolDungeons, poolIDs = 0, {}, {}
local function count(candidates)
    for _, candidate in ipairs(candidates or {}) do
        if not poolIDs[candidate.id] then
            poolIDs[candidate.id] = true
            pool = pool + 1
        end
        for _, source in ipairs(candidate.sources or {}) do
            if source.dungeon then
                poolDungeons[source.dungeon] = true
            end
        end
    end
end
count((reader.neckCandidates(core, true)))
count(reader.headCandidates(core, true))
count((reader.shoulderCandidates(core, true, true)))
for _, slot in ipairs({
    "HandsSlot",
    "BackSlot",
    "WristSlot",
    "ChestSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
}) do
    local _, _, _, candidates = reader.catalogueCandidate(slot, true, core)
    count(candidates)
end
local armorPool = pool
-- Rings, trinkets and weapons: the pool the class may wear; the scan then
-- leaves out the weapon kinds not trained.
local swords, weapons = 0, 0
for _, slot in ipairs({
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}) do
    local _, _, _, candidates = reader.catalogueCandidate(slot, true, core)
    for _, candidate in ipairs(candidates or {}) do
        local item = game.describe(candidate.id)
        if not poolIDs[candidate.id] and item and item.class == 2 then
            weapons = weapons + 1
            swords = swords + ((item.subclass == 7 or item.subclass == 8) and 1 or 0)
        end
    end
    count(candidates)
end
-- The weapons of the final list, by kind.
local suggestedWeapons, suggestedSwords, jewels = 0, 0, 0
for _, page in ipairs(listPages()) do
    for _, entry in ipairs(page) do
        local result = not entry.section and (entry.comparisonResult or entry.comparison)
        local item = result and result.item and game.describe(result.item.id)
        if item and item.class == 2 then
            suggestedWeapons = suggestedWeapons + 1
            suggestedSwords = suggestedSwords + ((item.subclass == 7 or item.subclass == 8) and 1 or 0)
        elseif item and (item.slot == "INVTYPE_FINGER" or item.slot == "INVTYPE_TRINKET") then
            jewels = jewels + 1
        end
    end
end
local poolNames = {}
for key in pairs(poolDungeons) do
    poolNames[#poolNames + 1] = key
end
table.sort(poolNames)

local report = {
    ("scans=%d slices=%d longestSlice=%.1fms cycles=%d phases=%s"):format(
        scans,
        slices,
        longest,
        cycles,
        table.concat(phases, ",")
    ),
    ("firstList=%s settled=%s requests=%d arrivals=%d rows=%d"):format(
        tostring(firstList),
        tostring(settledAt),
        stats.requests,
        stats.arrivals,
        rows
    ),
    "dungeons: " .. table.concat(names, " "),
    "rows over time: " .. table.concat(timeline, ","),
    ("pool=%d candidates (%d armor slots, %d rings/trinkets/weapons) over %d dungeons: %s"):format(
        pool,
        armorPool,
        pool - armorPool,
        #poolNames,
        table.concat(poolNames, " ")
    ),
    ("weapons in pool=%d swords=%d | suggested weapons=%d swords=%d rings/trinkets=%d"):format(
        weapons,
        swords,
        suggestedWeapons,
        suggestedSwords,
        jewels
    ),
}
if os.getenv("DEBUG_LOADING") then
    local inv = view.inventory
    print("inventory rows", inv and inv.rows and #inv.rows, inv and inv.rows and inv.rows.pending)
    local loadout = core.upgrades:loadout(core.roster.members[core.character])
    print("loadout", loadout and loadout.context and loadout.context.buildStatus, loadout and loadout.pending)
    for slot, group in pairs(inv and inv.rows and inv.rows.pilot or {}) do
        print(slot, group.state, #group.cache, group.equipped and group.equipped.name)
    end
    local proj = view.personalProjection
    print("proj", proj and #proj.owned, proj and #proj.acquire)
    print("profile", core.profiles.buildSnapshot, core.profiles.buildTransition)
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local keys = {}
            for k in pairs(entry) do
                keys[#keys + 1] = k
            end
            print(entry.section or "row", table.concat(keys, ","))
        end
    end
end
local function check(condition, message)
    if not condition then
        error("upgrade_loading: " .. message .. "\n" .. table.concat(report, "\n"), 0)
    end
end
-- One loading phase, then a list that is only updated in place.
check(cycles == 0, "the list went back to loading")
check(
    #phases == 2 and phases[1]:match("^loading") and phases[2]:match("^list"),
    "more than one loading phase"
)
check(firstList and firstList <= 3, "the first list took longer than three seconds")
check(settledAt and settledAt <= 10, "the list did not settle within ten seconds")
-- Arrivals and skill-ups never restart a pass for nothing: a bounded number
-- of passes over 90 seconds of constant arrivals and nine skill-ups.
check(scans <= 15, "too many scan passes: " .. scans)
check(longest <= 8, "a slice took longer than 8 ms")
-- The pool covers the dungeons of the level, not only the old reviewed list,
-- and the Per fonte groups name each dungeon of the list.
check(pool >= 100, "the dungeon candidate pool is too small: " .. pool)
for _, key in ipairs({ "maraudon", "zulfarrak", "sunkenTemple", "uldaman" }) do
    check(poolDungeons[key], "no candidate from " .. key)
end
for _, key in ipairs({ "hyjalSummit", "onyxiasLair", "barrowDeeps", "stratholme", "ragefireChasm" }) do
    check(not poolDungeons[key], "a candidate from " .. key .. " at level 49")
end
check(rows >= 10, "too few suggestions: " .. rows)
-- Rings, trinkets and weapons are in the pool; the druid never gets a sword.
check(pool - armorPool >= 20, "no ring, trinket or weapon candidates")
check(weapons > 0 and swords == 0, "a sword in the druid pool")
check(suggestedWeapons > 0 and suggestedSwords == 0, "no staff or mace suggested, or a sword")
check(jewels > 0, "no ring or trinket suggested")
local listed = 0
for key in pairs(dungeons) do
    listed = listed + 1
    check(Data.instances[key].level[2] >= 37 and not Data.instances[key].raid, "suggestion from " .. key)
    check(captions[Data.instances[key].names[1]], "no Per fonte group named " .. Data.instances[key].names[1])
end
check(listed >= 3 and dungeons.maraudon and dungeons.sunkenTemple, "suggestions from too few dungeons")

-- Switch to the profiles chosen by hand and back -------------------------------------------
--
-- A profile chosen by hand scores the same catalogue, weapons included, and
-- the same other sources (journal quest rewards, artisan offers, guild
-- listings): switching shows at most one short loading phase, never goes
-- back to loading, reads no item again and compares again only for a
-- profile not seen before. The activity scan keeps its own schedule in
-- every profile; its comparisons are reported apart.
local Reader = runtime.UpgradeReader
local itemReads, compares, arrival = 0, 0, false
do
    -- An arrival event checks the item it names; only the scan's reads count.
    local changed = core.upgrades.itemChanged
    core.upgrades.itemChanged = function(...)
        arrival = true
        local ok, err = pcall(changed, ...)
        arrival = false
        assert(ok, err)
    end
    local read = Reader.item
    Reader.item = function(...)
        if not arrival then
            itemReads = itemReads + 1
        end
        return read(...)
    end
    local compare = runtime.Upgrade.compare
    runtime.Upgrade.compare = function(...)
        compares = compares + 1
        return compare(...)
    end
end
-- The comparisons the Per me scan makes (its memo misses), apart from those
-- of the activity scan and of the item detail.
local scanCompares = 0
do
    local measureItem = core.upgrades.measure
    core.upgrades.measure = function(self, ...)
        if self.inventoryMemo then
            scanCompares = scanCompares + 1
        end
        return measureItem(self, ...)
    end
end
local member = core.roster.members[core.character]
local profilesByKey = {}
for _, row in ipairs(view.buildProfiles(member)) do
    profilesByKey[row.key] = row
end
-- The rows of the list by source kind (catalogue groups count as "catalogue").
local function sourceCounts()
    local counts = {}
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            if not entry.section and not entry.heading then
                local kind = entry.pilotSources and "catalogue" or entry.kind or "other"
                counts[kind] = (counts[kind] or 0) + 1
            end
        end
    end
    local parts = {}
    for kind, n in pairs(counts) do
        parts[#parts + 1] = kind .. "=" .. n
    end
    table.sort(parts)
    return table.concat(parts, " "), counts
end
local function switch(key)
    local before = {
        reads = itemReads,
        compares = compares,
        scanCompares = scanCompares,
        scans = scans,
        requests = stats.requests,
    }
    if key then
        view:selectPersonalProfile(assert(profilesByKey[key], "no profile " .. key))
    else
        view:selectPersonalProfile(nil)
    end
    client.settle()
    state, phases, sinceOpen, firstList, lastCount, timeline = nil, {}, 0, nil, nil, {}
    local switchCycles = 0
    for _ = 1, 150 do
        frame()
        sinceOpen = sinceOpen + 0.1
        local previous = state
        observe()
        if previous == "list" and state == "loading" then
            switchCycles = switchCycles + 1
        end
    end
    local result = {
        key = key or "auto",
        rows = shownRows(),
        reads = itemReads - before.reads,
        compares = compares - before.compares,
        scanCompares = scanCompares - before.scanCompares,
        scans = scans - before.scans,
        requests = stats.requests - before.requests,
        cycles = switchCycles,
        phases = table.concat(phases, ","),
        phaseCount = #phases,
        firstList = firstList,
        selection = view.manualSelection,
    }
    local sources, counts = sourceCounts()
    result.sources, result.weapons = counts, 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local result_ = not entry.section and (entry.comparisonResult or entry.comparison)
            local slot = result_ and result_.slot
            if slot == "MainHandSlot" or slot == "SecondaryHandSlot" or slot == "RangedSlot" then
                result.weapons = result.weapons + 1
            end
        end
    end
    report[#report + 1] = ("switch %s: rows=%d (%s, weapons %d) reads=%d compares=%d (scan %d) scans=%d requests=%d cycles=%d phases=%s"):format(
        result.key,
        result.rows,
        sources,
        result.weapons,
        result.reads,
        result.compares,
        result.scanCompares,
        result.scans,
        result.requests,
        result.cycles,
        result.phases
    )
    return result
end
local bear = switch("model:feralBear")
local cat = switch("model:feralCat")
local bearAgain = switch("model:feralBear")
local automatic = switch(nil)

-- Skill-ups, an equipment change and a bag update ----------------------------------------
--
-- While levelling the client fires SKILL_LINES_CHANGED at every weapon,
-- defense or profession skill-up, PLAYER_EQUIPMENT_CHANGED when a piece is
-- swapped and BAG_UPDATE_DELAYED at every loot. None of them may take the
-- list back to loading or empty it, and the partial and estimate rows stay
-- until a fresher result replaces them. Each event reports the item reads and
-- comparisons it cost.
local Presentation = runtime.ComparisonPresentation
local function partialMemo()
    local kept = 0
    for _, entry in pairs(view.inventory and view.inventory.memo or {}) do
        kept = kept + (entry.partial and 1 or 0)
    end
    return kept
end
local function partialRows()
    local partial = 0
    for _, page in ipairs(listPages()) do
        for _, entry in ipairs(page) do
            local result = not entry.section and (entry.comparisonResult or entry.comparison)
            if result and (entry.estimate or Presentation.isPartial(result)) then
                partial = partial + 1
            end
        end
    end
    return partial
end
local function event(name, act, seconds)
    local before = { reads = itemReads, compares = compares, scans = scans, scanCompares = scanCompares }
    local rowsBefore, partialBefore, memoBefore = shownRows(), partialRows(), partialMemo()
    act()
    client.settle()
    local wentLoading, minRows, minPartial = false, shownRows(), partialRows()
    for _ = 1, math.floor((seconds or 6) * 10 + 0.5) do
        frame()
        if loading() then
            wentLoading = true
        end
        minRows = math.min(minRows, shownRows())
        minPartial = math.min(minPartial, partialRows())
    end
    local result = {
        name = name,
        loading = wentLoading,
        rowsBefore = rowsBefore,
        rowsAfter = shownRows(),
        minRows = minRows,
        partialBefore = partialBefore,
        partialAfter = partialRows(),
        minPartial = minPartial,
        reads = itemReads - before.reads,
        compares = compares - before.compares,
        scanCompares = scanCompares - before.scanCompares,
        partialMemo = memoBefore,
        scans = scans - before.scans,
    }
    report[#report + 1] = ("event %s: loading=%s rows=%d>%d (min %d) partial=%d>%d (min %d) reads=%d compares=%d (scan %d, partial memo %d) scans=%d"):format(
        name,
        tostring(wentLoading),
        rowsBefore,
        result.rowsAfter,
        minRows,
        partialBefore,
        result.partialAfter,
        minPartial,
        result.reads,
        result.compares,
        result.scanCompares,
        result.partialMemo,
        result.scans
    )
    return result
end
-- Weapon skill-up: Staves 245 -> 246 of 250.
local staves = player.weaponSkills[136]
staves.maxRank = 250
local weaponSkill = event("weapon skill", function()
    staves.rank = staves.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
-- Defense skill-up: not a weapon skill, the trained skills stay the same.
local defense = event("defense", function()
    fire("SKILL_LINES_CHANGED")
end)
-- Skinning 277 -> 278: the profession rows are read again.
local skinning = player.professions[9]
local profession = event("profession", function()
    skinning.rank = skinning.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
-- A worn piece swapped for another of the same level.
local slotIndex
for index, slot in ipairs(runtime.Profile.slots) do
    if slot == "WristSlot" then
        slotIndex = index
    end
end
local equipment = event("equipment", function()
    player.equipment.WristSlot = {
        id = Druid.otherBracers,
        link = World.itemLink(Druid.otherBracers, "Worn " .. Druid.otherBracers),
    }
    fire("PLAYER_EQUIPMENT_CHANGED", slotIndex, true)
end, 8)
-- A loot: the bags change, the worn gear does not.
local bag = event("bag update", function()
    fire("BAG_UPDATE_DELAYED")
end)
-- A talent event that changes nothing (the client fires it at a level-up or
-- when the talent pane opens): the build is read again, the list stays.
local talent = event("talent", function()
    fire("PLAYER_TALENT_UPDATE")
end, 8)
local sequence = { weaponSkill, defense, profession, equipment, bag, talent }
-- The same events on a profile chosen by hand: its list, with weapons and
-- the other sources, stays in place too.
local bearLast = switch("model:feralBear")
local manualSkill = event("manual weapon skill", function()
    staves.rank = staves.rank + 1
    fire("SKILL_LINES_CHANGED")
end)
local manualBag = event("manual bag update", function()
    fire("BAG_UPDATE_DELAYED")
end)
local manualTalent = event("manual talent", function()
    fire("PLAYER_TALENT_UPDATE")
end, 8)
if measure then
    print(table.concat(report, "\n"))
    os.exit(0)
end
for _, result in ipairs({ bear, cat, bearAgain, automatic }) do
    check(result.cycles == 0, result.key .. ": the list went back to loading after the switch")
    check(result.phaseCount <= 2 and result.phases:match("list@[%d.]+$"), result.key .. ": loading phases")
    check(result.firstList and result.firstList <= 2, result.key .. ": the list took over two seconds")
    -- Another build looks at a few other world items (WorldGear): only those
    -- are read, once. Coming back to a build reads nothing.
    local fresh = result == bear and 12 or 0
    check(result.reads <= fresh and result.requests <= fresh, result.key .. ": items read again")
    check(result.scans <= 3, result.key .. ": too many scan passes")
end
check(bear.selection and bear.selection == bearAgain.selection, "the Bear selection was not kept")
check(bear.rows >= 5 and cat.rows >= 5, "too few suggestions for a profile chosen by hand")
-- Back on a profile already seen, its list shows at once and its final
-- comparisons are reused (the automatic build still remakes the partial ones).
check(bearAgain.scanCompares == 0, "comparisons made again for a profile already seen")
check(automatic.scanCompares == 0, "comparisons made again back on the automatic build")
-- Weapons are suggested for the profiles chosen by hand too.
check(bear.weapons > 0 and cat.weapons > 0, "no weapon suggested for a profile chosen by hand")
check(bearAgain.phaseCount == 1 and automatic.phaseCount == 1, "loading again for a profile already seen")
check(automatic.rows == rows, "the automatic list changed after the switches")
for _, result in ipairs(sequence) do
    check(not result.loading, result.name .. ": the list went back to loading")
    check(result.minRows > 0, result.name .. ": the list was emptied")
    check(
        result.minPartial >= math.min(result.partialBefore, result.partialAfter),
        result.name .. ": partial rows dropped"
    )
end
-- Skill-ups change nothing the comparisons use: no item is read, the Per me
-- scan does not start again and compares nothing (the activity scan makes
-- its own pass for the profession ranks).
for _, result in ipairs({ weaponSkill, defense, profession }) do
    check(result.reads == 0 and result.scans == 0, result.name .. ": items read or the scan restarted")
    check(result.scanCompares == 0, result.name .. ": comparisons made again")
    check(result.minRows == result.rowsBefore, result.name .. ": rows disappeared")
    check(result.rowsAfter == result.rowsBefore, result.name .. ": the list changed")
end
-- A loot keeps the gear: no item is read and only the partial comparisons,
-- which a bag change may complete, are made again.
check(bag.reads == 0, "bag update: items read again")
check(bag.scanCompares <= bag.partialMemo, "bag update: final comparisons made again")
check(bag.minRows == bag.rowsBefore, "bag update: rows disappeared")
check(bag.rowsAfter == bag.rowsBefore, "bag update: the list changed")
-- On a profile chosen by hand: no loading, no emptied list, the skill-up and
-- the loot read no item and keep the rows.
-- The few world items only this build looks at are read again after the
-- talent event; the client has them, so nothing is asked of the server.
check(bearLast.cycles == 0 and bearLast.requests == 0, "manual: the switch after the events asked for items")
check(bearLast.reads <= 12, "manual: the switch after the events read items")
for _, result in ipairs({ manualSkill, manualBag, manualTalent }) do
    check(not result.loading, result.name .. ": the list went back to loading")
    check(result.minRows > 0, result.name .. ": the list was emptied")
end
for _, result in ipairs({ manualSkill, manualBag }) do
    check(result.reads == 0, result.name .. ": items read again")
    check(result.minRows == result.rowsBefore, result.name .. ": rows disappeared")
    check(result.rowsAfter == result.rowsBefore, result.name .. ": the list changed")
end
check(manualSkill.scans == 0 and manualSkill.scanCompares == 0, "manual weapon skill: the scan restarted")
check(manualBag.scanCompares <= manualBag.partialMemo, "manual bag update: final comparisons made again")
-- New gear makes the comparisons again, reading only the worn items.
check(equipment.reads <= 10, "equipment: items read again: " .. equipment.reads)
print("upgrade_loading: " .. table.concat(report, " | "))
