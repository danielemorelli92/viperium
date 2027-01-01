local _, addon = ...
local display = addon.Widgets.display
-- The few choices Equipaggiamento shows for each worn piece: how hard each one
-- is to get, in which order they come and which dungeons hold more than one.
-- It only sorts what the scan already compared.
local Choices = {}
addon.EquipmentChoices = Choices

Choices.limit = 5
-- What the scan hands over for a slot, before the choice.
Choices.pool = 14
-- The worn pieces in the order of the character sheet.
Choices.slots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}
-- From this share of the whole worn score a piece is worth a trip.
Choices.much = 2

-- A small gain at hand comes before a slightly larger one that takes weeks.
local weights = { now = 1, short = 0.9, long = 0.6, guild = 0.75 }
local order = { now = 1, short = 2, long = 3, guild = 4 }
local BOUND, EPIC = 1, 4

--- Whether the piece can be bought from other players.
function Choices.tradable(id)
    local entry = addon.ItemSources.read(id)
    return entry ~= nil and entry.bind ~= BOUND
end

--- The effort of one source: "now" (at hand, one errand), "short" (an
--- evening), "long" (days) or "guild" (somebody of the guild makes it).
function Choices.effort(core, id, kind, data)
    data = type(data) == "table" and data or {}
    if kind == "bags" or kind == "bank" then
        return "now"
    elseif kind == "vendor" then
        -- Money is not enough for some: a chain of quests, another currency.
        local cost = addon.PieceCosts.read(core, id, data)
        if cost then
            return cost.ready and "now" or "long"
        end
        -- Without a price it is not sold for money, or nobody saw it yet.
        return addon.ItemSources.unpriced(core, id, data) and "long" or "now"
    elseif kind == "guild" or kind == "artisan" then
        return "guild"
    elseif kind == "dungeon" then
        local instance = addon.DungeonData.instances[data.dungeon]
        return instance and instance.raid and "long" or "short"
    elseif kind == "quest" then
        if data.questID then
            local log = core.platform.api.C_QuestLog
            if core.platform:read(log and log.ReadyForTurnIn, data.questID) == true then
                return "now"
            end
            local cost = addon.PieceCosts.quest(core, data.questID)
            if cost and cost.row.effort and not (cost.ready and cost.open) then
                return cost.row.effort
            end
            local _, count = addon.ItemSources.nextQuest(core.platform, data.questID)
            return count > 3 and "long" or "short"
        end
        return data.state == "ready" and "now" or "short"
    elseif kind == "recipe" or kind == "craft" then
        local craft = data.number and addon.ItemSources.craft(core, id, data)
        if craft and craft.state == "yes" then
            return "now"
        elseif not Choices.tradable(id) then
            return "long"
        end
        -- Nobody there makes it: the auction house, or an order.
        return craft and addon.ItemSources.makers(core, craft) == "" and "short" or "guild"
    elseif kind == "reputation" then
        return data.state == "ready" and "now" or "long"
    elseif kind == "world" then
        if not Choices.tradable(id) then
            return "long"
        end
        -- A purple piece any enemy may drop is there to buy only when somebody
        -- sells it: until then it is luck. So is one whose colour the client has
        -- not loaded yet.
        local rare = data.letter == "w" and (addon.Theme.itemQuality(id) or EPIC) >= EPIC
        return rare and not (core.prices and core.prices:auction(id)) and "long" or "short"
    elseif kind == "event" then
        return "short"
    end
    return "long"
end

local function member(action)
    return action.offer and action.offer.member or action.gearListing and action.member
end

--- Which rows of a slot the board weighs, asked one by one from the largest
--- gain down: the whole pool, then only what can still be among the choices.
--- Everything taken before gains more, so that is a row for which fewer than
--- `limit` are as easy to get, or the first one of the guild.
function Choices.sifter(core)
    local rows, held = 0, { now = 0, short = 0, long = 0, guild = 0 }
    return function(id, sources, choices)
        local effort
        for _, source in ipairs(sources) do
            local found = Choices.effort(core, id, source.kind, source.data)
            effort = effort and order[effort] < order[found] and effort or found
        end
        for _, choice in ipairs(not effort and choices or {}) do
            effort = member(choice.action) and "guild" or effort
        end
        effort = effort or "long"
        local easy = held[effort]
        if effort == "long" then
            easy = easy + held.short + held.now
        elseif effort == "short" then
            easy = easy + held.now
        end
        if rows >= Choices.pool and easy >= (effort == "guild" and 1 or Choices.limit) then
            return false
        end
        rows, held[effort] = rows + 1, held[effort] + 1
        return true
    end
