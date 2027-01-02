#!/usr/bin/env python3
"""Write ViperiumDB/GuideCharts.lua: which map of the client lies behind each drawing of the guides.

The drawings are measured in the pixels of those maps (1002 x 668), so the part to show is the area of the drawing.
The numbers were found by comparing every drawing with every floor of its dungeon. Usage:

    python3 scripts/generate_guide_charts.py
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Dungeon: { uiMapID: (parts of the guide, levels of the steps) }.
CHARTS = {
    "blackfathomDeeps": {221: ["pool"], 222: ["shrine"], 223: ["deep"]},
    "blackrockDepths": {242: [1, 3], 243: [2, 4, 5, 6, "arena"]},
    "deadmines": {291: ["mine"], 292: ["cove"]},
    "direMaulEast": {239: [1], 240: [2, 3]},
    "direMaulNorth": {235: [1, 2, 3, 4]},
    "direMaulWest": {236: [1, 3], 237: [2], 238: [4]},
    "gnomeregan": {226: ["top"], 227: ["gears"], 228: ["bay"], 229: ["court"]},
    "lowerBlackrockSpire": {252: [1], 251: [2], 250: [3], 254: [4], 255: [5]},
    "maraudon": {280: [1], 281: [2, 3, 4]},
    "onyxiasLair": {248: [1]},
    "ragefireChasm": {213: [1]},
    "razorfenDowns": {300: ["downs"]},
    "razorfenKraul": {301: ["east", "west"]},
    "scarletArmory": {304: [1]},
    "scarletCathedral": {305: [1]},
    "scarletGraveyard": {302: [1]},
    "scarletLibrary": {303: [1]},
    "scholomance": {306: [1], 307: [2, 4], 308: [3, 5, 7], 309: [6, 8]},
    "shadowfangKeep": {310: ["ground", "springvale"], 311: ["hall"], 313: ["tower"], 315: ["top"], 316: ["walls"]},
    "stockade": {225: [1]},
    "stratholme": {317: [1, 2], 318: [3, 4, "arrival"]},
    "sunkenTemple": {220: [3]},
    "uldaman": {230: [1, 2, 3], 231: [4]},
    "upperBlackrockSpire": {254: [1], 255: [2], "stadium": [3, 4]},
    "wailingCaverns": {279: ["east", "west"]},
    "zulfarrak": {219: [1, 2]},
}
# The twelve pictures of each map, four in a row, by their number in the client. Forever answers nothing for these maps
# (C_Map.GetMapArtLayers), but its files are there. Source: REFERENCES.md, "Numbers of the client's maps".
FILES = {
    213: "449736 449740 449741 449742 449743 449744 449745 449746 449747 449737 449738 449739",
    219: "449820 449824 449825 449826 449827 449828 449829 449830 449831 449821 449822 449823",
    220: "452514 452518 452519 452520 452521 452522 452523 452524 452525 452515 452516 452517",
    221: "447578 447582 447583 447584 447585 447586 447587 447588 447589 447579 447580 447581",
    222: "447590 447594 447595 447596 447597 447598 447599 447600 447601 447591 447592 447593",
    223: "447602 447606 447607 447608 447609 447610 447611 447612 447613 447603 447604 447605",
    225: "455959 455963 455964 455965 455966 455967 455968 455969 455970 455960 455961 455962",
    226: "449580 449584 449585 449586 449587 449588 449589 449590 449627 449581 449582 449583",
    227: "449628 449632 449633 449634 449635 449636 449637 449638 449639 449629 449630 449631",
    228: "449640 449644 449645 449646 449647 449648 449649 449650 449651 449641 449642 449643",
    229: "449652 449656 449657 449658 449659 449660 449661 449662 449663 449653 449654 449655",
    230: "448430 448434 448435 448436 448437 448438 448439 448440 448441 448431 448432 448433",
    231: "448442 448446 448447 448448 448449 448450 448451 448452 448453 448443 448444 448445",
    235: "449508 449512 449513 449514 449515 449516 449517 449518 449519 449509 449510 449511",
    236: "449520 449524 449525 449526 449527 449528 449529 449530 449531 449521 449522 449523",
    237: "449532 449536 449537 449538 449539 449540 449541 449542 449543 449533 449534 449535",
    238: "449544 449548 449549 449550 449551 449552 449553 449554 449555 449545 449546 449547",
    239: "449556 449560 449561 449562 449563 449564 449565 449566 449567 449557 449558 449559",
    240: "449568 449572 449573 449574 449575 449576 449577 449578 449579 449569 449570 449571",
    242: "447638 447642 447643 447644 447645 447646 447647 447648 447649 447639 447640 447641",
    243: "447650 447654 447655 447656 447657 447658 447659 447660 447661 447651 447652 447653",
    248: "448070 448074 448075 448076 448077 448078 448079 448080 448081 448071 448072 448073",
    250: "447662 447666 447667 447668 447669 447670 447671 447672 447673 447663 447664 447665",
    251: "447674 447678 447679 447680 447681 447682 447683 447684 447685 447675 447676 447677",
    252: "447686 447690 447691 447692 447693 447694 447695 447696 447697 447687 447688 447689",
    253: "447698 447702 447703 447704 447705 447706 447707 447708 447709 447699 447700 447701",
    254: "447710 447714 447715 447716 447717 447718 447719 447720 447721 447711 447712 447713",
    255: "447722 447726 447727 447728 447729 447730 447731 447732 447733 447723 447724 447725",
    279: "448454 448458 448459 448460 448461 448462 448463 448464 448465 448455 448456 448457",
    280: "449676 449680 449681 449682 449683 449684 449685 449686 449687 449677 449678 449679",
    281: "449688 449692 449693 449694 449695 449696 449697 449698 449699 449689 449690 449691",
    291: "449591 449595 449596 449597 449598 449599 449600 449601 449602 449592 449593 449594",
    292: "449603 449607 449608 449609 449610 449611 449612 449613 449614 449604 449605 449606",
    300: "448094 448098 448099 448100 448101 448102 448103 448104 448105 448095 448096 448097",
    301: "448106 448110 448111 448112 448113 448114 448115 448116 448117 448107 448108 448109",
    302: "449760 449764 449765 449766 449767 449768 449769 449770 449771 449761 449762 449763",
    303: "449772 449776 449777 449778 449779 449780 449781 449782 449783 449773 449774 449775",
    304: "449784 449788 449789 449790 449791 449792 449793 449794 449795 449785 449786 449787",
    305: "449796 449800 449801 449802 449803 449804 449805 449806 449807 449797 449798 449799",
    306: "5332424 5332428 5332429 5332430 5332431 5332432 5332433 5332434 5332435 5332425 5332426 5332427",
    307: "5332436 5332440 5332441 5332442 5332443 5332444 5332445 5332446 5332447 5332437 5332438 5332439",
    308: "5332448 5332452 5332453 5332454 5332455 5332456 5332457 5332458 5332459 5332449 5332450 5332451",
    309: "5332460 5332464 5332465 5332466 5332467 5332468 5332469 5332470 5332471 5332461 5332462 5332463",
    310: "448226 448230 448231 448232 448233 448234 448235 448236 448237 448227 448228 448229",
    311: "448238 448242 448243 448244 448245 448246 448247 448248 448249 448239 448240 448241",
    313: "448262 448266 448267 448268 448269 448270 448271 448272 448273 448263 448264 448265",
    315: "448286 448290 448291 448292 448293 448294 448295 448296 448297 448287 448288 448289",
    316: "448298 448302 448303 448304 448305 448306 448307 448308 448309 448299 448300 448301",
    317: "448322 448326 448327 448328 448329 448330 448331 448332 448333 448323 448324 448325",
    318: "448334 448338 448339 448340 448341 448342 448343 448344 448345 448335 448336 448337",
    "stadium": "447734 447738 447739 447740 447741 447742 447743 447744 447745 447735 447736 447737",
}
# Floors one over the other that a way crosses in one drawing: the rectangles (left, top, right, bottom, in pixels) to
# take from another map, so that each stretch lies in its own rooms.
PATCHES = {
    ("lowerBlackrockSpire", 1): [(253, 0, 0, 542, 335)],
    ("lowerBlackrockSpire", 4): [
        (253, 413, 345, 472, 442),
        (253, 413, 442, 441, 522),
        (252, 441, 442, 508, 502),
        (251, 508, 488, 592, 530),
        (251, 592, 440, 672, 530),
    ],
}
# The drawings in yards: where the map of the client starts, from the west and from the north, and its pixels for a yard.
# Measured by laying the ways on the light ground of the maps.
YARDS = {
    310: (8, 4, 2.8431),
    311: (4.22, 80.67, 4.7171),
    313: (-1, 48.66, 6.5735),
    315: (-24, 6.33, 5.0497),
    316: (68, 15.67, 3.678),
}
HEAD = """local _, addon = ...
-- The client's own maps behind the drawings of the guides, written by
-- scripts/generate_guide_charts.py. The addon holds no picture: only the numbers
-- of the client's pictures. The drawings are in the pixels of those maps, 1002 by 668, or in yards.
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData

