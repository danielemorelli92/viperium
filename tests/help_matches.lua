-- Who the player can help (HelpMatches): the rules of a proposal, on members
-- whose pieces are stubbed at the edge of the comparison service.
local addon, World, equal, test = ...
local Matches = addon.HelpMatches

local function guild(level)
    local world = World.new()
    local mine, other = world:player("Artisan", 1), world:player("Friend", 2)
    mine.classID, mine.level = 11, 60
    other.classID, other.level = 4, level or 52
    local core = world:connect(mine)
    world:connect(other)
    world:step(4)
    local at = core.platform:serverTime()
    local member = assert(core.roster.members[other.guid])
    member.level = other.level
    local remote = addon.Store.remoteProfile(core.guild, other.guid, true)
    remote.equipment = { WristSlot = { id = false, observedAt = at } }
    return core, member, remote, at
end

-- Items by ID: { slot, required level, quality }.
local items = {
    [901] = { "WristSlot", 50, 2, "INVTYPE_WRIST" },
    [902] = { "WristSlot", 48, 3, "INVTYPE_WRIST" },
    [903] = { "WristSlot", 30, 2, "INVTYPE_WRIST" },
    [904] = { "WristSlot", 50, 4, "INVTYPE_WRIST" },
    [905] = { "LegsSlot", 50, 2, "INVTYPE_LEGS" },
}

local function prepare(core, member, worn, recipes, profession)
    local at = core.platform:serverTime()
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    profile.professions = {
        observedAt = at,
        values = {
            { slot = 1, id = profession or 165, name = "P", rank = 300, maximum = 300, observedAt = at },
        },
    }
    local values = {}
    for index, entry in ipairs(recipes) do
        local id = type(entry) == "number" and entry
        values[1000 + index] = {
            name = type(entry) == "string" and entry or "Recipe " .. index,
            observedAt = at,
            output = {
                item = id or nil,
                minimum = 1,
                maximum = 1,
                materials = { { quantity = 4, options = { { id = 77 } } } },
            },
        }
    end
    profile.recipes = { [profession or 165] = { name = "P", values = values } }
    local api = core.platform.api
    api.C_Item = api.C_Item or {}
    api.C_Item.GetItemQualityByID = function(id)
        return items[id] and items[id][3]
    end
    local held = { [77] = 10 }
    api.C_Item.GetItemCount = function(id)
        return held[id] or 0
    end
    local upgrades = core.upgrades
    upgrades.resolve = function(_, input)
        local id = tonumber(input)
        local row = items[id]
        return row and { id = id, minLevel = row[2], invType = row[4], transferable = true } or nil
    end
    upgrades.loadout = function(_, wanted)
        return wanted.guid == member.guid and { equipment = worn, context = {} } or nil
    end
    upgrades.measure = function(_, input)
        local id = tonumber(input)
        return { slot = items[id][1], delta = id - 890, deltaPartial = true, item = { id = id } }
    end
    upgrades.offersChunk = function()
        return nil, {}, 0
    end
    return held
end

local function found(core)
    local service, now = Matches.new(core), core.platform:time() or 0
    for _ = 1, 50 do
        if service:advance(now) then
            break
        end
    end
    assert(not service:working())
    return service:rows(core.platform:serverTime()), service
end

local function bare(level)
    return { minLevel = level or 50, permanentEnchant = { state = "known", value = 0 } }
end

