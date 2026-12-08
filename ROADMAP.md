# Viperium — roadmap

Milestone sequenziali per ridurre rischio e tempi. Ogni fase termina con test, demo installabile quando possibile, changelog e commit/PR verificabile. Non sviluppare tutte le feature in una sola richiesta. Le versioni 0.x sono prototipi interni, non release pubbliche.

| Fase | Deliverable | Gate |
|---|---|---|
| 0.1 | repository, toolchain, adapter diagnostico, TOC, UI shell, auth, DB, migrazioni, permessi, trasporto, notifiche base | due client comunicano, nessuna scrittura non autorizzata, reload/migrazione verificati |
| 0.2 | roster, main/alt, profili equip/talenti, professioni, ricette, cache private e statistiche locali | snapshot affidabili e parzialità gestita, alt redistribuisce senza alterare timestamp |
| 0.3 | artigiani, ordini personali/pubblici, materiali, trade/mail | concorrenza e scadenze, flussi completi, privacy, fallback manuale |
| 0.4 | motore upgrade e opportunità post-crafting | casi classe/talenti/ruoli, usabilità, spiegazione e ranking verificati |
| 0.5 | distribuzione/richieste ricette | requisiti, prossimità, cache banca, chiusura automatica verificati |
| 0.6 | calendario ed eventi | permessi per tipo, iscrizioni, limiti, scadenze, promemoria |
| 0.7 | ricerca gruppo e assistenza | gruppi, suggerimenti e richieste persistenti, accesso novizi |
| 0.8 | pesca, raccolta, caccia, duelli, personalizzate | rilevamento con evidenza o fallback dichiarato, classifica, correzioni |
| 0.9 | dashboard adattiva/manuale, UI/notifiche, annunci minimi, finalizzazioni punti, ottimizzazione | widget, localizzazione, benchmark e compatibilità World of Tools |
| 1.0 | stabilizzazione, test multi-client, packaging, release interna | tutti i criteri TESTING.md e RELEASE.md, approvazione committente |

Dopo 1.0: banca/tesoreria, mercato/asta, raid avanzati/loot, obiettivi collettivi, sondaggi, storico avanzato, punti/ricompense, interfaccia statistiche, bingo/corse/artigianato competitivo. I punti non vengono assegnati né visualizzati in 1.0; registrare soltanto finalizzazioni.

Priorità: prove API rischiose subito, riuso componenti nativi, librerie mature compatibili, flussi verticali end-to-end. Evitare ottimizzazioni premature e duplicazioni attive con World of Tools; implementare i fallback standalone per le capacità approvate secondo la decisione del 2026-12-08. Se API non consente automazione, progettare alternativa assistita prima di bloccare una fase. Non rinviare unilateralmente feature richieste della 1.0: proporre trade-off al committente.

## Current roadmap after 2.8.0

