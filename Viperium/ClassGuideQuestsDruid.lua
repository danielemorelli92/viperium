local _, addon = ...
-- The class quests of the Druid (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(11) then
    return
end
addon.ClassGuideQuests.add(11, {
    names = {},
    chains = {},
})