test("help: an empty place gets the best piece the member may wear, never an epic", function()
    local core, member = guild(52)
    prepare(core, member, { WristSlot = false }, { 901, 902, 903, 904 })
    local rows = found(core)
    equal(#rows, 1)
    equal(rows[1].kind, "gear")
    equal(rows[1].slot, "WristSlot")
    -- 903 is too low for a 52 and 904 is epic: the blue one wins.
    equal(rows[1].item, 902)
    equal(rows[1].materials.state, "all")
end)

test("help: under level 50 nothing rare is proposed", function()
    local core, member = guild(49)
    items[902][2] = 45
    prepare(core, member, { WristSlot = false }, { 902 })
    equal(#found(core), 0)
    items[902][2] = 48
end)

test("help: a worn piece counts by the gain for the build, not by its level", function()
    local core, member = guild(52)
    prepare(core, member, { LegsSlot = bare(30) }, { 905 })
    local gain = 1.9
    core.upgrades.measure = function()
        return { slot = "LegsSlot", delta = 15, gainPercent = gain, item = { id = 905 } }
    end
    equal(#found(core), 0)
    gain = 2
    local rows = found(core)
    equal(rows[1].kind, "old")
    equal(rows[1].item, 905)
end)

test("help: kits and enchants fill only the pieces read without one", function()
    local core, member = guild(52)
    local enchanted = { minLevel = 50, permanentEnchant = { state = "known", value = 12 } }
    local unread = { minLevel = 50, permanentEnchant = { state = "missing" } }
    local worn = { ChestSlot = bare(), LegsSlot = bare(), HandsSlot = enchanted, FeetSlot = unread }
    local held = prepare(core, member, worn, { 15564, 8173 })
    local rows = found(core)
    equal(#rows, 1)
    equal(rows[1].kind, "kit")
    equal(rows[1].item, 15564)
    equal(rows[1].count, 2)
    -- Two kits take eight of the ten pieces of leather held.
    equal(rows[1].materials.state, "all")
    held[77] = 5
    rows = found(core)
    equal(rows[1].materials.count, 3)
    prepare(core, member, worn, { "Enchant Chest - Major Health", "Enchant Gloves - Agility" }, 333)
    rows = found(core)
    equal(rows[1].kind, "enchant")
    equal(table.concat(rows[1].slots, ","), "ChestSlot")
end)

test("help: the link of a worn piece tells whether it takes a kit", function()
    local core, member = guild(52)
    prepare(core, member, nil, { 15564 })
    local api = core.platform.api
    api.C_Item.GetItemInfo = function(query)
        local link = ("|H%s|h[Piece]|h"):format(query:match("item:[^|]+"))
        return "Piece", link, 2, 55, 50, nil, nil, 1, "INVTYPE_LEGS", nil, nil, 4, 2, 1
    end
    api.C_Item.GetItemStats = function()
        return { ITEM_MOD_STAMINA_SHORT = 5 }
    end
    -- As the client writes them: found, made by a companion, with a kit.
    local function worn(enchant, maker)
        return assert(addon.UpgradeReader.item(core.platform, World.itemLink(700, nil, enchant, maker)))
    end
    local equipment = {
        ChestSlot = worn(),
        LegsSlot = worn(nil, World.maker),
        HandsSlot = worn(1843),
        FeetSlot = worn(1843, World.maker),
    }
    core.upgrades.loadout = function()
        return { equipment = equipment, context = {} }
    end
    local rows = found(core)
    equal(#rows, 1)
    equal(rows[1].kind, "kit")
    equal(table.concat(rows[1].slots, ","), "ChestSlot,LegsSlot")
end)

test("help: an old profile and the player's own characters are left out", function()
    local core, member, remote, at = guild(52)
    prepare(core, member, { WristSlot = false }, { 901 })
    remote.equipment.WristSlot.observedAt = at - Matches.freshness - 1
    equal(#found(core), 0)
    remote.equipment.WristSlot.observedAt = at
    equal(#found(core), 1)
    addon.Store.profile(core.db, core.identity.key, member.guid, true)
    core.guild.members[member.guid] = core.guild.members[member.guid] or true
    equal(#found(core), 0)
end)

test("help: what was asked comes first and nobody fills the page", function()
    local core, member = guild(52)
    local function row(kind)
        return { kind = kind, guid = member.guid }
    end
    local rows = Matches.arrange(core, { row("help") }, { row("enchant"), row("gear"), row("kit") })
    equal(#rows, Matches.perMember)
    equal(rows[1].kind, "help")
    equal(rows[2].kind, "gear")
end)

test("help: the bags of many members leave room for the pieces", function()
    local core, member = guild(52)
    local rows, pieces = {}, {}
    for index = 1, 30 do
        local guid = ("Player-1-%08X"):format(1000 + index)
        core.roster.members[guid] = { guid = guid, presence = member.presence }
        rows[#rows + 1] = { kind = "bag", guid = guid, worn = 30 - index }
        pieces[#pieces + 1] = index <= 10 and { kind = "gear", guid = guid } or nil
    end
    for _, piece in ipairs(pieces) do
        rows[#rows + 1] = piece
    end
    local kept = Matches.arrange(core, {}, rows)
    equal(#kept, 10 + Matches.bags)
    equal(kept[10].kind, "gear")
    equal(kept[11].kind, "bag")
    equal(kept[11].worn, 0)
    equal(kept[12].worn, 1)
end)

test("help: one offer of the guild for each place, next to what one gets alone", function()
    local function offer(slot, delta, item)
        return { item = item, comparison = { slot = slot, delta = delta } }
    end
    local alone = { id = 5, value = 9 }
    local rows = Matches.receive(
        { offer("WristSlot", 4, 1), offer("WristSlot", 6, 2), offer("HandsSlot", 5, 3) },
        { WristSlot = alone }
    )
    equal(#rows, 2)
    equal(rows[1].offer.item, 2)
    equal(rows[1].alone, alone)
    equal(rows[2].alone, nil)
end)

local function bag(id, size, more)
    local item = { id = id, minLevel = 0, bagKind = "regular", family = 0, transferable = true }
    item.capacity = size
    for key, value in pairs(more or {}) do
        item[key] = value
    end
    return item
end

test("help: a bag goes to who has a small one, within the level and past the quests", function()
    local core, member, remote, at = guild(24)
    prepare(core, member, {}, { 910, 912, 916 })
    local sizes = { ["910"] = bag(910, 10), ["912"] = bag(912, 12), ["916"] = bag(916, 16) }
    core.upgrades.resolve = function(_, input)
        return sizes[input]
    end
    -- An earlier version says nothing of its bags.
    equal(#found(core), 0)
    remote.combat = { observedAt = at, bags = { size = 0, quest = 0 } }
    local rows = found(core)
    equal(#rows, 1)
    equal(rows[1].kind, "bag")
    equal(rows[1].item, 910)
    equal(rows[1].worn, 0)
    -- A quest already gives one as large, or it is worn.
    remote.combat.bags = { size = 6, quest = 10 }
    equal(#found(core), 0)
    remote.combat.bags = { size = 10, quest = 0 }
    equal(#found(core), 0)
    member.level = 60
    equal(found(core)[1].item, 916)
    -- Never an epic, and a blue one from level 50.
    sizes["916"].quality = 4
    equal(found(core)[1].item, 912)
    sizes["916"].quality = 3
    equal(found(core)[1].item, 916)
    member.level = 49
    sizes["912"].quality, sizes["910"].quality = 3, 3
    equal(#found(core), 0)
    member.level = 60
    -- A bag for herbs or one that cannot be given is no help.
    sizes["916"] = bag(916, 16, { family = 32 })
    sizes["912"] = bag(912, 12, { transferable = false })
    equal(#found(core), 0)
end)

test("help: the bag the guild makes stands last, never too much for the level", function()
    local function offer(id, size, gain)
        local comparison =
            { comparisonMetric = "capacity", delta = gain, deltaRaw = gain, item = bag(id, size) }
        return { item = id, comparison = comparison }
    end
    local piece = { item = 1, comparison = { slot = "WristSlot", delta = 1 } }
    local offers = { offer(916, 16, 10), offer(912, 12, 6), offer(910, 10, 4), piece }
    local rows = Matches.receive(offers, { bags = { id = 5 } }, 30)
    equal(#rows, 2)
    equal(rows[1].slot, "WristSlot")
    equal(rows[2].slot, "bags")
    equal(rows[2].offer.item, 912)
    equal(rows[2].alone.id, 5)
end)

test("help: the sizes of the bags travel with the profile, once they are known", function()
    local core, member = guild(24)
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    local at = core.platform:serverTime()
    profile.combat = { observedAt = at, role = "TANK" }
    local smallest, quest = addon.BagUpgrade.smallest, addon.SpecialQuests.bag
    local size, sent = 6, 0
    addon.BagUpgrade.smallest = function()
        return size
    end
    addon.SpecialQuests.bag = function()
        return { special = { slots = 10 } }
    end
    core.profiles.publishCombat = function()
        sent = sent + 1
    end
    addon.BagUpgrade.share(core, 1000)
    equal(profile.combat.bags.size, 6)
    equal(profile.combat.bags.quest, 10)
    -- The first time waits for the next change of the profile.
    equal(sent, 0)
    size = 8
    addon.BagUpgrade.share(core, 1001)
    equal(sent, 0)
    addon.BagUpgrade.share(core, 1010)
    equal(sent, 1)
    addon.BagUpgrade.share(core, 1020)
    equal(sent, 1)
    core.profiles.publishCombat = nil
    addon.BagUpgrade.smallest, addon.SpecialQuests.bag = smallest, quest
    local decoded = addon.ProfileCodec.decode(addon.ProfileCodec.encode({ combat = profile.combat }), at)
    equal(decoded.combat.bags.size, 8)
    equal(decoded.combat.bags.quest, 10)
    equal(member.level, 24)
end)
