# Mage: school damage versus generic spell power

- **Scope/build:** WoW Forever 1.60.1.71346; historical December 2026 hotfixes.
- **Evidence:** Historical 71346 research; validate values against later hotfixes, no blanket native calibration
- **Provenance:** December 2026 Viperium research synthesis. [Blizzard Mage/Shaman](https://news.blizzard.com/en-us/article/24302097/world-of-warcraft-forever-class-deep-dives-mage-and-shaman) · [Pawn comparison](https://github.com/VgerMods/Pawn/blob/9fb95d7382629800d5be6dd23a2c134809622b0f/TooltipParsing.lua#L330-L358)
- **Search keys:** Mago Frostfire Bolt Fire Frost Arcane Mind spell power healing

Frostfire Bolt uses the higher Fire/Frost bonus, not their sum. Keep school-only damage distinct from generic spell power and healing. Older simulation reproduced a damage-only key scored as generic power for a healer; an ambiguous value must stay out of verified gain without zeroing known contributions. Arcane Mind work did not invent weights. Since engine version 20 the damage of one school counts for its share of the build ([specializations](../scoring/specialization-weights.md)); the native key comes from the strings of the client and is still to see in the game.