end

--- Every way to get the piece of a row, the easiest first: { kind, effort,
--- data, who, choice }.
function Choices.ways(core, entry)
    local result = entry.comparisonResult or entry.comparison
    local id = result and result.item and result.item.id
    local ways, seen = {}, {}
    local function add(kind, data, action, choice)
        -- An advised dungeon says only its name: the catalogue knows the boss.
        if kind == "dungeon" and type(data) == "table" and data.dungeon and not data.key then
            data = addon.RewardEquipmentReader.dungeonSources(data.dungeon, id, "unknown")[1] or data
        end
        local who = action and member(action)
        local dungeon = type(data) == "table" and data.dungeon
        local key = tostring(kind) .. ":" .. tostring(who or dungeon or type(data) == "table" and data.key)
        if not kind or seen[key] then
            return
        end
        seen[key] = true
        ways[#ways + 1] = {
            kind = kind,
            effort = Choices.effort(core, id, kind, data),
            data = data,
            who = who,
            choice = choice,
            raid = addon.GearRoad.raid(data) ~= nil,
            order = #ways,
        }
    end
    for _, route in ipairs(entry.pilotSources or {}) do
        add(route.kind, route.data)
    end
    for _, choice in ipairs(entry.sourceChoices or {}) do
        local action, kind = choice.action, choice.route.kind
        if member(action) then
            add(kind, nil, action, choice)
        elseif #ways == 0 then
            local known
            for _, evidence in ipairs(choice.route.evidence or {}) do
                known = known or evidence.data
            end
            add(kind, known or { dungeon = action.source and action.source.dungeonKey }, action, choice)
        end
    end
    if #ways == 0 then
        local kind = entry.offer and "artisan" or entry.gearListing and "guild" or entry.kind
        add(kind or entry.source and entry.source.kind or "bags", {
            dungeon = entry.source and entry.source.dungeonKey,
            questID = entry.source and entry.source.kind == "quest" and entry.source.id or nil,
            name = entry.source and entry.source.name,
        }, entry, member(entry) and { action = entry } or nil)
    end
    table.sort(ways, function(a, b)
        if order[a.effort] ~= order[b.effort] then
            return order[a.effort] < order[b.effort]
        elseif a.raid ~= b.raid then
            return b.raid
        end
        return a.order < b.order
    end)
    return ways
end

--- Where a piece comes from in a few words.
function Choices.place(core, id, way)
    local L, data = addon.L, type(way.data) == "table" and way.data or {}
    if way.who then
        return (way.kind == "guild" and L.equipmentOffers or L.equipmentMakes):format(display(way.who))
    end
    if data.dungeon then
        return display(addon.DungeonCatalogue.name(core.platform, data.dungeon) or data.name or "")
    end
    local text = addon.ItemSources.brief(core, id, data)
    if text and text ~= "" then
        return text
    end
    return data.name and display(addon.GameNames.source(data)) or L.upgradePilotSourceKinds[way.kind] or ""
end

local function filterOf(ways)
    local filters = { all = true }
    for _, way in ipairs(ways) do
        if way.kind == "dungeon" then
            filters.dungeon = true
        elseif way.kind == "quest" or way.kind == "vendor" and addon.PieceCosts.byChain(way.data) then
            filters.quest = true
        elseif way.effort == "guild" then
            filters.guild = true
        elseif way.kind == "world" and way.effort ~= "long" then
            filters.auction = true
        end
    end
    return filters
end

--- How much of a piece the worn one is worth, 0 to 1: the scores of the two
--- for the build, or their places for a bag. Nil when it cannot be said.
function Choices.share(result)
    local worn, found = result.baseline, result.value
    if type(worn) ~= "number" or type(found) ~= "number" or not (found > 0 and worn < found) then
        return nil
    end
    return math.max(0, worn / found)
end

