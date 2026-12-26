local _, addon = ...
-- The class quests of the Warlock (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(9) then
    return
end
addon.ClassGuideQuests.add(9, {
    names = {},
    chains = {},
})
