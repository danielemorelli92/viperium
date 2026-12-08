# WoW Forever profession research for the Horde

Reviewed 7 December 2026. This is a development reference for Viperium. Foreground recommendations target Horde and neutral sources reachable by Horde characters. English game names and entity IDs identify sources, and the addon should resolve their names in the player's locale.

For trade-hub recipes and progression, see the [Durotar Supply and Logistics guide](FOREVER-COMMERCE.md). It covers the Horde counterpart of the Azeroth Commerce Authority, the first delivery, reputation, and the seven local recipe vendors.

## What to recommend next

1. **Start the profession.** Show an accessible Apprentice trainer and directions. When a profession has a confirmed starter quest or introductory item for this character, show where to pick it up and how to finish it. Use the character's race, faction and level to resolve alternatives.
2. **Advance the current rank.** Recommend a short stretch using craftable recipes that still grant skill or gathering targets in reachable zones. Include materials on hand and the next trainer, book or quest when the character qualifies. For example, First Aid at 125 opens the Expert book from Balai Lok'Wein. At 225 and level 35, the next rank comes from Triage with Doctor Gregory Victor.
3. **Choose a specialization when eligible.** Compare what each branch teaches, which guild orders or character roles it supports, and what the unlock costs. Show the quest giver and hand-in only once the level, base skill and chain prerequisites are met. Preserve an overview of future branches before the choice is available.
4. **Recommend new recipes when they solve a need.** Check the player's learned recipes, actual skill and equipment, or a requested guild craft. Show the source and next missing requirement, including a camp workstation or trade-hub currency if relevant.

## Scope and evidence

Forever has **nine primary professions** and **three secondary professions**. Characters can have two primaries and all three secondaries. Camping uses Cooking and the other professions. It has its own introduction and blueprints, without a separate skill bar to level. The public skill cap is 300. The Forever guides distinguish recipe ownership, materials, tools and workstations. Those are different conditions for crafting. [Forever profession overview][forever] · [Camping guide][camping].

- **Forever database** means the public build shows the relevant NPC training rows, quest, recipe, item requirement or map pin. Coordinates come from the Forever NPC map, rounded to one decimal. The map column records the UI map ID.
- **Forever guide** means a guide written for this client. It is also useful for routes, where the database alone provides no practical order. QuestieDB's Forever build corroborates numerical quest prerequisites and alternatives where available.
- **Classic reference** supplies candidate recipe routes, dungeon access or a quest hand-in detail when a Forever source leaves a gap. The bracket endpoints are planning targets. Before suggesting materials in the addon, read the player's recipe requirements, recipe colours, costs and workstation in Forever. Several recipes and standard healing potions moved or changed.
- **Client check** marks a disputed or unobserved fact. A missing row in one public source is insufficient evidence of absence. NPC lists below cover the trainers found and cross-checked from the available sources. New or phased trainers may be missing. [Forever database][database] · [QuestieDB Forever v1.1.10][questiedb].

### Rank gates for primary professions

| Rank | Maximum skill | Base skill to learn | Character level for crafting | Character level for gathering |
|---|---:|---:|---:|---:|
| A · Apprentice | 75 | — | No listed gate | No listed gate |
| J · Journeyman | 150 | 50 | 10 | No listed gate |
| E · Expert | 225 | 125 | 20 | 10 |
| Ar · Artisan | 300 | 200 | 35 | 25 |

The table uses the Forever overview. A Classic guide's level-five gate can differ from a Forever trainer's listing. The trainer's current conditions take precedence. Secondary profession books and quests have their own rules, given below. Effective bonuses from racial traits, gear, food and lures can help gathering. Use the character's **base** skill for rank and recipe requirements. Progress stops at the current cap. Forever also awards Legacy Points at the first unlock of skill milestones 150, 225 and 300. [Rank and Legacy overview][forever] · [Effective fishing skill][fishing].

## Alchemy · primary · SkillLine 171

**What you learn and who benefits.** Mana and utility potions, elixirs, flasks, oils, dyes, transmutations and bulk raid supplies. Pair with Herbalism. This is a strong guild support choice for healers and casters who consume mana potions, or a crafter supplying PvP utility and raid buffs. The Philosopher's Stone enables transmutations such as Arcanite. Some reagents need a Fermenter and some flasks an Alchemy Laboratory. Standard healing potions come from First Aid in Forever. Discolored Healing Potion is a separate Alchemy recipe with a trade-off. [Alchemy Forever][alchemy] · [First Aid Forever][first-aid].

