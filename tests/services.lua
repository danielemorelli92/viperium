local addon, World, equal, test = ...
local Order, Codec = addon.Order, addon.OrderWire

local enchantRecipe, enchanting = 7418, 333

local function serviceOrder(fields)
    local order = {
        owner = "Player-1-A",
        assignee = "Player-1-B",
        id = "00000000000000aa",
        revision = 3,
        generation = 1,
        status = "assigned",
        profession = enchanting,
        recipe = enchantRecipe,
        item = 0,
        quantity = 1,
        method = 1,
        created = 10,
        expires = 1000,
        changed = 20,
        sent = 0,
        received = 0,
        reason = "",
        notes = "",
        materials = {},
        service = true,
    }
    for key, value in pairs(fields or {}) do
        order[key] = value
    end
    return order
end

test("service recipes are Enchanting schematics without an output item", function()
    equal(Order.serviceRecipe({ output = { minimum = 1, maximum = 1 } }, enchanting), true)
    equal(Order.serviceRecipe({ output = { enchant = true, minimum = 0, maximum = 0 } }, enchanting), true)
    equal(Order.serviceRecipe({ output = { item = 123, minimum = 1, maximum = 1 } }, enchanting), false)
    equal(Order.serviceRecipe({ output = { minimum = 0, maximum = 0 } }, enchanting), false)
    equal(Order.serviceRecipe({ name = "Unread" }, enchanting), false)
    -- Basic Campfire (Cooking 185) places a world object: no item, no service.
    equal(Order.serviceRecipe({ output = { minimum = 1, maximum = 1 } }, 185), false)
    equal(Order.serviceRecipe({ output = { enchant = true, minimum = 1, maximum = 1 } }, 202), false)
    equal(Order.serviceRecipe({ output = { minimum = 1, maximum = 1 } }), false)
    local group = {
        values = {
            [enchantRecipe] = { output = { minimum = 1, maximum = 1 } },
            [12] = { output = { item = 123, minimum = 1, maximum = 1 } },
        },
    }
    equal(Order.offerMatches(group, enchantRecipe, 0, true, enchanting), true)
    equal(Order.offerMatches(group, enchantRecipe, 0, true, 185), false)
    equal(Order.offerMatches(group, 12, 0, true, enchanting), false)
    equal(Order.offerMatches(group, 0, 0, true, enchanting), false)
    -- An item order never matches an enchant recipe through a missing output.
    equal(Order.offerMatches(group, enchantRecipe, 0), false)
    equal(Order.offerMatches(group, 0, 123), true)
end)

test("a service snapshot outside Enchanting is refused on the wire", function()
    local order = serviceOrder()
    assert(Codec.unpack(Codec.pack(order), order.id, order.revision, order.owner, 100))
    local cooking = serviceOrder({ profession = 185 })
    equal(Codec.unpack(Codec.pack(cooking), cooking.id, cooking.revision, cooking.owner, 100), nil)
end)

test("a service completes only on the requester's confirmation, never on shipment", function()
    local order = serviceOrder()
    local artisan, owner = order.assignee, order.owner
    equal(Order.apply(order, owner, "method", { quantity = 2 }, 30), false)
    equal(Order.apply(order, artisan, "sent", { quantity = 1, source = "mail", token = "x" }, 30), false)
    equal(Order.apply(order, artisan, "sent", { quantity = 1, source = "manual" }, 30), true)
    equal(Order.state(order, 31), "shipped")
    assert(Order.open(order, 31))
    equal(Order.apply(order, owner, "receive", { quantity = 1, source = "trade" }, 32), false)
    equal(Order.apply(order, owner, "receive", { quantity = 1, source = "enchant", token = "y" }, 32), true)
    equal(Order.state(order, 33), "completed")
    -- An item order rejects evidence from the trade enchant slot.
    local item = serviceOrder({ service = false, item = 123, method = 0 })
    equal(Order.apply(item, artisan, "sent", { quantity = 1, source = "enchant" }, 30), false)
    equal(Order.apply(item, artisan, "sent", { quantity = 1, source = "mail" }, 30), true)
    equal(Order.state(item, 31), "completed")
end)

