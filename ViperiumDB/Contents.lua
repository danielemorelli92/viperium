local _, addon = ...
-- The game data that Viperium takes from outside: quests, places, items, loot,
-- recipes, prices, routes and guides. This addon only holds tables; every rule
-- is in Viperium, which takes them at login (Viperium/Database.lua). Where each
-- fact comes from: REFERENCES.md.

-- The packager keeps it equal to the version of Viperium: the two addons only
-- work together at the same version.
addon.databaseVersion = "3.134.0"
_G.ViperiumData = addon
