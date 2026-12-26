local _, addon = ...
-- The class quests of the Shaman (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(7) then
    return
end
addon.ClassGuideQuests.add(7, {
    names = {},
    chains = {},
})
