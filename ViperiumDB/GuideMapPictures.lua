local _, addon = ...
-- The painted maps of the guides, written by scripts/cut_maps.py: the drawings that show
-- each texture and the part of it for each, as shares of its sides (left, right, top,
-- bottom). The other drawings keep their plan (DungeonPlans in GuideContents.lua).
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

local function show(name, key, place, ...)
    local drawing = guides[key] and (guides[key].parts or {})[place]
    drawing = drawing and drawing.draw or walks[key].levels[place]
    -- The parts of a guide and the floors of its steps can be views of one map.
    local view = getmetatable(drawing)
    drawing = view and view.__index or drawing
    drawing.picture = { name, ... }
end

show("MapBarrowDeeps1", "barrowDeeps", 1, 0.0537, 0.9455, 0.0494, 0.9498)
show("MapBlackmawHold2", "blackmawHold", 2, 0.0000, 1.0000, -0.0042, 1.0042)
show("MapBlackmawHold1", "blackmawHold", 1, 0.0000, 1.0000, 0.0965, 1.0000)
show("MapBlackmawHold3", "blackmawHold", 3, 0.0143, 0.9857, 0.0000, 1.0000)
show("MapBlackmawHold4", "blackmawHold", 4, 0.0000, 1.0000, 0.0072, 0.9928)
show("MapBlackmawHold5", "blackmawHold", 5, 0.0506, 0.9494, 0.0000, 1.0000)
show("MapBlackmawHold6", "blackmawHold", 6, 0.0000, 1.0000, 0.0207, 0.9793)
show("MapBlackmawHold7", "blackmawHold", 7, 0.0000, 1.0000, 0.0319, 0.9673)
