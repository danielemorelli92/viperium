# Value of item effects (engine version 12)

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
| Damage that attacks may set off, "Use:" damage | Once per minute, or per cooldown, as attack power: 14 points for each damage per second (as weapon DPS when a weapon carries it) |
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
| One spell of a class | What it saves or adds at the cast rate written in `ItemEffectEstimates`, only for the role that uses it |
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
| How a proc per minute turns into a chance per hit | [Procs per minute](https://warcraft.wiki.gg/wiki/Procs_per_minute) |

Two procs per minute is the most common measured rate of a weapon and stands for the weapons nobody measured; one per minute is an assumption for the "Equip:" effects without a rate. So are the numbers at the top of `ItemEffectEstimates.lua` (time between kills, heals and casts, mana spent, pet damage, value of a damage avoided), the blows a tank takes and blocks and the swing of 2.5 seconds: choices of this addon, to be corrected with what members see in play. The 3.5 seconds are the cast that gains the whole spell damage ([Spell power coefficient](https://warcraft.wiki.gg/wiki/Spell_power_coefficient)); 14 attack power are one damage per second ([Attack power](https://warcraft.wiki.gg/wiki/Attack_power)).

## Coverage

Dungeon catalogue: 387 of 2,232 equippable items carry an effect that is not a plain stat. Before, all 387 were incomplete; 3.11.0 settled 222, 3.12.0 306, and now all 387 are settled. 13 effect lines have no text in the client, so nothing is shown or read for them.

All equippable items of the export, old and unused ones included: 772 of 1,228 with an effect are settled and 456 stay open. They come from raids, player versus player, crafting and quests, or are not obtainable.

Item set bonuses are still not valued.
