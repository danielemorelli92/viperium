local addon, World, equal, test = ...
local Order, Codec = addon.Order, addon.OrderWire
-- What an artisan hands over: the link of a crafted item carries its maker.
local made = World.itemLink(123, nil, nil, World.maker)

test("expired orders reconcile only already shipped quantities", function()
    local order = {
        owner = "Player-1-A",
        assignee = "Player-1-B",
        expires = 3,
        status = "working",
        quantity = 4,
        sent = 3,
        received = 1,
        revision = 1,
        materials = {},
    }
    equal(Order.apply(order, order.assignee, "extend", { quantity = 1 }, 4), false)
    equal(Order.apply(order, order.owner, "extend", { quantity = 1 }, 4, true), true)
    equal(order.expires, 4 + Order.durations[1])
    equal(Order.state(order, 5), "partial")
    order.expires = 3
    equal(Order.apply(order, order.assignee, "receive", { quantity = 1 }, 4), false)
    equal(Order.apply(order, order.owner, "receive", { quantity = 4 }, 4), false)
    equal(Order.apply(order, order.owner, "receive", { quantity = 2 }, 4), true)
    equal(Order.state(order, 5), "expired")
    equal(Order.apply(order, order.owner, "receive", { quantity = 1 }, 5), false)
    equal(Order.state(order, 5), "expired")
end)

test("recipe materials scale known reagents and leave ambiguous alternatives unassigned", function()
    local materials, partial = Order.recipeMaterials({
        minimum = 2,
        maximum = 2,
        materials = {
            { quantity = 2, options = { { id = 2589 } } },
            { quantity = 1, options = { { id = 2589 } } },
            { quantity = 1, options = { { id = 123 }, { id = 124 } } },
        },
    }, 5)
    equal(materials, "2589:9:0")
    equal(partial, true)
end)

test("order previews respect all material custody without modifying the source", function()
    local order = {
        owner = "Player-1-A",
        status = "open",
        revision = 2,
        expires = 30,
        generation = 0,
        sent = 0,
        received = 0,
        materials = { { received = 2, returned = 1 } },
    }
    local candidate = { candidate = "Player-1-B", quantity = 0, row = 0 }
    equal(Order.canApply(order, order.owner, "confirm", candidate, 3), false)
    order.materials[1].returned = 2
    equal(Order.canApply(order, order.owner, "confirm", candidate, 3), true)
    equal(order.assignee, nil)
    equal(order.revision, 2)
end)

test("old settled orders compact while unresolved shipments remain available", function()
    local world = World.new()
    local core = world:connect(world:player("Issuer", 1))
    world:step(2)
    local at = core.platform:serverTime()
    local order = {
        owner = core.character,
        assignee = "Player-1-B",
        id = "0000000000000001",
        changed = at - 31 * 86400,
        expires = at - 31 * 86400,
        quantity = 1,
        sent = 1,
        received = 1,
        status = "completed",
        materials = {},
    }
    assert(core.crafting:save(order))
    local awaiting = {
        owner = core.character,
        assignee = "Player-1-B",
        id = "0000000000000002",
        changed = order.changed,
        expires = order.expires,
        quantity = 1,
        sent = 1,
        received = 0,
        status = "working",
        materials = {},
    }
    assert(core.crafting:save(awaiting))
    local traded = {
        owner = core.character,
        assignee = "Player-1-B",
        id = "0000000000000003",
        changed = order.changed,
        expires = order.expires,
        quantity = 2,
        method = 1,
        sent = 2,
        received = 1,
        status = "working",
        materials = {},
    }
    assert(core.crafting:save(traded))
    local custody = {
        owner = core.character,
        assignee = "Player-1-B",
        materialHolder = "Player-1-B",
        id = "0000000000000004",
        changed = order.changed,
        expires = order.expires,
        quantity = 1,
        sent = 1,
        received = 0,
        status = "working",
        materials = { { item = 401, needed = 2, promised = 2, received = 2, returned = 0 } },
    }
    assert(core.crafting:save(custody))
    local data = core.crafting:data(false)
    core.crafting:compact(data, data.shared, false, at)
    equal(core.crafting:get(order.owner, order.id), nil)
    -- Dispatch completes a postal order, so an uncollected shipment no longer blocks archiving.
    equal(core.crafting:get(awaiting.owner, awaiting.id), nil)
    equal(core.crafting:get(traded.owner, traded.id), traded)
    equal(core.crafting:get(custody.owner, custody.id), custody)
    equal(core.crafting:save(order), false)
    equal(core.crafting:save(awaiting), false)
end)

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

-- A member comes back, or comes for the first time.
local function login(world, player, saved)
    local core = world:connect(player, saved)
    world:setPresence(player, 1)
    return core
end

