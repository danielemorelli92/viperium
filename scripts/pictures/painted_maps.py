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

# Drawn over a map when it is cut, because a guide speaks of them: the width of the drawing, then what lies on it, in
# its units. "dash": from, to, thickness, color, dash and gap; "arrow": tip, half width, color; "line": as the dash.
SIGNS = {
    # The jump from the ledge, and the water that falls behind the Behemoth.
    "blackmawHold 1": (530, [("dash", [(404, 142), (404, 316)], 4.6, "#8fe8ac", 11, 7), ("arrow", (404, 330), 11, "#8fe8ac"), ("line", [(449, 374), (452, 424)], 5, "#a8ecff")]),
}

PAINTED_MAPS = {
    "MapBarrowDeeps1": ("gruppo-25-raid/1-the-barrow-deeps.png", {"barrowDeeps 1": (67.33, 62, 1185.67, 1191)}),
    "MapBlackmawHold2": ("prova-icone-e-mappe/4-mappa-blackmaw-hold.png", {"blackmawHold 2": (0, -4.6, 1448, 1090.6)}),
    "MapBlackmawHold1": ("gruppo-14-blackmaw-hold-e-shapers-terrace/1-blackmaw-hold-in-sezione.png", {"blackmawHold 1": (0, 121, 1254, 1254)}),
    "MapBlackmawHold3": ("gruppo-14-blackmaw-hold-e-shapers-terrace/2-blackmaw-hold-festering-grotto.png", {"blackmawHold 3": (22, 0, 1514, 1024)}),
    "MapBlackmawHold4": ("gruppo-14-blackmaw-hold-e-shapers-terrace/3-blackmaw-hold-il-forte.png", {"blackmawHold 4": (0, 9, 1254, 1245)}),
    "MapBlackmawHold5": ("gruppo-14-blackmaw-hold-e-shapers-terrace/4-blackmaw-hold-bloodmane.png", {"blackmawHold 5": (71, 0, 1331, 1122)}),
    "MapBlackmawHold6": ("gruppo-14-blackmaw-hold-e-shapers-terrace/5-blackmaw-hold-behemoth.png", {"blackmawHold 6": (0, 26, 1254, 1228)}),
    "MapBlackmawHold7": ("gruppo-14-blackmaw-hold-e-shapers-terrace/6-blackmaw-hold-varrox.png", {"blackmawHold 7": (0, 40, 1254, 1213)}),
}
