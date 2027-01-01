# Value of item effects (engine version 20)

- **Scope/build:** WoW Forever 1.60.1; item and spell facts from build 1.60.1.71427, read on 2026-12-25.
- **Evidence:** Third-party client export (read only), rates and summons measured in combat logs by WoWSims, assumptions of this addon, simulated tests. **NOT RUN** on Forever.
- **Provenance:** Sources below. No table or code was copied into the addon; the corpus stays outside the repository.
- **Search keys:** proc PPM enchant ignored Use cooldown Equip Chance on hit average uptime partial estimate summon heal absorb relic pet weapon skill

## Rules

| Line | Value |
|---|---|
| Enchant, permanent or temporary, on either item | Ignored: the same one can go on the other item. The stats are read from the item's own link without the enchant |
| "Equip:" with a permanent bonus | In full, unless the item already carries that stat |
| Percent bonuses | Level-60 rating equivalent (hit 10, crit 14, haste 10, dodge 12, parry 15, block 5) |
| "Use:" with a duration | Amount x duration / cooldown (tooltip, else `GetSpellBaseCooldown`, else `ItemEffectRates`, else 5 minutes, the most common one) |
| "Chance on hit:" of a weapon | At the measured rate of the weapon (`ItemEffectRates`), else two procs per minute: damage as weapon DPS, bonuses for their share of the time |
| Bonuses tied to a place, a time or a creature type | Only the part that always works |
| Damage that spells may set off ("chance on harmful spell cast") | Once per minute, as spell damage: 3.5 points for each damage per second |
| Damage that attacks may set off | Once per minute, as attack power: 14 points for each damage per second (as weapon DPS when a weapon carries it) |
| Damage that needs no blow and no spell of the wearer: "Use:" damage, a creature called to fight, an effect that goes off by itself | `strike`: per cooldown or once per minute, 14 points for each damage per second. It counts once, as the attack power or the spell damage of the same worth (3.5 points), whichever the build values more |
| Mana from attacks or spells that hit | Once per minute; not for healers |
| Damage to who strikes the wearer | Tanks only, as attack power: one blow every 2 seconds, one in five blocked |
| Damage added to every spell or melee blow | In full; a swing of 2.5 seconds when the weapon is not known |
| Certain critical strikes for some seconds, a critical strike below a share of health | The part of the time they last |
| Control, movement, threat, stealth, professions | Known, worth nothing to the score |
| One creature type or school of magic, death, a single blow, use outside a fight | Known, worth nothing to the score |
| Creature called to fight | Measured damage of a summon where known, else 0.65 damage per second for each level, after armor, while it stays |
| Healing, absorption, less damage taken, less attack power on the target | `survival`: 1.6 Stamina for each damage per second avoided or healed |
| Lower armor on the target | Share of the wearer's physical damage: armor / 9,000 of twice the weapon DPS |
| "+N physical damage taken" on the target | N for each swing, for the copies that stay up |
| One spell of a class | What it saves or adds at the cost, amount and cast rate written in `ItemEffectSpells` (or `ItemEffectEstimates` for a line of its own), only for the role that uses it; control and movement spells are worth nothing |
| Aura for the whole party | Its value for the wearer |
| Bonus that each blow or cast takes away | Its average while it lasts |
| Faster casts, more damage or healing in percent | Share of 250 spell damage, 300 melee damage or 300 healing per second |
| Slower attacks on the target | Share of 100 damage per second that reach a tank |
| Pet damage | Share of 70 damage per second, Hunter and Warlock only |
| Weapon skill | 0.1% hit for each point |
| Mana when struck, ranged damage taken, a random potion, dispels, bonuses while bleeding | Known, worth nothing to the score |
| Anything else | Left open: no number, and the item sorts after the others |

Attack speed, and hit or critical of one attack kind, count only for a model that attacks that way.

## Rates

