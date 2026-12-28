local _, addon = ...
local display = addon.Widgets.display
-- The step guide of a piece of equipment: from what the character has now to
-- the piece worn, for each way to get it. It works from the item alone, so a
-- followed piece is there also before the equipment page read anything.
-- A step asks for an action by name; the page knows what each one opens.
local Steps = {}
addon.ItemSteps = Steps

local slotOf = {
    INVTYPE_HEAD = "HeadSlot",
    INVTYPE_NECK = "NeckSlot",
    INVTYPE_SHOULDER = "ShoulderSlot",
    INVTYPE_CLOAK = "BackSlot",
    INVTYPE_CHEST = "ChestSlot",
    INVTYPE_ROBE = "ChestSlot",
    INVTYPE_WRIST = "WristSlot",
    INVTYPE_HAND = "HandsSlot",
    INVTYPE_WAIST = "WaistSlot",
    INVTYPE_LEGS = "LegsSlot",
    INVTYPE_FEET = "FeetSlot",
    INVTYPE_FINGER = "Finger0Slot",
    INVTYPE_TRINKET = "Trinket0Slot",
    INVTYPE_WEAPON = "MainHandSlot",
    INVTYPE_2HWEAPON = "MainHandSlot",
    INVTYPE_WEAPONMAINHAND = "MainHandSlot",
    INVTYPE_WEAPONOFFHAND = "SecondaryHandSlot",
    INVTYPE_HOLDABLE = "SecondaryHandSlot",
    INVTYPE_SHIELD = "SecondaryHandSlot",
    INVTYPE_RANGED = "RangedSlot",
    INVTYPE_RANGEDRIGHT = "RangedSlot",
    INVTYPE_THROWN = "RangedSlot",
    INVTYPE_RELIC = "RangedSlot",
}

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

local function add(list, title, meta, done, ...)
    list[#list + 1] = { title = title, meta = meta, state = done and "done" or "todo", actions = { ... } }
end

local function levelStep(core, list, needed)
    local own = level(core)
    if needed and needed > 1 and own then
        add(list, addon.L.itemStepLevel:format(needed), addon.L.itemStepLevelNow:format(own), own >= needed)
    end
end

local function joined(...)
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

function builders.dungeon(core, id, source, list, needed)
    local L = addon.L
    local instance = addon.DungeonData.instances[source.dungeon]
    local name = display(addon.DungeonCatalogue.name(core.platform, source.dungeon) or "")
    local low, high = instance.level and instance.level[1], instance.level and instance.level[2]
    levelStep(core, list, math.max(needed or 0, low or 0))
    accessStep(core, list, source.dungeon)
    add(
        list,
        (instance.raid and L.itemStepRaid or L.itemStepGroup):format(name),
        low and high and L.itemStepLevels:format(low, high) or nil,
        false,
        { "group", source.dungeon },
        { "dungeon", source.dungeon }
    )
    local chance = addon.ItemSources.dungeonChance(id, source)
    local times = chance and math.max(1, math.floor(10000 / chance + 0.5))
    add(
        list,
        L.itemStepDefeat:format(display(addon.GameNames.source(source))),
        times and (times > 1 and L.itemStepChance:format(times) or L.itemStepAlways) or L.itemStepRetry,
        false
    )
end

local function buyStep(core, id, source, list, entry)
    local Sources, L = addon.ItemSources, addon.L
    local npc, price = Sources.merchant(entry, source)
    if not npc then
        return
    end
    price = core.prices and core.prices:reward(id) or price
    local zone = Sources.zoneName(core, npc.place and npc.place.map) or source.zone
    local cost = price > 0 and core.prices and core.prices:money(price)
    local name = Sources.creatureName(npc)
    add(
        list,
        L.itemStepBuy:format(name),
        joined(zone, cost),
        false,
        npc.place and { "map", Sources.withName(npc.place, name) }
    )
end

function builders.vendor(core, id, source, list, needed, entry)
    levelStep(core, list, needed)
    buyStep(core, id, source, list, entry)
end

function builders.reputation(core, id, source, list, needed, entry)
    local L = addon.L
    levelStep(core, list, needed)
    local wanted = source.rank and addon.HomeAdvice.standingName(source.rank)
    local now = source.standing and addon.HomeAdvice.standingName(source.standing)
    add(
        list,
        L.itemStepStanding:format(wanted or "", display(source.name)),
        now and L.howToStandingNow:format(now) or nil,
        source.state == "ready",
        { "reputation", source.number }
    )
    buyStep(core, id, source, list, entry)
end

function builders.quest(core, _, source, list, _, _)
    local L, Sources, platform = addon.L, addon.ItemSources, core.platform
    local quest = Sources.quest(source.questID)
    levelStep(core, list, quest and quest.level)
    local first, count = Sources.nextQuest(platform, source.questID)
    local log = platform.api.C_QuestLog
    local taken = log and platform:read(log.IsOnQuest, first) == true
    local place = addon.QuestPlaces.start(first)
    local giver = place and place.npc and display(addon.GameNames.npc(place.npc))
    local zone = Sources.zoneName(core, place and place.map) or source.zone
    local own = Sources.questName(source.questID, source.name)
    if count > 0 then
        add(
            list,
            count == 1 and L.itemStepBeforeOne or L.itemStepBefore:format(count),
            joined(L.itemStepFirst:format(Sources.questName(first)), giver, zone),
            false,
            { "quest", first }
        )
        add(list, L.itemStepTake:format(own), nil, false)
    else
        add(list, L.itemStepTake:format(own), joined(giver, zone), taken, { "quest", first })
    end
    add(list, L.itemStepFinish:format(own), L.itemStepReward, false)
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
            npc.place and { "map", Sources.withName(npc.place, name) }
        )
    end
end

local function materials(core, craft)
    local platform = core.platform
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local texts, ready = {}, true
    for _, material in ipairs(craft.materials) do
        local held = count and platform:read(count, material.id, true)
        held = addon.isInteger(held, 0, 10000000) and held or 0
        ready = ready and held >= material.count
        local name = addon.NameCatalog.itemName(platform, material.id)
        texts[#texts + 1] = ("%d/%d %s"):format(
            math.min(held, material.count),
            material.count,
            display(name or "?")
        )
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
        add(list, L.itemStepRecipe, craft.trained and L.howToTrainer:format(craft.name) or nil, false)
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
end
builders.craft = builders.recipe

function builders.world(core, id, source, list, needed, entry)
    local L, Sources = addon.L, addon.ItemSources
    levelStep(core, list, needed)
    local tradable = addon.EquipmentChoices.tradable(id)
    local random = source.letter == "w" and Sources.fact(entry, "w")
    if random then
        if tradable then
            add(list, L.itemStepAuction, money(core, id) or L.itemStepAuctionHint, false)
        end
        local low, high = random[1]:match("(%d+)%-(%d+)")
        local zones = {}
        for map in random[2]:gmatch("%d+") do
            zones[#zones + 1] = Sources.zoneName(core, tonumber(map))
        end
        add(
            list,
            tradable and L.itemStepOrHunt or L.itemStepHunt,
            joined(Sources.levels(tonumber(low), tonumber(high)), table.concat(zones, ", ")),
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
    return facts and slotOf[facts.invType]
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
        if build and data then
            build(core, id, data, list, needed, addon.ItemSources.read(id))
        end
    end
    add(list, L.itemStepWear, nil, owned == "worn")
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
