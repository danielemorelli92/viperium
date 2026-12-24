# WoW Forever reputations for the Horde

Reviewed 22 December 2026, rewards reviewed again 23 December 2026, for Forever 1.60.1. This is the source record of `Viperium/ReputationGuide.lua` (data) and `Viperium/ReputationText.lua` (Italian texts). The guide texts are our own; facts come from the public guides below. **Nothing here has been checked in the game client yet**: gains, quest IDs, vendor positions and reward standings need the in-game checks in TESTING.md.

## How the data is used

- Standings, level, professions and completed quests come from the client. A faction the client gives no row for is shown as "Da iniziare" at the published starting standing (Neutral unless the table says otherwise).
- "Consigliate ora" needs all of: the level range below, an open step, and a reward this character can still use. Recipes count only for a profession the character has. Reputations earned only in battlegrounds rank lower; an outgrown one is a last resort.
- `gain` is the base reputation of one completion. The number of completions left is an estimate: racial or event bonuses and reductions change it. A step without a published value shows no number.
- Item names, icons and tooltips come from the client by item ID.

## Factions

| Faction | ID | From level | Main sources |
|---|---|---|---|
| Durotar Supply and Logistics | 2587 | 10 | [Forever commerce notes](FOREVER-COMMERCE.md), [Wowhead][aca] |
| Ratchet, Booty Bay, Gadgetzan, Everlook | 470, 21, 369, 577 | 15, 30, 40, 50 | [Icy Veins][steamwheedle], [Conquest Capped][steamwheedle2] |
| Powderfuse | 2827 | 36 | [RankedBoost][rb], [Conquest Capped][cc] |
| Warsong Outriders, The Defilers, Darkspear Raiders, Frostwolf Clan | 889, 510, 2798, 729 | 10, 20, 30, 51 | [Icy Veins][iv], [RankedBoost][rb] |
| Earthen Ring | 2787 | 48 | [Icy Veins][iv], [RankedBoost][rb] |
| Timbermaw Hold | 576 | 45 | [Icy Veins][iv], [RankedBoost][rb] |
| Thorium Brotherhood | 59 | 48 | [Conquest Capped][thorium], [RankedBoost][thorium2] |
| Argent Dawn | 529 | 50 | [Icy Veins][iv], [RankedBoost][rb] |
| Barkskin Burrow | 2747 | 54, starts Hostile | [Icy Veins][barkskin], [Conquest Capped][barkskin2] |
| Cenarion Circle | 609 | 55 | [RankedBoost][cenarion], [ExpCarry][ec] |
| Guardians of Hyjal | 2765 | 54 | [Conquest Capped][hyjal], [ExpCarry][ec] |
| The Watchers | 2819 | 60 | [Wowhead][watchers] |
| Nightclaw Druids | 2758 | 10, Zephras Isle | [Icy Veins][nightclaw], [Conquest Capped][nightclaw2] |
| Gelkis Clan Centaur, Magram Clan Centaur | 92, 93 | 30, start at Neutral 2,000 | [Icy Veins][clans], [Conquest Capped][clans2], QuestieDB (quests) |
| Ravasaur Trainers | 630 | 58 | [Conquest Capped][ravasaur], QuestieDB (quests) |

## Rewards: what was checked and what is missing

