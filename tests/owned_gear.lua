-- What a new piece has to beat (OwnedGear): the best of what is worn, in the
-- bags and in the bank, for each role of the character.
local addon, World, equal, test = ...
local Owned, Upgrade = addon.OwnedGear, addon.Upgrade

local member = { classID = 2, level = 60 }

local function piece(id, invType, stats, extra)
    local item = {
        id = id,
        identity = "item:" .. id,
        link = World.itemLink(id, "Piece"),
        name = "Piece " .. id,
        invType = invType,
        stats = stats,
        itemLevel = 60,
        minLevel = 50,
        requirementsRead = true,
        unique = false,
    }
    for key, value in pairs(extra or {}) do
        item[key] = value
    end
    return item
end

local function weapon(id, invType, stats)
    return piece(id, invType, stats, { weapon = true, speed = 2.5 })
end

-- A service that owns `items` ({ item, "bags" or "bank" }) and wears `worn`.
local function fixture(worn, items)
    local byID, stored, combat = {}, { bags = {}, bank = {} }, false
    local record = {}
    local service = {
        personalRevision = 1,
        core = {
            character = "me",
            private = {
                record = function()
                    return record
                end,
            },
            profiles = {},
            platform = {
                api = {
                    C_PlayerInfo = {
                        CanUseItem = function(id)
                            return not byID[id].forbidden
                        end,
                    },
                },
                read = function(_, call, ...)
                    return call and call(...)
                end,
                inCombat = function()
                    return combat
                end,
            },
        },
        usable = function() end,
        resolve = function(_, input)
            local item = byID[(addon.Order.item(input))]
            if item and item.loading then
                return nil, "upgradeLoading"
            end
            return item
        end,
    }
    local function own(rows)
        stored = { bags = {}, bank = {} }
        for _, row in ipairs(rows) do
            byID[row[1].id] = row[1]
            table.insert(stored[row[2]], { id = row[1].id, link = row[1].link, count = 1 })
        end
        for kind, slots in pairs(stored) do
            record[kind] = { observedAt = 10, containers = { { slots = slots } } }
        end
    end
    own(items)
    local equipment = {}
    for _, slot in ipairs(addon.Profile.slots) do
        equipment[slot] = worn[slot] or false
    end
    local function loadout(mode)
        return {
            own = true,
            personalRevision = service.personalRevision,
            personalOwner = "me",
            level = member.level,
            referenceAt = 100000,
            equipment = equipment,
            context = Upgrade.context(member, { combat = { role = "TANK" } }, nil, false, mode),
        }
    end
    return service, loadout, own, function(value)
        combat = value
    end
end

test("owned gear: each role is compared with its own set, wherever it is", function()
    local plate = piece(1, "INVTYPE_CHEST", { stamina = 30, armor = 800 })
    local robe = piece(2, "INVTYPE_CHEST", { spellPower = 60, intellect = 20 })
    local helm = piece(3, "INVTYPE_HEAD", { spellPower = 30 })
    local forbidden = piece(4, "INVTYPE_CHEST", { spellPower = 900 }, { forbidden = true })
    local later = piece(5, "INVTYPE_CHEST", { spellPower = 900 }, { minLevel = 61 })
    local service, loadout = fixture({ ChestSlot = plate }, {
        { robe, "bank" },
        { helm, "bags" },
        { forbidden, "bags" },
        { later, "bags" },
    })
    local worn = loadout("HEALER")
    local healing = Owned.best(service, worn, "role:HEALER")
    equal(healing.equipment.ChestSlot.id, 2)
    equal(healing.equipment.ChestSlot.held, "bank")
    equal(healing.equipment.ChestSlot.observedAt, 100000)
    equal(healing.equipment.HeadSlot.id, 3)
    equal(healing.equipment.HeadSlot.held, "bags")
    -- The worn loadout and the read item stay as they were.
    equal(worn.equipment.ChestSlot.id, 1)
    equal(robe.held, nil)
    equal(Owned.best(service, loadout("TANK"), "role:TANK").equipment.ChestSlot.id, 1)
    -- Nobody else's equipment is touched.
    worn.own = false
    equal(Owned.best(service, worn, "role:HEALER"), worn)
end)

