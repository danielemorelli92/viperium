local _, addon = ...
-- The first Alliance contact by level, read by RewardExperience.lua.

-- Forever 1.60.1.71346 map references and quest contacts:
-- https://foreverdb.net/maps/1436-westfall · https://bindonforever.com/quest/12
-- https://foreverdb.net/maps/1433-redridge-mountains · https://bindonforever.com/quest/118
-- https://foreverdb.net/maps/1437-wetlands · https://bindonforever.com/quest/98282
-- https://foreverdb.net/maps/1443-desolace · https://foreverdb.net/quest/1387-centaur-bounty
-- https://foreverdb.net/maps/2548-riverglades · https://bindonforever.com/quest/95295
-- https://foreverdb.net/maps/1444-feralas · https://foreverdb.net/quest/2866-the-ruins-of-solarsal
-- https://everlookdb.com/zone/1422/western-plaguelands · https://guide.wow4ever.se/en/quests/5092
-- https://everlookdb.com/zone/1452/winterspring · https://everlookdb.com/quest/3783/are-we-there-yeti
-- The ranges are recommendations, not eligibility. Prefer the earlier route
-- where ranges overlap, and resolve only the selected map.
local allianceStarters = {
    { id = 1436, low = 10, high = 17, contact = "Gryan Stoutmantle (Sentinel Hill)" },
    { id = 1433, low = 15, high = 24, contact = "Verner Osgood (Lakeshire)" },
    { id = 1437, low = 25, high = 30, contact = "Caitlin Grassman (Menethil Harbor)" },
    { id = 1443, low = 31, high = 39, contact = "Corporal Melkins (Nijel’s Point)" },
    { id = 2548, low = 40, high = 42, contact = "Friz Frazzlespark (Powderfuse Port)" },
    { id = 1444, low = 43, high = 50, contact = "Shandris Feathermoon (Feathermoon Stronghold)" },
    { id = 1422, low = 51, high = 58, contact = "Commander Ashlam Valorfist (Chillwind Camp)" },
    { id = 1452, low = 59, high = 59, contact = "Umi Rumplesnicker (Everlook)" },
}

addon.RewardExperienceData = {
    allianceStarters = allianceStarters,
}
