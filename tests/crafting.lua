local addon, World, equal, test = ...
local Order, Codec = addon.Order, addon.OrderWire

local function setup()
    local world = World.new()
    local players, cores = {}, {}
    for _, name in ipairs({ "Issuer", "Artisan", "Contender", "Officer" }) do
        local player = world:player(name, #players == 0 and 1 or (#players == 3 and 3 or 6))
        players[#players + 1] = player
        local core = world:connect(player)
        cores[#cores + 1] = core
        core.platform.api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
        core.platform.api.C_Item = {
            GetItemInfo = function(item)
                return "Fixture fabric",
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    item == 200 and 1 or 2
            end,
        }
    end
    world:step(4)
    for index = 2, 3 do
        local artisan = cores[index]
        local at = artisan.platform:serverTime()
        local profile = addon.Store.profile(artisan.db, artisan.identity.key, artisan.character, true)
        profile.professions = {
            observedAt = at,
            values = { { slot = 1, id = 197, name = "Sartoria", rank = 70, maximum = 75, observedAt = at } },
        }
        profile.recipes = {
            [197] = {
                name = "Sartoria",
                values = {
                    [12] = {
                        name = "Tessuto",
                        observedAt = at,
                        output = {
                            item = 123,
                            minimum = 1,
                            maximum = 1,
                        },
                    },
                },
            },
        }
        equal(artisan.crafting:setRegistration(197, true), "craftSaved")
    end
    world:step(2)
    cores[1].profiles:requestMemberProfile(players[2].guid)
    world:step(12)
    cores[1].profiles:requestMemberProfile(players[3].guid)
    world:step(12)
    return world, cores, players
end

local function input(target, notes, item)
    return {
        target = target,
        item = item or "123",
        quantity = 5,
        profession = 197,
        recipe = 12,
        method = 0,
        duration = 3,
        reason = "Quest",
        notes = notes or "",
        materials = "401:10:7",
    }
end

local function get(core, owner, id)
    return assert(core.crafting:get(owner.character, id))
end

test("public crafting claims, materials and partial delivery converge once per revision", function()
    local world, cores = setup()
    local owner, artisan, contender = unpack(cores)
    local result, blocked = owner.crafting:create(input(nil, nil, "200"))
    equal(result, nil)
    equal(blocked, "craftTransferUnknown")
    local order = assert(owner.crafting:create(input()))
    world:step(5)
    local a, b = get(artisan, owner, order.id), get(contender, owner, order.id)
    assert(artisan.crafting:eligible(artisan.character, a))
    assert(owner.crafting:eligible(artisan.character, order))
    equal(artisan.crafting:availableCount(), 1)
    equal(contender.crafting:act(b, "claim"), "craftAwaiting")
    equal(artisan.crafting:act(a, "claim"), "craftAwaiting")
    world:step(5)
    equal(owner.crafting:candidate(order), artisan.character)
    equal(owner.crafting:act(order, "confirm"), "craftSaved")
    world:step(5)
    equal(order.generation, 1)
    equal(get(artisan, owner, order.id).assignee, artisan.character)
    equal(get(contender, owner, order.id).assignee, artisan.character)
    equal(artisan.crafting:setRegistration(197, false), "craftSaved")
    equal(artisan.crafting:act(get(artisan, owner, order.id), "material", 4, 1), "craftAwaiting")
    world:step(5)
    equal(order.materials[1].received, 4)
    local oldRevision = order.revision
    equal(artisan.crafting:act(get(artisan, owner, order.id), "release"), "craftAwaiting")
    world:step(5)
    equal(order.status, "open")
    equal(order.materialHolder, artisan.character)
    equal(Order.materialBalance(order), 4)
    equal(owner.crafting:act(order, "refund", 4, 1), "craftSaved")
    world:step(5)
    equal(contender.crafting:act(get(contender, owner, order.id), "claim"), "craftAwaiting")
    world:step(5)
    equal(owner.crafting:act(order, "confirm"), "craftSaved")
    world:step(5)
    equal(order.generation, 2)
    equal(
        owner.crafting:acceptAction(
            artisan.character,
            order.id,
            oldRevision,
            "material",
            { row = 1, quantity = 4 },
            order.created,
            owner.platform:serverTime()
        ),
        false
    )
    equal(contender.crafting:act(get(contender, owner, order.id), "sent", 5), "craftAwaiting")
    world:step(5)
    equal(Order.state(order, owner.platform:serverTime()), "shipped")
    equal(owner.crafting:act(order, "receive", 2), "craftSaved")
    equal(Order.state(order, owner.platform:serverTime()), "partial")
    equal(owner.crafting:act(order, "receive", 4), "craftInvalidAction")
    equal(owner.crafting:act(order, "receive", 3), "craftSaved")
    world:step(8)
    equal(get(artisan, owner, order.id).status, "completed")
    equal(get(contender, owner, order.id).received, 5)
    equal(owner.crafting:act(order, "cancel"), "craftInvalidAction")
end)

test("personal orders retry to the participant and remain isolated from officers and local alts", function()
    local world, cores, players = setup()
    local owner, artisan, _, officer = unpack(cores)
    local sawPrivate, lostOnce = false, false
    world.drop = function(packet)
        if packet.prefix == Codec.prefix and packet.message:match("^P|") then
            sawPrivate = true
            assert(packet.channel == "WHISPER" and packet.target == players[2].name)
            if not lostOnce then
                lostOnce = true
                return true
            end
        end
    end
    local order = assert(owner.crafting:create(input(artisan.character, string.rep("è", 50))))
    world:step(7)
    assert(sawPrivate and lostOnce)
    equal(artisan.crafting:get(owner.character, order.id), nil)
    artisan.crafting:touch()
    world:step(20)
    equal(get(artisan, owner, order.id).notes, order.notes)
    equal(officer.crafting:get(owner.character, order.id), nil)
    local captured = Codec.fragments(order)
    for _, packet in ipairs(captured) do
        officer:receive(Codec.prefix, packet, "WHISPER", players[1].name)
        officer:receive(Codec.prefix, packet, "GUILD", players[1].name)
    end
    equal(officer.crafting:get(owner.character, order.id), nil)
    local other = world:player("LocalAlt", 6)
    local alt = world:connect(other, owner.db)
    world:step(4)
    equal(alt.crafting:get(owner.character, order.id), nil)
    players[1].core = nil
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(15)
    artisan = world:connect(players[2], artisan.db)
    world:step(2)
    assert(artisan.crafting:pendingFor(get(artisan, owner, order.id)))
    owner = world:connect(players[1], owner.db)
    world:step(20)
    order = get(owner, owner, order.id)
    equal(owner.crafting:candidate(order), artisan.character)
    equal(owner.crafting:act(order, "confirm"), "craftSaved")
    world:step(8)
    equal(get(artisan, owner, order.id).assignee, artisan.character)
    equal(artisan.crafting:pendingFor(get(artisan, owner, order.id)), nil)
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Codec.prefix and packet.message:match("^[PA]|") then
            assert(
                packet.channel == "WHISPER"
                    and (packet.target == players[1].name or packet.target == players[2].name)
            )
        end
    end
end)

test("issuer revisions and expiry reject replay while officers can moderate shared orders", function()
    local world, cores, players = setup()
    local owner, artisan, ordinary, officer = unpack(cores)
    local order = assert(owner.crafting:create(input()))
    local early = Codec.fragments(order)
    world:step(5)
    local previous = order.expires
    equal(owner.crafting:act(order, "extend", 4), "craftSaved")
    assert(order.expires > previous)
    world:step(5)
    equal(ordinary.crafting:act(get(ordinary, owner, order.id), "moderate"), "craftInvalidAction")
    equal(officer.crafting:act(get(officer, owner, order.id), "moderate"), "craftAwaiting")
    world:step(8)
    equal(order.status, "cancelled")
    for _, packet in ipairs(early) do
        artisan:receive(Codec.prefix, packet, "GUILD", players[1].name)
    end
    equal(get(artisan, owner, order.id).status, "cancelled")
    local second = assert(owner.crafting:create(input()))
    world.now = world.now + Order.durations[3] + 1
    equal(Order.state(second, owner.platform:serverTime()), "expired")
    equal(owner.crafting:act(second, "extend", 5), "craftInvalidAction")
end)

test(
    "Forever transaction hints require positive evidence and never complete an order by themselves",
    function()
        local world, cores, players = setup()
        local owner, artisan = unpack(cores)
        local order = assert(owner.crafting:create(input()))
        world:step(5)
        artisan.crafting:act(get(artisan, owner, order.id), "claim")
        world:step(5)
        equal(owner.crafting:act(order, "confirm"), "craftSaved")
        world:step(5)
        local api = owner.platform.api
        api.LE_GAME_ERR_TRADE_COMPLETE, api.LE_GAME_ERR_TRADE_CANCELLED = 345, 350
        api.GetUnitName = function(unit)
            if unit == "NPC" then
                return players[2].name
            end
        end
        api.GetTradeTargetItemLink = function(slot)
            if slot == 1 then
                return "|Hitem:123:4|h"
            end
        end
        api.GetTradeTargetItemInfo = function(slot)
            if slot == 1 then
                return "Tessuto", 0, 2
            end
        end
        owner.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
        owner.crafting:observe("TRADE_CLOSED")
        owner.crafting:observe("UI_ERROR_MESSAGE", 350)
        equal(owner.crafting:deliveryObservation(order), nil)
        owner.crafting:observe("TRADE_SHOW")
        owner.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
        owner.crafting:observe("TRADE_CLOSED")
        owner.crafting:observe("UI_INFO_MESSAGE", 345)
        local method, quantity = owner.crafting:deliveryObservation(order)
        equal(method, "trade")
        equal(quantity, 2)
        equal(order.received, 0)
        local mailAPI = artisan.platform.api
        mailAPI.SendMailNameEditBox = {
            GetText = function()
                return players[1].name
            end,
        }
        mailAPI.SendMailSubjectEditBox = {
            GetText = function()
                return "VM-" .. order.id
            end,
        }
        mailAPI.GetSendMailItem = function(slot)
            if slot == 1 or slot == 2 then
                return "Tessuto", 123, 0, slot
            end
        end
        local other = get(artisan, owner, order.id)
        artisan.crafting:observe("MAIL_LOCK_SEND_ITEMS", 1, "|Hitem:123:4|h")
        artisan.crafting:observe("MAIL_LOCK_SEND_ITEMS", 2, "|Hitem:123:4|h")
        artisan.crafting:observe("MAIL_SEND_SUCCESS")
        method, quantity = artisan.crafting:deliveryObservation(other)
        equal(method, "mail")
        equal(quantity, 3)
        equal(order.sent, 0)
        local inMail = true
        api.GetInboxNumItems = function()
            return 1, 1
        end
        api.GetInboxHeaderInfo = function()
            return nil, nil, players[2].name, "VM-" .. order.id, 0, 0, 5, inMail and 1 or 0, false, false
        end
        api.GetInboxItem = function(_, index)
            if inMail and index == 1 then
                return "Tessuto", 123, 0, 3
            end
        end
        api.GetInboxItemLink = function(_, index)
            if inMail and index == 1 then
                return "|Hitem:123:4|h"
            end
        end
        owner.crafting:observe("MAIL_SHOW")
        owner.crafting:observe("MAIL_SUCCESS", 123)
        inMail = false
        owner.crafting:observe("MAIL_INBOX_UPDATE")
        method, quantity = owner.crafting:deliveryObservation(order)
        equal(method, "mail")
        equal(quantity, 3)
        equal(order.received, 0)
    end
)
