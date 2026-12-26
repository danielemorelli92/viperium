local _, addon = ...
-- The class quests of the Rogue (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(4) then
    return
end
addon.ClassGuideQuests.add(4, {
    names = {},
    chains = {},
})
