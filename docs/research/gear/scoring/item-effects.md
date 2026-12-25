# Value of item effects (engine version 10)

- **Scope/build:** WoW Forever 1.60.1; item and spell facts from build 1.60.1.71427, read on 2026-12-25.
- **Evidence:** Third-party client export (read only), published proc rates, simulated tests. **NOT RUN** on Forever.
- **Provenance:** Sources below. No table or code was copied into the addon; the corpus stays outside the repository.
- **Search keys:** proc PPM enchant ignored Use cooldown Equip Chance on hit average uptime partial estimate

## Rules

| Line | Value |
|---|---|
| Enchant, permanent or temporary, on either item | Ignored: the same one can go on the other item. The stats are read from the item's own link without the enchant |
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
| How a proc per minute turns into a chance per hit | [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute) |
| Weapon procs: 1 PPM is the most common of the 64 published rates (34 of them) | [Item export](https://github.com/mattjcr/wowforeverultimatecalculator/tree/eccc6dd8f6cd66a9c0b893dae55e0493837548a2/data/forever/1.60.1.71427) |

One proc per minute is an assumption for the weapons whose rate nobody published.

## Coverage

Dungeon catalogue: 387 of 2,232 equippable items carry an effect that is not a plain stat. Before, all 387 were incomplete; now 222 are settled and 165 stay open. The 165 are mostly reactions ("when struck"), procs on spells with no stated chance, summons, heals and absorbs, and class-specific effects; 15 effects have no English text in the export. The count assumes a two-minute cooldown for "Use:" lines, because the export has none.

Item set bonuses are still not valued.