The goal is a standalone Viperium catalogue for questing, dungeons, equipment, professions and competition setup. The current build combines the native journal and local offers with optional QuestieDB enrichment. It ships 51 equipment items across Wailing Caverns and The Drowned City and 1,701 candidate physical recipe items across nine categories. Bear and Cat have dedicated equipment scoring profiles. Other builds mainly use role-based weights. [Current coverage and sources](REFERENCES.md#feral-equipment-scoring) · [Native API evidence](docs/FOREVER-API.md#personal-activity-suggestions).

The version numbers below are proposed increments within major version 2. Each increment should improve a playable workflow and keep existing guild records readable. The historical sections below preserve earlier findings. Use the latest consolidated test checklist to track outstanding client evidence. [Client acceptance](TESTING.md#remaining-10-client-checks) · [Version compatibility](TESTING.md#20-release-compatibility).

| Target | Work | Acceptance |
|---|---|---|
| **2.9 · Standalone dungeon pilot** | Build a reproducible catalogue import. Start with quests and boss drops for Wailing Caverns and The Drowned City, then add a dungeon with multiple wings to exercise matching. Connect eligibility, prerequisites, equipment rewards and drops to the activity carousel, group drafts and upgrades. | On an installation with only Viperium, an eligible character sees an unaccepted dungeon quest and its preparation steps, its localized destination, and a usable reward or boss drop when one improves the current loadout. Verify that group drafts still preselect only relevant unfinished quests already in the journal. Verify that each wing shows the appropriate content. |
| **2.10 · Guild pilot and visual polish** | Ship focused debug capture, a bounded passive remote check, and shared interface refinements. | Run the private guild pilot with the [consolidated tester plan](docs/TESTER.md). |
| **2.11 · Guild pilot follow-up** | Refine order claiming and reconciliation, event cues, native item selection and dungeon interest. | Retest the ordinary mail failure with the sender and recipient captures in the [guild pilot procedure](docs/TESTER.md). |
| **2.12 · Quest and dungeon coverage** | Extend coverage to available leveling dungeons and their wings. Add class quests that teach abilities or give useful gear, high-value XP and equipment quests, and outdoor chains needed for dungeon quests. Cover both factions and the supported level ranges. Store verified start points, item and spell rewards, requirements and explicit chain links. Use the native journal, completion flags and spellbook for character state. | Publish a coverage list per dungeon, wing and class. Test class, faction, level and reputation gating where relevant, alternative and mandatory prerequisites, completed quests, known spells and repeatable variants. Rank dungeons by accessible unfinished quests and actual loot improvements. Label limited coverage and conditional availability, including missing native reward data. |
| **2.13 · Leveling zones, farming and competition pickers** | Complete the **Attività consigliate** carousel with zones for leveling and gathering. Index zones by level and faction, relevant quest starts, and herbs, ore, skins, fish and useful creature drops by zone and required skill where applicable. Use the same verified zone associations to seed named competition loot picks. | A solo player can find a zone with relevant unfinished or available quests, or a material within their profession skill, and open the correct map. Test one ordinary node, one fish and one enemy drop in the competition picker. The score continues to require verified personal loot or an explicitly adjudicated result. |
| **2.14 · Recipe coverage and artisan opportunities** | Refresh the existing physical catalogue by profession. Reconcile equivalent physical items and verify sources from trainers, vendors, drops, quests and reputation where relevant. Keep trainer-only skills separate from exchangeable items and expose acquisition sources where available. Retain native checks for learned state, binding, specialization, output and materials. | Publish counts and gaps by profession. Exercise a learned recipe, an unlearned transferable copy, an equivalent item, a specialization-gated recipe and trainer-only acquisition. Check that unavailable reads remain uncertain, explicit requests still notify the correct holder once, and artisan upgrade offers use verified recipe output. |
| **2.15 · Equipment scoring across classes and builds** | Expand the scoring profiles by combat role and committed talents, starting with distinct hybrid builds. Validate weapon and armor proficiencies, weapon-specific mechanics, and supported enchants, improvements and set or effect inputs. Use Forever class data and use World of Tools and OneForAll as comparisons for representative cases. | Record the scoring profiles covered by class and role. Check distinct builds of the same class and leveling gear against representative Forever items. Compare results through personal upgrades, quests, dungeon loot, artisan offers and remote recipient suggestions. Mark missing build inputs and unscored effects as partial and preserve the explanation for each score. |
| **2.16 · Consolidated client verification** | Reconcile coverage and open defects, validate the largest catalogues, and run combined solo, paired and three-client sessions on the target Forever build. Include order deliveries, offline public recovery, permissions, calendar and group notices, competition and tournament results, gear and recipe offers, and both integrated and standalone operation with optional World of Tools. | Record client observations separately from simulation. Verify saved-data migration, mixed-version behavior, debug and operational packaging, and Windows installation. Compare startup, memory, frame-time peaks and communication queues with the baseline. Record any remaining gaps and conditional behavior before calling the candidate complete. [Session plan](TESTING.md#consolidated-client-sessions) · [Release checks](RELEASE.md#internal-10-release-candidate). |

### Catalogue sources and maintenance

- **Collect game facts during development.** Use native metadata where available. Cross-check quest topology and requirements with the Forever edition of QuestieDB and published Forever data. Use AtlasLoot Forever and Wowhead Forever to reconcile instance and loot associations. Verify regional materials, recipe acquisition and competition loot against sources for the target build and representative client observations. Published guides and reference addons can help validate scoring choices. Record the source version, target build, fields used and unresolved conflicts for each catalogue. Review the terms for any data packaged with Viperium. [Source provenance](REFERENCES.md) · [API capability matrix](docs/FOREVER-API.md).
- **Combine static facts with native player state.** Package only the needed IDs and relationships. Prefer localized names, current quest and profession state, usable items and localized tooltips from the game. Keep IDs internal. Distinguish loading, confirmed empty, incomplete coverage and a failed read in the relevant screens. Keep guild records and private inventory separate from the shipped catalogues.
- **Make updates repeatable.** Generate compact tables from reviewed inputs, with validation for duplicate IDs, broken links, quest-chain cycles, mismatched dungeon wings and incompatible source revisions. Compare additions, changes and removals against the previous catalogue. Publish coverage by dungeon, wing, class, level range, zone and profession as appropriate. Recheck affected entries when Forever changes.
- **Keep reads bounded.** Index by location, level, class, profession or other relevant lookup keys and evaluate visible candidates in batches. Measure the larger catalogues on login, opening the relevant pages and changing zones or equipment. Catalogue delivery happens with the addon ZIP and requires no guild messages or runtime addon dependency.

The **2.9** review build implements the first slice with 29 quest records and 69 boss-item associations. Its native checks cover a quest before and after acceptance, the named pickup and reward comparison, and the separation between Scarlet wings before the dataset expands. [Pilot inventory](REFERENCES.md#29-standalone-dungeon-quests-and-loot) · [Client checks](TESTING.md#29-standalone-dungeon-pilot).

## Milestone 0.1 status

The internal alpha and offline toolchain are available. Simulated checks cover peer discovery, policy authority, schema migration and cleanup. Two real clients confirmed peer discovery on Forever build 71139 with alpha.5. The owner confirmed recovery after reloading one client. The owner accepted the alpha.9 single-PC checks for Administration stability, policy persistence after relog, and displayed role on another character. The unguilded-alt isolation check passed, including retention of the saved mapping after switching back. The remaining live two-client policy checks are deferred. Native rank changes remain unverified. See the [development guide](docs/DEVELOPMENT.md) for the checklist.

## Milestone 0.2 status

The owner approved starting with a read-only member directory while the remaining 0.1 multi-client checks are deferred. Officers can see roster-only rows, and ordinary members see their own character and confirmed Viperium peers. The owner confirmed that live names, ranks, and online/offline status matched the native roster in alpha.1 and that pagination worked.

The owner confirmed the current character's equipment matches the live client and updates after equipment changes in alpha.3. The owner also verified the alpha.4 fix for reading cached equipment after switching characters on one installation and passed the alpha.5 checks for sortable class and level columns. Alpha.6 adds class, rank and level filters and local talent snapshots. Alpha.7 adds main/secondary links, the profession filter and learned recipe observations. The owner deferred live testing of both increments.

Alpha.8 adds public profile transport and alt relay, combat role and weapon skills, recipe search and metadata, and private bag, character-bank and play-time records. Alpha.9 is the review candidate for the 0.2 gate following a runtime refactor. Automated checks exercise partial observations, transport retries, multi-page recipes and the relay's original timestamps. The gate stays open until the accumulated one-client checks and the live direct/alt exchange pass in Forever. The [0.2 consolidated checks](docs/DEVELOPMENT.md#consolidated-checks-for-020) cover these cases. The owner authorized 0.3 implementation before the combined client session.

The [Forever research](docs/FOREVER-RESEARCH.md) identifies the remaining armor and recipe observations for 0.2 and the candidate trade and mail signals for 0.3. [CurseForge research](RELEASE.md#unlisted-app-distribution-check) records the public app install path, the unconfirmed hidden-project workflow and the private distribution fallback.

## Milestone 0.3 status

Alpha.1 implements the first end-to-end crafting candidate for the private review group. Artisan registrations, recipe search, public and personal orders, issuer confirmation, material reconciliation and delivery flows are available. Build 71139 still needs manual validation for 0.2 profile behavior and 0.3 orders. See the [combined alpha checklist](docs/DEVELOPMENT.md#combined-client-checks-for-030-alpha2).

Alpha.2 adds explicit confirmation of correlated transfer observations, a local issuer delivery log, recipe detail and an artisan filter. The consolidated checklist also covers manual reconciliation and order creation with only the output item.

## Live verification schedule

The owner deferred the remaining live checks and approved proceeding with implementation. Use 0.5.0-alpha.1 for one consolidated client session. Keep each existing gate open until its live scenario has a recorded result. Use CI for every alpha. The [consolidated plan](docs/DEVELOPMENT.md#consolidated-forever-client-session) tracks the remaining checks.

## Milestone 0.4 status

Alpha.1 adds the equipment comparison, artisan order shortcut and local post-crafting opportunities. Offline tests exercise the item reader, signed model, replacement slots and known recipe requirements. Live tuning and native eligibility checks remain pending. Alpha.2 adds local bag capacity, observed permanent and temporary modifications, native upgrade ranks, set piece changes and late item data recovery. It completes the offline implementation for the 0.4 review. Calibration and native availability remain live checks. Set bonuses and effects without readable native stat differences are shown without numerical weights.


## Milestone 0.5 status

Alpha.1 adds local physical recipe detection, ranked recipient suggestions, owner-scoped wishes and availability, and optional targeted acquisition hints. Tests simulate equivalence, missing and stale bank data, skill ordering, fulfilment, expiry, sender scope and relog recovery. Live acceptance on build 71139 remains pending, including the taught spell and requirement fields exposed for real recipes, complete character-bank reads and paired notifications. Follow the [consolidated plan](docs/DEVELOPMENT.md#consolidated-forever-client-session).


## Milestone 0.6 status

Alpha.1 is the first private calendar candidate. It implements synchronized month, week and list views, event creation and revision, weekly occurrences, enrollment, composition, reminders and assisted invites. The simulated gate covers permissions, contention, quota changes, recovery and replay. The remaining client gate covers UI, clocks, recipient behavior and native invite restrictions. Raid activity needs affirmative Forever evidence, and linked competitions enter with 0.8. The [calendar checklist](docs/DEVELOPMENT.md#calendar-checks-for-060-alpha3) can be run with the earlier outstanding checks.


Alpha.2 completes the offline 0.6 review candidate. It guards concurrent edit forms and adds debug-by-default deployments with locally copyable event and Lua error diagnostics. The existing client gate stays pending. Run the [calendar and debug checks](docs/DEVELOPMENT.md#calendar-checks-for-060-alpha3) together.


Alpha.3 fixes reminder suppression across same-title events and makes reserve waitlist actions visible on both clients. This is the current private 0.6 candidate. Live verification of calendar sync, notices, native invites and error capture remains pending.


## Milestone 0.7 status

Alpha.1 implements ordinary group listings and asynchronous help, manual and automatic approvals, limited native party observations, eligible suggestions, and positive quest completion with manual closure. The [0.7 checklist](docs/DEVELOPMENT.md#groups-and-assistance-checks-for-070-alpha2) extends the consolidated client session. The owner deferred the 0.6 game checks while development continues. Live native role, quest and group behavior and paired sync still need verification.


Alpha.2 completes the 0.7 implementation for the consolidated client session. It rechecks actual capacity before approvals, preserves edits during roster updates and converges on the same terminal state when completion and moderation packets cross. The live gate remains pending.


## Milestone 0.8 status

Alpha.1 adds calendar-linked competitions, individual and team standings, visible and hidden scores, assisted duel pairing and result entry, audited corrections and owner finalization. Simulated tests cover conditional credited hunting and assisted provenance, private scoreboard routing, reconnection, ties, and retained outcomes. Real client event access remains unverified. Keep the earlier gates pending and use the [competition checklist](docs/DEVELOPMENT.md#competition-checks-for-080-alpha2).


Alpha.2 is the 0.8 candidate for the consolidated client session. It adds author-scoped receipt recovery and a browsable archive for final outcomes, with simulated isolation across alts. Live Forever validation remains pending. The follow-up review identified corrective work before 0.9.

## Corrective cycle before 0.9

The tables record the findings from reviewing `0.8.0-alpha.2` at `60ecdf4`. Alpha.3 implements roster refresh continuity, debug-only authority, module send pacing and durable publications, profile invalidation and request queuing, expired shipment receipts, transaction evidence retention, reagent prefill, bounded compaction, Italian civil time, expanded competition rules and organizer-backed archive recovery.

Alpha.4 closes the reported full-queue false success on user publications, slow-receiver fragment expiry, simultaneous producer-side profile requests and unstable paging, bank dirty-close state, delayed pre-deadline shipments, post-prune archive gaps and short roster read failures. It adds debug collation for live tests, observes native specialization/proficiency evidence conservatively and slices expensive upgrade scans. The updated order cycle adds provisional offline claims, issuer-side automatic reconciliation, 24-hour clean reservation expiry, 21-day default publication, reminders, native mail drafts and assisted transfer matching.

Alpha.5 adds 20 in-client model checks, accepted-update evidence, and a three-client offline recovery rehearsal using a synthetic record on the actual addon transport when run in Forever. The mock result covers the debug protocol. Real offline publication recovery remains open.

Carryover for 1.0 acceptance:
- Prove game-side roster continuity and collect timing samples under realistic traffic. Same-installation simulated and two-client automated runs cover local logic only.
- Verify the 0.9 read-only public relay in Forever. Direct authoritative recovery of a complete record stays with its author and model-specific senders. Category deltas for large profiles remain open. Test confirmed profession removal and armor proficiency on Forever.
- Validate attachment and transfer event ordering, then automate unambiguous confirmations and exact-stack attachment where supported. Pending partial or material-custody orders still need participant reconciliation. Extend officer audit and order modification workflows while preserving author history and private scope.
- Validate individual build weights and recipient specialization requirements on Forever. Add proactive opportunity refresh and spontaneous opt-in collaboration on shared quests.
- Establish positive loot provenance for fishing and gathering, then implement scoring aggregation with deduplication and exercise more than 512 actions. Cross-client reconciliation must be tested with late and disconnected participants. Existing public competition archive recovery requires the organizer.

The entries below describe findings at the reviewed revision and the applicable acceptance criteria.

### Authority and shared state

| Finding | Verified behavior and acceptance criteria |
| --- | --- |
| Temporary leader authority | The packager flips the debug flag but the roster grants the test character leader authority in both modes. Limit the private test override to debug builds. A production receiver must enforce native leader, mapped rank and explicit delegation, including when reading old policy or receiving it from debug peers. Verify both package modes and the recovery path if the native leader must reapply policy. [Roster](Viperium/RosterReader.lua#L211) · [Permissions](Viperium/Permissions.lua#L20) · [Packager](scripts/package.py#L60) |
| SYNC-01 / CAL-01 · Offline recovery | A third peer with only a received copy generally cannot recover a new client's missing record. Orders, recipe records, group listings and competition definitions rely primarily on the originating character. Calendar participants and editors can resend their own operations, and profiles support same-installation alt relay. Define trust and provenance for cached public copies before enabling broader relay. Exercise author offline, fresh receiver, stale revision and cancellation with three peers. Preserve original observation times, receiver-side authority checks and the existing scope of private orders and hidden results. [Profiles](Viperium/MemberProfiles.lua#L200) · [Orders](Viperium/Crafting.lua#L304) · [Calendar](Viperium/Calendar.lua#L501) · [Groups](Viperium/Groups.lua#L561) · [Recipes](Viperium/RecipeExchange.lua#L496) · [Competitions](Viperium/Competitions.lua#L736) |
| SYNC-02 · Delivery under load | Order and record transports reject enqueue at 40 and 120 batches. Some callers save successfully and ignore that result. Specific order intents and competition submissions already retry. Cover the other critical changes with bounded pending work and retry or recovery. Report local save separately from a confirmed receipt, where a receipt exists. Exercise saturation, throttling, reload and duplicate delivery. [Order transport](Viperium/OrderTransport.lua#L14) · [Record transport](Viperium/RecordTransport.lua#L14) · [Order creation](Viperium/Crafting.lua#L272) |
| SYNC-03 · Scheduling | The fixed send order and uncompressed profile fragmentation are confirmed. Excessive wait in a live guild has not been measured. Benchmark mixed traffic at the current guild size and at 100 simulated profiles with large catalogs. Record per-module queue delay, recovery time, bytes and UI cost. Adjust scheduling if a lower-priority module waits excessively. Evaluate compression only against measured cost. [Core tick](Viperium/Core.lua#L249) · [Profile transport](Viperium/ProfileSync.lua#L7) |
| SYNC-04 · Diagnostic scope | Diagnostic traffic counters come from the central service. Label that scope and expose meaningful queue, failure and receipt state for feature transports. Verify that an isolated feature send failure can be diagnosed even with zero central failures. [Diagnostic output](Viperium/Core.lua#L395) |
| MEM-01 / MEM-03 · Profile refresh and concurrent requests | Local observations invalidate local upgrade results. Remote profiles are pulled on demand, and catalog paths typically request a missing profile only. A second foreground request can replace the pending request for another member. Add bounded refresh of changed categories, preserving original observations and partial reads. Two profile requests and a multi-page catalog must complete without silent replacement. [Profile scans and requests](Viperium/MemberProfiles.lua#L114) · [Pending request](Viperium/ProfileSync.lua#L24) |
| MEM-02 · Profession removal | Local scans and remote merges retain omitted skills and recipes to tolerate partial reads. A confirmed unlearn needs an explicit removal or invalidation that also reaches remote users and stops stale eligibility. Exercise genuinely incomplete reads and confirmed removal separately. [Local scan](Viperium/ProfileReader.lua#L65) · [Remote merge](Viperium/Profile.lua#L69) · [Recipe reader](Viperium/RecipeReader.lua#L124) |

### Crafting, upgrades and recipes

| Finding | Verified behavior and acceptance criteria |
| --- | --- |
| ORD-01 · Expired shipments | Expired orders reject receipt, including an already shipped item. Allow bounded reconciliation of an existing shipment or partial delivery after expiry without reopening assignment. Cover model, actions, UI and reload, including duplicate receipts and returns. [Order rules](Viperium/Order.lua#L108) · [Action menu](Viperium/CraftingView.lua#L199) |
| ORD-02 / ORD-03 · Transfer evidence | A new observation replaces the previous one, suggestions expire after 90 seconds, and the observation is consumed on local save or pending submission. Some pending submissions already survive reload, and explicit confirmation is deliberate in the alpha. Keep a bounded per-character observation history and distinguish reservation, acknowledgement, rejection and reassociation. Test consecutive transfers and late or conflicting receipts. Probe Forever trade and mail evidence before automating an unambiguous reconciliation. Sending mail marks it shipped, and a verified pickup or explicit recipient confirmation completes delivery. [Observations](Viperium/DeliveryObservations.lua#L13) · [Confirmation and receipts](Viperium/Crafting.lua#L607) · [Transfer specification](SPECIFICATION.md#s5-ordini-di-artigianato) |
| ORD-04 · Materials entry | The order form clears materials even with a recipe selected, while the catalog already stores reagent quantities and alternatives. Prefill known requirements, scale by order quantity, present understandable names and choices, and keep the issuer's promised amounts editable. Mark incomplete data and ambiguous alternatives explicitly. [Order form](Viperium/CraftingView.lua#L84) · [Reagent reader](Viperium/RecipeReader.lua#L29) |
| ORD-05 / REC-05 · Retention | Order storage refuses a new key at 1,024 records in the destination archive. Recipe storage refuses a new key at 128 records per author, including inactive records. Add retention or compaction that preserves outstanding shipments and refunds, relevant history and replay protection for terminal records. Exercise new writes at capacity and verify old packets cannot revive closed records. [Order storage](Viperium/Crafting.lua#L77) · [Recipe storage](Viperium/RecipeExchange.lua#L227) · [Recipe cap](Viperium/RecipeExchangeModel.lua#L8) |
| UPG-01 / UPG-02 · Build inputs | Four talent IDs have explicit scoring rules. The model also uses role and primary stat, but the native primary stat is read for the local character only. The remote fallback can misrank hybrid builds. Validate Forever build profiles and the data used to identify them. Use fixtures for distinct builds of the same class and label reduced confidence when inputs are unavailable. [Scoring model](Viperium/Upgrade.lua#L61) · [Local and remote loadouts](Viperium/Upgrades.lua#L84) |
| UPG-03 · Equipment eligibility | Remote eligibility can rely on an observed equipped subclass, which can exclude a character proficient in an unworn armor type. Validate Forever proficiency reads, use verified data when available and expose unknown eligibility for the remaining cases. [Equipment reader](Viperium/UpgradeReader.lua#L338) · [Armor API research](docs/FOREVER-RESEARCH.md#armor-proficiencies) |
| UPG-04 · Opportunity refresh | Local and received profile changes invalidate the comparison cache, and offers are recalculated on demand. There is no full event-driven opportunity feed. Make the relevant changes reach the engine through profile refresh and bounded recalculation. The unified notification UI remains part of 0.9. [Profile updates](Viperium/MemberProfiles.lua#L247) · [Offers](Viperium/Upgrades.lua#L214) |
| REC-01 / REC-02 / REC-03 · Recipient evidence | Ranking uses age against current server time for offline members as well. Specialization requirements can be flagged with insufficient data to decide eligibility. Candidate UI mostly collapses unknown and stale evidence into one flag. Use verified last logout as reference for offline observations when available, and keep unknown logout explicit. Distinguish known learned, proven unlearned when readable, unknown and stale. Evaluate specialization when supported, including for explicit requests. [Candidate selection](Viperium/RecipeExchange.lua#L652) · [Ranking](Viperium/RecipeExchangeModel.lua#L94) · [Profile and recipe requirements](SPECIFICATION.md#s3-registro-membri-e-alt) |

### Calendar, groups and competitions

| Finding | Verified behavior and acceptance criteria |
| --- | --- |
| CAL-03 · Calendar text checks | A word such as `raid` in an ordinary title or description can block a social event. Avoid rejecting incidental references while enforcing the gates for actual restricted activities at creation and on receipt. [Keyword check](Viperium/CalendarEvent.lua#L25) · [Event validation](Viperium/Calendar.lua#L158) |
| GRP-02 · Departure and expiry | The model accepts a departure after the listing expires. Clarify whether expiry closes recruitment ahead of a later activity or refers to the listing's usable lifetime. Show the two times explicitly and test that submissions close at the stated cutoff. [Group model](Viperium/GroupModel.lua#L86) |
| Competition rules | The model rejects more than four rules, and the form limits rule entry to 72 characters. The six-fish tournament cannot be configured in one competition. Exercise at least six actual rules and stress-test the proposed range of 30–50 across editing, persistence and codec exchange. Check worst-case rule lengths and mixed-version handling before choosing the payload format. [Model](Viperium/CompetitionModel.lua#L36) · [Form](Viperium/CompetitionView.lua#L153) · [Wire](Viperium/CompetitionWire.lua#L77) |
| Fishing and gathering | Fishing only supplies a contextual hint and neither activity automatically scores the item obtained. Probe positive provenance, item, quantity, player attribution and duplicate signals on Forever. Include loot opened without taking it and a transfer, mail or purchase of the same item. Use automatic scores only with verified attribution and retain assisted scoring for other cases. [Evidence adapter](Viperium/CompetitionEvidence.lua#L28) · [Forever API matrix](docs/FOREVER-API.md#competition-evidence) |
| CMP-03 · Competition scale | Limits are 64 participants, 512 ledger entries and 64 pending submissions per competition; active records expire 14 days after the end. The 800-entry example exceeds the ledger only if every action generates a separate entry. Before automatic scoring, exercise that workload with bounded batching and preserve deduplication, participant attribution, auditability and reconciliation. [Limits](Viperium/CompetitionModel.lua#L6) · [Submission and ledger](Viperium/Competitions.lua#L423) |
| CMP-04 · Finalization | An organizer can seal at the end without knowing which disconnected participants hold unsent scores. Current receipts already mark late exclusions. Add a reconciliation window or an explicit cutoff and make known pending or excluded results visible. Exercise reconnecting both before and after the cutoff. [Finalization](Viperium/Competitions.lua#L632) · [Alpha receipt behavior](DECISIONS.md#final-08-review-candidate) |
| CMP-05 / CMP-06 · Archive and attendance | Retained outcomes are local. Recovery uses active competition records and does not send the independent archive once those records expire. The archive currently copies all enrolled players as participants and assigns team wins by membership. Recover public finalized outcomes for a fresh client, respect hidden visibility and separate enrollment, verified attendance, win and later corrections. Use explicit assisted confirmation where attendance cannot be observed. [Outcome creation](Viperium/Competitions.lua#L595) · [Recovery](Viperium/Competitions.lua#L736) |

### Existing decisions and proposals

- **AUTH-02 and ORD-06.** A single explicit deputy with bounded policy authority and issuer-confirmed order assignments are recorded decisions. A Vicario's ordinary capabilities are separate from the delegation to change policy. Giving every Vicario full administration or assigning offline claims automatically would change authority and conflict handling. [Decision log](DECISIONS.md#milestone-01-implementation) · [Crafting decisions](DECISIONS.md#milestone-03-review-candidate)
- **MEM-04 and REC-04.** Time played is recorded from `TIME_PLAYED_MSG`, with no automatic request found. The spec conditions the feature on API availability, so validate a native, silent collection path before planning a change. Stale bank data is already dated and flagged after 24 hours, and an unreadable bank blocks publishing. Stricter handling of known but old cache data would change the current bank policy. [Event entry point](Viperium/Main.lua#L75) · [Bank policy](DECISIONS.md#milestone-05-recipe-exchange-review-candidate)
- **CAL-02 and GRP-01.** UTC forms and displays and a five-player limit are deliberate alpha choices. Local or server time is a usability improvement that needs a recurrence and daylight-saving decision. A larger activity cap needs evidence of the relevant native group type and matching invite and attendance behavior. [Calendar decision](DECISIONS.md#milestone-06-calendar-review-candidate) · [Group decision](DECISIONS.md#milestone-07-groups-review-candidate)
- **GRP-03 and competition rounds.** Quest suggestions currently compare the local log against explicitly linked public listings. The spec calls for matching shared quests, and the recorded design scopes sharing to selected quest IDs. Spontaneous matching independent of a listing and multi-round scoring require scope decisions. [Group requirements](SPECIFICATION.md#s9-ricerca-gruppo-e-assistenza) · [Quest matching](Viperium/Groups.lua#L509)

## Milestone 0.9 development candidate

Alpha.1 contains the adaptive/manual dashboard, interactive notification history and preferences, authorized guild announcements, and the finalization register. Desktop simulation and protocol fixtures cover the new workflows. Finish native validation and collect timings during the 1.0 acceptance session, including coexistence with World of Tools. Open carryover items from 0.8 remain above. Alpha.2 completes the 0.9 development candidate with an offline notification recap, bounded finalization backfill and read-only third-peer recovery of public listings. The 1.0 acceptance session covers the native client, World of Tools and the remaining project-wide carryover.

## 1.0 acceptance

RC.1 begins the consolidated Forever acceptance session. The debug button keeps the local model checks, three-client rehearsal and anonymized native event timeline. Opening mail, the character bank, the auction house or trade runs bounded context checks in the active capture. Tests with transactions need an explicit native action. The existing Viperium order-draft command remains a player-initiated test. Auction checks cover client API availability and coexistence without introducing an auction feature. The previously agreed live gates, World of Tools, publication approval and project-wide carryover still apply.

### RC.2 pre-acceptance review

The [Forever source follow-up](docs/FOREVER-RESEARCH.md#10-follow-up-on-remaining-automation) records the API evidence and targeted native checks for the remaining automation.

| Area | Verified implementation and remaining development |
| --- | --- |
| Access and synchronization | The debug override, cached roster continuity, bounded queues, profile invalidation and public read-only reconstructions have automated coverage. RC.2 alternates publication and reply packets. Authoritative public updates still require the appropriate verified author, and profile refresh sends versioned compact pages. Category-only deltas and realistic multi-client latency remain open. |
| Profiles and recipes | Cached equipment across alts, profile filtering, explicit confirmed profession removal and offline freshness are implemented. Native evidence for specialization requirements and eligibility stays incomplete. |
| Crafting | Default 21-day deadline, 24-hour reservations, ten-second creation cooldown, reminders, post-crafting and online notifications, and late receipt reconciliation remain in scope. RC.2 gives officers public-order deadline and method edits and access to a scoped issuer journal. Receipt-aware completion and explicit evidence association are available. Exact-stack mail attachment and automatic association of native delivery evidence still depend on Forever evidence. Officer requests wait for the issuer. |
| Upgrades | RC.2 rechecks post-crafting recipients in small batches as profiles change. The score already uses supported observed combat inputs. Forever build calibration, complete specialization eligibility and proactive notification of every recipe-based upgrade remain open. |
| Calendar, groups and competitions | Italian scheduling and weekly recurrence, controlled group invitations, shared quests without a listing, expanded scoring rules, assisted fish/gather results, reconciliation and retained historical outcomes are implemented. Fully automatic fish/gather attribution and high-volume action aggregation remain open. Raid-specific behavior requires affirmative availability evidence. |
| Dashboard, release and diagnostics | Adaptive and manual layouts, notifications, announcements, finalization events, private installation and debug capture are implemented. Native game validation, World of Tools coexistence and the distribution gate remain open. |

### RC.22 guild activity signals

RC.22 supersedes the 0.7 group workflows with the owner's six activity scenarios and the PvP and role follow-ups. The board and Overview show relevant requests and planned times. The next acceptance session exercises the [RC.22 checks](TESTING.md#rc22-guild-activity-signals).

### RC.3 native automation candidate

RC.3 implements corroborated fishing and gathering scores, exact attachment drafting, narrowly scoped automatic delivery association, observed specialization fields and proactive recipe upgrade notices. The diagnostic report traces the evidence without exporting chat, item IDs, names or mail contents. The adapter behavior is covered in simulation. Native validation, build-weight calibration and the existing competition scale limit remain open. [Ordered client procedure](TESTING.md#10-rc3-ordered-client-procedure).

RC.4 adds slot-scoped local equipment reads and separate pacing for gear-only notices and private bag scans. Run the existing acceptance procedure on RC.4 and include the equipment burst scenario. [Equipment burst](TESTING.md#rc4-equipment-burst).

RC.4 live evidence confirmed the native personal fishing receipt in one direct catch and reproduced a missed fishing capture while using World of Tools Fishing+. RC.5 observed two complete personal loot correlations through the early event. RC.6 corrects ordinary Diagnostics with guild synchronization enabled. Competition scoring and abandoned-loot verification remain open. [Fishing follow-up](TESTING.md#rc6-scoring-and-diagnostics-retest).

The RC.6 live report confirms two accepted fishing results and captures outside the competition window with no corresponding score. RC.7 adds the requested fishing rule picker and keeps batch entry. Native verification of the form remains open. [Fishing rule checks](TESTING.md#rc7-fishing-rule-editor).

RC.8 shares the picker with gathering, reads corroborated gathering loot before the normal opening event, and adds enrolled-player start and end notifications. Live gathering recognition, the shared form and notifications remain pending on build 71139. [Gathering and notice checks](TESTING.md#rc8-gathering-and-event-notices).

RC.9 adds optional creature drops to gathering, using the existing item picker and personal loot checks. Native single-corpse scoring and mixed-version discovery of ordinary competitions remain pending. [Enemy drop checks](TESTING.md#rc9-enemy-drop-competitions).

RC.10 adds personal notifications for confirmed gains in all competition kinds. Native notification presentation and a two-client hidden-competition notice remain pending. [Personal point checks](TESTING.md#rc10-personal-competition-points).

The RC.10 live report confirms seven creature-drop awards. The owner reported that personal point notifications work. RC.11 trims the capture export and removes duplicate loot reads.

RC.12 covers personal loot from a verified node when the native slot-clear event is absent. Its Tauren retest reached the native loot events and failed source classification. RC.13 adds the documented cultivated object types and harvest spell, and the owner confirmed correct scoring for Peacebloom gathered through the racial. [Targeted retest](TESTING.md#rc13-cultivated-herbs).

The RC.13 native capture verifies the personal bank snapshot lifecycle, auction search and account panels, and readable mail attachments with native send confirmation. Order delivery still requires paired testing. [Surface evidence](TESTING.md#rc13-bank-auction-and-mailbox).

The RC.13 equipment capture saw one gear announcement across 14 equipment changes. The owner verified the equipment update with the pane closed. Native profession opening and crafting events were observed. The slow maintenance samples still need attribution by phase. [Equipment and profession evidence](TESTING.md#rc13-equipment-burst-and-professions) · [Current acceptance checks](TESTING.md#remaining-10-client-checks).

RC.17 implements the owner-requested tournaments with inclusive date filters, both manual and linked stages, and independent retention of confirmed totals. It also separates active and pending competitions and makes member filters and other controls adapt to the window width. Native visual and paired recovery validation remain pending. [Tournament and window checks](TESTING.md#rc17-tournaments-active-competitions-and-resize).

## Pre-alpha carryover — optional World of Tools (2026-12-08)

The owner now requires adaptive integration and standalone operation. This replaces earlier unconditional non-duplication language; historical milestone results are unchanged. Plan the following in sequence, integrating them into the existing approved pre-alpha sessions rather than renumbering historical milestones:

1. Inventory relevant World of Tools Forever features, versions, license, supported APIs, current Viperium overlap and approved standalone scope; prioritize map/quest/trainer and profession/farming guidance. Do not promise unsupported APIs or a full clone.
2. Build the character-local capability resolver and original native/standalone provider contract; connect quest/zone and Overview navigation.
3. Extend the standalone professions page, material-source catalogue and verified farming routes to use the same providers. Avoid competing map layers where the external capability already exists.
4. Review performance, privacy, compatibility, provider switching and event/loot deduplication; benchmark both modes.
5. Before alpha, test all approved capabilities with the companion active, absent, disabled, partially supported, incompatible or late-loaded, including different configurations on two characters/clients. No mandatory external dependency; record native evidence and approved residual limitations. See TESTING.md and ARCHITECTURE.md.
