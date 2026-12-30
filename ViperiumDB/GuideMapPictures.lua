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
show("MapBarrowDeeps2", "barrowDeeps", 2, 0.0602, 0.9398, 0.0500, 0.9500)
show("MapBarrowDeeps3", "barrowDeeps", 3, 0.0774, 0.9226, 0.0500, 0.9500)
show("MapOnyxiasLair1", "onyxiasLair", 1, 0.0500, 0.9500, 0.0922, 0.9078)
show("MapHyjalSummit1", "hyjalSummit", 1, 0.0500, 0.9500, 0.1584, 0.8416)
show("MapHyjalSummit2", "hyjalSummit", 2, 0.0500, 0.9500, 0.0524, 0.9476)
show("MapHyjalSummit3", "hyjalSummit", 3, 0.0682, 0.9318, 0.0500, 0.9500)
show("MapHyjalSummit4", "hyjalSummit", 4, 0.0500, 0.9500, 0.1085, 0.8915)
show("MapHyjalSummit5", "hyjalSummit", 5, 0.0500, 0.9500, 0.1025, 0.8975)
