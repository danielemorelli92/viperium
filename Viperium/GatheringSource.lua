local _, addon = ...
local Source = {}
addon.GatheringSource = Source

Source.spells = {
    [2366] = "GameObject",
    [2368] = "GameObject",
    [3570] = "GameObject",
    [11993] = "GameObject",
    [2575] = "GameObject",
    [2576] = "GameObject",
    [3564] = "GameObject",
    [10248] = "GameObject",
    [8613] = "Creature",
    [8617] = "Creature",
    [8618] = "Creature",
    [10768] = "Creature",
}

local nodes = {}
for _, id in ipairs({
    324,
    1731,
    1732,
    1733,
    1734,
    1735,
    2040,
    2047,
    165658,
    175404,
    1617,
    1618,
    1619,
    1620,
    1621,
    1622,
    1623,
    1624,
    1628,
    2041,
    2042,
    2043,
    2044,
    2045,
    2046,
    2866,
    142140,
    142141,
    142142,
    142143,
    142144,
    142145,
    176583,
    176584,
    176586,
    176587,
    176588,
    176589,
}) do
    nodes[id] = true
end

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
        return {
            guid = guid,
            kind = kind,
            amount = amount,
            node = kind == "GameObject" and nodes[tonumber(id)],
        }
    end
end

function Source.matches(source, cast)
    return source and (source.node or (cast and cast.source == source.kind))
end
