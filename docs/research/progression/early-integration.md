# Early farming, quest and dungeon integration

- **Scope/build:** Research 02, dated 2026-12-09; pre-alpha baseline 2.14.1, mixed external builds 69876–71309.
- **Evidence:** Historical; report describes the checks performed, without upgrading them to native proof.
- **Provenance:** Viperium Research 02, RESEARCH_MAP.md.
- **Search keys:** Early farming, quest and dungeon integration

## Farming, quest and dungeon integration

- Source identity: separate creature/NPC ID from object/node ID, UI map from area ID, dungeon map from wing/instance and difficulty. Match spell/item teaching relationships separately. Preserve coordinate origin and units; native fractions 0..1 vs external percent 0..100. Never create a waypoint from guessed coordinates. Farming sources require item, method, eligible location, source provenance and optional observed counts/rate; a loot-table entry is not a probability.
- A drop percentage must have a known denominator or explicitly marked source estimate; do not merge corpse count, distinct kills, loot openings and gathered stacks. Exclude ambiguous multi-source loot; retain denominators when source allows. Compare observed counts only in comparable build/level/difficulty/rules. No hunting/competition use of unavailable combat values. Use aggregate reference data, not other players' private inventory or history.
- Quest joins: faction/race/class/profession/level/reputation/prerequisite/choice group, started-by and ended-by (NPC/object/item), actual objective vs pickup map. No automatic claim of availability from old catalog. A source may label a quest `both` while per-faction variants exist; maintain variant IDs and real quest log eligibility. Completion state unavailable is not uncompleted. Native active quest and real reward data win over catalog estimates when readable.
- Dungeon source: retain boss/container/zone-trash distinction, wing, difficulty and item variants. No extrapolation of raid loot before source confirms. Official December 7 change restricts certain boss BoP rewards to eligible players present at kill; use for explanatory guidance and avoid claiming mail/trade availability from generic source.
