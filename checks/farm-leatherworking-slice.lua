local source = assert(arg[1])
local addon = {}
for _, name in ipairs({ "Base", "Locale", "Profile", "SignalModel", "ProfessionAdvice",
    "RewardRecipeMaterials", "AuctionPurchases", "FarmLeatherworkingSlice" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end

local skill = { id = 165, rank = 30, maximum = 39 }
local kit = { id = 2152, difficulty = "medium", skillUpConfirmed = true, gates = "clear",
    materials = { { quantity = 1, options = { { id = 2318 } } } } }
local capture = { rank = 30, maximum = 39, recipes = { kit } }
local bag = { slots = { [4] = { id = 2318, count = 2 }, [5] = { id = 2934, count = 3 } } }
local record = { farmInventory = {
    bags = { complete = true, observedAt = 101, containers = { [0] = bag } },
    bank = { complete = true, observedAt = 99, containers = {
        [6] = { slots = { { id = 2318, count = 10 } } },
    } },
    mailbox = { observedAt = 98, slots = { { id = 2318, count = 5 } } },
} }
local skinning
local function run(previous)
    return addon.FarmLeatherworkingSlice.plan(skill, "Horde", 5,
        { capture = capture, record = record, skinning = skinning, previous = previous })
end

local ready = run()
assert(ready.scope == "slice" and ready.status == "covered" and ready.recipe == 2152)
assert(ready.evidence == "conditional" and ready.from == 30 and ready.target == nil)
assert(ready.lotOnly and ready.recalculateAfterCraft and not ready.skillGainGuaranteed)
local row = ready.materials[1]
assert(ready.craftCount == 1 and row.total == 1 and row.inBags == 2 and row.bagsObservedAt == 101)
assert(row.locations[1].container == 0 and row.locations[1].slot == 4)
assert(row.locations[1].quantity == 2 and bag.slots[4].count == 2)
assert(run(ready).status == "await_craft_observation")
skill.rank, capture.rank = 31, 31
assert(run(ready).status == "await_craft_observation")
record.farmInventory.bags.observedAt = 102
assert(run(ready).from == 31 and run(ready).craftCount == 1)

bag.slots[4] = nil
local short = run().materials[1]
-- The last read of the bank, then of the mail, counts as stock.
assert(short.inBags == 0 and not short.uncovered and #short.actions == 1 and run().status == "withdraw")
assert(short.actions[1].kind == "withdraw" and short.actions[1].source == "bank" and short.actions[1].quantity == 1)
assert(short.actions[1].saved and short.reserves.bank == 10)
record.farmInventory.bank.containers[6].slots = {}
short = run().materials[1]
assert(short.actions[1].source == "mailbox" and short.actions[1].saved and short.reserves.mailbox == 5)
record.farmInventory.mailbox.slots = {}
short = run().materials[1]
assert(#short.actions == 1 and short.actions[1].kind == "purchase" and not short.actions[1].priceKnown)
skinning = { id = 393, rank = 1 }
short = run().materials[1]
assert(#short.actions == 2 and short.actions[2].kind == "gather")
assert(short.actions[2].map == 1411 and short.actions[2].zone.npcName == "Dire Mottled Boar")
skinning.rank = 0
assert(#run().materials[1].actions == 1)

-- The learned conversion is never inserted speculatively in the kit.
capture.recipes[2] = { id = 2881, skillUpConfirmed = true, gates = "clear",
    materials = { { quantity = 3, options = { { id = 2934 } } } } }
assert(run().materials[1].uncovered == 1)
capture.rank = 29
assert(run().status == "await_recipe_observation")
capture.rank, kit.gates = 31, "gated"
assert(run().status == "await_eligible_attempt_recipe")
kit.gates, kit.materials[1].quantity = "clear", 2
assert(run().status == "unverified_materials")
kit.materials[1].quantity = 1
record.farmPending = { bank = true }
assert(run().status == "verify_reserves" and run().materials[1].actions[1].source == "bank")
record.farmPending.bags = true
assert(run().status == "await_inventory")
record.farmPending, record.farmInventory.bags.complete = nil, false
assert(run().status == "await_inventory")
record.farmInventory.bags.complete = true
skill.rank, skill.maximum = 31, 31
assert(run().status == "at_cap")
print("PASS Light Armor Kit single lot, observed provenance, fresh observation boundary and sources")


local pants = { id = 10548, difficulty = "optimal", skillUpConfirmed = true, gates = "clear", materials = {
    { quantity = 14, options = { { id = 4304 } } },
    { quantity = 4, options = { { id = 4291 } } },
} }
skill.rank, skill.maximum = 205, 225
capture.rank, capture.maximum, capture.recipes = 205, 225, { pants }
local inv = record.farmInventory
inv.bags = { complete = true, observedAt = 200, containers = {
    [0] = { slots = { { id = 4304, count = 100 }, { id = 4291, count = 50 } } },
} }
inv.bank = { complete = true, observedAt = 200, containers = {
    [6] = { slots = { { id = 4304, count = 50 }, { id = 4291, count = 40 } } },
} }
inv.mailbox = { observedAt = 200, slots = { { id = 4304, count = 999 } } }
local withdrawal = { source = "bank", bags = inv.bags, snapshot = inv.bank }
local function batch(skin, level, verifiedWithdrawal)
    return addon.FarmLeatherworkingSlice.plan(skill, "Horde", level,
        { capture = capture, record = record, skinning = skin, withdrawal = verifiedWithdrawal })
end
local function action(row, kind)
    for _, entry in ipairs(row.actions) do
        if entry.kind == kind then return entry end
    end
end

local result = batch(nil, 44, withdrawal)
local leather, thread = table.unpack(result.materials)
assert(result.scope == "slice" and result.craftCount == 20 and result.target == 225 and result.skillGainGuaranteed)
assert(leather.total == 280 and leather.inBags == 100 and not leather.uncovered)
assert(action(leather, "in_bags").quantity == 100 and action(leather, "withdraw").quantity == 50)
assert(action(leather, "withdraw").source == "bank" and not action(leather, "withdraw").saved)
local mail = leather.actions[3]
assert(mail.kind == "withdraw" and mail.source == "mailbox" and mail.quantity == 130 and mail.saved)
assert(not action(leather, "purchase") and not action(leather, "gather"))
assert(thread.total == 80 and thread.inBags == 50 and action(thread, "withdraw").quantity == 30)
assert(not thread.uncovered and not action(thread, "purchase"))

result = batch({ id = 393, rank = 220 }, 44)
leather, thread = table.unpack(result.materials)
assert(action(leather, "withdraw").saved, "same timestamp is not a live read")
assert(result.status == "withdraw" and not leather.uncovered and not action(leather, "gather"))
-- A stock read earlier shortens the search instead of blocking it.
inv.mailbox.slots = {}
result = batch({ id = 393, rank = 220 }, 44)
leather, thread = table.unpack(result.materials)
assert(result.status == "withdraw" and leather.uncovered == 130 and leather.missing == 130)
assert(action(leather, "gather").quantity == 130 and action(leather, "purchase").quantity == 130)
assert(action(leather, "withdraw").quantity == 50 and leather.reserves.bank == 50)
assert(not action(leather, "verify_reserve"))
assert(not thread.missing and not action(thread, "purchase"), "the bank covers the thread")
record.farmPending = { bank = true }
result = batch({ id = 393, rank = 220 }, 44)
assert(result.status == "verify_reserves" and not action(result.materials[1], "gather"), "unknown stock comes first")
record.farmPending = nil
inv.bank.containers[6].slots, inv.mailbox.slots = {}, {}
leather, thread = table.unpack(batch({id = 393, rank = 220}, 44).materials)
assert(action(leather, "gather").map == 1444 and action(leather, "gather").npc == 5292)
assert(action(thread, "purchase").source == "vendor" and action(thread, "purchase").quantity == 30)
-- Before the yetis are within reach: the hyenas of Tanaris, then nothing.
assert(action(batch({ id = 393, rank = 219 }, 44).materials[1], "gather").npc == 5425)
assert(action(batch({ id = 393, rank = 220 }, 43).materials[1], "gather").map == 1446)
assert(not action(batch({ id = 393, rank = 209 }, 44).materials[1], "gather"))
assert(not action(batch({ id = 393, rank = 220 }, 39).materials[1], "gather"))

skill.rank, capture.rank = 218, 218
skill.maximum, capture.maximum = 220, 220
inv.bags = { complete = true, observedAt = 201, containers = {
    [0] = { slots = { { id = 4304, count = 26 }, { id = 4291, count = 11 } } },
} }
result = batch(nil, 44, withdrawal)
leather, thread = table.unpack(result.materials)
assert(result.target == 220 and result.craftCount == 2)
assert(leather.total == 28 and leather.uncovered == 2 and not action(leather, "withdraw"))
assert(thread.total == 8 and action(thread, "in_bags").quantity == 8)
inv.mailbox = { observedAt = 201, slots = { [4] = { id = 4304, count = 2 } } }
result = batch(nil, 44, { source = "mailbox", bags = inv.bags, snapshot = inv.mailbox })
assert(result.status == "withdraw" and action(result.materials[1], "withdraw").source == "mailbox")
assert(action(result.materials[1], "withdraw").quantity == 2)
assert(inv.bags.containers[0].slots[1].count == 26 and inv.mailbox.slots[4].count == 2)

pants.difficulty = "medium"
assert(batch().status == "await_eligible_orange_recipe")
pants.difficulty, pants.gates = "optimal", "gated"
assert(batch().status == "await_eligible_orange_recipe")
pants.gates, pants.skillUpConfirmed = "clear", false
assert(batch().status == "await_eligible_orange_recipe")
pants.skillUpConfirmed, pants.materials[1].quantity = true, 13
assert(batch().status == "unverified_materials")
pants.materials[1].quantity = 14
inv.bags.complete = false
assert(batch().status == "await_inventory")
inv.bags.complete = true
skill.rank, capture.rank = 220, 220
assert(batch().status == "at_cap")
skill.rank, capture.rank, skill.maximum, capture.maximum = 225, 225, 300, 300
assert(batch().status == "await_eligible_estimate_recipe") -- Rugged Armor Kit needs its own observation.
print("PASS Nightscape Pants exact orange batch, capped replan, independent reserves and catalog sources")
