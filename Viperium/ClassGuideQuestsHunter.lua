local _, addon = ...
-- The class quests of the Hunter (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(3) then
    return
end
addon.ClassGuideQuests.add(3, {
    names = {},
    chains = {},
})
