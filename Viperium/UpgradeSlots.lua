local _, addon = ...
-- Where an item goes, which worn pieces make place for it and what keeps it
-- out: the hands, the unique items and the armor of the class.
local Upgrade = addon.Upgrade

local slots = {
    INVTYPE_HEAD = { "HeadSlot" },
    INVTYPE_NECK = { "NeckSlot" },
    INVTYPE_SHOULDER = { "ShoulderSlot" },
    INVTYPE_CLOAK = { "BackSlot" },
    INVTYPE_CHEST = { "ChestSlot" },
    INVTYPE_ROBE = { "ChestSlot" },
    INVTYPE_WRIST = { "WristSlot" },
    INVTYPE_HAND = { "HandsSlot" },
    INVTYPE_WAIST = { "WaistSlot" },
    INVTYPE_LEGS = { "LegsSlot" },
    INVTYPE_FEET = { "FeetSlot" },
    INVTYPE_FINGER = { "Finger0Slot", "Finger1Slot" },
    INVTYPE_TRINKET = { "Trinket0Slot", "Trinket1Slot" },
    INVTYPE_WEAPON = { "MainHandSlot", "SecondaryHandSlot" },
    INVTYPE_WEAPONMAINHAND = { "MainHandSlot" },
    INVTYPE_WEAPONOFFHAND = { "SecondaryHandSlot" },
    INVTYPE_2HWEAPON = { "MainHandSlot" },
    INVTYPE_SHIELD = { "SecondaryHandSlot" },
    INVTYPE_HOLDABLE = { "SecondaryHandSlot" },
    INVTYPE_RANGED = { "RangedSlot" },
    INVTYPE_RANGEDRIGHT = { "RangedSlot" },
    INVTYPE_THROWN = { "RangedSlot" },
    -- Librams, idols and totems. Forever relics carry only equip effects in the
    -- 71346 item data, so they compare only when native stats are readable.
    INVTYPE_RELIC = { "RangedSlot" },
}

local armorSlots = {
    INVTYPE_HEAD = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true,
    INVTYPE_ROBE = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
}

function Upgrade.slotOptions(invType)
    return slots[invType]
end

function Upgrade.isArmorSlot(item)
    return armorSlots[item.invType] == true
end

-- A modeled preference, not an item-use eligibility test. Returns whether the
-- armor type may be suggested automatically, and whether it is lighter than
-- the class preference. One kind lighter is suggested through its score: the
-- lower armor value already counts against it, and no Forever armor-type bonus
-- was found that would justify a further penalty. Two kinds lighter never is,
-- and cloth only for a caster or a healer.
function Upgrade.recommendsArmor(item, context)
    local preferred = context.preferredArmor
    if
        not preferred
        or not item.armor
        or not Upgrade.isArmorSlot(item)
        or not addon.isInteger(item.subclass, 1, 4)
    then
        return true, false
    end
    local lighter = item.subclass < preferred
    local allowed = item.subclass == preferred
        or item.subclass == preferred - 1
            and (item.subclass > 1 or context.scale == "caster" or context.scale == "HEALER")
    return allowed, lighter
end

-- Whether a two-handed weapon leaves the off hand empty.
function Upgrade.coversOffhand(equipment)
    local main = equipment.MainHandSlot
    return main and main.invType == "INVTYPE_2HWEAPON" and equipment.SecondaryHandSlot == false
end

local function oneHandMain(item)
    return item
        and item.weapon
        and (item.invType == "INVTYPE_WEAPON" or item.invType == "INVTYPE_WEAPONMAINHAND")
end

local function oneHandOff(item)
    return item
        and item.weapon
        and (item.invType == "INVTYPE_WEAPON" or item.invType == "INVTYPE_WEAPONOFFHAND")
end

local function shieldOrHoldable(item)
    return item and (item.invType == "INVTYPE_SHIELD" or item.invType == "INVTYPE_HOLDABLE")
end

--- The slots an item empties when it goes in `slot`, or nil when it cannot;
--- the second value says that the answer is not certain.
function Upgrade.replacements(item, slot, equipment, context)
    if slot ~= "MainHandSlot" and slot ~= "SecondaryHandSlot" then
        return { slot }
    end
    local main, off = equipment.MainHandSlot, equipment.SecondaryHandSlot
    local mainTwo = main and main.weapon and main.invType == "INVTYPE_2HWEAPON"
    -- An exceptional or inconsistent equipped pair is not evidence that a different
    -- two-handed weapon can coexist with an offhand. No native rule for that pair.
    if
        (main and not mainTwo and not oneHandMain(main))
        or (off and not oneHandOff(off) and not shieldOrHoldable(off))
        or (mainTwo and off)
    then
        return nil
    end
    -- Remote item-use eligibility and hand capability are inferred, not native.
    local conditional = context.remoteHands == true
        or (oneHandOff(off) and (main == false or context.dualWield == false))
    if slot == "SecondaryHandSlot" then
        if main == nil or mainTwo or off == nil then
            return nil
        end
        if oneHandOff(item) then
            if not oneHandMain(main) or context.dualWield == false then
                return nil
            end
            conditional = conditional or context.dualWield ~= true
        elseif shieldOrHoldable(item) then
            conditional = conditional or main == false
        else
            return nil
        end
        return { slot }, conditional
    end
    if item.invType == "INVTYPE_2HWEAPON" and item.weapon then
        if off == nil then
            return nil
        end
        if Upgrade.coversOffhand(equipment) then
            return { "MainHandSlot" }, conditional
        end
        return { "MainHandSlot", "SecondaryHandSlot" }, conditional
    end
    if not oneHandMain(item) or (mainTwo and off == nil) then
        return nil
    end
    if off == nil or (oneHandOff(off) and context.dualWield ~= true) then
        conditional = true
    end
    return { slot }, conditional