| Fact | Source |
|---|---|
| Rates of 258 items, cooldowns of 241 | [WoWSims Forever database](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/assets/database/db.json) (MIT) |
| Dragon's Call: 4.5 per minute, then 45 seconds; 665 damage a summon | [EV-0021](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/docs/evidence/EV-0021-dragons-call-tablet-and-shield-hits-level-57.md) |
| Blackblade of Shahram: one per minute, weights of the six spells | [EV-0125](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/docs/evidence/EV-0125-blackblade-of-shahram-rate-and-spells.md) |
| Skeleton of Book of the Dead: 60 damage per second before armor at level 60 | [EV-0217](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/docs/evidence/EV-0217-book-of-the-dead-summoned-skeleton.md) |
| Cannonball Runner: six shots of 112 damage | [EV-0288](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/docs/evidence/EV-0288-cannonball-runner-scarlet-cannon.md) |
| Matron's Call: 3.75 per minute, then 45 seconds | [EV-0307](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/docs/evidence/EV-0307-rumination-matrons-call-eskhandar-set-and-venomclasp.md) |
| Cost, amount, cooldown and duration of 31 class spells, highest rank at level 60 | [WoWSims Forever spell data](https://github.com/wowsims/forever/blob/44b93251ed00ea124a97bd594558ca24acac310a/sim/core/spelldata/spells_auto_gen.go) (MIT); how often each is cast is an assumption of ours |
| Eluvi'tor 25 Spirit, Truesilver Champion 175 absorbed: numbers the export does not print | Same database and spell data |
| How a proc per minute turns into a chance per hit | [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute) |

Two procs per minute is the most common measured rate of a weapon and stands for the weapons nobody measured; one per minute is an assumption for the "Equip:" effects without a rate. So are the numbers at the top of `ItemEffectEstimates.lua` (time between kills, heals and casts, mana spent, pet damage, value of a damage avoided), the blows a tank takes and blocks and the swing of 2.5 seconds: choices of this addon, to be corrected with what members see in play. The 3.5 seconds are the cast that gains the whole spell damage ([Spell power coefficient](https://warcraft.wiki.gg/wiki/Spell_power_coefficient)); 14 attack power are one damage per second ([Attack power](https://warcraft.wiki.gg/wiki/Attack_power)).

## Limits by item level (engine version 15)

- A summoned creature deals 39 damage per second at level 60; a lower one the square of its share of 60, less 2% for each level its target has over it. The Dog Whistle (level 30) is worth 16 attack power, half of the Mechanical Dragonling.
- An average nobody measured is worth at most 0.5 points of stats for each item level (a rare trinket has 0.43, an epic one 0.55). On a weapon it adds at most 30% of the weapon's own damage. Items with a measured rate are not limited.
- The known cooldown of an item comes before the one the client reports.
- When the client gives an effect line without text, or with one the rules cannot read, a known item takes its value from `ItemEffectValues.lua`. Generate it again after any change of the rules.

## Coverage

Dungeon catalogue: 387 of 2,232 equippable items carry an effect that is not a plain stat. Before, all 387 were incomplete; 3.11.0 settled 222, 3.12.0 306, and now all 387 are settled. 13 effect lines have no text in the client, so nothing is shown or read for them.

All equippable items of the export: 1,161 of 1,228 with an effect are settled (772 before), raids, player versus player, crafts, reputations and quests included. The 67 still open are items of older clients (engravings, "Deprecated", "OLD", tests) and a few toys.

Second reading, 2027-01-01: the texts of the WoWSims Forever tooltips at e9a5db4 (`assets/database/tooltips.json`) for the 1,075 effects of the equippable items up to level 60. They write an amount as a range ("375 to 625 mana") where the first export had one number, and 45 lines stayed open because of it: a range is now worth its middle. Eleven more were of new items or toys. Now none is open. What the client itself writes is not seen: both forms are read. The set bonuses were read again from the same file: no set is missing and no value is wrong.

## Cost in game

A line is read once, when the item is read, and the value is cached with the item; a comparison never parses text. The rules are looked up by the first word of the line, so more rules do not mean more work: reading takes about 0.04 milliseconds a line on the development machine, no more than before the rules for raid items. Not measured in game.

## Item set bonuses

`ViperiumDB/ItemSetBonuses.lua` lists 209 sets (those with at least two equippable pieces in the export) and what each number of pieces is worth. A one-off script reads each bonus text with the rules above; 401 of 660 bonuses need nothing else. The other texts were estimated one by one with the same assumptions (`ItemEffectEstimates`, `ItemEffectSpells`), plus:

| Bonus | Assumption |
|---|---|
| Energy, rage | 6 damage for a point of energy, 8.5 for a point of rage |
| Rates of 38 bonuses | WoWSims Forever database, `setBonusProcRates`; else once per minute |
| "Increased Defense +N" | N defense, as on items |
| 1% less dodged or parried | 10 expertise rating |
| Spirit of Eskhandar (1% of blows, 2 minutes) | 9 damage per second, half of what a creature that is always free to strike would deal; the logs do not measure it |
| Shorter cooldown of a damage or healing spell | The casts gained |
| Longer control, range, movement, one creature type | Worth nothing to the score |

Seven bonuses have no number and count as nothing: The Gladiator at four pieces (its rate depends on nearby allies) and the two Inquisition sets (1940, 1941), whose texts name spells of another season.

The comparison counts different pieces worn before and after one replacement. It does not plan several pieces together.
