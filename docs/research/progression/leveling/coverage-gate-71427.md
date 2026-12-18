# Reproducing the Horde leveling coverage gate

- **Scope/build:** WoW Forever; see the pinned build or revision in the note.
- **Evidence:** Verified historical offline coverage; no client or catalogue completeness claim
- **Provenance:** [Coverage interpretation](horde-coverage.md) · [Legacy candidate index](baseline-outdoor-quest-index.md)
- **Search keys:** 295 59 5 2 5 6 8 34 Zephras 2521 4501 174682 12 planner simulation diary journal

Matrix denominator: race IDs 2, 5, 6, 8 and 34 × levels 1–59 = 295 cases, empty journal, without optional Zephras Isle (2521) as universal coverage; minimum 12 catalogued leads across those cases after the 65-row delta. The historical harness executes the real ZoneQuestData, QuestZones and ActivityReader on mocked native state. Keep available/ready counts distinct; levels, exclusions and mandatory/alternative prerequisites still apply. The test only measures the staged snapshot and the chosen matrix, not current game-wide coverage. Object-start rows must independently establish the object↔quest relationship and the map. Un’Goro 4501/174682 is a negative example: separate object existence and objective references are not a proven starter link. Add exact provenance and preserve unknown access.
