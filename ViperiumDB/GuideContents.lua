local _, addon = ...
-- Where the guide files that follow leave their texts, until Viperium reads
-- them: dungeons and raids (DungeonGuide.lua), events of the game
-- (WorldEvents.lua), classes and class quests (ClassGuide.lua and
-- ClassGuideQuests.lua). Each of those files explains its format.
local function collection()
    local entries = {}
    return {
        entries = entries,
        add = function(key, data)
            entries[key] = data
        end,
    }
end

addon.DungeonGuideContent = collection()
addon.WorldEventContent = collection()

local Classes = { classes = {}, order = {}, quests = {} }
addon.ClassGuideContent = Classes

-- The trinket against loss of control: one item for each faction.
Classes.insignia = { Horde = 274444, Alliance = 274445 }

--- Whether to build the guide of a class: in the game only the character's own
--- is ever shown, and the others would only take memory.
function Classes.wanted(classID)
    local own = _G.UnitClass and select(3, _G.UnitClass("player"))
    return own == nil or own == classID
end

--- Registers the guide of a class: { cover, names, spells, builds } (format in
--- ClassGuideDruid.lua).
function Classes.add(classID, data)
    data.classID = classID
    if not Classes.classes[classID] then
        Classes.order[#Classes.order + 1] = classID
    end
    Classes.classes[classID] = data
end

--- Adds builds to a registered class, from a second file.
function Classes.extend(classID, builds)
    for _, build in ipairs(builds) do
        table.insert(Classes.classes[classID].builds, build)
    end
end

--- Registers the quests of a class (format in Viperium/ClassGuideQuests.lua).
function Classes.addQuests(classID, data)
    Classes.quests[classID] = data
end
