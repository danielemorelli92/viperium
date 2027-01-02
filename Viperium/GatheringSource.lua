local _, addon = ...
-- What a looted item came out of: the object or the creature of its loot slot,
-- and whether that is a herb or a vein, also a cultivated one.
local Source = {}
addon.GatheringSource = Source

-- The facts are in ViperiumDB/GatheringSourceData.lua.
local Data = addon.GatheringSourceData
Source.spells = Data.spells
local nodes = Data.nodes
local cultivatedNodes = Data.cultivatedNodes

function Source.read(platform, slot)
    local api = platform.api
    if type(api.GetLootSourceInfo) ~= "function" then
        return nil
    end
    local ok, guid, amount, another = pcall(api.GetLootSourceInfo, slot)
    guid, amount = platform:plain(guid), platform:plain(amount)
    if
        not ok
        or type(guid) ~= "string"
        or #guid > 64
        or not addon.isInteger(amount, 1, 1000)
        or (api.issecretvalue and api.issecretvalue(another))
        or another ~= nil
    then
        return nil
    end
    local kind, id = guid:match("^([A-Za-z]+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$")
    if kind == "GameObject" or kind == "Creature" then
        local entry = tonumber(id)
        local cultivated = kind == "GameObject" and cultivatedNodes[entry]
        return {
            guid = guid,
            kind = kind,
            entry = entry,
            amount = amount,
            node = kind == "GameObject" and (nodes[entry] or cultivated),
            cultivated = cultivated,
        }
    end
end

function Source.matches(source, cast)
    return source and (source.node or (cast and cast.source == source.kind))
end

--- The creatures whose bodies are open, as a set of their numbers.
function Source.creatures(platform)
    local found, slots = {}, platform:read(platform.api.GetNumLootItems)
    for slot = 1, addon.isInteger(slots, 1, 24) and slots or 0 do
        local source = Source.read(platform, slot)
        if source and source.kind == "Creature" then
            found[source.entry] = true
        end
    end
    return found
end