end

-- What tells two pieces of the same item apart, from its link: the random
-- suffix and the bonuses. The enchant, the gems, who made it and where it
-- dropped do not make it another item. Empty for a plain piece, as the
-- catalogue reads them all.
local function variety(item)
    local _, identity = addon.Order.item(item.identity)
    if not identity then
        _, identity = addon.Order.item(item.link)
    end
    local fields = {}
    for field in ((identity or "") .. ":"):gmatch("([^:]*):") do
        fields[#fields + 1] = field
    end
    -- item, ID, enchant, four gems, suffix, unique, level, specialization,
    -- modifiers, context, number of bonuses and the bonuses.
    local parts, suffix = {}, fields[8] or ""
    if suffix ~= "" and suffix ~= "0" then
        parts[1] = "s" .. suffix
    end
    for index = 15, 14 + math.min(tonumber(fields[14]) or 0, #fields) do
        parts[#parts + 1] = "b" .. (fields[index] or "")
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

--- Whether two pieces ({ id, identity or link }) are the same item for a
--- suggestion. The links alone do not say it: the one of a worn piece carries
--- its enchant and where it comes from, the one of the catalogue does not.
function Upgrade.sameItem(a, b)
    if not a or not b or a.id ~= b.id then
        return false
    elseif a.id == nil then
        return a.identity == b.identity
    end
    local left, right = variety(a), variety(b)
    return left == "" or right == "" or left == right
end

--- Whether an item is one of the pieces of `equipment`, in any slot.
function Upgrade.isWorn(item, equipment)
    for _, equipped in pairs(equipment or {}) do
        if type(equipped) == "table" and equipped.id == item.id and Upgrade.sameItem(equipped, item) then
            return true
        end
    end
    return false
end

local function jewelry(item)
    return item.invType == "INVTYPE_FINGER" or item.invType == "INVTYPE_TRINKET"
end

function Upgrade.ranged(item)
    local options = slots[item.invType]
    return options and options[1] == "RangedSlot"
end

--- Whether the worn pieces that stay forbid an item because it is unique; the
--- second value says that it is not certain.
function Upgrade.uniqueConflict(item, equipment, removed)
    local relevant = slots[item.invType]
    local conditional = false
    if jewelry(item) then
        conditional = item.unique == nil or item.uniqueCategoryIncomplete
        for _, slot in ipairs(relevant) do
            if not removed[slot] and equipment[slot] == nil then
                conditional = true
            end
        end
        -- A known retained jewel can also carry a category shared with another
        -- inventory type. Do not assume a missing category is a distinct group,
        -- unless the text of the item says that its limit is its own.
        for slot, equipped in pairs(equipment) do
            if equipped and not removed[slot] and (jewelry(equipped) or equipped.id == item.id) then
                if equipped.unique == nil or equipped.uniqueCategoryIncomplete then
                    conditional = true
                elseif equipped.id == item.id then
                    if
                        item.unique ~= equipped.unique
                        or item.category ~= equipped.category
                        or item.limit ~= equipped.limit
                    then
                        conditional = true
                    end
                elseif item.category and item.category == equipped.category then
                    if item.limit ~= equipped.limit then
                        conditional = true
                    end
                elseif
                    (item.unique or item.category or item.uniqueCategoryIncomplete)
                    and (equipped.unique or equipped.category or equipped.uniqueCategoryIncomplete)
                    and (not item.category or not equipped.category)
                    and not (item.uniqueAlone or equipped.uniqueAlone)
                then
                    conditional = true
                end
            end
        end
    elseif Upgrade.ranged(item) then
        conditional = item.unique == nil or item.uniqueCategoryIncomplete
    elseif #relevant > 1 or item.weapon then
        for _, slot in ipairs(relevant) do
            if not removed[slot] and equipment[slot] == nil then
                return true
            end
        end
        if item.unique == nil then
            return true
        end
    end
    local limit = item.limit
    if item.unique and not limit then
        limit = 1
    end
    if not limit then
        return false, conditional
    end
    local count = 1
    for slot, equipped in pairs(equipment) do
        if equipped and not removed[slot] then
            if (item.category and equipped.category == item.category) or equipped.id == item.id then
                count = count + 1
            end
        end
    end
    return count > limit, conditional
end

-- An ability restriction is not a gear restriction or a point penalty.
function Upgrade.breaksMutilate(item, slot, equipment, context)
    if
        not context.mutilateObserved
        or context.remoteHands ~= false
        or (slot ~= "MainHandSlot" and slot ~= "SecondaryHandSlot")
        or not item.weapon
        or item.class ~= 2
        or not addon.isInteger(item.subclass, 0, 20)
        or item.subclass == 15
    then
        return nil
    end
    local main, off = equipment.MainHandSlot, equipment.SecondaryHandSlot
    if oneHandMain(main) and oneHandOff(off) and main.subclass == 15 and off.subclass == 15 then
        return true
    end
end
