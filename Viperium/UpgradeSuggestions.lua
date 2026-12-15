local _, addon = ...
local Suggestions = {}
addon.UpgradeSuggestions = Suggestions

local priority = { bags = 1, bank = 2, guild = 3, quest = 4, dungeon = 5, artisan = 6 }

local function better(a, b)
    if (a.comparison.metric == "capacity") ~= (b.comparison.metric == "capacity") then
        return a.comparison.metric ~= "capacity"
    elseif a.comparison.delta ~= b.comparison.delta then
        return a.comparison.delta > b.comparison.delta
    elseif a.kind ~= b.kind then
        return priority[a.kind] < priority[b.kind]
    end
    if a.id ~= b.id then
        return a.id < b.id
    end
    return tostring(a.input) < tostring(b.input)
end

local function forSnapshot(service, loadout, snapshot, kind, measured, rows, step)
    for _, container in pairs(snapshot and snapshot.containers or {}) do
        for _, entry in pairs(container.slots or {}) do
            if type(entry) == "table" and addon.Profile.id(entry.id) then
                local input = addon.Order.item(entry.link) == entry.id and entry.link or entry.id
                if not measured[input] then
                    step()
                    local comparison, reason = service:measure(input, loadout)
                    measured[input] = true
                    if comparison and comparison.delta > 0 then
                        rows[#rows + 1] = {
                            id = entry.id,
                            input = input,
                            kind = kind,
                            comparison = comparison,
                            observedAt = addon.isInteger(snapshot.observedAt, 1, 4294967295)
                                    and snapshot.observedAt
                                or nil,
                        }
                    elseif reason == "upgradeLoading" then
                        rows.pending = true
                    end
                end
            end
        end
    end
end

function Suggestions.inventory(service, scan, clock)
    local core = service.core
    local record = core.private:record()
    local bags, bank = record and record.bags, record and record.bank
    local level = core.roster.members[core.character].level
    local restart = not scan
        or scan.bags ~= bags
        or scan.bank ~= bank
        or scan.level ~= level
        or scan.loadout ~= service.loadoutRevision
        or scan.bagRevision ~= service.bagRevision
        or (scan.retry and clock >= scan.retry)
    if restart then
        local worker = coroutine.create(function()
            local loadout = service:loadout(core.roster.members[core.character])
            local rows, measured = {}, {}
            if loadout then
                rows.pending = loadout.pending
                local count = 0
                local function step()
                    if count == 12 then
                        count = 0
                        coroutine.yield()
                    end
                    count = count + 1
                end
                forSnapshot(service, loadout, bags, "bags", measured, rows, step)
                forSnapshot(service, loadout, bank, "bank", measured, rows, step)
            end
            return rows
        end)
        scan = {
            worker = worker,
            bags = bags,
            bank = bank,
            level = level,
            loadout = service.loadoutRevision,
            bagRevision = service.bagRevision,
        }
    end
    if scan.worker then
        service.budget = 8
        local ok, rows = coroutine.resume(scan.worker)
        service.budget = nil
        if not ok then
            if addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
            scan.worker, scan.rows, scan.retry = nil, {}, clock + 15
        elseif coroutine.status(scan.worker) == "dead" then
            scan.worker, scan.rows = nil, rows
            scan.retry = rows.pending and clock + 8 or nil
        end
    end
    return scan
end

local function project(options, row, owned)
    if owned and owned[row.id] then
        return
    end
    local existing = options[row.id]
    if not existing or better(row, existing) then
        options[row.id] = row
    end
end

local function sorted(options)
    local rows = {}
    for _, row in pairs(options) do
        rows[#rows + 1] = row
    end
    table.sort(rows, better)
    return rows
end

function Suggestions.merge(inventory, activities, offers, gear)
    local owned, acquire = {}, {}
    for _, row in ipairs(inventory or {}) do
        project(owned, row)
    end
    local function activity(source, item, kind)
        if item and item.id then
            project(acquire, {
                id = item.id,
                input = item.id,
                kind = kind,
                source = source,
                comparison = {
                    item = item,
                    slot = item.slot,
                    delta = item.delta,
                    partial = item.partial,
                    metric = item.metric,
                    previous = item.previous,
                },
            }, owned)
        end
    end
    if activities then
        for _, row in ipairs(activities.quests) do
            activity(row, row.reward, "quest")
        end
        for _, row in ipairs(activities.dungeons) do
            for _, item in ipairs(row.loot and row.loot.upgrades or {}) do
                activity(row, item, "dungeon")
            end
        end
    end
    for _, row in ipairs(offers or {}) do
        project(
            acquire,
            { id = row.item, input = row.item, kind = "artisan", offer = row, comparison = row.comparison },
            owned
        )
    end
    for _, row in ipairs(gear or {}) do
        if row.comparison then
            local listing = row.listing
            local option = {
                id = listing.id,
                input = listing.variant,
                kind = "guild",
                member = row.member,
                gearListing = listing,
                comparison = row.comparison,
            }
            project(acquire, option, owned)
        end
    end
    return sorted(owned), sorted(acquire)
end
