local _, addon = ...
-- The class quests of the Paladin (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(2) then
    return
end
addon.ClassGuideQuests.add(2, {
    names = {},
    chains = {},
})