test("owned gear: a piece not known in full does not take the place of the worn one", function()
    local worn = piece(1, "INVTYPE_CHEST", { spellPower = 10 })
    local unclear = piece(2, "INVTYPE_CHEST", { spellPower = 90 }, { partial = true })
    local unread = piece(3, "INVTYPE_CHEST", { spellPower = 80 }, {
        setState = "missing",
    })
    local clear = piece(4, "INVTYPE_CHEST", { spellPower = 40 })
    local service, loadout = fixture({ ChestSlot = worn }, { { unclear, "bags" }, { unread, "bank" } })
    equal(Owned.best(service, loadout("HEALER"), "role:HEALER").equipment.ChestSlot.id, 1)
    service, loadout = fixture({ ChestSlot = worn }, { { unclear, "bags" }, { clear, "bank" } })
    equal(Owned.best(service, loadout("HEALER"), "role:HEALER").equipment.ChestSlot.id, 4)
end)

test("owned gear: a kind of armor never suggested is not what a suggestion has to beat", function()
    -- A Paladin of level 60 is advised plate, or mail when it scores higher.
    local function chest(id, stamina, kind)
        return piece(id, "INVTYPE_CHEST", { stamina = stamina }, { armor = true, subclass = kind })
    end
    local plate, mail, leather = chest(1, 10, 4), chest(2, 40, 3), chest(3, 90, 2)
    local function toBeat(worn, rows)
        local service, loadout = fixture({ ChestSlot = worn }, rows)
        return Owned.best(service, loadout("TANK"), "role:TANK").equipment.ChestSlot.id
    end
    equal(toBeat(plate, { { leather, "bags" } }), 1)
    equal(toBeat(plate, { { leather, "bags" }, { mail, "bank" } }), 2)
    -- Really worn, it stays the piece to beat.
    equal(toBeat(leather, { { plate, "bags" } }), 3)
end)

test("owned gear: rings keep the two best, weapons count together", function()
    local function ring(id, power)
        return piece(id, "INVTYPE_FINGER", { spellPower = power }, { category = nil })
    end
    local staff = weapon(20, "INVTYPE_2HWEAPON", { spellPower = 40 })
    local mace = weapon(21, "INVTYPE_WEAPONMAINHAND", { spellPower = 30 })
    local shield = piece(22, "INVTYPE_SHIELD", { spellPower = 25 })
    local worn = { Finger0Slot = ring(10, 5), Finger1Slot = ring(11, 12), MainHandSlot = staff }
    local service, loadout, own = fixture(worn, {
        { ring(12, 9), "bags" },
        { ring(13, 20), "bank" },
        { mace, "bags" },
        { shield, "bank" },
    })
    local held = Owned.best(service, loadout("HEALER"), "role:HEALER").equipment
    local rings = { held.Finger0Slot.id, held.Finger1Slot.id }
    table.sort(rings)
    equal(rings[1], 11)
    equal(rings[2], 13)
    -- Neither is better than the staff alone, both together are.
    equal(held.MainHandSlot.id, 21)
    equal(held.SecondaryHandSlot.id, 22)
    own({ { mace, "bags" } })
    held = Owned.best(service, loadout("HEALER"), "role:HEALER").equipment
    equal(held.MainHandSlot.id, 20)
    equal(held.SecondaryHandSlot, false)
end)

