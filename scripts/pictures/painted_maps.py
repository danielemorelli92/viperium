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
    "MapBlackmawHold1": ("gruppo-14-blackmaw-hold-e-shapers-terrace/1-blackmaw-hold-in-sezione.png", {"blackmawHold 1": (0, 121, 1254, 1254)}),
    "MapBlackmawHold3": ("gruppo-14-blackmaw-hold-e-shapers-terrace/2-blackmaw-hold-festering-grotto.png", {"blackmawHold 3": (22, 0, 1514, 1024)}),
    "MapBlackmawHold4": ("gruppo-14-blackmaw-hold-e-shapers-terrace/3-blackmaw-hold-il-forte.png", {"blackmawHold 4": (0, 9, 1254, 1245)}),
    "MapBlackmawHold5": ("gruppo-14-blackmaw-hold-e-shapers-terrace/4-blackmaw-hold-bloodmane.png", {"blackmawHold 5": (71, 0, 1331, 1122)}),
    "MapBlackmawHold6": ("gruppo-14-blackmaw-hold-e-shapers-terrace/5-blackmaw-hold-behemoth.png", {"blackmawHold 6": (0, 26, 1254, 1228)}),
    "MapBlackmawHold7": ("gruppo-14-blackmaw-hold-e-shapers-terrace/6-blackmaw-hold-varrox.png", {"blackmawHold 7": (0, 40, 1254, 1213)}),
    "MapShapersTerrace1": ("gruppo-14-blackmaw-hold-e-shapers-terrace/7-shapers-terrace-ovest.png", {"shapersTerrace 1": (56.1, 77.3, 1065.9, 1324.7), "shapersTerrace 2": (56.1, 77.3, 1065.9, 1324.7)}),
    "MapShapersTerrace3": ("gruppo-14-blackmaw-hold-e-shapers-terrace/8-shapers-terrace-centro.png", {"shapersTerrace 3": (62.7, 65.59, 1191.3, 1188.41), "shapersTerrace 5": (62.7, 65.59, 1191.3, 1188.41)}),
    "MapShapersTerrace4": ("gruppo-14-blackmaw-hold-e-shapers-terrace/9-shapers-terrace-il-lago.png", {"shapersTerrace 4": (62.7, 87.23, 1191.3, 1166.77), "shapersTerrace 6": (62.7, 87.23, 1191.3, 1166.77)}),
    "MapBlackrockDepths1": ("gruppo-15-blackrock-depths-e-zulfarrak/1-blackrock-depths-prigioni-e-arena.png", {"blackrockDepths 1": (77.55, 62.7, 1176.45, 1191.3)}),
    "MapBlackrockDepths2": ("gruppo-15-blackrock-depths-e-zulfarrak/2-blackrock-depths-strada-per-la-chiave.png", {"blackrockDepths 2": (101.99, 62.7, 1152.01, 1191.3), "blackrockDepths arena": (194.85, 698.43, 759.15, 1112.73)}),
    "MapBlackrockDepths3": ("gruppo-15-blackrock-depths-e-zulfarrak/3-blackrock-depths-dark-iron-highway.png", {"blackrockDepths 3": (72.4, 67.72, 1375.6, 1018.28)}),
    "MapBlackrockDepths4": ("gruppo-15-blackrock-depths-e-zulfarrak/4-blackrock-depths-guarnigioni-e-officina.png", {"blackrockDepths 4": (56.1, 107.94, 1065.9, 1294.06)}),
    "MapBlackrockDepths5": ("gruppo-15-blackrock-depths-e-zulfarrak/5-blackrock-depths-grim-guzzler.png", {"blackrockDepths 5": (108.71, 56.1, 1293.29, 1065.9)}),
    "MapBlackrockDepths6": ("gruppo-15-blackrock-depths-e-zulfarrak/6-blackrock-depths-verso-limperatore.png", {"blackrockDepths 6": (128.18, 56.1, 1273.82, 1065.9)}),
    "MapZulfarrak1": ("gruppo-15-blackrock-depths-e-zulfarrak/7-zulfarrak-la-citta.png", {"zulfarrak 1": (56.1, 108.11, 1065.9, 1293.89)}),
    "MapZulfarrak2": ("gruppo-15-blackrock-depths-e-zulfarrak/8-zulfarrak-la-piramide.png", {"zulfarrak 2": (84.23, 51.2, 1451.77, 972.8)}),
    "MapLowerBlackrockSpire1": ("gruppo-16-blackrock-spire/1-lower-blackrock-spire-ogre.png", {"lowerBlackrockSpire 1": (109.71, 51.2, 1426.29, 972.8)}),
    "MapLowerBlackrockSpire2": ("gruppo-16-blackrock-spire/2-lower-blackrock-spire-troll-sopra.png", {"lowerBlackrockSpire 2": (62.7, 120.66, 1191.3, 1133.34)}),
    "MapLowerBlackrockSpire3": ("gruppo-16-blackrock-spire/3-lower-blackrock-spire-troll-sotto.png", {"lowerBlackrockSpire 3": (87.02, 62.7, 1166.98, 1191.3)}),
    "MapLowerBlackrockSpire4": ("gruppo-16-blackrock-spire/4-lower-blackrock-spire-ragni-e-worg.png", {"lowerBlackrockSpire 4": (72.4, 65.67, 1375.6, 1020.33)}),
    "MapLowerBlackrockSpire5": ("gruppo-16-blackrock-spire/5-lower-blackrock-spire-ultima-sala.png", {"lowerBlackrockSpire 5": (76.8, 193.93, 1459.2, 830.07)}),
    "MapUpperBlackrockSpire1": ("gruppo-16-blackrock-spire/6-upper-blackrock-spire-dragonspire-hall.png", {"upperBlackrockSpire 1": (62.7, 94.05, 1191.3, 1159.95)}),
    "MapUpperBlackrockSpire2": ("gruppo-16-blackrock-spire/7-upper-blackrock-spire-the-rookery.png", {"upperBlackrockSpire 2": (114, 62.7, 1140, 1191.3)}),
    "MapUpperBlackrockSpire3": ("gruppo-16-blackrock-spire/8-upper-blackrock-spire-arena-e-trono.png", {"upperBlackrockSpire 3": (72.4, 60.82, 1049.8, 751.51), "upperBlackrockSpire 4": (131.04, 360.55, 1375.6, 1025.18)}),
    "MapScholomance1": ("gruppo-17-scholomance/1-scholomance-ponte-e-prima-sala.png", {"scholomance 1": (76.8, 98.9, 1459.2, 925.1)}),
    "MapScholomance2": ("gruppo-17-scholomance/2-scholomance-sale-centrali.png", {"scholomance 2": (100.25, 72.4, 985.75, 874.37), "scholomance 4": (100.25, 799.18, 985.75, 1375.6)}),
    "MapScholomance3": ("gruppo-17-scholomance/3-scholomance-jandice-barov.png", {"scholomance 3": (76.8, 181.93, 1459.2, 842.07)}),
    "MapScholomance5": ("gruppo-17-scholomance/4-scholomance-rattlegore.png", {"scholomance 5": (117.1, 56.1, 1284.9, 1065.9)}),
    "MapScholomance6": ("gruppo-17-scholomance/5-scholomance-laboratorio.png", {"scholomance 6": (62.7, 120.84, 1191.3, 1133.16)}),
    "MapScholomance7": ("gruppo-17-scholomance/6-scholomance-cripta-piano-di-sopra.png", {"scholomance 7": (56.1, 131.11, 1065.9, 1270.89)}),
    "MapScholomance8": ("gruppo-17-scholomance/7-scholomance-cripta-piano-di-sotto.png", {"scholomance 8": (65.85, 62.7, 1188.15, 1191.3)}),
}
