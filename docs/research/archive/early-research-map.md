# Early research coverage and follow-ups

- **Scope/build:** Research 02, dated 2026-12-09; pre-alpha baseline 2.14.1, mixed external builds 69876–71309.
- **Evidence:** Historical; report describes the checks performed, without upgrading them to native proof.
- **Provenance:** Viperium Research 02, RESEARCH_MAP.md. Historical blockers are not current status; see [U01 inventory](u01-inputs.md) for subsequent acquisition.
- **Search keys:** Early research coverage and follow-ups

## Acquired and inspected versus pending

| Research area | Evidence inspected | What remains |
|---|---|---|
| Character data | `class-reference.json` parsed: 9 classes, 468 talents, 1,289 spell-rank rows, 141 trainer records (counts of entries, not unique NPCs); see exact computed totals in `class_catalogue_inventory.json` | Acquire full source into workspace; validate definition/spell IDs, prereqs, build and committed talent snapshots; integrate official hotfixes. |
| Scoring | Guide source has 27 base tree profiles, PvE/leveling/PvP vectors; bundled actual PvE extracts. `level-weights-sim60.json`: 23 profiles incl. ranged Survival, 5 healer HPS/burst simulations and 2 tank survival simulations from distinct engine. | Full vectors, caps, units, leveling brackets, bear/cat, hybrid and alternative weapons, healer threat/support, PvP suitability; calibrate Viperium. |
| Items/effects/sets | `game-items.json`: 17,908 rows (71139), `item-effects.json`: 1,236 rows across 22 specs with 312 measured effect items (as reported), `item-sets.json`: 541 sets, 2,074 item-set links (71309) | Download full snapshots; check mixed builds and actual current effects/ownership. Use real activated set thresholds, not per-piece averaged shares. |
| Professions | `craft-reference.json` parsed: 2,485 records in 9 skill lines, 2,009 patterns, 184 pattern gates, 126 recipe trainer mappings. `trainers-reference.json` has 12 professions. Historic September data contains 2,232 scoped recipes incl. camping; Profs November 9 full Lua source inspected. | 12 profession coverage including gathering and camping, live learning sources, requirements, output yield, fees, unlearned vs disabled, rank and specialization constraints, current skill-up probability. |
| Farming | `farm-reference.json`: 329 material keys, 1,665 NPC rows, 50 zone keys, explicitly omits skinning/mining/herbalism; `foreverdb/item-sources.json`: 7,827 items with source metadata, 264 NPCs, 24 instances, 475 trainer cost records. | Download actual records; verify sample size and provenance, node/fishing/skinning sources and coordinates, build/faction/rank; missing rate = unknown. |
| Dungeon | `dungeons/quests.json`: 411 quest association records, 28 dungeons, 200 gate records, mixed source versions. `dungeons/wings.json` contains 5 dungeon entries with wing detail. | Merge against Viperium's 34 dungeon/wing records and 320 quest/prep records by exact IDs; compare quest reward, boss loot, wing, prerequisites, present-at-kill hotfix. |
| Outdoor quest | `forever-quests` prelaunch manifest: 4,630 quests, 96 zones, 4,389 TDB-reward entries; separate ForeverDB snapshot has its own source. Both source JSONs parsed; utility candidates inspected. | Download and reconcile separately, cross-check new quest sources, known in Forever vs present in old client. Alliance and Horde must not be inferred from `both` in incomplete snapshot. |
| Utility reward | 3 bundled item candidates and quest anchors (sleeping bag, bag, torch), see JSON. | Finish chain, alternative reward, binding, eligibility and native ownership checks before showing recommendation. |
| Native API | 50 source-observed signatures in `api_matrix.json`; missing/unresolved list retained. | All live checks; non-generated/legacy API presence, return shape, permissions, per-character addon status, events and protected behavior. |
| Companion addon | World of Tools Guild + public behavior; Whereabouts source directly read at pinned commit; original adaptive architecture specified. | WoT ZIP source not obtained; technical identifier, public APIs and actual integration/overlap. Standalone does not depend on it. |
| Compliance/security/performance | Official Blizzard policy review, candidate signature reference, cache/scheduler acceptance criteria. | POC and actual client performance/multiclient tests; unresolved G16 code accessibility issue. |