test("owned gear: the hit of the worn pieces does not count for the owned ones", function()
    -- The hit of one kind of attack moves the percentage of who attacks so.
    for stat, left in pairs({ hit = 1.5, spellHit = 1.5, feralHit = 3 }) do
        local plate = piece(1, "INVTYPE_CHEST", { spellPower = 10, [stat] = 20 })
        local robe = piece(2, "INVTYPE_CHEST", { spellPower = 200, [stat] = 5 })
        local service, loadout = fixture({ ChestSlot = plate }, { { robe, "bags" } })
        local worn = loadout("HEALER")
        worn.context.capState = { hit = { current = 3, factor = 0.1 } }
        local held = Owned.best(service, worn, "role:HEALER")
        equal(held.equipment.ChestSlot.id, 2)
        equal(held.context.capState.hit.current, left, stat)
        equal(worn.context.capState.hit.current, 3)
    end
end)

test("owned gear: the pieces to put on now are the better ones in the bags", function()
    local plate = piece(1, "INVTYPE_CHEST", { spellPower = 10 })
    local robe = piece(2, "INVTYPE_CHEST", { spellPower = 60 })
    local helm = piece(3, "INVTYPE_HEAD", { spellPower = 30 })
    local belt = piece(4, "INVTYPE_WAIST", { spellPower = 30 })
    local mace = weapon(5, "INVTYPE_WEAPONMAINHAND", { spellPower = 40 })
    local tome = piece(6, "INVTYPE_HOLDABLE", { spellPower = 20 })
    local service, loadout, own = fixture({ ChestSlot = plate }, {
        { belt, "bank" },
        { robe, "bags" },
        { helm, "bags" },
    })
    local function toWear()
        Owned.best(service, loadout("HEALER"), "active")
        local names = {}
        for index, row in ipairs(Owned.toWear(service)) do
            names[index] = row.slot .. "=" .. row.item.id
        end
        return table.concat(names, " ")
    end
    -- Nothing is known before the first look.
    equal(#Owned.toWear(service), 0)
    equal(toWear(), "HeadSlot=3 ChestSlot=2")
    own({ { mace, "bags" }, { tome, "bags" } })
    equal(toWear(), "MainHandSlot=5 SecondaryHandSlot=6")
    -- A weapon whose other half is in the bank waits for it.
    own({ { mace, "bags" }, { tome, "bank" }, { helm, "bags" } })
    equal(toWear(), "HeadSlot=3")
    -- Once worn, what was solved for the old equipment says nothing.
    service.personalRevision = 2
    equal(#Owned.toWear(service), 0)
end)

test("owned gear: only a different best set retires the comparisons", function()
    local plate = piece(1, "INVTYPE_CHEST", { spellPower = 10 })
    local robe = piece(2, "INVTYPE_CHEST", { spellPower = 60 })
    local rag = piece(3, "INVTYPE_CHEST", { spellPower = 1 })
    local late = piece(4, "INVTYPE_CHEST", { spellPower = 90 }, { loading = true })
    local service, loadout, own, fight = fixture({ ChestSlot = plate }, { { rag, "bags" } })
    -- A look takes one build for each call: twice is enough for the only one.
    local function refresh(now)
        return Owned.refresh(service, now) or Owned.refresh(service, now)
    end
    equal(refresh(0), false)
    local worn = loadout("HEALER")
    equal(Owned.best(service, worn, "role:HEALER"), worn)
    own({ { rag, "bags" }, { piece(9, "INVTYPE_CHEST", { spellPower = 2 }), "bags" } })
    equal(refresh(10), false)
    own({ { rag, "bags" }, { robe, "bank" } })
    fight(true)
    equal(refresh(20), false)
    fight(false)
    equal(refresh(20), true)
    equal(refresh(30), false)
    -- A page that reads the new set first does not hide the change.
    own({ { rag, "bags" } })
    equal(Owned.best(service, loadout("HEALER"), "role:HEALER").equipment.ChestSlot.id, 1)
    equal(refresh(40), true)
    -- A piece the game is still loading counts when it arrives.
    own({ { late, "bank" } })
    equal(refresh(50), false)
    late.loading, service.arrivalRevision = nil, 1
    equal(refresh(60), true)
    equal(Owned.best(service, loadout("HEALER"), "role:HEALER").equipment.ChestSlot.id, 4)
end)
