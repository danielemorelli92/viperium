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
show("MapSunkenTemple3", "sunkenTemple", 3, 0.0499, 0.9501, 0.0518, 0.9482)
show("MapBlackmawHold2", "blackmawHold", 2, 0.0000, 1.0000, -0.0042, 1.0042)
show("MapBarrowDeeps2", "barrowDeeps", 2, 0.3095, 0.9398, 0.0500, 0.9500)
show("MapBarrowDeeps3", "barrowDeeps", 3, 0.0774, 0.9226, 0.0500, 0.9500)
show("MapOnyxiasLair1", "onyxiasLair", 1, 0.0500, 0.9500, 0.0922, 0.9078)
show("MapHyjalSummit1", "hyjalSummit", 1, 0.0500, 0.9500, 0.1584, 0.8416)
show("MapHyjalSummit2", "hyjalSummit", 2, 0.0500, 0.9500, 0.0524, 0.9476)
show("MapHyjalSummit3", "hyjalSummit", 3, 0.0682, 0.9318, 0.0500, 0.9500)
show("MapHyjalSummit4", "hyjalSummit", 4, 0.0500, 0.9500, 0.1085, 0.8915)
show("MapHyjalSummit5", "hyjalSummit", 5, 0.0500, 0.9500, 0.1025, 0.8975)
show("MapBlackmawHold1", "blackmawHold", 1, 0.0000, 1.0000, 0.0965, 1.0000)
show("MapBlackmawHold3", "blackmawHold", 3, 0.0143, 0.9857, 0.0000, 1.0000)
show("MapBlackmawHold4", "blackmawHold", 4, 0.0000, 1.0000, 0.0072, 0.9928)
show("MapBlackmawHold5", "blackmawHold", 5, 0.0506, 0.9494, 0.0000, 1.0000)
show("MapBlackmawHold6", "blackmawHold", 6, 0.0000, 1.0000, 0.0207, 0.9793)
show("MapBlackmawHold7", "blackmawHold", 7, 0.0000, 1.0000, 0.0319, 0.9673)
show("MapShapersTerrace1", "shapersTerrace", 1, 0.0500, 0.9500, 0.0551, 0.9449)
show("MapShapersTerrace1", "shapersTerrace", 2, 0.0500, 0.9500, 0.0551, 0.9449)
show("MapShapersTerrace3", "shapersTerrace", 3, 0.0500, 0.9500, 0.0523, 0.9477)
show("MapShapersTerrace3", "shapersTerrace", 5, 0.0500, 0.9500, 0.0523, 0.9477)
show("MapShapersTerrace4", "shapersTerrace", 4, 0.0500, 0.9500, 0.0696, 0.9304)
show("MapShapersTerrace4", "shapersTerrace", 6, 0.0500, 0.9500, 0.0696, 0.9304)
show("MapBlackrockDepths1", "blackrockDepths", 1, 0.0618, 0.9382, 0.0500, 0.9500)
show("MapBlackrockDepths2", "blackrockDepths", 2, 0.0813, 0.9187, 0.0500, 0.9500)
show("MapBlackrockDepths2", "blackrockDepths", "arena", 0.1554, 0.6054, 0.5570, 0.8873)
show("MapBlackrockDepths3", "blackrockDepths", 3, 0.0500, 0.9500, 0.0624, 0.9376)
show("MapBlackrockDepths4", "blackrockDepths", 4, 0.0500, 0.9500, 0.0770, 0.9230)
show("MapBlackrockDepths5", "blackrockDepths", 5, 0.0775, 0.9225, 0.0500, 0.9500)
show("MapBlackrockDepths6", "blackrockDepths", 6, 0.0914, 0.9086, 0.0500, 0.9500)
show("MapZulfarrak1", "zulfarrak", 1, 0.0500, 0.9500, 0.0771, 0.9229)
show("MapZulfarrak2", "zulfarrak", 2, 0.0548, 0.9452, 0.0500, 0.9500)
show("MapLowerBlackrockSpire1", "lowerBlackrockSpire", 1, 0.0714, 0.9286, 0.0500, 0.9500)
show("MapLowerBlackrockSpire2", "lowerBlackrockSpire", 2, 0.0500, 0.9500, 0.0962, 0.9038)
show("MapLowerBlackrockSpire3", "lowerBlackrockSpire", 3, 0.0694, 0.9306, 0.0500, 0.9500)
show("MapLowerBlackrockSpire4", "lowerBlackrockSpire", 4, 0.0500, 0.9500, 0.0605, 0.9395)
show("MapLowerBlackrockSpire5", "lowerBlackrockSpire", 5, 0.0500, 0.9500, 0.1894, 0.8106)
show("MapUpperBlackrockSpire1", "upperBlackrockSpire", 1, 0.0500, 0.9500, 0.0750, 0.9250)
show("MapUpperBlackrockSpire2", "upperBlackrockSpire", 2, 0.0909, 0.9091, 0.0500, 0.9500)
show("MapUpperBlackrockSpire3", "upperBlackrockSpire", 3, 0.0500, 0.7250, 0.0560, 0.6920)
show("MapUpperBlackrockSpire3", "upperBlackrockSpire", 4, 0.0905, 0.9500, 0.3320, 0.9440)
show("MapScholomance1", "scholomance", 1, 0.0500, 0.9500, 0.0966, 0.9034)
show("MapScholomance2", "scholomance", 2, 0.0923, 0.9077, 0.0500, 0.6038)
show("MapScholomance2", "scholomance", 4, 0.0923, 0.9077, 0.5519, 0.9500)
show("MapScholomance3", "scholomance", 3, 0.0500, 0.9500, 0.1777, 0.8223)
show("MapScholomance5", "scholomance", 5, 0.0835, 0.9165, 0.0500, 0.9500)
show("MapScholomance6", "scholomance", 6, 0.0500, 0.9500, 0.0964, 0.9036)
show("MapScholomance7", "scholomance", 7, 0.0500, 0.9500, 0.0935, 0.9065)
show("MapScholomance8", "scholomance", 8, 0.0525, 0.9475, 0.0500, 0.9500)
