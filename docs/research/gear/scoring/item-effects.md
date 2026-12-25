# Value of item effects (engine version 11)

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
| Damage that spells may set off ("chance on harmful spell cast") | Once per minute, as spell damage: 3.5 points for each damage per second |
| Damage that attacks may set off, "Use:" damage | Once per minute, or per cooldown, as attack power: 14 points for each damage per second (as weapon DPS when a weapon carries it) |
| Mana from attacks or spells that hit | Once per minute; not for healers |
| Damage to who strikes the wearer | Tanks only, as attack power: one blow every 2 seconds, one in five blocked |
| Damage added to every spell or melee blow | In full; a swing of 2.5 seconds when the weapon is not known |
| Certain critical strikes for some seconds, a critical strike below a share of health | The part of the time they last |
| Control, movement, threat, stealth, professions | Known, worth nothing to the score |
| One creature type or school of magic, death, a single blow, use outside a fight | Known, worth nothing to the score |
| Anything else | Left open: no number, and the item sorts after the others |

Attack speed, and hit or critical of one attack kind, count only for a model that attacks that way.

## Rates

| Fact | Source |
|---|---|
| How a proc per minute turns into a chance per hit | [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute) |
| Weapon procs: 1 PPM is the most common of the 64 published rates (34 of them) | [Item export](https://github.com/mattjcr/wowforeverultimatecalculator/tree/eccc6dd8f6cd66a9c0b893dae55e0493837548a2/data/forever/1.60.1.71427) |

One proc per minute is an assumption for the effects whose rate nobody published. So are the blows a tank takes and blocks and the swing of 2.5 seconds: choices of this addon, to be corrected with what members see in play. The 3.5 seconds are the cast that gains the whole spell damage ([Spell power coefficient](https://warcraft.wiki.gg/wiki/Spell_power_coefficient)); 14 attack power are one damage per second ([Attack power](https://warcraft.wiki.gg/wiki/Attack_power)).

## Coverage

Dungeon catalogue: 387 of 2,232 equippable items carry an effect that is not a plain stat. Before, all 387 were incomplete; version 3.11.0 settled 222 and left 165 open; now 306 are settled and 81 stay open. The 81 are mostly summons, heals and absorbs, effects on the target's armor or attack power, bonuses of one class spell, and weapon skills; 15 effects have no English text in the export. The count assumes a two-minute cooldown for "Use:" lines, because the export has none.

Item set bonuses are still not valued.
