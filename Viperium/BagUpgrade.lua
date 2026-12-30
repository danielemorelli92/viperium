local _, addon = ...
-- The bags: what a new one gives over the smallest worn of its kind, in places.
-- Reads the containers of the character playing, never those of others.
local Bag = {}
addon.BagUpgrade = Bag

local integer = addon.isInteger
local bagKeys = { "Bag_1", "Bag_2", "Bag_3", "Bag_4" }

function Bag.kind(enum, class, subclass, slot)
    local classes, subclasses = enum.ItemClass, enum.ItemContainerSubclass
    if not classes or not subclasses or class ~= classes.Container then
        return nil
    end
    if slot == "INVTYPE_REAGENTBAG" or (slot == "INVTYPE_BAG" and subclass == subclasses.Reagent) then
        return "reagent"
    elseif slot == "INVTYPE_BAG" and (integer(subclasses.Reagent, 0, 255) or subclass == subclasses.Bag) then
        return "regular"
    end
end

local function capacityPattern(template)
    if type(template) ~= "string" then
        return nil
    end
    local parts, count, i = { "^" }, 0, 1
    while i <= #template do
        local token = template:sub(i):match("^%%[12]%$[ds]") or template:sub(i):match("^%%[ds]")
        if token then
            if token:sub(-1) == "d" then
                parts[#parts + 1], count = "(%d+)", count + 1
            else
                parts[#parts + 1] = ".-"
            end
            i = i + #token
        else
            local char = template:sub(i, i)
            parts[#parts + 1] = ("^$()%.[]*+-?"):find(char, 1, true) and "%" .. char or char
            i = i + 1
        end
    end
    parts[#parts + 1] = "$"
    if count == 1 then
        return table.concat(parts)
    end
end

function Bag.capacity(text, template)
    if type(text) ~= "string" then
        return nil
    end
    local pattern = capacityPattern(template)
    if not pattern then
        return nil
    end
    local value = tonumber(text:match(pattern))
    if integer(value, 1, 128) then
        return value
    end
end

local function equippedBag(platform, bagIndex, ordinal)
    local api = platform.api
    local containers = api.C_Container
    if not containers or not integer(bagIndex, 1, 255) or type(api.GetInventoryItemID) ~= "function" then
        return nil
    end
    local inventory = platform:read(containers.ContainerIDToInventoryID, bagIndex)
    local size = platform:read(containers.GetContainerNumSlots, bagIndex)
    if not integer(inventory, 1, 255) or not integer(size, 0, 128) then
        return nil
    end
    local ok, id = pcall(api.GetInventoryItemID, "player", inventory)
    if not ok or (api.issecretvalue and api.issecretvalue(id)) then
        return nil
    end
    if size == 0 and id == nil then
        return { size = 0, ordinal = ordinal }
    end
    if size == 0 or not integer(id, 1, 4294967295) then
        return nil
    end
    local queried, free, family = pcall(containers.GetContainerNumFreeSlots, bagIndex)
    free, family = platform:plain(free), platform:plain(family)
    local link = platform:read(api.GetInventoryItemLink, "player", inventory)
    local items = api.C_Item
    if not queried or not integer(family, 0, 4294967295) then
        family = items and platform:read(items.GetItemFamily, link or id)
    end
    if not integer(family, 0, 4294967295) then
        return nil
    end
    local name = items and platform:read(items.GetItemNameByID, id)
    return {
        id = id,
        size = size,
        used = integer(free, 0, size) and size - free or nil,
        ordinal = ordinal,
        family = family,
        link = link,
        name = name,
    }
end

--- The smallest ordinary bag worn, 0 with a free bag slot; nil while a slot
--- cannot be read. Quivers and profession bags are not to be replaced.
function Bag.smallest(platform)
    local ids = platform.api.Enum and platform.api.Enum.BagIndex
    local smallest
    for index, key in ipairs(bagKeys) do
        local bag = ids and equippedBag(platform, ids[key], index)
        if not bag then
            return nil
        elseif (not bag.id or bag.family == 0) and (not smallest or bag.size < smallest) then
            smallest = bag.size
        end
    end
    return smallest
end

--- The bags worn as one text, to tell when one is swapped: "?" stands for a
--- slot the client does not tell. Nil when it tells of none.
function Bag.worn(platform)
    local ids = platform.api.Enum and platform.api.Enum.BagIndex
    if not ids then
        return nil
    end
    local parts = {}
    for index, key in ipairs({ "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag" }) do
        local bag = equippedBag(platform, ids[key], index)
        parts[index] = bag and ("%s:%d"):format(tostring(bag.id), bag.size) or "?"
    end
    return table.concat(parts, ";")
end

--- The largest bag worth proposing at a level: 6 places at first, 2 more every
--- ten levels. The largest ones cost too much for a character that grows.
function Bag.fair(level)
    return 6 + 2 * math.floor(level / 10)
end

--- An ordinary bag anybody can be given, that a character of `level` can wear and
--- is not too much for it: like the pieces, a blue one from level 50, never an epic.
function Bag.givable(item, level)
    return item.bagKind == "regular"
        and item.family == 0
        and item.transferable == true
        and (item.quality or 0) <= (level >= addon.HelpMatches.rareLevel and 3 or 2)
        and integer(item.capacity, 1, Bag.fair(level))
        and item.minLevel <= level
end

-- How often the bags are looked at again, and after how long the quests are.
local lookEvery, questsEvery = 5, 600

--- Keeps in the shared profile the size of the smallest bag worn and of the
--- largest one a quest gives the character now: enough for who sews bags to
--- know whom to help. What the bags hold is never shared.
function Bag.share(core, now)
    local state = core.bagShare
    if not state or state.owner ~= core.character then
        state = { owner = core.character, at = 0, questsAt = 0 }
        core.bagShare = state
    end
    if now < state.at or core.platform:inCombat() then
        return
    end
    state.at = now + lookEvery
    local profile = core.profiles:localProfile(core.character)
    local combat = profile and profile.combat
    if type(combat) ~= "table" or not combat.observedAt then
        return
    end
    local size = Bag.smallest(core.platform)
    if not size or size == state.size and now < state.questsAt then
        return
    end
    state.size, state.questsAt = size, now + questsEvery
    local quest = addon.SpecialQuests.bag(core)
    local bags = { size = size, quest = quest and quest.special.slots or 0 }
    local known = combat.bags
    if type(known) == "table" and known.size == bags.size and known.quest == bags.quest then
        return
    end
    combat.bags = bags
    -- The first time it leaves with the next change of the profile: after an
    -- update the whole guild would speak at once.
    if known then
        core.profiles:publishCombat(combat, core.platform:serverTime())
    end
end

function Bag.compare(platform, item, level)
    if not level or level < item.minLevel then
        return nil, "upgradeIneligible"
    end
    if
        not integer(item.capacity, 1, 128)
        or not integer(item.family, 0, 4294967295)
        or item.unique == nil
        or item.category
        or item.uniqueCategoryIncomplete
    then
        return nil, "upgradeBagUnknown"
    end
    local ids = platform.api.Enum and platform.api.Enum.BagIndex
    if not ids then
        return nil, "upgradeBagUnknown"
    end
    local best, unknown = nil, false
    for _, kind in ipairs({ "regular", "reagent" }) do
        local keys = kind == "reagent" and { "ReagentBag" } or bagKeys
        for index, key in ipairs(keys) do
            local old = equippedBag(platform, ids[key], index)
            if item.unique and old and old.id == item.id then
                return nil, "upgradeIneligible"
            end
            if not old and (kind == item.bagKind or (item.unique and (kind == "regular" or ids[key]))) then
                unknown = true
            elseif kind == item.bagKind and old and (not old.id or old.family == item.family) then
                if not best or old.size < best.size then
                    best = old
                end
            end
        end
    end
    if unknown and item.unique then
        return nil, "upgradeBagUnknown"
    end
    if not best then
        return nil, unknown and "upgradeBagUnknown" or "upgradeBagFamily"
    end
    -- Unknown other slots may hide a better choice; they contribute no capacity.
    -- The selected known slot has an exact slot delta, even in a partial search.
    return addon.Upgrade.comparisonResult({
        item = item,
        bag = best,
        baseline = best.size,
        value = item.capacity,
        delta = item.capacity - best.size,
        metric = "capacity",
        deltaPartial = false,
        partial = unknown,
    }, { level = level })
end
