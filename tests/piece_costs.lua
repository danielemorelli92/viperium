-- What a piece asks for besides money (PieceCosts): the chain of the second
-- dungeon set, the Tarnished Undermine Real, reputations and the items of some
-- quests, in the guide of a piece, its effort and the road. On the real data.
local addon, World, equal, test = ...
local Costs, Steps = addon.PieceCosts, addon.ItemSteps
local Road, PreRaid, L = addon.WishRoad, addon.PreRaid, addon.L
local Chain, Reals = addon.PieceCostData.chain, addon.PieceCostData.reals

-- A character with a client to change: finished and taken quests, items, Real,
-- reputations and the clock.
local function character(classID)
    local world = World.new()
    local player = world:player("Piece" .. classID, 1)
    player.classID, player.level = classID, 60
    local core = world:connect(player)
    world:step(4)
    local client = { done = {}, taken = {}, items = {}, clock = 1000, standings = {} }
    local api = core.platform.api
    function api.GetTime()
        client.clock = client.clock + 60
        return client.clock
    end
    function api.UnitLevel()
        return 60
    end
    api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return client.done[id] == true
        end,
        IsOnQuest = function(id)
            return client.taken[id] == true
        end,
    }
    api.C_Item = {
        GetItemCount = function(id)
            return client.items[id] or 0
        end,
    }
    api.C_CurrencyInfo = {
        GetCurrencyInfo = function(id)
            local quantity = id == Reals.currency and client.reals or id == 515 and client.tickets
            return quantity and { quantity = quantity } or nil
        end,
    }
    api.C_Reputation = {
        GetFactionDataByID = function(id)
            local points = client.standings[id]
            return points
                and {
                    factionID = id,
                    name = "Faction " .. id,
                    reaction = points[1],
                    currentStanding = points[2],
                    currentReactionThreshold = 0,
                    nextReactionThreshold = 42000,
                }
        end,
    }
    return core, client
end

local function titles(core, id)
    local ways, list = Steps.ways(core, id), {}
    local steps = Steps.build(core, id, ways[1])
    for index, step in ipairs(steps) do
        list[index] = step.title
    end
    return table.concat(list, "\n"), steps, ways[1]
end

local function has(text, part)
    assert(text:find(part, 1, true), ("%q is not in:\n%s"):format(part, text))
end

local function lacks(text, part)
    assert(not text:find(part, 1, true), ("%q is in:\n%s"):format(part, text))
end

