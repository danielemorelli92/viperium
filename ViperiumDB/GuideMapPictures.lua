local _, addon = ...
-- The painted maps of the guides, written by scripts/cut_maps.py: the drawings that show
-- each texture and the part of it for each, as shares of its sides (left, right, top,
-- bottom). The other drawings keep their plan (DungeonPlans in GuideContents.lua).
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

local function show(name, key, place, ...)
    local drawing = guides[key] and (guides[key].parts or {})[place]
    drawing = drawing and drawing.draw or walks[key].levels[place]
    drawing.picture = { name, ... }
end

show("MapBarrowDeeps1", "barrowDeeps", 1, 0.0537, 0.9455, 0.0494, 0.9498)
show("MapSunkenTemple3", "sunkenTemple", 3, 0.0499, 0.9501, 0.0518, 0.9482)
show("MapBlackmawHold2", "blackmawHold", 2, 0.0000, 1.0000, -0.0042, 1.0042)
