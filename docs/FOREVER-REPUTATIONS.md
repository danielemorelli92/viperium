# WoW Forever reputations for the Horde

Reviewed 22 December 2026 for Forever 1.60.1. This is the source record of `Viperium/ReputationGuide.lua` (data) and `Viperium/ReputationText.lua` (Italian texts). The guide texts are our own; facts come from the public guides below. **Nothing here has been checked in the game client yet**: gains, quest IDs, vendor positions and reward standings need the in-game checks in TESTING.md.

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

## Choices and open points

- The `low` and `high` levels are Viperium's judgement of when a reputation is worth the time, from the levels of its quests and rewards. The sources do not publish them as ranges. Cenarion Circle uses 55, the level of its Silithus quests.
- Nightclaw Druids belongs to a zone sold with a paid pack, so it is suggested only to a character that already has reputation there.
- Steps whose NPC is inside a camp, a cave or a dungeon show the camp or entrance, or no position when none is published.
- Alliance-only factions and the four Horde cities are left out: the cities rise with normal questing and their mount rewards are not a guide of their own.
- One-time deliveries without a checked quest ID are passed over once the standing already exceeds what they give.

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
