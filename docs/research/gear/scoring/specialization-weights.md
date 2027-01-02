# Item weights for every Forever specialization (engine version 17)

- **Scope/build:** WoW Forever 1.60.1; talent trees from client 71346 (cross-checked with 71309), weight sets checked 2026-12-24.
- **Evidence:** one public weight set per specialization, one public simulation for melee Survival. No in-game measurement.
- **Provenance:** the sources below. Talent spell IDs are bare client facts; no code or table was copied.
- **Search keys:** specialization talents tree weights Arms Fury Protection Holy Beast Mastery Marksmanship Survival melee Assassination Combat Subtlety Discipline Shadow Elemental Enhancement Restoration Arcane Fire Frost Affliction Demonology Destruction Balance ClassSpecs Predator's Edge 1310627 Strider Kick 1317257

## Recognition

`Viperium/ClassSpecs.lua` counts the committed ranks in each tree. The tree with the most ranks is the specialization, with at least three ranks (as the Feral and Retribution models already ask) and no tie. The role chosen in the client must fit: a Discipline Priest set to damage is not scored as a healer by its talents. Feral Bear, Feral Cat and Retribution keep their own models.

With no specialization recognized, the class table of the damage kind applies. Classes with one kind always use it. For Shaman and Druid the leading tree decides from the first rank, then the primary stat of the client.

Melee Survival needs both Predator's Edge (1310627, off-hand damage) and Strider Kick (1317257). The first alone is also taken by builds that mostly shoot.

## Weights

Units are those of the role tables in `UpgradeWeights.lua` ([Forever stat weights](forever-stat-weights-71542.md)): two attack power for physical roles, 2.5 ranged attack power for Hunters, one spell power for casters, one healing for healers. Only differences from the class table are listed. Crit is per rating (14 rating = 1% at level 60).

**Engine version 15 (2026-12-25)** replaces the table below, kept as history of version 9:

| Build | Source |
|---|---|
| Arms, Fury, Protection Warrior; Retribution; ranged and melee Hunter; the three Rogue builds; Priests; Elemental, Enhancement; Balance, Bear, Cat | WoWSims Forever simulations of the build |
| Mages, Warlocks | Median of MythicSim, SwingTimer, neverff, the addons OneGear and Pawn Forever, and timesaver.gg |
| Protection Paladin | Median of MythicSim (threat), the two addons and timesaver.gg; armor is the middle between timesaver.gg and the addons, near the Warrior's |
| Holy Paladin, Restoration Shaman and Druid | Median of SwingTimer, the two addons and timesaver.gg |

Values of the builds taken as a median, one spell damage or one healing being 1 (crit is for one rating, 14 to 1%; hit and haste 10 to 1%):

| Build | Intellect | Spirit | Hit | Crit | Haste | Mana per 5 s | Stamina |
|---|---|---|---|---|---|---|---|
| Arcane | 0.71 | 0.26 | 1.22 | 0.71 | 0.56 | 0.61 | 0.25 |
| Fire | 0.42 | 0.18 | 1.46 | 0.86 | 0.55 | 0.31 | 0.25 |
| Frost | 0.42 | 0.14 | 0.65 | 0.67 | 0.8 | 0.48 | 0.25 |
| Affliction | 0.4 | 0.2 | 0.7 | 0.7 | 0.8 | 0.34 | 0.18 |
| Demonology | 0.45 | 0.15 | 1.27 | 0.7 | 0.8 | 0.43 | 0.2 |
| Destruction | 0.4 | 0.15 | 1.17 | 0.72 | 0.8 | 0.37 | 0.18 |
| Holy Paladin | 0.85 | 0.3 | - | 0.8 | 0.5 | 1.1 | as the role |
| Restoration Shaman | 0.55 | 0.35 | - | 0.71 | as the role | 2.1 | as the role |
| Restoration Druid | 0.55 | 1 | - | 0.71 | as the role | 1.1 | as the role |

MythicSim gives Fire haste a value under zero and Frost almost no hit, because of the talents of its reference build. SwingTimer's healers value Intellect and mana two to five times more than the others, because its fights end when mana does. The median follows neither extreme. All simulations are at level 60: at lower levels they are the best estimate available, not a measurement.

Version 9:

