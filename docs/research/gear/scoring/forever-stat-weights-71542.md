# Forever stat weights, weapon slots and item stat keys (engine version 4)

- **Scope/build:** WoW Forever 1.60.1; client item/talent tables from 1.60.1.71346, rating table from 69913, guides checked 2026-12-21. Runtime target 71542.
- **Evidence:** Client DB2 exports (third-party extraction, read only), one public weight set (timesaver.gg Upgrade Finder, dated 2026-12-01), Icy Veins Forever stat priorities and Wowhead Forever records. No in-game measurement. Not a live calibration.
- **Provenance:** Sources below, all consulted 2026-12-21. No code or data was copied into the addon. The item/talent export is under PolyForm Strict, so it is cited, not redistributed.
- **Search keys:** stat weights weaponDps rangedDps wand relic libram idol totem INVTYPE_RELIC fist weapons 473 Unarmed 162 Feral Combat 3014 SPELL_HEALING_DONE SPELL_DAMAGE_DONE SPELL_POWER block rating block value Toughness 20143 Deflection 16462 20138 Dual Wield Specialization 13715 23584 Predator's Edge 1310627 lighter armor

## Facts used (Forever-specific unless marked)

| Fact | Source | Used for |
|---|---|---|
| Item stat type 45 is spell power (damage and healing); 41 is healing only; 42 is spell damage only. Of 1,779/815/746 items, "+healing" items carry 41 and 42 together at a 3:1 ratio (727 items), for example item 18510: 42 healing, 14 damage. | MattJCR/wowforeverultimatecalculator `data/forever/1.60.1.71346/items.json` at d8a869f; tooltip on Wowhead Forever item=18510; Icy Veins itemization news ("Bonus Healing will also provide one third as much Bonus Damage") | `SPELL_DAMAGE_DONE` maps to a separate `spellDamage` stat. A healer no longer counts the 14 damage as healing (it was 56 for a 42-healing item). |
| Block chance rating (type 15, 30 items) and block value (type 48, 267 items) are separate stats. | Same item export | Split `block` into `blockRating` and `blockValue`. |
| Ranged attack power (type 39) exists on 25 items. | Same item export | New `rangedAttackPower` stat (Hunters only). |
| All 78 relics (inventory type 28: librams, idols, totems) carry no stats, only equip effects. | Same item export | Relics map to the ranged slot but compare only when stats are readable; otherwise no score. |
| Skill 473 is Fist Weapons, 162 is Unarmed, 3014 is Feral Combat. | Wowhead Forever skill=473, skill=162, skill=3014 | The weapon subclass `Unarmed` (fist weapons) is gated by 473, not 162. 473 joins the profile skill list. |
| Paladin Toughness 20143: armor from items +2% per rank, 5 ranks. Spell 20138 is not in the 71346 Paladin tree. Warrior Deflection 16462 grants flat parry chance. | Talent export `classes/paladin.json`, `warrior.json`; Wowhead Forever spell=20143 | 20138 armor rule replaced by 20143 at 2%/rank; Deflection rule removed because a flat chance does not change what an item point is worth. |
| Off-hand damage talents: Rogue 13715 +50%/rank (2 ranks), Warrior 23584 +5%/rank (5), Hunter 1310627 +10%/rank (5); Warrior 12163 +2%/rank two-handed (3). | Talent export (aura 122, rank values); Wowhead Forever spell=13715 | Off-hand weapon DPS multipliers. The old 13715 value (5%/rank) was wrong by a factor of 10. |
| Level 60 ratings per 1%: hit 10, crit 14, haste 10, expertise 10, dodge 12, parry 15, block 5. Item hit/crit values match (10 and 14 are the most common). | gunba/wow-forever-sim `assets/db_inputs/forever_combat_ratings.json` at 8a956cd (build 69913); RankedBoost Forever crit/hit pages | Converts per-1% weights to per-rating weights. |
| 14 attack power = 1 DPS; Warriors, Paladins, Shamans and Druids get 2 AP per Strength; Agility gives melee AP only to Hunters, Rogues and Cat Druids; Warrior Agility gives crit, 1% per 20. | Warcraft Tavern Forever stats guide; Icy Veins Fury stat priority (updated 2026-12-17) | Weapon DPS = 14 AP; Warrior and Shaman Agility valued through crit only; Shaman physical uses Strength. |
| Weight set (rounded): Fury/Arms: Str 2, Agi 1.3, AP 1, 1% hit 47, 1% crit 27, MH DPS 14, OH DPS 8.8 (= 0.5 × 1.25 with Dual Wield Spec 5/5). Combat Rogue: Agi 1.9, Str 1, OH 7. Marksmanship: Agi 2.5 RAP, Int 1.1, ranged DPS 14, melee DPS 0.5, Str 0.2. Enhancement: Str 2, Int 1.6, Agi 1.3, spell power 1, mp5 1. Casters (in spell power): Int 0.40–0.45, Spirit 0.25–0.40, 1% hit 12, 1% crit 7–12 (Balance 8, Fire 12, Destruction 7, Shadow 10), mp5 1, wand DPS 2–3. Healers (in healing): healing 1, spell power 1, Int 0.5–0.6, Spirit 0.3–0.4, 1% crit 6–10, mp5 0.8–1.2, wand 1. Protection Warrior: block chance 10 per 1%, block value 0.5. | timesaver.gg Forever stats pages for each spec (weights dated 2026-12-01, pages updated 2026-12-05 to 12-18) | Role and class tables in `Upgrade.lua` (units below). Ordering agrees with Icy Veins Forever priorities (weapon > hit > crit > primary). |
| No armor-type bonus (such as a plate specialization) appears in the 71346 talent trees or the guides above. | Talent export; RankedBoost Forever armor page | Lighter armor is suggested when its score is higher; the only penalty is its lower armor value. |