test("piece costs: the second set is a chain, not something to buy", function()
    local core, client = character(11)
    local hands = 226777
    local text, steps, way = titles(core, hands)
    equal(way.effort, "long")
    lacks(text, "Compralo")
    has(text, L.itemStepChain:format("An Earnest Proposition"))
    has(text, L.itemStepHandIn:format("Just Compensation"))
    -- The piece of the first set comes from its dungeon.
    equal(steps[2].state, "todo")
    equal(steps[2].actions[1][1], "group")
    -- One quest of a later row says that all before it are done.
    client.done[8923] = true
    client.taken[8921] = true
    text, steps = titles(core, hands)
    has(text, "The Ectoplasmic Distiller")
    has(steps[3].meta, L.itemStepChainAt:format(3, 29))
    -- At the hand-in with the gloves of the first set it is an errand.
    client.done[8978], client.items[16717] = true, 1
    text, steps, way = titles(core, hands)
    equal(way.effort, "now")
    equal(steps[2].state, "done")
    has(text, L.itemStepHandIn:format("Just Compensation"))
    -- Another version chosen there: this one is sold when the chain is over.
    client.done[84171] = true
    text, steps, way = titles(core, hands)
    equal(steps[#steps].title, L.itemStepWear)
    equal(way.effort, "long")
    has(text, L.itemStepChainEnd)
    client.done[84203] = true
    text, steps, way = titles(core, hands)
    equal(steps[#steps].title, L.itemStepWear)
    equal(way.effort, "now")
    has(text, "Compralo da Mokvar")
    lacks(text, L.itemStepChainEnd)
end)

test("piece costs: the last part of the chain says its reputation from the start", function()
    local core, client = character(11)
    client.standings[Chain.faction] = { 5, 4200 }
    local _, steps = titles(core, 226773)
    local found
    for _, step in ipairs(steps) do
        found = found or step.actions[1] and step.actions[1][1] == "reputation" and step
    end
    assert(found, "the reputation has its step and its guide")
    equal(found.actions[1][2], Chain.faction)
    has(found.meta, L.itemStepPoints:format(addon.HomeAdvice.number(4800)))
    -- Not for a piece of the first parts, nor once the brazier is behind.
    lacks((titles(core, 226777)), "Argent Dawn")
    client.done[8961] = true
    lacks((titles(core, 226773)), "Argent Dawn")
end)

test("piece costs: every piece of the second set knows its part and its first piece", function()
    local core = character(1)
    local count, firsts = 0, {}
    for slot, part in pairs(Chain.parts) do
        for _, row in ipairs(addon.WorldGear.list((slot:gsub("Slot$", "")))) do
            if row.sources:find("v" .. Chain.npc, 1, true) then
                local cost = Costs.read(core, row.id, { letter = "v", number = Chain.npc })
                equal(cost.kind, "chain")
                equal(cost.part, part)
                count, firsts[cost.first] = count + 1, true
            end
        end
    end
    equal(count, 144)
    local pieces = 0
    for id in pairs(firsts) do
        pieces = pieces + 1
        assert(Steps.ways(core, id)[1], "no source for " .. id)
    end
    equal(pieces, 72)
end)

test("piece costs: Pix Xizzix wants Real, counted from the client", function()
    local core, client = character(1)
    local text, before, way = titles(core, 272437)
    has(before[3].meta, L.itemStepRealsLeft:format(0, 125))
    equal(way.effort, "long")
    has(text, L.itemStepReals:format(125))
    client.reals = 40
    local _, steps = titles(core, 272437)
    has(steps[3].meta, L.itemStepRealsLeft:format(40, 85))
    client.reals = 125
    text, before, way = titles(core, 272437)
    equal(before[2].state, "done")
    equal(way.effort, "now")
    lacks(text, Reals.questName)
    -- The belt a raid drops too is bought from him first.
    client.reals = nil
    local _, _, belt = titles(core, 272403)
    equal(belt.kind, "vendor")
    equal(Road.facts(core, 272403).dungeon, nil)
end)

test("piece costs: a reputation says the points left and what raises it", function()
    local core, client = character(1)
    local id, rank = 19325, 8
    client.standings[729] = { 6, 12000 }
    local _, steps = titles(core, id)
    has(steps[2].title, "Exalted")
    has(steps[2].meta, addon.HomeAdvice.number(30000))
    has(steps[3].title, L.itemStepRaise:format(""))
    local fact = Road.facts(core, id)
    equal(fact.standing.rank, rank)
    equal(fact.standing.missing, 30000)
    has(addon.WishParts.source(core, fact), addon.HomeAdvice.number(30000))
end)

test("piece costs: quests say the item they want and when they can be handed in", function()
    local core, client = character(2)
    local text, _, way = titles(core, 18472)
    equal(way.effort, "short")
    has(text, L.itemStepGet:format("The Light and How to Swing It"))
    equal(Road.facts(core, 18472).dungeon, "direMaulNorth")
    client.items[18359] = 1
    local _, steps = titles(core, 18472)
    equal(steps[1].state, "done")
    for _, id in ipairs({ 19288, 19289, 19426, 19491 }) do
        text, steps, way = titles(core, id)
        equal(way.effort, "long")
        equal(steps[#steps].title, L.itemStepWear)
        has(text, addon.Widgets.display(L.itemStepFair))
        equal(Road.facts(core, id).meanwhile, true)
    end
    equal(Road.facts(core, 12544).dungeon, "blackrockDepths")
    -- The tickets of the fair are a currency.
    client.tickets = 340
    equal(Costs.quest(core, 7981).held, 340)
    client.tickets = 1300
    equal(Costs.quest(core, 7981).held, 1200)
    equal(Costs.quest(core, 7981).ready, true)
end)

test("piece costs: a random epic takes days until somebody sells it", function()
    local core = character(1)
    local quality = addon.Theme.itemQuality
    addon.Theme.itemQuality = function()
        return 4
    end
    local ok, problem = pcall(function()
        equal(Steps.ways(core, 871)[1].effort, "long")
        core.prices.auction = function()
            return { price = 100 }
        end
        equal(Steps.ways(core, 871)[1].effort, "short")
    end)
    addon.Theme.itemQuality = quality
    assert(ok, problem)
end)

test("piece costs: no best piece is only a merchant's name, nor sold after a rank unsaid", function()
    local core = character(1)
    local function everything()
        return true
    end
    local seen = {}
    for build in pairs(addon.PreRaidData.lists) do
        for _, slot in ipairs(addon.PreRaidData.slots) do
            for _, read in ipairs({ PreRaid.piece, PreRaid.raidPiece }) do
                for _, without in ipairs({ false, everything }) do
                    local id = read(build, slot, without or nil)
                    if id and not seen[id] then
                        seen[id] = true
                        local way = Steps.ways(core, id)[1]
                        assert(way or addon.PreRaidData.places[id], "no way to " .. id)
                        if way and way.kind == "vendor" then
                            local cost = Costs.read(core, id, way.data)
                            assert(cost or not addon.ItemSources.unpriced(core, id, way.data), id)
                            assert(not cost or way.effort == "long", id)
                        end
                    end
                end
            end
        end
    end
    -- Who sells one piece for a reputation sells no other without saying it.
    local sellers, rows = {}, {}
    for name in pairs(addon.WorldGearData.items) do
        for _, row in ipairs(addon.WorldGear.list(name)) do
            rows[#rows + 1] = row
            local entry = row.sources:match("r%d+:%d+") and addon.ItemSources.read(row.id)
            for _, fact in ipairs(entry and entry.facts or {}) do
                if fact.letter == "v" then
                    sellers[fact[1]] = row.id
                end
            end
        end
    end
    assert(next(sellers))
    for _, row in ipairs(rows) do
        for npc in row.sources:gmatch("v(%d+)") do
            assert(
                not sellers[npc] or row.sources:match("r%d+:%d+"),
                ("%d is sold by %s, who asks a reputation for %d"):format(row.id, npc, sellers[npc] or 0)
            )
        end
    end
end)

test("piece costs: who has not the profession goes for the next piece", function()
    local function tailor(id)
        return id ~= 197
    end
    equal(PreRaid.piece("mageFrost", "ChestSlot"), 14152)
    equal(PreRaid.piece("mageFrost", "ChestSlot", tailor), 14152)
    equal(
        PreRaid.piece("mageFrost", "ChestSlot", function()
            return true
        end),
        280057
    )
    local core = character(8)
    equal(PreRaid.lacks(core, "nobody"), nil)
end)

test("piece costs: the road counts the chain and the Real once", function()
    local core, client = character(11)
    client.reals = 30
    local cache = {}
    local function facts(id)
        cache[id] = cache[id] or Road.facts(core, id)
        return cache[id]
    end
    local road = Road.order({ 226773, 226777, 226776, 272437, 272430 }, facts, function()
        return {}
    end, 60)
    -- The last part of the chain asks for a reputation too: a row of its own.
    equal(#road.meanwhile, 3)
    local rows = {}
    for _, row in ipairs(road.meanwhile) do
        rows[row.group] = row
    end
    equal(#rows.chain.pieces, 3)
    equal(#rows.reals.pieces, 2)
    equal(rows.reals.missing, 145)
    -- The pieces of the first set are steps of their dungeons.
    equal(rows.standing.standing.faction, 529)
    equal(rows.standing.chain, true)
    local targets, raised = 0, false
    for _, step in ipairs(road.steps) do
        assert(step.dungeon)
        equal(step.reals, Costs.realsIn(step.dungeon))
        raised = raised or step.raises ~= nil and step.raises[1] == "Argent Dawn"
        for _, fact in ipairs(step.pieces) do
            targets = targets + (fact.target and 1 or 0)
        end
    end
    equal(targets, 3)
    assert(raised)
    -- The rows kept for a while are not changed by the count.
    equal(cache[226773].pieces, nil)
    equal(cache[272437].need, nil)
end)

test("no list asks for two Undermine trinkets: only one can be worn", function()
    local undermine = { [272437] = true, [272438] = true, [272439] = true, [272440] = true }
    for _, lists in ipairs({ addon.PreRaidData.lists, addon.PreRaidData.raid }) do
        for build, list in pairs(lists) do
            local count = 0
            for _, id in ipairs(list) do
                count = count + (undermine[id] and 1 or 0)
            end
            assert(count <= 1, build)
        end
    end
end)

-- Every build whose list has a piece of the second set, for a new character.
test("piece costs: what is handed in is never shown as the piece to wear, for any build", function()
    local Data, Parts = addon.PreRaidData, addon.WishParts
    local seen, builds = 0, 0
    for _, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local core = character(classID)
        for _, build in ipairs(addon.BisRoad.builds(core)) do
            builds = builds + 1
            for _, list in ipairs({ Data.lists[build], Data.raid[build] }) do
                local ids, wanted = {}, {}
                for _, id in ipairs(list) do
                    if id ~= 0 then
                        ids[#ids + 1], wanted[id] = id, true
                    end
                end
                local road = Road.order(ids, function(id)
                    return Road.facts(core, id)
                end, function()
                    return {}
                end, 60)
                for _, step in ipairs(road.steps) do
                    local handIn = 0
                    for _, fact in ipairs(step.pieces) do
                        assert(wanted[Parts.final(fact)], build)
                        if fact.target then
                            local cost = Road.facts(core, fact.target).cost
                            -- The piece of the first set of the same class.
                            equal(cost.class, classID)
                            equal(cost.first, fact.id)
                            handIn, seen = handIn + 1, seen + 1
                        else
                            assert(wanted[fact.id], build)
                        end
                    end
                    local text = Parts.gives(step, true)
                    if handIn == #step.pieces then
                        assert(text:find("da consegnare per il set", 1, true), text)
                    elseif handIn > 0 then
                        assert(text:find("per te", 1, true) and text:find("da consegnare", 1, true), text)
                    else
                        equal(text, Parts.forYou(#step.pieces))
                    end
                end
            end
        end
    end
    local total = 0
    for _ in pairs(Data.lists) do
        total = total + 1
    end
    equal(builds, total)
    assert(seen > 80, seen)
end)

test(
    "piece costs: a piece of the sets of the raids asks for what the boss leaves and for a dungeon",
    function()
        local Sets, Dungeons = addon.PieceCostData.raidSets, addon.DungeonData
        local function holds(list, id)
            for _, value in ipairs(list or {}) do
                if value == id then
                    return true
                end
            end
            return false
        end
        for _, part in ipairs(Sets.parts) do
            local raid, classes = Dungeons.instances[part.raid], {}
            assert(raid.raid, part.raid)
            for group, token in ipairs(part.tokens) do
                assert(holds(raid.bosses[part.boss], token), token)
                assert(part.quests[group], part.slot)
            end
            for _, item in ipairs(part.items) do
                local instance = Dungeons.instances[item.dungeon]
                assert(instance.bosses[item.boss] and Dungeons.bossNames[item.boss], item.name)
            end
            for _, row in ipairs(addon.WorldGear.list(part.slot)) do
                local set = Costs.raidPiece(row.id)
                if set then
                    classes[tonumber(row.classes, 16)] = true
                end
            end
            for class in pairs(Sets.groups) do
                assert(classes[class], part.slot .. class)
            end
        end
        equal(Costs.raidPiece(278957), nil)

        -- A Mage and the helm: Onyxia, the token, the quest, two things of Blackrock Spire.
        local core, client = character(8)
        local text, _, way = titles(core, 280455)
        equal(way.data.dungeon, "onyxiasLair")
        equal(way.effort, "long")
        assert(way.raid)
        for _, part in ipairs({
            "Corrupted Helm of the Warden",
            "Prendi la missione The Eyes of the Spire",
            "Eye of Blackhand",
            "Eye of Drakkisath",
            "Consegna The Eyes of the Spire",
        }) do
            has(text, part)
        end
        -- The road takes it from the raid, and what the boss leaves is a best piece too.
        local fact = Road.facts(core, 280455, true)
        equal(fact.raid, "onyxiasLair")
        equal(fact.npc, 10184)
        equal(PreRaid.pieces("mageArcane")[279031], "raid")
        equal(PreRaid.pieces("mageArcane")[279032], nil)

        -- With it in the bags nobody goes back to the raid: the quest, then the dungeon.
        client.items[279031], client.items[285808] = 1, 1
        local _, steps, near = titles(core, 280455)
        local state = {}
        for _, step in ipairs(steps) do
            state[step.title] = step.state
        end
        equal(state["Procurati Corrupted Helm of the Warden"], "done")
        equal(state["Procurati Eye of Blackhand"], "done")
        equal(state["Procurati Eye of Drakkisath"], "todo")
        equal(Steps.read(core, 280455).next.title, "Prendi la missione The Eyes of the Spire")
        equal(near.data.dungeon .. " " .. near.data.name, "upperBlackrockSpire General Drakkisath")
        equal(near.effort, "short")
        assert(not near.raid)
        fact = Road.facts(core, 280455, true)
        equal(fact.dungeon, "upperBlackrockSpire")
        equal(fact.raid, nil)
        -- With everything only the hand-in is left, and after it nothing: the quest is there once.
        client.items[285868], client.taken[98970] = 1, true
        equal(select(3, titles(core, 280455)).data.questID, 98970)
        equal(Steps.read(core, 280455).next.title, "Consegna The Eyes of the Spire")
        client.done[98970] = true
        equal(#Steps.ways(core, 280455), 0)

        local facts = addon.ItemSources.describe(core, 280455, way.data).facts
        equal(facts[2][2] or facts[2].value, "Corrupted Helm of the Warden")
    end
)

test("piece costs: what the character owns is no best piece of the loot any more", function()
    local core, client = character(8)
    local build = "mageArcane"
    local view = setmetatable({
        core = core,
        bestPieces = function()
            return PreRaid.pieces(build), build
        end,
    }, { __index = addon.CalendarView })
    addon.Squads.of(core).fit = function()
        return { build = build }
    end
    -- In the reserves and, the same, in the windows of the loot.
    local function best(id, raid)
        local listed = false
        for _, entry in ipairs(view:reserveEntries({ rules = { raid = raid } }, "best")) do
            listed = listed or entry.id == id and entry.best
        end
        equal(addon.LootFit.own(core, id) == "bis", listed)
        return listed
    end
    local corrupted, helm, other = 279031, 280455, 278226
    equal(best(279032, "onyxiasLair"), false)
    -- Who rolls for it is known without the tooltip of the client.
    for class, group in pairs(addon.PieceCostData.raidSets.groups) do
        equal(addon.LootFit.usable(core.platform, corrupted, class), group == 1)
    end
    -- The corrupted piece itself, or the helm it becomes.
    for _, id in ipairs({ corrupted, helm }) do
        equal(best(corrupted, "onyxiasLair"), true)
        client.items[id] = 1
        equal(best(corrupted, "onyxiasLair"), false)
        client.items[id] = nil
    end
    -- Handed in for another version of the piece.
    client.done[98970] = true
    equal(best(corrupted, "onyxiasLair"), false)
    equal(best(other, "hyjalSummit"), true)
    client.items[other] = 1
    equal(best(other, "hyjalSummit"), false)
end)

test("piece costs: a recipe without an item of its own says where it is learned", function()
    local core = character(8)
    for spell, row in pairs(addon.PieceCostData.recipes) do
        local source = addon.RecipeSources.of({ spell = spell }, core)
        assert(source and source.name == row.name, spell)
    end
    local way, Gear = Steps.ways(core, 15802)[1], addon.WorldGear
    local profession, found = Gear.profession, nil
    Gear.profession = function(_, id)
        return { id = id, rank = 300 }
    end
    for _, fact in ipairs(addon.ItemSources.describe(core, 15802, way.data).facts) do
        local text = type(fact) == "string" and fact or fact[2] or ""
        found = found or text:find("Sacred Cloth, Felwood, Timbermaw Hold · ", 1, true)
    end
    Gear.profession = profession
    assert(found)
end)

test("a piece of no boss says the common enemies, one of a chest says to look for it", function()
    local core = character(1)
    local seen = {}
    for _, dungeon in ipairs(addon.DungeonCatalogue.journal()) do
        for id, groups in pairs(addon.DungeonCatalogue.lootGroups(dungeon.key).sources) do
            local kind = groups[1].kind
            if not groups[2] and not Costs.raidPiece(id) and not seen[kind] then
                local source = addon.RewardEquipmentReader.dungeonSources(dungeon.key, id, "unknown")[1]
                local steps = Steps.build(core, id, { kind = "dungeon", data = source })
                seen[kind] = steps[#steps - 1].title
            end
        end
    end
    equal(seen.zone, L.itemStepTrash)
    assert(seen.container:find("^" .. L.itemStepOpen:format("")), seen.container)
    assert(seen.boss:find("^" .. L.itemStepDefeat:format("")), seen.boss)
end)