-- The twelve pictures of each map, four in a row: Forever has the files, and knows no map of
-- a dungeon by its number. Text until a guide opens (MapArt.chart).
local files = {
FILES}

-- The maps behind drawings in yards: where they start and their pixels for a yard.
local yards = {
YARDS}

-- Rectangles of a drawing that come from the map of another floor (MapArt.chart).
local patches = {
PATCHES}

local function chart(key, map, ...)
    for _, place in ipairs({ ... }) do
        local drawing = guides[key] and (guides[key].parts or {})[place]
        drawing = drawing and drawing.draw or walks[key].levels[place]
        -- The parts of a guide and the floors of its steps can be views of one map.
        local view = getmetatable(drawing)
        drawing = view and view.__index or drawing
        local left, top, width, height = unpack(drawing.area)
        local west, north, scale = unpack(yards[map] or { 0, 0, 1 })
        left, top = left - west, top - north
        local other = patches[key .. " " .. place]
        drawing.chart = {
            left * scale / 1002,
            (left + width) * scale / 1002,
            top * scale / 668,
            (top + height) * scale / 668,
            map = other and key .. " " .. place or map,
            files = files[map],
            patches = other,
        }
    end
end

"""


def main():
    quote = lambda value: f'"{value}"' if isinstance(value, str) else str(value)
    lines = [
        f"chart({', '.join(quote(v) for v in (key, map_, *places))})\n"
        for key, maps in CHARTS.items()
        for map_, places in maps.items()
    ]
    frames = "".join(f"    [{map_}] = {{ {', '.join(map(str, frame))} }},\n" for map_, frame in YARDS.items())
    pictures = "".join(f"    {'stadium' if map_ == 'stadium' else f'[{map_}]'} = \"{row}\",\n" for map_, row in FILES.items())
    patches = "".join(
        f'    ["{key} {place}"] = {{\n'
        + "".join(f"        {{ files[{row[0]}], {', '.join(map(str, row[1:]))} }},\n" for row in rows)
        + "    },\n"
        for (key, place), rows in PATCHES.items()
    )
    head = HEAD.replace("PATCHES", patches).replace("YARDS", frames).replace("FILES", pictures)
    (ROOT / "ViperiumDB/GuideCharts.lua").write_text(head + "".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