test("officers edit public delivery terms and retrieve a scoped audited history", function()
    local world, cores = setup()
    local owner, artisan, _, officer = unpack(cores)
    local order = assert(owner.crafting:create(input()))
    world:step(10)
    local oldExpiry = order.expires
    equal(artisan.crafting:act(get(artisan, owner, order.id), "method", 1), "craftInvalidAction")
    equal(officer.crafting:act(get(officer, owner, order.id), "method", 2), "craftAwaiting")
    world:step(10)
    equal(order.method, 2)
    equal(
        officer.crafting:act(get(officer, owner, order.id), "extend", Order.defaultDuration),
        "craftAwaiting"
    )
    world:step(10)
    assert(order.expires > oldExpiry)
    local officerCopy = get(officer, owner, order.id)
    local Audit = addon.OrderAudit
    equal(Audit.request(artisan.crafting, get(artisan, owner, order.id)), "unavailable")
    equal(Audit.request(officer.crafting, officerCopy), "craftAuditRequested")
    local personal = assert(owner.crafting:create(input(artisan.character, "Private fixture")))
    owner.crafting:act(personal, "method", 2)
    owner.crafting.transport:receive(
        "L|" .. personal.id .. "|" .. personal.revision,
        "WHISPER",
        officer.character,
        world.now
    )
    owner.crafting.transport:receive(
        "L|" .. order.id .. "|" .. order.revision,
        "WHISPER",
        artisan.character,
        world.now
    )
    world:step(10)
    local rows = assert(Audit.entries(officer.crafting, officerCopy))
    equal(#rows, 2)
    equal(rows[1].actor, officer.character)
    equal(rows[1].action, "method")
    equal(rows[2].action, "extend")
    for _, packet in ipairs(world.traffic) do
        if packet.message:match("^J|") then
            equal(packet.channel, "WHISPER")
            equal(packet.target, officer.roster.members[officer.character].target)
            assert(not packet.message:find(personal.id, 1, true))
        end
    end
    equal(owner.crafting:act(personal, "public"), "craftSaved")
    world:step(10)
    local converted = get(officer, owner, personal.id)
    equal(Audit.request(officer.crafting, converted), "craftAuditRequested")
    world:step(10)
    local publicEntries = assert(Audit.entries(officer.crafting, converted))
    equal(#publicEntries, 1)
    equal(publicEntries[1].action, "public")
    equal(#Order.auditRows(personal), 2)
end)

test("a reserved unshipped order still warns about its effective deadline", function()
    local notices = {}
    local service = {
        core = {
            notify = function(_, key)
                notices[#notices + 1] = key
            end,
        },
    }
    local at = 1800000000
    local order = {
        owner = "Player-1-A",
        id = "0123456789abcdef",
        assignee = "Player-1-B",
        created = at - 86400 * 20,
        expires = at + 86400,
        status = "assigned",
        sent = 0,
        received = 0,
    }
    addon.OrderLifecycle.remind(service, order, at)
    addon.OrderLifecycle.remind(service, order, at + 10)
    equal(#notices, 1)
    equal(notices[1], "noticeOrderExpiring")
end)

test("the catalogue is read in bounded batches and searched in place", function()
    local members, values = {}, {}
    for index = 1, 100 do
        members[index] = { guid = ("Player-1-%03d"):format(index), target = ("Artisan %03d"):format(index) }
    end
    for index = 1, 500 do
        values[index] = { name = ("Recipe %03d"):format(index), output = { item = index } }
    end
    local profile = {
        professions = { values = { { id = 171 } } },
        recipes = { [171] = { name = "Alchemy", values = values } },
    }
    local service = {
        core = {
            character = members[1].guid,
            visibleMembers = function()
                return members
            end,
            profiles = {
                stale = {},
                memberProfile = function()
                    return profile
                end,
            },
        },
        registered = function()
            return true
        end,
        isArtisan = function()
            return true
        end,
    }
    local Catalog = addon.CraftCatalog
    local worker = Catalog.start(service)
    local slices, current = 0, nil
    while coroutine.status(worker) ~= "dead" do
        local ok, rows = coroutine.resume(worker)
        assert(ok, rows)
        current = rows
        slices = slices + 1
    end
    equal(slices, math.ceil(50500 / 256))
    local expected = Catalog.read(service)
    equal(#current, 500)
    for index, row in ipairs(expected) do
        equal(current[index].recipe, index)
        equal(current[index].item, row.item)
        equal(current[index].guid, row.guid)
        equal(#current[index].makers, 100)
    end
    -- Another artisan comes before the player.
    equal(current[1].guid, members[2].guid)

    local function found(query)
        return Catalog.filter(service, current, query)
    end
    equal(found("  "), current)
    equal(found("alchemy")[500], current[500])
    equal(#found("Recipe 0"), 99)
    equal(found("recipe 001")[1], current[1])
    equal(#found("recipe 001"), 1)
    equal(#found("|Hitem:77:::::::60:::|h[Recipe 077]|h"), 1)
    equal(#found("nothing"), 0)
    -- The recipes of one artisan, for who types a name.
    local own = found("artisan 007")
    equal(#own, 500)
    equal(own[3].recipe, 3)
    equal(own[3].guid, members[7].guid)
    equal(own[3].member, members[7].target)
    equal(#own[3].makers, 1)
    equal(#current[3].makers, 100)
end)

test("the order catalogue only offers known outputs from registered guild artisans", function()
    local _, cores = setup()
    local owner, artisan, contender = unpack(cores)
    local service = owner.crafting
    local known = owner.profiles:memberProfile(artisan.character)
    local requesterProfile = addon.Store.profile(owner.db, owner.identity.key, owner.character, true)
    requesterProfile.professions, requesterProfile.recipes = known.professions, known.recipes
    service:acceptRegistration(owner.character, 197, 1, true)
    known.recipes[197].values[15] = { name = "Unresolved" }
    known.recipes[165] = known.recipes[197]
    service:acceptRegistration(artisan.character, 165, 1, true)
    local Catalog = addon.CraftCatalog
    local rows = Catalog.read(service)
    equal(#rows, 1)
    equal(rows[1].item, 123)
    equal(rows[1].profession, 197)
    -- The player's own recipe is there too, behind those of the others.
    equal(#rows[1].makers, 3)
    assert(rows[1].guid ~= owner.character)
    equal(#Catalog.filter(service, rows, "123"), 1)
    equal(#Catalog.filter(service, rows, "654"), 0)
    equal(#Catalog.read(service, contender.character)[1].makers, 1)
    local unrelated, result = service:create(input(nil, nil, "654"))
    equal(unrelated, nil)
    equal(result, "craftIneligible")
    service:acceptRegistration(artisan.character, 197, 4294967295, false)
    service:acceptRegistration(contender.character, 197, 4294967295, false)
    equal(#Catalog.read(service)[1].makers, 1)
    service:acceptRegistration(owner.character, 197, 4294967295, false)
    equal(#Catalog.read(service), 0)
    local noSupplier, reason = service:create(input())
    equal(noSupplier, nil)
    equal(reason, "craftIneligible")
end)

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
    equal(Order.state(order, owner.platform:serverTime()), "completed")
    equal(owner.crafting:act(order, "receive", 2), "craftSaved")
    equal(Order.state(order, owner.platform:serverTime()), "completed")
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
    artisan.crafting.pingAt = 0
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
    equal(order.assignee, artisan.character)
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
    world:step(5)
    world.now = world.now + Order.durations[3] + 1
    equal(Order.state(second, owner.platform:serverTime()), "expired")
    equal(officer.crafting:act(get(officer, owner, second.id), "extend", 5), "craftInvalidAction")
    equal(artisan.crafting:act(get(artisan, owner, second.id), "claim"), "craftInvalidAction")
    equal(owner.crafting:act(second, "extend", 5), "craftSaved")
    local revived = owner.platform:serverTime()
    equal(second.expires, revived + Order.durations[5])
    equal(Order.state(second, revived), "open")
    world:step(8)
    local copy = get(artisan, owner, second.id)
    equal(copy.revision, second.revision)
    equal(copy.expires, second.expires)
    equal(Order.state(copy, artisan.platform:serverTime()), "open")
    equal(artisan.crafting:act(copy, "claim"), "craftAwaiting")
    world:step(20)
    equal(second.assignee, artisan.character)
    equal(second.status, "assigned")
    equal(owner.crafting:act(second, "cancel"), "craftSaved")
    world.now = world.now + 1
    equal(owner.crafting:act(second, "extend", 5), "craftInvalidAction")
end)

test("a reserved order revived after expiry returns to the board once its reservation lapses", function()
    local order = {
        owner = "Player-1-A",
        assignee = "Player-1-B",
        created = 100,
        expires = 1000,
        reservedAt = 950,
        status = "assigned",
        quantity = 1,
        sent = 0,
        received = 0,
        revision = 3,
        generation = 1,
        method = 2,
        materials = {},
    }
    equal(Order.workUntil(order), 950 + 86400)
    local now = 950 + 86400
    equal(Order.state(order, now), "expired")
    equal(Order.apply(order, order.owner, "extend", { quantity = 1 }, now), true)
    equal(Order.workUntil(order), now + Order.durations[1])
    equal(Order.state(order, now), "assigned")
    equal(Order.apply(order, order.assignee, "release", { quantity = 0, row = 0 }, now), true)
    equal(Order.state(order, now), "open")
    local shipped = {
        owner = "Player-1-A",
        assignee = "Player-1-B",
        created = 100,
        expires = 1000,
        status = "assigned",
        method = 2,
        quantity = 1,
        sent = 1,
        received = 0,
        revision = 2,
        materials = {},
    }
    equal(Order.state(shipped, 2000), "completed")
    equal(Order.apply(shipped, shipped.owner, "extend", { quantity = 1 }, 2000), false)
end)

test("a service asked of one member has the name of the recipe that this member shared", function()
    local _, cores, players = setup()
    local issuer, asked, other = cores[1], players[2].guid, players[3].guid
    -- The other artisan reads the names in another language.
    issuer.profiles:memberProfile(other).recipes[197].values[12].name = "Cloth"
    issuer.crafting:data(true).artisans[asked] = nil
    local order = { profession = 197, recipe = 12, service = true, target = asked }
    equal(issuer.crafting:recipeName(order), "Tessuto")
    order.target = nil
    equal(issuer.crafting:recipeName(order), "Cloth")
    -- Of a recipe that nobody shared, what the client knows.
    order.recipe = 13
    equal(issuer.crafting:recipeName(order), issuer.platform.api.C_Spell.GetSpellName(13))
end)

test("the requester is told once that a shipped order is waiting at the mailbox", function()
    local world, cores = setup()
    local owner, artisan = unpack(cores)
    local order
    local function shippedNotices()
        local count = 0
        for _, entry in
            ipairs(addon.Notifications.list(owner.settings, owner.character, owner.platform:serverTime()))
        do
            if entry.key == "noticeOrderShipped" then
                count = count + 1
                equal(entry.entity, Order.key(owner.character, order.id))
            end
        end
        return count
    end
    local draft = input(artisan.character)
    draft.method = 2
    draft.materials = ""
    order = assert(owner.crafting:create(draft))
    world:step(8)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(8)
    equal(order.assignee, artisan.character)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "sent", 2), "craftAwaiting")
    world:step(15)
    equal(order.sent, 2)
    equal(shippedNotices(), 0)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "sent", 3), "craftAwaiting")
    world:step(15)
    equal(order.sent, 5)
    equal(Order.state(order, owner.platform:serverTime()), "completed")
    equal(shippedNotices(), 1)
    assert(order.shipmentNoticed)
    world.now = world.now + 120
    equal(artisan.crafting:act(get(artisan, owner, order.id), "returned", 1), "craftAwaiting")
    world:step(15)
    equal(order.sent, 4)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "sent", 1), "craftAwaiting")
    world:step(15)
    equal(order.sent, 5)
    equal(shippedNotices(), 1)
    equal(
        #addon.Notifications.list(artisan.settings, artisan.character, artisan.platform:serverTime()) > 0,
        true
    )
    for _, entry in
        ipairs(addon.Notifications.list(artisan.settings, artisan.character, artisan.platform:serverTime()))
    do
        assert(entry.key ~= "noticeOrderShipped")
    end
    for _, packet in ipairs(Codec.fragments(order)) do
        assert(not packet:find("shipmentNoticed", 1, true))
    end
end)

test("trade hints and confirmed mail keep reliable evidence across a dropped acknowledgement", function()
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
            return made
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
    equal(#owner.crafting:deliverySuggestions(order), 0)
    owner.crafting:observe("TRADE_SHOW")
    owner.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
    owner.crafting:observe("TRADE_CLOSED")
    owner.crafting:observe("UI_INFO_MESSAGE", 345)
    local trade = assert(owner.crafting:deliverySuggestions(order)[1])
    equal(trade.source, "trade")
    equal(trade.quantity, 2)
    equal(order.received, 0)
    equal(owner.crafting:confirmDelivery(order, trade), "craftSaved")
    equal(order.received, 2)
    equal(order.history[1].source, "trade")
    equal(owner.crafting:confirmDelivery(order, trade), "craftEvidenceUnavailable")
    world:step(5)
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
    artisan.crafting:observe("MAIL_LOCK_SEND_ITEMS", 1, made)
    artisan.crafting:observe("MAIL_LOCK_SEND_ITEMS", 2, made)
    equal(#artisan.crafting:deliverySuggestions(other), 0)
    equal(order.sent, 0)
    local dropReply = true
    local firstPacket
    world.drop = function(packet)
        if packet.prefix == Codec.prefix and packet.message:find("^E|") then
            firstPacket = firstPacket or packet.message
        end
        if packet.prefix == Codec.prefix and packet.message:find("^K|") and dropReply then
            dropReply = false
            return true
        end
    end
    artisan.crafting:observe("MAIL_SEND_SUCCESS")
    world:step(5)
    assert(firstPacket and artisan.crafting:pendingFor(get(artisan, owner, order.id)))
    equal(order.sent, 3)
    equal(order.received, 2)
    world:step(20)
    equal(artisan.crafting:deliveryOutcome(get(artisan, owner, order.id)), "a")
    equal(order.sent, 3)
    equal(#order.history, 2)
    local modified = firstPacket:gsub("^E|([^|]+)|%d+", "E|%1|" .. order.revision)
    owner:receive(Codec.prefix, modified, "WHISPER", players[2].name)
    equal(order.sent, 3)
    equal(#order.history, 2)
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
            return made
        end
    end
    owner.crafting:observe("MAIL_SHOW")
    inMail = false
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    equal(#owner.crafting:deliverySuggestions(order), 0)
    owner.crafting:observe("MAIL_SUCCESS", 123)
    local pickup = assert(owner.crafting:deliverySuggestions(order)[1])
    equal(pickup.source, "mail")
    equal(pickup.quantity, 3)
    equal(order.received, 2)
    equal(owner.crafting:confirmDelivery(order, pickup), "craftSaved")
    equal(order.received, 5)
    equal(order.history[3].action, "receive")
    equal(order.history[3].source, "mail")
    owner.crafting:observe("MAIL_SUCCESS", 123)
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    equal(#owner.crafting:deliverySuggestions(order), 0)
end)

test("item-only orders match known output and a trade can be associated only once", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local request = input()
    request.recipe, request.profession = nil, nil
    local first = assert(owner.crafting:create(request))
    local tooSoon, reason = owner.crafting:create(request)
    equal(tooSoon, nil)
    equal(reason, "craftCreateCooldown")
    world:step(10)
    local second = assert(owner.crafting:create(request))
    world:step(8)
    for _, order in ipairs({ first, second }) do
        local remote = get(artisan, owner, order.id)
        equal(remote.profession, 0)
        equal(remote.recipe, 0)
        equal(artisan.crafting:act(remote, "claim"), "craftAwaiting")
    end
    world:step(7)
    for _, order in ipairs({ first, second }) do
        equal(owner.crafting:act(order, "confirm"), "craftSaved")
    end
    world:step(7)
    local api = owner.platform.api
    api.LE_GAME_ERR_TRADE_COMPLETE = 345
    api.GetUnitName = function()
        return players[2].name
    end
    api.GetTradeTargetItemLink = function(slot)
        if slot == 1 then
            return made
        end
    end
    api.GetTradeTargetItemInfo = function()
        return "Tessuto", 0, 2
    end
    owner.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
    owner.crafting:observe("UI_INFO_MESSAGE", 345)
    local option = assert(owner.crafting:deliverySuggestions(first)[1])
    local other = assert(owner.crafting:deliverySuggestions(second)[1])
    equal(option.token, other.token)
    equal(owner.crafting:confirmDelivery(second, other), "craftSaved")
    equal(owner.crafting:confirmDelivery(first, option), "craftEvidenceUnavailable")
    equal(first.received, 0)
    equal(second.received, 2)
    equal(second.history[1].actor, players[1].guid)
    equal(second.history[1].source, "trade")
    assert(not Codec.pack(second):find(other.token, 1, true))
end)

test("exact trade materials reconcile in sequence and preserve the later refund", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local draft = input(artisan.character)
    draft.materials = "401:10:7,402:2:0"
    local order = assert(owner.crafting:create(draft))
    world:step(8)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(7)
    equal(order.assignee, artisan.character)
    world:step(7)

    local function receiveMaterial(core, partner, quantity)
        local api = core.platform.api
        api.LE_GAME_ERR_TRADE_COMPLETE = 345
        api.GetUnitName = function()
            return partner.name
        end
        api.GetTradeTargetItemLink = function(slot)
            if slot == 1 then
                return "|Hitem:401:4|h"
            elseif slot == 2 and core == artisan then
                return "|Hitem:402:4|h"
            end
        end
        api.GetTradeTargetItemInfo = function(slot)
            if slot == 1 then
                return "Materiale", 0, quantity
            elseif slot == 2 and core == artisan then
                return "Materiale", 0, 2
            end
        end
        api.GetTradePlayerItemLink = function() end
        api.GetTradePlayerItemInfo = function() end
        core.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
        core.crafting:observe("UI_INFO_MESSAGE", 345)
    end

    receiveMaterial(artisan, players[1], 3)
    world:step(24)
    equal(order.materials[1].received, 3)
    equal(order.materials[2].received, 2)
    equal(order.history[1].source, "trade")
    equal(owner.crafting:act(order, "cancel"), "craftSaved")
    receiveMaterial(owner, players[2], 2)
    local refund = assert(owner.crafting:deliverySuggestions(order)[1])
    equal(refund.action, "refund")
    equal(owner.crafting:confirmDelivery(order, refund), "craftSaved")
    equal(order.status, "cancelled")
    equal(order.materials[1].returned, 2)
    equal(Order.materialBalance(order), 3)
    equal(order.history[3].action, "refund")
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Codec.prefix and packet.message:match("^[PEK]|") then
            equal(packet.channel, "WHISPER")
            assert(packet.target == players[1].name or packet.target == players[2].name)
        end
    end
end)

test("mail pickup and returned attachment are reconciled without trusting partial inbox data", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local order = assert(owner.crafting:create(input()))
    world:step(7)
    artisan.crafting:act(get(artisan, owner, order.id), "claim")
    world:step(7)
    equal(owner.crafting:act(order, "confirm"), "craftSaved")
    world:step(7)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "sent", 5), "craftAwaiting")
    world:step(7)
    equal(order.sent, 5)

    local function mailbox(core, partner, returned)
        local state = { quantity = 0, incomplete = false }
        local api = core.platform.api
        api.GetInboxNumItems = function()
            return 1, 1
        end
        api.GetInboxHeaderInfo = function()
            return nil,
                nil,
                partner.name,
                "VM-" .. order.id,
                0,
                0,
                5,
                state.quantity > 0 and 1 or 0,
                false,
                returned
        end
        api.GetInboxItem = function(_, slot)
            if slot == 1 and state.quantity > 0 and not state.incomplete then
                return "Tessuto", 123, 0, state.quantity
            end
        end
        api.GetInboxItemLink = function(_, slot)
            if slot == 1 and state.quantity > 0 and not state.incomplete then
                return made
            end
        end
        return state
    end

    local inbox = mailbox(owner, players[2], false)
    inbox.quantity = 5
    owner.crafting:observe("MAIL_SHOW")
    owner.crafting:observe("MAIL_SUCCESS", 123)
    inbox.incomplete = true
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    equal(#owner.crafting:deliverySuggestions(order), 0)
    inbox.incomplete, inbox.quantity = false, 3
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    local pickup = assert(owner.crafting:deliverySuggestions(order)[1])
    equal(pickup.quantity, 2)
    equal(owner.crafting:confirmDelivery(order, pickup), "craftSaved")
    world:step(7)

    local senderInbox = mailbox(artisan, players[1], true)
    artisan.crafting:observe("MAIL_SHOW")
    senderInbox.quantity = 2
    artisan.crafting:observe("MAIL_INBOX_UPDATE")
    local remote = get(artisan, owner, order.id)
    local returned = assert(artisan.crafting:deliverySuggestions(remote)[1])
    equal(returned.action, "returned")
    equal(returned.quantity, 2)
    equal(artisan.crafting:confirmDelivery(remote, returned), "craftAwaiting")
    world:step(7)
    equal(order.received, 2)
    equal(order.sent, 3)
    equal(order.history[3].source, "return")
    -- The mail is still there in the next session, and is not counted again.
    artisan.crafting:observe("MAIL_CLOSED")
    senderInbox.quantity = 0
    artisan.crafting:observe("MAIL_SHOW")
    senderInbox.quantity = 2
    artisan.crafting:observe("MAIL_INBOX_UPDATE")
    equal(#artisan.crafting:deliverySuggestions(get(artisan, owner, order.id)), 0)
end)

test(
    "legacy order intents keep the manual wire layout and strict evidence packets cannot use guild chat",
    function()
        local world, cores = setup()
        local owner = cores[1]
        local id = "1234567890abcdef"
        local packet = Codec.action(id, 2, "sent", { quantity = 5, row = 0 }, 1800000000)
        equal(packet, "A|1234567890abcdef|2|sent|5|0|1800000000")
        local _, _, _, old = Codec.readAction(packet)
        equal(old.token, nil)
        equal(Codec.readAction(packet:gsub("^A", "E") .. "|trade|1234567890abcdef"), nil)
        local traffic = #world.traffic
        equal(
            owner:sendAddon(packet:gsub("^A", "E") .. "|mail|1234567890abcdef", nil, Codec.prefix),
            "dropped"
        )
        equal(owner:sendAddon(Codec.evidenceResult(id, id, "a"), nil, Codec.prefix), "dropped")
        equal(#world.traffic, traffic)
    end
)

test("a delayed shipment can be reconciled after its reservation deadline", function()
    local order = {
        created = 100000,
        expires = 200000,
        reservedAt = 199990,
        changed = 199990,
        owner = "Player-1-A",
        assignee = "Player-1-B",
        status = "assigned",
        quantity = 4,
        sent = 0,
        received = 0,
        revision = 2,
        materials = {},
    }
    local cutoff = 199990 + 86400
    equal(Order.workUntil(order), cutoff)
    equal(Order.state(order, 200001), "assigned")
    equal(Order.state(order, cutoff), "expired")
    local amount = { quantity = 4, row = 0 }
    equal(Order.apply(order, order.assignee, "sent", amount, cutoff + 10, false, cutoff), false)
    equal(Order.apply(order, order.assignee, "sent", amount, cutoff + 10, false, cutoff - 1), true)
    equal(order.changed, cutoff + 10)
    equal(Order.apply(order, order.owner, "receive", amount, cutoff + 20), true)
    equal(Order.boardVisible(order, "Player-1-C", cutoff + 21), false)
    equal(Order.boardVisible(order, order.owner, cutoff + 21), true)
    equal(Order.boardVisible(order, order.owner, cutoff + 20 + 86400), false)
end)

test("a cancelled order leaves the lists after three days, unless something is to be given back", function()
    local day = 86400
    local order = {
        created = 100000,
        expires = 100000 + 21 * day,
        changed = 200000,
        owner = "Player-1-A",
        target = "Player-1-B",
        status = "cancelled",
        quantity = 1,
        sent = 0,
        received = 0,
        materials = { { item = 1, needed = 3, promised = 3, received = 0, returned = 0 } },
    }
    equal(Order.faded(order, 200000 + 3 * day - 1), false)
    equal(Order.faded(order, 200000 + 3 * day), true)
    order.materials[1].received = 2
    equal(Order.faded(order, 200000 + 9 * day), false)
    order.materials[1].returned = 2
    equal(Order.faded(order, 200000 + 9 * day), true)
    order.sent = 1
    equal(Order.faded(order, 200000 + 9 * day), false)
    order.sent, order.status = 0, "open"
    equal(Order.faded(order, 200000 + 9 * day), false)
    equal(Order.recorded(order, "Player-1-A"), true)
    equal(Order.recorded(order, "Player-1-B"), true)
    equal(Order.recorded(order, "Player-1-C"), false)
    order.target = nil
    equal(Order.recorded(order, "Player-1-C"), true)
end)

test("offline public claims are visible as provisional and confirmed automatically on return", function()
    local world, cores, players = setup()
    local owner, artisan, peer = cores[1], cores[2], cores[4]
    local row = input()
    row.duration = Order.defaultDuration
    local order = assert(owner.crafting:create(row))
    equal(order.expires - order.created, 21 * 86400)
    world:step(7)
    local remote = get(artisan, owner, order.id)
    players[1].core, players[1].presence = nil, 3
    equal(artisan.crafting:act(remote, "claim"), "craftAwaiting")
    world:step(7)
    local observed = get(peer, owner, order.id)
    equal(peer.crafting:publicClaim(observed, peer.platform:serverTime()).guid, artisan.character)
    equal(observed.assignee, nil)
    players[1].presence = 1
    owner = world:connect(players[1], owner.db)
    world:step(95)
    order = get(owner, owner, order.id)
    equal(order.assignee, artisan.character)
    assert(order.reservedAt)
    equal(get(peer, owner, order.id).reservedAt, order.reservedAt)
    world.now = world.now + 86400
    world:step(3)
    equal(order.assignee, nil)
    equal(order.reservedAt, nil)
    equal(Order.state(order, owner.platform:serverTime()), "open")
end)

test("ordinary outgoing mail needs a success and a unique associated order", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local order = assert(owner.crafting:create(input()))
    world:step(5)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(5)
    equal(owner.crafting:act(order, "confirm"), "craftSaved")
    world:step(5)
    local remote = get(artisan, owner, order.id)
    local api = artisan.platform.api
    api.GetSendMailItem = function(slot)
        if slot == 1 then
            return "Tessuto", 123, 0, 3
        end
    end
    api.GetSendMailItemLink = function(slot)
        return slot == 1 and made or nil
    end
    artisan.crafting:observe("MAIL_SEND_ATTEMPT", players[1].name, "Fixture")
    artisan.crafting:observe("MAIL_FAILED")
    artisan.crafting:observe("MAIL_SEND_SUCCESS")
    equal(#artisan.crafting:deliverySuggestions(remote), 0)
    artisan.crafting:observe("MAIL_SEND_ATTEMPT", players[1].name, "Fixture")
    artisan.crafting:observe("MAIL_SEND_SUCCESS")
    equal(order.sent, 0)
    assert(artisan.crafting:pendingFor(remote))
    world:step(10)
    equal(order.sent, 3)
    equal(Order.state(order, owner.platform:serverTime()), "shipped")
end)

test("mail drafts preserve existing text and leave dispatch with the player", function()
    local _, cores = setup()
    local core = cores[2]
    local api = core.platform.api
    local editable = function(text)
        return {
            text = text,
            GetText = function(self)
                return self.text
            end,
            SetText = function(self, value)
                self.text = value
            end,
        }
    end
    local shown = {
        IsShown = function()
            return true
        end,
    }
    api.MailFrame, api.SendMailFrame = shown, shown
    local recipient, subject, body = editable(""), editable("Keep me"), editable("")
    api.SendMailNameEditBox, api.SendMailSubjectEditBox, api.SendMailBodyEditBox = recipient, subject, body
    api.HasSendMailItem = function()
        return false
    end
    api.SendMail = function()
        error("native send must never be called")
    end
    local order = { id = "0123456789abcdef", quantity = 5, sent = 2, item = 123 }
    local target = core.roster.members[cores[1].character].target
    equal(addon.DeliveryReader.draft(core, target, order), "craftMailOccupied")
    equal(subject.text, "Keep me")
    subject.text = ""
    equal(addon.DeliveryReader.draft(core, target, order), "craftMailDrafted")
    equal(recipient.text, target)
    equal(subject.text, "VM-" .. order.id)
    assert(body.text:find("3", 1, true))
end)

test("an explicit mail attachment plan verifies each variant and splits the final stack", function()
    local world = World.new()
    local core = world:connect(world:player("Artisan", 1))
    local api = core.platform.api
    api.Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    local item = 123
    local function stack(quantity)
        return { itemID = item, stackCount = quantity, hyperlink = made, isBound = false, isLocked = false }
    end
    local bag, attached, cursor = { stack(2), stack(7) }, {}, nil
    api.GetCursorInfo = function()
        if cursor then
            return "item", item, cursor.hyperlink
        end
    end
    api.HasSendMailItem = function(slot)
        return attached[slot] ~= nil
    end
    api.GetSendMailItemLink = function(slot)
        return attached[slot] and attached[slot].hyperlink
    end
    api.GetSendMailItem = function(slot)
        if attached[slot] then
            return "Fixture", item, nil, attached[slot].stackCount
        end
    end
    api.C_Container = {
        GetContainerNumSlots = function(bagID)
            return bagID == 0 and 2 or 0
        end,
        GetContainerItemInfo = function(bagID, slot)
            return bagID == 0 and bag[slot] or nil
        end,
        PickupContainerItem = function(_, slot)
            cursor, bag[slot] = bag[slot], cursor
        end,
        SplitContainerItem = function(_, slot, amount)
            cursor = stack(amount)
            bag[slot].stackCount = bag[slot].stackCount - amount
        end,
    }
    api.ClickSendMailItemButton = function(slot)
        attached[slot], cursor = cursor, nil
    end
    api.SendMail = function()
        error("native send must never be called")
    end
    -- Asked with the link of a piece that somebody else made: it is the same item.
    local _, variant = Order.item(World.itemLink(123, nil, nil, "Player-1-000000FF"))
    local order = { item = item, variant = variant, quantity = 5, sent = 1 }
    equal(addon.MailAttachments.prepare(core.platform, order, 2), "craftMailDraftAttachments")
    equal(attached[1].stackCount, 2)
    equal(attached[2].stackCount, 2)
    equal(bag[2].stackCount, 5)
    equal(cursor, nil)
    cursor = stack(1)
    equal(addon.MailAttachments.prepare(core.platform, order, 2), nil)
    equal(cursor.stackCount, 1)
    bag, attached, cursor = { stack(4), stack(7) }, {}, nil
    api.ClickSendMailItemButton = function() end
    equal(addon.MailAttachments.prepare(core.platform, order, 2), "craftMailDraftReview")
    equal(bag[1].stackCount, 4)
    equal(cursor, nil)
    equal(next(attached), nil)
end)

test("a completed exact trade is reconciled once when the full offer was readable and unique", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local order = assert(owner.crafting:create(input(artisan.character)))
    world:step(8)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(7)
    equal(order.assignee, artisan.character)
    local api = owner.platform.api
    api.LE_GAME_ERR_TRADE_COMPLETE = 345
    api.GetUnitName = function()
        return players[2].name
    end
    api.GetTradeTargetItemLink = function(slot)
        if slot == 1 then
            return made
        end
    end
    api.GetTradeTargetItemInfo = function(slot)
        if slot == 1 then
            return "Fixture", 0, 5
        end
    end
    api.GetTradePlayerItemLink = function() end
    api.GetTradePlayerItemInfo = function() end
    owner.crafting:observe("TRADE_ACCEPT_UPDATE", 1, 1)
    equal(order.received, 0)
    owner.crafting:observe("TRADE_CLOSED")
    owner.crafting:observe("UI_INFO_MESSAGE", 345)
    owner.crafting:observe("UI_INFO_MESSAGE", 345)
    equal(order.received, 5)
    equal(order.status, "completed")
    equal(#order.history, 1)
end)

test("ordinary mail completes at send and independently records a witnessed one-item pickup", function()
    local world, cores, players = setup()
    local owner, artisan = unpack(cores)
    local order = assert(owner.crafting:create(input(artisan.character)))
    world:step(8)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(7)
    equal(order.assignee, artisan.character)
    world:step(8)
    local sending = artisan.platform.api
    sending.SendMailNameEditBox = {
        GetText = function()
            return players[1].name
        end,
    }
    sending.SendMailSubjectEditBox = {
        GetText = function()
            return "Crafted item"
        end,
    }
    local attachedToDraft = true
    sending.GetSendMailItem = function(slot)
        if attachedToDraft and slot == 1 then
            return "Fixture", 123, 0, 5
        end
    end
    sending.GetSendMailItemLink = function(slot)
        if attachedToDraft and slot == 1 then
            return made
        end
    end
    artisan.crafting:observe("MAIL_SEND_INFO_UPDATE")
    attachedToDraft = false
    artisan.crafting:observe("MAIL_SEND_ATTEMPT", players[1].name, "Crafted item")
    equal(order.sent, 0)
    artisan.crafting:observe("MAIL_SEND_SUCCESS")
    world:step(8)
    equal(order.sent, 5)
    equal(order.received, 0)
    equal(Order.state(order, owner.platform:serverTime()), "completed")
    equal(Order.state(get(artisan, owner, order.id), artisan.platform:serverTime()), "completed")
    local api, attached = owner.platform.api, true
    api.GetInboxNumItems = function()
        return 1, 1
    end
    api.GetInboxHeaderInfo = function()
        return nil, nil, players[2].name, "Crafted item", 0, 0, 5, attached and 1 or 0, false, false
    end
    api.GetInboxItem = function(_, slot)
        if attached and slot == 1 then
            return "Fixture", 123, 0, 5
        end
    end
    api.GetInboxItemLink = function(_, slot)
        if attached and slot == 1 then
            return made
        end
    end
    owner.crafting:observe("MAIL_SHOW")
    owner.crafting:observe("MAIL_PICKUP_ATTEMPT", 1, 1)
    owner.crafting:observe("MAIL_SUCCESS")
    equal(order.received, 0)
    attached = false
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    owner.crafting:observe("MAIL_SUCCESS")
    equal(order.received, 5)
    equal(order.status, "completed")

    local secondDraft = input(artisan.character)
    secondDraft.method = 2
    local second = assert(owner.crafting:create(secondDraft))
    world:step(10)
    equal(artisan.crafting:act(get(artisan, owner, second.id), "claim"), "craftAwaiting")
    world:step(8)
    attached = true
    owner.crafting:observe("MAIL_SHOW")
    owner.crafting:observe("MAIL_PICKUP_ATTEMPT", 1, 1)
    attached = false
    owner.crafting:observe("MAIL_INBOX_UPDATE")
    equal(second.received, 0)
    owner.crafting:observe("MAIL_SUCCESS")
    equal(second.sent, 0)
    equal(second.received, 5)
    equal(Order.state(second, owner.platform:serverTime()), "completed")
end)

test("a claim is confirmed when the registration was made while the customer was away", function()
    for _, older in ipairs({ false, true }) do
        local world, cores, players = setup()
        local owner, artisan = cores[1], cores[2]
        local order = assert(owner.crafting:create(input()))
        world:step(10)
        world:logout(players[1])
        world:logout(players[2])
        owner.crafting:data(false).artisans[artisan.character] = nil
        world:step(700)
        -- Versions before 3.43 do not announce their registrations at login.
        world.drop = older
                and function(packet)
                    return packet.channel == "GUILD" and packet.message:match("^R|") ~= nil
                end
            or nil
        owner = login(world, players[1], owner.db)
        world:step(30)
        artisan = login(world, players[2], artisan.db)
        world:step(60)
        equal(owner.crafting:registered(artisan.character, 197), not older)
        equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
        world:step(60)
        equal(get(owner, owner, order.id).assignee, artisan.character)
    end
end)

test("members who log in together all get the orders and the registrations", function()
    local world, cores, players = setup()
    local artisan, contender = cores[2], cores[3]
    artisan.profiles:requestMemberProfile(contender.character)
    world:step(12)
    local orders = {}
    for index = 1, 9 do
        orders[index] = assert(artisan.crafting:create(input(index == 9 and contender.character or nil)))
        world:step(11)
    end
    world:logout(players[3])
    contender.crafting:data(false).shared, contender.crafting:data(false).personal = {}, {}
    world:step(700)
    local from, newcomers = #world.traffic, { login(world, players[3], contender.db) }
    for index = 2, 12 do
        newcomers[index] = login(world, world:player("Login" .. index, 6))
    end
    world:step(180)
    for index, core in ipairs(newcomers) do
        equal(core.crafting:registered(artisan.character, 197), true)
        for number, order in ipairs(orders) do
            equal(core.crafting:get(artisan.character, order.id) ~= nil, number < 9 or index == 1)
        end
    end
    -- The first ones are answered at once, the others by one message to the guild.
    local alone, count = {}, 0
    for index = from + 1, #world.traffic do
        local packet = world.traffic[index]
        if packet.from == players[2] and packet.prefix == Codec.prefix then
            if packet.message:match("^P|") then
                equal(packet.target, contender.roster.members[contender.character].target)
            elseif
                packet.message:match("^S|")
                and packet.channel == "WHISPER"
                and not alone[packet.target]
            then
                alone[packet.target], count = true, count + 1
            end
        end
    end
    assert(count <= 2, count .. " members were answered one by one")
end)

test("an answer cut short by a full queue is given again at the next request", function()
    local world = World.new()
    local core = world:connect(world:player("Issuer", 1))
    world:step(2)
    local crafting, peer, now = core.crafting, "Player-1-0000BEEF", core.platform:time()
    crafting:data(true).artisans[core.character] = { [164] = { revision = 1, active = true } }
    core.sync.presentSince = function()
        return 1
    end
    local full, sent = true, 0
    crafting.transport.enqueue = function()
        sent = sent + (full and 0 or 1)
        return not full
    end
    crafting:reply(peer, now)
    equal(sent, 0)
    full = false
    crafting:reply(peer, now + 60)
    equal(sent, 1)
    -- A complete answer still counts for the whole window.
    crafting:reply(peer, now + 120)
    equal(sent, 1)
end)

test("an artisan who registers again after a new installation is an artisan for everybody", function()
    local world = World.new()
    local owner, artisan = world:player("Owner", 1), world:player("Artisan", 5)
    artisan.professionSlots = { 1 }
    artisan.professions = { [1] = { id = 165, name = "Leatherworking", rank = 100, maximum = 150 } }
    local reader, core = world:connect(owner), world:connect(artisan)
    world:step(30)
    for _, active in ipairs({ true, false }) do
        equal(core.crafting:setRegistration(165, active), "craftSaved")
        world:step(10)
        equal(reader.crafting:registered(artisan.guid, 165) or false, active)
    end
    world:logout(artisan)
    world:step(60)
    artisan.presence = 1
    core = world:connect(artisan)
    world:step(40)
    equal(core.crafting:setRegistration(165, true), "craftSaved")
    world:step(10)
    equal(reader.crafting:registered(artisan.guid, 165), true)
end)

test("an order without an artisan is told once a week, also after it is extended", function()
    local notices, at, day = {}, 1800000000, 86400
    local service = {
        core = {
            notify = function(_, key)
                notices[#notices + 1] = key
            end,
        },
    }
    local function new()
        return {
            owner = "Player-1-A",
            id = "0123456789abcdef",
            created = at,
            expires = at + 21 * day,
            status = "open",
            sent = 0,
            received = 0,
        }
    end
    local order = new()
    local function told(days)
        notices = {}
        addon.OrderLifecycle.remind(service, order, at + days * day)
        return table.concat(notices, " ")
    end
    equal(told(6), "")
    equal(told(7), "noticeOrderUnassigned")
    order.expires = at + 28 * day
    equal(told(8), "")
    equal(told(14), "noticeOrderUnassigned")
    order.expires = at + 35 * day
    equal(told(15), "")
    -- What depends on the deadline is told again for the new one.
    equal(told(33), "noticeOrderExpiring")
    order.expires = at + 40 * day
    equal(told(34), "")
    equal(told(38), "noticeOrderExpiring")
    equal(told(41), "noticeOrderExpired")
    equal(told(42), "")
    -- An order that expired soon after it was made, and lives on: nobody was told yet.
    order = new()
    order.expires = at + 4 * day
    equal(told(2), "noticeOrderExpiring")
    order.expires = at + 21 * day
    equal(told(7), "noticeOrderUnassigned")
    -- Versions before 3.44 kept one phase for both.
    order = new()
    order.reminderDeadline, order.reminderPhase = order.expires, 1
    equal(told(8), "")
    order.expires = at + 30 * day
    equal(told(9), "")
end)

test("a claim that cannot be confirmed any more is forgotten", function()
    local world, cores, players = setup()
    local owner, artisan, contender = cores[1], cores[2], cores[3]
    local function claims()
        return addon.count(owner.crafting.claims)
    end
    local order = assert(owner.crafting:create(input()))
    order.materialHolder, order.materials[1].received = cores[4].character, 2
    world:step(10)
    equal(artisan.crafting:act(get(artisan, owner, order.id), "claim"), "craftAwaiting")
    world:step(30)
    -- It waits until the materials of the artisan before are back, and an
    -- artisan still there repeats it.
    equal(order.assignee, nil)
    equal(claims(), 1)
    owner.crafting.claims = {}
    world:step(30)
    equal(claims(), 1)
    -- Who asked leaves the guild, and another artisan asks.
    players[2].guild = nil
    owner:rosterChanged(false)
    world:step(30)
    equal(claims(), 0)
    equal(contender.crafting:act(get(contender, owner, order.id), "claim"), "craftAwaiting")
    world:step(30)
    equal(claims(), 1)
    equal(owner.crafting:act(order, "refund", 2, 1), "craftSaved")
    world:step(60)
    equal(order.assignee, contender.character)
    equal(claims(), 0)
end)

test("an order extended after this client archived it comes back, an old copy does not", function()
    local world, cores, players = setup()
    local owner, day = cores[1], 86400
    local order = assert(owner.crafting:create(input()))
    order.materials = {}
    world:step(20)
    local early = Codec.fragments(order)
    -- The member is away from the day the order expires.
    world.now = world.now + 20 * day
    world:step(4)
    local saved = cores[4].db
    world:logout(players[4])
    world.now = world.now + 5 * day
    world:step(4)
    equal(owner.crafting:act(order, "extend", 6), "craftSaved")
    world.now = world.now + 6 * day
    world:step(4)
    local member = login(world, players[4], saved)
    world:step(120)
    equal(get(member, owner, order.id).revision, order.revision)
    equal(Order.state(get(member, owner, order.id), member.platform:serverTime()), "open")
    -- Archived again with the last dates, it stays closed for the first copy.
    world.now = world.now + 40 * day
    local data, at = member.crafting:data(false), member.platform:serverTime()
    member.crafting:compact(data, data.shared, false, at)
    equal(member.crafting:get(owner.character, order.id), nil)
    for _, packet in ipairs(early) do
        member:receive(Codec.prefix, packet, "GUILD", players[1].name)
    end
    equal(member.crafting:get(owner.character, order.id), nil)
end)