| Specialization | Difference from the role and class table |
|---|---|
| Arms, Fury, Protection Warrior; Holy, Protection Paladin; Beast Mastery, Marksmanship; Assassination, Combat, Subtlety; Holy, Shadow Priest; Enhancement, Restoration Shaman; Fire; Destruction | None |
| Survival, ranged | Strength 0.2 |
| Survival, melee | Agility 1, Strength 0.5, Intellect 0.54, AP 0.45, ranged AP 0.04, hit 1.04, expertise 2.32, crit 1.05, haste 0.86, melee DPS 6.3, ranged DPS 0.56 |
| Discipline | Spirit 0.5, crit 0.5, mana per 5 s 1, wand DPS 2 |
| Elemental, Balance | Ranged slot DPS 0 (no wands) |
| Arcane | Intellect 0.55, crit 0.71 |
| Frost | Crit 0.71 |
| Affliction / Demonology | Stamina 0.3 / 0.35 |
| Restoration Druid | Intellect 0.4, Spirit 1, crit 0.71, mana per 5 s 0.8, ranged slot DPS 0 |

Melee Survival: weapon DPS is 14 attack power of the hand that swings. Its hit value is from wowforeverbislist.com (26.3 against 2.53 for Agility), because the simulated build is already near the cap. It uses melee hit and its cap.

## Weapons (engine version 17, 2026-12-26)

