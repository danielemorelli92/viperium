local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local Finds = {}
addon.HomeFinds = Finds

-- What Panoramica proposes to get: better pieces that ask for one errand or one
-- evening, bigger bags and useful items from quests. Nothing is compared here:
-- the pieces are those that Equipaggiamento found the last time it was open and,
-- before that, the rewards and the loot the advice (Activities) has measured.

-- Taken in turn, so that a kind never hides the others: what one gets alone, a
-- bag or a useful item, the loot of a dungeon, what somebody of the guild makes.
local kinds = { "alone", "special", "dungeon", "guild" }
-- A ring or a trinket is one place, whichever of the two it goes in.
local places = { Finger1Slot = "Finger0Slot", Trinket1Slot = "Trinket0Slot" }
-- What is at hand is worth a little less gain.
local weights = { now = 1.3, short = 1 }
-- Below this share of the whole worn score a piece is not worth the trip.
local least = 1

local function isDone(core, quest)
    local log = core.platform.api.C_QuestLog
    return quest ~= nil and core.platform:read(log and log.IsQuestFlaggedCompleted, quest) == true
end

local function isOwned(core, id)
    local api = core.platform.api
    local count = core.platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, id, true)
    return addon.isInteger(count, 1, 1000000)
end

-- The easiest way that is still open: not the quest already handed in.
local function wayTo(core, id)
    local found = addon.ItemSteps.ways(core, id)
    for _, way in ipairs(found) do
        if not isDone(core, type(way.data) == "table" and way.data.questID) then
            return way, true
        end
    end
    return nil, #found > 0
end

local function sourceText(kind, place, zone)
    local caption = L.upgradePilotSourceKinds[kind]
    local text = place ~= "" and place or nil
    if text and zone and zone ~= "" then
        text = L.signalListRow:format(text, zone)
    end
    return caption and text and caption ~= text and L.homeFindFrom:format(caption, text) or text or caption
end

-- A better piece: { id, link, name, slot, percent, effort, kind, place, zone,
-- page, target }, nil when it is not a thing to propose.
local function piece(core, row)
    if row.percent and row.percent < least or isOwned(core, row.id) then
        return nil
    end
    local way, known = wayTo(core, row.id)
    if known and not way then
        return nil
    end
    local effort = way and way.effort or row.effort
    local kind = way and way.kind or row.kind
    local quest = way and type(way.data) == "table" and way.data.questID or row.quest and row.quest.id
    local group = effort == "guild" and "guild"
        or (kind == "dungeon" or quest and addon.DungeonCatalogue.quest(quest)) and "dungeon"
        or row.slot == "bags" and "special"
        or "alone"
    local name = addon.NameCatalog.itemName(core.platform, row.id) or row.name
    if not name or not (weights[effort] or group == "guild") then
        return nil
    end
    return {
        group = group,
        id = row.id,
        link = row.link,
        name = display(addon.GameNames.item(name)),
        slot = places[row.slot] or row.slot,
        detail = L.equipmentSlots[row.slot] or L.upgradeBagSlot,
        percent = row.percent,
        effort = effort,
        source = sourceText(
            kind,
            way and addon.EquipmentChoices.place(core, row.id, way) or row.place or "",
            row.zone
        ),
        score = (row.percent or 1) * (weights[effort] or 1),
        -- Its guide, or the quest when the catalogue does not know the piece.
        page = (way or not row.quest) and "upgrades" or "rewardExperience",
        target = (way or not row.quest) and { guide = row.id } or row.quest,
    }
end

-- The pieces that Equipaggiamento keeps, those of the bags and bank aside.
local function fromEquipment(core, add)
    for _, choice in ipairs(addon.UpgradeView.savedChoices(core) or {}) do
        if not choice.owned then
            add(choice)
        end
    end
end

-- What the advice has measured: the rewards of the quests and the loot of the
-- dungeons for this level.
local function fromAdvice(snapshot, add)
    for _, quest in ipairs(snapshot.quests or {}) do
        local reward = quest.reward
        if reward then
            local result = reward.comparisonResult
            add({
                id = reward.id,
                name = reward.name,
                slot = reward.slot,
                percent = result and result.gainPercent,
                effort = quest.ready and "now" or "short",
                kind = "quest",
                place = display(quest.name or ""),
                zone = quest.area and display(quest.area),
                quest = quest,
            })
        end
    end
    for _, dungeon in ipairs(snapshot.dungeons or {}) do
        for _, item in ipairs(dungeon.loot and dungeon.loot.useful or {}) do
            if item.kind ~= "role" then
                add({
                    id = item.id,
                    name = item.name,
                    slot = item.slot,
                    percent = item.percent,
                    effort = "short",
                    kind = "dungeon",
                    place = display(dungeon.name or ""),
                })
            end
        end
    end
end

-- Bags first, then what makes life easier.
local function fromSpecials(core, snapshot, add)
    for index, row in ipairs(snapshot.extras or {}) do
        local special = row.special
        if (row.suited or row.active) and not isOwned(core, special.item) then
            local name = addon.NameCatalog.itemName(core.platform, special.item)
            local quest = display(row.name or "")
            add({
                group = "special",
                id = special.item,
                name = name and display(addon.GameNames.item(name)) or quest,
                slot = special.kind == "bag" and "bags" or "special" .. index,
                detail = L.specialKinds[special.kind],
                gain = special.kind == "bag" and addon.HomeAdvice.specialBenefit(row) or nil,
                effort = "short",
                source = sourceText("quest", quest),
                score = (special.kind == "bag" and 100 or 0) + (row.active and 50 or 0) - index,
                page = "collection",
                target = row,
            })
        end
    end
end

-- Takes the best row for a place of the character still free, from a source not
-- named yet when there is one.
local function nextOf(rows, taken)
    local found
    for index, row in ipairs(rows) do
        if not taken[row.slot] then
            found = found or index
            if not taken[row.source] then
                found = index
                break
            end
        end
    end
    return found and table.remove(rows, found)
end

--- Up to `limit` things to get, one of each kind in turn, one for each place of
--- the character: { id, link, name, detail, percent, gain, effort, source,
--- page, target }.
function Finds.list(core, snapshot, limit)
    local groups, seen = {}, {}
    for _, kind in ipairs(kinds) do
        groups[kind] = {}
    end
    local function keep(row)
        if row then
            table.insert(groups[row.group], row)
        end
    end
    -- A piece of two sources is weighed once.
    local function weigh(row)
        if row.id and not seen[row.id] then
            seen[row.id] = true
            keep(piece(core, row))
        end
    end
    -- The advice knows the quest of a reward: it goes first.
    if snapshot then
        fromAdvice(snapshot, weigh)
        fromSpecials(core, snapshot, keep)
    end
    fromEquipment(core, weigh)
    for _, rows in pairs(groups) do
        table.sort(rows, function(a, b)
            return a.score > b.score or a.score == b.score and a.id < b.id
        end)
    end
    local list, taken, more = {}, {}, true
    while more and #list < limit do
        more = false
        for _, kind in ipairs(kinds) do
            local row = #list < limit and nextOf(groups[kind], taken)
            if row then
                list[#list + 1], more = row, true
                taken[row.slot], taken[row.source or row] = true, true
            end
        end
    end
    return list
end