## Units and resulting weights (engine version 4)

- Physical: one unit = 2 attack power (Warrior Strength = 1). Hit 4.7 AP per rating → 2.35; crit 27/14 AP → 0.96; main-hand DPS 14 AP → 7; off-hand × 0.5 before talents; ranged slot 0.7 for Warriors/Rogues (pulling only, no source weight). Hunter unit = 2.5 RAP (Agility = 1): ranged DPS 5.6, melee DPS 0.2, hit 1.88, crit 0.77.
- Caster: spell power = 1; hit 1.2 per rating, crit 0.5–0.86 per rating by class, wand DPS 2 (Priest 3).
- Healer: healing = 1, spell power = 1, spell damage 0, wand 1 (0 for Paladin and Shaman, which cannot use wands).
- Tank: unchanged except block: chance rating 1.1 and block value 0.3 per point (the guide's 4:1 per-point ratio, scaled to the existing stamina 1.4). Former merged `block` 0.8.

## Assumptions and open points

- Classic Era assumption kept: off-hand swings deal 50% before talents (corroborated by the Fury OH 8.8 = 14 × 0.5 × 1.25 arithmetic).
- One public weight set; values are rounded and uncapped. The engine has no hit cap model, so a hit-capped character overrates hit.
- Expertise (physical 0.96, equal to crit) follows the Icy Veins ordering (hit > expertise > crit); timesaver gives none. Haste keeps its earlier values: no source weights it.
- Hunter melee weapons are minor for Marksmanship/Beast Mastery. Icy Veins treats melee Survival as viable; the engine cannot identify it yet.
- School damage stats (types 84–89) remain unscored and mark the comparison partial; their native `GetItemStats` keys are unverified.
- Generic `+attack power` for Hunters: timesaver labels melee AP 0.1, Icy Veins lists AP in the Hunter priority. Kept at 0.4 (equal to RAP) until a native check settles whether type 38 raises ranged AP.
- Whether Forever reports Agility or Intellect as the Enhancement specialization primary stat is unverified; the Shaman physical table uses Strength either way.

## Sources

- https://raw.githubusercontent.com/MattJCR/wowforeverultimatecalculator/d8a869fd84641e5bbaaf5ecb0aa22df645cbb229/data/forever/1.60.1.71346/items.json and `classes/*.json` (client DB2 export, 71346)
- https://raw.githubusercontent.com/gunba/wow-forever-sim/8a956cdd4edb51560c02c3a330f93e4b9b2459f7/assets/db_inputs/forever_combat_ratings.json
- https://www.wowhead.com/forever/item=18510 · /skill=473 · /skill=162 · /skill=3014 · /spell=13715 · /spell=20143
- https://www.icy-veins.com/wow-forever/news/wow-forever-is-completely-reworking-classic-itemization/
- https://www.icy-veins.com/wow-forever/fury-warrior-melee-dps-pve-stat-priority · /marksmanship-hunter-ranged-dps-pve-stat-priority · /survival-hunter-melee-dps-pve-stat-priority
- https://timesaver.gg/guides/wow-forever/ `warrior/fury`, `warrior/arms`, `warrior/protection`, `rogue/combat`, `hunter/marksmanship`, `shaman/enhancement`, `shaman/elemental`, `shaman/restoration`, `druid/balance`, `mage/fire`, `warlock/destruction`, `priest/shadow`, `priest/holy`, `paladin/holy` (`/stats`)
- https://www.warcrafttavern.com/forever/guides/stats/
- https://rankedboost.com/world-of-warcraft/forever/stats/crit/ · /stats/hit/ · /stats/armor/
- https://www.method.gg/wow-classic/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more