Source: [WoWSims Forever](https://github.com/wowsims/forever) at 44b9325 (MIT). The `AllItems` rows of its `Test*.results` files run one build with each weapon that has an effect. For every class and hand: damage = a + b x DPS + c x DPS x speed + d x Strength, with a robust fit (outliers lose weight). The share of the average blow is c x speed / (b + c x speed).

| Class and hand | Weapons | b | c | Share used, reference speed |
|---|---|---|---|---|
| Retribution, two hands | 55 | 0.00 (0.40) | 0.92 (0.09) | 0.9 at 3.5 |
| Enhancement, two hands | 27 | 1.22 (0.47) | 0.54 (0.12) | 0.6 at 3.5 |
| Warrior, two hands | 47 | 1.25 (0.19) | 0.56 (0.04) | 0.6 at 3.5 |
| Warrior, one hand / main hand | 44 / 31 | 1.34 / 0.62 | 0.58 / 0.70 | 0.6 at 2.6 |
| Rogue, one hand / main hand | 65 / 33 | 2.00 / 1.28 | 0.64 / 1.00 | 0.55 at 2.6 (daggers 1.8) |

Standard errors in brackets. The effects of the weapons are noise in the fit. The Warrior runs use the Fury rotation; Arms takes the same share. Melee Survival (0.75 at 2.6) comes from the separate weights of DPS, average hit and speed in its preset. The turret Hunter's weights for average hit and shots per second cancel out: no share.

Off-hand DPS, in the units of the main hand: Fury 1.33 (6.3 for the main hand), Combat 1.47 (5.3), Assassination 2.08 (4.22), Subtlety 1.14 (5.24), melee Survival 1.14 (4.2). They include the off-hand talent at full ranks.

Weapon type talents, 1 to 5 ranks, each: Weaponmaster (1290261) 1% critical chance with axes and polearms, 3% of armor ignored with maces and staves, 1% chance of an extra attack with swords; Hack and Slash (13960) the extra attack with axes and swords, critical chance with daggers and fist weapons, armor with maces (client 1.60.1.71427). Values per rank, as a share of the weapon's DPS: 0.3 / 0.26 / 0.19 and 0.24 / 0.3 / 0.28. **Estimates**: critical chance from the crit weight at a level-60 blue weapon; armor with about 1,700 left after the group's reductions; extra attacks with about 0.75 landed blows a second for the Warrior and 1.3 for the Rogue.

Chance to miss by level of the enemy (`sim/core/target.go`): melee 5%, 5.5%, 6% and 8% at 0 to 3 levels above; spells 4%, 5%, 6% and 17%; dodge 5% to 6.5%.

Shadow Focus (15260) changes the hit of one school (aura 107), which `GetSpellHitModifier` is expected to leave out; the other hit talents are general (auras 54 and 55) and already in the client's value.

## Damage of one school (engine version 20, 2027-01-01)

Of the 7,901 items of the WoWSims Forever database 287 entries raise the damage of one school for a character up to 60 (shadow 88, fire 67, frost 49, arcane 33, holy 32, nature 18), some of them weapons with 60 to 100 points. The engine ignored all but holy. Keys: `ITEM_MOD_<SCHOOL>_DAMAGE_DONE_SHORT`, from the strings of the Forever client; **that `GetItemStats` returns them is not seen in the game yet**. When it does not, the "Equip:" line gives the value (`ItemEffects`).

A point is worth its share of a point of Spell Damage (`UpgradeWeights.lua`, `schoolShares`):

| Build | Share | Source |
|---|---|---|
| Shadow | shadow 1 | WoWSims Forever at e9a5db4, `ui/specs/priest/dps/presets.ts` |
| Balance | arcane 0.62, nature 0.38 | same, `druid/balance/presets.ts` |
| Elemental | nature 0.69, fire 0.31 | same, `shaman/elemental/presets.ts` |
| Arcane, Fire, Frost | own school 1 | its rotations, `mage/dps/apls`: a few spells of another school are left out |
| Affliction | shadow 1 | its rotation, `warlock/dps/builds` |
| Destruction | fire 0.85, shadow 0.15 | **estimate** on its rotation (Immolate, Conflagrate, Incinerate; Shadowburn and a curse) |
| Demonology | fire 0.5, shadow 0.5 | **estimate**: two builds, one for each school |
| Enhancement | nature 0.5, fire 0.5 | **estimate**: the preset gives both schools the whole value of Spell Damage, which would count it twice |
| Mage, Warlock, Priest, Druid, Shaman without a build | fire and frost 0.5, shadow 1, shadow 1, as Balance, as Elemental | **estimate** |

Retribution and Protection keep their own value of holy damage. Healers, and who fights with weapons only, get nothing. Against players the shares are those of the base build.

## Piercing and weapon damage (engine version 20, 2027-01-01)

- **Spell Piercing** (108 entries up to 60, 1 to 5 points): below zero resistance the target takes more damage (tooltip of the client, `SPELL_PENETRATION_TOOLTIP`), so it has no cap and is not only for resistant targets. In points of Spell Damage: Shadow 2.49, Elemental 1.81, Enhancement 2.24 (3.09 against 1.38), Retribution 0.1 (0.17 against 1.76), from the WoWSims Forever presets; Mage, Warlock and Balance 2, **estimate** between the published ones. Rogues (0.16 to 0.65 of Attack Power there) get nothing here: too little, and no item for them has it.
- **Physical Damage** (8 entries, 1 to 4 points on each blow): in points of Attack Power, Rogue 8 (WoWSims 6.83 to 10.55); Cat 8, Warrior, Hunter and Enhancement 5, Retribution 4 are **estimates**: 14 Attack Power are one damage per second, so a point on each blow is 14 divided by the speed.
- **Health every 5 seconds** (72 entries): known, with no weight (WoWSims gives a Warrior tank 0.07 to 0.13). Before, it left the whole item out of the suggestions.

## Against other players (2026-12-26)

`Viperium/PvpWeights.lua` has a full set of weights for each of the 28 builds of the guides against players. Units are those of the base build. **Estimates**, not simulations: conquestcapped.com publishes editorial numbers for 13 specializations and an order for the others.

- **Taken from its numbers**: Arms, Beast Mastery, Survival, Combat, Assassination, Holy Paladin, Elemental, Enhancement, Restoration Shaman, Frost, Affliction, Destruction, Balance.
- **By likeness**, following the published order: Fury from Arms, Marksmanship from Beast Mastery, Subtlety from Assassination, Discipline, Holy Priest and Restoration Druid from the other healers, Shadow, Arcane, Fire and Demonology from the other casters, Retribution, the Cat, the flag carrier and the Protection builds from their base weights.
- **Weapon damage per second** keeps about the value of the base build; the weights of the base for weapon speed apply too.
- **Armor** is worth about 0.02 of a Stamina point: 5,500 armor halve physical damage and a point of Stamina is 15 health. Bear and Protection count it more.
- **Caps**: 5% melee and ranged hit, 4% spell hit, 5% expertise.

## Limits

- One weight set per specialization, rounded by its author. Specializations that share a table are still named separately.
- **Shaman tank:** no published weights. It can be chosen by hand and uses the generic (Warrior) tank table.
- Haste and expertise have no published value for several specializations; they keep the earlier values of the role table.
- Living Spirit still multiplies Spirit on top of the published Restoration Druid weight, so Spirit may count slightly too much with that talent.
- Relics have effects and no stats, so they are not ranked.
- The talents another member shares are not verified by the client, so guild-benefit comparisons for them use the class table.

## Sources

- timesaver.gg, Forever stats page of each specialization (weights dated 2026-12-01)
- mythicsim.com, melee Survival Hunter (2026-12-24); wowforeverbislist.com, melee Survival
- MattJCR/wowforeverultimatecalculator at d8a869f, `data/forever/1.60.1.71346/classes/*.json` (PolyForm Strict: cited, not redistributed)

## Verification

`tests/class_coverage.lua` runs every class and specialization, `tests/pvp_builds.lua` every build against players. **NOT RUN** on Forever.