-- Where the character has the piece already, "bags" before "bank".
local function ownedIn(ways)
    local found
    for _, way in ipairs(ways) do
        if way.kind == "bags" then
            return "bags"
        end
        found = found or way.kind == "bank" and "bank" or nil
    end
    return found
end

--- An entry of the scan as a choice of the page. `owned` says that the piece is
--- in the bags or in the bank: then there is nothing to go and get. `pieces` are the best ones of
--- the build (PreRaid.pieces): `bis` says which list a piece is in.
function Choices.read(core, entry, pieces)
    local cached = entry.cached
    if cached then
        return {
            entry = entry,
            id = cached.id,
            bis = pieces and pieces[cached.id],
            link = cached.link,
            slot = cached.slotKey,
            value = cached.value,
            percent = cached.percent,
            share = cached.share,
            effort = cached.effort,
            place = cached.place,
            owned = cached.owned,
            ways = {},
            filters = { all = true },
            dungeon = cached.dungeon,
        }
    end
    local result = entry.comparisonResult or entry.comparison
    if type(result) ~= "table" or type(result.item) ~= "table" then
        return nil
    end
    local value = result.deltaRaw
    if type(value) ~= "number" or value ~= value or value <= 0 then
        return nil
    end
    local ways = Choices.ways(core, entry)
    local first, owned = ways[1], ownedIn(ways)
    local dungeon
    for _, way in ipairs(ways) do
        dungeon = dungeon or not owned and type(way.data) == "table" and way.data.dungeon or nil
    end
    return {
        entry = entry,
        result = result,
        id = result.item.id,
        bis = pieces and pieces[result.item.id],
        link = result.item.link,
        slot = addon.ComparisonPresentation.metric(result) == "capacity" and "bags" or result.slot,
        value = value,
        percent = result.gainPercent,
        share = Choices.share(result),
        effort = first and first.effort or "long",
        place = owned and addon.L.upgradePilotSourceKinds[owned]
            or first and Choices.place(core, result.item.id, first)
            or "",
        owned = owned,
        ways = ways,
        filters = owned and { all = true } or filterOf(ways),
        dungeon = dungeon,
    }
end

--- A piece of the bags to put on now (a row of OwnedGear.toWear) as a choice of
--- the page. `with` is the weapon it is better with, and only with it.
function Choices.held(row, pieces)
    local item, result = row.item, row.result
    return {
        entry = { id = item.id, input = item.link or item.id, kind = "bags", comparison = result },
        held = true,
        with = row.with,
        result = result,
        id = item.id,
        bis = pieces and pieces[item.id],
        link = item.link,
        slot = row.slot,
        value = result.deltaRaw,
        percent = result.gainPercent,
        share = Choices.share(result),
        effort = "now",
        place = addon.L.upgradePilotSourceKinds.bags,
        owned = "bags",
        ways = { { kind = "bags", effort = "now", data = {}, order = 0 } },
        filters = { all = true },
    }
end

--- Whether the piece only has to be put on: it is in the bags.
function Choices.atHand(choice)
    return choice.owned == "bags" and not choice.entry.cached
end

--- Whether two pieces ({ id, link }) are the same one, with its enchant and its
--- suffix as far as both links tell them.
function Choices.same(a, b)
    if not a or not b or a.id ~= b.id then
        return false
    end
    local _, left = addon.Order.item(a.link)
    local _, right = addon.Order.item(b.link)
    return not left or not right or left == right
end

local function score(choice)
    return choice.value * (weights[choice.effort] or 0.6)
end