test("service snapshots round-trip and stay unreadable to earlier order codecs", function()
    local order = serviceOrder({ reservedAt = 20 })
    local body = Codec.pack(order)
    local fields = {}
    for value in (body .. "|"):gmatch("([^|]*)|") do
        fields[#fields + 1] = value
    end
    -- Earlier clients accept only 20 or 21 fields and an item ID of at least 1.
    equal(#fields, 22)
    equal(fields[5], "0")
    local copy = assert(Codec.unpack(body, order.id, order.revision, order.owner, 100))
    equal(copy.service, true)
    equal(copy.item, 0)
    equal(copy.reservedAt, 20)
    order.reservedAt = nil
    copy = assert(Codec.unpack(Codec.pack(order), order.id, order.revision, order.owner, 100))
    equal(copy.reservedAt, nil)
    equal(copy.method, 1)
    for _, change in ipairs({ { method = 0 }, { recipe = 0 }, { item = 123 } }) do
        local invalid = serviceOrder(change)
        equal(Codec.unpack(Codec.pack(invalid), invalid.id, invalid.revision, invalid.owner, 100), nil)
    end
    local item = serviceOrder({ service = false })
    equal(Codec.unpack(Codec.pack(item), item.id, item.revision, item.owner, 100), nil)
    local tampered = Codec.pack(serviceOrder()):gsub("|s$", "|x")
    equal(Codec.unpack(tampered, order.id, order.revision, order.owner, 100), nil)
end)

test("the recipe reader marks enchant schematics as services", function()
    local world = World.new()
    local core = world:connect(world:player("Enchanter", 6))
    local api = core.platform.api
    api.Enum.TradeskillRecipeType = { Item = 1, Salvage = 2, Enchant = 3, Gathering = 4 }
    local trades = {
        IsTradeSkillReady = function()
            return true
        end,
        GetChildProfessionInfo = function()
            return { professionID = enchanting, professionName = "Incantamento" }
        end,
        GetAllRecipeIDs = function()
            return { enchantRecipe, 7421 }
        end,
        GetRecipeInfo = function(id)
            return { name = "Recipe " .. id, learned = true }
        end,
        GetProfessionInfoByRecipeID = function()
            return { professionID = enchanting }
        end,
        GetRecipeSchematic = function(id)
            return {
                recipeID = id,
                quantityMin = 1,
                quantityMax = 1,
                recipeType = id == enchantRecipe and 3 or 1,
                outputItemID = id ~= enchantRecipe and 6218 or nil,
                reagentSlotSchematics = {},
            }
        end,
    }
    api.C_TradeSkillUI = trades
    local groups = assert(addon.RecipeReader.scan(core.platform, 100, nil))
    local values = groups[enchanting].values
    equal(values[enchantRecipe].output.enchant, true)
    equal(values[enchantRecipe].output.item, nil)
    equal(values[7421].output.enchant, nil)
    equal(values[7421].output.item, 6218)
    assert(Order.serviceRecipe(values[enchantRecipe], enchanting))
end)

local function setup(announce)
    local world = World.new()
    local players, cores = {}, {}
    for index, name in ipairs({ "Issuer", "Enchanter", "Legacy" }) do
        local player = world:player(name, index == 1 and 1 or 6)
        players[index] = player
        cores[index] = world:connect(player)
        cores[index].platform.api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    end
    world:step(4)
    for index = 2, 3 do
        local artisan = cores[index]
        local at = artisan.platform:serverTime()
        local profile = addon.Store.profile(artisan.db, artisan.identity.key, artisan.character, true)
        profile.professions = {
            observedAt = at,
            values = {
                {
                    slot = 1,
                    id = enchanting,
                    name = "Incantamento",
                    rank = 70,
                    maximum = 75,
                    observedAt = at,
                },
            },
        }
        profile.recipes = {
            [enchanting] = {
                name = "Incantamento",
                values = {
                    [enchantRecipe] = {
                        name = "Incanta bracciali: salute inferiore",
                        observedAt = at,
                        output = { enchant = true, minimum = 1, maximum = 1 },
                    },
                },
            },
        }
        if index == 3 then
            -- An earlier client registers without the service capability.
            artisan.crafting:acceptRegistration(artisan.character, enchanting, 1, true)
            artisan.crafting.transport:enqueue({ "R|" .. enchanting .. "|1|1" }, nil, "R/" .. enchanting)
        else
            equal(artisan.crafting:setRegistration(enchanting, announce ~= false), "craftSaved")
        end
    end
    world:step(4)
    cores[1].profiles:requestMemberProfile(players[2].guid)
    world:step(12)
    cores[1].profiles:requestMemberProfile(players[3].guid)
    world:step(12)
    return world, cores, players
end

local function draft(target)
    return {
        target = target,
        service = true,
        item = "",
        quantity = 1,
        profession = enchanting,
        recipe = enchantRecipe,
        method = 0,
        duration = 6,
        reason = "",
        notes = "",
        materials = "11083:2:2",
    }
end

test("only artisans announcing service support are offered services and listed", function()
    local _, cores, players = setup()
    local issuer = cores[1]
    assert(issuer.crafting:offersServices(players[2].guid))
    equal(issuer.crafting:offersServices(players[3].guid), false)
    local rows = issuer.crafting:catalog("", nil)
    equal(#rows, 1)
    equal(rows[1].guid, players[2].guid)
    equal(rows[1].service, true)
    equal(rows[1].item, nil)
    equal(select(2, issuer.crafting:create(draft(players[3].guid))), "craftIneligible")
    local invalid = draft(players[2].guid)
    invalid.item = "123"
    equal(select(2, issuer.crafting:create(invalid)), "craftInvalid")
    invalid = draft(players[2].guid)
    invalid.profession = 185
    equal(select(2, issuer.crafting:create(invalid)), "craftInvalid")
    invalid = draft(players[2].guid)
    invalid.recipe = 0
    equal(select(2, issuer.crafting:create(invalid)), "craftInvalid")
end)

test("a service order is claimed, reported and confirmed by the requester in person", function()
    local world, cores, players = setup()
    local issuer, enchanter = cores[1], cores[2]
    local order = assert(issuer.crafting:create(draft()))
    equal(order.method, 1)
    equal(order.item, 0)
    equal(order.service, true)
    world:step(8)
    local copy = assert(enchanter.crafting:get(issuer.character, order.id))
    equal(copy.service, true)
    equal(issuer.crafting:eligible(players[3].guid, order), false)
    equal(enchanter.crafting:act(copy, "claim"), "craftAwaiting")
    world:step(20)
    equal(order.assignee, enchanter.character)
    equal(issuer.crafting:act(order, "method", 2), "craftInvalidAction")
    equal(enchanter.crafting:canDraft(copy), false)
    equal(
        enchanter.crafting:act(enchanter.crafting:get(issuer.character, order.id), "sent", 1),
        "craftAwaiting"
    )
    world:step(15)
    equal(order.sent, 1)
    equal(Order.state(order, issuer.platform:serverTime()), "shipped")
    -- The requester sees the enchant staged on their own "Will not be traded" slot.
    local api = issuer.platform.api
    api.LE_GAME_ERR_TRADE_COMPLETE = 345
    api.GetUnitName = function()
        return players[2].name
    end
    api.GetTradePlayerItemLink = function(slot)
        if slot == 7 then
            return "|Hitem:2000:0|h[Bracers]|h"
        end
    end
    api.GetTradePlayerItemInfo = function(slot)
        if slot == 7 then
            return "Bracers", 0, 1, 2, "Salute inferiore"
        end
    end
    api.GetTradeTargetItemLink = function() end
    api.GetTradeTargetItemInfo = function() end
    issuer.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
    issuer.crafting:observe("TRADE_CLOSED")
    issuer.crafting:observe("UI_INFO_MESSAGE", 345)
    -- Evidence is offered, never applied on its own.
    equal(order.received, 0)
    local options = issuer.crafting:deliverySuggestions(order)
    equal(#options, 1)
    equal(options[1].action, "receive")
    equal(options[1].source, "enchant")
    equal(options[1].enchantment, "Salute inferiore")
    equal(issuer.crafting:confirmDelivery(order, options[1]), "craftSaved")
    equal(order.status, "completed")
    equal(order.history[#order.history].source, "enchant")
    equal(#issuer.crafting:deliverySuggestions(order), 0)
end)

test("an enchant-slot trade offers nothing for item orders or unrelated partners", function()
    local world, cores, players = setup()
    local issuer, enchanter = cores[1], cores[2]
    local order = assert(issuer.crafting:create(draft(players[2].guid)))
    world:step(8)
    equal(
        enchanter.crafting:act(enchanter.crafting:get(issuer.character, order.id), "claim"),
        "craftAwaiting"
    )
    world:step(20)
    equal(order.assignee, enchanter.character)
    local api = enchanter.platform.api
    api.LE_GAME_ERR_TRADE_COMPLETE = 345
    local partner = players[3].name
    api.GetUnitName = function()
        return partner
    end
    api.GetTradePlayerItemLink = function() end
    api.GetTradePlayerItemInfo = function() end
    api.GetTradeTargetItemLink = function(slot)
        if slot == 7 then
            return "|Hitem:2000:0|h[Bracers]|h"
        end
    end
    api.GetTradeTargetItemInfo = function(slot)
        if slot == 7 then
            return "Bracers", 0, 1, 2, true, "Salute inferiore"
        end
    end
    local function trade()
        enchanter.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
        enchanter.crafting:observe("TRADE_CLOSED")
        enchanter.crafting:observe("UI_INFO_MESSAGE", 345)
    end
    trade()
    local copy = enchanter.crafting:get(issuer.character, order.id)
    equal(#enchanter.crafting:deliverySuggestions(copy), 0)
    partner = players[1].name
    -- A cancelled trade leaves no evidence.
    enchanter.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 0)
    enchanter.crafting:observe("TRADE_REQUEST_CANCEL")
    enchanter.crafting:observe("UI_INFO_MESSAGE", 345)
    equal(#enchanter.crafting:deliverySuggestions(copy), 0)
    trade()
    local options = enchanter.crafting:deliverySuggestions(copy)
    equal(#options, 1)
    equal(options[1].action, "sent")
    equal(enchanter.crafting:confirmDelivery(copy, options[1]), "craftAwaiting")
    world:step(15)
    equal(order.sent, 1)
    equal(order.history[#order.history].source, "enchant")
    equal(Order.state(order, issuer.platform:serverTime()), "shipped")
end)

test("an artisan who loses a profession is deregistered, releases its orders and is told once", function()
    local world, cores, players = setup()
    local issuer, enchanter = cores[1], cores[2]
    local order = assert(issuer.crafting:create(draft(players[2].guid)))
    world:step(8)
    equal(
        enchanter.crafting:act(enchanter.crafting:get(issuer.character, order.id), "claim"),
        "craftAwaiting"
    )
    world:step(20)
    local public = assert(issuer.crafting:create(draft(nil)))
    world:step(8)
    equal(
        enchanter.crafting:act(enchanter.crafting:get(issuer.character, public.id), "claim"),
        "craftAwaiting"
    )
    world:step(30)
    equal(public.assignee, players[2].guid)
    equal(
        enchanter.crafting:act(enchanter.crafting:get(issuer.character, public.id), "material", 1, 1),
        "craftAwaiting"
    )
    world:step(20)
    equal(public.materials[1].received, 1)
    equal(order.assignee, players[2].guid)
    local copy = enchanter.crafting:get(issuer.character, order.id)
    equal(enchanter.crafting:incompatible(copy), false)
    local function notices(core)
        local count = 0
        for _, entry in
            ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime()))
        do
            if entry.key == "noticeArtisanIncompatible" then
                count = count + 1
            end
        end
        return count
    end
    local profile = enchanter.profiles:localProfile(enchanter.character)
    local at = enchanter.platform:serverTime() + 1
    -- Unlearning Enchanting leaves Tailoring in the two primary slots.
    local current = {
        observedAt = at,
        values = {
            { slot = 1, id = 197, name = "Sartoria", rank = 1, maximum = 75, observedAt = at },
            { slot = 2, id = 182, name = "Erbalismo", rank = 1, maximum = 75, observedAt = at },
        },
    }
    addon.Profile.retireReplacedProfessions(profile, current)
    profile.professions = current
    world:step(20)
    assert(enchanter.crafting:incompatible(copy))
    equal(notices(enchanter), 1)
    world:step(40)
    equal(notices(enchanter), 1)
    assert(addon.Notifications.known("noticeArtisanIncompatible"))
    -- The registration is withdrawn and both orders return to open at the issuer.
    equal(enchanter.crafting:registered(enchanter.character, enchanting), false)
    equal(issuer.crafting:registered(players[2].guid, enchanting), false)
    equal(order.status, "open")
    equal(order.assignee, nil)
    equal(order.target, players[2].guid)
    equal(public.status, "open")
    equal(public.assignee, nil)
    -- Delivered materials stay recorded with the former artisan.
    equal(public.materials[1].received, 1)
    equal(public.materialHolder, players[2].guid)
    equal(enchanter.crafting:get(issuer.character, public.id).assignee, nil)
    -- The issuer derives the same flag from the artisan's shared profile.
    enchanter.profiles:requestMemberProfile(players[1].guid)
    issuer.profiles:requestMemberProfile(players[2].guid)
    world:step(30)
    assert(issuer.crafting:incompatible(order))
    equal(notices(issuer), 0)
end)

test("a service-only artisan still offers a personal order from the profile", function()
    local _, cores, players = setup()
    local issuer = cores[1]
    assert(issuer.crafting:hasArtisanRecipes(players[2].guid))
    equal(issuer.crafting:hasArtisanRecipes(players[3].guid), false)
end)
