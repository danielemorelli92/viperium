# Outdoor quest index

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [REFERENCES.md](../../../../REFERENCES.md) at public base `00bf1c8`.
- **Search keys:** Outdoor quest index

The standalone Horde leveling index contains 1,035 candidate quests with pickup evidence in 27 outdoor zones. It records an objective zone for 432 candidates, including 40 that start in a different zone. The importer takes numeric quest IDs, levels, race and prerequisite facts, and AreaID-to-UI-map relationships from the pinned Forever reference. It keeps entries with an unambiguous outdoor NPC pickup, rejects repeating, raid, profession-gated and other unsupported starts, and assigns an objective zone only when the supported objective locations agree. The runtime index stores derived game facts with no QuestieDB code, assets, quest text or runtime dependency. The upstream archive has mixed licensing and stays external. [QuestieDB Forever 1.1.10](https://www.curseforge.com/wow/addons/questiedb/files/9979998).

Rebuild the Lua table from the checked-in snapshot with `python3 scripts/generate_zone_quest_catalogue.py`. Use `--reference PATH_TO_ARCHIVE` to refresh the snapshot from the pinned Forever reference. Native journal and map evidence is preferred in the counts. Archive-only candidates pass the character's level, race, completion, prerequisite and exclusion checks, and remain labeled as candidates because live conditions can change. Mission titles use the client's locale when the game exposes them.
