local _, addon = ...
local display = addon.Widgets.display
-- The step guide of a piece of equipment: from what the character has now to
-- the piece worn, for each way to get it. It works from the item alone, so a
-- followed piece is there also before the equipment page read anything.
-- A step asks for an action by name; the page knows what each one opens.
local Steps = {}
addon.ItemSteps = Steps

local function level(core)
    local members = core.roster and core.roster.members
    local member = members and members[core.character]
    return member and type(member.level) == "number" and member.level or nil
end

local worldRows
local function worldRow(id)
    if not worldRows then
        worldRows = {}
        for name in pairs(addon.WorldGearData.items) do
            for _, row in ipairs(addon.WorldGear.list(name)) do
                worldRows[row.id] = row
            end
        end
    end
    return worldRows[id]
end

-- The quest of a dungeon that gives a piece the world catalogue does not have.
local questOf
local function dungeonQuest(core, id)
    if not questOf then
        questOf = {}
        for quest, row in pairs(addon.DungeonData.quests) do
            for _, items in pairs({ row.choice or {}, row.reward or {} }) do
                for _, item in ipairs(type(items) == "table" and items or { items }) do
                    questOf[item] = math.min(questOf[item] or quest, quest)
                end
            end
        end
    end
    local quest = questOf[id]
    if not quest or addon.PieceCosts.finished(core, quest) then
        return nil
    end
    return {
        key = ("quest:%d:%d"):format(quest, id),
        kind = "quest",
        state = "unknown",
        letter = "q",
        number = quest,
        questID = quest,
        name = addon.DungeonData.quests[quest].name,
    }
end