**Leveling.** Start with Minor Mana Potion and cheap minor elixirs. From roughly 75–150 use Elixir of Wisdom, Lesser Mana Potion and Fire Oil when fish are cheap. For 150–225 compare Mana Potion, Elixir of Agility and Elixir of Defense. Rogvar lists Greater Mana Potion and Elixir of Greater Agility for the upper part of the route. Buy Superior Mana Potion from Algernon in Undercity before the next stage. Its Forever skill requirement is **260**. Greater Arcane Elixir at **285** is a useful late option if the recipe has dropped. Major Mana Potion requires **295** and a bound recipe, listed from Darkmaster Gandling or Magnus Frostwake. Adapt the route to known patterns and colours. The Classic final stretch with standard healing potions belongs to First Aid in Forever. [Classic route and alternatives][classic-alchemy] · [Rogvar's recipes](https://db.icy-veins.com/wow-forever/npcs/1386) · [Superior Mana](https://db.icy-veins.com/wow-forever/items/13477) · [Greater Arcane Elixir](https://db.icy-veins.com/wow-forever/items/13493) · [Major Mana](https://db.icy-veins.com/wow-forever/items/13501).

**Specialization.** No selectable Alchemy branch is documented for Forever. Track elixir, potion and transmutation recipes as capabilities. The prominent unlocks for the guild are transmutation tools, flask stations and recipe sources. The current rank path is trainer-based. [Alchemy Forever][alchemy] · [Artisan spell](https://db.icy-veins.com/wow-forever/spells/11611).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Whuut | The Drag, Orgrimmar · 1454 · 55.9, 33.1 | A | [NPC 11046](https://db.icy-veins.com/wow-forever/npcs/11046) |
| Kray | Middle Rise, Thunder Bluff · 1456 · 46.9, 34.3 | A, J | [NPC 11047](https://db.icy-veins.com/wow-forever/npcs/11047) |
| Doctor Martin Felben | The Apothecarium, Undercity · 1458 · 46.5, 74.3 | A | [NPC 11044](https://db.icy-veins.com/wow-forever/npcs/11044) |
| Miao'zan | Sen'jin Village, Durotar · 1411 · 55.5, 74.0 | A | [NPC 3184](https://db.icy-veins.com/wow-forever/npcs/3184) |
| Carolai Anise | Brill, Tirisfal Glades · 1420 · 59.5, 52.2 | A | [NPC 2132](https://db.icy-veins.com/wow-forever/npcs/2132) |
| Yelmak | The Drag, Orgrimmar · 1454 · 56.7, 33.3 | A, J | [NPC 3347](https://db.icy-veins.com/wow-forever/npcs/3347) |
| Bena Winterhoof | Middle Rise, Thunder Bluff · 1456 · 46.8, 33.5 | A, J | [NPC 3009](https://db.icy-veins.com/wow-forever/npcs/3009) |
| Doctor Marsh | The Apothecarium, Undercity · 1458 · 51.3, 74.3 | A, J | [NPC 4609](https://db.icy-veins.com/wow-forever/npcs/4609) |
| Serge Hinott | Tarren Mill, Hillsbrad Foothills · 1424 · 61.5, 19.2 | A, J | [NPC 2391](https://db.icy-veins.com/wow-forever/npcs/2391) |
| Jaxin Chong | Booty Bay, Stranglethorn Vale · 1434 · 28.1, 78.0 | A, J | [NPC 2837](https://db.icy-veins.com/wow-forever/npcs/2837) |
| Doctor Herbert Halsey | The Apothecarium, Undercity · 1458 · 47.7, 73.0 | A, J, E | [NPC 4611](https://db.icy-veins.com/wow-forever/npcs/4611) |
| Rogvar | Stonard, Swamp of Sorrows · 1435 · 48.4, 55.7 | A, J, E, Ar | [NPC 1386](https://db.icy-veins.com/wow-forever/npcs/1386) |
| Algernon | The Apothecarium, Undercity · 1458 · 51.8, 74.4 | Vendor · Superior Mana Potion recipe | [NPC 4610](https://db.icy-veins.com/wow-forever/npcs/4610) |
| Nyassa Swiftdraught | Shen'dar Village, Zephras Isle · 2521 · 43.7, 43.5 | A | [NPC 257019](https://db.icy-veins.com/wow-forever/npcs/257019) |

## Blacksmithing · primary · SkillLine 164

**What you learn and who benefits.** Weapons, shields, mail, plate, sharpening and weight stones, shield spikes, skeleton keys and rods for Enchanting. Pair with Mining. Heavier equipment suits Warriors, Paladins, tanks and crafters supplying the guild. Some upgrades bind to the smith who crafts them. A hammer and an anvil are common requirements. Certain high-end recipes need a Forge or Master Forge. [Blacksmithing Forever][blacksmithing].

**Leveling.** Start with Rough and Coarse Grinding Stones. Use copper armour or bronze parts through Journeyman and keep stones needed by later recipes. Heavy Grinding Stone, bronze gear and Green Iron Bracers are candidate Expert steps. Use Solid Grinding Stone and mithril gear for the transition into Artisan. Dense Grinding Stone and Dense Sharpening Stone cover early thorium work. Switch to a known thorium armour pattern if sharpening turns green or grey. Check the current requirement and availability of Imperial Plate plans before committing to a large thorium purchase. These are route options, with the Forever trainer confirming many of the named recipes. [1–300 Classic route][classic-blacksmithing] · [Brikk's Forever recipes](https://db.icy-veins.com/wow-forever/npcs/2836).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Ug'thok | Valley of Honor, Orgrimmar · 1454 · 80.7, 23.4 | A | [NPC 10266](https://db.icy-veins.com/wow-forever/npcs/10266) |
| Thrag Stonehoof | Thunder Bluff · 1456 · 39.4, 56.4 | A, J | [NPC 10278](https://db.icy-veins.com/wow-forever/npcs/10278) |
| Basil Frye | War Quarter, Undercity · 1458 · 60.0, 28.8 | A | [NPC 4605](https://db.icy-veins.com/wow-forever/npcs/4605) |
| Dwukk | Razor Hill, Durotar · 1411 · 52.0, 40.7 | A | [NPC 3174](https://db.icy-veins.com/wow-forever/npcs/3174) |
| Guillaume Sorouy | The Sepulcher, Silverpine Forest · 1421 · 43.2, 41.0 | A | [NPC 3557](https://db.icy-veins.com/wow-forever/npcs/3557) |
| Snarl | Valley of Honor, Orgrimmar · 1454 · 79.7, 23.3 | A, J | [NPC 1383](https://db.icy-veins.com/wow-forever/npcs/1383) |
| Karn Stonehoof | Thunder Bluff · 1456 · 39.5, 55.4 | A, J | [NPC 2998](https://db.icy-veins.com/wow-forever/npcs/2998) |
| James Van Brunt | War Quarter, Undercity · 1458 · 61.3, 30.1 | A, J | [NPC 4596](https://db.icy-veins.com/wow-forever/npcs/4596) |
| Traugh | The Crossroads, The Barrens · 1413 · 51.3, 28.9 | A, J | [NPC 3478](https://db.icy-veins.com/wow-forever/npcs/3478) |
| Saru Steelfury | Valley of Honor, Orgrimmar · 1454 · 82.2, 23.1 | A, J, E | [NPC 3355](https://db.icy-veins.com/wow-forever/npcs/3355) |
| Brikk Keencraft | Booty Bay, Stranglethorn Vale · 1434 · 29.0, 75.5 | A, J, E, Ar | [NPC 2836](https://db.icy-veins.com/wow-forever/npcs/2836) |
| Aedi Thriceforged | Shen'dar Village, Zephras Isle · 2521 · 44.8, 44.4 | A | [NPC 251913](https://db.icy-veins.com/wow-forever/npcs/251913) |

### Blacksmithing specializations

At character level **40** and Blacksmithing **200**, choose one main branch. The Classic route first speaks to **Krathok Moltenfist** in Orgrimmar, Valley of Honor, map 1454 at 80.0, 23.3. The Forever database confirms the two Horde finale quests, their required skill and their exclusive rewards. The hand-ins are finished items. Buying them or using another crafter is documented in Classic. Confirm the preliminary conversation on Forever. [Krathok](https://db.icy-veins.com/wow-forever/npcs/11176) · [Armorsmith route][armorsmith-ref] · [Weaponsmith route][weaponsmith-ref] · [Quest prerequisites][questiedb].

| Branch | Horde unlock and turn-in | Why choose it |
|---|---|---|
| Armorsmith · 9788 | Okothos Ironrager, Orgrimmar 1454 at 79.8, 23.8. The Art of the Armorsmith asks for 4 Ornate Mithril Helms, 2 Ornate Mithril Boots and 1 Ornate Mithril Breastplate. Aturk the Anvil in Orgrimmar starts the optional Mithril Order route for obtaining patterns yourself, followed by Galvan the Ancient in Stranglethorn and Trenton Lighthammer in Gadgetzan. | Prioritize heavy armour and defensive gear for plate users. Enchanted Thorium Breastplate is a verified Armorsmith pattern at 300. [Quest 5301](https://db.icy-veins.com/wow-forever/quests/5301) · [The Old Ways](https://db.icy-veins.com/wow-forever/quests/2756) · [Armorsmith pattern](https://db.icy-veins.com/wow-forever/items/12727) |
| Weaponsmith · 9787 | Borgosh Corebender, Orgrimmar 1454 at 79.6, 23.6. The Way of the Weaponsmith asks for 4 Moonsteel Broadswords, 4 Massive Iron Axes, 2 Heavy Mithril Axes and 2 Big Black Maces. | Prioritize specialist weapons. This branch opens the three weapon-family choices below. [Quest 5302](https://db.icy-veins.com/wow-forever/quests/5302) |

For a weapon sub-specialization, require **Weaponsmith**, character level **50** and Blacksmithing **250**. All three quest givers are in Everlook, Winterspring, map 1452. Treat the choice as exclusive. The game descriptions link permanent branch access to the choice. Switching and retained patterns need client verification. [Classical trainer route][weaponsmith-ref] · [Forever thresholds][questiedb].

| Branch | Quest giver and dungeon objective | What it unlocks and who benefits |
|---|---|---|
| Master Axesmith · 17041 | Kilram at 61.3, 37.1. Recover Vosh'gajin's Snakestone from Shadow Hunter Vosh'gajin in Lower Blackrock Spire. | Axe patterns and the Dawn's Edge plan. Pick for an axe-focused crafting list. [Quest 5306](https://db.icy-veins.com/wow-forever/quests/5306) |
| Master Hammersmith · 17040 | Lilith the Lithe at 61.3, 37.1. Recover the Crimson Hammersmith's Apron in living Stratholme. | Hammer and mace patterns, starting with the Enchanted Battlehammer plan. [Quest 5305](https://db.icy-veins.com/wow-forever/quests/5305) |
| Master Swordsmith · 17039 | Seril Scourgebane at 61.3, 37.2. Recover the Insignia of the Black Guard from the Black Guard Swordsmith in undead Stratholme. | Sword patterns and the Blazing Rapier plan. [Quest 5307](https://db.icy-veins.com/wow-forever/quests/5307) |

## Enchanting · primary · SkillLine 333

**What you learn and who benefits.** Disenchant eligible equipment for dust, essences and shards. Apply permanent enchants, and craft oils, wands, staves, off-hand items and some class relics. Forever includes necklace enchants and personal bound gear. Tailoring supplies cheap greens for disenchanting. Casters who use wands gain an early upgrade. A regular dungeon player can recycle unwanted bound drops. Track runed rods individually, including the metal rods from Blacksmithing. [Enchanting Forever][enchanting].

**Leveling.** Make Runed Copper Rod and start with minor bracer and chest enchants. Compare stamina, agility and similar cheap enchants during 75–150. Prepare the required Silver, Golden and Truesilver runed rods as you advance. Bracer stats, oils and shield enchants are candidates through Expert and early Artisan. For the final ranks, check a high-skill formula such as Enchant Cloak – Superior Defense and stock an appropriate rod before buying expensive dusts. Use the Classic source as recipe-order guidance and verify the actual Forever formula and threshold. [Classic 1–300 route][classic-enchanting] · [Forever Hgarth listing](https://db.icy-veins.com/wow-forever/npcs/11074).

**Specialization and travel.** No selectable branch is documented. The key unlock is the higher rank. Classic directs both factions to **Annora** inside Uldaman after clearing the scorpids by her room, without a rank quest. Her Forever NPC entry exists. The public listing has no map or training rows, so client verification is needed before treating her route as definitive. [Annora in Forever](https://db.icy-veins.com/wow-forever/npcs/11073) · [Classic Uldaman directions][classic-enchanting].

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Jhag | The Drag, Orgrimmar · 1454 · 53.6, 38.3 | A | [NPC 11066](https://db.icy-veins.com/wow-forever/npcs/11066) |
| Mot Dawnstrider | Thunder Bluff · 1456 · 44.8, 38.9 | A, J | [NPC 11071](https://db.icy-veins.com/wow-forever/npcs/11071) |
| Malcomb Wynn | The Apothecarium, Undercity · 1458 · 62.2, 60.5 | A | [NPC 11067](https://db.icy-veins.com/wow-forever/npcs/11067) |
| Vance Undergloom | Gallows' End Tavern, Tirisfal Glades · 1420 · 61.7, 51.6 | A | [NPC 5695](https://db.icy-veins.com/wow-forever/npcs/5695) |
| Godan | The Drag, Orgrimmar · 1454 · 53.8, 38.4 | A, J | [NPC 3345](https://db.icy-veins.com/wow-forever/npcs/3345) |
| Teg Dawnstrider | Thunder Bluff · 1456 · 45.0, 38.0 | A, J | [NPC 3011](https://db.icy-veins.com/wow-forever/npcs/3011) |
| Lavinia Crowe | The Apothecarium, Undercity · 1458 · 62.3, 61.5 | A, J | [NPC 4616](https://db.icy-veins.com/wow-forever/npcs/4616) |
| Hgarth | Sun Rock Retreat, Stonetalon Mountains · 1442 · 49.2, 57.2 | A, J, E | [NPC 11074](https://db.icy-veins.com/wow-forever/npcs/11074) |
| Annora | Uldaman · instance | Ar · Classic instance route, client check | [NPC 11073](https://db.icy-veins.com/wow-forever/npcs/11073) |
| Kulwia | Sun Rock Retreat outskirts, Stonetalon Mountains · 1442 · 45.4, 59.4 | Vendor · Enchanting formulas | [NPC 12043](https://db.icy-veins.com/wow-forever/npcs/12043) |
| Nasalanna Windsinger | Shen'dar Village, Zephras Isle · 2521 · 43.2, 43.2 | A | [NPC 257020](https://db.icy-veins.com/wow-forever/npcs/257020) |

## Engineering · primary · SkillLine 202

**What you learn and who benefits.** Explosives and crowd control, target dummies, guns, ammunition, scopes, goggles, utility trinkets, repair and vending bots. Pair with Mining. It serves PvP, solo escape tools, Hunter equipment and raid support. Keep the required tools, including Arclight Spanner and later Gyromatic Micro-Adjustor. Check each item's equip or use requirement independently from its craft requirement. [Engineering Forever][engineering].

**Leveling.** Turn rough and coarse stone into blasting powder, and make copper parts and bombs. Bronze Tube and Target Dummy bridge early ranks. Use Heavy Blasting Powder, Iron Grenade and Explosive Sheep in the Expert range. Mithril Tubes and Solid Blasting Powder carry the next stage. Dense Blasting Powder and a known thorium schematic are late options. Store the specialization turn-ins before converting or selling inventory. Buzzek lists the powder, tube and grenade recipes. The Classic route shows alternative materials. [Classic 1–300 route][classic-engineering] · [Buzzek's Forever recipe list](https://db.icy-veins.com/wow-forever/npcs/8736).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Thund | Valley of Honor, Orgrimmar · 1454 · 75.9, 24.4 | A | [NPC 2857](https://db.icy-veins.com/wow-forever/npcs/2857) |
| Graham Van Talen | Rogues' Quarter, Undercity · 1458 · 75.5, 73.2 | A | [NPC 4586](https://db.icy-veins.com/wow-forever/npcs/4586) |
| Mukdrak | Razor Hill, Durotar · 1411 · 52.2, 40.8 | A | [NPC 11025](https://db.icy-veins.com/wow-forever/npcs/11025) |
| Twizwick Sprocketgrind | Mulgore · 1412 · 58.6, 39.5 | A | [NPC 10993](https://db.icy-veins.com/wow-forever/npcs/10993) |
| Tinkerwiz | Ratchet, The Barrens · 1413 · 62.7, 36.3 | A | [NPC 3494](https://db.icy-veins.com/wow-forever/npcs/3494) |
| Nogg | Valley of Honor, Orgrimmar · 1454 · 75.9, 25.2 | A, J | [NPC 3412](https://db.icy-veins.com/wow-forever/npcs/3412) |
| Franklin Lloyd | Rogues' Quarter, Undercity · 1458 · 76.0, 73.8 | A, J | [NPC 11031](https://db.icy-veins.com/wow-forever/npcs/11031) |
| Roxxik | Valley of Honor, Orgrimmar · 1454 · 76.0, 25.1 | A, J, E | [NPC 11017](https://db.icy-veins.com/wow-forever/npcs/11017) |
| Buzzek Bracketswing | Gadgetzan, Tanaris · 1446 · 52.3, 27.7 | A, J, E, Ar | [NPC 8736](https://db.icy-veins.com/wow-forever/npcs/8736) |
| Strange Hermit | Shadowgale Forest, Zephras Isle · 2521 · 54.0, 39.0 | A | [NPC 251684](https://db.icy-veins.com/wow-forever/npcs/251684) |

### Engineering specializations

Both branches require **level 30** and **Engineering 200**. Both opening routes are available from **Tinkerwiz** at Ratchet. The Goblin route also has an Undercity breadcrumb in Forever. Use the faction-correct chain. Confirm membership renewal and switching separately from the initial unlock. [Forever Engineering](https://www.icy-veins.com/wow-forever/engineering) · [Classic specialization walkthrough][engineering-spec] · [Forever quest gates][questiedb].

| Branch | Horde chain and materials | What it teaches and who benefits |
|---|---|---|
| Gnomish Engineer · 20219 | Gnome Engineering 3637 from Tinkerwiz to **Oglethorpe Obnoticus**, Booty Bay, Stranglethorn Vale 1434 at 28.4, 76.3. Sign The Pledge of Secrecy 3642 and complete Show Your Work 3643 with 6 Mithril Tubes, 1 Accurate Scope and 2 Advanced Target Dummies. A 3635 Undercity introduction exists in the database. | Control gadgets and utility toys, including Gnomish Shrink Ray and the Gnomish Mind Control Cap. Choose for utility and control. The finished cap lists Engineering 215 as a use requirement. [Opening quest](https://db.icy-veins.com/wow-forever/quests/3637) · [Pledge](https://db.icy-veins.com/wow-forever/quests/3642) · [Hand-in](https://db.icy-veins.com/wow-forever/quests/3643) · [Mind Control Cap](https://db.icy-veins.com/wow-forever/items/10726) |
| Goblin Engineer · 20222 | Goblin Engineering 3633 from Tinkerwiz to **Nixx Sprocketspring**, Gadgetzan, Tanaris 1446 at 52.5, 27.3. Sign The Pledge of Secrecy 3638 and complete Show Your Work 3639 with 20 Big Iron Bombs, 20 Solid Dynamite and 5 Explosive Sheep. Undercity breadcrumb 3526. **Vazario Linkgrease**, Ratchet 1413 at 62.7, 36.3, is listed as a Goblin specialist in the Classic trainer directory. | Explosives and some utility devices, including Goblin Sapper Charge. Choose for AoE, PvP bursts and raid consumable production. The finished charge lists Engineering 205 as a use requirement. [Opening quest](https://db.icy-veins.com/wow-forever/quests/3633) · [Pledge](https://db.icy-veins.com/wow-forever/quests/3638) · [Hand-in](https://db.icy-veins.com/wow-forever/quests/3639) · [Vazario](https://db.icy-veins.com/wow-forever/npcs/8738) · [Sapper Charge](https://db.icy-veins.com/wow-forever/items/10646) |

## Herbalism · primary · SkillLine 182

**What you learn and who benefits.** Gather herbs, seeds and occasional reagents. Supplies both Alchemy and First Aid. Good for a farmer or a character who already quests in herb-rich zones. Use Find Herbs. Bountiful Harvest is a Legacy perk. Greenhouse and Seed Hybridizer are blueprint unlocks. No selectable profession branch is documented. Starter zones can award an introduction to a gathering profession from a quest item. A racial collection or bonus is separate evidence from learned Herbalism. [Herbalism Forever][herbalism] · [Gathering introduction][forever].

**Leveling.** Gather Peacebloom and Silverleaf at 1 and Earthroot at 15 in Durotar, Mulgore or Tirisfal. At 50 use Mageroyal, at 70 Briarthorn and at 100 Bruiseweed in The Barrens, Silverpine, Stonetalon or Ashenvale. At 125–225 move to Kingsblood (125), Liferoot (150), Fadeleaf (160), Goldthorn (170), Khadgar's Whisker (185) and Firebloom (205), with Arathi, Stranglethorn, Feralas, Dustwallow or Tanaris as candidates. At 225–300 use Sungrass (230), Gromsblood (250), Golden Sansam (260), Dreamfoil (270), Mountain Silversage (280), Plaguebloom (285) and Icecap (290) in the appropriate higher zones. Black Lotus needs 300 and is a farming target after reaching the cap. The Forever guide lists terrain and thresholds. [Forever herb and zone table][herbalism] · [Classic route maps][classic-herbalism].

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Jandi | The Drag, Orgrimmar · 1454 · 55.5, 39.7 | A, J, E, Ar | [NPC 3404](https://db.icy-veins.com/wow-forever/npcs/3404) |
| Komin Winterhoof | Thunder Bluff · 1456 · 49.9, 39.9 | A, J, E, Ar | [NPC 3013](https://db.icy-veins.com/wow-forever/npcs/3013) |
| Martha Alliestar | The Apothecarium, Undercity · 1458 · 54.2, 49.7 | A, J, E, Ar | [NPC 4614](https://db.icy-veins.com/wow-forever/npcs/4614) |
| Mishiki | Sen'jin Village, Durotar · 1411 · 55.5, 75.0 | A, J, E, Ar | [NPC 3185](https://db.icy-veins.com/wow-forever/npcs/3185) |
| Ruw | Camp Mojache, Feralas · 1444 · 76.0, 43.4 | A, J, E, Ar | [NPC 8146](https://db.icy-veins.com/wow-forever/npcs/8146) |
| Aranae Venomblood | Tarren Mill, Hillsbrad Foothills · 1424 · 61.7, 19.6 | A, J, E, Ar | [NPC 2390](https://db.icy-veins.com/wow-forever/npcs/2390) |
| Malvor | Nighthaven, Moonglade · 1450 · 45.5, 47.0 | A, J, E, Ar | [NPC 12025](https://db.icy-veins.com/wow-forever/npcs/12025) |
| Angrun | Grom'gol Base Camp, Stranglethorn Vale · 1434 · 32.2, 27.5 | A, J, E, Ar | [NPC 2856](https://db.icy-veins.com/wow-forever/npcs/2856) |
| Flora Silverwind | Booty Bay, Stranglethorn Vale · 1434 · 27.7, 77.8 | A, J, E, Ar | [NPC 908](https://db.icy-veins.com/wow-forever/npcs/908) |
| Faruza | Brill, Tirisfal Glades · 1420 · 59.8, 52.1 | A, J, E, Ar | [NPC 2114](https://db.icy-veins.com/wow-forever/npcs/2114) |
| Syriel Nightrain | Valanaar, Zephras Isle · 2521 · 57.9, 75.5 | A, J, E, Ar | [NPC 254345](https://db.icy-veins.com/wow-forever/npcs/254345) |
| Halassa Fernbreeze | Shen'dar Village, Zephras Isle · 2521 · 43.0, 43.5 | A, J, E, Ar | [NPC 257021](https://db.icy-veins.com/wow-forever/npcs/257021) |

## Leatherworking · primary · SkillLine 165

**What you learn and who benefits.** Leather and mail armour, cloaks, bags, quivers, ammunition pouches, armour kits and hide processing. Pair with Skinning. A Rogue or Druid can craft leather upgrades. Hunters and Shamans use leather early and can progress to mail where suitable. Guild value includes defensive kits and Forever variants such as Forceful Medium Armor Kit for attack power and Mystic Medium Armor Kit for spell power. Some equipment binds to the maker. [Leatherworking Forever][leatherworking].

**Leveling.** Use Light Armor Kits and embossed leather at the start. Convert medium materials into Medium Armor Kits and affordable leather pieces. Use cured hides and Heavy Armor Kit through Expert, keeping specialized quest materials separate. Nightscape Headband, Pants and Boots plus Thick Armor Kit bridge towards Artisan. Late options include Wicked Leather Gauntlets, whose Forever pattern requires 235, and Rugged Armor Kit. Hahrana lists several of those recipes. The route depends on hides, thread, salt and any station-specific recipes available. [Classic 1–300 route][classic-leatherworking] · [Hahrana's recipes](https://db.icy-veins.com/wow-forever/npcs/11098) · [Wicked Leather pattern](https://db.icy-veins.com/wow-forever/items/15725).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Kamari | The Drag, Orgrimmar · 1454 · 63.1, 44.9 | A | [NPC 5811](https://db.icy-veins.com/wow-forever/npcs/5811) |
| Mak | Thunder Bluff · 1456 · 42.3, 43.2 | A | [NPC 3008](https://db.icy-veins.com/wow-forever/npcs/3008) |
| Dan Golthas | Rogues' Quarter, Undercity · 1458 · 70.7, 58.6 | A | [NPC 223](https://db.icy-veins.com/wow-forever/npcs/223) |
| Chaw Stronghide | Bloodhoof Village, Mulgore · 1412 · 45.0, 61.5 | A | [NPC 3069](https://db.icy-veins.com/wow-forever/npcs/3069) |
| Waldor | Wailing Caverns, The Barrens · instance | A | [NPC 5784](https://db.icy-veins.com/wow-forever/npcs/5784) |
| Shelene Rhobart | Tirisfal Glades · 1420 · 65.4, 60.1 | A | [NPC 3549](https://db.icy-veins.com/wow-forever/npcs/3549) |
| Karolek | The Drag, Orgrimmar · 1454 · 62.8, 44.4 | A, J | [NPC 3365](https://db.icy-veins.com/wow-forever/npcs/3365) |
| Tarn | Thunder Bluff · 1456 · 42.4, 42.9 | A, J, E | [NPC 11084](https://db.icy-veins.com/wow-forever/npcs/11084) |
| Arthur Moore | Rogues' Quarter, Undercity · 1458 · 70.3, 57.8 | A, J | [NPC 4588](https://db.icy-veins.com/wow-forever/npcs/4588) |
| Brawn | Grom'gol Base Camp, Stranglethorn Vale · 1434 · 31.7, 28.8 | A, J | [NPC 1385](https://db.icy-veins.com/wow-forever/npcs/1385) |
| Krulmoo Fullmoon | Camp Taurajo, The Barrens · 1413 · 44.8, 59.4 | A, J | [NPC 3703](https://db.icy-veins.com/wow-forever/npcs/3703) |
| Una | Thunder Bluff · 1456 · 41.8, 42.7 | A, J, E | [NPC 3007](https://db.icy-veins.com/wow-forever/npcs/3007) |
| Hahrana Ironhide | Camp Mojache, Feralas · 1444 · 74.4, 43.1 | A, J, E, Ar | [NPC 11098](https://db.icy-veins.com/wow-forever/npcs/11098) |
| Indari Sunseam | Shen'dar Village, Zephras Isle · 2521 · 44.7, 44.5 | A | [NPC 251993](https://db.icy-veins.com/wow-forever/npcs/251993) |

### Leatherworking specializations

All three are mutually exclusive. Forever quest metadata gives **character level 40** and **Leatherworking 225**. For recommendations, compare the actual supported patterns with the guild's roster and gear needs. [Forever Leatherworking][leatherworking] · [Forever quest requirements][questiedb].

| Branch | Horde source and prerequisites | What it teaches and who benefits |
|---|---|---|
| Dragonscale · 10656 | **Thorkaf Dragoneye**, Badlands 1418 at 62.6, 57.5. Turn in 2 Tough Scorpid Breastplates, 2 Tough Scorpid Gloves and 10 Worn Dragonscales. | Scale-based mail for Hunters and Shamans with mail proficiency. Black Dragonscale Breastplate takes skill 265 and provides attack power. Red Dragonscale Breastplate takes 290, provides healing and spell damage, and has a Sewing Machine requirement. Both add fire resistance. [Quest 5145](https://db.icy-veins.com/wow-forever/quests/5145) · [Black Dragonscale pattern](https://db.icy-veins.com/wow-forever/items/15759) · [Red Dragonscale pattern](https://db.icy-veins.com/wow-forever/items/15730) · [Sewing Machine requirement](https://db.icy-veins.com/wow-forever/items/15047) |
| Elemental · 10658 | **Brumn Winterhoof**, Arathi Highlands 1417 at 28.3, 45.0. Turn in 2 each of Heart of Fire, Globe of Water, Core of Earth and Breath of Wind. | Stormshroud Armor takes skill 260 and adds dodge and critical strike chance. Molten Helm takes skill 300 and Friendly with the Thorium Brotherhood to learn. It adds fire resistance, stamina and dodge. Pick for leather melee or defensive gear. [Quest 5146](https://db.icy-veins.com/wow-forever/quests/5146) · [Stormshroud pattern](https://db.icy-veins.com/wow-forever/items/15753) · [Molten Helm pattern](https://db.icy-veins.com/wow-forever/items/17023) |
| Tribal · 10660 | Start Horde Wild Leather Armor 2854 with **Jangdor Swiftstrider**, Camp Mojache, Feralas 1444 at 74.5, 42.9. The chain starts at level 30 and skill 200. Its later patterns require 225. Finish Master of the Wild Leather 2860 with **Una** in Thunder Bluff. **Se'Jib**, Stranglethorn Vale 1434 at 36.6, 34.1, then asks for a Wild Leather Vest and a Wild Leather Helmet. | Versatile leather with physical and caster or healer patterns. Devilsaur Leggings take skill 290 and a Sewing Machine and offer attack power and critical strike chance. Consider this branch for Rogues, Feral Druids and other guild members who need its specific patterns. [Horde introduction](https://db.icy-veins.com/wow-forever/quests/2854) · [Wild Leather finale](https://db.icy-veins.com/wow-forever/quests/2860) · [Tribal quest 5148](https://db.icy-veins.com/wow-forever/quests/5148) · [Devilsaur pattern](https://db.icy-veins.com/wow-forever/items/15772) · [Sewing Machine requirement](https://db.icy-veins.com/wow-forever/items/15062) |

The Horde vest chain has alternative entries **2856** and **82656** in the Forever data. Use exclusive and alternative prerequisites and verify which entry the live NPC offers. A completed alternative should count once. Preserve learned recipe history if a player changes branch. [Traditional vest entry](https://db.icy-veins.com/wow-forever/quests/2856) · [Alternate vest entry](https://db.icy-veins.com/wow-forever/quests/82656) · [QuestieDB flags][questiedb].

## Mining · primary · SkillLine 186

**What you learn and who benefits.** Gather ore, stone, gems and rare reagents. Smelt ore into bars at the appropriate forge. Pair with Blacksmithing or Engineering. Mining supports levelling and the guild's metal supply even on a dedicated alt. Keep a mining pick, and track ore and smelting separately. The camp's Lodestone grants attack power and the Molten Foundry unlocks certain advanced smelting, including Heavy Thorium. No selectable branch is documented. [Mining Forever][mining].

**Leveling.** Copper at 1 in Durotar, Mulgore or Tirisfal. Tin at 65 and Silver at 75 in The Barrens, Ashenvale or Hillsbrad. Iron at 125 in Arathi, Thousand Needles, Desolace or Stranglethorn. Gold at 155 as a secondary node. Mithril at 175 in Tanaris, Badlands or Hinterlands. Truesilver and Dark Iron at 230, Small Thorium at 245 and Rich Thorium at 275. Use Un'Goro, Winterspring, Burning Steppes, Eastern Plaguelands or Silithus where the relevant veins spawn. Smelting from stored ore can help when the recipe still grants points. Compare skill colours and ore prices. [Forever vein table and thresholds][mining] · [Classic route maps][classic-mining].

**Optional smelting unlock.** **Gloom'rel** in the Summoners' Tomb of Blackrock Depths opens The Spectral Chalice at level 40 and Mining 230. Bring 2 Star Rubies, 20 Gold Bars and 10 Truesilver Bars. The documented interaction teaches Smelt Dark Iron when you speak to him again after the offering. Forever's recipe lists the Black Forge as its station. Record the quest and the special station separately from Artisan Mining. [Forever quest 4083](https://db.icy-veins.com/wow-forever/quests/4083) · [Gloom'rel](https://db.icy-veins.com/wow-forever/npcs/9037) · [Forever recipe](https://db.icy-veins.com/wow-forever/spells/14891) · [Smelting walkthrough](https://warcraft.wiki.gg/wiki/Smelt_Dark_Iron).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Makaru | Valley of Honor, Orgrimmar · 1454 · 73.1, 26.4 | A, J, E, Ar | [NPC 3357](https://db.icy-veins.com/wow-forever/npcs/3357) |
| Brek Stonehoof | Thunder Bluff · 1456 · 34.6, 57.6 | A, J, E, Ar | [NPC 3001](https://db.icy-veins.com/wow-forever/npcs/3001) |
| Brom Killian | War Quarter, Undercity · 1458 · 55.9, 37.1 | A, J, E, Ar | [NPC 4598](https://db.icy-veins.com/wow-forever/npcs/4598) |
| Krunn | Razor Hill, Durotar · 1411 · 51.9, 40.9 | A, J, E, Ar | [NPC 3175](https://db.icy-veins.com/wow-forever/npcs/3175) |
| Johan Focht | The Sepulcher, Silverpine Forest · 1421 · 43.4, 40.5 | A, J, E, Ar | [NPC 3555](https://db.icy-veins.com/wow-forever/npcs/3555) |
| Pikkle | Gadgetzan, Tanaris · 1446 · 51.1, 28.1 | A, J, E, Ar | [NPC 8128](https://db.icy-veins.com/wow-forever/npcs/8128) |
| Gloom'rel | Summoners' Tomb, Blackrock Depths · instance | Recipe · Smelt Dark Iron after The Spectral Chalice | [NPC 9037](https://db.icy-veins.com/wow-forever/npcs/9037) |
| Messana Crestwind | Shen'dar Village, Zephras Isle · 2521 · 44.8, 44.5 | A, J, E, Ar | [NPC 257022](https://db.icy-veins.com/wow-forever/npcs/257022) |

## Skinning · primary · SkillLine 393

**What you learn and who benefits.** Skin eligible and looted creatures for leather, hides, scales and scarce materials. Pair with Leatherworking or use it for gold while killing beasts for leveling. Keep a skinning knife. Skill, creature level and type determine yield. Camp Chair and later tools provide camping effects. Bountiful Harvest is a Legacy perk. No selectable profession branch is documented. [Skinning Forever][skinning].

**Leveling.** Begin with low-level beasts in Durotar, Mulgore or Tirisfal. Light Leather in The Barrens takes you into medium hides in Hillsbrad, Ashenvale and Thousand Needles. For roughly 150–225 use heavy hides in Stranglethorn, Dustwallow or Badlands as the character can comfortably kill the beasts. At 225–300 move from Thick Leather in Feralas, Tanaris or Hinterlands to Rugged Leather in Un'Goro, Felwood, Winterspring or Western Plaguelands. Target special scales separately. Scorpids in Tanaris and dragonkin in Burning Steppes are relevant to the Dragonscale Leatherworking route. Better knives and enchants affect effective skill and should stay separate from base rank. [Forever material and zone tables][skinning] · [Classic Horde route and maps][classic-skinning].

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Thuwd | The Drag, Orgrimmar · 1454 · 63.2, 45.3 | A, J, E, Ar | [NPC 7088](https://db.icy-veins.com/wow-forever/npcs/7088) |
| Mooranta | Thunder Bluff · 1456 · 44.6, 42.9 | A, J, E, Ar | [NPC 7089](https://db.icy-veins.com/wow-forever/npcs/7089) |
| Killian Hagey | Rogues' Quarter, Undercity · 1458 · 70.4, 59.1 | A, J, E, Ar | [NPC 7087](https://db.icy-veins.com/wow-forever/npcs/7087) |
| Malux | Shadowprey Village, Desolace · 1443 · 23.3, 69.8 | A, J, E, Ar | [NPC 12030](https://db.icy-veins.com/wow-forever/npcs/12030) |
| Kulleg Stonehorn | Camp Mojache, Feralas · 1444 · 74.5, 43.0 | A, J, E, Ar | [NPC 8144](https://db.icy-veins.com/wow-forever/npcs/8144) |
| Yonn Deepcut | Bloodhoof Village, Mulgore · 1412 · 45.0, 61.5 | A, J, E, Ar | [NPC 6290](https://db.icy-veins.com/wow-forever/npcs/6290) |
| Dranh | Camp Taurajo, The Barrens · 1413 · 45.1, 59.1 | A, J, E, Ar | [NPC 6387](https://db.icy-veins.com/wow-forever/npcs/6387) |
| Rand Rhobart | Tirisfal Glades · 1420 · 65.5, 60.0 | A, J, E, Ar | [NPC 6289](https://db.icy-veins.com/wow-forever/npcs/6289) |
| Mendalass Tattermend | Shen'dar Village, Zephras Isle · 2521 · 43.2, 43.4 | A, J, E, Ar | [NPC 257024](https://db.icy-veins.com/wow-forever/npcs/257024) |

## Tailoring · primary · SkillLine 197

**What you learn and who benefits.** Bolts of cloth, cloth armour, cloaks, shirts, bags and separate reagent bags. Casters and healers benefit from personal bound gear like Novice Ardent's Sash. Bags serve every class. A tailor can pair with Enchanting and disenchant surplus gear. Faction Banner, Spinning Wheel and Loom are camp capabilities. No selectable Tailoring branch is documented for Forever. Treat Mooncloth or a workstation-gated craft as a recipe capability. [Tailoring Forever][tailoring].

**Leveling.** Linen bolts, early linen pieces and bags start the route. Move through wool bolts and low-cost wool pieces, then silk bolts and Azure Silk Hood or Silk Headband. For mid skill compare Mageweave bolts, Black Mageweave Headband and bags. Bolt of Runecloth and Runecloth Belt make a late trainer-based start. Then use a suitable known Runecloth recipe or bag while it still grants points. Confirm the source and station of advanced bag patterns before buying mats. Daryl Stack lists several of the route recipes. [Classic 1–300 route][classic-tailoring] · [Daryl Stack in Forever](https://db.icy-veins.com/wow-forever/npcs/2399).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Snang | The Drag, Orgrimmar · 1454 · 62.9, 49.5 | A | [NPC 2855](https://db.icy-veins.com/wow-forever/npcs/2855) |
| Vhan | Thunder Bluff · 1456 · 44.0, 44.6 | A, J | [NPC 11051](https://db.icy-veins.com/wow-forever/npcs/11051) |
| Victor Ward | Magic Quarter, Undercity · 1458 · 70.3, 29.8 | A | [NPC 11048](https://db.icy-veins.com/wow-forever/npcs/11048) |
| Kil'hala | The Crossroads, The Barrens · 1413 · 52.2, 31.7 | A | [NPC 3484](https://db.icy-veins.com/wow-forever/npcs/3484) |
| Bowen Brisboise | Cold Hearth Manor, Tirisfal Glades · 1420 · 52.6, 55.6 | A | [NPC 3523](https://db.icy-veins.com/wow-forever/npcs/3523) |
| Magar | The Drag, Orgrimmar · 1454 · 63.5, 50.0 | A, J | [NPC 3363](https://db.icy-veins.com/wow-forever/npcs/3363) |
| Tepa | Thunder Bluff · 1456 · 44.3, 45.0 | A, J | [NPC 3004](https://db.icy-veins.com/wow-forever/npcs/3004) |
| Rhiannon Davis | Magic Quarter, Undercity · 1458 · 70.2, 30.2 | A, J | [NPC 11049](https://db.icy-veins.com/wow-forever/npcs/11049) |
| Grarnik Goodstitch | Booty Bay, Stranglethorn Vale · 1434 · 28.7, 76.8 | A, J | [NPC 2627](https://db.icy-veins.com/wow-forever/npcs/2627) |
| Mahani | Camp Taurajo, The Barrens · 1413 · 44.9, 59.4 | A, J | [NPC 3704](https://db.icy-veins.com/wow-forever/npcs/3704) |
| Josef Gregorian | Magic Quarter, Undercity · 1458 · 70.7, 30.3 | A, J, E | [NPC 4576](https://db.icy-veins.com/wow-forever/npcs/4576) |
| Daryl Stack | Tarren Mill, Hillsbrad Foothills · 1424 · 63.7, 20.8 | A, J, E, Ar | [NPC 2399](https://db.icy-veins.com/wow-forever/npcs/2399) |
| Taleen Shimmerthread | Shen'dar Village, Zephras Isle · 2521 · 44.8, 44.2 | A, J | [NPC 251991](https://db.icy-veins.com/wow-forever/npcs/251991) |

## Cooking · secondary · SkillLine 185

**What you learn and who benefits.** Food for recovery, stat and XP buffs, plus campfires. Fishing is an economical partner and uses a secondary slot. Select recipes for the player's role. The Forever guide lists stamina food for tanks, strength and agility for physical damage, spell damage for casters and healing food. Some foods require an Iron Oven or have distinct vendor, reputation and quest sources. Master Chef is a Legacy perk. No selectable profession branch is documented. [Cooking Forever][cooking].

**Leveling.** For 1–75 use locally available meat or small fish. Candidates include Charred Wolf Meat, Roasted Boar Meat and Brilliant Smallfish. At 75–150 compare Boiled Clams, Longjaw Mud Snapper, Rainbow Fin Albacore and Bristle Whisker Catfish. For 150–225 use affordable Raptor Egg or Raptor Flesh, catfish or Mithril Headed Trout with the necessary pattern. For 225–300 compare Monster Omelet, Spotted Yellowtail and the Forever versions of higher fish recipes. Smoked Desert Dumplings at 285 requires the Silithus chain and an Iron Oven in Forever. Check station access and current requirements before recommending an end route. [Classic meat and fish route][classic-cooking] · [Forever food and stations][cooking] · [Desert Recipe](https://db.icy-veins.com/wow-forever/quests/8307) · [Sharing the Knowledge](https://db.icy-veins.com/wow-forever/quests/8313).

**Rank path after Journeyman.** **Wulan** in Shadowprey Village sells Expert Cookbook, item 16072, at Cooking 125. The Forever item lists a skill gate only. The Classic walkthrough also gives level 20, so retain that extra level as a client check for the book. At level 35 and Cooking 225, **Dirge Quikcleave** in Gadgetzan teaches Artisan via **Clamlette Surprise**. Bring 12 Giant Eggs, 10 Zesty Clam Meat and 20 Alterac Swiss. **Zamja** offers the introductory To Gadgetzan You Go! at the same threshold. [Expert Cookbook](https://db.icy-veins.com/wow-forever/items/16072) · [Artisan quest 6610](https://db.icy-veins.com/wow-forever/quests/6610) · [Horde breadcrumb 6611](https://db.icy-veins.com/wow-forever/quests/6611) · [Skill gates][questiedb].

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Zamja | The Drag, Orgrimmar · 1454 · 57.5, 53.7 | A, J | [NPC 3399](https://db.icy-veins.com/wow-forever/npcs/3399) |
| Aska Mistrunner | Thunder Bluff · 1456 · 51.0, 52.8 | A, J | [NPC 3026](https://db.icy-veins.com/wow-forever/npcs/3026) |
| Eunice Burch | Trade Quarter, Undercity · 1458 · 62.3, 44.6 | A, J | [NPC 4552](https://db.icy-veins.com/wow-forever/npcs/4552) |
| Pyall Silentstride | Bloodhoof Village, Mulgore · 1412 · 45.0, 61.7 | A, J | [NPC 3067](https://db.icy-veins.com/wow-forever/npcs/3067) |
| Mudduk | Grom'gol Base Camp, Stranglethorn Vale · 1434 · 31.4, 28.0 | A, J | [NPC 1382](https://db.icy-veins.com/wow-forever/npcs/1382) |
| Duhng | The Barrens · 1413 · 55.3, 31.8 | A, J | [NPC 8306](https://db.icy-veins.com/wow-forever/npcs/8306) |
| Wulan | Shadowprey Village, Desolace · 1443 · 26.2, 69.7 | E · Expert Cookbook, item 16072 | [NPC 12033](https://db.icy-veins.com/wow-forever/npcs/12033) |
| Dirge Quikcleave | Gadgetzan, Tanaris · 1446 · 52.6, 28.1 | Ar · Clamlette Surprise, quest 6610 | [NPC 8125](https://db.icy-veins.com/wow-forever/npcs/8125) |
| Abigail Shiel | Brill, Tirisfal Glades · 1420 · 61.0, 52.4 | A, J | [NPC 2118](https://db.icy-veins.com/wow-forever/npcs/2118) |
| Zerril Softbreeze | Shen'dar Village, Zephras Isle · 2521 · 43.8, 43.9 | A, J | [NPC 251905](https://db.icy-veins.com/wow-forever/npcs/251905) |
| Cook Torka | Razor Hill, Durotar · 1411 · 51.1, 42.5 | A, J | [NPC 3191](https://db.icy-veins.com/wow-forever/npcs/3191) |
| William Pickman | Brill, Tirisfal Glades · 1420 · 61.8, 51.5 | A, J | [NPC 265944](https://db.icy-veins.com/wow-forever/npcs/265944) |

## First Aid · secondary · SkillLine 129

**What you learn and who benefits.** Bandages, standard healing potions, anti-venom, poultices for disease and tourniquets for bleeds outside combat. Useful for all classes, particularly solo characters without healing, PvP and quick recovery. Bandages have the Recently Bandaged limitation. Some recipes are manuals or have reputation gates. Fishing and First Aid can coexist with both primaries. Field Medicine is a Legacy perk. No selectable profession branch is documented. [Forever First Aid][first-aid].

**Leveling.** The Forever guide supports inexpensive bandages or a potion route. At 1–75 use Minor Healing Potion or Linen Bandage followed by Heavy Linen Bandage. At 75–150 use Lesser Healing Potion then Healing Potion, or Wool and Heavy Wool Bandage. From 150 use Silk Bandage, Heavy Silk Bandage at 180 and Mageweave Bandage at 210. After the Artisan quest, the Forever path continues with Mageweave to about 240, Heavy Mageweave to 260, Runecloth to 290 and Heavy Runecloth to 300. Trainer recipe requirements and route switching points can differ. The guide lists crafts and ingredient estimates, and late healing manuals are another source of options. [Forever 1–300 route and manuals][first-aid].

**Rank path after Journeyman.** At First Aid 125, buy **Expert First Aid – Under Wraps** from **Balai Lok'Wein** in Brackenwall Village. Buy the Heavy Silk Bandage and Mageweave Bandage manuals during the same visit if needed. At level 35 and First Aid 225, **Doctor Gregory Victor** in Hammerfall teaches Artisan through **Triage**. Use the quest's bandages to save 15 patients before 6 die, and treat critical patients first. **Arnok** offers Horde Trauma as a directional quest. The doctor also handles advanced bandage training. [Forever guide][first-aid] · [Book](https://db.icy-veins.com/wow-forever/items/16084) · [Horde Trauma](https://db.icy-veins.com/wow-forever/quests/6623) · [Triage](https://db.icy-veins.com/wow-forever/quests/6622).

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Arnok | Valley of Spirits, Orgrimmar · 1454 · 34.1, 84.4 | A, J | [NPC 3373](https://db.icy-veins.com/wow-forever/npcs/3373) |
| Pand Stonebinder | Spirit Rise, Thunder Bluff · 1456 · 29.5, 21.4 | A, J | [NPC 2798](https://db.icy-veins.com/wow-forever/npcs/2798) |
| Mary Edras | Rogues' Quarter, Undercity · 1458 · 73.5, 55.5 | A, J | [NPC 4591](https://db.icy-veins.com/wow-forever/npcs/4591) |
| Rawrk | Razor Hill Barracks, Durotar · 1411 · 54.1, 42.0 | A, J | [NPC 5943](https://db.icy-veins.com/wow-forever/npcs/5943) |
| Vira Younghoof | Bloodhoof Village, Mulgore · 1412 · 46.0, 63.9 | A, J | [NPC 5939](https://db.icy-veins.com/wow-forever/npcs/5939) |
| Nurse Neela | Gallows' End Tavern, Tirisfal Glades · 1420 · 61.8, 52.8 | A, J | [NPC 5759](https://db.icy-veins.com/wow-forever/npcs/5759) |
| Naleeia Tattermend | Zephras Isle · 2521 · 43.1, 46.3 | A, J | [NPC 257018](https://db.icy-veins.com/wow-forever/npcs/257018) |
| Melasa Fairmend | Zephras Isle · 2521 · 63.1, 72.6 | A, J | [NPC 257007](https://db.icy-veins.com/wow-forever/npcs/257007) |
| Balai Lok'Wein | Brackenwall Village, Dustwallow Marsh · 1445 · 36.5, 30.4 | E · Expert First Aid, item 16084 | [NPC 13476](https://db.icy-veins.com/wow-forever/npcs/13476) |
| Doctor Gregory Victor | Hammerfall, Arathi Highlands · 1417 · 73.4, 36.8 | Ar · Triage, quest 6622 | [NPC 12920](https://db.icy-veins.com/wow-forever/npcs/12920) |

## Fishing · secondary · SkillLine 356

**What you learn and who benefits.** Catch common fish, targeted schools, wreckage and rare catches. Catch location and bait matter for materials. Useful for Cooking, oils, gold and guild fishing events. Equip a fishing pole and use appropriate lures. Luremaster is a Legacy perk. Fishing Rack and Fishing Hut are learned camp blueprints. No selectable profession branch is documented. [Forever Fishing][fishing].

**Leveling.** Successful catches award skill, with more catches needed per point as skill rises. The Forever guide permits the full 1–300 route in starter water after learning the necessary ranks. Train Apprentice and Journeyman and fish near an accessible capital or starter settlement. Use a more challenging area when you need specific fish or a quest objective. Lures increase effective skill and help prevent lost catches. For Fishing plus Cooking, alternate the waters based on the fish requested by known recipes. [Forever catch mechanics and fish tables][fishing] · [Classic 1–300 and route maps][classic-fishing].

**Rank path after Journeyman.** **Old Man Heming** at Booty Bay sells **Expert Fishing – The Bass and You**, item 16083, which requires character level 20 and Fishing 125. At level 35 and Fishing 225, **Nat Pagle** teaches Artisan via **Nat Pagle, Angler Extreme**. Catch the Feralas Ahi in Verdantis River, Misty Reed Mahi Mahi at Misty Reed Strand, Sar'theris Striker on the Desolace coast, and Savage Coast Blue Sailfin in Stranglethorn Vale. **Lumak** gives You Too Good. as a directional quest. Quest catches are distinct from ordinary profession leveling. [Book](https://db.icy-veins.com/wow-forever/items/16083) · [Nat Pagle quest 6607](https://db.icy-veins.com/wow-forever/quests/6607) · [Lumak quest 6608](https://db.icy-veins.com/wow-forever/quests/6608) · [Skill gate][questiedb].

| NPC | Location · map ID · coordinates | Ranks or service | Forever source |
|---|---|---|---|
| Lumak | Valley of Honor, Orgrimmar · 1454 · 69.7, 29.3 | A, J | [NPC 3332](https://db.icy-veins.com/wow-forever/npcs/3332) |
| Kah Mistrunner | Thunder Bluff · 1456 · 56.1, 46.9 | A, J | [NPC 3028](https://db.icy-veins.com/wow-forever/npcs/3028) |
| Armand Cromwell | Magic Quarter, Undercity · 1458 · 81.0, 31.2 | A, J | [NPC 4573](https://db.icy-veins.com/wow-forever/npcs/4573) |
| Kil'Hiwana | Zoram'gar Outpost, Ashenvale · 1440 · 10.9, 33.7 | A, J | [NPC 12961](https://db.icy-veins.com/wow-forever/npcs/12961) |
| Lui'Mala | Shadowprey Village, Desolace · 1443 · 22.7, 72.5 | A, J | [NPC 12032](https://db.icy-veins.com/wow-forever/npcs/12032) |
| Lau'Tiki | Durotar · 1411 · 53.2, 81.6 | A, J | [NPC 5941](https://db.icy-veins.com/wow-forever/npcs/5941) |
| Uthan Stillwater | Stonebull Lake, Mulgore · 1412 · 44.2, 63.8 | A, J | [NPC 5938](https://db.icy-veins.com/wow-forever/npcs/5938) |
| Myizz Luckycatch | Booty Bay, Stranglethorn Vale · 1434 · 27.5, 77.1 | A, J | [NPC 2834](https://db.icy-veins.com/wow-forever/npcs/2834) |
| Katoom the Angler | Revantusk Village, The Hinterlands · 1425 · 80.3, 81.4 | A, J | [NPC 14740](https://db.icy-veins.com/wow-forever/npcs/14740) |
| Clyde Kellen | Brightwater Lake, Tirisfal Glades · 1420 · 67.2, 51.0 | A, J | [NPC 5690](https://db.icy-veins.com/wow-forever/npcs/5690) |
| Old Man Heming | Booty Bay, Stranglethorn Vale · 1434 · 27.4, 77.1 | E · Expert Fishing, item 16083 | [NPC 2626](https://db.icy-veins.com/wow-forever/npcs/2626) |
| Nat Pagle | Island southwest of Theramore, Dustwallow Marsh · 1445 · 58.5, 60.0 | Ar · Nat Pagle, Angler Extreme, quest 6607 | [NPC 12919](https://db.icy-veins.com/wow-forever/npcs/12919) |
| Fenn Fairweather | Shen'dar Village, Zephras Isle · 2521 · 45.0, 48.4 | A, J | [NPC 251992](https://db.icy-veins.com/wow-forever/npcs/251992) |

## Camping · fires, structures, buffs and projects

The introductory quest is **The Great Outdoors**. The public quest record gives quest level 6 and minimum character level 4. Sit by the NPC's campfire until **Boosted Rest** appears. The variants are exclusive and should represent one unlock in Viperium. In particular, Mulgore is the Tauren route, and Tirisfal is the Undead route. Direct quest completion awards the tutorial credit, while Cooking provides the skill and the fire recipe. Reuse an allied player's fire and stations when those are already available. [Camping guide][camping] · [Forever quest eligibility][questiedb].

| Camp introduction | NPC and location | Source |
|---|---|---|
| Durotar | Brakk, map 1411 at 52.0, 47.3 | [Quest 96604](https://db.icy-veins.com/wow-forever/quests/96604) · [NPC](https://db.icy-veins.com/wow-forever/npcs/265809) |
| Mulgore | Kaga Wildhoof, map 1412 at 46.2, 67.2 | [Quest 96605](https://db.icy-veins.com/wow-forever/quests/96605) · [NPC](https://db.icy-veins.com/wow-forever/npcs/265810) |
| Tirisfal Glades | Eleanor Shackleton, map 1420 at 57.2, 55.5 | [Quest 96607](https://db.icy-veins.com/wow-forever/quests/96607) · [NPC](https://db.icy-veins.com/wow-forever/npcs/265812) |
| Zephras Isle | Raan Wildwind, map 2521 at 41.7, 44.8 | [Quest 96101](https://db.icy-veins.com/wow-forever/quests/96101) · [NPC](https://db.icy-veins.com/wow-forever/npcs/263664) |

### Camping 101 and the first feature

The four camp introductions have optional **The Adventurer** breadcrumbs. Durotar starts from the Lost Journal, Mulgore from Chief Hawkwind, Tirisfal from Executor Arren and Zephras from Aetheen of the Gales. The breadcrumbs direct the player to the camp mentor. [Durotar](https://db.icy-veins.com/wow-forever/quests/96652) · [Mulgore](https://db.icy-veins.com/wow-forever/quests/96659) · [Tirisfal](https://db.icy-veins.com/wow-forever/quests/96656) · [Zephras](https://db.icy-veins.com/wow-forever/quests/96638).

The Forever quest records give a **Camping 101** path to the skill-20 feature for each profession. Pick up the path from the regional camp mentor, reach skill 20 and turn it in to the trainer below. Cooking instead directs you to learn Cooking. On Zephras Isle, both ends of Engineering are the Strange Hermit, and the Herbalism record has two completion NPCs. Use race eligibility and the native quest list when selecting a branch. If the character already knows the recipe, suppress the suggestion. [Forever quest eligibility][questiedb].

| Profession | Durotar | Mulgore | Tirisfal Glades | Zephras Isle |
|---|---|---|---|---|
| Alchemy | Whuut [#97899](https://db.icy-veins.com/wow-forever/quests/97899) | Kray [#97927](https://db.icy-veins.com/wow-forever/quests/97927) | Carolai Anise [#97951](https://db.icy-veins.com/wow-forever/quests/97951) | Nyassa Swiftdraught [#97963](https://db.icy-veins.com/wow-forever/quests/97963) |
| Blacksmithing | Dwukk [#97900](https://db.icy-veins.com/wow-forever/quests/97900) | Thrag Stonehoof [#97928](https://db.icy-veins.com/wow-forever/quests/97928) | Basil Frye [#97952](https://db.icy-veins.com/wow-forever/quests/97952) | Aedi Thriceforged [#97964](https://db.icy-veins.com/wow-forever/quests/97964) |
| Enchanting | Jhag [#97901](https://db.icy-veins.com/wow-forever/quests/97901) | Mot Dawnstrider [#97929](https://db.icy-veins.com/wow-forever/quests/97929) | Vance Undergloom [#97953](https://db.icy-veins.com/wow-forever/quests/97953) | Nasalanna Windsinger [#98284](https://db.icy-veins.com/wow-forever/quests/98284) |
| Engineering | Mukdrak [#97902](https://db.icy-veins.com/wow-forever/quests/97902) | Twizwick Sprocketgrind [#97930](https://db.icy-veins.com/wow-forever/quests/97930) | Graham Van Talen [#97954](https://db.icy-veins.com/wow-forever/quests/97954) | Strange Hermit [#98285](https://db.icy-veins.com/wow-forever/quests/98285) |
| Herbalism | Jandi [#97905](https://db.icy-veins.com/wow-forever/quests/97905) | Komin Winterhoof [#97933](https://db.icy-veins.com/wow-forever/quests/97933) | Faruza [#97957](https://db.icy-veins.com/wow-forever/quests/97957) | Syriel Nightrain or Halassa Fernbreeze [#97968](https://db.icy-veins.com/wow-forever/quests/97968) |
| Leatherworking | Karolek [#97906](https://db.icy-veins.com/wow-forever/quests/97906) | Chaw Stronghide [#97934](https://db.icy-veins.com/wow-forever/quests/97934) | Shelene Rhobart [#97958](https://db.icy-veins.com/wow-forever/quests/97958) | Indari Sunseam [#97969](https://db.icy-veins.com/wow-forever/quests/97969) |
| Mining | Krunn [#97907](https://db.icy-veins.com/wow-forever/quests/97907) | Brek Stonehoof [#97935](https://db.icy-veins.com/wow-forever/quests/97935) | Brom Killian [#97959](https://db.icy-veins.com/wow-forever/quests/97959) | Messana Crestwind [#97970](https://db.icy-veins.com/wow-forever/quests/97970) |
| Skinning | Thuwd [#97908](https://db.icy-veins.com/wow-forever/quests/97908) | Yonn Deepcut [#97936](https://db.icy-veins.com/wow-forever/quests/97936) | Rand Rhobart [#97960](https://db.icy-veins.com/wow-forever/quests/97960) | Mendalass Tattermend [#97971](https://db.icy-veins.com/wow-forever/quests/97971) |
| Tailoring | Snang [#96102](https://db.icy-veins.com/wow-forever/quests/96102) | Vhan [#97937](https://db.icy-veins.com/wow-forever/quests/97937) | Bowen Brisboise [#97961](https://db.icy-veins.com/wow-forever/quests/97961) | Taleen Shimmerthread [#97972](https://db.icy-veins.com/wow-forever/quests/97972) |
| Cooking | Cook Torka [#96655](https://db.icy-veins.com/wow-forever/quests/96655) | Pyall Silentstride [#96661](https://db.icy-veins.com/wow-forever/quests/96661) | William Pickman [#96658](https://db.icy-veins.com/wow-forever/quests/96658) | Zerril Softbreeze [#96646](https://db.icy-veins.com/wow-forever/quests/96646) |
| First Aid | Rawrk [#97903](https://db.icy-veins.com/wow-forever/quests/97903) | Vira Younghoof [#97931](https://db.icy-veins.com/wow-forever/quests/97931) | Nurse Neela [#97955](https://db.icy-veins.com/wow-forever/quests/97955) | Naleeia Tattermend [#97965](https://db.icy-veins.com/wow-forever/quests/97965) |
| Fishing | Lau'Tiki [#97904](https://db.icy-veins.com/wow-forever/quests/97904) | Uthan Stillwater [#97932](https://db.icy-veins.com/wow-forever/quests/97932) | Clyde Kellen [#97956](https://db.icy-veins.com/wow-forever/quests/97956) | Fenn Fairweather [#97967](https://db.icy-veins.com/wow-forever/quests/97967) |

### The three fire sizes

Place campfires outdoors and out of combat. Kits share a five-minute cooldown. Additional features use a separate shared cooldown. The Cooking guide shows one hour for adding features and the Field Guide Legacy perk can reduce it. Its name is shared with the Skinning camp feature, so keep the two IDs and effects separate. Buffs come from time spent sitting or working nearby. The Cooking guide lists a one-minute wait. Permanence extends buff duration and Reagent Economy removes materials for tier-one structures. Check effect conditions individually. [Cooking camp conditions][cooking] · [Camping and Legacy][camping].

| Fire | Cooking to learn | Cooking to place | Additional slots | Where to obtain the recipe |
|---|---:|---:|---:|---|
| Basic Campfire | 1 | 1 | 3 | Learned with Cooking. Craft with one Simple Wood and a reusable Flint and Tinder. [Basic Campfire Kit](https://db.icy-veins.com/wow-forever/items/279981) · [Camping basics][camping] |
| Journeyman Campfire | 90 | 90 | 5 | Blueprint from Lord Serpentis in Wailing Caverns. The Cooking article gives a conflicting 140 for placement. Both the blueprint and the finished kit show 90 in the Forever database. [Blueprint](https://db.icy-veins.com/wow-forever/items/273087) · [Kit](https://db.icy-veins.com/wow-forever/items/279961) |
| Expert Campfire | 200 | 220 | 10 | The item database lists Slavecrusher Grox as a drop source. The Camping guide leaves that source open. Validate the drop location in game before pinning an instance. [Blueprint](https://db.icy-veins.com/wow-forever/items/273101) · [Kit](https://db.icy-veins.com/wow-forever/items/279974) · [NPC](https://db.icy-veins.com/wow-forever/npcs/258966) |

### Structures by profession

The basic feature is available at skill 20 through the trainer paths above. The advanced features are obtained from blueprints. The figures below come from the Forever database where item requirements are available. An upgraded feature generally retains the profession's base benefit. Record workstation support per recipe and the buff separately. Buffs that duplicate class effects are generally exclusive, as noted below. [Shared Camping rules][camping].

| Profession | Basic feature and effect | Middle feature and effect | High feature and effect | Blueprint sources |
|---|---|---|---|---|
| Alchemy | **Mana Well · 20.** Mana regeneration. Conflicts with Blessing of Wisdom. | **Fermenter · 140.** Station for certain alchemical reagents. | **Alchemy Laboratory · 300.** Station for flasks and recipes that require a lab. | [Fermenter, Rath'mael in Ruins of Lordaeron](https://db.icy-veins.com/wow-forever/items/273085) · [Laboratory, Ras Frostwhisper in Scholomance](https://db.icy-veins.com/wow-forever/items/273112) |
| Blacksmithing | **Sharpening Wheel · 20.** Strength. Conflicts with Strength of Earth Totem. | **Anvil · 140.** Blacksmithing workstation for ordinary anvil recipes. | **Master Forge · 300.** Workstation for high-tier forge recipes. | [Anvil, Gilnid in Deadmines](https://db.icy-veins.com/wow-forever/items/273086) · [Master Forge, Golem Lord Argelmach in Blackrock Depths](https://db.icy-veins.com/wow-forever/items/273113) |
| Enchanting | **Enchanted Lute · 20.** Armour, stats and resistance. Conflicts with Mark of the Wild. | **Arcane Salvager · 140.** More efficient disenchanting. The Camping guide gives Enchanting 225 for the disenchanting benefit. | **Arcane Forge · 300.** Station for recipes that require an Arcane Forge. | [Salvager, Shade of the Archmage in City of Dalaran or Charlga Razorflank in Razorfen Kraul](https://db.icy-veins.com/wow-forever/items/273103) · [Forge, Nanaya in Shaper's Terrace](https://db.icy-veins.com/wow-forever/items/273116) |
| Engineering | **Reagent Bot · 20.** Reagent vendor. | **Repair Bot · 140.** Vendor and repairs. | **Anarchist's Workbench · 300.** Engineering workstation alongside the vendor utility. | [Repair Bot, Sneed in Deadmines](https://db.icy-veins.com/wow-forever/items/273092) · [Workbench, Ezra Grimm in living Stratholme](https://db.icy-veins.com/wow-forever/items/273117) |
| Herbalism | **Incense Candle · 20.** Intellect. Conflicts with Arcane Intellect. | **Greenhouse · 140.** Grow herbs from seeds. | **Seed Hybridizer · 300.** Multiply or combine seeds into rarer tiers. | [Greenhouse, Shadetooth in Excavation Site: Wetlands](https://db.icy-veins.com/wow-forever/items/273106) · [Hybridizer, Tendris Warpwood in Dire Maul East](https://db.icy-veins.com/wow-forever/items/273120) |
| Leatherworking | **Camp Tent · 20.** Builds rested XP equal to 5% of a level, once per hour in the Camping guide. | **Tanning Rack · 125 on the item.** Process reagents and craft gear that needs a rack. Both guides say 140. Verify the 125 placement threshold live. | **Sewing Machine · 300.** Workstation for advanced Leatherworking patterns. | [Rack, Razorclaw the Butcher in Shadowfang Keep](https://db.icy-veins.com/wow-forever/items/273096) · [Machine, Vectus in Scholomance](https://db.icy-veins.com/wow-forever/items/273121) |
| Mining | **Lodestone · 20.** Melee attack power. Conflicts with Blessing of Might. | **Rock Garden · 140.** Grows a common mining node over time. | **Molten Foundry · 300.** Advanced smelting station for recipes such as Heavy Thorium. | [Garden, Relic Guardian in Excavation Site: Wetlands](https://db.icy-veins.com/wow-forever/items/273097) · [Foundry, Ambassador Flamelash in Blackrock Depths](https://db.icy-veins.com/wow-forever/items/273122) |
| Skinning | **Camp Chair · 20.** Spell and attack critical strike chance. Conflicts with Moonkin Aura. | **Field Guide · 140.** Grants Track Beasts for one hour after reading. | **Trapper's Workbench · 300.** Provides a trap. The profession guide describes a skinnable beast and the Camping guide describes a Brittle Trap root for ten seconds. Verify whether both interactions are present. | [Field Guide, Lady Anacondra in Wailing Caverns](https://db.icy-veins.com/wow-forever/items/273098) · [Workbench, The Beast in Upper Blackrock Spire or Houndmaster Loksey in Scarlet Library](https://db.icy-veins.com/wow-forever/items/273109) |
| Tailoring | **Faction Banner · 20.** Spirit for faction members. Conflicts with Divine Spirit. | **Spinning Wheel · 140.** Workstation for reagents and some patterns. | **Loom · 300.** Workstation for advanced weaving patterns. | [Wheel, Unstable Sentinel in City of Dalaran](https://db.icy-veins.com/wow-forever/items/273099) · [Loom, Baroness Anastari in undead Stratholme](https://db.icy-veins.com/wow-forever/items/273124) |
| Cooking | **Campfire · 1.** Base site and a cooking fire. Larger fires use their own recipes and thresholds above. | **Cookie's Feast · 140.** Food with a stamina benefit. | **Iron Oven · 300.** Station for advanced recipes. Another cook can use a placed oven if they meet the dish requirements. | [Feast, Cookie in Deadmines](https://db.icy-veins.com/wow-forever/items/273102) · [Oven, Quartermaster Zigris in Lower Blackrock Spire](https://db.icy-veins.com/wow-forever/items/273115) |
| First Aid | **First Aid Kit · 20.** Stamina. Conflicts with Power Word: Fortitude. | **Toxin Study · 140.** Provides healing potions and anti-venom. | **Plague Doctor's Laboratory · 300.** Provides healing potions and poultices. | [Study, Commander Springvale in Shadowfang Keep](https://db.icy-veins.com/wow-forever/items/273105) · [Laboratory, Doctor Theolen Krastinov in Scholomance](https://db.icy-veins.com/wow-forever/items/273118) |
| Fishing | **Fish Bowl · 20.** Stats. Conflicts with Blessing of Kings. | **Fishing Rack · 140.** Lures and access to uncommon catches. | **Fishing Hut · 300.** More lures and access to rare catches. | [Rack, Gelihast in Blackfathom Deeps](https://db.icy-veins.com/wow-forever/items/273141) · [Hut, Jammal'an the Prophet in Sunken Temple](https://db.icy-veins.com/wow-forever/items/273119) |

## Viperium development handoff

### Rank spell IDs

The rank list uses the learned spells. Some trainer, book and quest records use a separate spell to teach the rank. Keep the teaching event and the resulting rank distinct when collecting evidence. [Forever spell database][database].

| Profession | Apprentice | Journeyman | Expert | Artisan |
|---|---:|---:|---:|---:|
| Alchemy | 2259 | 3101 | 3464 | 11611 |
| Blacksmithing | 2018 | 3100 | 3538 | 9785 |
| Enchanting | 7411 | 7412 | 7413 | 13920 |
| Engineering | 4036 | 4037 | 4038 | 12656 |
| Herbalism | 2366 | 2368 | 3570 | 11993 |
| Leatherworking | 2108 | 3104 | 3811 | 10662 |
| Mining | 2575 | 2576 | 3564 | 10248 |
| Skinning | 8613 | 8617 | 8618 | 10768 |
| Tailoring | 3908 | 3909 | 3910 | 12180 |
| Cooking | 2550 | 3102 | 3413 | 18260 |
| First Aid | 3273 | 3274 | 7924 | 10846 |
| Fishing | 7620 | 7731 | 7732 | 18248 |

### Data to capture

| Entity | Data to keep | How it helps the addon |
|---|---|---|
| Profession rank | SkillLine ID, rank spell, cap, base skill, minimum level and unlock type. Keep alternate or missing gates explicit. | Recommend the next useful rank and leave the current skill cap visible. Show the closest accessible trainer, book or quest, with a named map action. |
| Trainer and vendor | NPC ID, faction or neutral, map ID and pin, ranks taught, vendor items, applicable quest, source date and live verification. Flag instance NPCs and fixed-position versus phased pins. | Rank trainers by access and distance. Keep book vendors, recipe vendors and specialization mentors distinct. Ignore spoofed evidence from unsupported client APIs. |
| Crafting recipe | Recipe spell and output item, skill to learn, skill to use, independent proficiency bands, ownership, bind and use restrictions, raw materials, source and workstation. | Pick a low-cost orange or yellow route from what the player actually knows. Offer substitutions based on stock and price when observed. Save craftable supply kits for relevant quests. |
| Specialization | Specialization spell, profession, parent branch, exclusive set, prerequisite level and skill, quest alternatives, turn-ins and exact pattern restrictions. | Prevent invalid suggestions for other branches. Explain why a confirmed artisan can or cannot make a specific recipe. Keep the respecialization action under player control. |
| Gathering source | Node or creature ID, zones, minimum effective skill, resource family, uses and yield confidence. Keep fishing skill-ups, target catches and contest rules separate. | Recommend routes and zones for the player's level and actual skill. A temporary boost can allow a node while leaving the trainer path unchanged. |
| Camp feature | Blueprint, taught spell, produced kit, placement and use requirements, fire slot use, craft station, base buff, duplicate buff family, cooldown and drop NPCs. Separate effects, owned recipes and observed public camp features. | Suggest a dungeon blueprint run or an artisan who can place the required workstation. When two sources conflict, show the user's actual recipe or item tooltip first. |
| Observation | Game project, client build, timestamp, source type and scope. Store numeric evidence and resolve localized labels in the client. | Give advice that can be traced and updated. Keep private ranks or inventory reads in their existing profile scopes and let the game confirm what the character is allowed to do. |

For the first import, prioritize rank and location rows with a Forever NPC training listing, and the three secondary rank quests. Next use the specializations and verified blueprints to connect crafting, item tooltips and activity suggestions. The live checks most likely to change the data are Annora's training, the Expert Cookbook level gate, early gathering introductions, the two disputed placement thresholds, and blueprint alternatives from the database. [Viperium's Forever API notes](FOREVER-API.md) · [Release sampling procedure](TESTER.md).

[database]: https://db.icy-veins.com/wow-forever/
[forever]: https://www.icy-veins.com/wow-forever/professions-overview
[camping]: https://www.icy-veins.com/wow-forever/camping
[alchemy]: https://www.icy-veins.com/wow-forever/alchemy
[blacksmithing]: https://www.icy-veins.com/wow-forever/blacksmithing
[enchanting]: https://www.icy-veins.com/wow-forever/enchanting
[engineering]: https://www.icy-veins.com/wow-forever/engineering
[herbalism]: https://www.icy-veins.com/wow-forever/herbalism
[leatherworking]: https://www.icy-veins.com/wow-forever/leatherworking
[mining]: https://www.icy-veins.com/wow-forever/mining
[skinning]: https://www.icy-veins.com/wow-forever/skinning
[tailoring]: https://www.icy-veins.com/wow-forever/tailoring
[cooking]: https://www.icy-veins.com/wow-forever/cooking
[first-aid]: https://www.icy-veins.com/wow-forever/first-aid
[fishing]: https://www.icy-veins.com/wow-forever/fishing
[classic-alchemy]: https://www.wow-professions.com/classic/alchemy-leveling-guide-classic-wow
[classic-blacksmithing]: https://www.wow-professions.com/classic/blacksmithing-leveling-guide-classic-wow
[classic-enchanting]: https://www.wow-professions.com/classic/enchanting-leveling-guide-classic-wow
[classic-engineering]: https://www.wow-professions.com/classic/engineering-leveling-guide-classic-wow
[classic-herbalism]: https://www.wow-professions.com/classic/herbalism-leveling-guide-classic-wow
[classic-leatherworking]: https://www.wow-professions.com/classic/leatherworking-leveling-guide-classic-wow
[classic-mining]: https://www.wow-professions.com/classic/mining-leveling-guide-classic-wow
[classic-skinning]: https://www.wow-professions.com/classic/skinning-leveling-guide-classic-wow
[classic-tailoring]: https://www.wow-professions.com/classic/tailoring-leveling-guide-classic-wow
[classic-cooking]: https://www.wow-professions.com/classic/cooking-leveling-guide-classic-wow
[classic-fishing]: https://www.wow-professions.com/classic/fishing-leveling-guide-classic-wow
[armorsmith-ref]: https://www.wow-professions.com/classic/armorsmith-specialization-wow-classic
[weaponsmith-ref]: https://www.wow-professions.com/classic/weaponsmith-specialization-wow-classic
[engineering-spec]: https://www.wow-professions.com/classic/gnomish-and-goblin-engineering-specialization-guide-wow-classic
[questiedb]: https://www.curseforge.com/wow/addons/questiedb/files/9979998

## Shared farming/navigation providers (2026-12-08)

The standalone Professioni page and its material/farming catalogue must operate without World of Tools. When the companion is active on the current character, reuse verified public integration interfaces where useful or complement its visible functionality; otherwise provide original standalone navigation, material-source and farming guidance for the approved capability set. No competing pins or trackers, no forced load, no copying restricted maps or route data. Use a shared material/quest source model with native checks and provenance; missing coordinates, yield or drop evidence remain unknown. Test both modes and their transitions, including absent/disabled companion and per-capability fallback.
