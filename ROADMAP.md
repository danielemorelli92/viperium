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

Priorità: prove API rischiose subito, riuso componenti nativi, librerie mature compatibili, flussi verticali end-to-end. Evitare ottimizzazioni premature e duplicazioni World of Tools. Se API non consente automazione, progettare alternativa assistita prima di bloccare una fase. Non rinviare unilateralmente feature richieste della 1.0: proporre trade-off al committente.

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


Alpha.2 completes the 0.8 implementation for the consolidated client session. It adds author-scoped receipt recovery and a browsable archive for final outcomes, with simulated isolation across alts. Live Forever validation remains pending.
