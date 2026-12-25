# Value of enchants and item effects (engine version 10)

- **Scope/build:** WoW Forever 1.60.1; item, enchant and spell facts from build 1.60.1.71427, read on 2026-12-25.
- **Evidence:** Third-party client export (read only), published proc rates, simulated tests. **NOT RUN** on Forever.
- **Provenance:** Sources below. No table or code was copied into the addon; the corpus stays outside the repository.
- **Search keys:** enchant proc PPM Crusader Fiery Weapon Use cooldown Equip Chance on hit average uptime partial estimate

## Rules

| Line | Value |
|---|---|
| Enchant already in `GetItemStats` (the bare item reads differently) | Nothing added |
| Enchant not in `GetItemStats` | Its own tooltip line, or the table by enchant ID when the line is only a name |
| "Equip:" with a permanent bonus | In full, unless the item already carries that stat |
| Percent bonuses | Level-60 rating equivalent (hit 10, crit 14, haste 10, dodge 12, parry 15, block 5) |
| "Use:" with a duration | Amount x duration / cooldown (tooltip, else `GetSpellBaseCooldown`) |
| "Chance on hit:" of a weapon | One proc per minute: damage / 60 as weapon DPS, bonuses x duration / 60 |
| Bonuses tied to a place, a time or a creature type | Only the part that always works |
| Control, movement, threat, stealth, professions | Known, worth nothing to the score |
| Anything else | Left open: no number, and the item sorts after the others |

Attack speed, and hit or critical of one attack kind, count only for a model that attacks that way.

## Rates

| Fact | Source |
|---|---|
| Crusader 1 PPM, Fiery Weapon 6, Lifestealing 6 | [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute) |
| Crusader +100 Strength for 15 seconds, about 1 PPM on Forever | [Destructoid](https://www.destructoid.com/how-to-get-the-crusader-enchant-in-wow-forever-and-is-it-worth-it-for-400g/) |
| Fiery Weapon 40 damage; Lifestealing 30; published Crusader rates 0.96 to 1.5 | [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/enchants/weapon/) |
| Weapon procs: 1 PPM is the most common of the 64 published rates (34 of them) | [Item export](https://github.com/mattjcr/wowforeverultimatecalculator/tree/eccc6dd8f6cd66a9c0b893dae55e0493837548a2/data/forever/1.60.1.71427) |

One proc per minute is an assumption for the weapons whose rate nobody published.

## Coverage

Dungeon catalogue: 387 of 2,232 equippable items carry an effect that is not a plain stat. Before, all 387 were incomplete; now 222 are settled and 165 stay open. The 165 are mostly reactions ("when struck"), procs on spells with no stated chance, summons, heals and absorbs, and class-specific effects; 15 effects have no English text in the export. The count assumes a two-minute cooldown for "Use:" lines, because the export has none.

Enchants: 246 rows; 190 get a value, 21 are worth nothing to the score, 35 stay open. Lines were rebuilt from the exported stats, so the exact client wording is still to be seen in game. Percent enchants are among the 35 only because the export gives no line for them.

Item set bonuses are still not valued.
