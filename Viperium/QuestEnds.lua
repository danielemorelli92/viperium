local _, addon = ...

-- Where a quest is handed in, when it is not where it was taken: map,
-- coordinates (0-100) and the character's name, nil for an object. Every page
-- that leads to a quest reads it through Navigation.questPlace. The quests of
-- the pages that are missing here end where they begin. Sources:
-- REFERENCES.md, "Where quests are handed in".
addon.QuestEnds = {
    [32] = { map = 1454, x = 56.3, y = 46.7, npc = "Zilzibin Drumlore" }, -- Rise of the Silithid
    [82] = { map = 1446, x = 50.9, y = 27, npc = "Alchemist Pestlezugg" }, -- Noxious Lair Investigation
    [110] = { map = 1446, x = 50.9, y = 27, npc = "Alchemist Pestlezugg" }, -- Insect Part Analysis
    [113] = { map = 1446, x = 50.2, y = 27.5, npc = "Senior Surveyor Fizzledowser" }, -- Insect Part Analysis
    [351] = { map = 1446, x = 60.2, y = 64.7, npc = "Homing Robot OOX-17/TN" }, -- Find OOX-17/TN!
    [485] = { map = 1425, x = 49.4, y = 37.7, npc = "Homing Robot OOX-09/HL" }, -- Find OOX-09/HL!
    [544] = { map = 1416, x = 60.3, y = 82.8, npc = "Magus Wordeen Voidglare" }, -- Prison Break In
    [545] = { map = 1416, x = 60.3, y = 82.8, npc = "Magus Wordeen Voidglare" }, -- Dalaran Patrols
    [595] = { map = 1434, x = 27.3, y = 69.5 }, -- The Bloodsail Buccaneers
    [597] = { map = 1434, x = 28.1, y = 76.2, npc = "First Mate Crazz" }, -- The Bloodsail Buccaneers
    [599] = { map = 1434, x = 27.2, y = 77, npc = "Fleet Master Seahorn" }, -- The Bloodsail Buccaneers
    [606] = { map = 1434, x = 26.9, y = 73.6, npc = '"Shaky" Phillipe' }, -- Scaring Shaky
    [607] = { map = 1434, x = 27.8, y = 77.1, npc = '"Sea Wolf" MacKinley' }, -- Return to MacKinley
    [624] = { map = 1435, x = 22.9, y = 48.2 }, -- Cortello's Riddle
    [625] = { map = 1445, x = 31.1, y = 66.1 }, -- Cortello's Riddle
    [626] = { map = 1425, x = 80.8, y = 46.8 }, -- Cortello's Riddle
    [648] = { map = 1434, x = 28.4, y = 76.4, npc = "Oglethorpe Obnoticus" }, -- Rescue OOX-17/TN!
    [663] = { map = 1417, x = 32.3, y = 81.4, npc = "Shakes O'Breen" }, -- Land Ho!
    [665] = { map = 1417, x = 33.9, y = 80.4, npc = "Doctor Draxlegauge" }, -- Sunken Treasure
    [668] = { map = 1417, x = 32.3, y = 81.4, npc = "Shakes O'Breen" }, -- Sunken Treasure
    [669] = { map = 1434, x = 27.2, y = 77, npc = "Fleet Master Seahorn" }, -- Sunken Treasure
    [670] = { map = 1417, x = 32.3, y = 81.4, npc = "Shakes O'Breen" }, -- Sunken Treasure
    [734] = { map = 1418, x = 25.8, y = 44.2, npc = "Lucien Tosselwrench" }, -- This Is Going to Be Hard
    [777] = { map = 1418, x = 25.9, y = 44.9, npc = "Lotwil Veriatus" }, -- This Is Going to Be Hard
    [836] = { map = 1434, x = 28.4, y = 76.4, npc = "Oglethorpe Obnoticus" }, -- Rescue OOX-09/HL!
    [838] = { map = 1420, x = 83.3, y = 69.2, npc = "Apothecary Dithers" }, -- Scholomance
    [863] = { map = 1413, x = 63, y = 37.2, npc = "Sputtervalve" }, -- The Escape
    [890] = { map = 1413, x = 63.3, y = 38.4, npc = "Wharfmaster Dizzywig" }, -- The Missing Shipment
    [892] = { map = 1413, x = 62.7, y = 36.3, npc = "Gazlowe" }, -- The Missing Shipment
    [894] = { map = 1413, x = 52.4, y = 11.6 }, -- Samophlange
    [895] = { map = 1413, x = 62.7, y = 36.3, npc = "Gazlowe" }, -- WANTED: Baron Longshore
    [898] = { map = 1413, x = 62.3, y = 39, npc = "Captain Thalo'thas Brightsun" }, -- Free From the Hold
    [902] = { map = 1413, x = 63, y = 37.2, npc = "Sputtervalve" }, -- Samophlange
    [964] = { map = 1420, x = 83.3, y = 69.2, npc = "Apothecary Dithers" }, -- Skeletal Fragments
    [1092] = { map = 1442, x = 59, y = 62.6, npc = "Ziz Fizziks" }, -- Gerenzo's Orders
    [1094] = { map = 1413, x = 63, y = 37.2, npc = "Sputtervalve" }, -- Further Instructions
    [1095] = { map = 1442, x = 59, y = 62.5, npc = "Ziz Fizziks" }, -- Further Instructions
    [1123] = { map = 1450, x = 51.7, y = 45.1, npc = "Rabine Saturna" }, -- Rabine Saturna
    [1124] = { map = 1451, x = 81.9, y = 18.9, npc = "Layo Starstrike" }, -- Wasteland
    [1178] = { map = 1411, x = 33.4, y = 75, npc = "Gazlowe" }, -- Goblin Sponsorship
    [1180] = { map = 1434, x = 26.3, y = 73.6, npc = "Wharfmaster Lozgil" }, -- Goblin Sponsorship
    [1188] = { map = 1446, x = 51, y = 27.2, npc = "Shreev" }, -- Safety First
    [1189] = { map = 1441, x = 80.3, y = 76.1, npc = "Razzeric" }, -- Safety First
    [1190] = { map = 1441, x = 77.2, y = 77.4 }, -- Keeping Pace
    [1194] = { map = 1441, x = 80.2, y = 75.9, npc = "Pozzik" }, -- Rizzle's Schematics
    [1270] = { map = 1411, x = 32.8, y = 77.7, npc = "Mebok Mizzyrix" }, -- Stinky's Escape
    [1367] = { map = 1443, x = 75, y = 68.2, npc = "Warug" }, -- Magram Alliance
    [1368] = { map = 1443, x = 36.2, y = 79.2, npc = "Uthek the Wise" }, -- Gelkis Alliance
    [1429] = { map = 1425, x = 33.8, y = 75.2, npc = "Atal'ai Exile" }, -- The Atal'ai Exile
    [1444] = { map = 1435, x = 47.9, y = 54.8, npc = "Fel'zerul" }, -- Return to Fel'Zerul
    [1483] = { map = 1442, x = 59, y = 62.5, npc = "Ziz Fizziks" }, -- Ziz Fizziks
    [1492] = { map = 1413, x = 63.3, y = 38.4, npc = "Wharfmaster Dizzywig" }, -- Wharfmaster Dizzywig
    [2280] = { map = 1456, x = 34.4, y = 46.9, npc = "Sage Truthseeker" }, -- The Platinum Discs
    [2440] = { map = 1456, x = 46.6, y = 33.2, npc = "Bena Winterhoof" }, -- The Platinum Discs
    [2621] = { map = 1435, x = 47.8, y = 54.9, npc = "Dispatch Commander Ruag" }, -- The Disgraced One
    [2622] = { map = 1435, x = 45, y = 57.4, npc = "Bengor" }, -- The Missing Orders
    [2623] = { map = 1435, x = 34.3, y = 66.1, npc = "Fallen Hero of the Horde" }, -- The Swamp Talker
    [2661] = { map = 1446, x = 51.8, y = 28.7, npc = "Marin Noggenfogger" }, -- Delivery for Marin
    [2701] = { map = 1435, x = 33.3, y = 66.2 }, -- Heroes of Old
    [2702] = { map = 1435, npc = "Corporal Thund Splithoof" }, -- Heroes of Old
    [2721] = { map = 1419, npc = "Spirit of Kirith" }, -- Kirith
    [2743] = { map = 1435, x = 34.3, y = 66.1, npc = "Fallen Hero of the Horde" }, -- The Cover of Darkness
    [2744] = { map = 1447, x = 60.8, y = 66.4, npc = "Loramus Thalipedes" }, -- The Demon Hunter
    [2766] = { map = 1444, x = 53.4, y = 55.7, npc = "Homing Robot OOX-22/FE" }, -- Find OOX-22/FE!
    [2767] = { map = 1434, x = 28.4, y = 76.4, npc = "Oglethorpe Obnoticus" }, -- Rescue OOX-22/FE!
    [2781] = { map = 1446, x = 52.5, y = 28.5, npc = "Chief Engineer Bilgewhizzle" }, -- WANTED: Caliph Scorpidsting
    [2864] = { map = 1446, x = 51.6, y = 26.8, npc = "Tran'rek" }, -- Tran'rek
    [2875] = { map = 1446, x = 67.1, y = 23.9, npc = "Security Chief Bilgewhizzle" }, -- WANTED: Andre Firebeard
    [2876] = { map = 1446, x = 67.1, y = 23.9, npc = "Security Chief Bilgewhizzle" }, -- Ship Schedules
    [3509] = { map = 1447, x = 77.1, y = 42.8, npc = "Lord Arkkoroc" }, -- The Name of the Beast
    [3511] = { map = 1447, x = 60.8, y = 66.4, npc = "Loramus Thalipedes" }, -- The Name of the Beast
    [3621] = { map = 1434, x = 50.6, y = 20.5, npc = "Galvan the Ancient" }, -- The Formation of Felbane
    [3626] = { map = 1435, x = 34.3, y = 66.1, npc = "Fallen Hero of the Horde" }, -- Return to the Blasted Lands
    [3921] = { map = 1413, x = 49, y = 11.2, npc = "Wenikee Boltbucket" }, -- Wenikee Boltbucket
    [3923] = { map = 1454, x = 76.5, y = 24.4, npc = "Rilli Greasygob" }, -- Rilli Greasygob
    [4450] = { map = 1446, x = 51.5, y = 28.8, npc = "Krinkle Goodsteel" }, -- Ledger from Tanaris
    [4808] = { map = 1452, x = 61.6, y = 38.6, npc = "Felnok Steelspring" }, -- Felnok Steelspring
    [4810] = { map = 1428, x = 65.2, y = 24, npc = "Tinkee Steamboil" }, -- Return to Tinkee
    [5083] = { map = 1452, x = 31.3, y = 45.2, npc = "Donova Snowden" }, -- Winterfall Firewater
    [5084] = { map = 1448, x = 60.2, y = 5.8 }, -- Falling to Corruption
    [5085] = { map = 1452, x = 31.3, y = 45.2, npc = "Donova Snowden" }, -- Mystery Goo
    [5096] = { map = 1420, x = 83.1, y = 68.9, npc = "High Executor Derrington" }, -- Scarlet Diversions
    [5098] = { map = 1420, x = 83.1, y = 68.9, npc = "High Executor Derrington" }, -- All Along the Watchtowers
    [5123] = { map = 1452, x = 31.3, y = 45.2, npc = "Donova Snowden" }, -- The Final Piece
    [5128] = { map = 2482, x = 10.8, y = 99.6, npc = "Kelek Skykeeper" }, -- Words of the High Chief
    [5210] = { map = 1423, x = 71.7, y = 50, npc = "Carlin Redpath" }, -- Brother Carlin
    [5229] = { map = 1422, x = 37.2, y = 56.8 }, -- Target: Felstone Field
    [5230] = { map = 1420, x = 83, y = 71.9, npc = "Shadow Priestess Vandis" }, -- Return to the Bulwark
    [5231] = { map = 1422, x = 46.2, y = 51.9 }, -- Target: Dalson's Tears
    [5232] = { map = 1420, x = 83, y = 71.9, npc = "Shadow Priestess Vandis" }, -- Return to the Bulwark
    [5233] = { map = 1422, x = 53.7, y = 64.7, npc = "Mulgris Deepriver" }, -- Target: Writhing Haunt
    [5234] = { map = 1420, x = 83, y = 71.9, npc = "Shadow Priestess Vandis" }, -- Return to the Bulwark
    [5235] = { map = 1422, x = 62.5, y = 58.5 }, -- Target: Gahrron's Withering
    [5262] = { map = 1423, x = 71.6, y = 50.1, npc = "Duke Nicholas Zverenhoff" }, -- The Truth Comes Crashing Down
    [5264] = { map = 1423, x = 71.9, y = 48.4, npc = "Lord Maxwell Tyrosus" }, -- Lord Maxwell Tyrosus
    [5265] = { map = 1423, x = 72, y = 48.4 }, -- The Argent Hold
    [5464] = { map = 1423, x = 71.9, y = 48.3, npc = "Leonid Barthalomew the Revered" }, -- Menethil's Gift
    [5511] = { map = 1420, x = 83.1, y = 68.9, npc = "High Executor Derrington" }, -- The Key to Scholomance
    [5514] = { map = 1446, x = 51.5, y = 28.8, npc = "Krinkle Goodsteel" }, -- Mold Rhymes With...
    [5522] = { map = 1423, x = 71.9, y = 48.3, npc = "Leonid Barthalomew the Revered" }, -- Leonid Barthalomew
    [5531] = { map = 1423, x = 71.7, y = 49.9, npc = "Betina Bigglezink" }, -- Betina Bigglezink
    [5802] = { map = 1420, x = 83.3, y = 69.2, npc = "Apothecary Dithers" }, -- Fire Plume Forged
    [5804] = { map = 1420, x = 83.3, y = 69.2, npc = "Apothecary Dithers" }, -- Araj's Scarab
    [5821] = { map = 1443, x = 60.9, y = 61.9, npc = "Smeed Scrabblescrew" }, -- Bodyguard for Hire
    [5942] = { map = 1423, x = 30.9, y = 77.8 }, -- Hidden Treasures
    [5943] = { map = 1443, x = 60.9, y = 61.9, npc = "Smeed Scrabblescrew" }, -- Gizelton Caravan
    [6029] = { map = 1420, x = 83.2, y = 68.4, npc = "Argent Officer Garush" }, -- The Everlook Report
    [6030] = { map = 1423, x = 71.6, y = 50.1, npc = "Duke Nicholas Zverenhoff" }, -- Duke Nicholas Zverenhoff
    [6561] = { map = 1456, x = 70.7, y = 33.8, npc = "Bashana Runetotem" }, -- Blackfathom Villainy
    [6562] = { map = 1440, x = 11.6, y = 34.3, npc = "Je'neu Sancrea" }, -- Trouble in the Deeps
    [6608] = { map = 1445, x = 58.6, y = 60.1, npc = "Nat Pagle" }, -- You Too Good.
    [6611] = { map = 1446, x = 52.6, y = 28.1, npc = "Dirge Quikcleave" }, -- To Gadgetzan You Go!
    [6623] = { map = 1417, x = 73.4, y = 36.9, npc = "Doctor Gregory Victor" }, -- Horde Trauma
    [6844] = { map = 1450, x = 44.9, y = 35.6, npc = "Umber" }, -- Umber, Archivist
    [6845] = { map = 1450, x = 51.7, y = 45.1, npc = "Rabine Saturna" }, -- Uncovering Past Secrets
    [6961] = { map = 1454, x = 52.5, y = 69.2, npc = "Great-father Winter" }, -- Great-father Winter is Here!
    [6963] = { map = 1416, x = 35.4, y = 72.5, npc = "Strange Snowman" }, -- Stolen Winter Veil Treats
    [6964] = { map = 1454, x = 38.7, y = 35.9, npc = "Sagorne Creststrider" }, -- The Reason for the Season
    [6983] = { map = 1454, x = 53.3, y = 66.5, npc = "Kaymard Copperpinch" }, -- You're a Mean One...
    [6984] = { map = 1454, x = 52.5, y = 69.2, npc = "Great-father Winter" }, -- A Smokywood Pastures Thank You!
    [7044] = { map = 1443, npc = "Celebras the Redeemed" }, -- Legends of Maraudon
    [7061] = { map = 1456, x = 60.3, y = 51.7, npc = "Cairne Bloodhoof" }, -- The Feast of Winter Veil
    [7066] = { map = 1450, x = 36.2, y = 41.8, npc = "Keeper Remulos" }, -- Seed of Life
    [7241] = { map = 1416, x = 62.3, y = 58.9, npc = "Warmaster Laggrond" }, -- In Defense of Frostwolf
    [7701] = { map = 1427, x = 37.7, y = 26.6, npc = "Lookout Captain Lolo Longstriker" }, -- WANTED: Overseer Maltorius
    [7704] = { map = 1427, x = 38.4, y = 27.7, npc = "Evonice Sootsmoker" }, -- Look at the Size of It!
    [7728] = { map = 1427, x = 39, y = 27.5, npc = "Taskmaster Scrange" }, -- STOLEN: Smithing Tuyere and Lookout's Spyglass
    [7729] = { map = 1427, x = 39, y = 27.5, npc = "Taskmaster Scrange" }, -- JOB OPPORTUNITY: Culling the Competition
    [8283] = { map = 1451, x = 50.8, y = 33.7, npc = "Vish Kozus" }, -- Wanted - Deathclasp, Terror of the Sands
    [8285] = { map = 1451, x = 67.2, y = 69.8, npc = "Hermit Ortell" }, -- The Deserter
    [8287] = { map = 1451, x = 49.2, y = 34.2, npc = "Commander Mar'alith" }, -- A Terrible Purpose
    [8308] = { map = 1451, x = 41.3, y = 88.5, npc = "Rutgar Glyphshaper" }, -- Brann Bronzebeard's Lost Letter
    [8314] = { map = 1451, x = 49.7, y = 37.5, npc = "Geologist Larksbane" }, -- Unraveling the Mystery
    [8331] = { map = 1451, x = 52, y = 38.2, npc = "Aurel Goldleaf" }, -- Aurel Goldleaf
    [8343] = { map = 1451, x = 52, y = 38.2, npc = "Aurel Goldleaf" }, -- Goldleaf's Discovery
    [8349] = { map = 1451, x = 48.6, y = 37.8, npc = "Bor Wildmane" }, -- Bor Wildmane
    [8351] = { map = 1451, x = 48.6, y = 37.8, npc = "Bor Wildmane" }, -- Bor Wishes to Speak
    [8462] = { map = 1448, x = 64.8, y = 8.1, npc = "Nafien" }, -- Speak to Nafien
    [8465] = { map = 1448, x = 68.3, y = 6.1, npc = "Salfa" }, -- Speak to Salfa
    [8470] = { map = 1450, x = 32.2, y = 97, npc = "Kernda" }, -- Deadwood Ritual Totem
    [8471] = { map = 1450, x = 32.2, y = 97, npc = "Kernda" }, -- Winterfall Ritual Totem
    [8552] = { map = 1434, x = 26.7, y = 73.6, npc = "Captain Hecklebury Smotts" }, -- The Monogrammed Sash
    [8553] = { map = 1434, x = 26.7, y = 73.6, npc = "Sprogger" }, -- The Captain's Cutlass
    [8554] = { map = 1434, x = 26.7, y = 73.6, npc = "Captain Hecklebury Smotts" }, -- Facing Negolash
    [8799] = { map = 1454, x = 53.6, y = 67.2 }, -- The Hero of the Day
    [8857] = { map = 1434, x = 28.4, y = 76.4, npc = "Oglethorpe Obnoticus" }, -- Secrets of the Colossus - Ashi
    [79007] = { map = 1436, x = 37.1, y = 50.1 }, -- ... and that note you found
    [79192] = { map = 1442, x = 40.6, y = 52.4 }, -- Stepping Stones
    [79974] = { map = 1432, x = 49.4, y = 12.9 }, -- Wet Job
    [79975] = { map = 1424, x = 87.3, y = 49.6 }, -- Eagle's Fist
    [79980] = { map = 1442, x = 39.6, y = 49.8 }, -- Scramble
    [84137] = { map = 1446, npc = "Sebastian Jurgens" }, -- Mechanical Romance
    [84138] = { map = 1452, x = 61.2, y = 37, npc = "Numi" }, -- Frosty Favors
    [84146] = { map = 1428, x = 53, y = 24.8 }, -- Red Bag Blues
    [92706] = { map = 1413, x = 62.7, y = 36.3, npc = "Gazlowe" }, -- WANTED: Bruuz
    [93197] = { map = 1452, x = 61.2, y = 38.8, npc = "Innkeeper Vizzie" }, -- Mending Communications
    [93269] = { map = 2482, x = 70.8, y = 51.4, npc = "Sebelia" }, -- Top of the Post
    [94484] = { map = 2521, x = 61.7, y = 39.2, npc = "Elegael Thornpaw" }, -- Unnerving Silence
    [94490] = { map = 2521, x = 61.8, y = 39.1, npc = "Elegael Thornpaw" }, -- Ripped Missive
    [94491] = { map = 2521, x = 64, y = 75.1, npc = "Lotheluum Starbreeze" }, -- The Fate of the Den
    [96337] = { map = 1436, x = 43.4, y = 67.8 }, -- More Valuable Than Gold
    [96895] = { map = 1420, x = 65.8, y = 61.1, npc = "Hadric Harlson" }, -- The Argent Emissary
    [97281] = { map = 1411, x = 46.4, y = 22.9, npc = "Rezlak" }, -- A Simmering Storm
}
