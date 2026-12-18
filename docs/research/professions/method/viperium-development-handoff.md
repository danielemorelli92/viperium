# Viperium development handoff

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-PROFESSIONS.md](../../../FOREVER-PROFESSIONS.md) at public base `00bf1c8`.
- **Search keys:** Viperium development handoff

### Rank spell IDs

The rank list uses the learned spells. Some trainer, book and quest records use a separate spell to teach the rank. Keep the teaching event and the resulting rank distinct when collecting evidence. [Forever spell database][database].

| Profession | Apprentice | Journeyman | Expert | Artisan |
|---|---:|---:|---:|---:|
| Alchemy | 2259 | 3101 | 3464 | 11611 |
| Blacksmithing | 2018 | 3100 | 3538 | 9785 |
| Enchanting | 7411 | 7412 | 7413 | 13920 |
| Engineering | 4036 | 4037 | 4038 | 12656 |
| Herbalism | 2366 | 2368 | 3570 | 11993 |
| Leatherworking | 2108 | 3104 | 3811 | 10662 |
| Mining | 2575 | 2576 | 3564 | 10248 |
| Skinning | 8613 | 8617 | 8618 | 10768 |
| Tailoring | 3908 | 3909 | 3910 | 12180 |
| Cooking | 2550 | 3102 | 3413 | 18260 |
| First Aid | 3273 | 3274 | 7924 | 10846 |
| Fishing | 7620 | 7731 | 7732 | 18248 |

### Data to capture

| Entity | Data to keep | How it helps the addon |
|---|---|---|
| Profession rank | SkillLine ID, rank spell, cap, base skill, minimum level and unlock type. Keep alternate or missing gates explicit. | Recommend the next useful rank and leave the current skill cap visible. Show the closest accessible trainer, book or quest, with a named map action. |
| Trainer and vendor | NPC ID, faction or neutral, map ID and pin, ranks taught, vendor items, applicable quest, source date and live verification. Flag instance NPCs and fixed-position versus phased pins. | Rank trainers by access and distance. Keep book vendors, recipe vendors and specialization mentors distinct. Ignore spoofed evidence from unsupported client APIs. |
| Crafting recipe | Recipe spell and output item, skill to learn, skill to use, independent proficiency bands, ownership, bind and use restrictions, raw materials, source and workstation. | Pick a low-cost orange or yellow route from what the player actually knows. Offer substitutions based on stock and price when observed. Save craftable supply kits for relevant quests. |
| Specialization | Specialization spell, profession, parent branch, exclusive set, prerequisite level and skill, quest alternatives, turn-ins and exact pattern restrictions. | Prevent invalid suggestions for other branches. Explain why a confirmed artisan can or cannot make a specific recipe. Keep the respecialization action under player control. |
| Gathering source | Node or creature ID, zones, minimum effective skill, resource family, uses and yield confidence. Keep fishing skill-ups, target catches and contest rules separate. | Recommend routes and zones for the player's level and actual skill. A temporary boost can allow a node while leaving the trainer path unchanged. |
| Camp feature | Blueprint, taught spell, produced kit, placement and use requirements, fire slot use, craft station, base buff, duplicate buff family, cooldown and drop NPCs. Separate effects, owned recipes and observed public camp features. | Suggest a dungeon blueprint run or an artisan who can place the required workstation. When two sources conflict, show the user's actual recipe or item tooltip first. |
| Observation | Game project, client build, timestamp, source type and scope. Store numeric evidence and resolve localized labels in the client. | Give advice that can be traced and updated. Keep private ranks or inventory reads in their existing profile scopes and let the game confirm what the character is allowed to do. |

For the first import, prioritize rank and location rows with a Forever NPC training listing, and the three secondary rank quests. Next use the specializations and verified blueprints to connect crafting, item tooltips and activity suggestions. The live checks most likely to change the data are Annora's training, the Expert Cookbook level gate, early gathering introductions, the two disputed placement thresholds, and blueprint alternatives from the database. [Viperium's Forever API notes](../../../FOREVER-API.md) · [Release sampling procedure](../../../TESTER.md).

[database]: https://db.icy-veins.com/wow-forever/
