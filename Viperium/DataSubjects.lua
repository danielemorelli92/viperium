local _, addon = ...
local L = addon.L

-- What a difference between the data and the game is about. A subject travels
-- as a short reference, "kind:id", never as a name: whoever reads it finds the
-- name in its own client.
local Subjects = {}
addon.DataSubjects = Subjects

local names = {
    item = function(platform, id)
        local name = addon.NameCatalog.itemName(platform, id)
        if not name then
            local items = platform.api.C_Item
            platform:read(items and items.RequestLoadItemDataByID, id)
        end
        return name or L.reportItem:format(id)
    end,
    quest = function(platform, id)
        return addon.NameCatalog.questName(platform, id) or L.reportQuest:format(id)
    end,
    npc = function(_, id, core)
        local npc = core.fieldData:npc(id)
        return npc and addon.GameNames.npc(npc.name)
    end,
    zone = function(platform, id)
        return addon.NameCatalog.zoneName(platform, id)
    end,
    build = function(_, id)
        return L.reportClient:format(id)
    end,
    spell = function(platform, id)
        local spells = platform.api.C_Spell
        local name = spells and platform:read(spells.GetSpellName, id)
        return addon.Profile.validText(name, 160) and name
    end,
}

--- A subject for the player to read, the reference without a name here.
function Subjects.label(core, subject)
    local kind, id = subject:match("^(%l+):(%d+)$")
    return names[kind] and names[kind](core.platform, tonumber(id), core) or subject
end
