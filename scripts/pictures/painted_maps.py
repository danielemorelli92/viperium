"""The painted maps and floors of the guides (DECISIONS.md, "Painted maps").

For each texture its painting, and the drawings of the guides that show it: "DUNGEON PART" for a part of its
complete guide, "DUNGEON FLOOR" for a floor that only its step by step guide has. With each drawing, the
rectangle of the painting on which it lies: left, top, right, bottom, in pixels of the painting.
"""

# The floors under the drawings of the encounters: `grounds` in Viperium/DungeonGuideDiagram.lua.
PAINTED_FLOORS = {
    "FloorStone": "gruppo-12-app-e-pavimenti/5-pavimento-di-pietra.png",
    "FloorTemple": "gruppo-12-app-e-pavimenti/6-pavimento-di-tempio.png",
    "FloorWater": "gruppo-12-app-e-pavimenti/7-pavimento-con-acqua.png",
    "FloorCave": "gruppo-12-app-e-pavimenti/8-pavimento-di-caverna.png",
    "FloorLava": "gruppo-12-app-e-pavimenti/9-pavimento-di-lava.png",
}

PAINTED_MAPS = {
    # The trial, before the groups.
    "MapBarrowDeeps1": ("prova-icone-e-mappe/2-mappa-the-barrow-deeps.png", {"barrowDeeps 1": (67.33, 62, 1185.67, 1191)}),
    "MapSunkenTemple3": ("prova-icone-e-mappe/3-mappa-sunken-temple.png", {"sunkenTemple 3": (70, 58.17, 1332, 1063.83)}),
    "MapBlackmawHold2": ("prova-icone-e-mappe/4-mappa-blackmaw-hold.png", {"blackmawHold 2": (0, -4.6, 1448, 1090.6)}),
    "MapBarrowDeeps2": ("gruppo-13-raid/1-vordanaar-prison.png", {"barrowDeeps 2": (84.44, 56.1, 1317.56, 1065.9)}),
    "MapBarrowDeeps3": ("gruppo-13-raid/2-the-shadow-expanse.png", {"barrowDeeps 3": (108.52, 56.1, 1293.48, 1065.9)}),
    "MapOnyxiasLair1": ("gruppo-13-raid/3-onyxias-lair.png", {"onyxiasLair 1": (62.7, 115.6, 1191.3, 1138.4)}),
    "MapHyjalSummit1": ("gruppo-13-raid/4-hyjal-summit-il-lago.png", {"hyjalSummit 1": (76.8, 162.17, 1459.2, 861.83)}),
    "MapHyjalSummit2": ("gruppo-13-raid/5-hyjal-summit-the-undergrove.png", {"hyjalSummit 2": (72.4, 56.89, 1375.6, 1029.11)}),
    "MapHyjalSummit3": ("gruppo-13-raid/6-hyjal-summit-southern-peaks.png", {"hyjalSummit 3": (95.64, 56.1, 1306.36, 1065.9)}),
    "MapHyjalSummit4": ("gruppo-13-raid/7-hyjal-summit-the-rootspire.png", {"hyjalSummit 4": (76.8, 111.1, 1459.2, 912.9)}),
    "MapHyjalSummit5": ("gruppo-13-raid/8-hyjal-summit-dreambound-pinnacle.png", {"hyjalSummit 5": (76.8, 104.92, 1459.2, 919.08)}),
}
