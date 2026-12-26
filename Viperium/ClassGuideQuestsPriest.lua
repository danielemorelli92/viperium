local _, addon = ...
-- The class quests of the Priest (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(5) then
    return
end
addon.ClassGuideQuests.add(5, {
    names = {},
    chains = {},
})