--- The known sources of an item, as the equipment scan shows them.
function Steps.sources(core, id)
    local list = {}
    for _, entry in ipairs(addon.DungeonCatalogue.journal()) do
        for _, source in ipairs(addon.RewardEquipmentReader.dungeonSources(entry.key, id, "unknown")) do
            list[#list + 1] = source
        end
    end
    local row = worldRow(id)
    for code in (row and row.sources or ""):gmatch("[^,]+") do
        list[#list + 1] = addon.WorldGear.source(core, id, code)
    end
    if #list == 0 and not row then
        list[1] = dungeonQuest(core, id)
    end
    return list
end

--- The ways to get an item, the easiest first (EquipmentChoices).
function Steps.ways(core, id)
    local routes = {}
    for _, source in ipairs(Steps.sources(core, id)) do
        routes[#routes + 1] = { kind = source.kind, data = source }
    end
    if #routes == 0 then
        return {}
    end
    return addon.EquipmentChoices.ways(core, {
        comparisonResult = { item = { id = id } },
        pilotSources = routes,
    })
end

local builders = {}

local function requiredLevel(core, id)
    local row = worldRow(id)
    if row then
        return row.needs
    end
    local platform = core.platform
    local info = platform.api.C_Item and platform.api.C_Item.GetItemInfo
    if type(info) ~= "function" then
        return nil
    end
    local ok, _, _, _, _, needed = pcall(info, id)
    needed = ok and platform:plain(needed)
    return type(needed) == "number" and needed or nil
end

local function money(core, id)
    local seen = core.prices and core.prices:auction(id)
    return seen and addon.L.howToAuctionPrice:format(core.prices:money(seen.price)) or nil
end

local joined
local function add(list, title, meta, done, ...)
    list[#list + 1] = { title = title, meta = meta, state = done and "done" or "todo", actions = { ... } }
end

-- The step of one quest: what to do now for it and how it stands. Only what is
-- already done is behind.
local function questStep(list, lead, ...)
    add(list, lead.title, joined(lead.meta, ...), lead.stage == "done", lead.caption and {
        "quest",
        lead.id,
        lead.caption,
    })
    list[#list].note = lead.state
    return list[#list]
end

-- What is under a title, one line under the other.
local function stacked(...)
    local lines = {}
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        for _, line in ipairs(type(value) == "table" and value or { value }) do
            lines[#lines + 1] = line ~= "" and line or nil
        end
    end
    return lines[1] and table.concat(lines, "\n") or nil
end

-- A quest that waits for what comes before it: who gives it, when no step says
-- it already, where it is done and what it asks for.
local function laterStep(platform, list, id, name, take, ...)
    local Lead, L = addon.QuestLead, addon.L
    local from, back = Lead.people(platform, id, take)
    add(list, L.itemStepFinish:format(name), stacked(from, Lead.work(platform, id), back, ...), false)
    list[#list].note, list[#list].waiting = L.dungeonQuestStates.later, true
end

-- The step of a quest to do now and, in the journal, what it asks for too.
local function nowStep(platform, list, lead, ...)
    questStep(list, lead)
    local step = list[#list]
    step.meta = stacked(step.meta, lead.stage == "active" and addon.QuestLead.work(platform, lead.id), ...)
    return step
end

-- Quests with a line of their own, and names on the line of the others.
local shownQuests, shownNames = 3, 6

-- The names of the quests from `first` on, each once: chains repeat them.
local function questNames(platform, ids, first)
    local names, seen, others = {}, {}, {}
    for index = first, #ids do
        local name = addon.QuestLead.name(platform, ids[index])
        if name and not seen[name] then
            if #names < shownNames then
                seen[name] = true
                names[#names + 1] = name
            else
                others[#others + 1] = name
            end
        end
    end
    if #others == 1 then
        names[#names + 1] = others[1]
    end
    local text = table.concat(names, ", ")
    return #others > 1 and addon.L.itemStepNames:format(text, #others) or text
end

-- The quests that come before the one with the reward, each with its state.
local function beforeSteps(core, list, waiting, passed)
    local L, Lead, platform = addon.L, addon.QuestLead, core.platform
    if #passed > shownQuests then
        add(list, L.itemStepPassed:format(#passed), questNames(platform, passed, 1), true)
        list[#list].note = L.itemStepPassedNote
    else
        for _, id in ipairs(passed) do
            add(list, Lead.name(platform, id) or L.questUnnamed, nil, true)
            list[#list].note = L.dungeonQuestStates.done
        end
    end
    local shown = #waiting > shownQuests + 1 and shownQuests or #waiting
    for index = 1, shown do
        local row = waiting[index]
        if row.open then
            local lead = Lead.read(platform, row.id)
            nowStep(platform, list, lead)
            if lead.stage == "offer" then
                laterStep(platform, list, row.id, lead.name)
            end
        else
            laterStep(platform, list, row.id, Lead.name(platform, row.id) or L.questUnnamed, true)
        end
    end
    if #waiting > shown then
        local ids = {}
        for index, row in ipairs(waiting) do
            ids[index] = row.id
        end
        add(list, L.itemStepMore:format(#waiting - shown), questNames(platform, ids, shown + 1), false)
        list[#list].note, list[#list].waiting = L.dungeonQuestStates.later, true
    end
end

local function levelStep(core, list, needed, words)
    local own = level(core)
    if needed and needed > 1 and own then
        words = words or addon.L.itemStepLevel
        add(list, words:format(needed), addon.L.itemStepLevelNow:format(own), own >= needed)
    end
end

-- The level of the quests and, when it comes after them, the one to wear the
-- piece: who has both reads one step, the others the second where it counts.
-- Returns what adds the second.
local function levelSteps(core, list, quests, needed)
    local own = level(core)
    quests, needed = quests or 0, needed or 0
    if needed <= quests or own and own >= needed then
        levelStep(core, list, math.max(quests, needed))
        return function() end
    end
    levelStep(core, list, quests)
    return function()
        levelStep(core, list, needed, addon.L.itemStepLevelWear)
    end
end

function joined(...)
    local parts = {}
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if value and value ~= "" then
            parts[#parts + 1] = value
        end
    end
    return parts[1] and table.concat(parts, " · ") or nil
end

-- The key that opens the instance, when it needs one.
local function accessStep(core, list, dungeon)
    for key, instance in pairs(addon.Guides.accessInstances) do
        if instance == dungeon then
            local guide = addon.Guides.of(core):read(addon.Guides.id("access", key))
            if guide then
                add(
                    list,
                    addon.L.itemStepAccess:format(guide.title),
                    not guide.finished and guide.next or nil,
                    guide.finished,
                    { "access", key }
                )
            end
        end
    end
end

-- Into a dungeon or a raid: the level, the key, the group.
local function groupSteps(core, list, dungeon, needed)
    local L = addon.L
    local instance = addon.DungeonData.instances[dungeon]
    local name = display(addon.DungeonCatalogue.name(core.platform, dungeon) or "")
    local low, high = instance.level and instance.level[1], instance.level and instance.level[2]
    levelStep(core, list, math.max(needed or 0, low or 0))
    accessStep(core, list, dungeon)
    add(
        list,
        (instance.raid and L.itemStepRaid or L.itemStepGroup):format(name),
        low and high and L.itemStepLevels:format(low, high) or nil,
        false,
        { "group", dungeon },
        { "dungeon", dungeon }
    )
end

-- A piece of the sets of the raids: what the boss leaves, the quest, what it
-- wants from a dungeon and the hand-in. With what he leaves in the bags nobody
-- has to go back to the raid.
local function raidSetSteps(core, list, set, needed)
    local L, Costs, platform = addon.L, addon.PieceCosts, core.platform
    if Costs.raidStage(core, set) == "boss" then
        groupSteps(core, list, set.part.raid, needed)
    else
        levelStep(core, list, needed)
    end
    local lead = addon.QuestLead.read(platform, set.quest, set.part.quest)
    local function get(item, name, where, ...)
        name = display(addon.NameCatalog.itemName(platform, item) or name)
        add(list, L.itemStepGet:format(name), where, Costs.held(core, item) > 0, ...)
    end
    local boss = display(addon.DungeonCatalogue.bossName(set.part.boss))
    get(set.token.id, set.token.name, L.itemStepRaidToken:format(boss))
    if lead.stage == "offer" then
        questStep(list, lead)
    else
        add(list, L.itemStepTake:format(lead.name), nil, true)
        list[#list].note = L.itemStepTaken
    end
    for _, item in ipairs(set.part.items) do
        local dungeon = display(addon.DungeonCatalogue.name(platform, item.dungeon) or "")
        local who = display(addon.DungeonCatalogue.bossName(item.boss) or "")
        get(
            item.id,
            item.name,
            joined(L.pieceNotes[item.note] or who, dungeon),
            { "group", item.dungeon },
            { "dungeon", item.dungeon }
        )
    end
    if lead.stage == "ready" then
        questStep(list, lead, L.itemStepReward)
    else
        add(list, L.itemStepHandIn:format(lead.name), L.itemStepReward, false)
    end
end

function builders.dungeon(core, id, source, list, needed)
    local L = addon.L
    groupSteps(core, list, source.dungeon, needed)
    local chance = addon.ItemSources.dungeonChance(id, source)
    local times = chance and math.max(1, math.floor(10000 / chance + 0.5))
    -- Besides the bosses: a chest, or the enemies between one boss and the next.
    local from = source.key:match("^dungeon:%w+:(%l+):")
    add(
        list,
        from == "zone" and L.itemStepTrash
            or (from == "container" and L.itemStepOpen or L.itemStepDefeat):format(
                display(addon.GameNames.source(source))
            ),
        times and (times > 1 and L.itemStepChance:format(times) or L.itemStepAlways) or L.itemStepRetry,
        false
    )
end

-- Where a merchant stands, with what he is for.
local function sellerPlace(core, id, npc, name)
    local place = addon.ItemSources.withName(npc.place, name)
    local item = addon.NameCatalog.itemName(core.platform, id)
    place.detail = item and addon.L.itemStepSells:format(display(item)) or nil
    return place
end

local function buyStep(core, id, source, list, entry)
    local Sources, L = addon.ItemSources, addon.L
    local npc, price = Sources.merchant(entry, source)
    if not npc then
        return
    end
    price = core.prices and core.prices:reward(id) or price
    local zone = Sources.zoneName(core, npc.place and npc.place.map) or source.zone
    local asks = addon.PieceCosts.read(core, id, source)
    local cost = asks and asks.kind == "reals" and L.pieceReals:format(asks.price)
        or price > 0 and core.prices and core.prices:money(price)
    local name = Sources.creatureName(npc)
    add(
        list,
        L.itemStepBuy:format(name),
        joined(zone, cost),
        false,
        npc.place and { "map", sellerPlace(core, id, npc, name), L.itemStepSeller }
    )
end

-- The points a reputation still wants, and what raises it now.
local function standingSteps(core, list, faction, name, rank, ready)
    local L, Advice = addon.L, addon.HomeAdvice
    local way = addon.PieceCosts.standing(core, faction, rank)
    ready = ready or way ~= nil and way.ready
    local now = way and L.howToStandingNow:format(Advice.standingName(way.now))
    add(
        list,
        L.itemStepStanding:format(Advice.standingName(rank), display(name)),
        not ready and way and joined(now, L.itemStepPoints:format(Advice.number(way.missing))) or now,
        ready,
        { "reputation", faction }
    )
    if not ready and way and way.next then
        add(list, L.itemStepRaise:format(display(way.next)), way.hint and display(way.hint), false)
    end
    return way
end

-- One quest of the chain: which one, what it wants, where it is taken.
local function chainStep(core, list, cost, own)
    local L, state = addon.L, cost.state
    local lead = addon.QuestLead.read(core.platform, state.id, state.quest.name)
    local step = questStep(
        list,
        lead,
        L.itemStepChainAt:format(state.index, state.total),
        L.pieceChainNeeds[state.index]
    )
    step.title = own and L.itemStepHandIn:format(lead.name) or L.itemStepChain:format(lead.name)
end

-- The second set: the piece of the first one, the reputation of the last part,
-- the quest to do now, the hand-in. Who chose another version at the hand-in
-- buys this one when the chain is over.
local function chainSteps(core, id, source, list, entry, cost)
    local L, Data, state = addon.L, addon.PieceCostData.chain, cost.state
    if not cost.passed and not state.over then
        local ways = not cost.firstHeld and Steps.ways(core, cost.first)
        local way = ways and ways[1]
        local data = way and type(way.data) == "table" and way.data
        local name = addon.NameCatalog.itemName(core.platform, cost.first)
        add(
            list,
            L.itemStepFirstSet:format(display(name or L.itemStepFirstSetPiece)),
            data
                    and joined(
                        data.dungeon and data.name and display(addon.GameNames.source(data)),
                        addon.EquipmentChoices.place(core, cost.first, way)
                    )
                or nil,
            cost.firstHeld,
            data and data.dungeon and { "group", data.dungeon },
            data and data.dungeon and { "dungeon", data.dungeon }
        )
    end
    if state.over then
        add(list, L.itemStepChainDone, nil, true)
        return buyStep(core, id, source, list, entry)
    end
    local asks
    for index, quest in ipairs(Data.quests) do
        asks = asks or quest.standing and index
    end
    if state.index <= asks and (cost.part == 4 or cost.passed) then
        standingSteps(core, list, Data.faction, Data.factionName, Data.rank)
    end
    chainStep(core, list, cost, cost.turnIn)
    if cost.passed then
        add(list, L.itemStepChainEnd, L.itemStepChainOther, false)
        return buyStep(core, id, source, list, entry)
    elseif not cost.turnIn then
        for index, quest in ipairs(Data.quests) do
            if quest.part == cost.part then
                add(
                    list,
                    L.itemStepHandIn:format(
                        display(addon.GameNames.quest(quest.byClass[cost.class], quest.name))
                    ),
                    joined(L.itemStepChainAt:format(index, state.total), L.itemStepChainChoose),
                    false
                )
            end
        end
    end
end

local function realSteps(core, id, source, list, entry, cost, needed)
    local L, Data = addon.L, addon.PieceCostData.reals
    local wear = levelSteps(core, list, Data.level, needed)
    if not cost.ready then
        questStep(list, addon.QuestLead.read(core.platform, Data.quest, Data.questName), L.itemStepRealsQuest)
    end
    local rich = {}
    for index, key in ipairs(addon.PieceCosts.richest()) do
        if index <= 3 then
            rich[index] = ("%s %d"):format(
                display(addon.DungeonCatalogue.name(core.platform, key) or ""),
                addon.PieceCosts.realsIn(key)
            )
        end
    end
    add(
        list,
        L.itemStepReals:format(cost.price),
        cost.ready and L.pieceRealsHave:format(cost.have)
            or joined(
                L.itemStepRealsLeft:format(cost.have or 0, cost.missing),
                L.itemStepRealsWhere:format(table.concat(rich, ", "))
            ),
        cost.ready
    )
    -- The Real can be put aside before the piece can be worn.
    wear()
    buyStep(core, id, source, list, entry)
end

function builders.vendor(core, id, source, list, needed, entry)
    local cost = addon.PieceCosts.read(core, id, source)
    if cost and cost.kind == "chain" then
        local wear = levelSteps(core, list, addon.PieceCostData.chain.level, needed)
        chainSteps(core, id, source, list, entry, cost)
        return wear()
    end
    if cost then
        return realSteps(core, id, source, list, entry, cost, needed)
    end
    levelStep(core, list, needed)
    buyStep(core, id, source, list, entry)
end

function builders.reputation(core, id, source, list, needed, entry)
    levelStep(core, list, needed)
    if source.rank then
        standingSteps(core, list, source.number, source.name, source.rank, source.state == "ready")
    end
    buyStep(core, id, source, list, entry)
end

function builders.quest(core, _, source, list, needed)
    local L, Sources, platform = addon.L, addon.ItemSources, core.platform
    local quest = Sources.quest(source.questID)
    -- The quests can be done before the piece can be worn.
    local wear = levelSteps(core, list, quest and quest.level, needed)
    local waiting, passed = Sources.chain(platform, source.questID)
    local lead = addon.QuestLead.read(platform, source.questID, source.name)
    local cost = addon.PieceCosts.quest(core, source.questID)
    if cost and cost.row.item then
        local name = addon.NameCatalog.itemName(platform, cost.row.item) or cost.row.name
        add(
            list,
            L.itemStepGet:format(display(name)),
            joined(("%d/%d"):format(cost.held, cost.row.count), L.pieceNotes[cost.row.note]),
            cost.ready
        )
    end
    beforeSteps(core, list, waiting, passed)
    local offer = lead.stage == "offer"
    if #waiting > 0 then
        add(list, L.itemStepTake:format(lead.name), lead.meta, false)
        list[#list].note, list[#list].waiting = L.dungeonQuestStates.later, true
    elseif offer then
        questStep(list, lead)
    else
        add(list, L.itemStepTake:format(lead.name), nil, true)
        list[#list].note = L.itemStepTaken
    end
    if cost and cost.row.event then
        add(list, L.itemStepFair, cost.open and L.itemStepFairOpen or L.itemStepFairClosed, cost.open)
    end
    local note = cost and not cost.row.item and L.pieceNotes[cost.row.note]
    if offer then
        laterStep(platform, list, lead.id, lead.name, false, note, L.itemStepReward)
    else
        local open = lead.stage ~= "done"
        nowStep(platform, list, lead, open and note, open and L.itemStepReward)
    end
    wear()
end

function builders.pvp(core, id, source, list, needed, entry)
    local L, Sources = addon.L, addon.ItemSources
    levelStep(core, list, needed)
    local gear = Sources.fact(entry, "p")
    if not gear then
        return buyStep(core, id, source, list, entry)
    end
    local rank, honor, npc = tonumber(gear[2]), tonumber(gear[3]), Sources.creature(gear[1])
    if rank > 0 then
        add(list, L.itemStepRank:format(rank), nil, false)
    end
    add(list, L.itemStepHonor:format(addon.HomeAdvice.number(honor)), nil, false)
    if npc then
        local name = Sources.creatureName(npc)
        add(
            list,
            L.itemStepBuy:format(name),
            Sources.zoneName(core, npc.place and npc.place.map),
            false,
            npc.place and { "map", sellerPlace(core, id, npc, name), L.itemStepSeller }
        )
    end
end

local function materials(core, craft)
    local texts, ready = {}, true
    for index, row in ipairs(addon.ItemSources.materials(core, craft)) do
        ready = ready and row.held == row.count
        texts[index] = ("%d/%d %s"):format(row.held, row.count, row.name)
    end
    return table.concat(texts, ", "), ready and #texts > 0
end

function builders.recipe(core, id, source, list, needed)
    local L, Sources = addon.L, addon.ItemSources
    local craft = Sources.craft(core, id, source)
    levelStep(core, list, needed)
    if not craft then
        return
    end
    local needs, ready = materials(core, craft)
    if craft.state ~= "yes" and not addon.EquipmentChoices.tradable(id) then
        add(
            list,
            L.itemStepProfession:format(craft.name, craft.rank),
            craft.own and L.howToRankNow:format(craft.own) or L.itemStepNoProfession:format(craft.name),
            craft.own ~= nil and craft.own >= craft.rank,
            { "profession", craft.profession }
        )
        local Recipes = addon.RecipeSources
        local from = Recipes.text(Recipes.of({ item = craft.patterns[1], spell = craft.spell }, core))
        add(list, L.itemStepRecipe, craft.trained and L.howToTrainer:format(craft.name) or from, false)
    end
    if needs ~= "" then
        add(list, L.itemStepMaterials, needs, ready)
    end
    if craft.state == "yes" or not addon.EquipmentChoices.tradable(id) then
        add(
            list,
            L.itemStepCraft:format(craft.name),
            nil,
            false,
            craft.state == "yes" and { "profession", craft.profession }
        )
        return
    end
    local makers = Sources.makers(core, craft)
    add(
        list,
        L.itemStepAsk:format(craft.name),
        makers ~= "" and L.itemStepMakers:format(makers) or L.itemStepNoMakers,
        false,
        { "order", id }
    )
    add(list, L.itemStepOrAuction, money(core, id) or L.itemStepAuctionHint, false)
end
builders.craft = builders.recipe

function builders.world(core, id, source, list, needed, entry)
    local L, Sources = addon.L, addon.ItemSources
    levelStep(core, list, needed)
    local tradable = addon.EquipmentChoices.tradable(id)
    local random = Sources.random(entry, source)
    if random then
        if tradable then
            add(list, L.itemStepAuction, money(core, id) or L.itemStepAuctionHint, false)
        end
        add(
            list,
            tradable and L.itemStepOrHunt or L.itemStepHunt,
            joined(Sources.levels(random.low, random.high), Sources.zones(core, random.maps)),
            false,
            { "source", source }
        )
        return
    end
    for _, row in ipairs(Sources.drops(entry, source)) do
        local place, name = row.from.place, Sources.dropName(row)
        add(
            list,
            (row.hostile and L.itemStepDefeat or L.itemStepOpen):format(name),
            joined(
                Sources.zoneName(core, place and place.map) or source.zone,
                row.chance and L.itemStepPercent:format(row.chance)
            ),
            false,
            { "source", source }
        )
    end
    if tradable then
        add(list, L.itemStepOrAuction, money(core, id) or L.itemStepAuctionHint, false)
    end
end

function builders.event(_, _, source, list)
    add(list, display(source.name or ""), source.detail, false)
end

function builders.artisan(_, _, way, list)
    local L = addon.L
    add(list, L.itemStepOrder:format(display(way.who)), L.itemStepOrderHint, false, { "choice", way.choice })
end

function builders.guild(_, _, way, list)
    local L = addon.L
    add(list, L.itemStepWrite:format(display(way.who)), L.itemStepWriteHint, false, { "choice", way.choice })
end

--- Whether the piece is worn, or somewhere among the character's things.
function Steps.owned(core, id)
    local profile = core.profiles and core.profiles:localProfile(core.character)
    for _, row in pairs(profile and profile.equipment or {}) do
        if type(row) == "table" and row.id == id then
            return "worn"
        end
    end
    local platform = core.platform
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local function held(bank)
        local amount = count and platform:read(count, id, bank)
        return addon.isInteger(amount, 1, 10000000)
    end
    return held(false) and "bags" or held(true) and "bank" or nil
end

--- The slot an item goes in, from what the client knows of it.
function Steps.slot(core, id)
    local facts = addon.DungeonCatalogue.itemFacts(core.platform, id)
    local slots = facts and addon.Upgrade.slotOptions(facts.invType)
    return slots and slots[1]
end

--- The steps of one way, the last one always wearing the piece.
function Steps.build(core, id, way)
    local L, list = addon.L, {}
    local owned = Steps.owned(core, id)
    local needed = requiredLevel(core, id)
    if owned then
        add(list, L.itemStepHave, owned == "bank" and L.itemStepInBank or nil, true)
    elseif way then
        local data = way.who and way or way.data
        local build = builders[way.who and (way.kind == "guild" and "guild" or "artisan") or way.kind]
        local set = addon.PieceCosts.raidPiece(id)
        if set then
            raidSetSteps(core, list, set, needed)
        elseif build and data then
            build(core, id, data, list, needed, addon.ItemSources.read(id))
        end
    end
    local own = level(core)
    local ready = owned == "bags" and own and own >= (needed or 1)
    add(list, L.itemStepWear, nil, owned == "worn", ready and { "wear", id } or nil)
    return list, owned
end

--- The guide of an item: its steps and how far they are.
function Steps.read(core, id, ways)
    ways = ways or Steps.ways(core, id)
    local steps, owned = Steps.build(core, id, ways[1])
    local guide = { id = id, ways = ways, way = ways[1], steps = steps, total = #steps, done = 0 }
    for _, step in ipairs(steps) do
        guide.done = guide.done + (step.state == "done" and 1 or 0)
        guide.next = guide.next or step.state ~= "done" and step or nil
    end
    guide.finished = owned == "worn"
    guide.owned = owned
    return guide
end

--- The picture of a guide: the dungeon, the faction, the profession or the
--- zone the piece comes from.
function Steps.subject(core, id, way)
    local Art = addon.Art
    local data = way and type(way.data) == "table" and way.data or {}
    if data.dungeon then
        return Art.dungeonSubject(data.dungeon)
    end
    local file = way and way.kind == "reputation" and Art.reputationFile(data.number)
    if file then
        return { file = file }
    elseif way and way.kind == "recipe" and data.number then
        return { file = Art.professionPicture(data.number) }
    end
    local how = way and not way.who and addon.ItemSources.describe(core, id, data)
    if how and how.place and how.place.map then
        return { zone = how.place.map }
    end
    return { file = Art.picture("GuildFire") }
end