**Do not use the numbers in this table as a release completeness denominator without a source definition.** One tree profile can cover several builds; a recipe record can be disabled or a non-item enchantment; item sources can be historical, inferred or observed. Verify counts with the computed JSON and the actual downloaded sources.

## Mapping to development units

| Unit | Read first / acquisition group | Required handoff |
|---|---|---|
| U01–U03 | README, API matrix, compliance, acquisition manifest, current build/hotfix register | Baseline and capability status; source acquisition report; measure cold/warm baseline. |
| U04–U07 | `SECURITY_AND_CACHE.md`, `BLIZZARD_COMPLIANCE.md`, v8 | Threat model, actual verification POC, offline policy decisions, position data/transport boundaries. |
| U08–U13 | groups `classes`, `items`, `scoring`; class inventory, item/ratings docs | Build snapshot and explicit normalized stats; canonical loadout score; UI/consumer consistency. |
| U14–U22 | `scoring_coverage.json`, guide weights, healer/tank references, full `level-weights-sim60.json` and `level-weights.json` | All nine class units, compare committed talents, scenarios, class-specific modifiers, source differences. |
| U23 | `scoring`, `items`, `classes`, official hotfix stream and SixtySim reference | Out-of-sample comparison, confidence, all requested build families, no false complete model. |
| U24–U25 | API matrix, sources registry; World of Tools / Whereabouts | Provider resolver + native map/navigation; no force-load, no duplicated layer. |
| U26–U28 | groups `dungeons`, `quests`, `items`, `farming` | Match exact map/instance/wing/boss/quest IDs, canonical joins, coverage gaps and checked sources. |
| U29–U30 | utility candidates, quest and item groups | Actual reward/use/ownership; benefit-first dashboard. |
| U31–U38 | groups `professions`, `historical`, `classes`, `items` | Recipe and trainer crosswalk, live learning sources; 12 skill lines, private observations and uncertainty. |
| U39–U42 | Profs, Craftinator, LazyProf, SkillRoute; algorithm notes below; groups `professions`,`farming` | Calibrated probability, bounded planner, finite stock, acquisition costs, optional price sources. |
| U43–U47 | `farming`, `professions`, API matrix, Nodewalker | Material finder, farming, cross-feature catalogs, profession page, cache, live tests. |
| U48–U60 | security and compliance docs, v8, U04–U07 outputs | Implement only approved signature/policy mechanism; no real key in workspace. |
| U61–U64 | map API, Whereabouts, `SECURITY_AND_CACHE.md`, v8 preference | Native world map, mixed provider, expiry and clear, rate budget, suspension, default/opt-out/setup fixtures. |
| U65–U78 | technical test cases, existing test suite, cache/scheduler notes | Measure, audit, fix; no speculative blanket refactor. |
| U79–U92 | all actual evidence and release gates | Exact candidate, real client tests, no invented pass results; owner review before distribution and official setup. |

## Source changes to recheck before calibration

Official Blizzard: https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-7-2026 and https://eu.forums.blizzard.com/en/wow/t/class-tuning-incoming-%E2%80%93-december-4-7/648194. Public extracts indicate Hunter tuning Dec 4; Druid, Paladin, Priest, Rogue, Shaman Dec 7; removed unintended Priest/Hunter talent availability; changes to spell coefficients, Expertise item display, certain poison bindings, Dire Maul loot eligibility and several quests. The full official article could not be opened here. Source `data/kb/balance.json` has 101 dated balance records and embeds source links; acquire, inspect validity intervals and independently compare official current notes. Do not turn these short extracts into an exhaustive list or apply historic hotfix values without checking superseding changes.

## Scope and blockers

The full 27 MB pinned corpus was not transferred into the container (external network/DNS unavailable, raw download failed). It is reachable as pinned GitHub source through the connector; `acquire.py` is provided for a network-capable development environment. The corpus acquisition and preparation scripts have local synthetic tests; they were not run against all actual downloaded files. No simulated weights were recomputed; no native WoW API or build test was executed. WoT source ZIP and stable integration contract not obtained. No guarantee that the corpus includes all server-only facts. This packet finishes source discovery and acquisition preparation for these domains to the extent supported, not all runtime calibration and verification gates. See `README.md` and `BLOCKERS.json` for actionable remaining items.
