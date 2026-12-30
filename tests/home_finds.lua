-- What Panoramica proposes to get (HomeFinds) and when it says that it reads.
local addon, _, equal, test = ...
local Finds, L = addon.HomeFinds, addon.L

-- A character with nothing in the bags; the pieces have the names given here
-- and no way of their own, so that what counts is the row.
local function world(run)
    local owned, done, ways, saved = {}, {}, {}, {}
    local core = {
        character = "me",
        platform = {
            api = {
                C_Item = {
                    GetItemCount = function(id)
                        return owned[id] or 0
                    end,
                },
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return done[id] == true
                    end,
                },
            },
            read = function(_, fn, ...)
                if fn then
                    return fn(...)
                end
            end,
        },
    }
    local kept = {
        { addon.ItemSteps, "ways", addon.ItemSteps.ways },
        { addon.UpgradeView, "savedChoices", addon.UpgradeView.savedChoices },
        { addon.NameCatalog, "itemName", addon.NameCatalog.itemName },
    }
    addon.ItemSteps.ways = function(_, id)
        return ways[id] or {}
    end
    addon.UpgradeView.savedChoices = function()
        return saved
    end
    addon.NameCatalog.itemName = function(_, id)
        return "Item " .. id
    end
    local ok, issue = pcall(run, core, { owned = owned, done = done, ways = ways, saved = saved })
    for _, entry in ipairs(kept) do
        entry[1][entry[2]] = entry[3]
    end
    assert(ok, issue)
end

local function quest(id, item, slot, percent, changes)
    local row = {
        id = id,
        name = "Quest " .. id,
        area = "Zone",
        reward = { id = item, name = "x", slot = slot, comparisonResult = { gainPercent = percent } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    return row
end

local function ids(list)
    local found = {}
    for index, row in ipairs(list) do
        found[index] = row.id
    end
    return table.concat(found, " ")
end

local function bag(item, name)
    return {
        name = name,
        suited = true,
        worn = 6,
        special = { key = "x", kind = "bag", item = item, slots = 14 },
    }
end

test("Panoramica proposes one thing of each kind before a second one", function()
    world(function(core)
        local snapshot = {
            quests = { quest(9000001, 1, "NeckSlot", 4), quest(9000002, 2, "HeadSlot", 3) },
            dungeons = {
                {
                    name = "Here",
                    loot = { useful = { { id = 3, kind = "gain", slot = "LegsSlot", percent = 20 } } },
                },
            },
            extras = {},
        }
        equal(ids(Finds.list(core, snapshot, 6)), "1 3 2")
        equal(ids(Finds.list(core, snapshot, 2)), "1 3")
        local first = Finds.list(core, snapshot, 1)[1]
        equal(first.source, "Missione: Quest 9000001 · Zone")
        -- Unknown to the catalogue: the quest itself says where to go.
        equal(first.page, "rewardExperience")
        equal(first.target, snapshot.quests[1])
    end)
end)

test("Panoramica leaves out what is owned, done, long or not worth the trip", function()
    world(function(core, given)
        for id = 1, 6 do
            given.saved[id] =
                { id = id, slot = "Slot" .. id, effort = "short", place = "Place " .. id, percent = 5 }
        end
        given.owned[1] = 1
        given.saved[2].effort = "long"
        given.saved[3].percent = 0.2
        given.saved[4].owned = "bank"
        given.done[77] = true
        given.ways[5] = { { kind = "quest", effort = "short", data = { questID = 77 } } }
        equal(ids(Finds.list(core, nil, 6)), "6")
        equal(Finds.list(core, nil, 6)[1].page, "upgrades")
        equal(Finds.list(core, nil, 6)[1].target.guide, 6)
        equal(#Finds.list(core, { quests = {}, dungeons = {} }, 6), 1)
    end)
end)

test("Panoramica names one piece for a slot and other places before the same one", function()
    world(function(core, given)
        local function loot(id, slot, percent, place)
            given.saved[#given.saved + 1] =
                { id = id, slot = slot, effort = "short", place = place, percent = percent }
        end
        loot(1, "Finger0Slot", 9, "A")
        loot(2, "Finger1Slot", 8, "B")
        loot(3, "HeadSlot", 7, "A")
        loot(4, "NeckSlot", 6, "B")
        equal(ids(Finds.list(core, nil, 6)), "1 4 3")
    end)
end)

test("a new bag from a quest is always among the first things to get", function()
    world(function(core, given)
        for id = 1, 8 do
            given.saved[id] =
                { id = id, slot = "Slot" .. id, effort = "now", place = "P" .. id, percent = 30 }
        end
        local benefit = addon.HomeAdvice.specialBenefit
        addon.HomeAdvice.specialBenefit = function()
            return "14"
        end
        local snapshot = { extras = { bag(50, "Bag quest"), bag(51, "Another") } }
        local list = Finds.list(core, snapshot, 3)
        local again = Finds.list(core, { extras = { { special = { item = 50, kind = "bag" } } } }, 3)
        addon.HomeAdvice.specialBenefit = benefit
        equal(list[2].id, 50)
        equal(list[2].detail, L.specialKinds.bag)
        equal(list[2].page, "collection")
        -- One bag at a time, and none for a later level.
        equal(list[3].id ~= 51 and again[2].id ~= 50, true)
    end)
end)

test("the things to get are chosen again only when what they come from changes", function()
    world(function(core, given)
        local record = { upgradeSnapshot = {} }
        core.activities, core.upgrades = { recommendationRevision = 1 }, { revision = 1, bagRevision = 1 }
        core.private = {
            record = function()
                return record
            end,
        }
        given.saved[1] = { id = 1, slot = "HeadSlot", effort = "short", place = "A", percent = 5 }
        local first = Finds.current(core, nil, 3)
        equal(#first, 1)
        equal(Finds.current(core, nil, 3), first)
        local function changed(change)
            local before = Finds.current(core, nil, 3)
            change()
            local after = Finds.current(core, nil, 3)
            equal(after ~= before, true)
            equal(Finds.current(core, nil, 3), after)
            return after
        end
        given.owned[1] = 1
        equal(#changed(function()
            core.upgrades.bagRevision = 2
        end), 0)
        changed(function()
            core.activities.recommendationRevision = 2
        end)
        changed(function()
            core.upgrades.revision = 2
        end)
        changed(function()
            record.upgradeSnapshot = {}
        end)
        equal(Finds.current(core, nil, 6) ~= Finds.current(core, nil, 3), true)
        -- A name still to load: asked again until it is there.
        given.owned[1] = nil
        local itemName = addon.NameCatalog.itemName
        addon.NameCatalog.itemName = function() end
        core.upgrades.bagRevision = 3
        equal(#Finds.current(core, nil, 3), 0)
        addon.NameCatalog.itemName = itemName
        equal(#Finds.current(core, nil, 3), 1)
    end)
end)
