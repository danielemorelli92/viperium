# Viperium — reference research checklist

The data files named here without a folder are in `ViperiumDB/`.

These are candidate sources, not verified API contracts. Earlier conversation identified possible Forever branches; availability, exact names, licensing and current build must be rechecked by Codex. Prefer actual client-generated API docs and UI source to generic guides. Record URL, commit/build, accessed date, API signature, event semantics, test results and fallback. Do not vendor the reference addons.

## API sources
- https://github.com/reckhou/WoWBlzCode
- https://github.com/Ketho/BlizzardInterfaceResources
- https://github.com/Gethe/wow-ui-source
- https://warcraft.wiki.gg/wiki/World_of_Warcraft_API (generic reference, verify Forever)
- Blizzard addon policy: https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534 (verify applicable latest terms)
- Client probe: `/run print(GetBuildInfo())`; verify actual TOC Interface field and client branch. If supported, export interface code with native client tooling; do not assume a specific command exists.

## Reference addons for agent to study
| Reference | What to learn |
|---|---|
| https://www.curseforge.com/wow/addons/guildtool | distributed sync, recipe discovery, orders, events, fishing |
| https://www.curseforge.com/wow/addons/guild-muster | permissions, roster, distributed organization; proprietary code must not be copied |
| [AtlasLoot](https://github.com/snowflame0/AtlasLootClassic_MoP) | dungeon loot organisation: bosses, class filter, search, two columns; GPL-2, code must not be copied |
| [DungeonSmart](https://github.com/yellmourn/DungeonSmart) | dungeon journal for Forever: encounter order, class and slot filters; GPL-3, code must not be copied |
| Pawn | item scoring and comparison, weights |
| Altoholic | account-wide snapshot and cache patterns |
| Postal | mail event semantics and attachment tracking |
| TradeSkillMaster | recipe/material indexing |
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) 341 | auction prices through its public `Auctionator.API.v1` functions only; All Rights Reserved, the rest of its code is not a reference |
| [World of Tools](https://www.curseforge.com/wow/addons/world-of-tools/files/10632099) 1.3.9 (SHA-256 `3c2f4da26bafeb4854df46e1198f30166465e3ab718ced2ebad3a890edc2648e`) | compatibility only: prices, map, arrow and quest details; All Rights Reserved, no code copied |
| [OneForAll - Forever](https://www.curseforge.com/wow/addons/oneforall-forever) | Equipment evaluation, staged recipe sync, and scoped performance measurement |
| GuildOS / TOGTools | candidate references if available and relevant; verify actual functionality |

## Feral equipment scoring

World of Tools 1.2.8 for Forever uses distinct Bear and Cat scales in its equipment module and uses native combat rating conversions. Reviewed the All Rights Reserved package on 2026-12-06. Viperium uses its own weights and implementation. Forever class guides document the contribution of weapon DPS in forms. The Forever talent lists provide the Feral definition spell IDs and the effect of Natural Reaction. [World of Tools 1.2.8](https://www.curseforge.com/wow/addons/world-of-tools/files/10074397) · [Bear stat priority](https://www.wowhead.com/forever/guide/classes/druid/feral/stat-priority-pve-tank) · [Cat stat priority](https://www.wowhead.com/forever/guide/classes/druid/feral/stat-priority-pve-dps) · [Feral talents](https://www.wowhead.com/forever/spells/talents/druid/feral-combat) · [Forever Druid talent descriptions](https://wowforevertalents.com/druid/).

## Retribution equipment scoring

The Forever guide describes the contributions of weapon DPS, weapon damage per swing, Strength, offensive ratings and Holy spell damage. Its published numeric weights assume raid conditions. The 2.11.1 planning weights are original estimates for general gear decisions. The Forever talent data and guides identify the relevant spells and distinguish weapon-speed preferences for Seal of Command and Shockadin builds. The reviewed World of Tools 1.2.8 equipment module builds a melee scale with separate weapon and hybrid stat contributions. Viperium uses its own implementation and has no runtime dependency on it. [Forever stat priority](https://www.wowhead.com/forever/guide/classes/paladin/retribution/stat-priority-pve-dps) · [Forever leveling](https://www.wowhead.com/forever/guide/classes/paladin/retribution/dps-leveling-tips) · [Paladin talents](https://wowforevertalents.com/paladin/) · [World of Tools 1.2.8](https://www.curseforge.com/wow/addons/world-of-tools/files/10074397).

## Standalone dungeon loot pilot

The 2.3 catalogue includes numeric area, creature and item identifiers from the intersection of AtlasLoot Forever 1.6.0 and the named creature drops on the matching Wowhead Forever zone pages, reviewed 2026-12-05. It covers 27 pieces from nine creature sources in Wailing Caverns and 24 from nine in The Drowned City. Only matched weapons and armor from the selected boss and rare encounters were included. The addon package carries original lookup code and the selected identifiers. The source archive includes a GPLv2 license for AtlasLoot and stays outside the repository. [AtlasLoot Forever 1.6.0](https://www.curseforge.com/wow/addons/atlasloot-forever/files/10047796) · [Wailing Caverns](https://www.wowhead.com/forever/zone=718/wailing-caverns) · [The Drowned City](https://www.wowhead.com/forever/zone=16550/the-drowned-city).

Viperium reads item names, statistics and usability from the client. The pilot has no runtime addon dependency or drop-rate table. Missing boss or zone drop entries should be treated as outside the curated catalogue. Before extending the catalogue, retain the source version and cross-check each selected creature and item against Forever data.

## 2.9 standalone dungeon quests and loot

The pilot contains 29 reviewed quest records and 69 boss-item associations across Wailing Caverns, The Drowned City and the four Scarlet Monastery wings. Scarlet entries cover selected bosses in each wing. Quest records include selected preparation steps in addition to dungeon objectives, including separate paths for Horde and Alliance where applicable. Review completed on 2026-12-06 using the 1.60.1 source line. Native client verification on the installed build is tracked separately. [Catalogue input](catalogues/dungeons.json) · [Client checks](TESTING.md#29-standalone-dungeon-pilot).

Quest titles, rewards, minimum levels and chain nodes were checked against individual entries in Icy Veins' Forever database. Pickup maps, wing assignments, additional faction restrictions and prerequisite order were cross-checked against Wowhead's Forever dungeon quest guide and linked quest givers. Where the guide has a more restrictive reported threshold, such as level 15 for Leaders of the Fang, the pilot uses the conservative value. The pilot covers selected records with traceable pickup and requirement information. Race-specific candidates with unresolved restrictions and item-started quests are outside this dataset. Source names supply a fallback when a localized client quest title has yet to load. [Wowhead Forever dungeon quest guide](https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location) · [Leaders of the Fang](https://db.icy-veins.com/wow-forever/quests/914) · [The Saltseer Captain](https://db.icy-veins.com/wow-forever/quests/95791) · [Into The Scarlet Monastery](https://db.icy-veins.com/wow-forever/quests/1048).

Scarlet boss and item pairs are restricted to equipment rows present in AtlasLoot Forever 1.6.0 and in the matching Icy Veins Forever NPC drop lists. The earlier Wailing Caverns and Drowned City pairs retain their recorded provenance. QuestieDB's published Forever map crosswalk corroborates the Drowned City game map 2970 and the shared Scarlet Monastery game map 189. Viperium uses its own catalogue schema and generator. Rebuild with `python3 scripts/generate_dungeon_catalogue.py`. [AtlasLoot Forever 1.6.0](https://www.curseforge.com/wow/addons/atlasloot-forever/files/10047796) · [QuestieDB Forever v1.1.10](https://www.curseforge.com/wow/addons/questiedb/files/9979998) · [Scarlet Graveyard boss](https://db.icy-veins.com/wow-forever/npcs/3983) · [Scarlet Library boss](https://db.icy-veins.com/wow-forever/npcs/6487).

## Standalone physical recipe catalogue

The 2.4 build includes 1,701 item IDs from the Forever physical recipe lists reviewed 2026-12-05, grouped by the nine categories with dedicated lists. The import retains entries marked unchanged, updated or new in the Forever data and orders each group by published minimum skill, then item ID. The addon reads names, actual requirements, binding, taught spells and learning status from the game. It requires the native recipe and its profession to agree before displaying an entry. The catalogue covers physical items and can lag later additions. [Wowhead Forever recipes](https://www.wowhead.com/forever/items/recipes) · [Example source list](https://www.wowhead.com/forever/items/recipes/leatherworking).

## Viperium interface artwork

The icons are original vector shapes written in `scripts/generate_interface_icons.py`, with no external image as input: `InterfaceIcons.tga` holds them white, tinted in game; for `SectionIcons.tga` and the app ChatGPT (OpenAI) painted them for the owner over our drawings. The four scenes of the app are its paintings too, from our descriptions and our earlier modelled scenes. The generated Drowned City illustration of 2.5 was removed in 3.0.4. The wide pictures (section banners `Banner*.tga`, covers of the 37 instances `Cover*.tga`, of the 22 reputations `Rep*.tga`, of the professions `Prof*.tga` and of the events `Event*.tga`) are illustrations that ChatGPT (OpenAI) painted for the owner from descriptions written here, listed in `scripts/pictures/painted.py`; a scene that we had modelled in Blender, with no external image, model or texture as input, was the guide for the composition, and no picture of the game or of others was given to it. The stone of the other plans (`GuideFloor.tga`), modelled in Blender, and the arrow (`Pointer.tga`) are made each by the script of its name; the window's scale pattern (`Scales.tga`) comes from geometric shapes. The maps in `scripts/pictures/painted_maps.py` were painted in the same way over our plans. Pictures and maps ship as power-of-two BLP textures, icons and patterns as uncompressed TGA.

Since 3.0.4 the dungeon covers, Home tiles and zone pictures (`Viperium/Art.lua`) only name textures that the game client already holds: Encounter Journal art from `EJ_GetInstanceInfo`, the client's LFG, Encounter Journal and loading screen paths, zone map tiles from `C_Map.GetMapArtLayerTextures`, `Interface\Icons` icons and the class emblems of the character creation screen. No image file is added to the repository or the package, so nothing from Blizzard is redistributed; the client draws its own files. A path the client lacks falls back to the next candidate, then to the zone map, then to an original glyph.

## Capability matrix to create in milestone 0.1
Roster and guild identity (GetGuildInfo, C_GuildInfo, roster API, last online); GUID, talents (C_Traits or other), professions (C_TradeSkillUI or other), learned recipe IDs, recipe item ↔ spell ↔ output mapping and prerequisites; inventory/equip, bank cache, item stats/effects; chat transport and prefix, sender, channel/limits, throttle; server time; quest log/completion; trade success/cancel and partner/slots; mail send success, attachments, sender, subject, retrieval/returns; crafting/loot provenance, fishing, gathering, kill, duel, zone; group and protected invite APIs; RequestTimePlayed/TIME_PLAYED_MSG; addon UI/minimap and combat lockdown. These identifiers are hypotheses, not confirmed Forever signatures. Verify partial data, async loading, offline semantics, restrictions and localization.

## Libraries to evaluate
AceComm, ChatThrottleLib, LibSerialize, LibDeflate, AceDB, LibDataBroker, LibDBIcon, SHA-256 implementation. Prefer minimal, compatible dependencies; record source, version, license and notices. No unnecessary backend, network client, or runtime framework.

## Distribution and tooling
- https://support.curseforge.com/ (verify unlisted WoW projects, moderation, direct install and auto-update)
- https://authors.curseforge.com/
- https://docs.github.com/
- https://developers.openai.com/learn/codex
- https://luals.github.io/ ; https://github.com/JohnnyMorganz/StyLua ; https://github.com/lunarmodules/luacheck

Milestone 0.1 findings and the pinned source revisions are recorded in the [Forever capability matrix](docs/FOREVER-API.md).
The [profile and delivery research](docs/FOREVER-RESEARCH.md) includes GuildTool's recipe reads, the Forever package of TradeSkillMaster, and Postal's inbox handling. The [release guide](RELEASE.md#unlisted-app-distribution-check) records the CurseForge findings.
The [Horde profession research](docs/FOREVER-PROFESSIONS.md) records leveling routes, trainer ranks, specializations, and camping unlocks for the Forever client. The [trade hub guide](docs/FOREVER-COMMERCE.md) records Durotar Supply and Logistics progression and its profession vendor inventory.

Include OneForAll - Forever in the next joint comparison of reference addons. Smoergi's `OneForAll-6.7.1.zip` targets Interface 16001, and its manifest declares GPL-3.0-or-later. [Reference file](https://www.curseforge.com/wow/addons/oneforall-forever/files/9955533).

## 2.12 Class quests and trainer prices

The standalone class index records 743 non-placeholder quest IDs from the nine public Forever class categories. It recognizes native journal quests and offers by class even without another addon installed. The reviewed quest table adds 101 entries with NPC or object pickup facts, item and spell IDs, and outstanding steps where independently readable. The offer list applies level, faction, race, mandatory and alternative prerequisites, active requirements and mutually exclusive quests. Unsupported eligibility conditions leave the entry for native journal or map discovery. Gear and bag choices go through the player's current upgrade model. This is a reviewed subset of the full Forever reward catalogue. [Forever class categories](https://db.icy-veins.com/wow-forever/quests/categories/) · [Druid cat form chain](https://db.icy-veins.com/wow-forever/quests/98340) · [Warrior defensive abilities](https://db.icy-veins.com/wow-forever/quests/1498) · [Poor Old Blanchy](https://db.icy-veins.com/wow-forever/quests/151) · [Big Game Hunter alternatives](https://db.icy-veins.com/wow-forever/quests/208) · [QuestieDB Forever v1.1.10 cross-check for numeric races and prerequisites](https://www.curseforge.com/wow/addons/questiedb/files/9979998).

The training baseline groups 1,277 spell or rank offers confirmed at the same level and base price by a pair of public Forever trainers per class. It records the two NPC IDs for each class in [trainer_spells.json](catalogues/trainer_spells.json). The baseline is intentionally limited to spells common to both sources. Special, faction-specific and variant training are better represented by a native visit. Trainer sources may include ranks with prerequisites and read base prices before discounts. Only prices and availability read from the open native trainer enter the observed purchase total. The original implementation ships its own compact facts rather than another addon's source, assets or runtime. Generate both tables with `python3 scripts/generate_quest_catalogue.py` and `python3 scripts/generate_training_catalogue.py`. [Bink's published mage list](https://db.icy-veins.com/wow-forever/npcs/5144) · [Alodan's published paladin list](https://db.icy-veins.com/wow-forever/npcs/246344).

### Class coverage check (2026-12-24)

Every class a Horde member can have was checked for weapons, trainer offers and class quests. Added from db.icy-veins.com: quests 27, 1472, 1507, 1516, 1519, 1528, 1718, 1719, 1801, 5652, 5658, 5679, 5680 and 94427, and the Rogue spell Blind (NPCs 3327, 918, 4606, 6018). That site lists no races for 1472, 1507, 1516 and 1519: they are inferred from the starting zone and from Classic. Rogue one-hand axes and Druid polearms: weapon trainer pages of RankedBoost and conquestcapped.com, and the Warcraft Tavern Forever class guide. Item weights: [specialization weights](docs/research/gear/scoring/specialization-weights.md).

Rogue poisons are not in the training estimate: they are read only at the trainer. The Shaman quest for the air totem is not recommended to races other than Skyborne, because its other versions could not be read.

## Outdoor quest index

The index ships 1,307 quests in 30 zones: the 1,172 of the pinned reference below, some of them also in the reviewed rows, 66 reviewed rows, 49 rows of 2026-12-24 (last paragraph of this section), and 128 rows of 2026-12-23 for Riverglades (2548), Shen'dralas (2652) and Mount Hyjal (2482), read from the public repository of [QuestieDB](https://github.com/Questie/QuestieDB) with the same rules (unambiguous outdoor pickup, open to the Horde; no repeatable, class, profession or reputation gate). Quests whose giver has no published position are left out.

The pinned reference is QuestieDB 1.1.20 for Forever ([file 10761960](https://www.curseforge.com/wow/addons/questiedb/files/10761960), SHA-256 `15d69c0aef1ce843097877adbce349ad6cdcd91543ce39e9495a065a02c368e1`), read on 2027-01-01, with 1,172 candidate quests. Against 1.1.17 (2026-12-26) it adds the place of the objectives and the prerequisites of Mount Hyjal, and drops the quests that ask for Cooking, a reputation or a dungeon. It says no side for three givers of Mount Hyjal (244512, 265788, 267121): the importer keeps the one of 1.1.17. Left out by hand: 96383 (reward of another game mode), 96919 (a contest between players of one week) and quests marked NYI. Quests whose text says "no longer available within the game" (36 rows left from Season of Discovery) are dropped. The importer takes numeric quest IDs, levels, race and prerequisite facts, and AreaID-to-UI-map relationships from the pinned Forever reference. It keeps entries with an unambiguous outdoor NPC pickup, rejects repeating, raid, profession-gated and other unsupported starts, and assigns an objective zone only when the supported objective locations agree. The runtime index stores derived game facts with no QuestieDB code, assets, quest text or runtime dependency. The upstream archive has mixed licensing and stays external.

The 49 rows of 2026-12-24 come from QuestieDB at commit 3bd0486, over all 30 zones. They are quests the pinned import skipped because an objective needs a special item, or because the quest starts at a poster or an object. Still left out by rule: quests that start in a capital, from an item or in more than one zone; raid, profession, reputation, holiday and repeatable quests; the chapters of The Green Hills of Stranglethorn; and rows with IDs of the 80,000 range, which may be leftovers of another game mode.

Rebuild the Lua table from the checked-in snapshot with `python3 scripts/generate_zone_quest_catalogue.py`. Use `--reference PATH_TO_ARCHIVE` to refresh the snapshot from the pinned Forever reference. Native journal and map evidence is preferred in the counts. Archive-only candidates pass the character's level, race, completion, prerequisite and exclusion checks, and remain labeled as candidates because live conditions can change. Mission titles use the client's locale when the game exposes them.

## 2.14 Forever dungeon loot

The expanded catalogue contains 1,593 distinct item IDs across 34 dungeon and wing entries. AtlasLoot Forever 1.6.0 identifies encounter groupings and supplies comparison candidates, especially for shared Scarlet Monastery, Blackrock Spire and Dire Maul zone listings. The public Wowhead Forever zone lists provide item sources, including general dungeon drops. Named AtlasLoot candidates missing from the zone listing require a matching Icy Veins Forever NPC drop record. The selected Forever container records cover the Scarlet Key, Gordok Tribute, Knot Thimblejack's Cache, and several Blackrock Depths and Stratholme chests. The imported facts omit unconfirmed, unidentified, raid and expressly seasonal AtlasLoot encounters. The catalogue retains loot containers and general drops separately from named NPCs. Some shared areas, including Stratholme, use a combined catalogue. Archived addon code, art and localization stay outside the package. [AtlasLoot Forever 1.6.0](https://www.curseforge.com/wow/addons/atlasloot-forever/files/10047796) · [Forever dungeon zones](https://www.wowhead.com/forever/zones/dungeons) · [Razorfen Downs](https://www.wowhead.com/forever/zone=722/razorfen-downs) · [Gordok Tribute](https://db.icy-veins.com/wow-forever/objects/179564) · [Hall of Thanes](https://www.wowhead.com/forever/zone=16919).

The addon reads names, icons, stats and tooltips from the client. The complete catalogue for an activity is browsable. Comparison scans use the deduplicated equipment candidates. New and changed sources can be added in `catalogues/dungeons.json` and validated with `python3 scripts/generate_dungeon_catalogue.py --check` after rebuilding.

## 2.14.1 Dungeon journal sources and quests

The bundled journal labels 332 encounter sources and eight loot containers. Named encounters and their item lists follow the 2.14 source policy. Names come from the matching public Forever zone and NPC/object records with QuestieDB as a cross-check. General drops remain separate from named encounters and containers, and an item can have more than one source. [AtlasLoot Forever 1.6.0](https://www.curseforge.com/wow/addons/atlasloot-forever/files/10047796) · [Razorfen Downs](https://www.wowhead.com/forever/zone=722/razorfen-downs) · [Glutton](https://db.icy-veins.com/wow-forever/npcs/8567) · [Gordok Tribute](https://db.icy-veins.com/wow-forever/objects/179564).

Of the 506 quest records, 309 have objectives assigned to a dungeon and 197 are preparation steps. The 186 rows added on 2026-12-26, with Hyjal Summit, Barrow Deeps, Onyxia's Lair and Shaper's Terrace among them, come from the dungeon quest lists of [OneForAll Forever](https://www.curseforge.com/wow/addons/oneforall-forever) 6.21.0 (GPL-3, SHA-256 `ae2313f7281da197e80376b4a81052afe6b9592b4b31ad098fc3270c7f75189d`), whose author checked them on Wowhead, with the givers, levels and prerequisites of QuestieDB 1.1.17. Left out: repeatable hand-ins, quests of raids not open yet and follow-ups done elsewhere. Wowhead's Forever dungeon zone lists define the quest candidates. QuestieDB 1.1.10 supplies pickup and objective locations, dependencies, and eligibility facts. Objective placement requires a matching creature, object, trigger or item source. Shared-zone wings use the corresponding source wherever the evidence distinguishes the wing. Preparation follows explicit prerequisites, up to three steps beyond the zone listing. The catalogue retains faction, class, race and level constraints where recorded. Ambiguous assignments, unresolved dynamic gates and a number of item-started quests remain outside the static recommendations. The game journal can still identify active dungeon objectives through the native map when no reviewed assignment is available. [QuestieDB Forever 1.1.10](https://www.curseforge.com/wow/addons/questiedb/files/9979998) · [Forever dungeon quests](https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location) · [Bring the End](https://db.icy-veins.com/wow-forever/quests/3341).

### Prequests outside the dungeons (2026-12-26)

`catalogues/dungeon_quest_steps.json` holds the 107 prerequisites that no dungeon row had, back to the first quest of each chain, with giver, zone, level, class, race and profession. They come from QuestieDB 1.1.17 for Forever ([file 10609295](https://www.curseforge.com/wow/addons/questiedb/files/10609295), SHA-256 `11b8cd23ad23a5438d7ca76171e652245ee7e0f9f8b7f0e2f42ab22ae229dcf5`), read on 2026-12-26. The same archive gives `within`, the dungeon where a quest is given when its giver, object or item is found nowhere else, and the prerequisites of Anthion's Parting Words (9015) and Blackmaw Counter-Offensive (87346). Some rows may be Classic data not checked for Forever. Read them again with `python3 scripts/generate_dungeon_catalogue.py --reference PATH_TO_ARCHIVE`. No ID was checked in game.

## Boss portraits and levels (2026-12-23)

`bossPortraits` holds a creature display ID for each of the 322 encounters (332 sources) and `bossLevels` a level for 339 sources. Both are numeric facts. The display IDs were compared across DungeonJournal 1.6.5, OneForAll Forever, DungeonsForever and AtlasLoot Forever 1.7.7; where they disagree the value shared by most was taken, and Grubbis (144378) and Balnazzar (10691) were chosen by hand. Levels come from QuestieDB with its Forever corrections. Those of the dungeons new in Forever come from the level table of [OneForAll Forever](https://www.curseforge.com/wow/addons/oneforall-forever), whose authors call part of it unverified: seven were compared with [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Slavecrusher_Grox) (Slavecrusher Grox, Bossman Toof, Overseer Wrex, Blazeroar, Varrox Bleakhoof, Min'loth, Witherfang) and all agree; Kroog agrees with wowcensus.io; King Op is from talentsforever.com. Sabella No-Eyes, Mopes and the bosses of Hyjal Summit and Barrow Deeps have no published level and stay without one. No portrait picture ships with the addon: the client draws it. No ID was checked in game.

## Dungeon strategy guide (2026-12-23)

Read on 2026-12-23 for `DungeonGuideLow`, `Mid`, `High` and the raids. Only facts were taken: routes, boss mechanics, spell and NPC IDs. Every text is written for Viperium in Italian; no sentence, picture or data file of the guides was copied. The drawings and glyphs (`GuideTokens.tga`, `GuideFloor.tga`) are original.

- [Wowhead, Forever dungeon guides](https://www.wowhead.com/forever/guides/dungeons): most dungeons, with the spell IDs.
- [Icy Veins, Forever dungeons](https://www.icy-veins.com/wow-forever/dungeons-overview) and [Warcraft Tavern, Forever dungeons](https://www.warcrafttavern.com/forever/guides/dungeons/): Razorfen Kraul, The Drowned City, Excavation Site, Dire Maul West and Sunken Temple, mostly without spell IDs.
- Raids: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/raids/), [Icy Veins](https://www.icy-veins.com/wow-forever/raid-guides-for-wow-forever), [Method](https://www.method.gg/wow-forever/raids). The Hyjal Summit IDs come from the ability tables of OneForAll Forever and DungeonSmart. Those of the last four bosses of Barrow Deeps, and of Lunar Mark and Astral Influence, were read on 2026-12-24 from the Wowhead links of [Conquest Capped](https://conquestcapped.com/guides/wow-forever/dellynar-songwood/).
- The rare and summoned bosses added on 2026-12-23: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/dungeons/), talentsforever.com, forg.gg and wowforeverprogress.com, with DungeonSmart for the spell IDs. Some IDs of forg.gg come from Classic data.

- Complete guides of Sunken Temple and Onyxia's Lair, read again on 2026-12-25 (`GuideSunkenTemple`, `GuideOnyxiasLair`): Icy Veins, Warcraft Tavern (its Sunken Temple page is itself based on Classic), wow.gg, Wowhead Classic, Wowpedia, Almar's Guides and ssegold for the temple; Method, Warcraft Tavern, theclick.gg and wiki.gg for Onyxia. The maps are schemes drawn for Viperium from the described way, not from a map. The order of the six defenders is certain, their compass points are not; whether Onyxia can be taunted differs between sources.
- Complete guides of the raids, read on 2026-12-25 (`GuideBarrowDeeps`, `GuideHyjalSummit`): the boss pages of [Method](https://www.method.gg/wow-forever/raids), the overviews of [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/raids/) and Icy Veins, and Warcraft Tavern for Khalith. The sources disagree on whether Del'lynar Songwood is behind the Brooch of the Wardens: the guide follows Warcraft Tavern. The maps were redrawn on 2026-12-26 (below).
- Maps and steps of Blackrock Depths, Lower and Upper Blackrock Spire, Dire Maul, Scholomance, Stratholme and Maraudon, read on 2026-12-25: the pages of [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/dungeons/). Its Maraudon page is based on Classic.

Second reading, 2026-12-26, with the certainty of each group. Numbers and places were taken as facts; no text, code or picture was copied.

- Packages read (SHA-256): [Aegis Forever Instance Journal](https://www.curseforge.com/wow/addons/instance-journal) 0.44.40, file 10567256 (all rights reserved), `eb5216be337a07c38883c47ee15fd3ed6e93f9b5fb6ed5c321f38472a5979ddd`; [OneForAll - Forever](https://www.curseforge.com/wow/addons/oneforall-forever) 6.21.0, file 10573326 (GPL-3), `ae2313f7281da197e80376b4a81052afe6b9592b4b31ad098fc3270c7f75189d`; Dungeon Maps Forever 1.2.2, file 10560494 (GPL-3, raid points from Forever Dungeon Routes), `931743edfac5d90de9f9f8fdef01ff1bebc7e69d7ea64f01d88d9197534494f6`; Forever Raid Guide 0.10.0, file 10235612 (all rights reserved), `388305e637d0a294445190623024b24397fe64d292a30887e9c7ad2a2e56f159`; DFL Dungeon Journal 5.22.21, file 10108109 (all rights reserved, built on CMaNGOS Classic), `aa8fbd4d873cb80d052d3cda3aaff9f0453aa04f55a9fa0f716868d93c92c524`.
- Spell IDs of 38 boss abilities that had none (29 in Hyjal Summit, 7 in Barrow Deeps, Eruption of Onyxia, Healing Wave of Jammal'an): Aegis and OneForAll, matched by boss and name. High certainty, except Serrated Barb 1287976, which OneForAll calls Serpent Sting. No source has an ID for Rootbound Agony of Nythus and Spore-Scarred of Ancient of Decay.
- Icons of the creatures and events (field `icon` of a card): our choice among the icons of the client, not a datum of the game.
- Sunken Temple: Dreamscythe, Weaver, Morphaz and Hazzas are no longer `classic`. The [Icy Veins Forever guide](https://www.icy-veins.com/wow-forever/sunken-temple-guide) (2026-12-07) describes the same fight, and Aegis lists Acid Breath 12884 and Wing Flap 12882, checked by its author against the Forever client. High certainty. IDs corrected from Aegis: Acid Breath 12891 (Eranikus), Curse of Tongues 12889 (Avatar), Shadow Bolt 12471, Shadow Word: Pain 11639 and Curse of Weakness 12493 (Ogom).
- Blackfathom Deeps: Lorgus Jett (Lightning Bolt 12167, Lightning Shield 12550) from a run on Forever recorded by Aegis, high certainty. Baron Aquanis (Frostbolt 15043, Frost Nova 15531, called with the Fathom Stone) from Aegis, medium certainty.
- Gasher, Loro, Hukku, Zolo, Mijan and Zul'Lor of the Sunken Temple: abilities and timers from the creature table of ForeverDB (below), which starts from Classic; [Icy Veins Forever](https://www.icy-veins.com/wow-forever/sunken-temple-guide) and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-sunken-temple-guide/) confirm one simple trick each, Mijan's ward and Hukku's demons. Theldren: [magicgameworld](https://www.magicgameworld.com/?p=149526) confirms the encounter on Forever; his two abilities are those of Classic.
- Maps of Hyjal Summit and Barrow Deeps: places of bosses, stairs and doors from Aegis and Dungeon Maps Forever, names of the rooms from Aegis and the boss pages of [Conquest Capped](https://conquestcapped.com/guides/wow-forever/the-wild-king/). Medium certainty: their authors placed the points by hand. Viperium draws its own scheme: the sides are right, distances and passages are simplified, and The Wild King's floor is drawn beside the one of Nythus. The four pedestals of Gharalis, one of them with its pearl, are from the same sources.

Limits: seven entries are marked `classic` because their source is a guide of WoW Classic. Every encounter has an entry; cards that name an event, a creature or an ability without a published ID show a fitting icon of the client, chosen by us. The one-line role advice and the position drawing follow from the kind of encounter (its plan); they are Viperium's reading, not a quoted strategy. Nothing was checked in game.

## Loot journal and catalogue extension (2026-12-22)

Read from GitHub on 2026-12-22, outside the repository. Only behavior, numeric identifiers, English names, level ranges and encounter order were used; no code, descriptions, artwork or drop chances were imported.

| Addon | Source and commit | License |
|---|---|---|
| OneForAll Forever | smoergi/OneForAll_Forever 3c458af | GPL-3 |
| DungeonSmart | yellmourn/DungeonSmart 5c8655f | GPL-3 |
| AtlasLoot Classic, Forever port | snowflame0/AtlasLootClassic_MoP ecaa6bd, SonePjamith/AtlasLootOctoForever d708783 | GPL-2, none stated in the port |
| DungeonsForever 2.2.76 | ayuanbro/DungeonsForever 9137ae2 | none stated |
| QuestieDB (Forever data) | Questie/QuestieDB 5a68449 | GPL-3 |
| AtlasLoot Forever 1.7.7 | CurseForge package, 2026-12-21 | GPL-2 |
| DungeonJournal 1.6.5 (ExehnTV) | CurseForge package, 2026-10-19 | all rights reserved |
| Pawn | VgerMods/Pawn ce6062d | all rights reserved |
| Altoholic Forever | Thaoky/Altoholic_Forever 8739698 | none stated |

Catalogue policy: the catalogue describes WoW Forever, not Classic. Every source-item pair, including those of the earlier catalogue, was compared on 2026-12-22 with datasets that describe Forever: DungeonSmart (Wowhead Forever), OneForAll (foreverchanges and Wowhead Forever), DungeonJournal 1.6.5 (foreverchanges, wowforevertalents) and QuestieDB's Forever delta (`src/corrections/Forever`, taken from Wowhead Forever). `data/Forever/foreverItemDB.lua` in QuestieDB is identical to the Classic file and is not evidence for Forever, although the first pass of this extension counted it.

| Evidence for the 3,820 pairs | Pairs |
|---|---|
| Two or more Forever datasets name the same source | 2,669 |
| One Forever dataset names the same source | 929 |
| A Forever dataset has the item in the same dungeon, from another source or as a general drop | 175 |
| Only AtlasLoot Forever or DungeonsForever | 47 |

AtlasLoot Forever 1.7.7 is updated for Forever but built on the Classic tables, and DungeonsForever does not state its source, so neither counts as confirmation alone. DungeonJournal states that some assignments are inherited from Classic, and OneForAll falls back to Classic for some names. These datasets largely share the Wowhead Forever origin, so agreement rules out transcription errors rather than proving a drop. 932 of the 2,266 items have identifiers that do not exist in the Classic database.

The comparison removed 22 pairs with no Forever evidence, chiefly crafting materials in Knot Thimblejack's Cache and random world drops, moved items recorded on the wrong encounter (Baelog, Avatar of Hakkar, Balnazzar, Sergeant Bly), and added missing Forever drops. Recipes that QuestieDB's delta lists on three or more encounters of a dungeon are recorded as its general drops. Random-enchantment greens listed on bosses are left out.

The raid bosses Onyxia, Well of Sorrow, Khalith the Dreadspinner, Anara Chillwind, Old Gloomlurker, The Wild King and Tracker Stillwind, and Princess Theradras, were also compared with their Icy Veins Forever pages. No pair was checked in game. Level ranges, encounter order and rare flags follow OneForAll, then DungeonSmart. Kroldok Stronghold has no confirmed entrance map. World of Tools core 1.3.6 (all rights reserved) was read for its dungeon journal after the owner reported, on 2026-12-22, having permission from the authors of the referenced addons; no code, text or data was copied. TradeSkillMaster, Guild Muster and GuildOS were not read.

## Profession leveling routes (2026-12-23)

Steps, average crafts and material totals of `ProfessionRoutes.lua` come from the Wowhead Forever leveling guides for [Alchemy](https://www.wowhead.com/forever/profession-leveling-guides/alchemy), [Blacksmithing](https://www.wowhead.com/forever/profession-leveling-guides/blacksmithing), [Enchanting](https://www.wowhead.com/forever/profession-leveling-guides/enchanting), [Engineering](https://www.wowhead.com/forever/profession-leveling-guides/engineering) and [Tailoring](https://www.wowhead.com/forever/profession-leveling-guides/tailoring), read as stored copies of 2026-12-22. Vendor zones come from the matching `npc=` pages (2026-12-13 to 2026-12-22); some spots are user comments, so Mishta and Kania carry the zone only. Only facts (identifiers, counts, places) were taken, no text. Not verified in the client.

## Dungeon keys (2026-12-23)

Routes of `RewardKeys.lua`, Horde:

- Scholomance, Skeleton Key 13704: series 5096, 5098, 838, 964, 5514, 5802, 5804, 5511 from [Wowhead Forever quest 838](https://www.wowhead.com/forever/quest=838); steps from the [Wowhead Scholomance guide](https://www.wowhead.com/forever/guide/scholomance-dungeon-overview-location-rewards) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/scholomance-quests/), which notes its text is based on Classic. Minimum level 55 from the zone quest catalogue.
- UBRS, Seal of Ascension 12344: Wowhead Forever quests [4742](https://www.wowhead.com/forever/quest=4742) and [4743](https://www.wowhead.com/forever/quest=4743), and [Method](https://www.method.gg/wow-forever/how-to-get-the-seal-of-ascension-for-upper-blackrock-spire-in-wow-forever) (level 57, Scarshield Infiltrator).
- City of Dalaran, Dalaran Sewer Key 277507: [Wowhead guide](https://www.wowhead.com/forever/guide/city-of-dalaran-dungeon-overview-location-rewards) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/city-of-dalaran-quests/).
- Barrow Deeps, Brooch of the Wardens 277136: [Icy Veins](https://www.icy-veins.com/wow-forever/news/only-one-raider-needs-the-key-to-open-all-of-barrow-deeps-in-wow-forever/) (the only source of the 200 gold price) and [Method](https://www.method.gg/wow-forever/how-to-unlock-the-final-three-bosses-for-the-barrow-deeps-raid-in-wow-forever).

## QuestIT (2026-12-23)

[QuestIT-Forever](https://www.curseforge.com/wow/addons/questit-forever) 1.0.5 (file 9918727, SHA-256 `cde13cc84a3d0e8fc84c80f260ee334f0e7995089beba7e72374c8c2d0b1e064`), code MIT, translations under their own license. Read to find which names other addons can use; nothing was copied. Viperium reads the names from the installed addon.

## Fishing loot (2026-12-24)

`FishingData.lua` is compiled by hand; only facts (item IDs, zones, shares) were taken.

- Shares of catches by zone on Forever: [pewpewshop fishing guide](https://pewpewshop.pro/) ("WoW Forever fishing guide: catches by zone and the fishing rack"), which cites Wowhead.
- Shares without a number of catches, for the six cities: [Forever Fishing Guide](https://javiercorisco.com/wow/guides/fishing/), which cites the Forever database of Wowhead on 2026-11-11. It gives Raw Bristle Whisker Catfish as "about 20%" and Raw Brilliant Smallfish as "16 to 18%" in every capital: 20 and 17 are stored.
- Shares for Western Plaguelands, Eastern Plaguelands, The Hinterlands, Burning Steppes, Deadwind Pass, Felwood, Un'Goro Crater, Silithus, Winterspring and Mount Hyjal: [Azeroth Angler](https://azerothangler.com/catch-rates), read on 2026-12-24. It gives no number of catches and marks every figure of Burning Steppes as limited data (`limited`).
- Where they disagree Azeroth Angler was taken, because it lists every fish of the zone. For Raw Whitescale Salmon and Raw Plated Armorfish the Forever Fishing Guide gives 37% and 16% in Eastern Plaguelands (21% and 7% here), 40% and 17% in Deadwind Pass (35% and 12%), 39% and 17% in Winterspring (31% and 12%). For Mount Hyjal pewpewshop gives 44% of salmon over 17,966 catches, but its shares add up to more than 100% (35% here).
- Alterac Mountains and Riverglades: another [pewpewshop page](https://pewpewshop.pro/wow-boost/blog~wow-forever-fishing-gold-farm-best-zones-trunks-and-what-sells) with the catches Wowhead had recorded on 2026-12-08.
- Classic loot by kind of water: [Forever Mastery](https://forevermastery.com/en/professions/fishing), from the cMaNGOS Classic database. Not confirmed on Forever.
- Azshara, Swamp of Sorrows, Moonglade, Feralas and Burning Steppes were searched again on 2026-12-26: [warcraftmaps](https://warcraftmaps.com/gold/fishing) and [Forever Gold](https://forevergold.dad/fishing/275) only have Classic shares there, so the few catches recorded on Forever stay. The coast fish of Feralas come from them, without a share.
- Skill from which nothing gets away: [wclbox](https://wowforever.wclbox.com/en/zhuanye/fishing).
- Zones of trophies, bloated fish and other rare catches: item pages of [Wowhead Forever](https://www.wowhead.com/forever). Some members of a trophy family are assumed from the family.
- Fish of schools and item IDs: ForeverDB 2026.12.24.316 (CurseForge, GPL-3), facts only; no code or table was copied.
- Pace of catches: RankedBoost (about 120 casts an hour) and GoldScout (200 catches an hour); 160 an hour is assumed.

GoldScout: no catch figure was taken, because Azeroth Angler covers the same zones; its license reserves the data. AnglerAtlas and the vanThos fishing addon (all rights reserved) were opened and not used.

## Reputation prices, materials and spells (2026-12-24)

Data only; no code was copied.

- Prices of 143 recipes in `ReputationPrices.lua`: vendor prices of the Forever client (ItemSparse) as collected by the addon OneForAll Forever, `Data/ProfessionFees.lua`. Wherever [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/reputation/) also lists a price, the two agree.
- Prices of the other 209 rewards: the faction pages of RankedBoost. Those added later: "Reputation prices completed".
- Tokens asked by Barkskin Burrow and the centaur clans: the addon DungeonsForever, `Data_Factions.lua`.
- Creatures for Elemental Water, Heart of the Wild, Ichor of Undeath, Turtle Scale and Long Tail Feather in `GatheringPlaces.lua`: QuestieDB, Forever data at 3bd0486.
- Spell IDs of Shadow Bolt, Mortal Strike, Intercept, Cleave, Frost Armor, Mana Burn and Virulent Poison in the dungeon guide: the addon DungeonSmart, `Data/Abilities.lua`. It has them for other creatures: name and icon are the same, the damage in the tooltip may differ.

## Reputation quests (2026-12-26)

- The quests added to `ReputationJourney.lua`, their points, levels, givers and places: [QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/10609295) 1.1.17-Forever (GPL-3, commit f310acf). Only facts were taken. Its reputation values come from game logs of players.
- Powderfuse: [Icy Veins](https://www.icy-veins.com/wow-forever/powderfuse-reputation-guide) confirms the points of seven quests; [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-steamwheedle-reputations/) counts the same 27 quests. Both know no other source; the points from the other goblin towns are from QuestieDB alone.
- Raids open on Forever: the roadmap of [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-roadmap/). What was left out and why: docs/FOREVER-REPUTATIONS.md.

## Reputation prices completed (2026-12-26)

How each was derived: docs/FOREVER-REPUTATIONS.md, "Rewards".

- Sell prices: the item pages of [Wowhead Forever](https://www.wowhead.com/forever/item=19527), one per reward.
- Merchant's Favor: [Gishah](https://www.wow-professions.com/forever/npc/gishah) and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-durotar-supply-and-logistics-reputation/).
- Guardians of Hyjal, prices and quests: [Icy Veins](https://www.icy-veins.com/wow-forever/guardians-of-hyjal-reputation-guide).
- Venomhide Ravasaur: [metammo](https://metammo.com/wow-forever/mounts).

## Gathering places (read on 2026-12-25)

`GatheringSpots.lua` is generated by `scripts/generate_gathering_spots.py`. Only facts were taken (coordinates, ranks, levels, which creature gives which leather); no code or table was copied. The packages stay outside the repository. SHA-256 of each archive:

- [Forever Nodes](https://www.curseforge.com/wow/addons/forever-nodes) 1.5.10-forever (MIT; its data come from GatherLite Forever and Wowhead), `5da3cd5eb8800f7fc6b86fbfb8f069166f68811e2a54e2797f3d25835588631f`: herbs, veins and schools on Forever.
- [GatherMate2_Data](https://www.curseforge.com/wow/addons/gathermate2_data) 43.0 (all rights reserved), `6144544dc5bd3f20344ada99765fbcd5f1270b04105e33acf683dddddd0df1f0`: places of the zones Forever shares with Classic.
- [Gathering Guide Forever](https://www.curseforge.com/wow/addons/gathering-guide-forever) 0.5.0-forever (GPL-3), `c780d18458e22e5457c192067a947044b4458ca090e8767f2c7f05b486def940`: names and ranks of the nodes, leather by creature (from CMaNGOS Classic).
- [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) 1.1.16-Forever (GPL-3), `5fb4d92bb1d91a44e9946adcf6d2025582769d33146f4de4086bc76ff2159bd0`: spawns and levels of the creatures, and places the others lack.

- [ForeverDB](https://www.curseforge.com/wow/addons/forever-db) 2026.12.26.331 (hash below), its table of what players of Forever skinned: 62 herds the other packages lack or take for friendly, because neutral creatures count as such there. Added on 2026-12-28 with `--update`, which needs only this package and QuestieDB (1.1.17); five more on 2027-01-01 from ForeverDB 2027.01.01.380 and QuestieDB 1.1.20. Child of Apa'ro, a creature of a class quest, is left out. Saltwater Snapjaw was confirmed in the game by a member.

Not confirmed on Forever: that the Classic places are still there; leather of the creatures of the new zones, presumed from their kind and marked so in the window; the 75 and 25% chances of a point above the sure ones, as in Classic. The ranks where they change are from the Warcraft Wiki for Forever: 25, 65 and 100 above the place for [herbs](https://warcraft.wiki.gg/wiki/Forever_herbalism_techniques), 25, 50 and 100 for [veins](https://warcraft.wiki.gg/wiki/Forever_mining_techniques), medium certainty; skinning is as in Classic. Herbs for each place doubled on 17 December ([Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24315281/)); the two of before were assumed. Assumed, no source: respawn time, share of the places taken, seconds for each place.

## Opening a web address from an addon

Reviewed 2026-12-25. [LaunchURL](https://warcraft.wiki.gg/wiki/API:LaunchURL) exists on Forever since 1.60.1, is marked protected and is described as accepting only the addresses of WoW sites. `CopyToClipboard` is in the wiki's [list of restricted functions](https://warcraft.wiki.gg/wiki/Category:API_functions/restricted). [LoadURLIndex](https://warcraft.wiki.gg/wiki/API:LoadURLIndex) takes a number, not an address. Not tried in the client.

## Item effects

Reviewed 2026-12-25. Proc rates, cooldowns and the damage of summoned creatures come from [WoWSims Forever](https://github.com/wowsims/forever) (commit 44b9325, MIT, Copyright (c) 2022 wowsims team): the numbers by item ID in `ItemEffectRates.lua` and the cost, amount, cooldown and duration of 31 class spells in `ItemEffectSpells.lua`, no code. Method from [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute); the spells of [Blackblade of Shahram](https://warcraft.wiki.gg/wiki/Blackblade_of_Shahram) from the wiki. Item and spell facts were read in [wowforeverultimatecalculator](https://github.com/mattjcr/wowforeverultimatecalculator) (revision eccc6dd8, PolyForm Strict) only to write and measure the rules of `ItemEffects.lua`: no code, table or text of it is in this repository. Rules and coverage: docs/research/gear/scoring/item-effects.md.

## World events (read on 2026-12-25)

Facts only, for `WorldEvents.lua` and `WorldEventGuides.lua`; the texts are original.

- Dates and hours: the calendar of the Forever client as listed by [ForeverDB](https://foreverdb.net/events) and [kami-labs](https://kami-labs.fr/en/wow-forever/calendrier-wow-forever-janvier/). The rule of the Faire (Monday after the first Saturday, Elwynn Forest in odd months) matches the dates of [MaxDPS](https://maxdps.com/forever/darkmoon-faire) and [wowforever.be](https://wowforever.be/guides/darkmoon-faire/) until June 2027. Blizzard confirms [15 December to 2 January](https://www.bluetracker.gg/wow/topic/eu-en/24315750-the-festive-feast-of-winter-veil-fun-has-begun/).
- Winter Veil, Forever sources: quest IDs, places and experience from [MetaBot](https://metabot.gg/en/wow-forever/events/winters-veil) and [WCLBox](https://wowforever.wclbox.com/en/dongmujie); items, prices and changed recipes from [ForeverChanges](https://foreverchanges.pro/winter-veil); steps, materials and Wondervolts from [Output Lag](https://outputlag.com/guides/wow-forever-winter-veil/), [WoW Handbook](https://wowhandbook.com/holidays/winter-veil/) and [Zockify](https://www.zockify.com/forever/events/winter-veil/). Not agreed or not known: who sells what between Kaymard and Penney (ForeverChanges taken), what A Winter Veil Gift holds and where it is picked up (presumed under the tree).
- Darkmoon Faire: MaxDPS, wowforever.be and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-darkmoon-faire/). The reputation at which low turn-ins stop differs between them and is not given. Item IDs of the prizes are those of Classic.
- Fishing contest: [Forever Fishing](https://foreverfishing.co/fishing-tournament/), [wofwforever.com](https://wofwforever.com/en/guides/wow-forever-stranglethorn-fishing-extrav/) and [The Click](https://www.theclick.gg/wow-forever-stranglethorn-fishing-extravaganza/). 250 winners taken; Icy Veins says 50. Turn-in until 17:00 comes from one source.
- Lunar Festival and Love is in the Air have not run on Forever yet: Classic, from [Wowhead](https://www.wowhead.com/classic/guide/lunar-festival-wow-classic), [Warcraft Tavern](https://www.warcrafttavern.com/guides/wow-classic-love-is-in-the-air-guide/) and [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Love_is_in_the_Air_2009). Places of the elders, Valadar Starsong, Omen and the Dangerous Love chain: QuestieDB 1.1.17; the items and quests are all in the client data of ForeverDB. To check when they start.
- Rewards on the first page: item IDs from [Warcraft Tavern Forever](https://www.warcrafttavern.com/forever/guides/feast-of-winter-veil/), [method.gg Darkmoon Faire](https://www.method.gg/wow-forever/the-darkmoon-faire-in-wow-forever-when-where-and-all-items) and [method.gg fishing](https://www.method.gg/wow-forever/stranglethorn-fishing-extravaganza-in-wow-forever-what-it-is-how-to-win), Wowhead Classic for the Lunar Festival, Classic item IDs for Love is in the Air and for the Darkmoon frogs; necklace stats from the Classic versions on Warcraft Wiki. The classes a trinket or necklace suits are our judgment from its stats.
- Left out: Noblegarden (29 March 2027), Midsummer, Harvest Festival, Hallow's End, Children's Week. Weekly Call to Arms battlegrounds are not feasts.

Reviewed 2026-12-25. Proc rates, cooldowns and the damage of summoned creatures come from [WoWSims Forever](https://github.com/wowsims/forever) (commit 44b9325, MIT, Copyright (c) 2022 wowsims team): the numbers by item ID in `ItemEffectRates.lua` and the cost, amount, cooldown and duration of 31 class spells in `ItemEffectSpells.lua`, no code. Method from [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute); the spells of [Blackblade of Shahram](https://warcraft.wiki.gg/wiki/Blackblade_of_Shahram) from the wiki. Item and spell facts were read in [wowforeverultimatecalculator](https://github.com/mattjcr/wowforeverultimatecalculator) (revision eccc6dd8, PolyForm Strict) only to write and measure the rules of `ItemEffects.lua`: no code, table or text of it is in this repository. The set IDs, names and thresholds in `ItemSetBonuses.lua` are facts of the client, read in the same revision; the numbers are computed by us. Rules and coverage: docs/research/gear/scoring/item-effects.md.

## Special quest rewards

Read on 2026-12-25 for `SpecialQuestData.lua` and its texts. Only facts were taken (quest and item IDs, levels, coordinates, order of the steps); the texts are ours.

- Quest and item IDs, levels, starters and coordinates: [forever-quests](https://github.com/tyler3497/forever-quests) at 9f4c5aa; item names and bag sizes also from [wowforeverultimatecalculator](https://github.com/mattjcr/wowforeverultimatecalculator) (client 1.60.1.71427).
- Sleeping bag: the Wowhead guide, method.gg and conquestcapped.com. Duskwood torch: conquestcapped.com and coachcarry.com.
- Bags: method.gg, the warcrafttavern.com inventory guide and epiccarry; Red Bag: gameleap.
- Library books: method.gg and warcraft.wiki.gg (Friend of the Library). Prison disguise: Wowhead and warcraft.wiki.gg (The Man in the Iron Chains, State Secrets).
- Read on 2026-12-26: Fractured Insignia (item 279450, six join into 279471, tradeable, one for each character) from [Wowhead](https://www.wowhead.com/forever/item=279450/fractured-insignia), its [news](https://www.wowhead.com/forever/news/secret-disguise-toy-found-wow-forever-383859), [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Alcaz_Operative_Insignia) and [guided.news](https://guided.news/en/guides/wow-forever-alcaz-operative-insignia-disguise-guide/); the owner received one from the last quest in game. State Secrets is 96376 at Orgrimmar, [96379 at Booty Bay](https://warcraft.wiki.gg/wiki/State_Secrets_(Neutral)) and 96377 at Stormwind. The choice of Facing Negolash: [Wowhead](https://www.wowhead.com/forever/quest=8554).
- Toys, companions and the rest: coachcarry.com, icy-veins news (Traveler's Symbols, My Little Friends), metabot, magicgameworld, gameboost, iggm.

Where two sources disagree the more detailed one was taken. Nothing here was verified in the client.

## Item weights and estimates of other tools

Read on 2026-12-25 for `Upgrade.lua`, `ClassSpecs.lua`, `DruidUpgrade.lua` and `PaladinUpgrade.lua`. Numbers only, no code or table was copied. Which value comes from where: docs/research/gear/scoring/specialization-weights.md.

- [WoWSims Forever](https://github.com/wowsims/forever) (MIT, Copyright (c) 2022 wowsims team): the weights of each build in its presets. First choice wherever it measures a build.
- [MythicSim](https://mythicsim.com/wow-forever/stat-priority) (its engine is MIT): Arcane, Fire and Frost Mage, the three Warlock builds, Protection Paladin (threat); the Cat page was used as a check.
- [SwingTimer](https://swingtimer.com/wow-forever/stat-weights/), simulated on 2026-12-19: Mages, Warlocks, Holy Paladin, Restoration Shaman and Druid.
- [neverff](https://www.neverff.com/wow-forever/stats), updated on 2026-12-21: hit and crit of Mages, Affliction and Destruction.
- [OneGear](https://github.com/DBSixSeven/OneGear) at 0aba784 (GPL-3.0) and [Pawn Forever](https://github.com/turlockmike/pawn-forever) at c70655f (MIT): the same starting weights, taken from GearQuest, for the builds WoWSims does not measure. OneGear also values effects: its assumptions (1.5 procs per minute when nothing is known, bonuses of one area at 15%) were compared with ours, which use the rates measured on Forever.
- timesaver.gg, dated 2026-12-01: the earlier weights, still one of the sources of the median.

## Damage of one school

Read on 2027-01-01. Names of the stats: `Resources/GlobalStrings/enUS.lua` of [Ketho/BlizzardInterfaceResources](https://github.com/Ketho/BlizzardInterfaceResources), branch `forever` (`ITEM_MOD_FIRE_DAMAGE_DONE_SHORT` and the other five; `ITEM_MOD_SPELL_PENETRATION_SHORT`, `ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT`, `ITEM_MOD_HEALTH_REGENERATION_SHORT`). Items and shares of each build: [WoWSims Forever](https://github.com/wowsims/forever) at e9a5db4 (MIT). `WorldGearData.lua` and `ItemSourceData.lua` were generated again from the sources of "World equipment" (the item database at fda2018), keeping the prices corrected by hand since. Facts only.

## Best in slot

Read on 2026-12-28 for `PreRaidData.lua`, the pre-raid and the raid list of each build. Only the item of each slot was taken, no text.

- [WoWSims Forever](https://github.com/wowsims/forever) (MIT), the gear presets of the simulator, revision of 2026-12-28. No raid preset exists for Shaman, Priest and Balance Druid.
- [Wowhead](https://www.wowhead.com/forever/guides), page "Best in Slot (BiS) Gear" of each specialization, updated between 2026-12-16 and 2026-12-27.
- [WowForeverBiS](https://wowforeverbis.com/bis/), raid and pre-raid page of each specialization, updated between 2026-12-10 and 2026-12-28. It scores each piece alone, so it lost to the others where a set bonus counts.
- [Method](https://www.method.gg/wow-forever/class-guides): pre-raid only, its raid sections are not written yet.
- [Icy Veins](https://www.icy-veins.com/wow-forever/), page "Gear and Best in Slot", raid and pre-raid: Holy and Protection Paladin (2026-12-22 and 2026-12-16), Elemental and Enhancement Shaman (2026-12-17). It decides the slots where the others disagree for the Protection Paladin. Its older pre-raid lists of Priest, Restoration Shaman and Protection Warrior began ours.

A raid piece is the one most sources agree on; on a tie WoWSims, then Wowhead. A pre-raid piece changed only when two sources agreed. Weakest: Protection Paladin and Protection Warrior with the raids, where the guides differ in several slots. Rank 14 weapons are left out.

Game changes checked up to the hotfixes of 2026-12-23, on [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24315281/) and [ForeverChanges](https://foreverchanges.pro/patch-notes): the raid equipment was improved on 2026-12-14 and three pieces of The Barrow Deeps came on 2026-12-19; no set bonus or raid piece changed after that. The boss of Hood of Fractured Halls, Dreadbound Sabatons and Doomwarden Spaulders is unknown: they stand among the drops of the whole raid.

Names, slots, classes and faction were checked against the WoWSims database. Pieces only the Alliance can get were replaced by the Horde one of the same kind, or left out. Rugged Mantle (227808) could not be confirmed as obtainable.

## Profession specializations

`SpecializationData.lua` is written by hand, read on 2027-01-01:

- Quests, alternatives, levels, ranks, objectives, givers: QuestieDB 1.1.17 for Forever. Items, recipes, ranks, materials, levels of the enemies: ForeverDB 2026.12.26.331. Both archives and hashes are below. Facts only.
- The places of the enemies that leave the elements and Worn Dragonscale: `scripts/generate_drop_areas.py`, from the same QuestieDB archive.
- No specialization of Alchemy and Tailoring: [Conquest Capped](https://conquestcapped.com/) ("There is no Elixir, Potion or Transmutation Master in Forever") and ForeverDB, whose skill table has the ten spells of `Profile.professionSpecializations` and not 28672, 28675, 28677, 26797, 26798, 26801.
- Whom each suits, the membership card (14 days, 2 gold), the exclusions: the guides for Forever of hardcorehelper.com, theforeverguides.com, zockify.com, [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/), destructoid.com, rankedboost.com, wowhandbook.com and the Engineering overview of Wowhead.
- Krathok Moltenfist and the line to choose before the quest of Armorsmith or Weaponsmith appears: [Blizzard](https://eu.support.blizzard.com/en/article/240905), [wow-professions](https://www.wow-professions.com/forever/weaponsmith-specialization), [Magic Game World](https://www.magicgameworld.com/wow-forever-why-the-way-of-the-weaponsmith-is-missing-at-200-blacksmithing/).
- Changing, at rank 225: Blizzard for [Blacksmithing](https://eu.support.blizzard.com/en/article/247912) (Krathok again) and [Engineering](https://us.support.blizzard.com/en/article/17838) (the book in Tanaris). Leatherworking cannot, from the text and the comments of [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/leatherworking-specializations/).
- The advice by class and way of playing is ours, made from these guides and from what each path creates.

## What a piece asks for

Read on 2026-12-30 for `PieceCostData.lua`. Only facts were taken, no text. Nothing was tried in the game by us.

- [Wowhead](https://www.wowhead.com/forever/guides), guide of the second dungeon set: the quests of the chain, what each part asks for and gives.
- Conquest Capped, pages of the chain and of the Tarnished Undermine Real: the same chain, the prices of Pix Xizzix, about 10 Real in Blackrock Depths (that page alone: low certainty).
- [Method](https://www.method.gg/wow-forever): currency 3469, at most 165 Real, the Real of each dungeon.
- [warcraft.wiki.gg](https://warcraft.wiki.gg) and Method: only one Undermine trinket can be worn at a time.
- The sources disagree on some dungeons: Stratholme 14 or 15, Blackrock Spire 12 or 16. Shaper's Terrace and Blackmaw Hold are only on Method. The 6 it gives to Sunken Temple were left out.
- The quests with things to bring (class books, Darkmoon decks, tickets) were filled in by hand from what is known of the Classic quests; not checked on a Forever page: medium certainty.

## World equipment

`WorldGearData.lua` is generated by `scripts/generate_world_gear.py` from the item database of [WoWSims Forever](https://github.com/wowsims/forever) (MIT, Copyright (c) 2022 wowsims team), read on 2026-12-25: item IDs, levels, stats and sources (quests, recipes, merchants, reputations, creatures, zones). Alliance-only items, closed raids and later phases are left out. Not verified in the client; the comparison reads the item from the client.

`ItemSourceData.lua` is generated by the same script, read on 2026-12-27, from that database and from ForeverDB 2026.12.26.331 (below): creatures, chests and bags with their chances, levels, places, merchants, prices, recipes, materials and quest chains. On 2027-01-01 the chances, places, levels and known prices were brought to ForeverDB 2027.01.01.380 (file 10787385, SHA-256 `d4a0b1ce6d437b1860d558c860c0237b720f823acf9c79d9832cc5bf885333d1`), keeping the prices in Honor and what was corrected by hand; WoWSims was not read again. All the known places of those creatures and chests are packed in `spots`, and in `ground` those of the enemies of random drops. Only facts were taken, parsed as text. A chance of 0 in ForeverDB means unknown and is not shown. The rank of a craft is the one its trainer asks for (`TrainerRecipes.lua`): for 14 of them ForeverDB has the rank where the recipe turns yellow. The first zones of the Alliance are left out of the random drops. The places of Rutherford Twing and Kelm Hargunth, which it lacks, are from [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-pvp-gear-costs/).

Where WoWSims names only the merchant of a reputation reward, the faction and the rank are those of `ReputationGuideData.lua` (added on 2026-12-29). The ranks of Warsong Outriders agree with [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/reputation/warsong-outriders/) and [dving.net](https://dving.net/guides/wow-forever-warsong-gulch-rep-guide).

Honor, marks and ranks of the Horde's rank gear, by slot: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-pvp-gear-costs/) and [dving.net](https://dving.net/guides/wow-forever-pvp-gear-costs-guide), which agree, read on 2026-12-27. Place and hours of the Arena Treasure Chest: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-gurubashi-arena/), which carries the hours over from Classic; the chance of its bracers is that of ForeverDB. Nothing was checked in the client.

`ItemEffectValues.lua` is generated by `scripts/generate_item_effect_values.lua`: the numbers our own rules give for each known item. It holds no text of the game or of other projects.

## Entrances

`ViperiumDB/DungeonEntranceData.lua`, read on 2026-12-28. Only coordinates and facts were taken; nothing was tried in the game.

- Portals: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3), `Data/Entrances.lua`, taken there from the client's map points and world files. The new dungeons, the outer doors and the two sides of Blackrock Mountain: [QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/10609295) 1.1.17 (GPL-3), `support/Forever/Zones/dungeons.lua`. Where both have a dungeon they agree within the size of the building.
- Alcaz Prison (75.5 13.7), Krol'dok Stronghold (37.5 39, the cave) and the Horde flight masters: [OneForAll Forever](https://www.curseforge.com/wow/addons/oneforall-forever) 6.21.0 (GPL-3). The names of the towns are ours.
- Hyjal Summit: the two sources disagree (85.3 33 and 89.7 32.6); the second agrees with [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/hyjal-summit/) and [games.gg](https://games.gg/world-of-warcraft/guides/world-of-warcraft-forever-hyjal-summit-raid-guide-bosses-entrance/).
- Portal of Blackmaw Hold, deep in the tunnel on the map of Winterspring: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/blackmaw-hold/). Stairs of Shaper's Terrace: [guided.news](https://guided.news/en/guides/wow-forever-shapers-terrace-entrance-route/). The Drowned City under water: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/the-drowned-city/).
- Service entrance of Stratholme (41.5 17.7): QuestieDB, converted from Classic. [magicgameworld](https://www.magicgameworld.com/wow-forever-key-to-the-city-guide-for-both-stratholme-entrances/) says about 43 19. Low certainty.
- Keys, who opens and how to do without: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-attunements/), [dving.net](https://dving.net/guides/wow-forever-attunements-guide), [gamertagmythras](https://gamertagmythras.com/blog/world-of-warcraft/wow-forever-dungeon-keys) and OneForAll. That one Crescent Key is enough comes from OneForAll and, through gamertagmythras, from Wowhead. For the service gate OneForAll says that no key is needed; the other sources and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stratholme-undead/) say it is.
- Goblin Transponder: [magicgameworld](https://www.magicgameworld.com/wow-forever-horde-teleport-to-gnomeregan-and-where-to-find-scooty/) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/gnomeregan/).

## Where quests are taken, done and handed in

`QuestPlaceData.lua` is generated by `scripts/generate_quest_places.py --reference PATH_TO_ARCHIVE` from QuestieDB 1.1.20 for Forever (hash under "Outdoor quest index"), read on 2027-01-01. A quest started by an item leads to where the item is found. A giver the new archive names without a place keeps the one of QuestieDB 1.1.10 (Mokvar and Anthion Harmon), and a character who stands in the cities of both factions is placed in the Horde's. Only IDs, places and names of characters were taken, no code or text. It replaces the places read from [forever-quests](https://github.com/tyler3497/forever-quests) at 9f4c5aa, which put 11 characters in a neighbouring zone (Gazlowe in Durotar) or gave them no point.

Since 2026-12-28 the same archive also gives the others who start or end a quest (207 quests, mostly class trainers and the Darkmoon Faire), how far 22 of these characters walk (`QuestWalkers`) and, with `scripts/generate_recipe_merchants.py`, the merchants of 745 recipes (`RecipeMerchantsData.lua`, IDs only). The members of the guild met seven of them in the game.

Since 2026-12-31 the archive of 1.1.17 (SHA-256 `11b8cd23ad23a5438d7ca76171e652245ee7e0f9f8b7f0e2f42ab22ae229dcf5`) gives who sells the profession supplies and the recipes, with their place (`SupplyMerchantsData.lua`, 348 merchants, `scripts/generate_supply_merchants.py`), and every place of 202 creatures that drop a recipe or a piece and that `ItemSourceData.lua` did not have (`DropAreasData.lua`, `scripts/generate_drop_areas.py`; from 1.1.20 since 2027-01-01).

Corrected on 2027-01-01, after the owner found no Rune Thread at Shadi Mistrunner: these stocks are those of Classic. [ForeverDB](https://www.curseforge.com/wow/addons/foreverdb) 0.97.1 (file 10761441, SHA-256 `95cfc492dc3383c8fea002c25d349898048ab1813d822e87feed18debba7aa8c`), which counts the merchants seen on Forever, has 59 for Rune Thread where QuestieDB has 85, 46 for Imbued Vial (61) and 81 for Crystal Vial (90); for the other supplies the counts agree. It lists only eight merchants for each item, in alphabetical order, and there the merchants of general trade goods are missing for the first two. The vendor pages of [wowcalc](https://wowcalc.net/en/forever/wiki/vendors) for Orgrimmar, Undercity and Thunder Bluff say the same for each merchant. That the other merchants of general trade goods lack Crystal Vials is deduced from the count, from those cities and from the two that ForeverDB still lists with them (Banalash and Blimo Gadgetspring).

Added on the same day: the 21 other materials of a recipe (food, drinks, seeds, inks, Elemental Flux, Mote of Magic, Thick Logs) that merchants sell without a limit, with their price for one unit. Recipes, prices and limits are those of ForeverDB 0.97.1, the merchants those of QuestieDB; the two count the same merchants within a few units. Undermine Clam Chowder asks for 2 Zesty Clam Meat, 1 Hot Spices and 1 Ice Cold Milk (ForeverDB). Felicia Doan and Daniel Bartlett have the dyes, Bleach and threads of the [wowcalc page of Undercity](https://wowcalc.net/en/forever/wiki/vendors/undercity). For Felicia Doan the merchant table of ForeverDB 2026.12.26.331 disagrees: it gives her the four dyes and Heavy Silken Thread too.

`catalogues/quest_place_supplement.json` holds what the archive misses or misdescribes. The Uldaman, Dire Maul, Shaper's Terrace and Alcaz Prison quests lead to the entrance; Alcaz Prison is from [Warcraft Wiki](https://warcraft.wiki.gg/wiki/The_Man_in_the_Iron_Chains) and [Destructoid](https://www.destructoid.com/how-to-complete-more-valuable-than-gold-in-wow-forever/). An empty `work` is a quest of bought or crafted items.

Quests of bought, crafted or earned items have no place. For those of our pages `L.questHow` says how to get the item: professions and drops from ForeverDB (below).

## ForeverDB

Read on 2026-12-26: [ForeverDB](https://www.curseforge.com/wow/addons/forever-db) 2026.12.26.331 (file 10612416, SHA-256 `e4b35f95c57e4cd7dc0c045c2c7fd4d60ec4782e5866db04c16dcc09ac6c94d1`, GPL-3; drop tables CC BY-SA 4.0). Facts only, parsed as data. Used for the creatures that drop the elements, pearls, clams and spider silk of `GatheringPlaces.lua`, the vein of Pitchblende, the crafted items of `L.questHow`, the items of the Barrow Deeps key (277153 sold by Nelanna Keeneye, 277154 starting quest 96265) and the abilities of the six Sunken Temple defenders. On 2026-12-28 also the places of the recipe merchants in `ProfessionAdviceData.lua` (`merchants`); not checked in the client.

## Where recipes come from

`RecipeSourceData.lua` is generated by `scripts/generate_recipe_sources.py`, read on 2026-12-26, for the 1,701 items of `RecipeItems.lua`. Only facts were taken (IDs, names, places, levels); no code or text was copied, and the files were parsed as text, never executed.

- [Craftseeker](https://github.com/Dreambjorn/Craftseeker) at 535db3e: merchants, quests, chests, containers and the creatures seen dropping a recipe. Its `DATA-NOTICES.md` names the origin of each table: AllTheThings and WhatsTraining (MIT), EG Link by Efficient Games and Polestar (CC BY 4.0), Forever Drop Tables (CC BY-SA 4.0; `BUILTIN_RATES`, used only to choose which creature to name).
- [OneForAll Forever](https://github.com/smoergi/OneForAll_Forever) at c51fa88 (GPL-3): merchants, creatures and places, from QuestieDB and Wowhead Forever.
- [QuestieDB](https://github.com/Questie/QuestieDB) at f310acf (GPL-3), Forever data: all the creatures that drop a recipe with their levels, and the side of a character. Its base tables are those of Classic, so the level range of a random drop, and the merchants of the three Expert books, are Classic data not confirmed on Forever.
- `catalogues/recipe_source_supplement.json`: recipes of the common enemies of Hyjal Summit and The Barrow Deeps, and Badlands Reagent Run II, from the recipe lists of [Zockify](https://www.zockify.com/forever/professions/); the Tempered Interference-Negating Helmet from its Season of Discovery merchant ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Plans:_Tempered_Interference-Negating_Helmet)); the Horde quest of the Thistle Tea ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Recipe:_Thistle_Tea)).
- Reputation rewards and dungeon loot come from the addon's own tables.

Assumed, no source: the purple, white and yellow rocket schematics come from the Lunar Festival quests of the blue, green and red ones. For 37 recipes no list names a source: Zockify and [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Forever_engineering_schematics) mark some as unknown, 27 of one series (251735 to 251761, the "Adaptive" armor and three devices) appear in no list of learnable recipes, and two were cut before the release of the game. On 2026-12-26 ForeverDB, the Wowhead Forever pages of three of them, MaxDPS and wowforeverguides had no source either ("no known way to get", "NYI"), so the page says they cannot be obtained yet. Nothing was checked in the client.

## Class guides

Read on 2026-12-25 for `ClassGuideDruid` and `ClassGuideDruidPvp`. Only facts were taken: talents, costs, durations, the order of the abilities and the reasons for it. Every text is written for Viperium in Italian; no sentence or picture was copied. Where the guides disagree the rotation follows the simulations.

- [WoWSims Forever](https://github.com/wowsims/forever) (MIT, Copyright (c) 2022 wowsims team): the rotations of Cat, Bear and Balance with their thresholds, the talents of its presets, spell IDs, costs, cooldowns and durations.
- [method.gg](https://www.method.gg/wow-forever): Feral damage (rotation, talents), Feral tank, Balance, Restoration and Druid levelling.
- [Icy Veins](https://www.icy-veins.com/wow-forever/): Feral, Balance and Restoration (rotation, talents).
- conquestcapped.com: Feral rotation and talents, Feral tank. warcrafttavern.com: Feral and Restoration Druid.
- timesaver.gg: the talents of the Cat level by level. mobalytics.gg: the ranks of the Restoration build. kami-labs and wowtbc.gg: Restoration, as a check.
- Against players: conquestcapped.com (Feral, Balance and Restoration: talents, statistics, openers, each class), skill-capped.com (Feral and flag carrier talents, Restoration), foreverbattlegrounds.com (Feral, Feral tank, Restoration, Balance, Warsong Gulch), wowforevertierlist.com (Druid) and timesaver.gg (Restoration and Balance against each class). Every talent string was checked against the client's trees.
- The other eight classes (`ClassGuideWarrior`, `ClassGuidePaladin`, `ClassGuideHunter`, `ClassGuideRogue`, `ClassGuidePriest`, `ClassGuideShaman`, `ClassGuideMage`, `ClassGuideWarlock`), read on the same day under the same rule: rotations, thresholds and preset talents from WoWSims Forever; levelling from the class guides of method.gg; talents, openers and advice against players from the `<spec>-pvp-talents` and `<spec>-pvp-rotation` pages of conquestcapped.com. Every talent string was checked against the client's trees.
- Levels, costs, ranges and cooldowns of the abilities of all the files: the client's data of build 1.60.1.71427, through the calculator below.
- `ClassTalents.lua` is generated by `scripts/generate_class_talents.py` from the client's talent tables of build 1.60.1.71427, read through [wowforeverultimatecalculator](https://github.com/mattjcr/wowforeverultimatecalculator) (PolyForm Strict: only the facts of the client, no code or text), with names from WoWSims Forever.
- Animated textures: [warcraft.wiki.gg, FlipBook](https://warcraft.wiki.gg/wiki/XML/FlipBook). The page does not say which clients have it, so the rotation moves plain textures instead.

### Check against the December changes (2026-12-28)

The nine class guides and the raid guides were compared with the changes of the live game up to build 1.60.1.71619 (22 December) and the server hotfixes of 23 December. Patch 1.60.2 is on the PTR only and was left out. Rule of the owner: an online guide counts for builds and rotations only if it discusses the recent changes of the class and was updated after the last one that touched it; official notes come first.

- Changes by class: [Blizzard hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/), [ForeverChanges](https://foreverchanges.pro/patch-notes), [Classic WoW Forever blue tracker](https://classicwowforever.com/blue-tracker/), [Warcraft Maps](https://warcraftmaps.com/patch-notes/hunter), [MaxDPS](https://maxdps.com/forever/patch-notes/2026-12-22), [RealmList](https://realmlist.org/resources/briefings/forever-undocumented-december-23-pet-soul-bag-los-hotfixes/) for the unannounced ones, [ForeverDB](https://foreverdb.net/buffs-and-nerfs/rogue) (Rogue), [WoW Forever Talents](https://wowforevertalents.com/warlock/) (Warlock).
- Rotations: [SixtySim](https://sixtysim.com/guides/mage/fire/rotation/) of 25 December for the Fire and Frost Mage and the Bear (one simulation for the Fire priority); [Icy Veins](https://www.icy-veins.com/wow-forever/holy-paladin-healer-pve-guide) of 22 December for the Holy Paladin; [Endgame Tools](https://endgametools.com/en/wow-forever/news/wow-forever-penance) of 20 December for Penance.
- Raids and dungeons: hotfixes of [4](https://classicwowforever.com/blue-tracker/wow-forever-hotfixes-december-4-2026/), [9](https://classicwowforever.com/blue-tracker/wow-forever-hotfixes-december-9-2026/) and [16 December](https://classicwowforever.com/blue-tracker/wow-forever-hotfixes-december-16-2026/); the five minutes of [Well of Sorrow](https://foreverchanges.pro/raids/barrow-deeps/well-of-sorrow).
- Not confirmed: Reckless Swings on a 1.5 second global cooldown (unannounced). The energy of the Rogue openers with Composure is a reading of its tooltip. Umbral Mark, Force of Nature and the Fury rotation were settled by the second check below.

### Second check: data, guides and open doubts (2026-12-30)

No change of the live game after 23 December: the build is still 1.60.1.71619. Nothing was tried in the game. "High", "medium" and "low" are our certainty.

- Data packages, facts only: [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) 1.1.19, file 10686851 (SHA-256 `fb43e48c8ddaafd3eaa585d63a71ee2c455e808341930f17a530ed192d51a654`), for the places and minimum levels of the quests; ForeverDB 2026.12.30.367, file 10724439 (SHA-256 `6cbd97be8220b536d70dceed80299bcc67e865540cbe24c844ea72dcaf8bc728`), for prices, reputations and levels; OneForAll 6.23.0, file 10686806 (SHA-256 `22c29d30c8f1d01974b2a2498865e200935de915a6e1b26cf35cac321faadd9c`), as a check. The list of the zone quests stays on QuestieDB 1.1.17: 1.1.19 loses the side of some givers and would drop six quests. Drop chances were not generated again.
- Price of the Filigree also in [Icy Veins](https://www.icy-veins.com/wow-forever/the-watchers-reputation-guide), of the Nightclaw Mantle in [MaxDPS](https://maxdps.com/forever/items/nightclaw-mantle).
- Fury: [SixtySim](https://sixtysim.com/guides/warrior/fury/rotation/) (25 December) and [Method](https://www.method.gg/wow-forever/class-guides/fury-warrior/rotation-and-playstyle) (26 December). High.
- Warlock, last minute and interrupted Wrack: SixtySim for [Affliction](https://sixtysim.com/guides/warlock/affliction/rotation/), [Demonology](https://sixtysim.com/guides/warlock/demonology/rotation/) and [Destruction](https://sixtysim.com/guides/warlock/destruction/rotation/). Medium, one simulation. Not confirmed: Soul Fire in Demonology.
- Arcane Mage with Pyroblast, 32/16/3: [SixtySim, talents](https://sixtysim.com/guides/mage/arcane/talents/) (25 December, the string, and 97% of the best players in its logs) and [rotation](https://sixtysim.com/guides/mage/arcane/rotation/), [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-arcane-mage-rotation/) (27 December, discusses the change of the 17th), [Method](https://www.method.gg/wow-forever/class-guides/arcane-mage/rotation-and-playstyle) (2 December, as a check). High. The earlier build stays for enemies immune to fire.
- Retribution stays as it was: three strikes with Seal of Command and one with Righteousness, as in the logs of the best players on [SixtySim](https://sixtysim.com/guides/paladin/retribution/rotation/) (25 December) and in [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-rotation/) (1 December). Medium: the simulation of SixtySim prefers Righteousness and Seal of Fury with a swap of weapons, but its result is lower than that of nearly every other specialization.
- Protection Warrior, head before the raids: [Method](https://www.method.gg/wow-forever/class-guides/protection-warrior/bis-gear-and-stats) (26 December) and WoWSims Forever; its raid list agrees except for the shield. Protection Paladin, raid list: medium, 11 pieces of 17 agree with [Method](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats) (19 December).
- Hyjal Summit: Umbral Mark on three players ([Conquest Capped](https://conquestcapped.com/guides/wow-forever/anara-chillwind/), 29 December) and about six Treants every 40 seconds or so ([Conquest Capped](https://conquestcapped.com/guides/wow-forever/council-of-thorns/), 30 December): medium, one source each. Del'lynar, Ravus and Darlissa, Sonya behind the door of the Brooch: [Kami Labs](https://kami-labs.fr/en/wow-forever/porte-des-profondeurs-des-saisons-wow-forever/), high. The entrance agrees with [Icy Veins](https://www.icy-veins.com/wow-forever/hyjal-summit-overview). No source for: the name Lucent Grotto, the gallery to Amethrax, the jump at Gharalis, the flight near Stillwind, the portal beside Nythus, the places of the Warders.
- Blackrock Depths: the key opens the two gates on the left, then the door of the East Garrison ([Wowhead](https://www.wowhead.com/forever/guide/blackrock-depths-dungeon-overview-location-rewards)); Black Forge and braziers as in the [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Blackrock_Depths_Regions). High. Doors after a wipe: [two players](https://us.forums.blizzard.com/en/wow/t/big-doors-in-the-lyceum-brd-stay-shut-after-a-wipe/2417700) of another version of the game found those of the Lyceum shut. Low.
- Lower Blackrock Spire: Voone on the lower floor, the door of the upper part up on the left, Zigris left and Halycon right: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/lower-blackrock-spire/) and a [walkthrough of 2006](https://fraternitas.proboards.com/thread/448/lower-blackrock-spire-walkthrough). High.
- Stratholme, service entrance: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Stratholme_Service_Entrance) 43 18 and [MagicGameWorld](https://www.magicgameworld.com/wow-forever-key-to-the-city-guide-for-both-stratholme-entrances/) 43 19 for the gate, medium; the portal at 41.5 17.7 from QuestieDB, low.
- Dire Maul: the tribute starts along the north wall ([Wowhead](https://www.wowhead.com/forever/guide/dire-maul-gordoks-commons-north-dungeon-overview-location-rewards), [LFCarry](https://lfcarry.com/guides/wow-forever-dire-maul-tribute)), high; in the west the north doorway after Tendris ([Wowhead](https://www.wowhead.com/forever/guide/dire-maul-capital-gardens-west-dungeon-overview-location-rewards)), medium.
- Maraudon: Veng wanders in Foulspore Cavern ([Destructoid](https://www.destructoid.com/wow-forever-maraudon-quests-best-order-guide/)), medium; the drop to Celebras is one way ([Method](https://www.method.gg/wow-forever/dungeons/maraudon)), high.
- Scholomance, Jandice at the far left of her hall: from our own drawn way, measured on the floor plan; no written source. Medium.
- Uldaman, the Lost Dwarves fight only the Horde (the texts leave the Alliance out: the guild is Horde): [Method](https://www.method.gg/wow-forever/dungeons/uldaman), [Icy Veins](https://www.icy-veins.com/wow-forever/uldaman-guide), [wowforever.be](https://wowforever.be/guides/dungeons/uldaman/guide/). High. Zul'Farrak, Nekrum first and Weegli before Bly: [wowforever.be](https://wowforever.be/guides/dungeons/zul-farrak/guide/). High.
- City of Dalaran: the ramp to the sewers and Lyn in the far east room ([forg.gg](https://forg.gg/en/forever/dungeons/city-of-dalaran)), medium; Fansy lowers the barrier ([WoW-Pro](https://www.wow-pro.com/city-of-dalaran-guide-wow-forever/)), high. Alcaz Prison, Mason on the left of the last boss: [Mobalytics](https://mobalytics.gg/wow-forever/dungeons/alcaz-prison-complete-dungeon-guide-uncas), high. Hall of Thanes, the lever opens the door to Faldrim: [forg.gg](https://forg.gg/en/forever/dungeons/hall-of-thanes), medium. Nanaya in Shaper's Terrace is disputed: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Nanaya) against [LFCarry](https://lfcarry.com/guides/wow-forever-shapers-terrace).
- Scarlet Monastery, the torch of Fairbanks: [Icy Veins, Classic](https://icy-veins.com/wow-classic/scarlet-monastery-cathedral-dungeon-guide), high. Gnomeregan, the Clean Zone off The Dormitory: [MagicGameWorld](https://www.magicgameworld.com/?p=151151), high. Shadowfang Keep, Adamant by Rethilgore for the Horde and Ashcrombe for the Alliance: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Deathstalker_Adamant), high. Wailing Caverns, Skum between Pythas and Serpentis: [hcguides](https://www.hcguides.com/dungeons/wailing-caverns) and [Method](https://www.method.gg/wow-forever/dungeons/wailing-caverns), medium. Ragefire Chasm, any order: [Icy Veins, Classic](https://www.icy-veins.com/wow-classic/ragefire-chasm-dungeon-guide) and [Method](https://www.method.gg/wow-forever/dungeons/ragefire-chasm).
- No source found, to see in the game: Bael'Gar after the lock and the places of King Op, Krol'dok Gate, Dustwraith, Roogug, Lorgus, Sarevess and Maur; the players for the altar of Archaedas; the door of the Athenaeum in Dire Maul North; the source of the Crystalline Elements; the way down to Vitrix; whether one key serves the whole group. Sunken Temple and Dire Maul East were not checked again.

### Third check: what the second left out (2027-01-01)

No change of the live game after 23 December. Nothing was tried in the game. Simulations of [SixtySim](https://sixtysim.com/guides/) are of 25 December, with the casts of the best players in the logs; [Method](https://www.method.gg/wow-forever) of 30 December.

Classes:

- Combat Rogue, talents and Eviscerate in place of Rupture: [SixtySim](https://sixtysim.com/guides/rogue/combat/talents/) (the set of 41% of the best players; ours had 15% and did 3.4% less) and Method. High. Assassination without Rupture: the same simulation, and logs that leave no room for it: medium. Subtlety with Garrote: simulation, logs and Method, high. Slice and Dice in Subtlety: SixtySim shows no casts, Method wants it always up: kept. Combat with daggers, Backstab from behind: [Icy Veins](https://www.icy-veins.com/wow-forever/combat-rogue-melee-dps-pve-rotation-cooldowns-abilities) (9 December) and [Method](https://www.method.gg/wow-forever/class-guides/combat-rogue/rotation-and-playstyle), high.
- Melee Hunter in and out of melee, without a pet: [SixtySim](https://sixtysim.com/guides/hunter/survival/rotation/), the most played set of Survival (22%) and about 10% above ours, which stays as the easier way. Medium to high. The 8 seconds of Multi-Shot are deduced from the casts.
- Hamstring for Arms (5.4%, 3.5 a minute in the logs) and Magma Totem for Enhancement (7.7%, 1.4 a minute): SixtySim, medium to high. Its Enhancement list puts Stormstrike first and Flame Shock fifth: one simulation, not followed.
- Talents taken from the most played set of SixtySim (share of the best players): Marksmanship without a pet 40%, high; Restoration Shaman 66%, high; Bear for raids 24%, Protection Warrior 26%, Holy Priest 17%, medium. The Bear with more defence and the Warrior with more threat stay as second choices.
- Agree with ours: the talents of Arms, Shadow (48%), Feral Cat (43%), Elemental (9%, level with the first in the simulation), the split of the Protection Paladin (64%), the priority of Beast Mastery. Balance: the best players take 5 Dreamstate against our 2, level in the simulation, kept.
- Raid list of the Protection Paladin, Justice shoulders and feet: [Method](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats) (19 December) and [Icy Veins](https://www.icy-veins.com/wow-forever/protection-paladin-tank-pve-gear-best-in-slot) (16 December), medium: the shoulders have two IDs, 280929 and 280942. Protection Warrior: 16 of 17 as Method.
- Healers, most played sets of SixtySim of 25 December: Discipline with 5 Divine Fury (36%), high; Holy Paladin with Benediction, Conviction, Sanctified Judgement and Pursuit of Justice (17%), medium to high; second Restoration Druid with Insect Swarm (18%), medium. Judgement of the Holy Paladin for mana is read from the talent, not seen in casts: low to medium. No casts of healers and tanks are published there.
- Shots go on while the Hunter casts and stop only with movement: SixtySim and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-marksmanship-hunter-rotation/) (30 December), high. Agree with ours: the priorities of Balance, Marksmanship, Protection Warrior, Holy Priest and Restoration Shaman.
- Weapon oils: [Mobalytics](https://mobalytics.gg/wow-forever/guides/consumables) (21 December) and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/raid-consumables/) (24 December), high.

Dungeons and raids (CC = the page of the boss or dungeon on [Conquest Capped](https://conquestcapped.com/guides/wow-forever/), 28 to 30 December):

- Krol'dok Stronghold: Crushing Slam, CC and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/kroldok-stronghold/), high; the enrage of Zarmok at 30%, CC, medium; the Krol'dok Gate on the path left of Tunk's forge, CC (corrected on 24 December), medium to high.
- The Barrow Deeps: Mark of Chaos of Umbrinoth, CC and Warcraft Tavern, high; Spell Mantle, Assimilate and the pillars of Sonya, CC of 22 December, medium. The icons of those two are our choice: no source gives their IDs.
- Hyjal Summit: 20% more damage taken by Gharalis, [Mobalytics](https://mobalytics.gg/wow-forever) (13 December), medium; the 15 yards of the charge of The Wild King, CC, medium.
- Onyxia's Lair: four or five tanks and where to taunt from, CC, medium: the sources disagree on taunting.
- Shaper's Terrace: 8 yards of the charge, Nanaya every 25%, the crystals of Snowtalon, CC, medium; the lightning of Thunderhoof can be interrupted, CC and Mobalytics, high.
- Dire Maul East, Intense Pain and Spirit of Runn Tum, and the whole way: [games.gg](https://games.gg/world-of-warcraft/), written before the release from Classic: low to medium. Sunken Temple, order of the statues and of the six defenders, Jammal'an east and the Avatar west: [LFCarry](https://lfcarry.com/guides/temple-of-atal-hakkar-guide) (4 December) and MagicGameWorld (7 December), high and medium; Earthgrab Totem from LFCarry, its ID from Classic.

- The Barrow Deeps, Chillhowl, Tangleclaw (29 December), Ravus and Darlissa, Del'lynar (22 December): CC, medium.
- The Drowned City, Min'loth: our Drench and Deluge were exchanged, CC and ForeverDB, medium to high. Excavation Site and City of Dalaran: CC (28 and 29 December), medium. Hall of Thanes: CC and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/hall-of-thanes/), high.
- Agree with CC: Alcaz Prison, Blackmaw Hold, Ruins of Lordaeron (the eyes of its statue are green there, red in the older guides: our text says lit), Well of Sorrow, Khalith, Amethrax.
- Places, from the map points of OneForAll 6.23.0: Sarevess north-west of Ghamoo-ra and Roogug south-west of Ramtusk, high; Lorgus in the northern branches, one of his places, medium. The Athenaeum is past the prison of Immol'thar and opens with the Crescent Key from both wings: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Athenaeum_(Dire_Maul)), high.

Dungeon quests (CC = the quest page of the dungeon on Conquest Capped, 23 to 30 December):

- Elven Legends ends with Telmius Dreamseeker: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Elven_Legends) and CC, high. Alcaz Prison, Folkar after Katerina and the floorboard in the inn of Moonbrook: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/alcaz-island-prison-quests/), high.
- Stratholme, Scholomance, Blackrock Spire, Krol'dok Stronghold, Blackrock Depths, Zul'Farrak (5 resin and 8 papyrus): CC, medium, high where our guide of the dungeon says the same. Fetishes outside Sunken Temple: [Icy Veins](https://www.icy-veins.com/wow-forever/sunken-temple-quests), medium.
- Added: The Princess Saved? (4004) and the three steps of the Horde Paladin's charger in a dungeon (97179, 97182, 97185), from QuestieDB 1.1.20; what to do in them is that of the class guide. QuestieDB gives no one who starts 97183, so 97185 waits for 97182.
- Added after the review: 7501, 7507, 7509 and 7581, from QuestieDB 1.1.20, steps as in the class guides. 7508 starts from an object received with 7507, so 7509 waits for 7507. The scholars of the nine books (Kildrath, Mykos, Javon) are also from there; our walk named Lydros for all.
- Agree with ours: the Horde chain of Onyxia, Brooch of the Wardens, and the keys, [Method](https://www.method.gg/wow-forever) and CC, high.
- Not followed: CC keeps the quests of Orthas (84318, 84319, 84330) for the Alliance, QuestieDB names no side; Icy Veins gives lower levels for 92070, 92066 and 7066.
- Still without a source: the chest of 80411, Zum'rah's Head, how long Mother's Milk lasts, where the breastplate of 5127 lies, the lock of the Krol'dok Ogre Key.

Events, reputations, professions:

- Dates of 2027: the client's calendar, as on [ForeverDB](https://foreverdb.net/events). Winter Veil ends on 2 January at 6; Darkmoon Faire 4 to 11 January in Elwynn and 8 to 15 February in Mulgore; Lunar Festival 2 to 16 February; Love is in the Air 11 to 16 February. High. Level of the festival patterns and of the fishing line: ForeverDB and [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/events/lunar-festival/), high.
- Darkmoon tickets, where the hand-ins stop: [Wowhead](https://www.wowhead.com/forever/guide/darkmoon-faire-event-overview-guide) (30 December) and [Method](https://www.method.gg/wow-forever/the-darkmoon-faire-in-wow-forever-when-where-and-all-items), high. That tickets are the currency 515: the same pages, medium to high; the addon reads the item 19182 too.
- Argent Dawn: outdoor undead until Honored, the trash of the two dungeons until Revered: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-argent-dawn-reputation/) (30 December), [Icy Veins](https://www.icy-veins.com/wow-forever/argent-dawn-reputation-guide) (7 December) and ForeverDB, high. Timbermaw: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-timbermaw-hold-reputation/) (29 December). The statuette of The Watchers works once: [Conquest Capped](https://conquestcapped.com/guides/wow-forever/the-watchers-reputation/), high. Standing asked by the quests of the Argent Dawn, the Cenarion Circle and the Barkskin: ForeverDB and QuestieDB 1.1.20, medium to high.
- Gnolls in the escort of Lumina: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/The_Windshaper's_Wrath), medium. One spirit is enough for Mana Eater, the books start anywhere: high.
- Expert and Artisan trainers, the merchants of the three Expert books and the Engineering specialization: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/profession-trainers/) and ForeverDB, high. Materials of five leveling routes agree with ForeverDB.
- Still without a source: the recipes of the "Adaptive" series, the purple, white and yellow rockets (the Lunar Festival stays our assumption, to see from 2 February), the time a place takes to come back, catches an hour, the two new elders of the festival; King Op, the way down to Vitrix, whether one key serves the group, the way back from Gharalis.

## Class quests (2026-12-26)

Read on 2026-12-26 for the nine `ClassGuideQuests<Class>` files. Only facts were taken: the order of the quests, places, quantities, rewards, tactics. Every text is written for Viperium in Italian. Nothing was checked in the client.

- All classes: QuestieDB 1.1.17 (quests, requirements, places); [ForeverDB](https://www.curseforge.com/wow/addons/foreverdb) `ForeverDB-v2026.12.26.331-forever.zip` (rewards, creature levels, drop chances); the class quest pages and the Sunken Temple page of [Icy Veins](https://www.icy-veins.com/wow-forever/) and conquestcapped.com; [method.gg](https://www.method.gg/wow-forever) (all class quests, Dire Maul books); single quests on Wowhead Forever and db.icy-veins.com.
- Warrior: theclick.gg (Legacy of Valor); Warcraft Wiki (Cyclonian, The Affray). From Classic: Brutal armour and Ulag tactics, Quel'Serrar.
- Paladin: dailyrespawn.com, talentsforever.com, forg.gg, gamesteed.org, foreverbriefing.com, foreverchanges.pro, wow-boost.com (Orthas), warcrafttavern.com, Warcraft Wiki (A Lesson in Divinity, A Moon-Kissed Blade, Oi!, An Offering of Vengeance). Two pages put Nathanos at his Classic place (26.6 74.8); QuestieDB's was kept.
- Hunter: magicgameworld.com. That the third taming quest also teaches Call Pet and Dismiss Pet comes from Classic.
- Rogue: warcrafttavern.com (poisons, lockpicking), lfcarry.com (Ravenholdt), magicgameworld.com, Warcraft Wiki (The Syndicate Sting, The Eye of Bhossca, Astor Hadren, Tools of the Trade). The way to the Talisman of Kazdor and the use of the uniform have one guide and comments only.
- Priest: dailyrespawn.com. The chance of the courser gland is 80% in ForeverDB, 3 to 30 kills in the comments.
- Shaman: talentsforever.com, expcarry.com (Tempest's Weapons), forg.gg (totems), worstguidesever.com. The Skyborne flame lasts 5 or 6 minutes depending on the page, so the text says a few.
- Mage: foreverupgrades.com, dailyrespawn.com, conquestcapped.com (library books). QuestieDB does not give the quests 1884, 1944 to 1946 and 1960 to 1962 to the Skyborne; they are shown, because the one before is open to the whole Horde.
- Warlock: games.gg (Voidwalker of the Trolls), rankedboost.com and overgear.com (Dreadsteed), Warcraft Wiki (Dreadsteed, Bloodrobe, Incubus), warcrafttavern.com (Doomguard, from Classic).
- Druid: warcrafttavern.com, foreverspec.com (Great Cat Spirit), wow-forever.gg (Skyborne forms), wofwforever.com, foreverupgrades.com, dailyrespawn.com, Warcraft Wiki.
- Corrected places in `catalogues/quest_place_supplement.json`: 1712, 1714, 1954, 1960, 1961, 8249, 8251, 8256, 9362, 79360, 79361, 79364, 79366, 84318, 94434, 94440, 97184.
- Places of the enemies, objects and people named in the texts (2026-12-27): `ClassQuestPlaceData.lua`, generated from the same QuestieDB 1.1.17 export; towns and kinds of enemies through `catalogues/class_quest_places.json`. Those of Wisdom of the Guardians agree within four points with the [Wowhead page](https://www.wowhead.com/forever/quest=81924/wisdom-of-the-guardians).
- The rows "Prima", "Dove" and "Riuscito se" (2026-12-27): the Forever page of each quest on Wowhead with its players' comments, many of them older than Forever; Warcraft Wiki (Felhunter, Body and Heart, Trial at the Field of Giants, Rediscovering the Light); warcrafttavern.com (druid forms, taming); icy-veins.com (rogue, warlock and hunter quests); classicdb.ch (Alchemist Shop); magicgameworld.com (Felhunter). Where the comments disagree the text says what may happen, as for the count of Mana Eater. Inferred, with no page that says it, among others: the book quests start anywhere, staying close in the escort of Lumina, taming asks to stand still, the tooth of Orthas after the hammer. Nothing was checked in the client.
- Links in a font string of a plain frame: `ScrollingMessageFrame` of the client's interface code, read for behaviour only.

## Builds against players (2026-12-26)

Read on 2026-12-26 for facts only; every text is ours.

- conquestcapped.com, the `<spec>-pvp-stats` page of the 27 specializations: numbers for Arms, Beast Mastery, Survival, Combat, Assassination, Holy Paladin, the three Shaman builds, Frost, Affliction, Destruction and Balance; an order for the others. Editorial estimates by their author. The `-pvp`, `-pvp-talents` and `-pvp-rotation` pages for the seven new guides.
- altgearer.com/forever/pvp: 5% and 4% hit against players, no Resilience, 15 health for each Stamina.
- method.gg and warcrafttavern.com, Survival Hunter: at 60 only the builds that fight in melee.
- Talent strings checked against the client's trees (`ClassTalents.lua`).

## Item scores against the class guides (2026-12-26)

[WoWSims Forever](https://github.com/wowsims/forever) at 44b9325 (MIT): item runs (`Test*.results`), presets of Warrior, Rogue and Hunter, and the attack table, for weapon speed, the off hand and the chance to miss by level. Talent ranks and auras from the client data of build 1.60.1.71427 through wowforeverultimatecalculator (facts only). Method and numbers in `docs/research/gear/scoring/specialization-weights.md`.

## Kills without the combat log

Read on 2026-12-26 for behavior only; no code was copied.

- `PARTY_KILL` and `UNIT_DIED`, payloads and Forever availability: [warcraft.wiki.gg PARTY_KILL](https://warcraft.wiki.gg/wiki/PARTY_KILL), [UNIT_DIED](https://warcraft.wiki.gg/wiki/UNIT_DIED).
- `PARTY_KILL` works on the Forever client for own and group kills of creatures: [calderon/mapscout#253](https://github.com/calderon/mapscout/pull/253), tested in game by its author.
- A pet's blow fires no `PARTY_KILL`; statistic 1487 rises with it, counts creatures and is already new when `CRITERIA_UPDATE` and `UNIT_DIED` fire: [vBaustad/Grudgekeeper#60](https://github.com/vBaustad/Grudgekeeper/issues/60), one test of each case with a hunter on Forever 1.60.1 (2026-12-08). The pet's victim in that test was a player, not a creature.
- Creature names, GUIDs and IDs are secret in instances: [patch 12.0.0 API notes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes/notes); [KillDex](https://www.curseforge.com/wow/addons/killdex) states the same for Forever.
- The spell ID of an enemy's cast is a secret value on Forever: error report in [max-ri/Guidelime#184](https://github.com/max-ri/Guidelime/pull/184).

## Loot of bosses compared with the data

Read on 2026-12-26 for facts and behavior only; no code was copied.

- Encounter IDs of `EncounterData.lua`, with the creature of each fight: [DBM-Dungeons](https://github.com/DeadlyBossMods/DBM-Dungeons) (Party-Forever, Party-Vanilla) and [DBM-Vanilla](https://github.com/DeadlyBossMods/DBM-Vanilla) (Raids-Forever, Raids-Vanilla). Four fights without a creature there were matched by the name of the boss. Ogom (with Jammal'an), Verek (with Warder Stilgiss), Princess Moira (with the Emperor) and Ruuzlu (with Ukorz) fight beside a boss and were added on 2026-12-28 from the Classic fights; the loot of Ogom was seen under Jammal'an in the game. 67 of the 322 bosses of the addon, mostly rare ones and arena fighters, have no known encounter: only their loot window is compared.
- `GetLootSourceInfo` gives the creature of a body also inside a dungeon, and `C_LootHistory` names drops by the encounter of `ENCOUNTER_END`: [MaddisonM79/ryna_agent](https://github.com/MaddisonM79/ryna_agent/blob/HEAD/docs/forever-client-api.md), read in game by its author on 2026-11-20 and 2026-11-23.
- Payloads of `ENCOUNTER_LOOT_RECEIVED` and `LOOT_HISTORY_UPDATE_DROP`: client export of build 1.60.1.71139 (docs/FOREVER-API.md).

## Raids in the calendar (2026-12-26)

- Open since 2026-12-09: [Warcraft Tavern](https://www.warcrafttavern.com/forever/news/wow-forevers-first-raids-are-now-live/).
- Sizes, Barrow Deeps 10, Hyjal Summit 20, Onyxia's Lair 40: [Method](https://www.method.gg/wow-forever/wow-forever-raids-a-look-at-barrow-deeps-hyjal-summit-and-onyxias-lair) and [leprestore](https://leprestore.com/guides/world-of-warcraft-forever/wow-forever-raid-release-dates-sizes/), which agree.

## Items of the Cooking recipes

`RecipeOffers.lua` pairs 27 Cooking spells with their recipe items since 2026-12-26. [timesaver.gg](https://timesaver.gg/tools/wow-forever/professions/cooking) shows seven of them (5483, 5484, 20075, 21099, 6039, 13940, 12231). The other IDs are those of Classic; for all 27 the merchant of the route is among the sellers of that item in `RecipeSourceData.lua`. None was checked in game. Whether a recipe binds is read from the client (`GetItemInfo`), not listed here.

## Smelting

The bars of `ProfessionPairs.lua` (Mining needed, ore, yield), read on 2026-12-26: [Forever mining techniques](https://warcraft.wiki.gg/wiki/Forever_mining_techniques) and [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/professions/mining-leveling/). The recipes read in the game replace them. Bars that need a special forge are left out.

## Pictures of the zone maps (2026-12-27)

`ViperiumDB/MapOverlayData.lua` is written by `scripts/generate_map_overlays.py`. Sizes, positions and texture file IDs are facts of the client's tables (`WorldMapOverlay`, `WorldMapOverlayTile`); no code or image is copied. Packages read (SHA-256):

- [Veilmap](https://www.curseforge.com/wow/addons/veilmap/files/9203489) 1.1.0, GPL-3.0-or-later, generated from build 1.60.1.69913: `cb309f53ad8a89f51e281d53f0d95812d768c0c1ec7d2c970c2932df13748518`
- [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps/files/9275553) 1.60.25-forever, all rights reserved: `347b2fbe72ab0bf3ff9a9b8b88c8579295960428f73d60d2b2ba148b48d1cfae`
- [Mapsterpiece](https://www.curseforge.com/wow/addons/mapsterpiece/files/10639448) 0.31.4 of 2026-12-27, GPL-3.0, as a cross-check: `9ea0dbeb98bbfdbd775e13a1e5ec78f6ee198829f67f083181b13258491fa9f4`

Veilmap and Leatrix Maps give the same rows for all their 44 common maps; Mapsterpiece agrees on 43 and does not list Zephras Isle. Alterac Valley comes from Veilmap alone.

## Seguimi in a dungeon (read on 2026-12-27)

- Room names of Sunken Temple, encounter IDs and the place of each boss: compared with [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.0, file 10582947 (GPL-3; SHA-256 `8d8a954b7c051afbc3265217f04eef568a1517559b4f5bfd75024b6aacca779a`). Only names, IDs and relative places; no code, text or drawing was copied.
- `GetSubZoneText` in instances is read by that addon and by [Dungeon Map](https://www.curseforge.com/wow/addons/dungeon-map) 0.6.8. Seen in the game by the owner on 2026-12-27: it names "The Pit of Refuse", also on the balconies of the statues. The wiki lists no restriction: [GetSubZoneText](https://warcraft.wiki.gg/wiki/API_GetSubZoneText).
- `ENCOUNTER_START` and `ENCOUNTER_END` in a dungeon, and the readable source of a loot window: [ryna_agent](https://github.com/MaddisonM79/ryna_agent/blob/HEAD/docs/forever-client-api.md), read in game by its author. `BOSS_KILL` did not fire there.
- No position in instances: [C_Map.GetPlayerMapPosition](https://warcraft.wiki.gg/wiki/API_C_Map.GetPlayerMapPosition); in game by the author of [shortest-path-forever#1479](https://github.com/cjber/shortest-path-forever/issues/1479).
- The four ways out of the entrance hall of Sunken Temple. Coming in: left, spiral up to the Pit of Sacrifice; ahead left, stairs up to the Hall of the Cursed; ahead right, stairs down to the Hall of Serpents; right, spiral from the bottom of the Pit of Refuse. Two sources agree: the [Wowhead Forever guide](https://www.wowhead.com/forever/guide/the-temple-of-atalhakkar-dungeon-overview-location-rewards) (path on the right for the statues, second from the left for the defenders, then left for the dragons; clockwise on the ring) and the floor heights and path in DungeonJournal 4.0.2 and Dungeon Maps Navigation 2.9.8. By the floor plan both corridors ahead reach both the stairs up and those down. Facts only, no drawing or text copied. This corrects the guide of 2026-12-25, which sent to the left for Atal'alarion and west for the pit.
- Estimated position: the header notes of OneForAll 6.21.0 and Forever Dungeon Routes 1.8.0 (both GPL-3) describe the method and its limits.

Alcaz Prison (read on 2026-12-28, `GuideAlcazPrison` and `WalkAlcazPrison`; nothing tried in the game):

- Way through: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/alcaz-island-prison/) gives the turns (ahead Ca'zass, left Wrex, right The Questioner and the stairs, then left through the Maximum Security door and right). Compared with the points and the floor plan in [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`): every turn agrees. High certainty. Encounter IDs, the only named room and the relative places come from there; no code, text or drawing was copied. The scheme is ours, with the north at the top since 2026-12-30: that archive draws both floors with the north on the left and says so in the `frame` of each picture, as for the last map of Hyjal Summit (south at the top) and the flooded halls of The Drowned City (52 degrees). The portal of Alcaz Prison is then in the east.
- The addon puts Katerina at the crossing before the round hall, Warcraft Tavern and [Method](https://www.method.gg/wow-forever/full-quest-guide-for-alcaz-prison-in-wow-forever-how-to-get-and-complete-all-quests) in the room with Commander Folkar: the guide follows them. Mason Connery's cell in the last hall, on the left coming in, is from [WoW-Pro](https://www.wow-pro.com/alcaz-prison-guide-wow-forever/) alone: medium certainty.
- Fights: spell IDs from [Wowhead](https://www.wowhead.com/forever/guide/alcaz-prison-dungeon-overview-location-rewards); tactics also from [Icy Veins](https://www.icy-veins.com/wow-forever/alcaz-prison-guide), Method and Warcraft Tavern. That the dragon resists fire is from [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-alcaz-prison-guide/) and wowhandbook.com; the icon of the hounds' disease is our choice.

Floor plans of Zul'Farrak, Dire Maul, Blackmaw Hold, Shaper's Terrace, Uldaman, Krol'dok, Sunken Temple and Alcaz Prison (measured on 2026-12-29; nothing tried in the game):

- **Numbers of the client's maps behind the guides** (`ViperiumDB/GuideCharts.lua`, 2026-12-31): the floors and their uiMapID are in `Data/Nav.lua` of [Dungeon Maps Forever](https://www.curseforge.com/wow/addons/dungeon-maps-forever) 1.2.2; the twelve files of the upper floor of Blackrock Spire and the languages without the files (Italian, Russian, Spanish of Mexico) in [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, `Data/Floors.lua` and `MapView.lua`. Facts only; no picture or code was copied.
- **Rooms of the minimap** (`ViperiumDB/GuideRooms.lua`, `GuideRoomsClassic.lua`, 2026-12-31): the numbers of the client's pictures, where each lies on the floor and how it is turned are in `Data/Minimaps.lua` of [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2 (GPL-3, the file above), `DR.MinimapArt` and, laid north up, `DR.MinimapArtNorth`. Read as text by `scripts/generate_guide_rooms.py`. Facts only: no picture and no code. Checked offline on two rooms that OneForAll 6.21.0 carries (8113201 in The Hall of Thanes, 8112638 in the Festering Grotto): the ways of the guide cross them where they should.
- The client's own maps of the floors: 219 (Zul'Farrak), 220 (Sunken Temple), 230 and 231 (Uldaman), 235 to 240 (Dire Maul). Blackmaw Hold, Shaper's Terrace, Krol'dok and Alcaz Prison are new and were measured on the drawn maps of [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2. Only the course of roads and walls was measured and drawn again as lines; no picture is in the repository.
- Links between rooms, turns and doors: Warcraft Tavern, Icy Veins, Amazon Basin, TentonHammer and Almar's guides, besides those named for each dungeon.
- Low certainty: the exact place of the Krol'dok Gate, of Mason's cell, of Katerina and of Folkar.

Scholomance (read on 2026-12-28, `GuideScholomance` and `WalkScholomance`; nothing tried in the game):

- Way through: [Icy Veins, Classic](https://www.icy-veins.com/wow-classic/scholomance-dungeon-guide) gives the turns (bridge, stairs on the left, Kirtonos' balcony on the right of the first hall; then right Jandice, ahead Rattlegore, left the locked door; Ras at the far end of the Viewing Room, the stairs of the crypt on its left wall). [Warcraft Tavern, Forever](https://www.warcrafttavern.com/forever/guides/scholomance/) gives the six rooms: above, from the left, Polkelt, Krastinov, Malicia; below Illucia, Alexei, The Ravenian. Both agree with the points and rooms in [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2 (file 10659727, SHA-256 above). High certainty for the turns, none for the names of the rooms in the game. Encounter IDs, room names and relative places of bosses, Blood Steward and the four deeds come from there; no code, text or drawing was copied.
- [Icy Veins, Forever](https://www.icy-veins.com/wow-forever/scholomance-guide): Jandice, Marduk, Vectus and Ras are optional, the key comes from Rattlegore. That the students are neutral: [lfcarry](https://lfcarry.com/guides/wow-forever-scholomance) and Icy Veins, Classic.
- Warcraft Tavern alone speaks of a torch on the south wall that opens Jandice's room; the other sources only of the stairs. The guide says the stairs.
- Floor plan (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 306 to 309, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. The door of the Viewing Room is on the east of the crossing, with the Laboratory south and the crypt east of it: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/The_Viewing_Room) and Icy Veins, Classic, say the same. High certainty. Marduk is in the north-west corner in the data above, in the north-east one for Warcraft Tavern: the map keeps the first.

Uldaman (read on 2026-12-28, `GuideUldaman` and `WalkUldaman`; nothing tried in the game):

- Layout, room names, encounter IDs, relative places of bosses, altar, back entrance, Annora, Remains of a Paladin, urn and cache: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2 (file 10659727, SHA-256 above), read as data. Facts only: no code, text or drawing was copied. The caves between the rooms have no name there. High certainty for the turns, none for the names of the rooms in the game.
- Order and quest objects: [WoW-Pro](https://www.wow-pro.com/35-45-james-uldaman-instance-guide/) (topaz in an urn of the dwarves' room, ruby in the Shadowforge Cache of Galgann with four elite Ambushers, altar with four Stone Keepers), which corrects two lines of `DungeonQuestGuides`. The entrance hall and the paladin: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Necklace_Recovery,_Take_2). The staff: [Icy Veins, Forever](https://www.icy-veins.com/wow-forever/uldaman-guide).
- Annora: [Destructoid](https://www.destructoid.com/how-to-find-annora-in-wow-forever-and-uldaman-quests-guide/) gives the way from the back (north, east, south at the crossing) and that she appears once the scorpids are dead; level 35 and Enchanting 200 from [lfcarry](https://lfcarry.com/guides/wow-forever-uldaman-guide). High certainty.
- Three players for the altar of Archaedas: lfcarry; the [wiki](https://warcraft.wiki.gg/wiki/Hall_of_the_Crafters) asks three for the doors of the temple. Medium certainty. That killing the Stone Keepers opens the way is general knowledge of Classic.

Krol'dok Stronghold (read on 2026-12-28, `GuideKroldokStronghold` and `WalkKroldokStronghold`; nothing tried in the game):

- Way through: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/kroldok-stronghold/) gives the turns and the gate that opens with Zarmok. It agrees with the points in Forever Dungeon Routes 1.8.2, [WoW-Pro](https://www.wow-pro.com/kroldok-stronghold-guide-wow-forever/) and [InstanceGPS](https://www.instancegps.app/r/kroldok_stronghold). High certainty. No room has a name, and Bossman Toof has no encounter.
- The two doors of the Compound Key, behind Zarmok and the Krol'dok Gate on the path to the left of Tunk: [Destructoid](https://www.destructoid.com/how-to-get-the-compound-key-in-wow-forever-and-kroldok-stronghold-quests-order/?rp=4&rw=w&src=recirc) and [wow-boost](https://wow-boost.com/guides/wow-forever-kroldok-compound-key), both from Wowhead: medium certainty. The place of the gate on the map is our reading. Whether one key is enough for the group is not known.
- Kroog in the house to the left of Mugg's and the Centurions that start Toof: [Icy Veins](https://www.icy-veins.com/wow-forever/kroldok-stronghold-guide).

Maraudon (read on 2026-12-28, `GuideMaraudon` and `WalkMaraudon`; nothing tried in the game):

- Rooms, encounter IDs (422 to 429), places of the bosses, ways and jumps: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (the package named above). Only names, IDs and relative places; no code, text or drawing was copied.
- Floor plan (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 280 and 281, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. The drop to Celebras is on the west edge there. High certainty.
- Turns of the last part: [Icy Veins, Classic](https://www.icy-veins.com/wow-classic/maraudon-inner-wing-dungeon-guide) (first ramp, down to Gizlock; second ramp and bridge, right Landslide, left Theradras) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/maraudon/), which also gives the swim from Rotgrip to Gizlock. They agree with the points of the addon. That the drop is one way: [Method](https://www.method.gg/wow-forever/dungeons/maraudon).
- Quests: [Icy Veins](https://www.icy-veins.com/wow-forever/maraudon-quests) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/maraudon-quests/). The vial of Rot and Regret is filled in the water of Rotgrip (one says a geyser there). Veng is on the way to Razorlash for Icy Veins, beside the pool of Noxxion for the addon.
- Uncertain: whether the place of Celebras and the inner tunnels have a room name. The addon puts them outside every named room, [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Maraudon_(original)) lists Celebras under Poison Falls.

Lower Blackrock Spire (read on 2026-12-28, `WalkLowerBlackrockSpire`; nothing tried in the game):

- Room names, encounter IDs, floors and the place of each boss and quest object: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the archive above, whose route names aetherflask.com as its source. Only names, IDs and relative places; no code, text or drawing was copied.
- Floor plan (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 250 to 255, one set of coordinates for all, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. High certainty for the rooms. The way from Voone to the spiders (north-east corner of the hall, then around it) is read on the plan only, and no guide describes it: medium certainty.
- Order of the bosses: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/lower-blackrock-spire/) and [Icy Veins](https://www.icy-veins.com/wow-forever/lower-blackrock-spire-guide) (Omokk, Vosh'gajin, Voone down the ramp, Smolderweb, Urok, Zigris, Halycon and Gizrul, Wyrmthalak). Forever Dungeon Routes goes to Halycon before Zigris: they are at the two ends of one corridor, so the room decides.
- Forever Dungeon Routes puts Voone on two floors; the map of the game and the Sixth Tablet beside him say the lower one. Medium certainty. Bijou changes place.
- Turns in the captions are ours, read on the floor plans: medium certainty. The ramp from Vosh'gajin down to Voone and the landing of Urok past the spiders: also [Warcraft Tavern, Classic](https://warcrafttavern.com/wow-classic/guides/lower-blackrock-spire).
- Upper and Lower share instance 229, and "Hordemar City" is a room name of both (`DungeonLootModel.current`): the same archive.

Wailing Caverns, The Deadmines, Shadowfang Keep and Razorfen Kraul (read on 2026-12-28, `WalkWailingCaverns`, `WalkDeadmines`, `WalkShadowfangKeep`, `WalkRazorfenKraul`; nothing tried in the game):

- Room names, encounter IDs, relative places of bosses and quest objects, order: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the archive above, whose routes name aetherflask.com as their source. Only names, IDs and relative places, read as text; no code, text or drawing was copied. The schemes are ours. It has no room for Shadowfang Keep and Razorfen Kraul.
- Wailing Caverns: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/wailing-caverns/) and [Icy Veins, Classic](https://icy-veins.com/wow-classic/wailing-caverns-dungeon-guide) agree on Anacondra, west to Cobrahn, east to Pythas, the pool behind Verdan and the escort. Uncertain: Serpentis before Skum for the Tavern, after him for the addon and Icy Veins; the gap to jump is from the addon alone; the rare dragon is before Pythas for the addon, just past Skum for the Tavern.
- The Deadmines: [Warcraft Wiki, walkthrough of the original](https://warcraft.wiki.gg/wiki/The_Deadmines_walkthrough) (fork left Johnson, right Sneed; patrol after each boss; gunpowder and cannon; Cookie on the left of the ship).
- Shadowfang Keep: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/shadowfang-keep/) (the prisoner opens the courtyard; the stairs skip Razorclaw and Silverlaine) and [its quests](https://www.warcrafttavern.com/forever/guides/shadowfang-keep-quests/) (Vincent below the stairs, the Book of Ur in the hall of Fenrus).
- Razorfen Kraul: [WoW-Pro](https://www.wow-pro.com/24-29-james-razorfen-kraul-guide/) (order, energy barrier, Willix below Charlga) and [the quests of Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/razorfen-kraul-quests/). Roogug past Overlord Ramtusk: two players on the official forum ([one](https://us.forums.blizzard.com/en/wow/t/roogug-not-spawning-for-warrior-quest/2404475), [two](https://us.forums.blizzard.com/en/wow/t/brutal-armor-warrior-quest-roogug-not-in-rfk/2405598)) and the addon; the written guides still list him first.
- Floor plans (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 279, 291 and 292, 310 to 316, 301; 1002 x 668), with the places of the bosses and the routes of the same archive. The pictures were only looked at: none is in the package. High certainty, except Wailing Caverns: that map is of a later version of the dungeon and lacks the tunnels to Pythas and Skum. There the line follows the route and the widths are ours: medium certainty. The gate, the prisoner's cell and Vincent in Shadowfang Keep, the Disciple in Wailing Caverns and the cannon of The Deadmines are our reading: medium certainty.
- The links between the rooms were compared again on 2026-12-29 with the written guides below: no difference.

City of Dalaran, Ruins of Lordaeron, Excavation Site and Hall of Thanes (read on 2026-12-28, `WalkCityOfDalaran`, `WalkRuinsOfLordaeron`, `WalkExcavationSite`, `WalkHallOfThanes`; nothing tried in the game):

- Room names, encounter IDs, relative places of the bosses and of the ways between them: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the archive above, which calls its own routes approximate. Only names, IDs and relative places; no code, text or drawing was copied. The drawings are ours, north up. Medium certainty for the ways, none for the names of the rooms in the game.
- Order, turns and how the hidden bosses are woken: Warcraft Tavern on [Dalaran](https://www.warcrafttavern.com/forever/guides/city-of-dalaran/), [Lordaeron](https://www.warcrafttavern.com/forever/guides/the-ruins-of-lordaeron/), [Excavation Site](https://www.warcrafttavern.com/forever/guides/excavation-site-wetlands/) and [Hall of Thanes](https://www.warcrafttavern.com/forever/guides/hall-of-thanes/). They agree with the points above.
- Dalaran: Mana Devourer is by the Violet Hold for both (and for [Method](https://www.method.gg/wow-forever/dungeons/city-of-dalaran)); our guide had it in the sewers. Who lowers the barrier of Fel Ancient: Magus Fansy Goodbringer for the first two, Grindle Firespark for Method (October). The way up is a portal for one, a ramp for the other.
- Hall of Thanes: the door that opens with Plunder's death and the lever of the shortcut are only in Forever Dungeon Routes. Low certainty.
- Quest objects: Warcraft Tavern on the quests of [Dalaran](https://www.warcrafttavern.com/forever/guides/city-of-dalaran-quests/), [Lordaeron](https://www.warcrafttavern.com/forever/guides/the-ruins-of-lordaeron-quests/), [Excavation Site](https://www.warcrafttavern.com/forever/guides/excavation-site-wetlands-quests/) and [Hall of Thanes](https://www.warcrafttavern.com/forever/guides/hall-of-thanes-quests/).
- Floor plans (2026-12-29): the client has no map of these four. Roads and rooms are measured on the pictures of the same archive, drawn by a player and laid on the coordinates of the game, together with its routes; only looked at, none is in the package or was copied. Dalaran is turned back to north up, the sewers too. Medium certainty for the shapes, high for the places of the bosses. Leaving the sewers by the pipe in the south-east is from that route; the written guides say a pipe on the far side.

Stratholme (read on 2026-12-28, `GuideStratholme` and `WalkStratholme`; nothing tried in the game):

- Room names, encounter IDs, relative places of bosses, gates and ziggurats: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the package pinned under Alcaz Prison. No code, text or drawing was copied. The turns through the bastion follow its points: high certainty for the places, medium for the captions.
- Floor plan (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 317 and 318, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. High certainty for the streets and the bosses. The gate drawn between King's Square and Festival Lane is our reading: medium certainty.
- Keys, postboxes, Aurius, the order of the undead side and what follows Ramstein: Warcraft Tavern, [living side](https://www.warcrafttavern.com/forever/guides/stratholme-living/) and [undead side](https://www.warcrafttavern.com/forever/guides/stratholme-undead/), with their quest pages ([living](https://www.warcrafttavern.com/forever/guides/stratholme-living-quests/), [undead](https://www.warcrafttavern.com/forever/guides/stratholme-undead-quests/)); compared with Icy Veins ([living](https://www.icy-veins.com/wow-forever/stratholme-live-guide), [undead](https://www.icy-veins.com/wow-forever/stratholme-undead-guide)). The living page of Warcraft Tavern says it is based on Classic.
- The 45 minutes of Dead Man's Plea start at the gate of The Gauntlet (Warcraft Tavern). The 10 Plagued Flesh Sample are from there and from the same package; the addon said 20.
- Doubtful: whether the gate from Festival Lane to the undead side is open without the Key to the City. Icy Veins and Warcraft Tavern put Barthilas, who has the key, just past it; the package says that it is locked. The window says what opens it.

Dire Maul East, West and North (read on 2026-12-28, `GuideDireMaul` and `WalkDireMaul`; nothing tried in the game):

- Encounter IDs, relative places, ways and the doors in Feralas (`DungeonLootModel`, `portals`): [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the archive above. Only facts; the schemes are ours, north up.
- Steps: the Warcraft Tavern pages of [East](https://www.warcrafttavern.com/forever/guides/dire-maul-east/), [West](https://www.warcrafttavern.com/forever/guides/dire-maul-west/) and [North](https://www.warcrafttavern.com/forever/guides/dire-maul-north/) with their quest pages, Icy Veins for Forever ([West](https://www.icy-veins.com/wow-forever/dire-maul-west-guide), [North](https://www.icy-veins.com/wow-forever/dire-maul-north-guide)) and Classic, the Wowhead Classic strategies, games.gg and almarsguides. Many rest on Classic data: medium certainty.
- Tribute run: one more reward for each boss left alive, and the subzone names: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Dire_Maul_Tribute). Whether Forever gives those names in the game is unknown.
- The start of the tribute: Wowhead and games.gg go along the north wall past Kreeg asleep, Forever Dungeon Routes on the south side of the courtyard. The guide follows the first two.
- The place of the Athenaeum door in the north wing is not drawn: no source gives it exactly.

The Drowned City, Gnomeregan, Blackfathom Deeps and Razorfen Downs (read on 2026-12-28, `WalkDrownedCity`, `WalkGnomeregan`, `WalkBlackfathomDeeps`, `WalkRazorfenDowns`; nothing tried in the game):

- Room names, encounter IDs, the way and the place of each boss: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the archive above, which names aetherflask.com for the three Classic ones and written guides for The Drowned City (places approximate). Only names, IDs and relative places; no code, text or drawing was copied. The drawings are ours, north up.
- The Drowned City: turns, pearls and tablets from Warcraft Tavern ([guide](https://www.warcrafttavern.com/forever/guides/the-drowned-city/), [quests](https://www.warcrafttavern.com/forever/guides/the-drowned-city-quests/)). [LFCarry](https://lfcarry.com/guides/wow-forever-drowned-city) puts Dreadrise before Var'Taka and swaps two tablets: the order of the two does not matter, the tablets follow Warcraft Tavern.
- Gnomeregan: [Icy Veins, Classic](https://www.icy-veins.com/wow-classic/gnomeregan-dungeon-guide) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/gnomeregan/). The Sparklematic in The Clean Zone and the safe of Thermaplugg: general knowledge of Classic, the safe also in Forever Dungeon Routes.
- Blackfathom Deeps: [Icy Veins, Classic](https://icy-veins.com/wow-classic/blackfathom-deeps-dungeon-guide) and [Forever](https://www.icy-veins.com/wow-forever/blackfathom-deeps-guide), which has the four waves. Forever puts Sarevess south-west of Ghamoo-ra, Classic and Forever Dungeon Routes north-west: the map follows these. Lorgus Jett moves between three places.
- Razorfen Downs: [Icy Veins, Classic](https://www.icy-veins.com/wow-classic/razorfen-downs-dungeon-guide); the blue orb of The Coldbringer's Eye and Ambassador Malcin by the tents outside: [Icy Veins, Forever](https://www.icy-veins.com/wow-forever/razorfen-downs-quests).
- Maps drawn again on 2026-12-29 (three raids and these four dungeons): roads and rooms measured on the client's own maps, 1002 x 668, uiMapID 1029811 to 1029814 (Hyjal Summit), 1030521 to 1030523 (The Barrow Deeps), 248 (Onyxia's Lair), 1029701 and 1029702 (The Drowned City), 226 to 229 (Gnomeregan), 221 to 223 (Blackfathom Deeps), 300 (Razorfen Downs), with the places of the bosses of Forever Dungeon Routes 1.8.2. For the raids and The Drowned City the pictures are recreations that the archive carries, signed Santiago Reyes, not the client's. The pictures were only looked at: none is in the package. High certainty for the Classic floors, medium for the others; the pearls, the pillars, the safe, the braziers and the portal beside Nythus are approximate.
- Instance numbers of the three raids (249, 2981, 3052), read on 2026-12-31: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/InstanceID). The numbers it gives for nine new dungeons are those the addon already had. Not checked in the game.
- Connections checked on written guides: The Clean Zone lies beyond the upper level of The Hall of Gears and The Dormitory below it ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/The_Clean_Zone)); from Var'Taka one jumps down to the pool and goes clockwise, past the west passage, to the pirates (Warcraft Tavern, above); the first fork of Razorfen Downs leads to the Spiral of Thorns directly ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Spiral_of_Thorns)); Lorgus Jett is in the tunnels north of the way after Gelihast (Icy Veins, Classic, above).

## Dungeon quests (read on 2026-12-28)

`DungeonQuestGuides.lua` and `DungeonQuestFacts.lua`. Nothing was tried in the game.

- Objectives, who drops or holds the items, givers, levels and experience: [QuestieDB](https://www.curseforge.com/wow/addons/questiedb/files/10609295) 1.1.17 for Forever (GPL-3), the archive pinned under "Where quests are taken, done and handed in". Only facts were taken. The experience received by players wins over the published table; 69 of the 382 quests and prequests have none. The entrances in `DungeonEntrances` come from the same archive. Regenerate with `scripts/generate_dungeon_quest_facts.py --reference PATH_TO_ARCHIVE`.
- The Khans of Maraudon and their places: [Icy Veins](https://www.icy-veins.com/wow-forever/maraudon-quests). The drawing shows the order, not distances.
- Where things are inside the Classic dungeons and the warnings: general knowledge of Classic, not confirmed on Forever. To check first when a member reports a wrong step.
- `C_QuestLog.IsUnitOnQuest(unit, questID)` and `C_QuestLog.IsPushableQuest(questID)`: signatures of the [Warcraft Wiki](https://warcraft.wiki.gg/wiki/World_of_Warcraft_API), not verified on Forever. Without an answer the page leaves the party out.
- Quests to share (read on 2026-12-28): the Warcraft Wiki lists [QuestLogPushQuest](https://warcraft.wiki.gg/wiki/API:QuestLogPushQuest), [IsPushableQuest](https://warcraft.wiki.gg/wiki/API:C_QuestLog.IsPushableQuest) and [IsUnitOnQuest](https://warcraft.wiki.gg/wiki/API:C_QuestLog.IsUnitOnQuest) for Forever 1.60. `QuestLogPushQuest()` takes no argument: it shares the quest chosen with `C_QuestLog.SetSelectedQuest`. Not verified in the game; without them the button is not shown. `IsUnitOnQuest` was seen in the game (owner, 2026-12-28) to miss quests that party members had: its "no" is not used.
- DungeonJournal, named by the owner: the idea of a page for each quest. No code, text or picture was read or copied.

## Search outside the guild (read on 2026-12-28)

- [LFG - How It Should Be](https://www.curseforge.com/wow/addons/lfg-how-it-should-be) 1.9.24 and [LFG Forever](https://www.curseforge.com/wow/addons/lfg-forever) 2.9.0: what a player expects from the page (filters, zone, notes, messages, groups that miss a role, a pause between contacts) and which calls the client takes from an addon. Ideas only; no code, text or drawing was copied.
- [Guild LFG Forever](https://www.curseforge.com/wow/addons/guild-lfg-forever) 0.2.1: the search in the guild ends when the group is full.
- [CreateListing](https://warcraft.wiki.gg/wiki/API_C_LFGList.CreateListing) asks for a click of the player. Only characters of the same faction and kind of realm are found: [group finder guide](https://theforeverguides.com/dungeons/group-finder/).

The Barrow Deeps and Onyxia's Lair (read on 2026-12-28, `GuideBarrowDeeps`, `WalkBarrowDeeps`, `GuideOnyxiasLair`, `WalkOnyxiasLair`; nothing tried in the game):

- Room names, encounter IDs (3483 to 3491, 1084), places of bosses, entrances and doors, and the passages between them: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (the package named for Alcaz Prison), whose places come from public raid logs and the client's data. Facts only: no code, text or drawing was copied. The schemes are ours, north at the top.
- Which boss is near which entrance: [SideQuest](https://sidequest-guild.com/raid-guides/barrow-deeps/) and [wowforeverraid.com](https://wowforeverraid.com/barrow-deeps) agree with those places. High certainty. That Amethrax is reached only from the north is from the addon alone: medium certainty.
- Order of the five free bosses: ours, the shortest round on those passages. The sources agree that it is free.
- One Brooch is enough for the raid: [leprestore](https://leprestore.com/guides/world-of-warcraft-forever/wow-forever-barrow-deeps-raid-guide/). Reviving Sonya and "Show me the path, Priestess": SideQuest, leprestore, [games.gg](https://games.gg/world-of-warcraft/guides/world-of-warcraft-forever-barrow-deeps-raid-guide-bosses-entrances/).
- Onyxia's Lair: the course of the tunnel, the guards that come through it and their Blast Nova 1298428 are from the same addon; four Warders, one at a time, from [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/onyxias-lair/). No source gives the place of each Warder: ours are spaced along the tunnel.

Hyjal Summit (read on 2026-12-28, `GuideHyjalSummit` maps and `WalkHyjalSummit`; nothing tried in the game):

- Room names, encounter IDs (3337 to 3349), places of the bosses and the ways between them: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`), from the client's own data and a public raid log. Facts only: no code, text or drawing was copied. The schemes are ours, north at the top. They replace the maps of 2026-12-26.
- Three free wings, ramp under Bandalar after all three: the same addon, [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/hyjal-summit/) and [wowcalc](https://wowcalc.net/en/forever/guides/raids/hyjal-summit) agree. High certainty.
- North first, the portal to The Wild King beside Nythus, the flight near Tracker Stillwind and the three quests of Jereman: [Born to Tank](https://www.borntotank.com/dungeon-guides/hyjal-summit-raid) alone. Medium certainty; that the flight near Stillwind leads back to the crossroads is our reading of its map.
- Uncertain: that the jump into the shaft does no harm (deep water below), what starts the flight up from the platform of Gharalis, the last stretch to Elder Minderel. Forever Dungeon Routes says so itself.

Blackrock Depths (read on 2026-12-28, `GuideBlackrockDepths` and `WalkBlackrockDepths`; nothing tried in the game):

- Layout, room names, encounter IDs and the relative place of each boss: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`), from the client's own data. Facts only: no code, text or drawing was copied. The schemes are ours, north at the top.
- Floor plan: roads and rooms measured on the client's own maps of the two floors (uiMapID 242 and 243, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. High certainty for the roads and the bosses; the gates, the braziers, the Monument and the end of the bridge to the Black Forge are our reading: medium certainty.
- Way of the key: [Wowhead, Detention Block](https://www.wowhead.com/classic/cn/guide/blackrock-depths-detention-block-dungeon-strategy-wow-classic) gives the turns (west gate, at once right up the ramp, around the arena, left the bridge, right the Shrine, Domicile, far corner, far right door). [guided.news](https://guided.news/en/guides/wow-forever-blackrock-depths-what-an-arena-key-or-emperor-run-actually-covers/) for Forever agrees. High certainty.
- Out of the arena (corrected on 2026-12-28 after the owner's try in the game): west gate, ramp to the East Garrison, back along the upper ring of the spectators, out of it in the east, then left the bridge and right Loregrain. The Wowhead page above, [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/blackrock-depths/), [Magic Game World](https://www.magicgameworld.com/wow-forever-shadowforge-key-guide-how-to-complete-dark-iron-legacy/) and [an older walk](https://wuphonsreach.github.io/blog/worldofwarcraft/2010/09/18/wow-pyromancer-loregrain-via-ring-of.html) agree: high certainty. The stairs of the Shadowforge Lock go down for Warcraft Tavern and for wow-pro, "the big lock downstairs" (read on 2026-12-29): the text says down.
- "Clear each Warbringer Construct (NPC 8905) first" at Fineous Darkvire: the same Wowhead page of the Detention Block. High certainty for the creature, not tried in the game.
- The lock shuts the eastern giant door of the Highway and nothing opens it again: [Warcraft Wiki, Dark Iron Highway](https://warcraft.wiki.gg/wiki/Dark_Iron_Highway), a [player's report](https://tagn.wordpress.com/2021/01/07/blackrock-depths-and-love-potion-run-number-nine/) and the owner in the game (2026-12-28, the way to Bael'Gar closed). High certainty. That Bael'Gar can still be reached through the gates near the entrance is our reading of the plan, with the way back that Wowhead gives: medium certainty.
- Way of the emperor: [Wowhead, Shadowforge City](https://www.wowhead.com/classic/cn/guide/blackrock-depths-shadowforge-city-dungeon-strategy-wow-classic), [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/blackrock-depths/) and [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Blackrock_Depths_Regions). That the lock closes the gates of the Highway is from the wiki alone, which calls its page outdated: medium certainty. The exact place of the garrison door is our reading of the plan: medium certainty.
- Braziers north-east and south-east, torches of 5 minutes: [Icy Veins](https://www.icy-veins.com/wow-forever/blackrock-depths-guide). The kegs of Hurley: the sources place them differently, so the text gives no side.
- Way back after a wipe (2026-12-29): the same pages of Wowhead, Warcraft Tavern and Warcraft Wiki give the passages, with the key (two gates on the left, then the garrison) and without it (through the arena, whose gates are open after the event). No page speaks of the way back itself: that opened doors stay open is our assumption, medium certainty. Shadowforge City east and west of the Domicile are not joined for any of them.
- The bosses' tactics are those of the earlier guide.

Way back after a wipe in the other dungeons (2026-12-29): no new source. It is computed from the ways already drawn for each step. Our additions, on the plans of the guides: the ring of Zul'Farrak (its guide has the two sides), the west door of the courtyard in Dire Maul North, the gate of the undead side of Stratholme, the lift of Gnomeregan, the wings of Hyjal from the platform of Bandalar, the portal of the scepter in Maraudon. Medium certainty, not tried in the game.

Shaper's Terrace (read on 2026-12-28, `GuideShapersTerrace` and `WalkShapersTerrace`; nothing tried in the game):

- Room names, encounter IDs, the relative place of each boss and the item of The Dark Crystal: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`), which calls its stops approximate. Facts only: no code, text or drawing was copied. "Regrowth Vestibule" and "The Tribunal of Ages" are names of the terrain data, perhaps of Un'Goro outside. King Op's place is from there alone: low certainty.
- Way through: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/shapers-terrace/) and [wowforever.be](https://wowforever.be/guides/dungeons/shapers-terrace/guide/) give the same clockwise loop, the four panels, the 15 crystals in one bag and the fall out of the dungeon south of the lake. [Mobalytics](https://mobalytics.gg/wow-forever/dungeons/the-shaper-s-terrace-complete-dungeon-guide-uncas) puts Snowtalon in the north-east; the others in the north-west, which the guide follows.
- Nanaya: [Icy Veins](https://www.icy-veins.com/wow-forever/shapers-terrace-guide) wants the four summoned bosses dead; Forever Dungeon Routes says that the crystals alone count and Vitrix can be left. The window asks for all four and never forbids to pass one over.
- The direct way from Vitrix down through the tar to the yellow panel is our reading of the paths in Forever Dungeon Routes: medium certainty.
- Tactics: Icy Veins, Warcraft Tavern, [Method](https://www.method.gg/wow-forever/dungeons/shapers-terrace) and [Bulwark Guides](https://bulwarkguides.com/wow-forever/dungeons/shapers-terrace-guide/). Quests: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/shapers-terrace-quests/). It has the four quest crystals drop from the bosses, our earlier note has them on the ground: the captions only name the place.

Upper Blackrock Spire (read on 2026-12-28, `GuideUpperBlackrockSpire` and `WalkUpperBlackrockSpire`; nothing tried in the game):

- Layout, room names, encounter IDs and the relative place of each boss, of the Darkstone Tablet and of the door of Dragonspire Hall: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`). Facts only: no code, text or drawing was copied.
- Floor plan (2026-12-29): roads and rooms measured on the client's own maps (uiMapID 1002297 for the top floor; the two floors below are drawn on those of the lower part, 254 and 255, with the same coordinates, 1002 x 668), with the places of the bosses from the data above. The pictures were only looked at: none is in the package. High certainty for rooms and bosses. The seven side rooms are the only ones around Dragonspire Hall, as many as the runes. The eggs, the tablet and the Father Flame are placed by us: approximate.
- Way through: [Wowhead, Classic](https://www.wowhead.com/classic/cn/guide/upper-blackrock-spire-ubrs-dungeon-strategy-wow-classic) gives the turns (seven runes, west wall of the Rookery and the ramp, east ramps to the arena, south gate, left up the ramp and right into The Furnace, The Beast east, the throne west). They agree with the plan above: high certainty. The door on the left of the entrance: Warcraft Tavern and [Conquest Capped](https://conquestcapped.com/guides/wow-forever/wow-forever-upper-blackrock-spire-guide/).
- What starts the fights: [Icy Veins](https://www.icy-veins.com/wow-forever/upper-blackrock-spire-guide), [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/upper-blackrock-spire/) and Conquest Capped. They differ on Rend (jumping down, or talking to Nefarius on the balcony), on the waves of Solakar (5 or 6) and on the players at the altar (3 or 5): the texts keep to what holds in both cases, except the jump, which two sources give.
- The room name "Hall of Blackhand" is above the Rookery in the plan, and also the entrance hall in the [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Hall_of_Blackhand): no step goes by it alone.
- Awbee near The Furnace, Pip Quickwit after skinning The Beast, the tablet and the eggs in the Rookery: [Conquest Capped, quests](https://conquestcapped.com/guides/wow-forever/wow-forever-blackrock-spire-quests/).
- The bosses' tactics are those of the earlier guide.

Zul'Farrak (read on 2026-12-28, `GuideZulfarrak` and `WalkZulfarrak`; nothing tried in the game):

- Encounter IDs, the relative place of each boss, the ways between them and that no room has a name: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`). Facts only: no code, text or drawing was copied. The schemes are ours, north at the top.
- The ring: right of the plaza Theka, Antu'sul and Zum'rah, left the pool, both to the pyramid: [Icy Veins, Classic](https://icy-veins.com/wow-classic/zul-farrak-dungeon-guide). Weegli before Bly: the same page, [Icy Veins, Forever](https://www.icy-veins.com/wow-forever/zulfarrak-guide) and [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/zulfarrak/). High certainty.
- Executioner's key, the cave of Antu'sul, the tablet on Theka's terrace: [WoW-Pro](https://wow-pro.com/?p=751).
- Sources differ on who dies first at the foot of the stairs: Nekrum (Icy Veins, Wowhead, wow.gg) or Sezz'ziz (WoW-Pro). The guide says Nekrum. They also differ on Dustwraith, near the pool or between the graveyard and the stairs: the maps leave him out.

Blackmaw Hold (read on 2026-12-28, `GuideBlackmawHold` and `WalkBlackmawHold`; nothing tried in the game):

- Layout, room names, encounter IDs and the relative place of each boss, of Moontouched Wanderer and of Gortek: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, file 10659727 (GPL-3; SHA-256 `396306d8d6bc608ffa0359a6f42334c02d23784e77ed9771b6d4d8030952e3ef`), whose own notes call the stops approximate. Facts only: no code, text or drawing was copied. The schemes are ours, north at the top. Only the valley and the grotto have room names; inside the hold there are none.
- Way through: [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/blackmaw-hold/) and [Destructoid](https://www.destructoid.com/blackmaw-hold-route-in-wow-forever-and-how-not-to-miss-a-boss/) give the same turns (left, tree trunk, south to Bramblesnap, wall on the right to Bloodmane, ramp, right, the hole). They agree with the points above: high certainty. The jump from the ledge with a slow fall is in all three. That the valley road reaches the bridge without the thicket is from Destructoid and [Mobalytics](https://mobalytics.gg/wow-forever/dungeons/blackmaw-hold-complete-dungeon-guide-uncas): medium certainty.
- Totems of Ursol and Ursoc: Destructoid, [Warcraft Tavern, quests](https://www.warcrafttavern.com/forever/guides/blackmaw-hold-quests/) and [Icy Veins, quests](https://www.icy-veins.com/wow-forever/blackmaw-hold-quests). The place of Ursoc on the map is approximate.
- Fights: the pages above, [Icy Veins](https://www.icy-veins.com/wow-forever/blackmaw-hold-guide), [Method](https://www.method.gg/wow-forever/dungeons/blackmaw-hold) and [wow.gg](https://wow.gg/guides/blackmaw-hold). They exchange the effects of Crimson Wrest and Nightmare Detonation: the guide follows Mobalytics and Warcraft Tavern. The place of Sabella No-Eyes is in none of them.
- Maps and advice by role (read on 2026-12-30, facts only): [Vi.ki](https://wowforever.vi.ki/blackmaw-hold) (the jump ends in water, Purge no longer strips buffs), Warcraft Tavern, [Timesaver](https://timesaver.gg/blog/wow-forever-blackmaw-hold-guide), Destructoid, [forg.gg](https://forg.gg/en/forever/dungeons/blackmaw-hold) (what is on each of the six floors), [Wow Forever Tour](https://www.wowforevertour.com/dungeons/blackmaw-hold/). Our maps are original: their proportions follow the drawn maps in Forever Dungeon Routes, no picture was copied.

Ragefire Chasm, the Stockade and the Scarlet Monastery (read on 2026-12-28, `WalkRagefireStockade` and `WalkScarletMonastery`; nothing tried in the game):

- Places of the bosses, rares and quest books, room names, encounter IDs (444 to 450, 2732 to 2735, 2756 to 2760), portals and maps of the four wings: [Forever Dungeon Routes](https://www.curseforge.com/projects/1735098) 1.8.2, the package above, whose route names aetherflask.com as its source. Facts only: no code, text or drawing was copied. The maps are ours, north up.
- Way through: Warcraft Tavern, Forever, for [Ragefire Chasm](https://www.warcrafttavern.com/forever/guides/ragefire-chasm/), [the Stockade](https://www.warcrafttavern.com/forever/guides/the-stockade/), [Graveyard](https://www.warcrafttavern.com/forever/guides/scarlet-monastery-graveyard/), [Library](https://www.warcrafttavern.com/forever/guides/scarlet-monastery-library/), [Armory](https://www.warcrafttavern.com/forever/guides/scarlet-monastery-armory-dungeon-map-location-bosses/) and [Cathedral](https://www.warcrafttavern.com/forever/guides/scarlet-monastery-cathedral-dungeon-map-location-bosses/). Vorrel Sengutz is in the Chamber of Atonement: [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Vorrel_Sengutz).
- The sources disagree on Ragefire: Warcraft Tavern goes back from Oggleflint and takes Jergosh before Bazzalan, Forever Dungeon Routes goes on in a ring and jumps from Bazzalan down to Jergosh. The walk follows the second; the kills decide, so any order works. Maur Grimtotem is with Oggleflint for the first and among the troggs beside him for the second.
- Uncertain: the room names in the game, whether the client still gives the position at `PLAYER_LEAVING_WORLD`, the torch that opens the room of Fairbanks (Forever Dungeon Routes only).
- Floor plans (2026-12-29): roads, rooms and cells measured on the client's own maps (uiMapID 213, 225 and 302 to 305; 1002 x 668), with the places of the bosses above. The pictures were only looked at: none is in the package. High certainty; the place of Maur Grimtotem is approximate.

## Discord access and files read during the game (read on 2026-12-28)

- [Discord protocol routes](https://gist.github.com/Awoocado/8877e637afcdd848990cbc3f6737d4d3), unofficial: `discord://discord.gg/<code>` joins the server from the program; `discord://-/invite/<code>` is reported as unreliable. Discord documents neither. Not tried on a PC.
- [Discord OAuth2](https://docs.discord.com/developers/topics/oauth2): PKCE with S256, exchange without a client secret, "Public Client" to renew. [User](https://docs.discord.com/developers/resources/user) and [Guild](https://docs.discord.com/developers/resources/guild) resources: scopes, and the widget with anonymous identifiers and at most 100 members. [Account linking](https://docs.discord.com/developers/discord-social-sdk/development-guides/account-linking-with-discord) lists `http://127.0.0.1/callback` for the desktop; that a port may follow is not written there.
- [wow-ai](https://github.com/chelinho139/wow-ai/blob/main/docs/ARCHITECTURE.md), read for behaviour only, no code copied: on Forever `C_AddOns.LoadAddOn` reads the file of a LoadOnDemand addon from disk at that moment, once for each session, and only addons present at the start of the game are known. Not verified by us in the game.
- [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) and [Blizzard EULA](https://www.blizzard.com/en-us/legal/fba4d00f-c7e4-4883-b8b9-1b4500a402ea/blizzard-end-user-license-agreement), section 1.C.

## Wearing a piece and the zones of the guild (read on 2026-12-29)

`Platform:wear`, `RosterReader`. Nothing was tried in the game by us. Behaviour only: no code or text was copied.

- [C_Item.EquipItemByName](https://warcraft.wiki.gg/wiki/API_C_Item.EquipItemByName): `(itemInfo [, dstSlot])`, on Forever since 1.60.1, without a note about protected or combat use. The older [EquipItemByName](https://warcraft.wiki.gg/wiki/API_EquipItemByName) picks the piece up instead of putting it on when it is called in combat (since 3.3.0), so Viperium never calls it there.
- [GearMenu](https://www.curseforge.com/wow/addons/gearmenu-rg) 3.0.0 for Forever changes pieces out of combat: the call works for addons. High certainty, still to see in our own page.
- [C_Club.GetMemberInfo](https://warcraft.wiki.gg/wiki/API_C_Club.GetMemberInfo): `zone` may be missing, and is secret while the client locks the chat. [GetGuildRosterInfo](https://warcraft.wiki.gg/wiki/API_GetGuildRosterInfo): the zone is the sixth value. Both on Forever since 1.60.1.
- [C_GuildInfo.GuildRoster](https://warcraft.wiki.gg/wiki/API_C_GuildInfo.GuildRoster): a request less than ten seconds after another is ignored.
- [Broker TinyGuild](https://www.curseforge.com/wow/addons/broker-tinyguild) 1.4.2 for Forever shows the zones of the members online: high certainty that the client gives them.

## Answers to an invitation and clicks on the items (read on 2026-12-29)

`RecruitContacts`, `Widgets`. Nothing was tried in the game by us. Behaviour only: no code or text was copied.

- [UI_ERROR_MESSAGE](https://warcraft.wiki.gg/wiki/UI_ERROR_MESSAGE): the names of the sentences of an invitation, `ERR_GUILD_INVITE_S` (it has left) and `ERR_ALREADY_INVITED_TO_GUILD_S` among them. The words are read from the client, never written by us. That the first one arrives with `CHAT_MSG_SYSTEM` on Forever is not proved, so an invitation counts also after ten seconds without a refusal.
- [C_BattleNet.GetAccountInfoByGUID](https://warcraft.wiki.gg/wiki/API:C_BattleNet.GetAccountInfoByGUID): `isFriend`, on Forever since 1.60.1.
- [IsModifiedClick](https://warcraft.wiki.gg/wiki/API_IsModifiedClick): the actions `CHATLINK` and `DRESSUP`, on Forever since 1.60.1.
- `HandleModifiedItemClick` is a function of the interface, not of the client: the wiki has no page for it. [A discussion of the official forum](https://us.forums.blizzard.com/en/wow/t/fizzlemizz-handlemodifieditemclick/2228116) uses it for the items of the bags. High certainty for Forever, still to see.
- That a panel of the game does not open from an addon in combat comes from [one message of a forum](https://wowinterface.com/forums/showthread.php?p=337659): low certainty, and the addon waits all the same.

## Soft reserve and hard reserve (read 2026-12-31)

How the guilds of Classic reserve the loot, used for the rules and the layout, no code or assets taken: [softres.it explained by Method](https://www.method.gg/wow-classic/how-to-use-softres-it-for-your-raids-in-wow-classic-soft-reserve-hard-reserve-explained), [Wow Forever Raid](https://wowforeverraid.com/soft-reserve), [OXM](https://oxm.gg/soft-reserve), [Warcraft Maps](https://warcraftmaps.com/raids/soft-reserve), [Guild Manager](https://guildmanager.app/games/wow-forever/soft-reserves), the addons [LootReserve](https://www.curseforge.com/wow/addons/lootreserve) and [Raid Loot Roller](https://www.curseforge.com/wow/addons/raid-loot-roller). The starting numbers for each raid are ours.

Loot of the raids that is not equipment, read on 2026-12-31: [Method](https://www.method.gg/wow-forever/all-wow-forever-phase-1-raid-loot-hyjal-summit-the-barrow-deeps-and-onyxias-lair) (class books, set pieces, mount, shards, recipes of The Barrow Deeps); the recipes of the common enemies also from `catalogues/recipe_source_supplement.json`. For 279309 and 279314 our recipe table already names The Barrow Deeps; 279296, 279304, 279312, 279313, 279316 and 279321 are deduced, from the same enemies as 279319 or from neighbouring IDs. Not checked in game.

## Names of the items in the guides of the app

Read on 2026-12-31 for `catalogues/guide_item_names.tsv`: the English names of the items that the guides cite by number, from the database of [WoWSims Forever](https://github.com/wowsims/forever) (`assets/database/db.json`, SHA-256 `81bab733659c6fa77777e84db8840d54cd33c574d2b03cdb64b7f70e274c31d0`) and, for those it lacks, from the package of ForeverDB 2026.12.26.331 described above. Names only. The addon takes them from the client, so they are used only by `scripts/generate_app_guides.py`; not compared with the client.

## Handing out the loot of a raid (read 2026-12-31)

- Client calls as the interface of the `forever` branch of Gethe/wow-ui-source (1.60.1.71619) and its Blizzard API documentation name them: `C_PartyInfo.GetLootMethod`, `SetLootMethod`, `GetLootThreshold`, `GetMasterLootCandidate`, `GiveMasterLoot`, `GetLootSlotLink`, `GetLootSourceInfo`, `RandomRoll`, `RANDOM_ROLL_RESULT`, `TRADE_ACCEPT_UPDATE`, `issecretvalue`. **None was called in the real game yet**: whether an addon may read the line of `/roll` is the first thing to try (TESTING.md, "Loot of a raid").
- How addons of the same kind behave (list of the body, raid warnings, timed roll, reserves) was only looked at from outside; no code or art was taken.
- The pictures `LootSigns.tga`, `LootRing.tga` and `LootDie*.blp` are our own vector shapes in `scripts/loot_art/`.

## Expertise and the other ratings in WoW Forever

Read on 2026-12-31.

- [Method, itemization updates](https://www.method.gg/wow-forever/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more): Blizzard's BlizzCon panel, expertise in place of weapon skill.
- [MaxDPS, stat caps](https://maxdps.com/forever/stat-caps): client tables of build 1.60.1.71619. The conversions of hit, crit, haste, expertise, dodge, parry and block agree with ours. Its parry cap of 16.5% does not agree with the 14% of WoWSims Forever and Icy Veins.
- [Icy Veins, Protection Warrior](https://www.icy-veins.com/wow-forever/protection-warrior-tank-pve-stat-priority): expertise caps of 6.5% and 14%, page of 2026-12-20.
- WoWSims Forever, item database: of 7,901 items, expertise on 72 (42 from raids), block rating on 28, parry on 23, haste on 12.

## What the client refuses to an addon (read 2027-01-01)

`GameWindows`, `ChoiceList`, `BlockedSweep`, docs/ADDON-RULES.md, `catalogues/restricted_*`. Behaviour only: no code was copied.

- Interface code of the `forever` branch of [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac), 1.60.1 (71619): `MainActionBarFrame.lua` (the refused call), `FrameControlsManager.lua`, `InputBindingManager.lua`, `SecureHelper.lua`, and Blizzard's API documentation with its flags `HasRestrictions` and `IsProtectedFunction`. Only names of functions are in our lists.
- Names of the functions of the client: [Ketho/BlizzardInterfaceResources](https://github.com/Ketho/BlizzardInterfaceResources), branch `forever`, `bac2728`, 1.60.1 (71139), one build older.
- [Warcraft Wiki, restricted functions](https://warcraft.wiki.gg/wiki/Category:API_functions/restricted): the kinds of limit and 200 of 239 names, for every version of the game. [Secure execution and tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting). [C_Map.OpenWorldMap](https://warcraft.wiki.gg/wiki/API:C_Map.OpenWorldMap): opens the map without tainting it, out of combat.
- The same refused function in other addons: [Questie 7968](https://github.com/Questie/Questie/issues/7968) (quest details), [Questie 7899](https://github.com/Questie/Questie/issues/7899), [RaidLedger 29](https://github.com/tg123/RaidLedger/pull/29), [Offhand 84](https://github.com/N4UX-GIT/Offhand-DualMonitor/issues/84) (traced with `issecurevariable`, corrected in the game), [Skillup Forever 441](https://github.com/cjber/skillup-forever/pull/441) (menus), [Polestar 95](https://github.com/fitzforge/polestar/pull/95) (frames made inside the client's windows) and [Polestar 151](https://github.com/fitzforge/polestar/pull/151) (chat commands). [Official forum](https://us.forums.blizzard.com/en/wow/t/native-controller-ui-%E2%80%94-addon-taint-broken-ignore-button-lua-errors-and-proposed-source-code-fix/2440041): many addons, no answer of Blizzard.
- Rules: [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534), [EULA](https://www.blizzard.com/en-us/legal/fba4d00f-c7e4-4883-b8b9-1b4500a402ea/blizzard-end-user-license-agreement) revised on 2024-03-21, [Combat Philosophy and Addon Disarmament](https://news.blizzard.com/en-us/article/24246290/combat-philosophy-and-addon-disarmament-in-midnight) (written for Midnight), [layers](https://massivelyop.com/2026/11/23/world-of-warcraft-forever-moves-to-eliminate-targeted-layer-swapping/) (an article, 2026-11-23).