--- The choices worth showing: what one gets alone comes first, the best one of
--- the guild comes second and is never left out, nor is a best piece of
--- the build. `lead`, one of the list, comes before all.
function Choices.pick(list, limit, lead)
    local alone, guild = {}, {}
    for _, choice in ipairs(list) do
        if choice ~= lead then
            table.insert(choice.effort == "guild" and guild or alone, choice)
        end
    end
    local function best(a, b)
        local first, second = score(a), score(b)
        if first ~= second then
            return first > second
        end
        return a.id < b.id
    end
    table.sort(alone, best)
    table.sort(guild, best)
    if lead then
        table.insert(alone, 1, lead)
    end
    local picked, offer = {}, table.remove(guild, 1)
    for _, choice in ipairs(alone) do
        if #picked == 1 and offer then
            picked[2], offer = offer, nil
        end
        picked[#picked + 1] = choice
    end
    picked[#picked + 1] = offer
    for _, choice in ipairs(guild) do
        picked[#picked + 1] = choice
    end
    limit = limit or Choices.limit
    -- The best pieces of the build stay, in place of the last one.
    for index = limit + 1, #picked do
        if picked[index].bis then
            for place = limit, 1, -1 do
                if not picked[place].bis then
                    picked[place] = picked[index]
                    break
                end
            end
        end
        picked[index] = nil
    end
    return picked
end

-- The state of a slot for which the scan has no answer.
Choices.nothingCompared = "nothingCompared"

local partners = {
    Finger0Slot = "Finger1Slot",
    Finger1Slot = "Finger0Slot",
    Trinket0Slot = "Trinket1Slot",
    Trinket1Slot = "Trinket0Slot",
}
-- A piece goes in the place where it gains most: what is found or refused there
-- was compared with these too.
local comparedWith = setmetatable({ SecondaryHandSlot = "MainHandSlot" }, { __index = partners })

-- The bar of a slot: the worn piece against the best of the choices. A choice
-- compared with an owned piece that is not on counts from the worn one.
local function quality(row)
    local owned, least = {}, nil
    for _, choice in ipairs(row.all) do
        if choice.share then
            owned[choice.id] = choice.share
        end
    end
    for _, choice in ipairs(row.choices) do
        local share = choice.share
        local replaced = share and choice.result and choice.result.equipped
        local piece = replaced and replaced[row.slot]
        if type(piece) == "table" and piece.held then
            share = share * (owned[piece.id] or 1)
        end
        least = share and math.min(least or 1, share) or least
    end
    return least
end

-- A ring or trinket without choices is the stronger of the two: the best
-- choice takes the other place, the second best may still beat this one.
local function judgeStronger(model, worth)
    for slot, other in pairs(partners) do
        local row, rival = model.bySlot[slot], model.bySlot[other]
        local own = worth[slot]
        if row.level == "fine" and own and rival.choices[1] then
            local found, best, second = {}, nil, nil
            for _, choice in ipairs(rival.all) do
                local value = choice.result and choice.result.value
                if type(value) == "number" and not found[choice.id] then
                    found[choice.id] = true
                    if not best or value > best.result.value then
                        best, second = choice, best
                    elseif not second or value > second.result.value then
                        second = choice
                    end
                end
            end
            -- With one better piece only, this one stays; the text names the
            -- place where the other is.
            local top = best and best.result.value
            row.keeps = top and top > own and other or nil
            local value = second and second.result.value
            if value and value > own and value > 0 then
                local total = second.result.equippedScore
                local much = total and total > 0 and (value - own) / total * 100 >= Choices.much
                row.level, row.better = much and "much" or "little", other
                row.quality = math.max(0, own / value)
                model.fine, model[row.level] = model.fine - 1, model[row.level] + 1
            end
        end
    end
end

-- The pieces to put on now, by slot, and whether a choice of the scan says
-- nothing new beside them: it is one of them, or it is already on. A row kept
-- while the scan reads again may be the piece just put on.
local function readyPieces(wear, worn, pieces)
    local ready = {}
    for _, row in ipairs(wear or {}) do
        local choice = row.result and Choices.held(row, pieces)
        if choice and not Choices.same(worn[row.slot], choice) then
            ready[row.slot] = choice
        end
    end
    return ready,
        function(choice)
            for _, held in pairs(ready) do
                if Choices.same(held, choice) then
                    return true
                end
            end
            return addon.Upgrade.sameItem(worn[choice.slot], choice)
                or not choice.owned and addon.Upgrade.isWorn(choice, worn)
        end
end

--- The page: { slots = { { slot, worn, choices, level, wear, silent } }, bySlot,
--- ready, much, little, fine, dungeons }. `rows` are the rows of the scan, `worn`
--- the worn equipment by slot, `states` what the scan says of a slot without gains,
--- `pieces` the best ones of the build, `worth` what each worn ring and
--- trinket adds by itself, `wear` the pieces of the bags to put on now
--- (OwnedGear.toWear): each is the first choice of its slot, its `wear`, and
--- such a slot counts as `ready` alone.
function Choices.build(core, rows, worn, states, pieces, worth, wear)
    local pools, seen, gains = {}, {}, {}
    local ready, known = readyPieces(wear, worn, pieces)
    for _, entry in ipairs(rows) do
        local choice = not entry.section and Choices.read(core, entry, pieces)
        local slot = choice and choice.slot
        if slot then
            gains[slot] = true
        end
        if slot and not known(choice) then
            local key = slot .. ":" .. tostring(choice.link or choice.id)
            if not seen[key] then
                seen[key] = true
                pools[slot] = pools[slot] or {}
                table.insert(pools[slot], choice)
            end
        end
    end
    local model = { slots = {}, bySlot = {}, ready = 0, much = 0, little = 0, fine = 0 }
    local slots = {}
    for _, slot in ipairs(Choices.slots) do
        slots[#slots + 1] = slot
    end
    if pools.bags then
        slots[#slots + 1] = "bags"
    end
    -- Without a piece to compare (a low level, a build the client does not tell yet)
    -- the worn one is not called good.
    local function answered(slot)
        return gains[slot] or ready[slot] or not states or states[slot] ~= Choices.nothingCompared
    end
    for _, slot in ipairs(slots) do
        local piece, other = worn[slot], comparedWith[slot]
        local row = { slot = slot, worn = piece, all = pools[slot] or {}, state = states and states[slot] }
        row.silent = not answered(slot) and not (other and answered(other))
        row.wear = ready[slot]
        if row.wear then
            table.insert(row.all, 1, row.wear)
        end
        row.choices = Choices.pick(row.all, nil, row.wear)
        row.wornBis = piece and pieces and pieces[piece.id] or nil
        if row.choices[1] then
            local gain = 0
            for _, choice in ipairs(row.choices) do
                gain = math.max(gain, choice.percent or 0)
            end
            row.quality = quality(row)
            row.level = (gain >= Choices.much or not piece) and "much" or "little"
            local count = row.wear and "ready" or row.level
            model[count] = model[count] + 1
        elseif piece and row.state ~= "rewardComparisonIncomplete" and not row.silent then
            row.level, row.quality = "fine", 1
            model.fine = model.fine + 1
        end
        model.slots[#model.slots + 1] = row
        model.bySlot[slot] = row
    end
    judgeStronger(model, worth or {})
    local main, off = worn.MainHandSlot, model.bySlot.SecondaryHandSlot
    local facts = main and addon.DungeonCatalogue.itemFacts(core.platform, main.id)
    off.covered = not off.worn and facts and facts.invType == "INVTYPE_2HWEAPON" or nil
    model.dungeons = Choices.dungeons(model)
    return model
end

--- The dungeons with the most pieces, one for each slot.
function Choices.dungeons(model)
    local groups, list = {}, {}
    for _, row in ipairs(model.slots) do
        for _, choice in ipairs(row.all) do
            -- What the character has already is no reason to go there.
            local ways = choice.owned and {}
                or #choice.ways > 0 and choice.ways
                or { { data = { dungeon = choice.dungeon } } }
            for _, way in ipairs(ways) do
                local key = type(way.data) == "table" and way.data.dungeon
                if key then
                    local group = groups[key]
                    if not group then
                        group = { key = key, bySlot = {}, items = {}, gain = 0 }
                        groups[key], list[#list + 1] = group, group
                    end
                    local known = group.bySlot[row.slot]
                    if not known or choice.value > known.value then
                        group.gain = group.gain + choice.value - (known and known.value or 0)
                        group.bySlot[row.slot] = choice
                    end
                end
            end
        end
    end
    local kept = {}
    for _, group in ipairs(list) do
        local seen = {}
        for _, row in ipairs(model.slots) do
            local choice = group.bySlot[row.slot]
            if choice and not seen[choice.id] then
                seen[choice.id] = true
                group.items[#group.items + 1] = choice
            end
        end
        if #group.items > 1 then
            kept[#kept + 1] = group
        end
    end
    table.sort(kept, function(a, b)
        if #a.items ~= #b.items then
            return #a.items > #b.items
        elseif a.gain ~= b.gain then
            return a.gain > b.gain
        end
        return a.key < b.key
    end)
    return kept
end
