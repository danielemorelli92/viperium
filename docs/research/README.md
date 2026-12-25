# Viperium research archive

Research only. This folder does not change addon behavior, attest current live game facts, or authorize a release. Original technical docs and runtime catalogues remain where they are.

## Start here

- [Copertura dei moduli attivi sulla 71542](engineering/builds/active-module-evidence-71542.md): dove ci sono prove, dove servono ricerche e cosa blocca la release.

- [WoW Forever: confronto con Classic Era e changelog](forever/README.md): differenze, fonti Blizzard e build per regione.
- [Inventory and publication boundary](archive/source-inventory.md): what was checked, provenance, retained originals, and excluded private or temporary material.
- [Pinned U01/U02 inputs](archive/u01-inputs.md): 36 upstream files and 13 dataset definitions.
- [Build log](engineering/builds/forever-build-log.md): match client build and hotfix before using a fact.
- [Machine-readable index](index.json): `records` maps every research file (including compatibility pointers); `lookup.concepts` maps curated names, Italian/English aliases and typed IDs to precise destinations.
- [How to search](SEARCH.md): exact lookups, full-text fallback and how to interpret a missing result.

## Common questions

| Looking for | Start here |
| --- | --- |
| Where to go at level 59, or why advice disappears at 60 | [Horde leveling](progression/leveling/horde-coverage.md) |
| Recipe choice using bag stock; Skinning or Leatherworking | [Material sources](professions/method/bag-stock-and-sources.md) · [Skinning/Mining](professions/gathering/skinning-mining-71427.md) · [Leatherworking](professions/crafting/leatherworking-71427.md) |
| Can that player enter Onyxia, Dalaran or UBRS? | [Onyxia](progression/attunements/onyxia.md) · [access matrix](progression/attunements/access-matrix.md) |
| Where an item comes from and what a catalogue can claim | [OneForAll](ecosystem/oneforall/gear-planner.md) · [EG Link](progression/quest-rewards/eg-link-71427.md) · [dungeon audit](progression/dungeons/loot-validation-71427.md) |
| Why a guide weight or alternate specialization should not be used as live truth | [Scoring and snapshots](gear/scoring/model-and-build-evidence.md) · [legacy source matrix](ecosystem/world-of-tools/source-review-132.md) |
| How does the addon score battleground Honor, or correct a fishing event? | [Honor attribution](guild/competitions/battleground-honor.md) · [evidence and repricing](guild/competitions/evidence-and-repricing.md) |

Quick search from the repository root: `python3 docs/research/search.py 'Fiera di Lunacupa'` or `python3 docs/research/search.py item:4265`. For an ordinary browse, see [search and validation examples](SEARCH.md).

## Read and update rules

1. Find the topic in the index, then open its note and inspect Scope/build, Evidence and Provenance. Match build/patch, map, item/quest/spell IDs, faction and context. Published candidate, simulated result, observed client behavior and server rule are different levels of evidence.
2. Prefer official server hotfixes and exact native data, then reproducible observations and corroborated addon/database records. Comments are leads. Never treat missing data as zero, a missing record as false, or historical data as a current rule.
3. Add a short Markdown note in the relevant subfolder or update an existing note. Retain dated conflicts and negative results. Include exact source URL and revision, comparison denominator for counts, how to reproduce and what is unresolved. Add the relative path and metadata to index.json and an entry below.
4. Do not copy raw reference add-ons, private records, user identifiers, internal chat/file links or legal claims from old notes. Reference approved public data; check licenses before copying content. No runtime import is implicit.

## Research additions and canonical destinations

