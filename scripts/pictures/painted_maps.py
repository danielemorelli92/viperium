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
}
