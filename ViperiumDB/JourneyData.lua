local _, addon = ...
-- How the Horde gets from one zone to another, read by Journey.lua. Sources in
-- REFERENCES.md, "Flights, ships and zeppelins".
--   flights  the flight masters: the town as the client names it, who to talk to,
--            the zone (uiMapID) with coordinates 0-100, and the net that joins them
--   crossings  from one quay to the other, both ways; `only` is a zone that is
--            not passed on the way to somewhere else
addon.JourneyData = {
    flights = {
        -- kalimdor
        { town = "Orgrimmar", npc = "Doras", map = 1454, x = 45.12, y = 63.89, net = "kalimdor" },
        { town = "Thunder Bluff", npc = "Tal", map = 1456, x = 47, y = 49.83, net = "kalimdor" },
        { town = "Crossroads", npc = "Devrak", map = 1413, x = 51.5, y = 30.34, net = "kalimdor" },
        {
            town = "Camp Taurajo",
            npc = "Omusa Thunderhorn",
            map = 1413,
            x = 44.45,
            y = 59.15,
            net = "kalimdor",
        },
        { town = "Ratchet", npc = "Bragok", map = 1413, x = 63.08, y = 37.16, net = "kalimdor" },
        { town = "Splintertree Post", npc = "Vhulgra", map = 1440, x = 73.18, y = 61.59, net = "kalimdor" },
        { town = "Zoram'gar Outpost", npc = "Andruk", map = 1440, x = 12.24, y = 33.8, net = "kalimdor" },
        { town = "Sun Rock Retreat", npc = "Tharm", map = 1442, x = 45.12, y = 59.84, net = "kalimdor" },
        { town = "Freewind Post", npc = "Nyse", map = 1441, x = 45.14, y = 49.11, net = "kalimdor" },
        { town = "Shadowprey Village", npc = "Thalon", map = 1443, x = 21.6, y = 74.13, net = "kalimdor" },
        { town = "Camp Mojache", npc = "Shyn", map = 1444, x = 75.45, y = 44.36, net = "kalimdor" },
        { town = "Brackenwall Village", npc = "Shardi", map = 1445, x = 35.56, y = 31.88, net = "kalimdor" },
        { town = "Gadgetzan", npc = "Bulkrek Ragefist", map = 1446, x = 51.6, y = 25.44, net = "kalimdor" },
        { town = "Marshal's Refuge", npc = "Gryfe", map = 1449, x = 45.23, y = 5.83, net = "kalimdor" },
        {
            town = "Cenarion Hold",
            npc = "Runk Windtamer",
            map = 1451,
            x = 48.68,
            y = 36.67,
            net = "kalimdor",
        },
        { town = "Valormok", npc = "Kroum", map = 1447, x = 21.96, y = 49.62, net = "kalimdor" },
        { town = "Bloodvenom Post", npc = "Brakkar", map = 1448, x = 34.44, y = 53.96, net = "kalimdor" },
        { town = "Moonglade", npc = "Faustron", map = 1450, x = 32.09, y = 66.61, net = "kalimdor" },
        { town = "Everlook", npc = "Yugrek", map = 1452, x = 60.47, y = 36.3, net = "kalimdor" },
        {
            town = "Summit of Eternity",
            npc = "Fayran Elthas",
            map = 2482,
            x = 68.6,
            y = 44.08,
            net = "kalimdor",
        },
        -- kingdoms
        { town = "Undercity", npc = "Michael Garrett", map = 1458, x = 63.25, y = 48.56, net = "kingdoms" },
        { town = "The Sepulcher", npc = "Karos Razok", map = 1421, x = 45.62, y = 42.6, net = "kingdoms" },
        { town = "Tarren Mill", npc = "Zarise", map = 1424, x = 60.14, y = 18.62, net = "kingdoms" },
        { town = "Hammerfall", npc = "Urda", map = 1417, x = 73.02, y = 32.7, net = "kingdoms" },
        { town = "Revantusk Village", npc = "Gorkas", map = 1425, x = 81.7, y = 81.76, net = "kingdoms" },
        { town = "Light's Hope Chapel", npc = "Georgia", map = 1423, x = 70.53, y = 47.55, net = "kingdoms" },
        { town = "Kargath", npc = "Gorrik", map = 1418, x = 3.99, y = 44.78, net = "kingdoms" },
        { town = "Thorium Point", npc = "Grisha", map = 1427, x = 34.84, y = 30.87, net = "kingdoms" },
        { town = "Flame Crest", npc = "Vahgruk", map = 1428, x = 65.69, y = 24.22, net = "kingdoms" },
        { town = "Stonard", npc = "Breyk", map = 1435, x = 46.07, y = 54.83, net = "kingdoms" },
        { town = "Grom'gol", npc = "Thysta", map = 1434, x = 32.54, y = 29.35, net = "kingdoms" },
        { town = "Booty Bay", npc = "Gringer", map = 1434, x = 26.87, y = 77.1, net = "kingdoms" },
        { town = "Rog'mar", npc = "Grakna", map = 2548, x = 59.58, y = 45.12, net = "kingdoms" },
        { town = "Tainted Foothills", npc = "Bluebell", map = 2482, x = 55, y = 82.8, net = "kalimdor" },
    },
    crossings = {
        {
            kind = "zeppelin",
            { place = "Orgrimmar", map = 1411, x = 51, y = 13.9 },
            { place = "Undercity", map = 1420, x = 60.6, y = 58.9 },
        },
        {
            kind = "zeppelin",
            { place = "Orgrimmar", map = 1411, x = 50.5, y = 12.7 },
            { place = "Grom'gol", map = 1434, x = 31.2, y = 30.4 },
        },
        {
            kind = "zeppelin",
            { place = "Undercity", map = 1420, x = 61.9, y = 58.9 },
            { place = "Grom'gol", map = 1434, x = 31.5, y = 29.1 },
        },
        {
            kind = "ship",
            { place = "Ratchet", map = 1413, x = 63.8, y = 38.8 },
            { place = "Booty Bay", map = 1434, x = 25.7, y = 73.1 },
        },
        {
            kind = "ship",
            { place = "Steamwheedle Port", map = 1446, x = 68.6, y = 23 },
            { place = "Powderfuse Port", map = 2548, x = 80.6, y = 54.6 },
        },
        {
            kind = "zeppelin",
            only = 2521,
            { place = "Skywatcher Plateau", map = 1412, x = 34.3, y = 26.1 },
            { place = "Zephras Isle", map = 2521, x = 57.7, y = 81 },
        },
    },
    -- Who keeps the bank and who runs the auctions, where the Horde is served: one of
    -- each place.
    banks = {
        { place = "Orgrimmar", npc = "Karus", map = 1454, x = 49.58, y = 69.12 },
        { place = "Undercity", npc = "William Montague", map = 1458, x = 65.97, y = 44.75 },
        { place = "Thunder Bluff", npc = "Torn", map = 1456, x = 47.63, y = 58.58 },
        { place = "Booty Bay", npc = "Viznik Goldgrubber", map = 1434, x = 26.54, y = 76.57 },
        { place = "Ratchet", npc = "Fuzruckle", map = 1413, x = 62.64, y = 37.42 },
        { place = "Gadgetzan", npc = "Gimblethorn", map = 1446, x = 52.3, y = 28.91 },
        { place = "Everlook", npc = "Izzy Coppergrab", map = 1452, x = 61.45, y = 36.98 },
        { place = "Powderfuse Port", npc = "Brakkit", map = 2548, x = 76.75, y = 54.33 },
    },
    auctions = {
        { place = "Orgrimmar", npc = "Auctioneer Thathung", map = 1454, x = 55.9, y = 62.71 },
        { place = "Undercity", npc = "Auctioneer Tricket", map = 1458, x = 60.49, y = 41.75 },
        { place = "Thunder Bluff", npc = "Auctioneer Stampi", map = 1456, x = 40.41, y = 51.77 },
        { place = "Booty Bay", npc = "Auctioneer O'reely", map = 1434, x = 26.59, y = 76.35 },
        { place = "Gadgetzan", npc = "Auctioneer Beardo", map = 1446, x = 51.96, y = 29.65 },
        { place = "Everlook", npc = "Auctioneer Grizzlin", map = 1452, x = 61.45, y = 37.2 },
    },
}