- [Coverage audit: repository, historical research and attachments](archive/coverage-audit-2026-12-18.md)
- [Research 02: 23-file disposition register](archive/research-02-file-register.md)
- [World of Tools Gear+ release timeline](ecosystem/world-of-tools/follow-up.md#gear-plus-release-timeline)
- [External scoring references and version boundaries](gear/scoring/external-calibration-register.md)
- [Equipment eligibility and stat/set evidence fixtures](gear/scoring/item-stat-set-evidence.md)
- [Forever stat weights, hit caps, tank weights and item stat keys (engine v5)](gear/scoring/forever-stat-weights-71542.md)
- [Item weights for every Forever specialization (engine v9)](gear/scoring/specialization-weights.md)
- [Value of enchants and item effects (engine v10)](gear/scoring/item-effects.md)
- [Leatherworking offline material/source cases](professions/crafting/leatherworking-71427.md#medium-armor-kit-and-source-routing)
- [City of Dalaran and staged dungeon sources](progression/dungeons/dalaran-and-loot-staging.md)
- [Reproducing the Horde leveling coverage gate](progression/leveling/horde-coverage.md#offline-coverage-gate)
- [Utility quest rewards: bag, experience and light](progression/quest-rewards/utility-rewards.md)

## Historical development audit

- [WoWState 1.1.3: historical Forever API comparison](ecosystem/wowstate-forever-static-audit.md)
- [ChestSlot: historical stale upgrade after swap](gear/scoring/performance-and-unknowns.md#chestslot-stale-recommendation)
- [Attunement: quest state and the next action](progression/attunements/quest-next-action.md)

## Index by topic

### WoW Forever and Classic Era

- [WoW Forever: confronto, cronologia e fonti](forever/README.md)
- [WoW Forever vs Classic Era: matrice delle differenze](forever/classic-era.md)
- [WoW Forever: indice dei changelog](forever/changelog/README.md)
- [Hotfix ufficiali WoW Forever — novembre 2026](forever/changelog/2026-11-live.md)
- [Hotfix ufficiali WoW Forever — dicembre 2026](forever/changelog/2026-12-live.md)
- [WoW Forever: beta, lancio, aperture e PTR](forever/changelog/pre-release-and-ptr.md)
- [Nuova build WoW Forever 1.60.1.71542](forever/changelog/build-71542.md)

### Inventory and provenance

- [Early source register](archive/early-reference-sources.json)
- [Early research coverage and follow-ups](archive/early-research-map.md)
- [Source inventory and publication boundaries](archive/source-inventory.md)
- [Pre-existing research inventory (U01 and U02)](archive/u01-inputs.md)

### Professions and trade hub


**crafting**

- [Alchemy · primary · SkillLine 171](professions/crafting/alchemy.md)
- [Blacksmithing · primary · SkillLine 164](professions/crafting/blacksmithing.md)
- [Enchanting · primary · SkillLine 333](professions/crafting/enchanting.md)
- [Engineering · primary · SkillLine 202](professions/crafting/engineering.md)
- [Leatherworking 71427: reagent routes and rank gaps](professions/crafting/leatherworking-71427.md)
- [Leatherworking · primary · SkillLine 165](professions/crafting/leatherworking.md)
- [Tailoring · primary · SkillLine 197](professions/crafting/tailoring.md)

**gathering**

- [Fishing · secondary · SkillLine 356](professions/gathering/fishing.md)
- [Herbalism · primary · SkillLine 182](professions/gathering/herbalism.md)
- [RC.13 cultivated herbs](professions/gathering/history-rc-13-cultivated-herbs.md)
- [RC.5 fishing coexistence](professions/gathering/history-rc-5-fishing-coexistence.md)
- [RC.7 fishing picker catalogue](professions/gathering/history-rc-7-fishing-picker-catalogue.md)
- [RC.8 gathering source checks](professions/gathering/history-rc-8-gathering-source-checks.md)
- [Mining · primary · SkillLine 186](professions/gathering/mining.md)
- [Gathering follow-ups: Skinning and Mining](professions/gathering/skinning-mining-71427.md)
- [Skinning · primary · SkillLine 393](professions/gathering/skinning.md)

**method**

- [Profession planning: bags and material sources](professions/method/bag-stock-and-sources.md)
- [Standalone physical recipe catalogue](professions/method/baseline-standalone-physical-recipe-catalogue.md)
- [Early profession planner and deterministic fixtures](professions/method/early-planner.md)
- [Early profession coverage (historical comparison)](professions/method/early-profession-coverage.json)
- [Early recipe catalogue inventory](professions/method/early-recipe-inventory.json)
- [Enchanting services: recipe capture and the trade enchant slot](professions/method/enchanting-services-71139.md)
- [Physical recipe and character-bank observations](professions/method/history-physical-recipe-and-character-bank-observations.md)
- [Horde profession research overview](professions/method/overview.md)
- [Scope and evidence](professions/method/scope-and-evidence.md)
- [Viperium development handoff](professions/method/viperium-development-handoff.md)
- [What to recommend next](professions/method/what-to-recommend-next.md)

**secondary**

- [Camping · fires, structures, buffs and projects](professions/secondary/camping.md)
- [Cooking · secondary · SkillLine 185](professions/secondary/cooking.md)
- [First Aid · secondary · SkillLine 129](professions/secondary/first-aid.md)

**vendors**

- [Alchemy · Apothecary Durelle](professions/vendors/alchemy.md)
- [Blacksmithing · Gor'mak](professions/vendors/blacksmithing.md)
- [Cooking · Aza'bek](professions/vendors/cooking.md)
- [Enchanting · Beneris](professions/vendors/enchanting.md)
- [Engineering · Fizzlefuse](professions/vendors/engineering.md)
- [Leatherworking · Pawani](professions/vendors/leatherworking.md)
- [Horde trade hub overview](professions/vendors/overview.md)
- [Raise reputation when it unlocks something you want](professions/vendors/raise-reputation-when-it-unlocks-something-you-want.md)
- [Start at level 10](professions/vendors/start-at-level-10.md)
- [Tailoring · Jim'bek](professions/vendors/tailoring.md)
- [Turning the guide into Viperium recommendations](professions/vendors/turning-the-guide-into-viperium-recommendations.md)
- [Which recipes to look at first](professions/vendors/which-recipes-to-look-at-first.md)

### Leveling, dungeons, rewards and attunements


**attunements**

- [Dungeon and raid access evidence matrix](progression/attunements/access-matrix.md)
- [Onyxia: Horde path and Drakefire Amulet](progression/attunements/onyxia.md)

**dungeons**

- [2.14.1 Dungeon journal sources and quests](progression/dungeons/baseline-2-14-1-dungeon-journal-sources-and-quests.md)
- [2.14 Forever dungeon loot](progression/dungeons/baseline-2-14-forever-dungeon-loot.md)
- [2.9 standalone dungeon quests and loot](progression/dungeons/baseline-2-9-standalone-dungeon-quests-and-loot.md)
- [Standalone dungeon loot pilot](progression/dungeons/baseline-standalone-dungeon-loot-pilot.md)
- [Dungeon loot validation on build 71427](progression/dungeons/loot-validation-71427.md)
- [Early farming, quest and dungeon integration](progression/early-integration.md)

**leveling**

- [2.12 Class quests and trainer prices](progression/leveling/baseline-2-12-class-quests-and-trainer-prices.md)
- [Outdoor quest index](progression/leveling/baseline-outdoor-quest-index.md)
- [Horde leveling: coverage, optional starts and level 59](progression/leveling/horde-coverage.md)

**quest rewards**

- [Quest rewards: EG Link and Threat from Below](progression/quest-rewards/eg-link-71427.md)
- [Typed quest reward coverage](progression/quest-rewards/offline-coverage-method.md)

**reputations**

- [Reputation, quartermasters and recurring events](progression/reputations/events-and-vendors.md)

### Gear, builds and class scoring


**classes**

- [Druid: form-aware comparison and Restoration detection](gear/classes/druid.md)
- [Early class catalogue inventory](gear/classes/early-class-inventory.json)
- [Hunter: melee, ranged and pet stat boundaries](gear/classes/hunter.md)
- [Feral equipment scoring](gear/classes/legacy-feral-equipment-scoring.md)
- [Retribution equipment scoring](gear/classes/legacy-retribution-equipment-scoring.md)
- [Mage: school damage versus generic spell power](gear/classes/mage.md)
- [Paladin: Protection and Retribution boundaries](gear/classes/paladin.md)
- [Priest: Mind Flay conflict and healer evidence](gear/classes/priest.md)
- [Rogue: hand, poison and Mutilate](gear/classes/rogue.md)
- [Shaman: Maelstrom, talent spell scope and stats](gear/classes/shaman.md)
- [Warlock: conditional effects and Demonic Embrace](gear/classes/warlock.md)
- [Warrior: Arms, Fury and Protection](gear/classes/warrior.md)

**scoring**

- [Early scoring coverage, not runtime weights](gear/scoring/early-profile-inventory.json)
- [Scoring reconciliation method](gear/scoring/early-reconciliation.md)
- [Forever stat weights, hit caps, tank weights and item stat keys (engine v5)](gear/scoring/forever-stat-weights-71542.md)
- [Item weights for every Forever specialization (engine v9)](gear/scoring/specialization-weights.md)
- [Value of enchants and item effects (engine v10)](gear/scoring/item-effects.md)
- [Gear comparison: calibration and talent snapshots](gear/scoring/model-and-build-evidence.md)
- [Gear comparison: async data and performance baselines](gear/scoring/performance-and-unknowns.md)

### Guild events and competition


**competitions**

- [Battleground Honor attribution: client sources and scoring design](guild/competitions/battleground-honor.md)
- [Competition events, evidence and derived totals](guild/competitions/evidence-and-repricing.md)

**events**

- [Calendar notifications: identity and severity](guild/events/notification-severity.md)

**history**

- [Calendar milestone reference review](guild/history/calendar-milestone-reference-review.md)
- [Competition reference review](guild/history/competition-reference-review.md)
- [Groups and assistance reference review](guild/history/groups-and-assistance-reference-review.md)
- [Milestone 0.3 delivery evidence](guild/history/milestone-0-3-delivery-evidence.md)
- [RC.9 boar loot candidates](guild/history/rc-9-boar-loot-candidates.md)

### Client API, builds and policy


**api**

- [Calendar and party invitations](engineering/api/calendar-and-party-invitations.md)
- [Competition evidence](engineering/api/competition-evidence.md)
- [Debug error capture](engineering/api/debug-error-capture.md)
- [Early API capability matrix](engineering/api/early-capability-matrix.json)
- [Equipment comparison and crafting events](engineering/api/equipment-comparison-and-crafting-events.md)
- [Group board and quest assistance](engineering/api/group-board-and-quest-assistance.md)
- [Member profiles in 0.2.0-alpha.3](engineering/api/member-profiles-in-0-2-0-alpha-3.md)
- [Forever API evidence overview](engineering/api/overview.md)
- [Personal activity suggestions](engineering/api/personal-activity-suggestions.md)
- [Private money, spellbook and training](engineering/api/private-money-spellbook-and-training.md)
- [Questing and profession progression](engineering/api/questing-and-profession-progression.md)
- [RC.1 auction-house diagnostics](engineering/api/rc-1-auction-house-diagnostics.md)
- [Auction and merchant prices](engineering/api/auction-prices.md)
- [RC.21 selectors and native calendar agenda](engineering/api/rc-21-selectors-and-native-calendar-agenda.md)
- [RC.4 equipment refresh](engineering/api/rc-4-equipment-refresh.md)
- [Recipe exchange](engineering/api/recipe-exchange.md)
- [Reference addon findings](engineering/api/reference-addon-findings.md)
- [Runtime capability matrix](engineering/api/runtime-capability-matrix.md)
- [Subsequent capability candidates](engineering/api/subsequent-capability-candidates.md)

**builds**

- [WoW Forever build and hotfix register](engineering/builds/forever-build-log.md)

**compliance**

- [Historical Blizzard policy source review](engineering/compliance/historical-g16.md)
- [Signature verifier research: U05-R](engineering/compliance/signature-library-review.md)

**history**

- [1.0 follow-up on remaining automation](engineering/history/1-0-follow-up-on-remaining-automation.md)
- [Milestone 0.2 profiles](engineering/history/milestone-0-2-profiles.md)
- [Pre-0.9 research follow-up](engineering/history/pre-0-9-research-follow-up.md)
- [RC.15 manual scope source review](engineering/history/rc-15-manual-scope-source-review.md)

### Reference add-ons and compatibility

- [API sources](ecosystem/legacy-api-sources.md)
- [Capability matrix to create in milestone 0.1](ecosystem/legacy-capability-matrix-to-create-in-milestone-0-1.md)
- [Distribution and tooling](ecosystem/legacy-distribution-and-tooling.md)
- [Libraries to evaluate](ecosystem/legacy-libraries-to-evaluate.md)
- [Reference addons for agent to study](ecosystem/legacy-reference-addons-for-agent-to-study.md)
- [Viperium interface artwork](ecosystem/legacy-viperium-interface-artwork.md)

**oneforall**

- [OneForAll Forever 6.17.0: item sources and comparison](ecosystem/oneforall/gear-planner.md)
- [Other add-ons and integration leads](ecosystem/other-addons.md)

**world of tools**

- [World of Tools: coexistence and Gear+](ecosystem/world-of-tools/follow-up.md)
- [World of Tools 1.3.2 source and feature matrix](ecosystem/world-of-tools/source-review-132.md)