Item IDs come from the vendor stock and item pages of the [Icy Veins Forever database][db], the per-faction guides above and, for the level versions of the battleground items, the public Classic item data ([wow-classic-items][classic]) compared by name and ID with the Forever vendor lists. Where the two disagreed (Defiler's Mail and Plate Girdle, level 28) the Forever list was used.

| Faction | Rewards | Checked against |
|---|---|---|
| The Defilers | all sold items | full stock of Rutherford Twing in the Forever database |
| Darkspear Raiders | all sold items, plus the tabard | full stock of Creeg Bothunk. The level 28 versions exist in the database but are not in that stock |
| Frostwolf Clan | all sold items | full stock of Jekyll Flandring |
| Nightclaw Druids | all 48 recipes, the pet and the mantle | full stock of Vayn Moongaze |
| Cenarion Circle | 24 new recipes, Herb Bag, two cloak formulas | full stock of Mishta, Vargus, Aendel Windspear and Kania |
| Cenarion Circle, tailoring | Sylvan Shoulders, Crown and Vest, Gaea's Embrace, Satchel of Cenarius | [client data 1.60.1](https://warcraftmaps.com/factions/cenarion-circle) with Mishta as the seller; [Wowhead Forever](https://www.wowhead.com/forever/item=22312/pattern-satchel-of-cenarius) agrees on the Satchel (Tailoring 255 here, 300 in Classic) and [Out of Games](https://outof.games/realms/forever/item/22772-pattern-sylvan-shoulders/) on the Shoulders. For Sylvan Crown the first page is the only source that names the seller |
| Argent Dawn | all sold items, plus Dawnbringer Shoulders and the Chromatic Mantle | full stock of Quartermaster Miranda Breechlock |
| Warsong Outriders | all listed items | guides only: the page of Kelm Hargunth's stock could not be read |
| Thorium Brotherhood | 31 recipes | guides only: the database shows no stock for Lokhtos |
| Guardians of Hyjal | tabard, Seed Pod, quest recipes, Seal of Armorcrafting | full stock of Rhylin Stonethorn, guide for the quests |
| Ratchet, Booty Bay, Gadgetzan, Everlook, Powderfuse, Earthen Ring, Barkskin Burrow, The Watchers, Timbermaw Hold, Durotar Supply and Logistics | complete per guide | Icy Veins guides; Gishah's stock for DSL |

Left out because no source confirms them for Forever:

- **Formula: Enchant Shield - Law of Nature** (Timbermaw Hold, Revered, item 228982): [Wowhead Forever](https://www.wowhead.com/forever/item=228982/formula-enchant-shield-law-of-nature) marks it as not available to players.
- Wicked Smoothie (Durotar Supply and Logistics): the reputation it needs is not confirmed.
- Hyjal armor recipes learned with a Seal of Armorcrafting: no item IDs published.

Taken from RankedBoost although other sources name no seller or doubt it: **Jagged Obsidian Shield** (22219) and **Obsidian Mail Tunic** (22221) from Lieutenant General Andorov in Ruins of Ahn'Qiraj, **Icebane Gauntlets** (22704) and **Icebane Breastplate** (22703) from Quartermaster Miranda Breechlock.

Prices (`ReputationPrices.lua`) are for one piece, before the discount of the standing, and shown with "circa" until a merchant shows the real one. Recipes use the vendor price of the Forever client, the rest RankedBoost. Left without a price:

- no source: Durotar Supply and Logistics, Guardians of Hyjal, Ravasaur Trainers, Nightclaw Mantle, the rewards of Thorium Brotherhood added in Forever (229008, 229009), and the cloaks, weapons, tomes, bandages and part of the gloves and shoulders of the Darkspear Raiders;
- the middle levels of the Warsong and Defilers rewards, for which RankedBoost prints only the lowest and the highest price;
- Darkspear Voodoo Seal: the page asks more for the level 33 version (11g 84s) than for the level 48 one (3g 45s), so the two look exchanged.

Barkskin Burrow asks for Deadwood Tribal Beads (5 to 25) and the centaur clans for Carved Centaur Totems (15 at Honored, 60 at Exalted). The client also has a money price for some of those recipes; only the tokens are shown.

The standing of the Warsong Gulch bandages (Friendly here) differs between guides.

"Per me" follows the class with the same rule as Avventure › Bottini (the armor type worn from level 40, the weapons the class can train). A trinket's classes come from the client's tooltip. Recipes count for the professions the character has. An item needing a higher level or skill stays listed with that requirement.

## Complete guides

`Viperium/ReputationJourney.lua` and `Viperium/ReputationJourneyText.lua` were written on 23 December 2026 from the guides linked in this page and the other per-faction guides of the same sites. Where they agree the guide says it plainly. Where they do not:

| Subject | What the guides say | What Viperium does |
|---|---|---|
| Cloth hand-ins of the four goblin towns | repeatable only below Neutral | first step, closed at Neutral (it was wrongly shown as always repeatable) |
| Goblin town pirates | stop at Honored in one guide, at Revered in another | counts them to Revered and says to check |
| Encrypted Twilight Text (Cenarion Circle) | the repeatable hand-in is disabled; the first one is disputed | not suggested, with a note |
| Powderfuse | no repeatable source; the known quests give about 2,200 points, less than Friendly needs | says so and lists the quests |
| Clear the Forest! (Warsong Outriders) | one guide only, 1,000 points a day | listed as reported by one guide |
| Vanndar Stormpike (Frostwolf Clan) | 350 points in one guide, recently lowered in another | listed with the doubt |
| Bosses of Barrow Deeps (The Watchers) | 700 points in one guide, no figure in the others | listed as reported by one guide |
| Unsullied Owl Statuette (The Watchers) | repeatable in one guide, once in another | listed with the doubt |

| Kills of the rival centaur clan | they count to the end of Friendly in most guides; Icy Veins gives no limit | counts them to Honored |
| Shen'dralas quests of the centaur clans | the quest log asks to keep Honored; the database says Friendly | locked until Honored |
| Price of the Whistle of the Venomhide Ravasaur | not confirmed | no price shown |

The one-time quests of the goblin towns, Powderfuse, Argent Dawn and Cenarion Circle were rebuilt on 2026-12-23 from QuestieDB's Forever data (quests open to the Horde, not repeatable, not seasonal, not of a class). Its values were compared with Wowhead Forever on a sample and agree; the guides used before gave 75, 150, 250, 350 or 500 points where the game now gives 25 to 200. A quest that rewards several goblin towns is listed under the one it rewards most.

The quest lists of the goblin towns and of the reputations marked `partial` are not complete: the page says so. Quests without a published ID cannot be checked in the quest log and are listed apart.

## Choices and open points

- The `low` and `high` levels are Viperium's judgement of when a reputation is worth the time, from the levels of its quests and rewards. The sources do not publish them as ranges. Cenarion Circle uses 55, the level of its Silithus quests.
- Nightclaw Druids belongs to a zone sold with a paid pack, so it is suggested only to a character that already has reputation there.
- Steps whose NPC is inside a camp, a cave or a dungeon show the camp or entrance, or no position when none is published.
- Left out because nothing useful can be bought or the content is not out: Hydraxian Waterlords, Zandalar Tribe, Brood of Nozdormu, Windshapers, Bolder'ok Clan, Cenarion Scouts, Ravenholdt, Syndicate, Bloodsail Buccaneers, Shen'dralar, Darkmoon Faire.
- Alliance-only factions and the four Horde cities are left out: the cities rise with normal questing and their mount rewards are not a guide of their own.
- One-time deliveries without a checked quest ID are passed over once the standing already exceeds what they give.

[clans]: https://www.icy-veins.com/wow-forever/gelkis-magram-centaur-reputation-guide
[clans2]: https://conquestcapped.com/guides/wow-forever/wow-forever-gelkis-magram-reputation/
[ravasaur]: https://conquestcapped.com/guides/wow-forever/ravasaur-trainers-reputation/
[db]: https://db.icy-veins.com/wow-forever/npcs/15126
[classic]: https://www.npmjs.com/package/wow-classic-items
[aca]: https://www.wowhead.com/forever/guide/azeroth-commerce-authority-reputation-professions
[watchers]: https://www.wowhead.com/forever/guide/reputation/the-watchers-quests-quartermaster-rewards
[iv]: https://www.icy-veins.com/wow-forever/reputations-overview
[steamwheedle]: https://www.icy-veins.com/wow-forever/steamwheedle-cartel-reputation-guide
[steamwheedle2]: https://conquestcapped.com/guides/wow-forever/wow-forever-steamwheedle-reputations/
[barkskin]: https://www.icy-veins.com/wow-forever/barkskin-burrow-reputation-guide
[barkskin2]: https://conquestcapped.com/guides/wow-forever/wow-forever-barkskin-burrow-reputation/
[nightclaw]: https://www.icy-veins.com/wow-forever/nightclaw-druids-reputation-guide
[nightclaw2]: https://conquestcapped.com/guides/wow-forever/wow-forever-nightclaw-druids-reputation/
[hyjal]: https://conquestcapped.com/guides/wow-forever/wow-forever-guardians-of-hyjal-reputation/
[thorium]: https://conquestcapped.com/guides/wow-forever/wow-forever-thorium-brotherhood-reputation/
[thorium2]: https://rankedboost.com/world-of-warcraft/forever/reputation/thorium-brotherhood/
[cenarion]: https://rankedboost.com/world-of-warcraft/forever/reputation/cenarion-circle/
[rb]: https://rankedboost.com/world-of-warcraft/forever/reputation/
[cc]: https://conquestcapped.com/guides/wow-forever/wow-forever-reputations/
[ec]: https://expcarry.com/wow-forever-reputations-guide
