-- Offline CPU benchmark. Invoke from either source tree with the same Lua 5.1.
bit = require("bit")
local addon = {}
for line in io.lines("Viperium/Viperium.toc") do
    if line:match("%.lua$") and line ~= "Main.lua" then
        assert(loadfile("Viperium/" .. line))("Viperium", addon)
    end
end
local U = addon.Upgrade
local function gear(id, invType)
    return {
        id = id,
        identity = tostring(id),
        link = "item:" .. id,
        invType = invType,
        stats = { strength = id, stamina = 10 },
        eligible = true,
        minLevel = 1,
        unique = false,
        observedAt = 1800000000,
        itemLevel = id,
        metadata = { set = { state = "known" } },
        eligibility = { state = "known", value = true },
        requirementsRead = true,
    }
end
local member = { guid = "fixture", classID = 1, level = 40 }
local profile = {
    buildStatus = "committed",
    combat = { role = "DAMAGER", primary = 1 },
    talents = { values = {} },
    equipment = {},
}
local context = U.context(member, profile, 1, true)
local equipment = {}
local slotTypes = {
    "INVTYPE_HEAD",
    "INVTYPE_NECK",
    "INVTYPE_SHOULDER",
    "INVTYPE_CLOAK",
    "INVTYPE_CHEST",
    "INVTYPE_BODY",
    "INVTYPE_TABARD",
    "INVTYPE_WRIST",
    "INVTYPE_HAND",
    "INVTYPE_WAIST",
    "INVTYPE_LEGS",
    "INVTYPE_FEET",
    "INVTYPE_FINGER",
    "INVTYPE_FINGER",
    "INVTYPE_TRINKET",
    "INVTYPE_TRINKET",
    "INVTYPE_WEAPONMAINHAND",
    "INVTYPE_WEAPONOFFHAND",
    "INVTYPE_RANGED",
}
local core = {
    character = member.guid,
    roster = { members = { [member.guid] = member } },
    profiles = {
        localProfile = function()
            return profile
        end,
        scoringProfile = function()
            return profile
        end,
    },
    platform = {
        api = {
            CanDualWield = function()
                return true
            end,
            C_PlayerInfo = {
                CanUseItem = function()
                    return true
                end,
            },
        },
        read = function(_, fn, ...)
            if fn then
                return fn(...)
            end
        end,
        serverTime = function()
            return 1800000005
        end,
    },
}
local service = addon.Upgrades.new(core)
for i, slot in ipairs(addon.Profile.slots) do
    local item = gear(i, slotTypes[i])
    equipment[slot] = item
    profile.equipment[slot] = { id = i, link = item.link, observedAt = item.observedAt }
    service.items[item.link] = item
end
local item = gear(100, "INVTYPE_CHEST")
local inputs = {}
for i = 1, 100 do
    local candidate = gear(99 + i, "INVTYPE_CHEST")
    local key = tostring(candidate.id)
    service.items[key] = candidate
    inputs[i] = key
end
local function encode(value)
    if type(value) ~= "table" then
        local str = type(value) == "number" and string.format("%.17g", value) or tostring(value)
        return type(value) .. #str .. ":" .. str
    end
    local rows = {}
    for key, entry in pairs(value) do
        rows[#rows + 1] = encode(key) .. encode(entry)
    end
    table.sort(rows)
    return "{" .. table.concat(rows) .. "}"
end
local function parity(label, result)
    if U.materializeEvidence then
        U.materializeEvidence(result)
    end
    print(
        label,
        addon.sha256(encode(result)),
        result.delta,
        result.dataConfidence,
        result.modelConfidence,
        #result.contextFingerprint
    )
end
local mode = arg[1] or "pure"
if mode == "parity" then
    parity("pure", assert(U.compare(item, equipment, context)))
    local simulation = U.context(member, profile, 1, true, "TANK")
    parity("simulation", assert(U.compare(item, equipment, simulation)))
    local ring = gear(500, "INVTYPE_FINGER")
    equipment.Finger0Slot.effects = { { kind = "trigger", text = "unknown", source = "fixture" } }
    equipment.Finger0Slot.stats.strength = 1
    parity("alternative", assert(U.compare(ring, equipment, context)))
    equipment.Finger0Slot.effects = nil
    equipment.Finger0Slot.stats.strength = 13
    parity("service", assert(service:measure(inputs[1], assert(service:loadout(member)))))
    parity(
        "capacity",
        assert(U.comparisonResult({
            item = {
                id = 1000,
                bagKind = "regular",
                capacity = 18,
                family = 0,
                eligibility = { state = "known", value = true },
            },
            bag = { id = 1001, size = 10, ordinal = 1, family = 0 },
            baseline = 10,
            value = 18,
            delta = 8,
            metric = "capacity",
            deltaPartial = false,
            partial = false,
        }, {
            level = 40,
            bagKind = "regular",
            family = 0,
            bagSlots = { Bag_1 = { id = 1001, size = 10, family = 0 } },
        }))
    )
    return
end
local n = 1500
local prepared = mode == "prepared" and U.prepareEvidence and U.prepareEvidence(context, nil, nil, equipment)
local isService = mode:match("^service%-")
for r = 1, 3 do
    local loadout = isService and assert(service:loadout(member))
    if mode == "service-warm" or mode == "service-invalidated" then
        assert(service:measure(inputs[1], loadout))
    end
    collectgarbage("collect")
    local t, checksum = os.clock(), 0
    for i = 1, n do
        local result
        if isService then
            if (i - 1) % 100 == 0 then
                if mode == "service-cold" then
                    loadout = assert(service:loadout(member))
                elseif mode == "service-invalidated" then
                    service:dirty(true)
                end
            end
            result = assert(service:measure(inputs[(i - 1) % 100 + 1], loadout))
        else
            result = assert(U.compare(item, equipment, context, nil, nil, prepared))
            if mode == "detail" then
                assert(result.contextFingerprint)
            end
        end
        checksum = checksum + result.delta
    end
    print(
        string.format(
            "%s repetition=%d ms/100=%.4f checksum=%.12g",
            mode,
            r,
            (os.clock() - t) * 100000 / n,
            checksum
        )
    )
end
