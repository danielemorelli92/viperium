local _, addon = ...
local Profile = {}
addon.Profile = Profile

Profile.slots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "ShirtSlot",
    "TabardSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

local function readable(platform, value)
    return not platform.api.issecretvalue or not platform.api.issecretvalue(value)
end

local function textField(value, limit)
    return type(value) == "string" and #value > 0 and #value <= limit and not value:find("%c")
end

function Profile.equipment(platform, observedAt)
    local api = platform.api
    local paperDoll = api.C_PaperDollInfo
    if not paperDoll or type(api.GetInventoryItemID) ~= "function" then
        return nil
    end
    local items = {}
    for _, slot in ipairs(Profile.slots) do
        local index = platform:read(paperDoll.GetInventorySlotInfo, slot)
        if addon.isInteger(index, 1, 64) then
            local ok, id = pcall(api.GetInventoryItemID, "player", index)
            if ok and readable(platform, id) then
                if id == nil then
                    items[slot] = { id = false, observedAt = observedAt }
                elseif addon.isInteger(id, 1, 4294967295) then
                    local link = platform:read(api.GetInventoryItemLink, "player", index)
                    items[slot] = {
                        id = id,
                        link = textField(link, 1024) and link or nil,
                        observedAt = observedAt,
                    }
                end
            end
        end
    end
    return next(items) and items or nil
end

local function readProfession(platform, index, slot, observedAt)
    if not addon.isInteger(index, 1, 65535) then
        return nil
    end
    local result = { pcall(platform.api.GetProfessionInfo, index) }
    if not result[1] then
        return nil
    end
    -- GetProfessionInfo returns name, texture, rank, maxRank, spells, offset, skillLine.
    local name, rank, maximum, id =
        platform:plain(result[2]),
        platform:plain(result[4]),
        platform:plain(result[5]),
        platform:plain(result[8])
    if
        textField(name, 128)
        and addon.isInteger(rank, 0, 65535)
        and addon.isInteger(maximum, 1, 65535)
        and rank <= maximum
        and addon.isInteger(id, 1, 4294967295)
    then
        return { slot = slot, id = id, name = name, rank = rank, maximum = maximum, observedAt = observedAt }
    end
end

function Profile.professions(platform, observedAt, previous)
    local api = platform.api
    if type(api.GetProfessions) ~= "function" or type(api.GetProfessionInfo) ~= "function" then
        return nil
    end
    local result = { pcall(api.GetProfessions) }
    if not result[1] then
        return nil
    end
    local slots, seen = {}, {}
    for slot = 1, 7 do
        local row = readProfession(platform, platform:plain(result[slot + 1]), slot, observedAt)
        if row and not seen[row.id] then
            slots[slot], seen[row.id] = row, true
        end
    end
    -- Empty or incomplete results can occur while the skill UI is loading.
    if not next(slots) then
        return nil
    end
    local oldRows = type(previous) == "table" and previous.values
    if type(oldRows) == "table" then
        for _, row in ipairs(oldRows) do
            if
                type(row) == "table"
                and addon.isInteger(row.slot, 1, 7)
                and addon.isInteger(row.id, 1, 4294967295)
                and not slots[row.slot]
                and not seen[row.id]
            then
                slots[row.slot], seen[row.id] = row, true
            end
        end
    end
    local rows = {}
    for slot = 1, 7 do
        if slots[slot] then
            rows[#rows + 1] = slots[slot]
        end
    end
    return { values = rows, observedAt = observedAt }
end
