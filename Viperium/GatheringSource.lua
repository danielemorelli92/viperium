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
    [1312650] = "GameObject", -- Harvests a cultivated herb.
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
    3724,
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

-- Forever objects opened with the Cultivation harvest spell. The racial that grows
-- these copies is a separate cast.
local cultivatedNodes = {
    [657380] = true,
    [657382] = true,
    [657383] = true,
    [657384] = true,
    [657385] = true,
    [657386] = true,
    [657387] = true,
    [657388] = true,
    [657389] = true,
    [657390] = true,
    [657391] = true,
    [657392] = true,
    [657393] = true,
    [657394] = true,
    [657395] = true,
    [657396] = true,
    [657397] = true,
    [657398] = true,
    [657399] = true,
    [657400] = true,
    [657401] = true,
    [657402] = true,
    [657403] = true,
    [657404] = true,
    [657405] = true,
    [657406] = true,
    [657408] = true,
    [657409] = true,
    [657410] = true,
    [657411] = true,
    [657454] = true,
    [657455] = true,
    [657456] = true,
    [657457] = true,
    [657458] = true,
    [657459] = true,
    [657460] = true,
    [657461] = true,
    [657462] = true,
    [657463] = true,
    [657464] = true,
    [657465] = true,
    [657466] = true,
    [657467] = true,
    [657468] = true,
}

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
