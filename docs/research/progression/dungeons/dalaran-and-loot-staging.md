# City of Dalaran and staged dungeon sources

- **Scope/build:** WoW Forever; see the pinned build or revision in the note.
- **Evidence:** Reviewed staging artifacts, not automatic promotion
- **Provenance:** [Dalaran dataset](https://foreverdb.net/dungeon/2959-city-of-dalaran) · [Construct’s Grips](https://foreverdb.net/item/286992-constructs-grips) · [loot source methodology](loot-validation-71427.md)
- **Search keys:** Dalaran Construct’s Grips 286992 source 246664 6459 6460 6629 6465 7720 7724 catalogue staging

The Dalaran audit at tree aca804d2 had zero approved additions. Construct’s Grips 286992 had a pending zone relation, corroborated across sources but with no observation build or reuse authorization; the separate existing-boss relation in the synthetic fixture was an input to a deduplication test, not new boss/drop evidence. The two counts (sources vs unique item+slot) must stay separate. Historical Scarlet/Wailing Caverns candidate batches identify 6459→3673, 6460→3669, 6629→5775, 6465→3669, 7720→3977 and 7724→3976. Treat those pairs as tracked staging or existing-catalogue records; match independent NPC and item data to the target build before reuse. No derived drop probability.
