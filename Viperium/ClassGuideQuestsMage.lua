local _, addon = ...
-- The class quests of the Mage (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(8) then
    return
end
addon.ClassGuideQuests.add(8, {
    names = {},
    chains = {},
})
