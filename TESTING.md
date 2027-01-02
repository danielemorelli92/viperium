# Viperium — acceptance and test plan

Use unit tests for deterministic logic, mock adapter integration tests, reproducible manual Forever tests on the current build, and two or more guild clients (including different ranks). Record expected/actual, build, addon version, result and redacted evidence. No real guild data in CI fixtures.

| ID | Acceptance test |
|---|---|
| T01 | Unknown guild at login blocks sync but does not delete; confirmed denied blocks access; logout/reload persists cleanup; unrelated alt cannot access data or erase still-authorized alt data. |
| T02 | Authorized guild client loads, prefix registers; peer discovery/sync works without officers online, three clients join concurrently without broadcast storm. |
| T03 | Duplicate, reordered, truncated, oversized, malformed, stale and incompatible messages cannot corrupt state or escalate rank. |
| T04 | Offline recovery/delta, tombstones, replay and database migration preserve correct state; all peers converge for same accepted operations; missing peers clearly shown. |
| T05 | Rank changes, invalid roster and concurrent permission edits enforce policy; ordinary members cannot read restricted data or issue admin operations. |
| T06 | Profile scans reflect equip, talents, professions and known recipe changes; partial scans do not delete known data; alt replay preserves observedAt and offline reference. |
| T07 | Only the addon administrator (S12) sees roster-only rows and uncertain addon status; every other member, officers included, sees addon profiles only. No private inventory/bank/stats or local usage in any outbound payload. |
| T08 | Artisans register per profession, accept both order types; removal retains accepted orders; dashboard defaults show compatible orders. |
| T09 | Public order create/claim/release/reclaim/extend/cancel/expire; two concurrent claims; materials partial, refund warning; no state resurrection. |
| T10 | Personal order data never sent on GUILD; only verified interested peers; offline unavailable clearly indicated. |
| T11 | Trade successful vs cancelled/closed; correct partner, item, quantity, partial deliveries and multiple ambiguous orders; manually reconcile when uncertain. |
| T12 | Mail send, pickup, partial attachments, return, duplicate events; an item order is completed when its full quantity is shipped (pickup is recorded but not required, DECISIONS "Order revival and shipment notice"); a partial shipment never completes it; missing API fallback manual, no automatic transfer. |
| T13 | Upgrade score validates eligibility, class/talents/role, slot, weapons, ring/trinket slots, negative changes, unknown stats; explanations and lower-quality recipients prioritized. |
| T14 | Recipe candidate ranking around required skill, explicit wants, stale/unknown, already learned, incompatibility; own bags/bank block duplicate requests, stale bank warning; acquired or learned/expired/manual close. |
| T15 | Calendar ordinary vs restricted types, capacity/waitlist, edits, cancellation, reminders, roles and time zone; Novizio cannot create, Armigero cannot create competitions/raid, Capitano can create a raid. |
| T16 | All ranks search/assist; matching quests/roles, expiry and offline requests, no unauthorized invites, moderation restricted. |
| T17 | Fishing/gathering/hunting provenance counted only within valid event; trade/mail/purchased items excluded; disconnection and duplicates, teams/ties and corrections; unsupported detection assisted. |
| T18 | Duel and custom competition assisted, organizer finalization, score/visibility, history; excluded types absent in 1.0. |
| T18b | Battleground competition: Honor, wins and honorable kills scored only inside a battleground instance, inside the window and after enrolment; duplicate chat lines dropped; one win per visit; runs flushed on leaving or at the end within wire limits; hidden scores and sealing unchanged. A competition limited to one battleground scores only when the instance ID matches, nothing when it is unreadable; unknown IDs are refused; the choice survives the wire and can be edited before the start only. |
| T19 | Finalized event IDs deduped and preserved after compaction; no points balance other than Scaglie, which are credited only from race prizes (S13a) and never assigned manually. |
| T20 | Dashboard switches, leading subject, reset and per-character/shared profiles; stable while open; notification categories, cooldown, offline reconciliation, expiry, combat suppression. |
| T21 | Italian UI strings complete; layout/resizing, minimap, slash command; coexist with World of Tools, no duplicated map features. |
| T22 | Stress simulated roster, repeated logins, large recipe catalog; report CPU/memory/network/UI metrics and fixes; no excessive messages or frame stalls. |
| T23 | Clean installation, upgrade and removal of the replaced runtime; package contains only runtime files, assets and required licenses. |
| T24 | Unlisted distribution trial on actual CurseForge app; direct install and update verified, otherwise document alternative before rollout. |

Automated layers in `scripts/check.sh`: the unit and mock-adapter suite (`tests/run.lua`, split into parts that run side by side), the layout lint of the offline preview, the scenarios that start from the login (`tests/page_loading.lua`, `tests/login_preload.lua` and the others named in the script), the handoff fixtures in `checks/` (through `scripts/run_checks.lua`, every fixture plus each mode of `checks/farm-inventory-gate.lua`) and the Python catalogue tests.

What several clients agree on is also played at random (`tests/random_world.lua` explains how): loot of a raid (`random_loot`), soft and hard reserves (`random_reserves`), recruiting (`random_recruiting`), races with tournaments and corrections (`random_races`), events with group searches, their answers and announcements (`random_events`), orders (`random_orders`), recipes, pieces given away, wanted ones and names on Discord (`random_offers`). `random_gamepad` is one player with the joystick alone: buttons, sticks, whispers, notices, fights, loading screens, every size of the window and of the screen, with a full and an empty guild; whatever happens B gives the joystick back, the two keys work again and no button stays down for the game (`MOVES=300` for long evenings). The check plays four evenings of each, always the same. After a change to what the clients tell each other play some hundreds: `SEEDS=1-300 lua tests/run.lua random_loot`, and `STORY=1` with the seed that fails to read what happened in it; the same seed tells the same story alone. With `BOSSES=1` some members go and fight, and the client keeps their addon silent; with it `random_recruiting` can still fail when who knew of a message has left the game. A defect found this way gets its own short test.

On 2027-01-01 some thousands of evenings were played, many with bosses. They are a simulation of what the clients say to each other: they say nothing of what the game itself does (chat, trade, Master Loot, `/roll`, mail, invitations).

Release gate: all mandatory tests pass or explicit owner-approved limitation with safe fallback, no unverified automatic completion advertised as working, no critical errors or privacy violations. Tests not run must be labeled NOT RUN. Regression tests required for bugs.

## Milestone 0.1 validation scope

| Check | Offline coverage | Forever client |
|---|---|---|
| T01 | Delayed membership, confirmed loss, wrong hash and safe alt partition preservation | Unguilded alt isolation and retention of the authorized character's mapping verified. Departure from the authorized guild is NOT RUN |
| T02 | Prefix enum handling, ordinary peer discovery, no-officer convergence of the handshake, concurrent login | Two-client discovery passed on alpha.5. Officer availability and three-client concurrent login are NOT RUN |
| T03 | Channel, size, version, shape, stale revision, replay and actor validation | NOT RUN |
| T04 | Direct policy recovery, revision ordering and schema 1 fixture migration. Domain tombstones and larger snapshots remain with the corresponding domain modules | NOT RUN |
| T05 | Verified leader/deputy authority, concurrent edits, demotion and escalation protection | Owner confirmed a Vicario without Viperium administration access was denied a policy edit on alpha.5. The private test authority applied the six-role mapping on one client. Policy receipt, native leader/deputy authority and demotion are NOT RUN |
| T20/T21 | Native entry point with mock UI, Italian labels and deferred combat notification | NOT RUN |
| T23 | Reproducible archive, extracted file list and PowerShell install/reinstall in a temporary directory | NOT RUN |

On 2026-11-27, the owner supplied two diagnostic screenshots from alpha.5 on Forever 1.60.1, build 71139, Interface 16001, project 18. Both clients were authorized, verified the roster, registered the prefix with code 0, and confirmed one peer. Client A reported 10 valid messages received and 12 sent. Client B reported five received and five sent. Both reported zero failed sends, rejected messages and incompatible versions. The owner also confirmed that the reloaded client was authorized again and rediscovered its peer while the other client stayed online. The reload result is owner-reported. The owner also confirmed that `/vm permesso eventi 1` on a Vicario character without the Administration tab displayed the expected rejection. During the private alpha, a screenshot confirmed that the designated test character could open Administration and apply the six-role mapping locally. Receipt of that policy on another client, native leader/deputy authority and logout recovery remain NOT RUN. See the [client checklist](docs/DEVELOPMENT.md#client-verification-checklist-for-the-next-phase). Other acceptance scenarios are outside the 0.1 implementation and are NOT RUN.

The offline run passed 17 Lua scenarios and three packaging tests. In the 100-client simultaneous login simulation, all clients confirmed at least one peer within 65 simulated seconds. The run emitted 100 HELLO and 365 OFFER messages, plus direct exchanges for 1,390 messages in total. The largest local queue observed contained five entries. The PowerShell installer checks passed in a temporary filesystem under Linux. GitHub Actions also passed the alpha.5 Linux checks and the Windows installer fixture.

Alpha.9 single-client screenshots confirm that the temporary test character shows Signore in Overview, can open Administration, and still has its saved mapping and policy revision. The regular character's automatic role and policy receipt on a second PC are deferred until a suitable CurseForge distribution route is confirmed. The screenshots establish neither a stable refresh interval nor persistence across logout.

On 2026-11-28, the owner accepted the alpha.9 single-PC checks for stable Administration during roster refresh, retention of the rank mapping and policy revisions after relog, and agreement between native guild rank and the Viperium role on another character. These are owner-accepted checks with no additional live diagnostics supplied. Policy receipt and role synchronization on a second PC remain deferred.

An alpha.9 screenshot from a new unguilded character confirmed that shared access was denied, the roster and chat prefix were inactive, all network counters were zero, and Administration was unavailable. The Diagnostics tab showed the report. The owner reported no visible response from the slash command, addressed in alpha.10 by opening the Diagnostics pane. A subsequent screenshot from the authorized character confirmed that Administration still displayed the previously saved rank mapping after switching back. This completes the unguilded-alt isolation check.

## Milestone 0.2 member directory

The alpha.1 offline tests exercise T07's row access boundary, presence classification, removal of roster-only access after a native rank change, authorization loss, and pagination through the actual UI entry point. The owner confirmed on the live Forever client that names, native ranks and online/offline status matched the native guild roster, and that pagination worked. The comparison screenshots showed both online and offline examples and page three of six. Live verification of the ordinary-member view remains pending. If an ordinary character is available on the same account, switch to it and verify that native-only entries are hidden.

Alpha.3 exercises parts of T06 and T07 with fixtures. The addon entry point is checked for literal name search, status filtering, roster-only detail access during rank changes, equipment updates and late item links, and profession rank updates. Core fixtures exercise partial observations, timestamp retention, separate local profiles, reload from SavedVariables, and retirement on confirmed guild departure. Profile data stays local. The [single-client checklist](docs/DEVELOPMENT.md#single-client-checks-for-020-alpha3) includes the relative last-online comparison from alpha.2. Alpha.3 verification on the live Forever client is NOT RUN.

The owner confirmed in-game that alpha.3's current-character information matched on the test character and that equipment changed immediately when swapped. Screenshots showed the current characters' gear or professions, and guild-only fields when the other character's row was selected after switching characters. Both inactive profiles showed the relative offline age below one hour. Comparison of that age with the native roster was not reported.

Alpha.4 fixtures cover sorting and reversing all three headings and reading cached equipment and professions from a prior authorized character session, with the original observation time. They also cover ordinary-member access to locally observed profiles while the other character remains on the verified roster and loss of access when that row disappears. The owner confirmed that the cached gear fix works in Forever on the same installation. This is an owner-reported result for the fix. See the [alpha.4 checklist](docs/DEVELOPMENT.md#single-client-checks-for-020-alpha4).

Alpha.5 fixtures verify the **Grado** heading, rendering of known and unavailable class and level values, and both sort directions for numeric level and localized class. The owner reported the live alpha.5 checks passed.

Alpha.6 fixtures cover composable directory filters, inclusive and inverted level ranges, talent capture at login, staged and incomplete data, active group changes, and talent pagination and refresh through the UI. Profile storage and roster access keep the same authority as equipment. Alpha.6 verification in Forever is NOT RUN.

Alpha.7 fixtures cover explicit local character links, main changes, guild departure, the profession filter, rejection of linked or mismatched profession data, learned recipe capture, and retention of prior observations from omitted recipes. Live verification of alpha.6 and alpha.7 is deferred at the owner's request. See the [combined checklist](docs/DEVELOPMENT.md#combined-single-client-checks-for-020-alpha7).

Alpha.8 fixtures exercise partial bag and character-bank data, repeated play totals, direct and alt-relayed public profile receipts, retry after a lost fragment, original observation and logout times, all 500 entries in a multi-page recipe dataset, materials and requirements round-trip, and role and recipe filters. The simulated public-profile traffic is checked for whisper-only delivery, packet size and exclusion of private fixtures. Live verification, including throttling and the offline relay case on build 71139, is NOT RUN. See the [consolidated checklist](docs/DEVELOPMENT.md#consolidated-checks-for-020).

Alpha.9 keeps the previous runtime, UI and packaging fixtures and extends the existing policy and profile scenarios with stale-session and recipient checks. A separate mixed-version simulation with the alpha.8 source verified identical encoded profile bytes for the fixture, policy exchange, profiles in both directions, original timestamps and opening the alpha.8 SavedVariables without a migration. The refactored build remains pending live verification in Forever.

## Milestone 0.3 crafting alpha

The automated 0.3 fixtures cover T08 registration, eligibility and unregistering with an active assignment, T09 competing claims, revisions, partial materials, release, reassignment, expiry and rank-based public moderation, and T10 scoped whispers, snapshot retry, offline intents and isolation from officers and local alts. T11 and T12 use simulated trade and mail events. A successful native hint alone changes no order quantity. Local syntax checks, packaging and the UI entry point remain in the review suite. Live Forever client checks are **NOT RUN**. See the [combined alpha checklist](docs/DEVELOPMENT.md#combined-client-checks-for-030-alpha2).

Alpha.2 fixtures cover an item-only order, a trade matching two orders, association once across orders, material receipt and refund, the source in issuer history, shipment without receipt, a lost evidence receipt and replay, restricted whisper routing, mail pickups in both event orders, a returned attachment and unreadable mailbox slots. In-game timing, cancellation, mailbox changes, and UI behavior remain **NOT RUN**.

## Milestone 0.4 equipment alpha

Automated T13 fixtures check positive and negative comparisons, role overrides, observed talents, paired slots, uniqueness, weapon layout, tooltip numbers, native eligibility, late item data and late profile data. The integrated case reuses known complete recipe data for a personal order draft and sorts recipients from a local craft result. An older recipe row with missing completeness stays readable with unknown requirements. The main entry point runs a native UI simulation. All new live Forever checks are **NOT RUN**.

Alpha.2 adds ordinary, specialty and reagent bag cases, negative capacity and incomplete rows, native permanent stat deltas without double counting, a temporary weapon enhancement and known set piece changes. The live-entry simulation opens a comparison from a member profile. Craft result fixtures cover late item data and suppression for a matching active order. The combined Forever session remains pending.

## Milestone 0.6 calendar alpha

Automated T15 coverage exercises UTC date parsing, leap years, daily, weekly, biweekly and monthly occurrences across the Rome clock changes and month ends, the series date preview, cancelling the following occurrences, the offline change box on the calendar page, native role and configured capability limits, co-organizer and officer scope, level requirements, deterministic cap and role quotas, withdrawal after cutoff, explicit promotion, revision conflicts and cancellation replay. The multi-client fixture drops an event fragment and recovers an enrollment after the organizer reconnects. It also checks reminder thresholds and deduplication, in-combat invite refusal and the real addon entry point for event creation and signup. Forever client checks are **NOT RUN**. [Client checklist](docs/DEVELOPMENT.md#calendar-checks-for-060-alpha3).

Alpha.2 adds automated tests for stale calendar forms, scoped Lua error capture and handler forwarding, bounded event history with priority for errors, sanitization of restored entries, and the copyable UI using a synthetic error. Packaging checks compare the two deploy modes. The installer exercises changing mode at the same version. The debug export, native Lua hook and remaining calendar checks are pending on Forever.

Alpha.3 verifies that scheduled and change notifications survive deduplication for same-title events. It also exercises reserve, manual waitlist, promotion and automatic restoration through two simulated clients.

## Milestone 0.7 groups alpha

T16 fixtures exercise lowest-rank posting and applying, receiver authority, manual and deterministic automatic approval, level and role eligibility, native occupancy with no duplicate reservation, explicit click invitation, offline application recovery, old quest completion versus fresh local evidence, role/quest/zone sorting, public moderation recovery and expiry. The simulated addon window creates a listing and opens its application list. The Forever client checks are **NOT RUN**. [Combined checklist](docs/DEVELOPMENT.md#groups-and-assistance-checks-for-070-alpha2).

Alpha.2 fixtures cover approval while a live party grows ahead of the published count, suppression of duplicate invitations, edit continuity during occupancy updates, delayed application after a role restriction, and both packet orders for competing terminal actions.

## Milestone 0.8 competition alpha

Automated T17–T19 scenarios exercise restricted creation, all-rank eligible enrollment, calendar linkage, own hunting credit in the expected time and map, fallback-only loot and duel hints, unique duel pair results, offline evidence retry and deduplication, hidden score privacy, moderator corrections, team ties, stale participant roster recovery and retention of finalized outcomes. The simulated addon UI creates a fishing competition. Forever client checks are **NOT RUN**. [Combined checks](docs/DEVELOPMENT.md#competition-checks-for-080-alpha2).

Alpha.2 fixtures exercise a lost private acknowledgement before finalization, exclusion of a delayed result, character-scoped retries across one installation, safe handling of unknown legacy authors and public/hidden archive visibility after active record expiry. The simulated UI opens the competition archive.

### Corrective alpha.3

Mixed-traffic simulation transferred a 500-recipe profile while an organizer had 16 pending packets in each of four feature modules. The compact profile measured 12,814 bytes versus 31,783 in the legacy format. The complete profile used 78 messages instead of 191. It arrived in 79 simulated seconds with 55 members and 81 with 100 members, down from 148 and 154 seconds before the compact encoding. Minimum observed send spacing for the organizer was 0.5 seconds. Peak central queue depth was six and five respectively. This is a Lua harness measurement. Forever latency, frame time and platform throttling remain pending.

### Corrective alpha.4

The automated suite exercises outbox saturation before a multipublication save, queued profile replies and fixed recipe paging, conservative profession removal and combat metadata, roster continuity with suspended authorization, incomplete bank observations, delayed shipment settlement, provisional offline claims and automatic issuer reconciliation, ordinary native mail events in simulation, and draft field safety. The native UI simulation opens the live checks report and detects observed events. Packaging verifies the debug-only files and SavedVariables are absent in production.

**Forever 1.60.1 build 71139: NOT RUN** for alpha.4. The live report distinguishes available read-only probes from observed events and incomplete scenarios. Actual behavior for attachment handling, trade and mail ordering, loot attribution, lost connections, real throttling and frame time requires in-game tests. Use the same alpha on all participating clients. [Current live checks instructions](docs/DEVELOPMENT.md#live-checks-on-080-alpha5).

### Corrective alpha.5 live checks

The debug report runs 20 isolated cases for authorization, migration, permissions, messaging, outboxes, profiles, order settlement and evidence, equipment, recipe exchange, daylight saving transitions, calendar, groups, competitions and notifications. The manifest smoke test opens the same debug button used by the game. A three-client mock exercises opt-in discovery, directed exchange, role selection, offline recovery from the cache, dropped and corrupted fragments, wrong senders and channels, acknowledgement, expiry and authorization loss. Tests also cover report sanitization and exclusion of all live test modules from the production package.

**Forever 1.60.1 build 71139: NOT RUN** for alpha.5. The live three-client scenario verifies native transport on a synthetic payload. Real record recovery, mailbox and trade sequencing, and loot provenance have separate acceptance criteria. [Test and export instructions](docs/DEVELOPMENT.md#live-checks-on-080-alpha5).

## Milestone 0.9 alpha.1

The automated suite exercises dashboard ordering and local layout isolation, notice filtering and read state, announcement permissions, author recovery, expiry and anti-replay behavior, and deduplication and privacy of finalizations. The UI harness opens the overview, announcements, and notification screens. A synthetic recipe board with 100 roster members and 12,800 listings uses 20 scans of at most five roster members each. This measures a work bound. Game frame times are pending. Forever 1.60.1 build 71139 and coexistence with World of Tools remain **NOT RUN** under the agreed 1.0 client gate.

During the acceptance session, change the Home settings and character scope and reload. Open a notification linked to a calendar event, order, group or announcement and confirm that it opens the right panel. Verify the category preferences and deferred popups in combat. Use three characters to publish, update and withdraw an announcement with a second authorized officer, and verify that a member without permission can only read it. Measure the live ticker while opening the dashboard on a large populated guild and while World of Tools runs.

### 0.9.0-alpha.2

Regression fixtures cover the inbox on return, archiving before the 0.9 upgrade, replay-safe finalization import and late moderation reversals. The production relay simulation recovers a genuine public announcement across three clients while the author is offline, drops a fragment to exercise retry, then hides the recovered copy after withdrawal. The simulation also verifies that private orders and hidden competition results are excluded, and that accepted copies stay out of authoritative stores. The debug button independently checks offline classification and projection validation.

Forever 1.60.1 build 71139 and coexistence with World of Tools remain **NOT RUN** under the agreed 1.0 acceptance gate. On that build, have A publish an announcement and let B receive it. Disconnect A. Have C, who did not receive the announcement, open **Copie condivise**, select **Annunci** and press **Cerca copie** once B has been confirmed as a peer. Select the recovered announcement to verify both names and the original time. Repeat after withdrawal, with a personal order, and with an expired listing. Separately publish an applicable notice during a character's absence and recover it on return. Check the unread summary and verify that the recovered update does not trigger a toast.

## 1.0 RC.1 native surface acceptance

Start a debug capture using **Diagnostica → Avvia collaudo** before opening the surfaces. The suite records availability, verified empty data, native signals and order evidence separately. Export the report at the end of the session. For tests requiring two players, export on both installations running the same RC.1 build.

| Surface | One combined procedure | Expected evidence |
| --- | --- | --- |
| Mailbox | Open Inbox and wait for it to populate. Open the compose tab. With a matching assigned order, explicitly click **Prepara spedizione**. Review the draft, then add an approved attachment and use the native Send button. On the recipient, open the mailbox and collect the attachment. Where suitable, test a separate return and an abandoned draft. | Inbox and compose checks, draft preparation, attachment readability, send attempt, send success and pickup evidence remain distinct. A failed operation clears staged data. A record without a compatible order stays unassociated. |
| Character bank | Open the personal bank and wait for the local cache. If appropriate, move a known test item into or out of a character-bank tab using the native UI. Close the bank. | Readable tab enumeration, a fresh local snapshot, availability to recipe exchange, change refresh and stop on close. The report excludes bank contents and transfers them to no peers. |
| Auction house | Open the auction house. Run a native read-only search and open the owned auctions and bids panels as available. Repeat with World of Tools enabled. | Open and close events, browse or item-search responses, readable or verified empty panels, and readiness of the native message service. The addon's diagnostic sends no browse query, bid, posting or cancellation. |
| Player trade | With a participating guild member, open Trade and add one agreed test item. Cancel the first trade, then perform a separate legitimate trade if approved. If testing an order, use a matching staged item and quantity. | Resolved partner, readable offer, acceptance signals, distinct success and cancellation, cleanup after cancellation and optional matching order evidence. |

The automated fixtures simulate all four surfaces and fail if diagnostics send mail, withdraw an attachment, query, post or bid at the auction house, or accept or cancel a trade. The live client outcomes on Forever build 71139 and coexistence with World of Tools are **NOT RUN**.

## 1.0 RC.2 stabilization

Automated regression scenarios cover officer edits and audit visibility, assigned-order deadline reminders, transient send fairness, offline targeted work, incremental recipient comparisons, and explicit quest sharing without any group listing. Catalog fixtures use 100 members and 500 recipes each and compare sliced results with synchronous order. A local Lua 5.1 run with 50,000 matching rows reduced the largest sampled coroutine resume from 133.2 ms with a single final sort to 8.4 ms with sliced sorting. These timings describe one synthetic run on the development host. Real Forever frame timing is **NOT RUN**.

For combined acceptance, verify the returned public audit as a moderator and test denial with a normal member. Check an existing personal order remains private, then publish a consenting test order and verify that its prior private events stay with the issuer. Share the same active quest on two opt-in clients, check the listing on both, then stop sharing on one. Confirm a third nonparticipating client does not get a quest match. Native confirmation and compatibility checks remain **NOT RUN**.

## 1.0 RC.3 ordered client procedure

Use the configured debug artifact on every participating installation. Native tests on Forever 1.60.1 build 71139 and with World of Tools are **NOT RUN**. The report collects observations during a 45-minute window. Export before starting a fresh window so the earlier capture can be retained.

1. **Install.** Exit WoW, extract the Actions artifact and place the supplied PowerShell installer beside the inner ZIP. Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-Viperium.ps1`. On an authorized character run `/vm diagnosi` and confirm version `1.0.0-rc.3`, access and verified roster. Select **Avvia collaudo** and close the initial report. Use `/vm collaudo nuovo` if a new capture is needed.
2. **Single-client reads.** Change one equipped item, open an owned profession, and open the personal bank, auction house and mailbox in that order. Run a read-only auction search and open the mail compose tab with an empty draft. Use a character with a known profession specialization when available. Expected report evidence includes equipment, profession, bank, auction, mail and supported specialization capability.
3. **Fishing.** On an authorized organizer in a fishing zone create a **Pesca** competition, use **Usa la zona attuale**, set a future start and a ten-minute duration, then enroll. For a suitable local pool use `6291:1,6289:1,6308:1`. After the start, first open and close a fishing loot window without collecting, then collect a qualifying fish manually, then collect one using autoloot. The abandoned window gives no points. Readable personal receipt and slot clearing give one point per item. If the automation evidence is incomplete, preserve the finding and continue with the other scenarios.
4. **Gathering.** In a zone with copper, herbs or both, create and join a separate **Raccolta** competition with the actual zone and a future start. Suitable rules are `2770:1,2447:1,765:1`. Gather a matching node after the start. Move an already owned matching item between bags as a control. Only corroborated own node loot counts. Export the single-client report.
5. **Mail with two clients.** Use a requester and a registered capable artisan on the same candidate. Create a test personal order for four units of a transferable stackable output. Claim and confirm the order. Have the artisan open a blank mail draft with two matching stacks of two and seven units. Click **Prepara spedizione** in the order. The expected draft has the requester, order reference and stacks of two and two. Confirm the draft and send with the native button. Wait until the requester sees the shipment, then open the message and take one attachment at a time. Wait for the inbox update between attachments. Check the credited quantities and final state. A blocked attachment attempt leaves a draft to review and is recorded separately.
6. **Trade with two clients.** Create and assign a new order. With the requester receiving, place exactly the ordered output and quantity in the trade. Cancel the first trade, then repeat and complete it with both players accepting. The cancellation gives zero credit. A readable unique completed trade credits exactly the expected quantity once. Partial or ambiguous exchanges stay available for explicit association.
7. **Recipe upgrade with two clients.** Verify that a transferable recipe output would improve the recipient in **Migliorie** before learning the recipe. A registered artisan learns the recipe and opens the corresponding owned profession pane without a restrictive filter. Both clients remain online. The recipient expects one entry in **Notifiche** linking to the offers. Reopening the profession without another learned recipe gives no duplicate. Export both clients’ reports.
8. **Optional third client.** Restart the capture on three authorized characters and follow the role instructions shown in **Diagnostica**. Keep the assigned source offline until the verifier reports recovery through the cache peer. Export all three reports.

Use **Esporta collaudo**, copy with Ctrl+C and save each report as a separate text file. The report captures evidence independently from outcomes and omits chat text, item identifiers, character names, mail bodies and trade contents.

### RC.4 equipment burst

Use the RC.3 procedure on RC.4 and confirm `1.0.0-rc.4` at installation. During the single-client equipment step, leave the profile open, switch between two sets several times and stop on a known item. If the game permits a swap in combat, repeat with a supported slot. Compare the last slot with the native character pane after combat. Export the report. It lists raw equipment changes and separately records gear-only profile invalidations.

Simulated bursts assert one affected-slot read per half-second batch, a post-combat retry for unreadable equipment, a five-minute minimum interval between gear-only invalidations, and direct profile reads during that interval. Fixtures also assert that bag scans wait for combat to end and remain at least two seconds apart. Forever testing is **NOT RUN**.

### RC.4 fishing observation and RC.5 retest

The owner opened Fishing through the separate **Professions** pane on Forever 1.60.1 build 71139. A five-minute competition retained all 19 rules but finalized at zero with no verified attendance while the World of Tools Fishing+ counter showed 15 catches. A separate active capture observed one direct catch end to end through the personal receipt. The second catch with Fishing+ had `LOOT_SLOT_CLEARED` and a bag event with no second `LOOT_OPENED`. Neither catch in that follow-up was a scoring test in an active competition.

RC.5 reads fishing loot on the [documented ready event](docs/FOREVER-API.md#competition-evidence). Automated coverage includes a fast catch without a loot opening, paired ready and opened events, either receipt or slot clear first, repeated events, abandoned loot, and ordinary or item-container events. Runtime probes remain passive. The same 25 synthetic model scenarios run in the test suite. An ordinary capture sends no synthetic rehearsal traffic. Use `/vm collaudo rete` on all three clients for step 8.

The owner's RC.5 capture on build 71139 recorded two fishing `LOOT_READY` events, two readable slot snapshots, two matching personal receipts and two correlations. Neither catch produced a normal loot opening. No accepted score or new competition appeared in that capture. The report also recorded a nil access when Diagnostics rendered the inactive network rehearsal in a normal capture.

### RC.6 scoring and diagnostics retest

The UI regression fixture enables guild synchronization and opens Diagnostics while an ordinary capture is active. It reproduces the RC.5 nil access and verifies the ordinary status and export action in RC.6.

The owner's RC.6 live report on 71139 recorded two accepted fishing results. A separately corroborated catch did not produce score, consistent with the owner's reported out-of-window control. Two loot openings closed without a matched personal receipt or a recorded score. The capture shows no new Diagnostics errors on RC.6.

### RC.7 fishing rule editor

The simulated form opens the picker, resolves a late item name, filters by name, rejects zero points, saves a valid score, rejects a duplicate batch entry, applies a replacement list, adds an item link, removes it and publishes the expected weights. The fishing fixture also verifies local catalogue deduplication and zone isolation.

On RC.7, open **Competizioni → Nuova gara → Bottino e punteggi** in Orgrimmar or Mulgore. Select a listed item, assign points and check that **Inserimento in blocco** contains the same item and points. Change its score through the batch field, apply it and verify the resulting selection before publishing. The native picker check is **NOT RUN**.

### RC.8 gathering and event notices

The simulated form switches from a copied fishing competition to gathering, selects copper ore by name, verifies batch round-trip and publishes independent weights. Gathering fixtures cover a known node without a cast or a loot-opening event, duplicate event suppression, abandoned loot, ordinary and mixed sources, and a higher-rank skinning cast. The calendar and competition fixture checks participant-only start and end notices, deduplication across a reload and continued visibility of end notices.

On RC.8, start a normal capture, create and join a five-minute **Raccolta** competition in a zone with a known vein or herb. Use the named picker and set one point per item. While the competition is active, collect from the node and check that the provisional standings rise by the observed quantity. Move an already owned matching item between bags and check that the score remains unchanged. Observe the start and end notices under the current notification preferences, then export the capture. Repeat the boundary check for a calendar event when practical. The native RC.8 checks are **NOT RUN**.

### RC.9 enemy drop competitions

The simulated form enables enemy drops and saves boar meat alongside ore. A two-client fixture synchronizes the opt-in and one two-unit score through the organizer while an ordinary gathering competition in the same zone stays at zero. It checks out-of-window loot, item containers, multiple sources, a different player's receipt, replay, rejection by an ordinary competition and finalized attendance.

On RC.9, start `/vm collaudo nuovo` and create a **Raccolta** competition with **Drop nemici: sì**. Select **Chunk of Boar Meat** (769) in the loot picker, give it one point per item, use the actual zone and enroll. After the start, loot a single boar. The score should rise by the number of eligible items collected. Move existing meat between bags and verify the score stays where it is. Export the report when done. Opted-in competitions require RC.9 or later on participants' clients. Native RC.9 checks are **NOT RUN**.

### RC.10 personal competition points

The simulated ledger applies gains in all five competition kinds. It checks matching amounts and titles, consecutive equal gains, positive and negative corrections, muted notices, and a remote enemy-drop award. A hidden competition fixture checks targeted delivery, recovery from a full outbox, recipient isolation and replay after reload.

On RC.10, include the notice in an existing fishing or gathering check. Verify that a confirmed score produces a personal `+N punti` message with the title and appears in **Notifiche**. On a paired hidden competition, use RC.10 on both clients and verify that the beneficiary sees the award while the other client retains the hidden standings policy. The native RC.10 checks are **NOT RUN**.

The owner reported seeing personal point notices on RC.10. A subsequent 478-second capture recorded seven accepted scores in creature-loot sequences. It also recorded seven gathering contexts, including personal receipts with no slot-clear event and correlations without an accepted score. The anonymized report does not include the competition's rule or item IDs, so gathering points remain unverified. Bank, auction, mail and trade were not exercised in this capture.

### RC.11 focused export

The capture exports observed counters and exercised surface checks, with explicit pending states for attempted reads. It reuses the scoring pipeline's evidence for fishing and records current-version Lua errors within the capture window. The full persistent debug history stays available through `/vm log`. The profession specialization status is included after opening a profession. Native export presentation remains pending on RC.11.

### RC.12 gathering without Herbalism

The owner reported that Peacebloom gathered through the Tauren racial did not update a gathering competition on RC.10. The full log shows a recent gathering snapshot and matching personal receipt without a slot clear, with item identity redacted. The regression fixture exercises Peacebloom from a verified node with no profession cast and no slot clear, both receipt orders around closure, deduplication, different recipients, pushed items, wrong quantities, late receipts and uncertain sources.

The RC.12 capture on build 71139 recorded a separate loot window with a slot clear, closure, chat and bag update. Viperium never classified that window as gathering. No score was recorded and no Lua errors occurred during the capture.

### RC.13 cultivated herbs

The fixture scores both documented cultivated Peacebloom objects when the harvest cast is late or absent. It also checks the separately identified harvest spell, an ordinary chest after the racial activation, and a loot window explicitly opened from an inventory item.

On 2026-12-02, the owner confirmed that gathering cultivated Peacebloom (item 2447) with the Tauren racial awarded the correct points in RC.13. Live scoring in this scenario is **PASS** by owner report. Verification of the personal point notice in this scenario and the separate loot-mode and negative controls remains open.

### RC.13 bank, auction and mailbox

The owner's 305-second capture on Forever 1.60.1 build 71139 recorded the following:

| Surface | Verified in the capture | Remaining checks |
|---|---|---|
| Character bank | Tabs, a fresh snapshot, recipe exchange cache availability, refresh after a change, and scan stop on close. The owner later confirmed the banked recipe request was blocked. | Covered for the current manual pass. |
| Auction house | Native request channel readiness, browse results, search updates and owned listings. The bids panel returned a verified empty result. RC.14 later observed the complete browse results flag for an empty list. | Covered for the current manual pass. Auction data is diagnostic only. |
| Mailbox | Readable draft fields and attachments, a staged send and the native send confirmation. At the final sample, the inbox and order attachment view were empty. | Verify order draft preparation, the recipient's pickup, order reconciliation, returns and cancellation with the paired procedure. |

No Lua errors were recorded. The addon maintenance cycle peaked at 4.50 ms in 602 samples, with none reaching 16 ms. The capture covered one installation.

### RC.13 equipment burst and professions

The owner's 128-second capture on build 71139 recorded 14 native equipment changes and one equipment profile announcement. The owner confirmed the equipment update worked and reported that the equipment pane was closed during the changes. This verifies the background update and observed announcement pacing in this session. Live redraw while the pane remains open and peer receipt remain separate checks.

The capture recorded four profession openings and three native crafting results. It did not confirm a profession specialization or a stored recipe catalogue. The maintenance cycle took at least 16 ms in 4 of 252 samples and peaked at 36.14 ms. The RC.13 timer combines core work, private scans, UI refresh and live probes, so those timings do not identify their source. No Lua errors or send failures were recorded.

### RC.13 equipment comparison and recipe request

The owner's screenshots confirm the main-hand replacement of Heavehammer with Alliance Outrunner Staff and match the native values for stamina (+9), armor (-60), and weapon speed (2.50 versus 3.30). Viperium's tank weights produce +7.80 from stamina (+12.60) and armor (-4.80). This verifies the replacement and displayed inputs. The estimate's role weights still require calibration against Forever gameplay.

The owner confirmed that the request for Pattern: White Leather Jerkin (2407), an unowned and unlearned recipe, appeared in the list. The owner also confirmed all three rejection checks on RC.13: Glowing Brightwood Staff (812) was rejected for its level requirement, a request for the banked Pattern: Mender's Mail Boots (252899) was blocked, and a request for the already-learned Pattern: Forceful Medium Armor Kit (252784) was blocked. The local checks passed. Peer receipt remains open.

### RC.14 calendar capture

The owner's 1,574-second capture on build 71139 recorded two calendar saves, three signups, one lineup update and two reload or login sequences. It also recorded one recovered offline notice. The report does not identify that notice, the event start and end notices, the dates of the weekly occurrences or the selected preferences after reload. Those checks require confirmation from the client UI. Across 3,101 maintenance samples the peak was 9.60 ms, and no Lua errors were recorded.

### RC.15 short events and minimap

The UI fixture saves a one-minute event. The calendar fixture rejects a zero-minute event, synchronizes a one-minute event and verifies both notices for an enrolled player, with a reload between them. The minimap fixture checks restoration of the saved angle, dragging with a scaled minimap, and navigation to Notifications from the right click.

In Forever, drag the round minimap button to a free position. Check both click actions, then reload and check the position. Create and join a one-minute calendar event. Use two weekly occurrences to check the scheduled hour and observe both notices for the first occurrence. Use RC.15 or later on peers that need to receive events shorter than fifteen minutes. Live RC.15 results are **NOT RUN**.

### RC.16 window, dashboard and notifications

The native UI fixture opens the themed window and continues through every existing page. It checks the dashboard at the default and minimum widths, plus unread filtering and bulk read without exposing notices from another guild. The package and installer check the declared emblem file.

On the live candidate, open the window from the minimap and check the sidebar, the selected page and readable button labels. Resize the Overview to its minimum and expand it again. Confirm the card count and paging, then customize or drag a card and reopen the same layout. In Notifications, use the unread filter, open one notice and check that it leaves the filtered view. Use bulk read on the remaining notices. Combine these checks with the planned reload. Native visual verification is **NOT RUN**.

### RC.17 tournaments, active competitions and resize

In **Competizioni → Tornei**, create a tournament whose inclusive dates cover a past day and today. Add a **Tappa manuale** on the past day, paste two roster names as `Full Name = 20` and `Other Name = 12`, then confirm. Link an eligible public competition in the same interval. Score it and finalize the competition. Check that the tournament table sums both stages and that selecting a member shows their contribution per stage. Filter just the first day and verify that the second stage contributes no points there. Restore the full interval, close the tournament after both stages are confirmed and reload. The same final totals must remain visible. A second updated client should obtain the archived standings from the organizer, including both stages.

**Gare** lists the scheduled and live entries, and the ended ones until they are closed: **Da chiudere** for its organizer, **In attesa della chiusura** for the others. A closed competition appears in **Storico gare**. An expired contest without any entrants is not listed.

At minimum width and after expanding, check that the Members controls fit, long profession and rank labels have more space, and the recipe and name inputs grow. Check the calendar grid, the competition lists and an announcement or recipe field at both sizes. Live Forever rendering and multi-client sync are **NOT RUN**.

### RC.18 separate competition and tournament pages

Open **Tornei** and select an existing tournament from RC.17. Open **Competizioni** from the sidebar, then return to **Tornei**. The first page shows the competition list, and the second returns to the tournament standings. Shrink the window to its minimum height and confirm both tabs and the Administration tab fit when authorized. The smoke fixture checks both routes, saved data access after switching pages, navigation height and access loss. Native rendering is **NOT RUN**.

### RC.19 minimap artwork

Install with the bundled installer and check that the minimap launcher shows a centered green serpent inside the native gold bezel. Check it at your normal UI scale beside other minimap buttons. Drag it to a free position, reload and verify that the position persists. Left click opens or closes Viperium and right click opens Notifications. The fixture verifies the artwork path and native alignment anchor as well as both actions and drag persistence. Packaging and installer checks require both runtime textures. Native rendering is **NOT RUN**.

### RC.20 focused overview

Open **Panoramica**. Only cards with positive counts appear by default. In **Configura panoramica → Schede**, set an inactive card to **Mostra sempre**, check its count, and switch it back to **Solo con attività**. Hide an active card, change ordering modes and verify a hidden card stays hidden. Use **Ripristina disposizione** to restore the current profile defaults. In **Diagnostica**, verify role information and **Cerca altri client** remain available. Native rendering is **NOT RUN**.

### RC.21 named selectors, calendar and group board

In **Competizioni**, create a fishing competition. Select the location by name, or use **Usa la zona attuale**, then add a fish and its points by name. Open **Migliorie**, **Scambio ricette** and **Artigianato** and select a known item by name. In an order draft, add a material, set required and promised quantities, then check the saved order uses the selected material. Missing native item metadata should leave the picker open with an explanation.

In **Calendario**, choose a day on the month grid, check the adjacent agenda, create an event and check the selected day fills the form. Use **Mostra eventi di gioco** on a day with a known native entry. These rows are read-only and use the game's displayed time. Confirm a guild event can still be opened and joined. In **Gruppi e aiuto**, choose a dungeon or an active quest by name and publish a listing, then find it with the activity and text filters. Native visual and API behavior are **NOT RUN**.

A valid day without events shows an empty agenda. If native event data cannot be read, the agenda identifies that source as unavailable. The item picker fixture independently checks an available source with no match and a missing native object API. The group editor distinguishes an empty quest journal from an unavailable one.

### RC.22 guild activity signals

Run the following on updated clients on the verified guild roster.

1. With A and B sharing a quest, publish **Missioni insieme** on A. Check that B receives one alert. Try with a character who has no quest in common and has an active quest in the same zone. Then check that a similar-level character in a different zone sees the signal in Overview without an alert.
2. Select one active group quest under **Aiuto per una missione**. Check alerts on characters above and below the chosen minimum. Turn in the quest and verify the signal closes.
3. Publish one dungeon for experience, loot and a named quest. Select two offered roles and use **Programma un orario** with a future hour. Confirm the hour in the board and Overview. Check that a character within the range gets an alert and a higher-level character gets an experience warning.
4. Publish one specific battleground with compatible and incompatible readers. Check the gray level warning and linked-alt names when available. Try generic battlegrounds across the ordinary level 60 boundary, using Alterac Valley as the compatible activity.
5. Connect C after A goes offline while B retains a confirmed scheduled signal. Verify that C sees the scheduled signal with the copy label and that the owner's later direct revision takes precedence. Withdraw the signal and check the disappearance on other clients.
6. On the designated tester, open the debug build and change from the native role to Signore and Novizio. Reopen Administration and a feature with creation controls. Reload to restore the native role. Check a second character and the production build for the absence of the selector.

The model, transport and UI fixtures cover these paths in simulation. Native Forever rendering, bracket behavior and cross-client delivery remain **NOT RUN** for RC.22.

### RC.23 group board layout

Publish searches in at least two categories, including a scheduled dungeon. In **Gruppi e aiuto → Tutti**, check that each occupied category has one heading per page, the heading stays with its first result, and the time appears next to the correct search. Shrink the window to its minimum size, change pages, and verify that each category tab filters the same results. Open a new dungeon search and confirm that the checkboxes, optional schedule and gold **Pubblica ricerca** action fit at minimum height. Select **Missioni** and **Aiuto** in the form to verify their different primary labels. Native rendering remains pending.

### RC.24 automatic quest levels and dungeon selection

Open **Nuova ricerca → Aiuto**, select an active quest and click **Chiedi aiuto**. The unscheduled form has no numeric inputs. Open the published request and check the alert threshold. With QuestieDB available, test a quest whose actual entry level differs from its logged difficulty. A request whose level is unknown remains visible in the board without a level-based alert.

Open **Nuova ricerca → Spedizioni**, expand **Seleziona spedizione** and compare the entries with the native group finder, including dungeons that belong to an activity group. Click a dungeon in the list and publish a search. The catalogue should open without a text box. Native client checks are pending.

### RC.25 dungeon filtering, date controls and installation

1. Open a dungeon search at a level with native matches. Verify that the list initially contains dungeons whose recommended range includes the character. Enable **Mostra tutte** and look for dungeons above and below that range. On an activity with a suggested range and no native minimum, select a goal and publish directly.
2. Enable **Programma partenza** and verify today’s date. Open the calendar, pick a different day and choose an hour and minute. Check the published departure. Repeat for a calendar event, a competition and a tournament. Test an optional event signup cutoff and the competition result time separately.
3. With the game closed, use the bundled installer to update a recognized installation. Check that the old runtime files and temporary swap directory are gone and that the SavedVariables file is intact.

The simulated UI covers today’s default, selecting a departure day and hour, filtered and unrestricted dungeon lists and a missing native dungeon minimum. The fixture verifies installer cleanup and preservation of SavedVariables. Native client rendering remains pending.

### RC.26 dungeon search layout

Open **Nuova ricerca → Spedizioni** at the narrowest and widest addon sizes. Check that the three role cards fit above the catalogue and that each dungeon has a readable level range in the right column. Toggle two roles, scroll the list with the wheel and scrollbar, and click a dungeon. It should have the gold selection mark and keep its place when an objective changes. Enable **Mostra tutte**, pick an out-of-range dungeon, then turn the filter off. The hidden choice should clear. Add a quest and check the count and names on hover, then remove the quests with **×**. Publish a search with a selected dungeon, at least one goal and an optional planned departure.

The simulated client covers role toggles, filtered rows, scroll recycling, selection and publication. Native rendering and mouse behaviour remain pending.

### RC.27 Battleground and World PvP searches

Superseded on 2026-12-23: open world PvP searches no longer exist. The group search session is in docs/TESTER.md, steps 9 to 12.

1. Open **Nuova ricerca → Campi** at minimum window size. Check the current bracket at the top and the bracket or entry level beside each battlefield. Click an available row and verify the selection mark. With a character between levels 51 and 59, compare **Qualsiasi campo di battaglia** with **Alterac Valley**. Enable **Programma partenza** and publish the search.
2. Open **Nuova ricerca → PvP nel mondo**. Check **Qualsiasi zona**, then choose a named zone, replace it using **Usa la zona attuale**, and remove it. Publish with the zone empty.
3. Check both separate categories in **Tutti** and each category tab. On another client, check the different alert messages and verify that the battlefield uses the bracket while the World PvP search is visible and can notify at any level.

The simulated client covers both publishing paths, a locked battleground, the current-zone shortcut, clearing the zone, scheduling and category filters. Native client rendering and alert delivery remain pending.

### RC.28 dungeon quest defaults

Open **Gruppi e aiuto → Nuova ricerca → Spedizioni** with two unfinished quests for one dungeon and another quest in the journal. Select the dungeon. **Missioni (2)** should appear. Click it and select one marked **Selezionata** to remove it. Select the dungeon again and check that the removal persists. Choose a different dungeon and check that its own quests replace the previous selection. Publish and verify the quest names on the published search.

The fixtures cover exact journal and map matches, a different dungeon wing, an outdoor map with the same name, a quest ready for turn-in, and removing or adding individual quests before publishing. Native journal coverage remains pending.

### 2.0 release compatibility

1. Use 2.0.0 on a tester and 2.0.1 with minimum 2.0.0 on the administrator (Muzio). Log in on both. Check that the tester gets one compatible update notice per login and that a public record still synchronizes.
2. Set the administrator's 2.0.1 build minimum to 2.0.1. On the tester check the chat notice, missing minimap button and inactive slash commands. Log the administrator out, reload the tester and check that suspension persists. Install 2.0.1 and check access returns. Repeat with the administrator on 3.0.0 and verify major isolation.
3. Use a debug tester and open **Opzioni** on Muzio, the native leader and a regular member. Verify that only Muzio sees the test character and its reported version. Use the operational build at the same numeric version and check the report clears on observation. Check first-login notes in an operational build, reload it, and exercise the notes preference. Debug builds skip the changelog.

The test fixtures exercise receiver-side rejection, authority, offline reload, options and packaging. Native Forever delivery and suspension are **NOT RUN**.

### 2.0.1 internal refactor

The mixed-version Lua rehearsal loads the 2.0.0 and 2.0.1 manifests side by side. It covers discovery, deputy delegation, announcements in both directions and reopening the 2.0.0 SavedVariables with 2.0.1. The shared fragment fixture covers sender and total capacity, out-of-order parts, duplicate handling, checksum rejection and idle expiry.

On the next paired Forever session use 2.0.0 and 2.0.1 in the same guild. Publish an announcement in each direction and open a received detail from Notifications. On 2.0.1 switch through Members, Overview and Options at the minimum window size, then open a competition and edit a loot rule. Check that the selected page and points remain correct on return. Native rendering and delivery are **NOT RUN**.

### 2.1 personal activity suggestions

1. Use a character with a quest ready for turn-in and an unfinished quest in a dungeon in its level range. Open **Panoramica → Attività consigliate** and compare the two filters. Check experience when shown, the dungeon's named quests and the selected activity when opening **Cerca gruppo**.
2. With a known active quest that teaches an ability, compare its entry before and after the ability is learned. On an active quest with an equipment choice, confirm the highlighted reward and equipment slot through **Migliorie**. With QuestieDB already loaded, test one class-only quest and one confirmed dungeon chain.
3. Turn in one suggested quest, switch characters or gain a level, and check the new results. Change equipment with the window open and check that the estimate follows the refreshed profile.

The fixtures cover ranking, known spell exclusion, unusable alternatives, quest chains, level changes and the Overview, native quest and group draft entry points. Native coverage is **NOT RUN**.

### 2.2 quest offers and dungeon preparation

1. In a questing zone, open **Attività consigliate → Da accettare**. Compare map-sourced entries with the game map and verify **Apri la mappa**. Speak to a quest giver without accepting, then check whether **Offerta di recente** appears for a quest exposed by the native gossip API.
2. With QuestieDB loaded, compare characters at a different level or of a different class. For an eligible dungeon, compare quests already in the journal with pickups and prerequisite steps. Accept a suggested quest and verify that it leaves the pickup filter. Turn in a quest with an explicit next step and check the new suggestion. **Cerca gruppo** should still seed only the active journal quests.

The fixtures exercise completed and active quests, hidden map markers, class and level eligibility, all-of and any-of prerequisites, NPC precedence and the map button. Native coverage is **NOT RUN**.

### 2.3 standalone boss loot

1. Enable only Viperium. On a character within the native suggested level range for Wailing Caverns or The Drowned City, open **Panoramica → Attività consigliate → Spedizioni** and select that dungeon.
2. Compare one named item under **Possibili migliorie dal bottino dei boss** in **Migliorie** using its in-game item link. Confirm its score and whether the comparison is partial. If the equipped gear beats all the readable catalogue items, the card shows that no improvement was found. An item still loading has a distinct status.
3. Switch to a stronger piece for the highlighted slot. Revisit the activity and check the new priority or replacement suggestion once the profile refreshes. Use a dungeon outside the pilot to confirm it still shows its ordinary quest suggestions.

The automated fixture covers native activity matching, level filtering, ranking, choosing the strongest item per slot, and refresh after item data arrives. Native coverage is **NOT RUN**.

### 2.4 personal recipe exchange

1. On a character with Leatherworking, open **Scambio ricette → Ricette mancanti** and select the profession. Search by recipe name. Learned and soulbound-only patterns should be absent. A transferable alternative that teaches the same recipe should remain visible. An unlearned transferable pattern in the bags or scanned bank should show its location, and a missing copy should show **Nessuna copia segnalata**. Compare one skill requirement with the native tooltip. If the list is partial, open the profession and revisit it.
2. With two clients, open the requester's personal bank for a fresh scan and use **Cerca in gilda** on an unlearned recipe that the other client already owns. The holder should see an alert with the requester and recipe, with **Contatta** available from the notification. Confirm the requester still sees no public copy. Move the copy to bags if necessary, offer it explicitly, and confirm the holder's name appears on the requester's checklist.
3. Reverse the order with a second pattern. Publish the wish first and then let the holder obtain a copy. Move it between bags and bank and reload to verify the alert stays singular. Transfer the copy manually and check that the request closes on receipt. Verify that a different active request can be withdrawn from its row.

The automated checks cover both orderings, reload deduplication, equivalent items, partial data, lack of unsolicited disclosure, name filtering and existing record transport. Native coverage is **NOT RUN**.

### 2.5 Overview and visual refresh

1. Open Viperium from the minimap. Check the header, sidebar, Options and close controls. Resize the window between 680×440 and a width of at least 850. On a populated Overview, verify that recommendations and guild requests sit side by side when wide and stack with scrolling when narrow.
2. Register for a calendar event or competition starting within 24 hours. Open its banner directly from the Overview. Open a recommendation and verify the corresponding activity is selected. If The Drowned City is available for the current character, check its artwork and the legibility of its reasons.
3. Use **Opzioni → Configura panoramica** to hide an empty summary and change shared versus character layout. Reopen Scambio ricette, Calendario and Gruppi e aiuto to check labels, focus, and button readability with the shared theme.

The native client rendering check is **NOT RUN**. The frame harness checks compact and wide placement, carousel actions, options and existing page entry points.

### 2.6 upgrades and equipment comparison

1. Open **Migliorie → Per me** on a character with a known spare upgrade. Check that the item in bags appears before acquisition opportunities and the bank copy shows its last observation. Choose an acquisition opportunity and open its quest or dungeon details.
2. Open **Confronta** and choose an item by name, then repeat by dropping it onto the comparison button. Compare a two-handed weapon against a one-handed weapon and shield. Verify both replaced items, the raw stat changes and the actual scoring mode. Switch between physical and magical damage for a hybrid, then select another item to return to automatic scoring. Resize the window and check both cards remain legible.
3. Open an item recommendation from the Overview or Activity details using **Confronta**. Use **In gilda** to open a known artisan offer and verify the prefilled personal order, or open a recently crafted item to review eligible recipients.

Automated checks exercise numeric item input, shared scoring, local inventory deduplication, cursor validation, responsive comparison cards and navigation paths in the UI harness. Live client rendering and drag are **NOT RUN**.

### 2.7 loading and physical equipment offers

1. Reload and open **Panoramica**, **Attività consigliate**, **Scambio ricette** and **Migliorie** while their first reads are pending. Confirm the loading panel gives way to data or an explicit empty state. A refresh with rows already visible should keep them usable. Enable the native calendar with an unpopulated day and check its pending agenda state.
2. With two clients, open **Migliorie → In gilda → Offerte**. On the first client select a transferable bag item, then use **Pubblica offerta**. The second client should see the offer and **Contatta** if it is an improvement. Its **Per me** row should list the equipped piece being replaced. Move the item out of bags and verify the offer disappears after the next complete read. Repeat once using **Ritira**.

Simulated coverage includes the placeholder lifecycle, selection, compatible offer projection, withdrawal after a complete read, and rejection of stale replay. Client visuals and the two-client interaction are **NOT RUN**.

### 2.8 Feral upgrades and two-handed weapons

1. Equip Heavehammer on a Feral Druid and set the profile role to **Difesa**. Open **Migliorie → Confronta** with **Ruolo automatico** and compare Alliance Outrunner Staff, Striking Staff and Harpoon of Command. With the reported base stats and engine version 5, expect Harpoon of Command to score clearly higher on the Bear scale, Striking Staff marginally higher (weapon DPS counts fully in Bear Form) and Alliance Outrunner Staff lower. Confirm the offhand is shown as occupied by the two-handed weapon.
2. Select **DPS fisico** for the same item. Expect the Cat profile and a different score. Verify that changing the active shapeshift form leaves the automatic recommendation profile unchanged. Check the Harpoon comparison against its native dodge and hit percentages.

The regression tests exercise the reported item stats, the recommendations list, rating units and two-handed swaps. The live client test is **NOT RUN**.

### 2.9 standalone dungeon pilot

1. Enable only Viperium. At the recommended level for The Drowned City and before accepting **The Saltseer Captain**, open **Attività consigliate → Da accettare**. Expect Krazek and the localized Stranglethorn Vale map. Open **Confronta oggetto** if a reward improves the equipped piece. Check **Migliorie → Per me** for the same acquisition opportunity. Accept the quest and verify it moves from offers to the journal list.
2. On the Horde path, check the offers before and after the prerequisites for **The Only Good Brinescale...**. On the Alliance path, check the preparation step **An Acquaintance in Southshore** and that its two dungeon quests become available only after completion. Availability at the NPC remains the final check.
3. Use **Cerca gruppo** and select Scarlet Graveyard and Scarlet Library in turn. Confirm that a Library-only active quest appears only in the Library draft and that quests yet to be accepted are omitted from draft defaults. Check each wing's boss loot separately in **Attività consigliate → Spedizioni**. A dungeon outside the pilot should be identified as awaiting catalogue coverage.

The automated checks exercise deterministic generation, localized title preference, missing native reward data, faction and class filters, prerequisite transitions, distinct wings, journal-only group defaults and reuse of the comparison in upgrades. The live client test is **NOT RUN**.

### 2.9.1 crafting usability and eligibility

1. On a second guild character, open an owned profession with a known tradeable output and register under **Artigianato → Profili artigiano**. Keep another learned profession unregistered. On the requester, open **Nuovo ordine** and select the registered profession. Confirm that the actual output recipe appears and that an unrelated item or a recipe from the unregistered profession gives an empty search result.
2. Select the real recipe. Confirm the prefilled materials, change the quantity, and inspect them again. Resize from minimum to maximum and confirm the draft changes from a stacked layout to two panels. Add optional notes and check the same notes in the order detail after creation. Review the catalogue and the order board at both sizes.
3. Before submitting a fresh draft, unregister the only other artisan offering that recipe. Once the requester receives the update, submitting the draft should report that no eligible registered artisan remains. Verify that previously created orders still open and retain their delivery history.

The model tests and simulated UI cover those catalogue restrictions, the responsive draft, note persistence and manual material selection. The native two-client test is **NOT RUN**.

### 2.10.0 guild pilot

Use the [guild pilot procedure](docs/TESTER.md) as the current client checklist. Start with one passive paired session and combine invitations, mail and trade into one short interactive session. The remaining three-client, release installation and platform-dependent cases are recorded separately. Native outcomes and appearance still require a game client. The simulated tests cover capture filtering, exact coordinator identity, remote summary exchange, notification delivery modes and the shared interface.

The normal debug capture keeps a focused set of native signals and records applied operations. `/vm collaudo tecnico` enables the detailed probes for reproduction. A remote summary contains only the bounded diagnostic fields and is not an export of the local report.

### 2.11.0 guild pilot follow-up

The 2.10.1 live session confirms remote diagnostics, announcement, calendar and dungeon-listing exchange, a completed order delivered by trade, and a calendar invite on retry. One ordinary player mail was retrieved in the game while its order still displayed zero dispatched and zero received. The visible event-end notice was observed in the notification centre. On 2.11.0 repeat the [ordinary delivery and alert checks](docs/TESTER.md#sessione-2--due-client-amministratore-e-un-membro-di-grado-basso-2-ore) (the 2.11 guide was replaced by the 3.0.0 guide; the order step there now expects completion on full shipment). The new native outcomes are pending.

### 2.11.1 armor and Retribution

On a Retribution Paladin, open **Migliorie → Per me** with a wearable leather piece with Spell Power, a mail piece and a plate piece in the bags. Below level 40 the armor suggestions can include mail. From level 40 the armor suggestions can include only usable plate. A cloak uses the ordinary eligibility check. Open the leather piece manually in **Confronta** to verify the armor note and the **Paladino · Castigo** scale. For a character with Seal of Command, compare two similar two-handed weapons and check the contribution of damage per swing. The automated fixtures cover the level boundary and scoring. Native results are pending.

### Remaining 1.0 client checks

Superseded for 3.0.0 by [3.0.0 client sessions](#300-client-sessions); kept as history. The 2026-12-03 review uses Forever 1.60.1 build 71139, the pinned client sources and reference addons, owner reports through RC.14, and the RC.15 suite. The table sets the manual scope for the unchanged candidate. Historical **NOT RUN** entries still describe their original runs. [Source comparisons](docs/FOREVER-RESEARCH.md#rc15-manual-scope-source-review).

| Acceptance IDs | Covered by existing client evidence or automated regression | Remaining client evidence |
| --- | --- | --- |
| T01–T05, T07 | Retire standalone roster, prefix, unguilded-alt and basic discovery repeats. Run malformed packets, duplicate messages, revision ordering, migration cases, authorization lineage and packet privacy in automation. | Exercise one ordinary member and one authorized officer through a real role or delegation change. Verify the receiving client's permissions and recovery after reload. |
| T06, T13–T14 | Retire repeated local gear swaps, the usable and level-restricted comparison, bank reads, and the published, already-learned and banked recipe request cases. Keep slot permutations, arithmetic, missing metadata and long catalogue pagination in automation. | Keep one open-pane redraw and one representative profession catalogue on the receiving client, plus one specialization-dependent case on a character with a known specialization. Gameplay scoring calibration stays open independently of item-stat reads. |
| T08–T12 | Keep the full order state, expiry, replay, ambiguous matches and malformed payload matrix automated. Standalone bank and ordinary mail compose/send probes have live evidence. | Use one real order shipped with two attachments and picked up in two steps, and one trade cancelled then completed with the same matching intent. Check that the recipient credits exactly once, that a partial shipment leaves the order incomplete and that shipping the full quantity completes it (pickup is recorded separately). Include a return while an approved test shipment is available. The third-client run covers contention and personal-order visibility. |
| T15–T16 | Keep calendar arithmetic, daylight saving transitions, quotas, waitlists, revision conflicts, quest-match rules and moderation permutations automated. RC.14 observed calendar saves, enrollment and lineup. | Keep one short weekly series to verify the displayed hour and start/end notices. Use the RC.22 guild signal cases for the separate group board, and keep a player-triggered invitation in Calendar. |
| T17–T19 | Retire repeated basic catches, the out-of-window fishing control, enemy drops and Tauren Cultivation scoring. Keep hashing and replay, full loot ordering and rejection fixtures, ties, corrections, archive retention and currency exclusion in automation. | Keep one ordinary node in a configured zone, one hunting attribution or assisted result, and one paired public/hidden score visibility and finalization check. Use a completed duel as the assisted case in the paired session. Keep World of Tools enabled for the relevant capture. |
| T20–T21 | Keep notification cooldowns, isolated preferences, bounded dashboard work and debug export fixture cases automated. Retire repeated slash and basic export checks. The RC.13 and RC.14 captures also close the separate auction diagnostics checklist. | Combine short-event notices, the RC.15 minimap clicks and drag, and one dashboard or notification preference across the same reload. |
| T22 | Keep stress, fairness, retry, and queue accounting in automation. The 100-client and 500-recipe fixtures exercise the application bounds. | Collect elapsed times, errors, message failures and throttling during normal and paired play. Attribute a recurring spike before concluding which phase caused it. |
| T23–T24 | Keep ZIP contents and Windows installer scenarios in CI. | Do one live production installation and upgrade on the release candidate. Verify that only the new runtime remains and SavedVariables persist. Keep the CurseForge app install/update trial for the selected release route and owner approval. [Release gate](RELEASE.md#internal-10-release-candidate) |

#### Consolidated client sessions

Superseded by [3.0.0 client sessions](#300-client-sessions). These sessions were planned for RC.15 on build 71139; recorded results above stay valid as history.

1. **Solo.** Start one capture with `/vm collaudo nuovo`. Drag the RC.15 minimap button and test both clicks. Create two weekly occurrences of a one-minute event, check the displayed hour and enroll in the first occurrence. Verify both notices and use the same reload to check the button position, preferences and notice deduplication. Use the waiting time for one equipment change with the profile open and one ordinary node or hunting result if available. Export one report and supply the visible outcomes.
2. **Two clients.** Use the same candidate on both installations. Combine the representative profile/recipe and role checks with one calendar invitation. Run one real staged two-attachment shipment and one cancelled then completed trade. Pre-stage a known specialization or improvement recipe if available so a separate appointment is unnecessary. Use a short competition for a public update and an assisted duel for a hidden score. Check beneficiary-only notices, finalization and history. Keep one report per client for the whole session.
3. **Three clients.** Have A publish a real public record while C is offline. Let B receive it and stay online. Disconnect A, then connect C to recover the copy from B. Verify that C cannot see the personal record used in the paired scenario. Use the same session for two concurrent claims on one public order and capture any throttling. Use `/vm collaudo rete` only if a separate transport reproduction is needed.
4. **Release candidate.** Run the live package and distribution checks from T23–T24. Exercise a targeted regression when its branch changes, when symptoms recur, or when the Forever build changes the relevant native API.

## 3.0.0 client sessions

The 3.0.0 line has not been loaded in a client yet: compared with 2.30.1 the shell, every page, Scaglie, hidden competitions revealed at the seal, battleground competitions and the single administrator are new. The sessions below replace the RC.15 consolidated sessions (build 71139). The live client is 1.60.1.71542 (`docs/research/engineering/builds/forever-build-log.md`); confirm `GetBuildInfo()` and the TOC Interface 16001 in session 0. Use the same debug ZIP on every client, `/console scriptErrors 1`, one `/vm collaudo nuovo` capture per session and redacted names. The step-by-step Italian guide for testers is [docs/TESTER.md](docs/TESTER.md). Every result below is **NOT RUN** until reported.

| Session | Scope | Acceptance IDs and existing checks |
| --- | --- | --- |
| 0 · Installation | `GetBuildInfo()` and `WOW_PROJECT_ID`, installer over 2.30.1, Options "Versione 3.0.0 · Debug", `/vm hash`, loading screen steps | T01, T21, T23 |
| 1 · Solo, administrator | Every rail group and tab at minimum and normal size; `/vm`, Esc, key binding, minimap left/right click and drag across `/reload` ([RC.15](#rc15-short-events-and-minimap), [RC.19](#rc19-minimap-artwork)); Administration mapping and Diagnostics technical log; equipment ([Engine version 5](#engine-version-5-hit-and-expertise-caps-tank-weights), [shield block value](#equipment-branch-tests-2026-12-21)); Esperienza chips, Professioni map button, Guidami; weekly series of one-minute events; Tesoro ([Scaglie](#scaglie-first-version-owner-2026-12-21) step 5) | T05, T06, T13, T15, T20, T21 |
| 2 · Two clients | Policy receipt and denial for a low rank, no Administration, role preview or roster-only rows; profiles and a recipe request; mail order of 4 with two attachments and two-step pickup (completed on full shipment); trade cancelled then completed; service order; calendar invite and reserved seat; public competition with Scaglie 100/50; [hidden competition](#hidden-competitions-revealed-at-the-seal-owner-2026-12-22) with Scaglie; tournament with prizes; assisted duel; signal withdrawal and moderation ([Owner review](#owner-review-2026-12-21-notices-reserved-seats-moderation-and-administrator-seal) step 4) | T02, T05, T07, T08–T12, T14–T19 |
| 3 · Three clients | Offline recovery from Copie condivise without the personal order; two concurrent claims; administrator seal ([Owner review](#owner-review-2026-12-21-notices-reserved-seats-moderation-and-administrator-seal) step 5); throttling and loop peaks from Diagnostics | T02, T04, T09, T10, T22 |
| 4 · Battlegrounds | [Battleground Honor competitions](#battleground-honor-competitions-owner-2026-12-21) steps 1–9, including every instance ID (Darkspear Islands 2997 expected) | T18b |
| 5 · Release candidate | Production package over the debug one and on a clean install (data kept, Diagnostics hidden from non-administrators); World of Tools coexistence; `/vm minimo` raised and lowered on two clients; CurseForge only after owner approval | T21, T22, T23, T24 |

Minimap right click opens the **Notifiche** page, as its tooltip ("Destro: notifiche"), RC.15 and RC.19 expect.

## Personal progression advice

Automation checks that ready quests contribute XP to a zone without producing a separate Overview card, native offers outside the current zone rank an area, invalid offers are filtered, Fishing 225 points to Nat Pagle, owned Leatherworking suggestions follow skill-up difficulty and bag stock, and reputation enters the private character record.

Live checks on Forever are pending.

1. Open Overview on a Horde character below level 60 with quests in two zones. Check that the **Livellamento** cards describe zones. Confirm that completed quests contribute a delivery count and known XP in the zone detail. Click a zone and check its map.
2. On Fishing 225/225 at level 35 or higher, open the **Professioni** recommendation. Check the quest title, Nat Pagle and the Dustwallow Marsh map pin. Accept the quest and check that the card action opens its native journal entry.
3. On a Leatherworker with Skinning, open the native profession window and return to **Attività consigliate → Professioni**. Compare the suggested recipes with their native colours. Move a required leather stack into the bags, then gain a skill point with the profession window open. Check that the shortfall and recipe choices update.
4. With the native reputation panel closed, hand in a writ or crate that explicitly grants DSL reputation. During a local developer inspection, compare the private character's standing and thresholds with the native faction panel. Verify the values stay out of public member profiles and diagnostic exports.
5. With QuestieDB disabled, open **Attività consigliate → Zone** on a Horde character with few quest-log entries. Look for an out-of-zone candidate from the bundled index. Check the different labels for native offers and catalogued candidates. Accept one named quest and verify that it moves into the active count once. Check a cross-zone example to confirm the displayed pickup area and the work-zone map action refer to the correct maps.

## 2.14 activity results and dungeon loot

Automated tests cover retained activity results after reopening, a background refresh after an item arrives, tab wrapping at narrow widths, and the standalone Razorfen Downs loot catalogue. Client verification is pending.

1. Open **Attività consigliate → Di classe** and let the initial reading finish. Open **Panoramica**, return to **Di classe**, and check that the previous result or empty state appears immediately. Repeat after changing equipment. The previous result should stay visible while the comparison updates.
2. Resize the addon to its minimum width and expand it again. The seven tabs should wrap and return to one row, with the full labels visible at each size.
3. On a character in range for **Razorfen Downs**, open **Spedizioni → Bottino**. Check that the list includes **Silky Spider Cape** and **Abomination Chain**, that their icons show their native tooltips, and that closing the list returns to the same activity. Also check a custom dungeon such as **City of Dalaran** when the character is in its suggested range.

## Owner review 2026-12-21: notices, reserved seats, moderation and administrator seal

Automated tests cover the technical notice tier, reserved seats before and after the signup deadline, the confirmation time after an uncertain answer, signal moderation (including a forged one and a late client) and the administrator seal with an organizer who left. Client verification is pending.

1. With default notification settings, trigger a suspended access (for example a build with a wrong guild digest). No popup or notice appears; the fault is listed in the technical log on **Diagnostica** and in `/vm diagnosi`.
2. Create an event with 3 seats and 1 reserved healer seat. Sign up two damage dealers before a healer: the second waits. After the signup deadline, with no healer, the second damage dealer gets the seat within about 10 seconds and receives the seat notice. The event details show "Posti riservati fino alla chiusura iscrizioni" before the deadline and the released-seat line after it; the quota fields show the tooltip.
3. Answer "Forse", let another member confirm, then confirm: the other member stays ahead in the lineup.
4. As Signore, Vicario or Muzio, open another member's signal and use "Ritira (moderazione)". It disappears for everyone online; a Capitano sees no such button.
5. As Muzio, after a public competition has ended and its organizer has not sealed it, open it among the active ones ("Da chiudere") and seal it. Members see "Chiusura dell’amministratore" and the stored result.
### Engine version 5: hit and expertise caps, tank weights

1. On a level-60 character, open the character pane and note the hit chance shown. In **Progressione › Equipaggiamento → Confronta**, compare an item with hit rating. Expect a line "Probabilità di colpire: X% ora, Y% con l’oggetto (valore pieno fino al 8.0% contro i boss)" where X matches the pane (17% for casters), and no hit points for the part past the cap. Report X, Y and the pane value; redact names.
2. Compare the same item for another guild member. Expect "Probabilità di colpire o perizia attuali non note…" and the partial estimate note.
3. On a tank with expertise, run `/run print(GetExpertise())` and `/run print(GetCombatRatingBonus(CR_EXPERTISE), CR_EXPERTISE)` and report the values; expect a percentage and 24.
4. Compare a weapon with higher DPS on a Protection Warrior, a Protection Paladin and a Bear: expect weapon DPS to carry points for all three.

The regression tests use synthetic APIs. The live client test is **NOT RUN**.

## Equipment branch tests (2026-12-21)

`scripts/check.sh` runs the tests ported from checkpoint `2a3d2db`: `tests/upgrade_evidence.lua` (talent rules, build status, partial gates, shields, weapons, hit, inventory restarts), `tests/reward_sources.lua`, the equipment scenarios in `tests/ui_smoke.lua` (`tests/comparison_views.lua`, `tests/equip_per_me_r2.lua`, `tests/equip_per_me_manual.lua`, `tests/upgrade_item_detail_main_smoke.lua`, `tests/recovery_ui_events.lua`), and, as a separate process, `tests/attunement_barrow.lua`. The offline coverage tools have unit tests (`tests/test_dungeon_coverage.py`, `tests/test_quest_coverage.py`); run the tools themselves as described in [docs/quest-coverage.md](docs/quest-coverage.md). All use synthetic APIs; no client check is added.

Client check for the shield block value line (**NOT RUN**): on a Protection Warrior or Paladin, compare two shields with different block value in **Progressione › Equipaggiamento**. Expect "Valore di blocco: +N (P punti)" among the stats and no "(fuori punteggio)" line. On a Restoration Shaman, compare two shields that differ only in block value: expect "Valore di blocco (fuori punteggio): A → B (+N)", an unchanged score and no recommendation.

## Battleground Honor competitions (owner, 2026-12-21)

Automated tests (`tests/battleground_honor.lua`, competition and UI smoke additions) cover the patterns built from the 71139 global strings, positional conversions, out-of-instance, before-start and after-end rejection, duplicate chat lines, one win per visit, the 1000-unit split, hidden scores, sealing and the Diagnostics lines with every API missing, plus competitions limited to one battleground (a gain in another battleground ignored, an unreadable or failing `GetInstanceInfo()`, unknown instance IDs refused, wire round-trip, edits before and after the start, the form cycle and the detail line). They use synthetic APIs. The live client test is **NOT RUN**: no source has been observed in a Forever battleground.

Unverified in game: that `CHAT_MSG_COMBAT_HONOR_GAIN` fires for every Honor gain inside a battleground (kills, flag captures, base assaults, match end), the exact wording of the Italian strings, the winner numbering of `PVP_MATCH_COMPLETE` and `GetBattlefieldWinner()` (0 Horde, 1 Alliance assumed), `GetBattlefieldArenaFaction()` on Forever and the Honor currency ID (1901 assumed).

1. Before entering, run `/run print(IsInInstance())`, `/run print(COMBATLOG_HONORAWARD)` and `/run print(COMBATLOG_HONORGAIN)`. Expect `false none` and two strings each containing exactly one `%d`. Report the strings.
2. Create a battleground competition (kind "Campi di battaglia", 60 minutes, rules: 1 point per Honor, 50 per win, 3 per honorable kill), join it and wait for the start. In **Diagnostica**, expect "Messaggi Onore leggibili: sì · Rilevamento istanza: sì".
3. Play one Warsong Gulch match. Inside, run `/run print(IsInInstance())` (expect `true pvp`) and, once the match ends, `/run print(GetBattlefieldWinner(), GetBattlefieldArenaFaction(), UnitFactionGroup("player"))`. Report the values and which side won.
4. Before leaving, note the Honor shown for you in the Honor column of the native scoreboard and the Honor lines in the combat chat. Then open **Diagnostica**: report Messaggi, Onore, Uccisioni onorevoli, Vittorie and "Variazioni valuta Onore". Expect Onore equal to the sum of the chat lines; the currency total should match it (a mismatch or 0 means the currency ID differs; scoring is not affected).
5. Leave the battleground. Within about 15 seconds the organizer sees entries with source "Rilevata": Honor (split into parts of at most 1000), one win if your side won, and the kills. The total equals 1 × Honor + 50 × win + 3 × kills. Report the totals and the scoreboard Honor; redact names.
6. Gain Honor in the open world (for example a quest turn-in or a world PvP kill) during the competition: Diagnostica raises "Fuori dal campo" and no points are added.
7. `/reload` inside a second match: the run of the first part must still be sent after leaving, without duplicates.
8. Instance IDs (needed to confirm the battleground choice, especially Darkspear Islands). Inside each battleground you can enter (Forra dei Cantaguerra, Bacino d'Arathi, Darkspear Islands, Valle d'Alterac), open **Diagnostica** and report the line "ID istanza attuale: … (…)", or run `/run print(select(8, GetInstanceInfo()), GetInstanceInfo())`. Expected: 489, 529, 2997 and 30. A different number means the competition limited to that battleground would never score; report it.
9. Create a second competition limited to "Forra dei Cantaguerra" next to the one for every battleground and join both. Play an Arathi Basin match: only the competition for every battleground gets points and Diagnostica raises "altro campo". Play a Warsong Gulch match: both get points.

## Scaglie, first version (owner, 2026-12-21)

Automated tests (`tests/scaglie.lua`, UI smoke additions) cover the prize model (default none, negative, over the cap, all zero, non-integer), the wire round-trip of events (also with the creature drop flag), revisions and tournament headers and the rejection of malformed fields, edits before and after the start, credit only at the seal, shared places for ties, a fourth place and an entry without points getting nothing, every client deriving the same balance, the archive carrying the awards to a client that missed the race after pruning, team competitions, cancellation, hidden competitions credited once sealed, tournament credit only after closing with every stage held, one notice per credit that does not return after a reload, and the forms, tournament banner and column and the Tesoro page in the UI smoke test. They use the simulated client. The in-game test is **NOT RUN**.

1. As organizer (Signore or Vicario) create a competition with "Scaglie ai primi posti" 100, 50 and empty. Another member opens it: the card shows "Premi" with 1° 100 and 2° 50.
2. Edit the prizes before the start (enrolled members get the change notice); after the start the field is no longer shown. Select "Nascosta": the field stays and the hint "Classifica svelata alla chiusura della gara." appears.
3. Score two members (one more than the other), seal the competition after the end. Within a few seconds the first gets a small notice "+100 Scaglie a fine gara · <gara>", the second "+50 …". Each opens **Tesoro**: the balance and Movimenti show the prize with the place and the date. Another member's client shows the same Movimenti for them only on their own page.
4. Create a tournament with "Premi in Scaglie" 300, 150, 75: the banner lists them and the standings show the Scaglie column (+300 for the leader, gold while open). Close it: the members on the podium get the notice and the column turns green.
5. In **Tesoro** the Bottega shows "Non ancora attiva", the "In arrivo" band and dimmed items; Riscatta does nothing. Hovering Runecloth Bag and Flask of the Titans shows their game tooltips.
6. `/reload`: no notice repeats and the balance is unchanged. Report anything that differs; redact names.

## Races over a number of battlegrounds (owner, 2026-12-24)

Automated tests (`tests/battleground_honor.lua`, `tests/race_hud.lua`, UI smoke additions) cover the three scores, missing battlegrounds at 0, the wire fields, a battleground without points, a fourth one ignored, a short exit, one left early, two in a row, a match already running at the start, the wait after the time, closing with members missing, guild points, hidden races, results by hand and edits. In game: **NOT RUN**.

1. Create a battleground race of 15 minutes, "Campi da giocare" 2, "Il migliore", 1 point per Honor. Two members join.
2. Both play a battleground. After leaving, the standings show "1 di 2 giocati" with its points.
3. One member plays the second. The score is the better of the two, not the sum.
4. After 15 minutes the page says "Tempo scaduto" and "DEVONO FINIRE 1 su 2". The organizer presses "Termina la gara": the warning names the other member with "ne manca 1". "Attendi" goes back.
5. The other member plays the second battleground: the points still arrive. Close the race: no warning this time.
6. Repeat and close with "Termina comunque": the missing battleground is worth 0.
7. In every form with a time (competition, event, Cerca compagni) choose 00, 02, 08, 20 and 58: the field shows the number, never "...".

## Tournament points by place (owner, 2026-12-24)

Automated tests (`tests/tournament_placement.lua`, UI smoke additions) cover the table, ties, the floor of 1, zero and negative totals, a rare catch that changes nothing for the others, double stages, tournaments of earlier versions, the wire fields with malformed values, a team stage before and after the seal on three clients and the Scaglie of the closed tournament. In game: **NOT RUN**.

1. Create a tournament for today with "Tappa manuale": three members with 95, 62 and 62 points. Confirm it. The standings show 10, 8 and 8.
2. Open the stage: the first row shows place 1, "95 in gara" and "+10 nel torneo". Press "Vale doppio": the standings show 20, 16 and 16 and the column "T1×2". "Vale normale" goes back.
3. Link a competition of two teams and score it: every member of the winning team gets 10, the others 8 if their team scored.
4. Close the tournament. A second client with this version shows the same totals and Scaglie.
5. A tournament created before this version still shows the sum of the points.

## Hidden competitions revealed at the seal (owner, 2026-12-22)

Automated tests (`tests/competitions.lua`, `tests/scaglie.lua`, `tests/tournament_links.lua`, `tests/competition_changes.lua`, UI smoke additions) cover: during the race other members hold no hidden entries or totals while the participant keeps the sum of their whispered gains; after the seal the organizer, a moderator and the participant all hold the whole ledger, the same standings, the archived outcome with `hidden = false`, tournament totals and point totals, with no repeated gain notice; a member who comes online after the seal recovers the ledger from the organizer; a client that missed the race gets the sealed hidden outcome from the archive while a pre-3.0 hidden outcome stays with its organizer; a ledger longer than two publishing batches reaches every client; late submissions acknowledged or rejected by the published ledger; Scaglie prizes on a hidden competition credited on every client; a linked hidden stage with no provisional points confirmed from the public totals with the private request dropped; the administrator's seal of a hidden competition refused by him and by receivers; the form keeping the prizes with the hint and the "Nascosta" chip on the card. They use the simulated client. The in-game test is **NOT RUN**.

1. Organizer (Signore or Vicario) creates a short competition with "Nascosta" and Scaglie 100 for first. Two members join. The card shows the "Nascosta" chip.
2. During the race the organizer records points for both. Each member sees "Classifica nascosta fino alla fine della gara." and "Punti guadagnati: N" with only their own points; a third member sees no points at all.
3. After the end the organizer seals it. Within a minute every client shows "Conclusa", the full standings and the Registro; the chip disappears; the winner gets "+100 Scaglie a fine gara" and no second "+N punti" notice. A member who logs in later sees the same standings.
4. `/reload` on a member: the standings and the archive in **Storico gare** stay. Report anything that differs; redact names.

## Dungeon loot page (2026-12-22, redesigned 2026-12-23)

Automated tests (`tests/dungeon_loot.lua`, UI smoke additions, offline preview views `avventure-bottini*`) cover the encounter order, completeness of the groups against the catalogue, the sections of a boss, the search, the shelves of the dungeon page, a picture for every instance, the starting dungeon, row tooltips, the measuring budget and the page layout at the default and minimum window size. They use the simulated client, which draws no portraits. The in-game test is **NOT RUN**.

1. Open **Dungeon & Raid › Bottini**. Expect the dungeon you are in, or the one recommended in Consigliate, with its picture on top.
2. Look at the boss list for five seconds. Each boss first shows its initial, then its portrait. Report by name the bosses that keep the initial, end as an empty ring or show the wrong creature. Rare bosses have a blue ring.
3. Choose Maraudon, then a boss. Items are cards with icon, slot and gain. **Tutti** adds the items of other classes. Report any item your class can use that **Per me** hides.
4. Click an item: its detail opens with the comparison. The button to Equipaggiamento opens the same item with the same gain. Shift-click with the chat open links it.
5. Click the dungeon name: the page of pictures opens, with "Adatte al tuo livello" first. Scroll it all: every dungeon and raid has a picture. Choose one.
6. Write part of an item or boss name in the search. The first search of a session reads every dungeon and should finish in about 30 seconds without a hitch.
7. In **Consigliate** turn the pages: each expedition has its own picture and its text stays readable. **Bottino** opens the page on that dungeon.
8. Resize the window to its minimum and maximum: nothing overlaps. At the minimum the boss list shows only the portraits.

## Dungeon strategy guide (2026-12-23)

Automated tests (`tests/dungeon_guide.lua`, UI smoke additions, offline preview views `avventure-guida*`) cover: a guide for every instance, a strategy or a listed gap for every encounter, valid plans, actions and texts, the client's spell names with their fallback, the switch to and from Bottini and the page at the default and minimum size. The simulated client draws no portraits and no spell icons. The in-game test is **NOT RUN**.

1. In **Dungeon & Raid › Consigliate** press **Guida**. Expect the guide of that dungeon on "Panoramica".
2. Choose a boss: portrait, drawing of the positions, ability cards. Report cards whose icon or name does not match the ability described.
3. Press **Bottino**, then **Guida** on another boss: each page opens on the same boss.
4. Enter a dungeon and open the page: it shows that dungeon. During the run, report every strategy that does not match the fight, with boss and ability.
5. Sunken Temple › Gasher says that it comes from Classic.
6. Resize the window to its minimum: the list shows only portraits and glyphs, nothing overlaps.
7. Sunken Temple › Panoramica: three maps with the bosses' portraits, and a click on a portrait opens that boss. Shade of Eranikus is the last of the list. Onyxia's Lair › Onyxia: three phases, each with its drawing and its abilities. The colors of the ground are dark and the text on it is readable.
8. In the temple, report where the maps and the order of the way do not match what you see.
9. Every card has an icon, none a green square or a question mark; the cards of "Nemici" are named after the enemies.
10. Hyjal Summit and Barrow Deeps › Panoramica: three and two maps. In the raid, report bosses, stairs and doors that are on another side.

## Home suggestions, Reputazioni and Home settings (owner, 2026-12-22)

Automated tests (`tests/reputations.lua`, `tests/milestone09.lua`, UI smoke, preview lint) cover: a suggestion at every level from 1 to 60, subject order and focus, hidden sections, reputation texts and steps matching, missing points and completions, and migration of sections hidden with the old menu. They run on a simulated client. Not yet verified in game: the values of `C_Reputation.GetFactionDataByID` for factions never met, the published gains, quest IDs and vendor positions.

1. Open Home on a low-level character and on a level 60. "Consigliati per te" lists up to four rows on both; each button opens the matching page on that subject.
2. Open **Progressione › Reputazioni**. Compare the standing and points of two or three reputations with the game's own reputation panel. A reputation never met says "Da iniziare".
3. Do one listed delivery: the points gained match the "+N" of the step (without bonuses) and the bar moves. Report a different number with the reputation and step.
4. Visit one listed vendor: the reward standings match the page.
5. Home › **Personalizza**: choose Reputazioni in "In primo piano", it moves to the first row. Switch off Professioni: its rows disappear. Turn on "Solo per questo personaggio", change a switch and log another character: that one is unchanged. Ripristina shows everything again. `/reload` keeps the choices.
6. With an earlier version that had a hidden card (for example Annunci), update: it stays hidden. Report anything that differs; redact names.

## Contextual pictures and borders (2026-12-22)

In game, with the default UI scale and then with UI scale 0.64 (Opzioni di sistema › Grafica):
1. Dungeon & Raid › Consigliate on Maraudon, Stratholme and a Scarlet Monastery wing: the hero shows a picture of the dungeon across its whole width, dark on the left under the text. Expected: no black box with a single icon. If only the zone map shows, report which dungeon; if only the glyph shows, run `/run local t=UIParent:CreateTexture() print(t:SetTexture("Interface\\LFGFrame\\LFGIcon-Maraudon"), t:GetTextureFileID(), EJ_GetInstanceForMap and EJ_GetInstanceForMap(349))` and report the output.
2. Home: tiles of dungeon, zone and profession suggestions show a picture or icon, not the generic book or key. On a window taller than the default the first suggestion is taller with its picture on the right.
3. Every button, chip and panel keeps its bottom border at both UI scales.
4. The window banner changes picture when you move between Home, Gilda, Artigianato, Dungeon & Raid, Eventi and Tesoro; the emblem, title and buttons stay readable over it.
5. Gilda › Membri and Annunci: each member shows a round class emblem; a member of unknown class keeps the initial.
6. Attunement, Reputazioni (a faction), Bottini and a calendar event whose place names a dungeon (for example "Maraudon"): a picture on top. On the minimum window size the event detail hides its picture and keeps the description visible.

## Planned functions completed on 2026-12-23

Automated: `tests/profession_routes.lua`, `tests/race_hud.lua`, "a suspended client hears only the administrator…" in `tests/releases.lua`, the played time tests in `tests/run.lua`, the Guidami modes of `checks/farm-inventory-gate.lua` on a normal build, and the previews `progressione-professioni-alchimia`, `-sartoria`, `-incantamento`, `gara-riquadro` and `gara-sorpasso`. The client steps are session 6 of [docs/TESTER.md](docs/TESTER.md), **NOT RUN**.

## Auction prices of the materials (2026-12-23)

Automated: `tests/auction_prices.lua` and the previews `progressione-professioni-prezzi` and `progressione-professioni-alchimia-prezzi`. They use a simulated client. On Forever: **NOT RUN**.

1. With World of Tools active, open the auction house and wait for its scan. In Progressione › Professioni › Conciatura every material on sale shows a unit price and the note says "World of Tools". Compare two prices with its window. If the note names another source, report it.
2. With Auctionator active and World of Tools off, make a scan in Auctionator: the note says "Auctionator" and the prices match its tooltips.
3. With both off, `/reload`, open the auction house in Orgrimmar and touch nothing for about 10 seconds. Expected: the list shows profession materials, no error, and Professioni says "letti da Viperium".
4. Still with both off, after 15 minutes open the auction house and search something at once: your results stay on screen.
5. Open a merchant that sells thread or vials: that material shows "dal mercante" or its price without an auction price.
6. Read a profession window with two or more recipes that give points: the line "Più economica tra quelle che conosci" or "È la ricetta più economica" appears when their materials have prices.

## Reputation rewards (owner, 2026-12-23)

Automated tests (`tests/reputations.lua`, preview lint) cover the list data, level versions, the class and profession filter and the grouping, on a simulated client. In game:

1. **Progressione › Reputazioni**, choose The Defilers, tab **Ricompense**. "Per me" lists only your armor type, weapons your class can use and trinkets for your class; "Tutte" lists everything.
2. Click a belt: the detail shows the versions by level and the game's own stats. Another level changes the item shown.
3. At a vendor you can reach (for example Rettrick for Gadgetzan) compare the list and the standing of each item with the vendor window. Report missing or extra items with the reputation's name.
4. Narrow the window to its minimum: a click on a reward opens it in place of the list, "Ricompense" goes back.

## One recipe, grouped Home, reputation items (owner, 2026-12-23)

Simulated client only so far. In game:

1. Open your profession once, then Home, Progressione › Professioni and the guide: all three name the same recipe. The Materiali box says why it was chosen and names no other recipe to craft.
2. With auction prices read, at Leatherworking 205 with Nightscape Headband learned and Nightscape Pants not, expect "Crea Nightscape Headband" everywhere. Without prices, expect "Impara Nightscape Pants" everywhere.
3. Craft until the skill rises: the recipe may change, but always in every place.
4. Home: suggestions of one kind stay under one caption. An item from a reputation shows its gain and the points left; "Vedi" opens it in Ricompense. Compare the gain with the item's comparison in Equipaggiamento.

## Home: next step, expeditions, missing readings (owner, 2026-12-23)

Automated tests (`tests/home_advice.lua`, `tests/auction_prices.lua`, UI smoke, preview lint) cover the level rule, the gathering step of the guided Leatherworking batch, open quests, items of two builds and each missing reading. They run on a simulated client. In game:

1. Open Home, then the guide of each profession named there. If the guide's first step is gathering, Home says what and where; otherwise it says "Prosegui la professione al prossimo passo". Report a row that differs, with the first step of the guide.
2. A profession whose guide makes an item above your level is not in Home. Report by name one that still is.
3. In "Spedizioni adatte a te" hover the items: the tooltip opens. With two specializations each item names its build. The quests listed are not completed ones.
4. On a character that never opened the bank with Viperium, "Completa i dati di Viperium" asks for it. Open the bank: the line goes away within a few seconds. Repeat with a profession window, the mailbox and the auction house. With nothing missing the box is gone, also after `/reload`.

## Italian names from QuestIT

Needs QuestIT 1.0.5 or later. **NOT RUN** on Forever.

1. With QuestIT active, open Progressione › Professioni and Guidami: recipe, trainer and materials have the same names as in the trainer's window.
2. Dungeon & Raid › Bottini: items and bosses are in Italian. Search the same item by its Italian name, then by its English name: both find it.
3. In QuestIT choose English and `/reload`: every name in Viperium is back in English. Switch back.
4. Publish a "Cerco aiuto" group for a quest. A guild member without QuestIT reads its English title.
5. Disable QuestIT and `/reload`: English names, no Lua errors.
6. Still without QuestIT, open Classe › Guida PvE › Preparazione, Equipaggiamento, Professioni and Reputazioni: statistics, builds, slots, professions and factions are in English ("Stamina", "Bear", "Trinket"), sentences in Italian, no braces.
7. Enable QuestIT and `/reload`: the same names are in Italian ("Tempra", "Orso", "Monile"). Choose English in QuestIT and `/reload`: English again.
8. With QuestIT and the official names of abilities chosen in its settings, open Classe: the abilities in the sentences and over them have the names of the spellbook, also in the class quests, where the names still open the map.
9. Classe › Bear › statistics: Expertise is at the end, under "Su pochi oggetti".

## Reputation quests completed (2026-12-26)

**NOT RUN** on Forever. In game:

1. Hand in any quest of Ratchet, Booty Bay, Gadgetzan or Everlook and read the chat: Powderfuse should rise by about half. If it does not, report the quest: the Powderfuse guide depends on it.
2. Progressione › Reputazioni › Powderfuse › Guida completa: after the quests of the port the next step is those of the other goblin towns.

3. Ricompense: compare the level 48 prices of The Defilers or Darkspear Raiders and the Whistle of the Venomhide Ravasaur with their merchant. After the visit "circa" is gone.

## Complete reputation guides

Automated tests (`tests/reputations.lua`, page loading, preview lint) cover the data and texts of all 19 guides, quest and phase states, completions and the first opening. **NOT RUN** on Forever. In game:

1. **Reputazioni**, a reputation under way: the standing and the points in the picture are those of the game's own panel. Three chapters, no empty or green square.
2. **Come salire**: the open stage starts from the standing of the character. The gold button leads to the right place.
3. Click a source: how and where open under it, a second click closes them. Make one hand-in or kill: the points match the "+N" (without bonuses) and the times left go down by one.
4. Click a later stage: it opens with its words and its sources. At Exalted only one line says **Fatta**.
5. Goblin towns: at Neutral or above, the cloth quest is not offered and no stage under Neutral is named.
6. **Cosa ti apre**: a reward opens in **Ricompense**. **Con chi parlare**: a row opens the right zone and point.
7. **Missioni**: a quest you completed is under "Fatte". Report one that is not, with its name.
8. Drag the window to its minimum size: nothing overlaps, and rewards and people are under the advice.

## Fishing loot and long fishing races

Automated tests (`tests/fishing_loot.lua`, `tests/ui_smoke.lua`, preview lint) cover the zone data, the suggested points, the measured percentages, the page, and a simulated 30-minute race with 40 anglers in which every client ends with the exact totals. **NOT RUN** on Forever. In game:

1. Eventi › Gare › Nuova gara, Pesca: the duration is 30. Open the loot in Thunder Bluff: three fish with percentages, the rare catches, and the junk closed.
2. Press **Usa punteggi suggeriti**: every fish has points and the rare catches carry "Speciale". Change one value, go back and open the page again: the value stays.
3. **Cambia zona** to The Barrens: the list changes, and the suggested points follow only if you did not edit them.
4. Start a short race and catch five fish: the race window counts each at once, and the standings within about 30 seconds.
5. `/reload` in the middle of the race: no catch is lost or counted twice.
6. Two or more members with this version, 30 minutes: compare each member's catches with the register at the end.
7. Compare the percentages with about 100 catches of your own in one zone, and report large differences.

## Notices over the game

Automated tests (`tests/ui_smoke.lua`, `tests/notifications.lua`, `tests/rehearsals.lua`) cover the column, the waiting notices, the time, the texts and the saved place. In the game, with Impostazioni › Diagnostica › Prove:

1. Run every notice of the list: each card is at the left over the chat, its texts are inside it, and one soft sound plays.
2. Run the notices in a row: three cards at most, one over the other, and the next comes when one goes.
3. Drag a card, close it and `/reload`: the next notice appears where you left it. Try the upper and the lower half of the screen and the three sizes.
4. "Un dungeon che ti serve": click the card to open it, again to close it. The check mark answers at once.
5. Outside the rehearsals, click a real notice: Viperium opens on its page. Right click: the options open.
6. During a fight no notice appears; it comes at the end.

## Checks on what members send

`tests/security.lua` covers results, deletions, waiting records and texts sent by a changed client. In the game, with two clients of the guild:

1. Finish a race with Scaglie and let a member who was offline open Storico gare: the result and the Scaglie arrive.
2. Delete an old event with an officer: it goes for the other client too.
3. Open the profile of the other member: equipment links, talents, professions and recipes look as before.
4. `tests/race_permissions.lua` covers who organizes races, permissions saved before and races already stored. In the game, a Capitano sees no button to create a race or a tournament, and in Amministrazione the "Gare" column can be set only for Signore and Vicario.
5. Install a package made with `--unconfigured`: the window says that it is not a package of the guild, and the shared pages stay closed.
## Award log (owner, 2026-12-24)

Automated tests (`tests/award_log.lua`, the rehearsal `awardLog`, preview pages `tesoro-registro*`) cover credits, hand-written corrections, deletions, repricing, recounted ties, tournaments, late results, a sum equal to the balance, and that only the administrator reads and writes the log. **NOT RUN** on Forever:

1. On Muzio open **Tesoro › Registro**. On another character, also of a deputy, the tab is absent.
2. Close a race with Scaglie 100 to the first and one correction. Within a few seconds the winner has a line "+100", and the detail names organizer, who closed it and the correction with its reason.
3. Delete that race. The first line stays, a second one says "Ritirati per eliminazione" with who deleted it, and the balance goes back. The detail still lists the correction.
4. `/reload`: the lines are the same and none is repeated.

## Where to gather (owner, 2026-12-25)

Automated tests (`tests/gathering.lua`, the rehearsal `gathering`, preview pages `dove-farmare*`) cover the data, the order of the zones by rank, level and price, areas and loop, materials, the fallback and the places found by the guild. The previews have no map picture, which only the client has. **NOT RUN** on Forever:

1. **Progressione › Professioni**, a gathering profession, **Dove farmare**: the picture of the zone is under the places, and they fall on land, not off it.
2. Compare three places of the map with the herbs or veins in the zone.
3. **Vai all'area 1**: the pin appears on the game's map at the same point. Reach the area and leave it: the pin moves to area 2.
4. Set a pin of your own, then press the button: yours stays and the window says so.
5. Reduce the window, move it, fight: it fades and comes back. `/reload`: same position and form.
6. Guidami on a gathering step, **Mappa**: the window opens on the zone of the step.
7. Gather where the map has nothing: the place is on the map of another member within three minutes, in the light colour.

## Points, Scaglie and enrolments by hand (owner, 2026-12-25)

Automated tests (`tests/adjustments.lua`, the rehearsals `raceEnrolled` and `scaglieGiven`, preview pages `*-assegna`, `*-togli`, `*-iscrivi`, `tesoro-registro-mano`) cover who may decide, forged and malformed packets, places and prizes before and after the closing, taking too much, enrolments, late and missing records, an organizer on an earlier version, deletion and tournaments. **NOT RUN** on Forever:

1. On Muzio and on the guild leader open a race of somebody else: **Assegna o togli** is there. On a deputy it is not, and **Registra risultato** has no correction.
2. During the race give 20 points and 50 Scaglie to an enrolled member. Within a few seconds the standings of every client change and the member gets the two notices.
3. Put out a member. The member sees why there is no **Partecipa**. Enrol them again: their points come back.
4. Close the race, then take 10 points from the winner. The total goes down, place and prize stay.
5. On Muzio, **Tesoro › Registro** has a line for each step, with author and reason, and the balance is right.
6. Log in with a member who was away: the same numbers within a few minutes, while Muzio or the guild leader is online.

## Scaglie with no event (owner, 2026-12-26)

Automated tests (`tests/adjustments.lua`, the rehearsal `scaglieDirect`, preview pages `tesoro-movimenti-mano`, `tesoro-assegna`, `tesoro-togli`, `tesoro-registro-fuori`) cover who may decide, forged and malformed records, taking too much, deletion, the log and recovery. **NOT RUN** on Forever:

1. On Muzio and on the guild leader open **Tesoro**: **Assegna o togli Scaglie** is under Movimenti. On a deputy and on a member it is not.
2. With no race open, give 10 Scaglie to a member who is online. The page stays open and lists the decision; within a few seconds the member gets the notice with the reason, and the new balance.
3. Take the 10 Scaglie back, then try to take one more than the member has: it is refused.
4. On Muzio, **Tesoro › Registro** has both lines, with author and reason, and no race.

## Links to Discord and Telegram (owner, 2026-12-25)

Automated tests (`tests/desktop.lua`, the rehearsal `guildLink`, preview pages `link-*`) cover the accepted addresses, who may set them, delivery, removal and the layout. **NOT RUN** on Forever:

1. On any member, at the bottom of the menu: both buttons are there. Press **Discord**, then Ctrl+C: it says "Copiato" and closes. Paste in the browser: the address is complete and opens the guild's server. The same with **Telegram**.
2. As the administrator, **Discord**, **Cambia link**, paste another invite and press **Salva per la gilda**: a member who is online has the new one within a minute.
3. On that member there is no **Cambia link**.
4. Paste another site as the administrator: it is refused and the old link stays.
5. Save an empty field: the button disappears for the members who are online.

## The own Discord name (owner, 2026-12-28)

Automated tests (`tests/desktop.lua`, preview pages `gilda-discord*`) cover the name from the app, the inheritance, false claims, the names chosen by hand in the old versions and the layout. **NOT RUN** on Forever:

1. Without the access in the app, Gilda › Discord e Telegram says to press **Accedi con Discord** in the app. There is no **Sono io**, and a click on a name does nothing.
2. After the access your name is there and your character appears beside it, also on another member's client within a minute.
3. Log in with another character of the same account, also a new one: the page already has your name.
4. A member who had pressed **Sono io** and never signed in has no character beside the name any more.

## Collezione

Automated tests (`tests/special_quests.lua`, `tests/rehearsals.lua`, preview lint) cover levels, races, bags, chains, obtained rewards and the page. **NOT RUN** on Forever. In game:

1. Curiosità & Mondo › Collezione: the bags listed are bigger than your smallest one. Equip a bigger bag: the smaller offers disappear.
2. A reward you own, or whose last quest you did, is under "Ottenute".
3. Choose Cozy Sleeping Bag: six quests in order, the current one in the gold frame. **Portami qui** opens the map on the right zone.
4. With one of these quests in the journal the row says "Nel diario" and the second button is **Apri nel diario**.
5. Home shows at most two "Ricompense speciali"; "Vedi" opens the chosen reward. Personalizza la Home turns them off.
6. Report any reward the quest does not give, with its name.
7. Diagnostica › Prove › "Collezione con ricompense in ogni stato".

## Guides to the game's events (owner, 2026-12-25)

Automated tests (`tests/world_events.lua`, the rehearsal `worldEvents`, preview pages `eventi-mondo*` and `home-evento`) cover dates, hours, quest states and layout. **NOT RUN** on Forever:

1. Until 2 January 06:00, open **Curiosità & Mondo › Eventi mondiali**: "In breve" shows only items for your class, level and professions; hover them and check that the tooltip has no red line except a profession rank. Choose one: the page that explains it opens. In **Missioni** quests already done say "Fatta", those in the journal "In corso".
2. Press **Mappa** on Kaymard's quest: the map opens on Orgrimmar with the pin beside the tree.
3. Finish a quest or open a present: its card changes within a few seconds and the number on Home goes down.
4. Hover the items: the tooltip is the item named on the card.
5. On Sunday between 14:00 and 17:00 the menu **Cambia festa** offers **Fishing Extravaganza** (**Gara di pesca** with QuestIT). After 17:00 it is gone.
6. After 2 January 06:00 the tab and the Home row are gone, until the Faire on 4 January 04:00, which says Elwynn Forest.

## Quests already taken

Automated tests (`tests/special_quests.lua`) cover not taken, in progress, ready and handed in. **NOT RUN** on Forever. In game:

1. Take the first quest of Cozy Sleeping Bag at the ruins in The Barrens. In Collezione it says "Da consegnare" and **Portami qui** opens Westfall at 37.4, 50.7.
2. Hand it in: without `/reload`, **Portami qui** leads to the next one.
3. With a quest that asks to collect something, half done: the map opens where it is collected, never on the giver. With two things to collect in two places it opens on the first unfinished one.
4. With a quest that asks for a crafted item (Coolant Heads Prevail, Frost Oil): the journal opens and the chat says how to get it.
5. Repeat 3 in Reputazioni › Guida completa › Missioni and, during an event, in Eventi mondiali.

## Class guides (owner, 2026-12-25)

Automated tests (`tests/class_guide.lua`, `tests/ui_smoke.lua`, preview pages `guida-*`) cover talents, statistics, rotation timing, texts and layout. **NOT RUN** on Forever. In game, on a Druid and then on each other class at hand:

1. Open **Guida di classe** from the side menu (the name reads in full; with the menu collapsed it is the open book): the build you play is chosen (under level 60 a Cat gets **Per salire**). **Guida PvE**/**Guida PvP** and **Cambia build** change the whole guide; the menu marks your build, and changing it keeps the chapter open. Every ability has a real icon, not a question mark.
2. **Talenti**: names, places and ranks match the game's talent window; your own points are the first number. Change a point: the page follows.
3. **Rotazione**: the choice of the fight, where there are two, is beside the title. With the mouse on an ability of the order its description appears. There is time to read each line; a click on a phase plays from there, a click on an icon stops there, **Ripeti fase**, **Pausa**, **Indietro** and **Avanti** work, and it stands still when the page is closed. Report any drop of the frame rate.
4. **Preparazione**: "Tu: …%" is the value on the character sheet; every statistic has a real icon.
5. **Preparazione › Consumabili**: hover the items; the tooltip is the item named.
6. Shrink the window to the minimum: the chapters stay in one row, and the text under the name of the build does not touch the menu.
7. **PvP › Avversari**: nine classes, each with the icon of its ability. In a battleground check that the stuns and interrupts last as written (Druid: Pounce, Bash and Feral Charge).
8. On two characters of different classes, each sees only the guide of its own class.
9. **PvP**: every specialization of your class has a guide. **Preparazione** names a build such as "Furia · PvP": choose it in **Progressione › Equipaggiamento › Per me**, under **Contro altri giocatori**. The list changes in favor of Tempra; the automatic build comes back with the first entry of the menu.
10. Report any advice that does not match what you see while playing, with the ability's name.

## Where to find every recipe (owner, 2026-12-26)

Automated tests (`tests/recipes.lua`, preview pages `artigianato-ricette*`) cover every item of the catalogue, the order of the sources and a merchant seen by the guild. **NOT RUN** on Forever. In game:

1. Open **Artigianato › Ricette › Ricette mancanti** and a rank group: every row says where the recipe is found. Click one: the panel lists its sources with names.
2. Visit a merchant the page names for a recipe you miss: it sells it. Report a recipe it does not sell.
3. Open a merchant that sells a recipe the page gives another source for: back on the page that merchant is the first source, also for another member after the next exchange of guild data.

## Hunting races without the combat log

Automated tests (`tests/competition_catches.lua`, `tests/ui_smoke.lua`) cover own kills, pets, several deaths at once, strangers' kills, hidden values and when the events are registered. **NOT RUN** on Forever. In game, outdoors, with a hunter or a warlock if possible:

1. Create a **Caccia** in the current zone with the creature you are about to kill, starting in a few minutes, and join it.
2. After the start kill one creature yourself: the points go up by one kill, once.
3. Run `/run print(GetStatistic(1487))`, stop attacking and let the pet finish a creature, then run it again. Expected: the number is one higher and the race has one more kill. Report both numbers. Repeat with a warlock's demon.
4. Kill several with one area spell: all of them count.
5. Stand beside someone else who kills the same creature without your help: nothing is added. In a group, each kill goes to whoever landed the blow.
6. Kill the creature after the end, and one in another zone: nothing is added.

## Pages of a new character

1. Impostazioni › Diagnostica › Prove › "Personaggio senza professioni": nine main professions with two marked "Consigliata" for your class, then the three secondary ones. "Mappa" opens the city with a pin on the trainer.
2. Prove › "Personaggio di livello 5: quanto manca al primo dungeon": Ragefire Chasm, "ti mancano 8 livelli" and its quests with who gives them.
3. With a character of level 1–10: Progressione › Esperienza with an empty log shows quests to take; "Portami qui" leads to the giver. After learning the first profession, Professioni shows its card and the second to choose.
4. Dungeon & Raid › Bottini: until a face loads there is a skull, never a letter.

## Stutters and advice of Guidami (owner, 2026-12-26)

Restart the game after the update: there is a new file. **NOT RUN** on Forever.

1. Start Guidami on Conciatura, open the profession window and craft ten pieces in a row: no stutter, and the CPU of Viperium in the addon list shows no jump. Repeat with Guidami off.
2. Buy materials at the auction house with Guidami on: no stutter, and the counts follow within a second.
3. After the first craft of "Crea 5 × …" the recipe stays the same until its last craft, also when another one becomes cheaper.
4. With a recipe that needs Cured Thick Hide: when Thick Hide and Deeprock Salt together cost at least a tenth less than the finished one, Guidami asks for them ("Serve per creare tu …"), then to convert them all. When they cost more, it asks for the finished ones, but still uses a hide already owned if curing it pays.
5. With Guidami on a yellow recipe that asks for about 10 crafts, make them one at a time. Expected: the recipe never changes, the number goes down by one at each craft, also after the points it aimed at, and a new recipe is chosen only after the last. Repeat with `/reload` halfway. **NOT RUN**.
6. Leave some Thick Hide in the bank: the first step is to take them.

## Prequests in Dungeon & Raid (2026-12-26)

1. Diagnostica › Prove › **Prequest di un dungeon**. Expect Maraudon with "Prima di cercare gruppo" on top, one chain with two steps done and the third to hand in.
2. With your own character open Dungeon & Raid › Consigliate. Compare the prequests of one dungeon with your journal: a finished one must not be listed, one in the journal must say "In corso" or "Da consegnare".
3. Press **Mappa** on a quest to take, on one in progress and on one to hand in. Expect the giver, the place of the objective and the character who takes it back.
4. Take a quest listed under "Missioni da prendere". Within a few seconds it moves to "Da fare nel dungeon" and the count on top grows by one.
5. With every quest taken the line on top turns green: "Sei pronto per cercare gruppo".

Native coverage is **NOT RUN**.

## Blacksmithing with Mining, Alchemy with Herbalism (owner, 2026-12-26)

Automated: `tests/profession_pairs.lua`, the sweep of `tests/preview.lua` and the previews `progressione-professioni-forgiatura-estrazione`, `progressione-professioni-alchimia-erbalismo` and `guidami-forgiatura-estrazione`. In the game, **NOT RUN**:

1. With both professions, Progressione › Professioni shows one card with two ranks. Open it: **Guidami** is there, also after opening the Mining window once.
2. Follow a step with bars missing: ore to gather, then the smelting (**Professione** opens Mining), then the craft.
3. With Mining too low for the bar: the step raises Mining, or sends to its trainer at the cap.
4. The same with Alchemy and Herbalism.
5. Beside a missing material press **Asta**: Guidami says to buy it, with the cost, and names where to gather it as the alternative. Press **Raccogli**: the zone comes back first, the auction cost under it.

## Arrow and World of Tools 1.3.9 (2026-12-27)

Automated: `tests/pointer.lua`, the rehearsal `pointer` and the preview `freccia-destinazione`. On Forever: **NOT RUN**.

1. With World of Tools active and a quest tracked, press **Mappa** beside a trainer. Expected: its map opens on the place, its arrow points there, no Viperium arrow appears.
2. Press **Mappa** in the Guidami window, then finish the step: the arrow goes to the next place.
3. Disable World of Tools, `/reload`, press the same **Mappa**. Expected: Viperium's arrow with name and distance. Turn around: it keeps pointing there, and it is green when you face it. It closes on arrival.
4. Place a pin of your own on the map and press **Mappa**: your pin stays, and Viperium's arrow points to the place.
5. Open a class quest and a dungeon quest in the journal, with and without World of Tools: the book button opens the guide. An ordinary quest has none.

## How to get a piece of equipment (owner, 2026-12-27)

Automated: `tests/item_sources.lua` (every shipped item has rows for every source) and the previews `progressione-equipaggiamento-ottenere-*`. On Forever: **NOT RUN**.

1. Progressione, Equipaggiamento, Per me, group **Nel mondo**: each row says who drops it. Select a random drop: **Come ottenerlo** is above **Cosa cambia**, with the level of the enemies, the zones and the auction price if the auction house was read.
2. Select a piece with a chest, a named creature or a merchant and press **Mostra sulla mappa**: the map opens on the place.
3. **Da fabbricare**, with the profession and without the recipe: it says what is missing and where the recipe is. Learn or read the recipe: it turns to "Sì, conosci già la ricetta". Without the profession: who can make it in the guild.
4. **Missioni**: with an earlier quest of the chain still to do, **Parti da** names it and the map leads there.
5. A dungeon piece: boss and chance in rows.
6. A random drop or a named enemy: under the rows, the picture of the zone with the points. Change zone with the buttons, if any. Compare a few points with where the enemies really are.
7. Click the small map: the window opens over the main one, can be moved, closes with Esc. In that zone the blue point follows the character. **Mostra sulla mappa** closes it and opens the game's map (or that of World of Tools) on the crowded spot of the zone shown.

## Guidami in Sunken Temple, trial (first run in game on 2026-12-27; the balconies fixed after it NOT RUN)

1. Enter Sunken Temple: the window opens on the optional Atal'alarion with the entrance hall; "Salta" goes to "I sei difensori". Check that the four ways out are where it draws them, with north at the top like the minimap (the portal above, corridors 1 and 2 below, 3 on the right), and lead where it says.
2. Climb to the upper ring: "Hall of the Cursed" appears in green and the ring is green on the map. If no name appears anywhere in the dungeon, the client gives none: note it.
3. Kill a defender and open its body: it gets its tick. Click another on the map: it fades.
   On a balcony of the statues or of a defender the map stays on that ring.
4. Go down to the pit, then into Jammal'an's room: the drawing of the positions and his abilities show before the pull and stay in the fight.
5. Kill him: the window moves on to Dreamscythe by itself. Same for the other bosses.
6. `/reload` halfway: the run is where it was.
7. Diagnostica > Raccogli diagnostica: the line `PROBE walk` lists the rooms met.

Opening the window again (NOT RUN):

1. In Sunken Temple or Alcaz Prison a button with a gate is beside the minimap one. Close the window with the X, press the button: it comes back where the group is. Press it again: it closes. Outside the button is gone.
2. While searching for companions the two buttons do not cover each other, also after dragging the main one around the minimap.
3. Inside, open the page of that dungeon and press **Apri Guidami**. Outside, or on another dungeon, the button is not there.
4. Go out by the portal, with the hearthstone and by dying: window and minimap button go within a second. Go in again: the window is open, also if it was closed before.

## Guidami in Hyjal Summit (2026-12-28)

Automated: `tests/dungeon_walk_forever.lua` and the previews `dungeon-seguimi-hyjal-*`. On Forever: **NOT RUN**.

1. Enter: the window asks which wing first. After Bandalar it points at the first boss of that wing; walk into another wing instead: once the game names the place, that wing is in front.
2. **Tappe** › **Cambia percorso**: another wing first, the dead bosses keep their tick.
3. Note where the game shows "The Rootspire", "Verdant Labyrinth", "Southern Peaks", "The Undergrove", "The Sunken Monolith", "Hyjal Caverns", "Burial Chamber", "Emerald Antechamber" and the name of the last platform. Diagnostica > Raccogli diagnostica lists them (`PROBE walk`).
4. Check: the shaft south-east of the lake and the jump, how to go back up from Gharalis, the flight near Tracker Stillwind, the ramp under Bandalar, the portal beside Nythus.
5. On a second evening choose **Gli ultimi tre boss**: it starts from Council of Thorns.

## Names and map of the class quests (owner, 2026-12-27)

Automated: `tests/class_quests.lua`, `tests/ui_smoke.lua` and the previews `missioni-classe-luoghi` and `missioni-classe-nomi`. On Forever: **NOT RUN**.

1. Guida di classe › Missioni, as a Druid "La saggezza dei guardiani": in the step the names are light blue. Point at Gordunni Warlock: name and zone appear. Click: the map opens on Feralas, near 61, 56.
2. The map of the step has numbers 1 to 4 in Feralas, none over another, and the list under it names them. Point at a row: its number lights. Click a row and a number: the map opens there.
3. A quest with several steps: a click on another step opens it with its own map.
4. Compare a few places with where the enemies really are.
5. Same step: under the shrine of Feralas, **Prima**, **Dove** and **Riuscito se** say that the effect of the shrine must be active, that the curse goes anywhere, and what to see. Follow them and note any row that is not so in game. Then look at a quest of another class with an item to use.

## New layout (2026-12-28)

Automated: the whole Lua suite, `tests/rehearsals.lua` and the preview lint of every page at the default and the minimum window size. On Forever: **NOT RUN**. The sections above keep the old page names; [docs/TESTER.md](docs/TESTER.md#dove-si-trovano-le-pagine) has the table from old to new.

1. Point at each symbol of the menu: name, description and pages appear, and the pages can be clicked. Reputazioni is under Esplora, and a reputation opened from Panoramica or from the guide of a piece still opens there. The button at the bottom widens the menu; `/reload` keeps it.
2. Open every page and tab at the default size and with the smallest window, with UI scale 1 and 0.64. Report cut or overlapping texts, and pages that feel slow to open.
3. Panoramica: change the guides followed, `/reload`, then log another character: its list is its own.
4. Equipaggiamento: at most five choices for each piece, each with its effort. Report a choice that makes no sense, or an effort that is wrong, with the name of the piece. Open the guide of one from a quest, one from a dungeon and one from an artisan.
   With a tank and a healing build, change talents: the name on the right follows them within seconds and the scores change. The bar under a piece is full and green when nothing better is listed, short and red when the best choice is much better.
5. Finish a dungeon with a guildmate who has the same version. Out of combat the officer's Quadro shows it once, with two guildmates. Report the dungeon if it is missing.
6. An officer creates a raid in Calendario for Onyxia's Lair. Two members sign up. Each sees in Raid di gilda their own percentage of the pre-raid best in slot, the pieces that would improve it and the average; only the officer sees the names. Report a piece that is wrong for the build, or a percentage that makes no sense. In Equipaggiamento the same pieces carry **Bis pre-raid** when they are among the choices. Who withdraws disappears. Of who has 3.96.0 or later the best piece counts, also in the bags and in the bank, and the percentage is the one of the Quadro; only the percentage and the places are shown.
7. Chi puoi aiutare on an artisan: every row names a member, a piece they can use and what is needed. Report proposals that are too expensive or useless.
8. Cerca: an item, a recipe, a member and a page. The first search may fill in over some seconds, without a hitch.
9. Artigianato: a new order from one client, accepted in its row from the other, up to the delivery.
10. Diagnostica › Prove: the rehearsals of the squad, the board and who can be helped.
11. Gilda › Quadro at 60, with two members on this version: click a name; for each place the piece on the left is the best the member owns, with "addosso", "in borsa" or "in banca". Put a better piece in the bank, then sell one: within about 5 minutes the other client shows the change. "Crea evento" opens the calendar form with the dungeon written.
12. Sotto il 60: compare "Vuoti" and "Vecchi" of one member with their character sheet.

## Page of a dungeon quest (2026-12-28)

Automated: `tests/dungeon_quests.lua`, `tests/rehearsals.lua` and the previews `avventure-missioni*`. On Forever: **NOT RUN**.

1. Dungeon › a dungeon › **Missioni**: the list has the quests of your character, and finished ones are gone. **Portami alla prossima** opens the map on who gives the first one.
2. Open a quest in your journal: the first step is done, the next one in evidence, and the counts are those of the journal. Report a count on the wrong step.
3. Take, finish and hand in a quest with the page open: it follows within a few seconds.
4. A step with a boss: **Guida** opens the page of that boss. The arrow back returns to the dungeon.
5. In a party, with a member who has the quest and one who does not: "Nel tuo gruppo" names them correctly. If it never appears the client does not answer: note it.
6. In Maraudon do The Pariah's Instructions and compare the drawing with where the five Khans are.
7. Report every step that is wrong in game, with the name of the quest.
8. A quest to take: under the steps there is the map of its zone, complete also where you have never been, with the mark on who gives it. A click opens the game's map there. Take the quest: the map goes away; finish it: it comes back on who takes it back.
9. In Blackrock Depths, **What Is Going On?**: Commander Gor'shak is "dentro il dungeon" in every step, and the mark is at the entrance in Searing Gorge.

## The way to a dungeon (2026-12-28)

Automated: `tests/dungeon_entrance.lua`, the rehearsal "Davanti a un dungeon con la chiave" and the previews `entrata-*` and `avventure-dungeon-due-entrate`. On Forever: **NOT RUN**.

1. Dungeon › a dungeon › **Portami qui**: the map opens on the entrance and the arrow points there. At the portal, report the dungeon if the arrow ends more than about 30 yards away.
2. Blackrock Depths from Thorium Point and Blackrock Spire from Flame Crest: the arrow goes to the nearest side of the mountain, then to the portal.
3. Scholomance or City of Dalaran: the card appears just outside, says whether you have the key and goes away inside. Without Portami qui it never appears. In Zul'Farrak it never appears.
4. **Non mostrare più**: gone for that dungeon also on another character; Opzioni › **Mostra di nuovo** brings it back.
5. Close the arrow, or choose another place on a map button: the card does not appear at the door.
6. `/reload` on the way: the arrow comes back.
7. Gnomeregan: the first stop is Scooty in Booty Bay; after the transporter the arrow points to the dungeon.
8. Stratholme: check the place of **Entrata di servizio**, the least certain of all.

## Quests to share in the dungeon (2026-12-28)

Automated: `tests/dungeon_share.lua`, the rehearsal "Missioni da condividere nel dungeon" and the preview `missioni-da-condividere`. On Forever: **NOT RUN**.

1. Two guildmates, both with this version, in a party in the same dungeon. One has a quest of the dungeon that the other can take: within about ten seconds the window names the other.
2. **Condividi**: the companion receives the quest and the button says **Inviata**. Once taken, the name goes away. If nothing arrives, note what the chat says.
3. A companion who has the quest, finished it, misses a prequest or is too low is never named. Report the quest and the reason if one is. A companion without Viperium, or with an older version, is never named either.
4. Close the window, then let another member in: it comes back with the new name only.
5. During a fight it does not come up. Alone, outside, or with the option off it never appears.

## Search outside the guild (2026-12-28)

Automated: `tests/outside.lua`, the rehearsal "Ricerca fuori gilda" and the preview lint. On Forever: **NOT RUN**.

1. Diagnostica › Prove › **Ricerca fuori gilda**: filters, **Scrivi**, **Invita**, **Chiedi posto**, **Pubblica il gruppo**. Nothing leaves the client.
2. Alone, start a dungeon search. With a guildmate online of the right level **Cerca fuori gilda** is not in front before ten minutes, but **Dettagli** already opens the page. Without one it is in front at once.
3. **Cerca fuori gilda**, then **Aggiorna**: compare names, classes, levels, zones and notes with the game's own finder for the same dungeon. Report an error in red, an empty list where the game shows people, or a guildmate on the right side.
4. Change class, level, style and language. Languages count from the next **Aggiorna**.
5. **Scrivi** to someone who agreed to the test: the line appears once, the answer arrives in **Messaggi** and also in the chat.
6. **Invita** one player: the second click within two seconds is refused. When the player joins, a guildmate with the addon sees **Esterno** with the right role and no name.
7. A guildmate presses **Mi interessa**: the place counts as taken before entering the party.
8. **Gruppi** › **Chiedi posto**: one whisper to the leader, in the language of the client.
9. **Pubblica il gruppo**, the step never tried by anyone: the group appears in the game's finder with the chosen style. If the message says that the game did not take it, **Apri Cerca gruppo** opens the game's window. Report which of the two happened. Then **Togli l'annuncio**.
10. Fill the fifth place: the search in the guild ends, the window says **Pronti a partire** and offers to remove the listing.
11. Party member who is not leading, raid, combat, inside a dungeon: a short sentence says why the action cannot be done, never an error in red.

## The party and the roles of a dungeon search (2027-01-01)

Automated: `tests/outside.lua`. On Forever: **NOT RUN**. Close and open the game again first: there is a new file.

1. A starts a dungeon search as Healer, B presses **Mi interessa** as Tank. Invite B, a guild member who did not answer and somebody without the addon, all by hand. In Compagni, A, B and a member outside the party see all four, and the same places missing.
2. Within a few seconds the party shows A as healer and B as tank, with no click. Report any "has been blocked" message, in a window or in chat: `UnitSetRole` is the function. Do it with the gamepad interface too.
3. Change the own role from the menu of the game: it stays. Choose a role again in Compagni: the party follows.
4. With an older addon on A and B as leader: about six seconds later B's client sets A's role.
5. Somebody leaves the party: the place is free again for everybody.
6. The fifth enters: the role is set like for the others, and about twelve seconds later the search closes by itself.

## The windows that follow step by step, new look (2026-12-28, NOT RUN)

1. After the update close and open the game again: there is a new file.
2. Guidami on a step with a merchant or a trainer: the header shows the picture of the profession, a small map shows the zone with the gold dot on the spot, only **Portami qui** is gold. Make the window lower from the corner: the map goes and the written zone comes back.
3. Guidami in a dungeon: one piece of the bar for each step, the floors are tabs, all the actions stand in one row and the signs say their name under the pointer. In a fight only the strategy is left.
4. Reduce both windows to one line and move them: they come back in the same place after `/reload`.

## Guidami in Ragefire, the Stockade and the Scarlet Monastery, trial (NOT RUN)

1. Enter each wing of the Scarlet Monastery through its portal: Guidami opens at once with the name of that wing. If it stays closed in the first hall, it opens in the first named room (Chamber of Atonement, Huntsman's Cloister, Training Grounds, Chapel Gardens). Note which of the two.
2. In the Library, after Doan: the step of the Scarlet Key passes by itself when the key is in the bags.
3. In the Cathedral, Mograine and Whitemane close together, only at the end of the fight.
4. In Ragefire and the Stockade the steps pass with the death of each boss, in any order.

## Access with Discord (2026-12-28, changed on 2026-12-29)

Automated: `tests/desktop.lua` (what the app wrote, traffic, the name of the access), `cargo test -p viperium-desktop-core` (OAuth2 flow against invented answers, the local page, the old folders removed). On Forever and against Discord: **NOT RUN**.

1. With the app open and the new addon installed, close the game and open it again. The list of addons shows only Viperium and ViperiumDB, in the game and on the screen of the characters.
2. Gilda › Discord e Telegram: join or leave a voice channel, wait a little over a minute, write `/reload`. After about twenty seconds the list is the new one.
3. A second member without the app sees the same list.
4. In the app, Discord › **Accedi con Discord**: the browser opens, then the window says "Tu sei …". After a `/reload` the page in the game shows that name with "Dal tuo accesso con Discord".
5. **Scollega** takes the name away in the same way.
6. In the app, **Entra nel server** opens the invite in the Discord program, open or closed before the click, with no page of the browser. On a PC without Discord it opens the browser.

## Recruiting campaigns (owner, 2026-12-29)

Automated: `tests/recruiting.lua` (turns, waits, contacts, texts, history, traffic), `tests/random_recruiting.lua`, `tests/rehearsals.lua`, the previews `reclutamento-*` and `quadro-campagn*`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files. Dati e diagnostica › Prove: the seven of the recruiting, alone.
2. A recruiter in a city: Gilda › Reclutamento › **Avvia la campagna**, choose the look, **Invia**. The text appears once in General and the button counts five minutes. If it says that it was not sent, note whether the line is in the channel.
3. Fly over two zones: the button changes zone with the General channel. In a dungeon it says that General is not there.
4. A second member online sees the invitation within a minute. Both in the same city, after the wait: the button is of one, then of the other. A message of one starts the wait on both.
5. A character outside the guild whispers to the helper: **Passa a un reclutatore**, the recruiter takes them and presses **Invita**: a window has `/ginvite` with the name selected. Ctrl+C, then Enter, Ctrl+V, Enter without touching the mouse: the invitation leaves, the window says **Invito mandato** and closes, and so does the contact. Try also with one who is in another guild and one who declines: note the sentence of the game.
6. `/reload` in the campaign: it goes on. The last recruiter leaves: it ends for everybody and is in Quadro › Reclutamento.
7. **Recluta da solo** with a campaign off, then the same zones with a second recruiter.
8. A deputy changes a text: the leader reads it in **Modifiche** with the name of the deputy, one line for each change; the pointer on the line shows the text before and after that change, also when the same text was changed again later.
9. **Scrivi** on a contact, then close the chat without a word: five minutes later the card is back with **Non gli hai ancora scritto**. Write for real: the contact goes among **In corso** and the card is a line with **Invita**.
10. Two invitations by hand one after the other, one accepted and one declined: each contact has its own end, and Statistiche counts two invited and one who joined. Invite somebody who has just left the game: not counted, and the card says **Ora non è in gioco**. Note the sentences of the game.
11. A whisper arrives in a fight, another in a dungeon: no card and no sound, the number on the minimap button goes up. The card comes at the end.
12. A helper leaves the campaign and joins again: their contacts are gone, those of the recruiter are not.
13. A friend of Battle.net who is not in the guild whispers during the campaign: no card.
14. The round button while the zone waits: the ring fills clockwise without jerks, starts again at a new message and pulses at your turn.
15. Right click on the name of a stranger in the chat: note whether the menu has an entry to invite to the guild. If it has, the card can say so in place of `/ginvite`.
16. After a `/reload` write `/ginvite` with a name by hand: it leaves. Then **Scrivi** on a contact, send a line, and use **Invita** with its window: note whether the game blocks it until the next `/reload`.
17. **Avvia la campagna**: one sound, when it starts. Joining a campaign of another recruiter is silent. **Invia**: a smaller sound at each message, none when it is not your turn. **Recluta da solo**: the sound of the start too. When the wait of a zone ends, or in a free zone, the button that comes on has its own sound, once; with a second member the turn that comes back is silent. Note whether they are pleasant and tell apart from the notices.
18. Cross a border during a campaign: the button says **Aspetto il nuovo General** until the chat says that the channel changed, then it lights up or shows the wait of the new zone. Note where it stays so for more than half a minute, and the name of General in the chat there. Try a city, its gates and a cave.
19. With the window of the addon open on Reclutamento, **Chiudi campagna** as the last recruiter: the question is in front of the window.
20. A long conversation with who answered: one card and one sound at first, then one line that nothing moves. Answer from the chat, without **Scrivi**: the same. Close it with the X, go on talking, `/reload`: it does not come back. A second person writes meanwhile: their card is under the line.
21. **Non riguarda noi** on a card, **Non interessato** in the page: they write again, at once and after twenty minutes, and nothing appears.
22. Write in General in two zones, receive an answer and invite who answered; after three minutes the client of the leader or of a deputy has in `yields`, in the saved variables, one record of that day with the messages, the answers and the level of the newcomer under the right zone.
23. A contact accepts the invitation: who invited has one card with **Dai il benvenuto**, the others none. Press it: one line in the chat of the guild and one whisper to the newcomer, both with their first name. Note whether the game lets both leave from one click. With another, wait five minutes with **Contatti** open: the button goes away by itself.
24. Talk with a contact, press **Invita**, go on talking: in Contatti a click on the row shows what was said until **Invita** and nothing after. Another recruiter of the campaign reads the same within a minute.
25. Quadro › Reclutamento › **Rendimento**, as the leader or a deputy: the messages of the last campaign are under their zone, hour and day. Click a zone: the other tables follow it, a second click lets it go.
26. Two recruiters with this version. One talks with a contact and stops: within six minutes the other reads the last message in Contatti; after half an hour both have it among **Chiusi**, **Senza seguito**. The contact writes again: the line is back on screen and the row among **In corso**.
27. **Ci pensa** on the line of who you talk with: the line goes away, both recruiters have them in **Da risentire**. The other one writes to them: the row has the name of the other. An invitation without an answer is there after half an hour.
28. Statistiche: **Com'è andata con chi ha risposto** agrees with the page Contatti; the same in Quadro once the campaign is over.

## Wished pieces and their road (owner, 2026-12-29)

**Hidden since 2026-12-31** (`Wishes.enabled`): the steps below wait until it comes back. What to check now, **NOT RUN**: no trace of it on the tooltips, in the dressing room, under a linked item, in Percorso BIS (two tabs, two goals), in the guide of a piece, in Dungeon › Bottino, in Opzioni and in the key bindings of the game; `Alt+V` does nothing and can be given to something else; the reserves of a Raid still show on the tooltips.

Automated: `tests/wishes.lua` (list, sharing, changed clients, order of the steps, key, chat link, dressing room), `tests/rehearsals.lua`, the previews `bis-*`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files. Dati e diagnostica › Prove: the two notices and the two pages of "Lo voglio", alone.
2. Pointer on a piece in the bags of a merchant, on a player you inspect and in the loot of a dungeon: the tooltip ends with **Lo voglio** and the key. Press it: the window says that it is saved. If the row has no key, look in the options of the game, key bindings, Viperium.
3. Ctrl+click on a piece: the dressing room has its name and **Lo voglio** at the bottom, over the character and not over the buttons of the game. Click on an item linked in the chat: the button is under its window.
4. Percorso BIS › I miei «Lo voglio»: **Guidami**, **Lo segui**, the ×, the order. Cosa fare: **Portami qui**, **Cerca gruppo**, the three goals on top.
5. Follow twelve and one more: the window asks which one rests.
6. Buy or loot a saved piece: it leaves the list and a window says so.
7. Two members with the same piece in the list: each reads the name of the other on its tooltip within a minute. One turns the option off: the name goes away.
8. Opzioni › **Mostra «Lo voglio» sugli oggetti** off: the row is gone from the tooltips, `Alt+V` still saves, a piece of the list still says **in lista**.

## What a piece asks for (owner, 2026-12-30)

Automated: `tests/piece_costs.lua`, the previews `bis-percorso-catena`, `progressione-equipaggiamento-guida-catena` and `progressione-equipaggiamento-guida-real`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files.
2. Open the guide of a piece of the second dungeon set: the quest of the chain is the one you are at, and the piece of the first set is the one Mokvar asks your class for.
3. Open the guide of a piece of Pix Xizzix: the Real held are those of the currency window. Kill a boss that gives one: the number goes up within seconds. Compare the Real of a full run with the number of the guide.
4. Open the guide of a piece sold for a reputation: the points missing are those of the reputation window.
5. A piece of a quest already done or in the journal: its steps say so.
6. Percorso BIS › Cosa fare › Pre-raid BIS: one row for the chain and one for the Real in "Nel frattempo".

## Percorso BIS (owner, 2026-12-31)

Automated: `tests/wishes.lua`, `tests/upgrade_pages.lua` (every place of a build with its steps, no build), `tests/pre_raid.lua` (counts of the goals), the previews `bis-*`, `home` and `menu-largo`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files.
2. From level 56 the menu has **Percorso BIS** first under Migliora; below it the page is not in the menu, in Cerca, in the wheel of the joystick (an empty place that does not light up) or in Panoramica. Panoramica: a few seconds after the login its card is the first of "Stai seguendo"; a click opens the page.
3. Cosa fare: choose each of the three goals. The counts agree with what you wear; the choice is still there after `/reload`.
4. Adesso: the pieces, the reasons, **Portami qui**. The rows of "Nel frattempo" open the guide of the piece or of the reputation.
5. Cosa mi manca: click every place, then Pre-raid BIS and BIS in the middle: the steps are those of the piece chosen.
6. (Waits: "Lo voglio" is hidden.) Press **Lo voglio** on a piece, then **Vedi il percorso**: it opens Cosa fare. Buy or loot a followed piece: Personalizzato counts it.
7. A character below 60 and one without talents: the page says what to do.
8. A narrow window (the smallest): nothing is cut in the three tabs.
9. Raid di gilda opens on the next raid; from Quadro a raid opens there.
10. A build with the second dungeon set (Bear, for one): Adesso names the pieces of the build, and under each "Prendi" the one to hand in.
11. The menu at the top right: each build of the class shows its own road; Panoramica and Equipaggiamento stay on the build in play. "Build attiva" goes back.
12. After the update close and open the game again. Click the card of Adesso, a row of Poi and each one of Nel frattempo: the detail opens, "Torna a Cosa fare" goes back. The buttons of the steps work; a piece opens its guide.
13. Below level 60: Adesso is something that can be finished now, or **Sali al livello X** when nothing can. No step before a **Sali al livello X** asks for a higher level; at level 56 the pieces to hand in for the set come after **Sali al livello 58**. Click it: what waits for that level, and **Vai alle missioni** opens Missioni. After a level gained the page follows within a few seconds.

## What waits for the player (owner, 2026-12-29)

Automated: `tests/calendar_words.lua`, `tests/calendar_pages.lua`, `tests/home_waiting.lua`, `tests/owned_gear.lua`, `tests/rehearsals.lua`, the previews `eventi-calendario*` and `home-da-fare`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files. Dati e diagnostica › Prove: "Panoramica: ciò che aspetta te" and "Un raid che aspetta la tua risposta", alone.
2. A Capitano or above creates a raid with seats for each role. Another member opens **Panoramica**: the raid is the first line with who is missing, and **Rispondi** opens its page.
3. On that page choose a role and press **Ci sono**: the button turns green and says the role, the seat is taken in the list below and the count of who is missing goes down on both clients. Change role, then **Forse**, then **Non posso**.
4. Fill a role with a second member: who comes after reads **In lista d’attesa**, and enters when a seat is free.
5. Back to **Panoramica**: the line is gone. With another character of the same account it does not come back.
6. **Eventi** opens on **Agenda**. Choose **Mese**, close and open the window, then `/reload`: it is still the month. Make the window narrow: the days show the hour alone.
7. Put a better piece in the bags: within a few seconds the line "in borsa" is in Panoramica, and **Vedi** opens Equipaggiamento on that piece. Come back: the line is gone until another piece arrives.
8. Raid di gilda with the raid above: one square for each seat, full when taken.

## The rest of the design proposals (owner, 2026-12-29)

Automated: `tests/window.lua` (a button that is off, names that fit, the button of a guide, the page of a boss, the gain on a drop), `tests/group_pages.lua`, `tests/calendar_pages.lua`, `tests/calendar_words.lua`, the previews. On Forever: **NOT RUN**.

1. A low level character opens **Cerca compagni** with a search for a higher dungeon: **Mi interessa** and **Scrivi** are dim, and the pointer on them reads the level it takes. Then a character of the right level: they light up without a `/reload`.
2. With two or more searches that suit the player only one button is gold. Press it: it becomes **Rinuncia**, and no other turns gold.
3. The notice of a search: **Mi interessa** is beside the name, the line below is whole. Press it without opening the card.
4. **Classe › Guida PvE** and **Guida PvP** in the smallest window and in the widest: the chapters are in one row, no name cut. Missioni di classe has its list on the left as before.
5. **Opzioni › Avvisi**: the choices made before the update are still there. Set Gare on **Solo in elenco** and Annunci on **A schermo**, then a race and an announcement.
6. **Eventi › Gare** as an organizer: **Gestisci la gara** opens a menu with five entries, the last in red, and a click elsewhere closes it. Each entry does what its button did. A member has no menu.
7. Let a race end: the organizer reads **Da chiudere**, a member **In attesa della chiusura**, and both still see its page. After **Chiudi la gara** it is in Storico gare and the points arrive.
8. **Eventi › Tornei › Inserisci punti** with a wrong name on the second line: the line is selected and the sentence at the bottom names it. Correct it and save.
9. **Artigianato › Nuovo ordine**: the list of the recipes opens. Write a few letters, **Ordina**, then the way back on top: the letters are still there. In the form write a note, **Cambia**, another recipe: the note is still there.
10. **Dungeon**, page of a boss, with a character who heals: **Il tuo ruolo** is Healer on its panel, the other two are below. With both a tank and a healer build both are on top.
11. **Dungeon › Bottino** of a boss: a piece that improves the player has its percentage on the card, the same of Equipaggiamento. Gold when it is an estimate.
12. A guide (access, reputation, piece): **In Panoramica** has an empty ring, a press puts the check and the guide is on Panoramica. With eight guides there the button of a ninth is off and the pointer says why. Take one away from Panoramica and come back: the button works.
13. **Notifiche**: **Tutte** and **Da leggere · N**. Reading a notice takes it from the second list and lowers the number.
14. **Equipaggiamento**, page of a comparison, chat and tooltips: the same piece has the same percentage everywhere, with the comma. Slots without QuestIT read **Weapon**, **Off Hand**, **Ranged**.
15. The calendar with a Raid of 40: a square for each place, whole inside its row. Pages with a short list have no scroll bar; one long enough has it from the first opening, not only after the wheel.
16. The narrowest window with QuestIT and without: long names (dungeon, recipe, boss, slot) get smaller before being cut, and what is still cut is whole under the pointer.

## Wearing a piece and the zone of who is online (owner, 2026-12-29)

Automated: `tests/owned_gear.lua`, `tests/equipment_choices.lua`, `tests/upgrade_pages.lua` (the button on the page, the step of a guide), `tests/core.lua` (`Platform:wear`, the zones of the roster), `tests/window.lua` (Membri), `tests/rehearsals.lua`, the previews. On Forever: **NOT RUN**.

1. Out of a fight, with better pieces in the bags: **Equipaggiamento** has a green "in borsa" on their slots and "N da indossare subito" on top, the same number as the line on Panoramica. Press **Indossa**: the piece is on the character, the tag goes away and the next one opens. Try a cape, a ring, a trinket and a weapon: rings and trinkets go in the slot of the page.
2. A piece that binds when worn: the game asks. Accept: as above. Refuse, or wait 3 seconds: the page says what to do and **Indossa** can be pressed again.
3. In a fight **Indossa** is off and the pointer says why. After the fight it lights up without a `/reload`. The game never says that Viperium did something forbidden.
4. A two-handed weapon worn and a better pair in the bags: both say "indossa tutti e due". Put the first one on: the second is still offered.
5. Choose the other build on top: the pieces at hand are those for it.
6. The guide of a piece that is in the bags: the last step has **Indossa**.
7. **Gilda › Membri** with at least two members online in different zones: the zone of each; for the administrator also of who has no addon. When one moves the page follows within a minute, without touching it. **Vicino a me** lists who is in the zone of the player. A profile says "Online · zone" where there is room.
8. **Diagnostica › Prove › Pezzi migliori già nelle borse**: an invented warrior with three pieces at hand. Two are put on, the ring is refused and the page says what to do. Close it: nothing has moved in the real bags.
9. Open the bank once with a better piece in it, then **Equipaggiamento**: that piece says "In banca" in the list and "Ce l'hai già: è nella tua banca" in its panel, with no "Apri la guida" and no "Subito". Take it out: it becomes **Indossa**.

## Clicks on the pictures of the items (owner, 2026-12-30)

Automated: `tests/item_clicks.lua`, the rule `item` of `tests/preview_lint.lua` on every previewed page and floating window. On Forever: **NOT RUN**.

1. After the update `/reload` is enough. Open a chat line with Enter, then Shift+click on an item in Equipaggiamento, in the loot of a dungeon, in the materials of a profession, in Cerca and in Artigianato: the link is in the line and can be sent. With no chat line open nothing happens.
2. Ctrl+click on a piece of armor: the dressing room is in front of the window. Close it and open it from the bags: it is where the game puts it.
3. Ctrl+click on a material or on a recipe: nothing opens and the page does not change.
4. A click without keys does what it did before. In Cerca the picture opens its row too.
5. In a fight Ctrl+click writes in the chat that it can be done when the fight is over.
6. With the auction house open, Ctrl+click on a piece: note where the dressing room is.
7. **Guidami**: the pointer on the picture of the step and on the small one beside **Poi** reads the item.

## Bags among who can be helped (2026-12-30)

NOT RUN on Forever. Two members, A with a profession that makes bags and B with a small bag or a free bag place. Both with this version, both logged in again once after the update.

1. A opens **Compagni › Chi puoi aiutare**. Expected: a row for B with the largest bag that A can make and that is right for the level of B, "Bag · posto vuoto" or "Bag · ora da 6 posti".
2. B wears a bag as large as that one. Expected: within a few minutes, with the page of A opened again, the row is gone.
3. B, with A registered as an artisan, opens the same page. Expected: the last row of **Può aiutare te** is the bag. On its left, when there is one, the bag of a quest that B can do now; **Guida** opens it in **Oggetti speciali**.

## Profiles in the Quadro (2027-01-01)

Automated: `tests/guild_board.lua`. NOT RUN on Forever.

1. As the leader, a deputy or the administrator, with other members online who have Viperium and are not artisans: open **Quadro** and leave it there for a few minutes. Expected: the number "con Viperium" goes up by itself to all of them, without opening their pages.

## Update with the game open (2026-12-30)

Automated: `tests/missing_files.lua`, `tests/test_package.py`. NOT RUN on Forever.

1. With the game open and the character in the world, install a version that has files the old one lacks, then `/reload`. Expected: either the new version works (then closing the game was not needed, and the app and the notes of a release may say `/reload`), or one line in the chat asks to close and open the game; never a window that stays on loading.
2. Close and open the game. Expected: Viperium starts, with races, wishes and settings as before.

## Silence of bosses and battlegrounds (2026-12-30)

NOT RUN on Forever. A in a dungeon or battleground, B logged out; both with this version, nobody else of the guild online with the addon.

1. A publishes an event before the fight. During a boss of A, or inside a battleground, B logs in. Expected: when the fight of A ends, within about 20 seconds B finds the event without opening the page or logging in again.
2. While A fights, B publishes an announcement. Expected: A receives it about a minute after leaving the instance, not before.

## Panoramica never bare (owner, 2026-12-30)

Automated: `tests/home_finds.lua`, `tests/guides.lua`, `tests/rehearsals.lua`, the previews `home-vuota` and `home-in-lettura`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files. With a character that follows no guide open **Panoramica**: "Non stai seguendo nessuna guida" with two buttons, also after some minutes and after a `/reload`. "Sto leggendo…" never shows.
2. **Scegli le guide** opens the choice; **Usa quelle consigliate** brings the guides of the addon back.
3. **Alla tua portata**: every item is one the character does not have, can wear or use, and comes from where the card says. A click opens its guide, its quest or Scoperte. The pointer on the picture reads the item.
4. Get one of them, or hand in its quest: within a few seconds it is gone.
5. With no event and no group of the guild there are two rows, otherwise one. The empty columns at the bottom lead to Cerca compagni, Chi puoi aiutare and Calendario.
6. **Diagnostica › Prove › Panoramica: nessuna guida e gilda ferma** shows the same page in an invented guild.

## Panoramica for who begins (owner, 2027-01-01)

Automated: `tests/home_advice.lua`, `tests/rehearsals.lua` (levels 10, 24, 50, 55, 56 and 60, with and without guides), the preview `home-primi-passi`. On Forever: **NOT RUN**.

1. After the update close and open the game again. With the character you always play open **Panoramica**: no **Primi passi**. From level 56 the first card is **Percorso** and counts "N pezzi su M", like the goals in **Percorso BIS**.
2. With a character that never opened the bank with the addon: **Primi passi** is on top, below what waits for you. Open the bank: within a few seconds its line is gone. The same with the window of a profession.
3. **Scegli** (only when no guide is followed) opens the choice of the guides; with one guide the line is gone and the title is **Stai seguendo**, without guides **Adesso**.
4. **Apri il link** opens the window with the invite, and the line is gone. It is not there when the app has read your Discord name.
5. **Nascondi**: what is missing goes to the bottom, under **Completa i dati di Viperium**. After `/reload` it is still so. Another character of the same PC still has its own **Primi passi**.
6. Below level 56 the first card is a zone with **Al tuo livello**, its map, the experience ("70% verso il 25") and its quests. A click opens the page of the experience on that zone. The same zone is not in **Da scoprire**.
7. The same in the smallest window. **Diagnostica › Prove › Panoramica: addon appena installato** shows the page at level 24.

## New pictures (owner, 2026-12-30)

Automated: `tests/test_interface_icons.py`, the previews of the pages with pictures, of the guides and of Guidami. On Forever: **NOT RUN**.

1. After the update `/reload` is enough. Open **Panoramica**, **Dungeon e Raid › Tutti**, **Reputazioni**, **Professioni**, **Calendario** and **Artigianato**: every card has its picture, sharp, with title and buttons easy to read. A bright green square is a texture that the game could not read.
2. The icons of the side menu and of the pages are in relief, none cut or shifted. The arrow of Guidami turns without a line at its edges.
3. **Dungeon e Raid › Blackmaw Hold › Percorso**: seven maps, each with its bosses and names where the text says. No map shows a strip of the next one.
4. The first map of **The Barrow Deeps**, the last of **Sunken Temple** and the valley of **Blackmaw Hold** are paintings, in the guide and in **Guidami**: each boss and name stands in its room, the dots follow the floor. New files: close and open the game again first. The guide of another dungeon, such as Blackrock Depths: floors of stone, a shadow around the walls, stones of the same size on every map. The drawing of a boss stands on the same stone.
5. **Guidami** in a dungeon: the way of dots is easy to follow. With the transparency at 70% the ground lets the game through and the roads stay readable.

## Portami qui on every quest (owner, 2026-12-30)

Automated: `tests/navigation.lua`, `tests/ui_smoke.lua`, the previews `progressione-esperienza-consegna` and `progressione-esperienza-dentro`. On Forever: **NOT RUN**.

1. After the update `/reload` is enough. **Missioni** › a quest of the journal: **Portami qui** is always there, also on one already tracked.
2. Blackmaw Magic to hand in: "Consegna · Muln Earthfury · Mulgore", no gate; the map opens on Mulgore and the arrow points there.
3. Operative Bijou to hand in: the gate and "Bijou · dentro Lower Blackrock Spire"; the arrow leads to Blackrock Mountain, then to the portal.
4. Blackmaw Magic in progress: the gate and "dentro Blackmaw Hold"; the arrow leads to the entrance. Pressed inside, the chat says that you are already there.
5. A quest whose items are bought or crafted: the button says in the chat how to go on.

## Quests handed in leave at once (owner, 2026-12-30)

Automated: `tests/activities.lua`. On Forever: **NOT RUN**.

1. After the update `/reload` is enough. Open **Missioni** with a quest "Da consegnare" and hand it in: within a second it is no longer in the list, and "da consegnare" and "esperienza da ritirare" go down.
2. Abandon a quest of the list: it leaves in the same way.
3. The quests that the one handed in opens appear later, when the advice has been worked out again.

## Soft reserve and hard reserve (owner, 2026-12-31)

Automated: `tests/raid_reserves.lua`, `tests/random_reserves.lua`, `tests/calendar_pages.lua`, `tests/rehearsals.lua`, the previews `raid-*`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there are new files. **Diagnostica › Prove**: "Soft reserve da scegliere", "Soft reserve di un raid" and "Regole delle soft reserve" show everything in an invented guild, alone.
2. A organizes. **Calendario › Nuovo evento › Raid**: choose The Barrow Deeps. Title and place are written, the soft reserves say 2; Onyxia's Lair says 1. Save.
3. B answers "Ci sono", opens **Soft reserve** and presses **Prenota** on two pieces. Expected: the third button is off and says why; within seconds A sees the pieces under "Chi ha scelto". Names and pictures of the items appear as the client reads them.
4. The pointer on one of those items, in the bags or in a chat link, says "Prenotato da" with the name, and the raid with its day.
5. A, **Regole › Aggiungi un pezzo**: keep one of the pieces of B. Expected: B reads "Lo tiene la gilda" and can choose another.
6. A, **Scegli per un altro**: choose for a member without the addon, then write a name that is not of the guild and choose for them too. B sees both on the list.
7. **Alla chiusura**: B sees how many want a piece, without names, also on the item. **Chiudi ora**: the names appear and B cannot change any more. **Riapri**: B can.
8. C logs in when A is offline: the list is the same.
9. A raid in about an hour and a quarter, B with no piece: one notice an hour before the closing; **Apri** leads to the pieces.
10. A member with 3.91.0 or earlier sees the event as before, with no error.
11. A raid on Hyjal Summit, **Tutto il bottino**: Mossmane Groverunner (The Wild King) says "Non si prenota" and has no button; equipment, a recipe and Tome of Tranquilizing Shot have **Prenota**.
12. The administrator, **Opzioni › Amministrazione › Raid**: turn on **Soft reserve su tutto il bottino**. Within seconds B can reserve the mount. Turn it off: the mount of B says "Questo non si prenota" and no longer counts.

## Before a raid (owner, 2027-01-01)

Automated: `tests/calendar_pages.lua`, `tests/home_waiting.lua`, `tests/rehearsals.lua`, the previews `raid-prima-*` and `home-soft-reserve`. New file: close and open the game again. **NOT RUN** on Forever.

1. **Diagnostica › Prove › Prima del raid**, alone: four rows under the answer; **Scegli** is the only gold button and opens the soft reserves; **Panoramica** has the line for the raid.
2. A real event for Onyxia's Lair, with the raid chosen in **Regole**: before the answer "Soft reserve" says "dopo la risposta" and has no button; after **Ci sono** it has **Scegli**, then **Cambia** with one chosen.
3. "Livello e accesso" with the amulet in the bags says "Puoi entrare"; without it how many steps are done, the same as **Accessi da sbloccare**.
4. "Pezzi pre-raid" has the same numbers as **Percorso BIS**; they may take a few seconds the first time. **Leggi** opens the first boss.
5. Panoramica: the line goes away with the first piece chosen; its button opens the tab **Soft reserve** of that raid.
6. The smallest window: the column scrolls and no text is under a button.

## Loot of a raid (owner, 2026-12-31)

Automated: `tests/loot_roll.lua`, `tests/loot_night.lua`, `tests/raid_reserves.lua`, `tests/rehearsals.lua`, the previews `bottino-*`. On Forever: **NOT RUN**, nothing of it: Master Loot, the loot window, `/roll`, the trade and the raid warnings were only read about.

1. New files: close and open the game again. **Diagnostica › Prove**, alone: "tira un pezzo prenotato da te", "tira un pezzo libero", "tirano altri", "lo assegni tu", "Master Loot non attivo", "Registro del bottino". The pictures are whole, the die is round and stops on the number that is then in the list.
2. Two members in a group, any place: A, who leads, turns on Master Loot. B types `/vm bottino`: no error.
3. In a dungeon with Master Loot, A kills a boss and opens the body. Expected: both see the list; on the pieces of A the buttons **Avvia tiro**. Opening the body again brings the list back.
   Then B opens the next boss before A: the list comes to both, A gives as usual. Write whether the window opens for B.
4. **READ or HIDDEN**, inside a dungeon, between one boss and the next (sources disagree, and outside the answer may differ): `/dump C_ChatInfo.InChatMessagingLockdown()` and write what it says. Then A starts a roll, both press **Need**. If the die stops on the number that the chat shows, the client lets addons read `/roll`. If the window says "Il gioco nasconde il numero agli addon", it does not: A presses **Scegli a chi** and chooses by hand. Write which of the two.
5. On a free piece B presses **Greed** with the higher number and A **Need**: A wins, B reads why.
6. A presses **Consegna**: the piece arrives in the bags of B and the record says "Consegnati". The same from far away: it stays "da consegnare"; then a trade with the piece brings it to "Consegnati".
7. A member without the addon in the group: the pieces are listed in the chat, and a plain `/roll` counts as Need. In a raid, where A leads or assists, two raid warnings must arrive: at **Avvia tiro**, with who may roll and the seconds, and at **Consegna**, with the winner. Write which of the other lines (list, "/roll adesso", "Restano 5 secondi") are missing: those have no click.
8. An event with soft reserves and the group on Group Loot: A sees "Master Loot non è attivo" and **Attiva** turns it on.
9. B closes the game during a roll: A sees who is disconnected and may wait or close without them.
10. Under the list A changes **Tempo per tirare**: the next roll lasts that long for both.
11. A soft reserve of a member who is not in the group: A reads "Prenotato da …, non nel gruppo".
12. Before the raid A opens **Regole**, and beside a piece the guild keeps chooses **A una persona…** and B. Expected: B reads "Per …" with their name on the page of the event and on the item. When the piece drops A has **Consegna** and the row names B, who reads "Hard reserve: è per te". Out of the group: "per …, non nel gruppo", and A chooses.
13. In each of the three raids: entering opens Guidami, which never happened there before (`/dump select(8, GetInstanceInfo())` gives 249 in Onyxia's Lair, 2981 in Hyjal Summit, 3052 in The Barrow Deeps); opening the body names the boss, and `/vm bottino` keeps the name.
14. The evening after (more than six hours without loot), with one piece given: **Calendario**, a raid, **Soft reserve › Registro del bottino**. Expected: **Serata prima** shows the pieces of the last time with the names. Alone: **Diagnostica › Prove › Registro del bottino**.
15. A boss pulled during a roll: the window goes away and the piece is still to roll afterwards.

## The client's own maps in the guides (owner, 2026-12-31)

New files: close and open the game again. **NOT RUN** on Forever.

1. Open the guide of Blackrock Depths: every part shows the game's map, on yellowed paper, with bosses and names over the right rooms. No bright green and no dark hole.
2. The same in Upper Blackrock Spire, whose floor is asked by its files.
3. Inside a dungeon, in Guidami, the dots follow the road of the map; at the smallest size and with the window more see-through too.
4. Compare with the map of the game (M) in the same dungeon: the same picture, north up.
5. The Hall of Thanes, Alcaz Prison, Blackmaw Hold and The Barrow Deeps: the ground is made of the rooms of the minimap, on black, without squares, seams or green. The dots cross the doors and the bosses stand in their rooms.
6. In one of them, compare with the minimap while you walk: same shapes, north up.
7. Hyjal Summit 2, 4 and 5, the sewers of Dalaran and the bridge of Blackmaw Hold still show our drawings.
8. Shadowfang Keep in Guidami: six pages (Cortile, Sala, Springvale, Mura, Torre, Cima), each on the map of its floor; after Razorclaw the window goes to Sala by itself, after Silverlaine to Springvale. Die after Odo: the way back goes Cortile, Sala, Springvale, Mura.
9. With the game in Italian the classic guides show the rooms of the minimap or our drawings, never green.

## Merchants and areas of the creatures (owner, 2026-12-31)

New files: close and open the game again. **NOT RUN** on Forever.

1. **Professioni → Leatherworking** with a recipe that needs Rune Thread or Black Dye: under **Materiali** the row **Venditore** has a name, a zone and coordinates. The merchant is there and sells both.
2. The same in Tailoring, Alchemy and Cooking, and in the window of Guidami when the step is to buy.
3. The step **Impara Wicked Leather Headband**: **Mostra sulla mappa** opens a window with many points in the north of Felwood; Jadefire Trickster are there. Its button opens the game's map.
4. The same step in Guidami: the small picture has the points, the arrow leads among them.
5. A piece of equipment dropped by creatures of the world: **Mostra sulla mappa** shows all their places.

## Tidier guides of dungeons and bosses (owner, 2026-12-31)

`/reload` is enough. **NOT RUN** on Forever.

1. **Dungeon e Raid** › Blackrock Depths: picture, then **Boss**, **Missioni**, **Bottino** in one row with **In Panoramica** at the end. All the bosses are on one screen; the green circles do not cover the levels, and the line beside the title says what they are.
2. The mouse on a boss says the kind of fight and how many pieces are for you. **Mappa e strada** and **Nemici** open their pages.
3. **Missioni**: the list with what is missing on top. A quest opens on its page; **Missioni** in the path leads back to the chapter.
4. **Bottino**: a click on a piece opens the loot of its boss with that piece chosen. Shift-click with the chat open links it.
5. Outside, only **Cerca compagni** is gold; in a dungeon with Guidami, only **Apri Guidami**. At Stratholme **Portami qui** asks which entrance, and both lead to the right place.
6. A boss: your role on top, **Gli altri ruoli** opens and stays open on the next boss. The arrows go round, with "Boss 8 di 9" between them. **Bottino** has **Per me** and **Tutti** over the list.
7. Onyxia: role, mistakes, three phases, and the other roles at the end.
8. All of it in the smallest window: no text under a button.

## Tidier events, special items and reputations (owner, 2026-12-31)

`/reload` is enough. **NOT RUN** on Forever.

1. **Scoperte › Feste del gioco** until 2 January 06:00: the picture says until when, **In Panoramica** is at the end of the chapters. **Già tuoi** opens what the character has. On Sunday between 14:00 and 17:00 **Cambia festa** appears over the picture and changes the guide.
2. **Missioni** of the event: no label on what is to do, **In corso** on a quest in the journal, **Fatta** on a finished one.
3. **Oggetti speciali**: titles by kind, the filter at the right of the title. Fill the last small bag place: the title **Borse** goes away with its rows.
4. **Reputazioni**: see "Complete reputation guides".

## Tidier guides of the class quests (owner, 2026-12-31)

`/reload` is enough. **NOT RUN** on Forever.

1. **Classe › Missioni di classe**, a quest under way: its step is open with the map under the words, the others are a line. Click a later step: it opens in place of the other and its line does not jump away. A second click closes it.
2. The pictures at the right of the title: an item shows the tooltip of the game with our words at the end, an ability its name and why. With "Uno a scelta" the rewards after it exclude each other.
3. Finish a step: the next one opens with its map, the bar grows. **Mappa** leads to the right place.
4. A quest with work in several zones: the names over the map change it. The numbers are under the map with the same names.
5. A Warlock: Succubus or Incubus at the right of the title, and the rewards under it.
6. The same in the smallest window: no text under a button, no picture outside the page.
7. A long quest far ahead (Brutal Armor, the Charger, the Dreadsteed): the page opens on the step to do now, with one done line over it. It does the same from the list, the first time and the second.

## Tidier guides of the professions (owner, 2026-12-31)

`/reload` is enough. **NOT RUN** on Forever.

1. **Professioni** › any profession: step 1 is open in a gold frame, the others take a line each. A click on one with an arrow opens its materials, a second click closes it.
2. **Materiali**: the word **raccogli** beside a material changes to **dall'asta** and the steps change with it; Guidami follows. A material of a merchant says **dal mercante**, and under the list there are the merchant, the zone and the coordinates.
3. A recipe to learn: one sentence with who teaches it, where and how much it costs. **Mostra sulla mappa** opens the right place.
4. **Perché questa ricetta?** opens prices and reasons, and stays open after a craft. **Mostra tutte le tappe** opens the stages up to 300 at the bottom of the path.
5. Leatherworking with Skinning, with leather in the bags, in the bank and in the mail: the materials count the bags, the step says bank and mail.
6. Cooking, Fishing, First Aid and Herbalism: the same look, without the link to all the stages.
7. All of it in the smallest window: no text under a button.

## A new event in few clicks (owner, 2027-01-01)

There are new files: close and open the game again. Automated: `tests/calendar_pages.lua`, the previews `evento-*` and `raid-nuovo-evento`. **NOT RUN** on Forever. Alone, without writing to the guild: **Diagnostica › Prove › Nuovo evento**.

1. **Eventi › Nuovo evento › Maraudon › Domani › Crea evento**. Expected: the event is Maraudon, in Desolace, tomorrow, 1 Tank, 1 Healer and 3 DPS, from level 46, without a maximum.
2. Choose a dungeon, change the title in **Altre opzioni**, then choose another dungeon: the title stays, place and level change.
3. **Tutti i dungeon**: write a part of a name and choose. The dungeon takes the fifth button.
4. **Altro**: choose a day of the next month. The button shows it; **Oggi** goes back.
5. **Raid**: choose Hyjal Summit: 20 seats, 2, 5 and 13. Create it with other seats, then begin another one: it has the seats of the last.
6. Open an event made before the update and press **Salva modifiche** without touching anything: nothing changes for who has answered.
7. **Dungeon e Raid › Maraudon › Crea evento**: the form opens with Maraudon chosen. A member who cannot create events does not see the button. **Annulla** goes back to the page of Maraudon, on the same chapter; the same from **Raid di gilda**.
8. The same in the smallest window: no text under a button, and all of it can be reached by scrolling.

## What a piece is worth, on its tooltip (owner, 2027-01-01)

Automated: `tests/gain_tooltip.lua`, `tests/activities_loot.lua`. On Forever: **NOT RUN**.

1. After the update close and open the game again: there is a new file.
2. The pointer on a green or better piece of the bags: **Per te** with a percentage in green, or "il tuo è meglio" in grey. In **Equipaggiamento** the same piece has the same percentage.
3. The same on a link of the chat, at the auction house, among the rewards of a quest and on the loot of a dungeon in the addon.
4. A worn piece has no **Per te**; one of the lists of the build has **Percorso BIS** with "pre-raid", "raid" or "pre-raid e raid".
5. Grey and white pieces, and those the character cannot wear, have neither row.
6. A piece "of the Bear" and the same one "of the Monkey" have different numbers.
7. Put a better piece on and go back to the same item: the number is another one.
8. With two talent groups: the name of the build comes before the number.
9. Keep the pointer on a piece in the bags for some seconds, also in a fight: no stutter.
10. **Opzioni › Durante il gioco**: turn **Migliorie nel riquadro degli oggetti** off. The rows go, those of the soft reserves stay.

## Who brings the materials of an order (2027-01-01)

`/reload` is enough. **NOT RUN** on Forever.

1. **Artigianato › Nuovo ordine**, a recipe with two materials, one of them in the bags: **Li do io** is chosen, a row is green when the bags have it all, else it says how many there are and how many are missing. No + and −.
2. **Li mette l’artigiano**: the same numbers, the missing ones in grey. **Un po’ a testa**: the + and − are there and begin from what is in the bags.
3. Quantity 3 with each of the three choices: the choice stays and the numbers follow.
4. Publish one order with each choice: in its page the materials are of who was chosen.
5. An enchant, an order for one artisan, and the smallest window: the same three choices, none cut.

## Eleven refinements of the pages (2027-01-01)

New file: close and open the game again. **NOT RUN** on Forever.

1. **Equipaggiamento › Tutte le migliorie**, by source: every percentage is free of the picture, also in the smallest window.
2. **Dungeon › loot** of a boss with several pieces for the character: after a moment the pieces that improve stand first. With the pointer over the list nothing moves.
3. **Missioni**: a quest to accept has a gold !, one in the log a grey ?, a finished one a gold ?, as over the heads of the characters.
4. A raid with soft reserve, **Migliori per me**: one gold **Prenota**, on the first free piece; after the click it goes to the next one. In the whole loot none.
5. **Cerca compagni**, a new search of each kind: the button right under the last field. In the smallest window, when the fields scroll, at the bottom.
6. **Chi puoi aiutare**, a craft with materials missing: "ne manca 1" or "ne mancano 6, più altri 2 materiali", none cut.
7. **Eventi** in the smallest window: every filter has its name.
8. **Opzioni › Apri con la combinazione**: **Assegna**, then a free key: it opens the addon, also after `/reload`, and the key of before no longer does. A key of the bags: it says what it is for and asks. Esc gives up and does not close the window. In combat it says that it cannot.
9. The way back at the top left: a step of Percorso BIS, a recipe, the quests of a group, a piece in the smallest window. In a new order, the path in the top bar.

## Merchants that lack a supply (owner, 2027-01-01)

Automated tests: `tests/data_reports.lua` and `tests/item_sources.lua`. **NOT RUN** on Forever. In game:

1. In Thunder Bluff, with a recipe that needs Rune Thread: the guide names Mahu, 43.8 45.1. He sells it.
2. Open a merchant the guide names for a material and that does not sell it: the guide names another one within some seconds. After /reload it still does.
3. As administrator open **Diagnostica → Differenze**: a row **Venditore** says that the merchant does not sell that material.
4. Open a merchant that sells all its materials, also with one sold out: no row appears and the guide still names it.

## What the client refuses with the gamepad interface (owner, 2027-01-01)

There are new files: close and open the game again. Automated: `tests/blocked_actions.lua`, `tests/test_restricted_functions.py`, the previews `diagnostica-blocchi` and `joystick-elenco`. **NOT RUN** on Forever.

1. In the options of the game, in the gamepad page, turn on the gamepad interface. Whether the page is there without a gamepad connected is not known.
2. `/reload`, then open Viperium from the minimap, out of combat: **Opzioni › Dati e diagnostica › Blocchi › Prova a tappeto**. Expected: the pages, the map, a quest, a menu and the chat line open by themselves in less than a minute and every line says **OK** or **Saltata**. A line **Causa** names what is still to correct: send a picture of it.
3. Open a menu (Equipaggiamento, the build): a list of Viperium opens under it. Choose, press elsewhere, change page with the list open, close the window with Esc and open it again: the list is closed each time.
4. **Mappa** on any page opens the map on the right zone. A quest of the journal opens the map of its zone.
5. Play for a while changing target after each of these. Expected: no popup. If one comes, it is in **Blocchi** and, for the other members, in **Differenze** with the word **Azione bloccata**.
6. After `/reload`, press **Contatta** on a member, write, **Invia**: a window of Viperium opens, not the chat, and the message appears in the chat. Change target several times: no popup. Then open the chat with the gamepad, close it and change target again: no popup.
7. During **Prova a tappeto** change target a few times. The last line, **Dopo la prova**, says **OK**.
8. Turn the gamepad interface off: menus, quests, map and whispers are as before.

After 3.155.0 (the popup came back for a member with the gamepad; cause not seen in the game, taken from other addons). With the gamepad interface, after `/reload`:

1. Open Viperium, close it, then open and close the menu of the game and the bags with the gamepad ten times, changing target in between: no popup. Do the same with the quick window of **Cerca gruppo** open.
2. In the chat write **/vm** and **/vm ubrs**: the client says it does not know the command, and Viperium opens all the same. Change target: no popup. Inside a macro **/vm** does nothing with this interface: it is known.
3. In a fight be feared or stunned, then loot and change target: no popup. Die with the window of Viperium open, release the spirit and change target: no popup. Then **Indossa** on a piece that binds, and an invitation to the party: no popup.
4. Escape on the keyboard no longer closes Viperium; B, the wheel, the minimap button and the cross do. The quest details, the dressing room, the mailbox and a link of the chat have no button of Viperium.
5. Turn the interface off without `/reload`: Escape and **/vm** work as always. Turn it on again: a line in the chat asks for `/reload`.
6. **Prova a tappeto** has the new line **Tasto Esc e comandi in chat**, and it says **OK**. If a popup still comes, its line in **Blocchi** ends with «da» and a file of the client: send it.

Not faults: the first time in a session, the window of a profession opened from Viperium may show its first recipe instead of the one asked for, because the game listens for the answer only after it has loaded that window. In combat some refusals are only a line in the chat, without an event: **Blocchi** cannot record them, so note that line by hand if it comes.

## Names in the menu at the first installation (owner, 2027-01-01)

`/reload` is enough. **NOT RUN** on Forever.

1. After the update the menu is as it was before, narrow or wide.
2. A character of an account that never had the addon (or with `Viperium.lua` and `Viperium.lua.bak` moved out of `SavedVariables` while the game is closed): the menu opens wide, with the names. **Stringi il menu** narrows it, and it stays so after `/reload`.
3. Make the window narrower than about 880: only the signs. Wider: the names come back.
4. With a number on **Compagni**, from Panoramica: the click opens **Cerca compagni**, not **Chi puoi aiutare**. With a number on **Eventi**, after having looked at **Tornei**: the click opens **Calendario**. A second click changes nothing.

## Cerca understands everyday words (owner, 2027-01-01)

There is a new file (`SearchWords.lua`): close the game and open it again. **NOT RUN** on Forever.

1. Open Cerca: six shortcuts, with the dungeon of the level and the next event. Each one opens its page.
2. Type **ubrs**: four rows, the page first. Enter opens it. Go back and open the other three: the access, the quests, the form of a group with the dungeon already chosen.
3. Type **sm**, **dm**, **sm lib**, **talenti**, **conciatura** (with and without the profession), **quest**, **chiave**, **suono**, **novità**: the first row is what one expects. Tell us every word that finds nothing.
4. Type slowly the name of an item: the rows do not jump while the names arrive.
5. In chat **/vm ubrs**: the page opens with the word written, and the next letters go into the field, not into the chat. **/vm cerca** opens it empty, **/vm** opens and closes the window.
6. **/vm aiuto** lists the commands; **/vm bottino**, **/vm hash**, **/vm sincronizza** do their work.
7. Right after the login, before the addon has read the guild, **/vm bis**: the page comes with the word as soon as it is ready.
8. In combat **/vm ubrs** gives no error.

## What to do for a quest (owner report, 2027-01-01)

A new file: close and open the game again. Simulated only, **NOT RUN** on Forever.

1. Equipaggiamento › a piece that comes from a quest (Thrall's Resolve) › Apri la guida: each quest before it says Fatta, Da prendere, In corso, Da consegnare or Più avanti, as the journal does.
2. Press the button of the next step: the map opens and a strip on top names the quest, what to do and the zone. In a zone already explored, and in the small map, nothing covers it. It goes away with the map and does not come back when the map is opened by hand.
3. The arrow has the name of the quest; under it the distance and who to talk to. The mouse on it shows all of it.
4. Take the quest and go back to the page: within three seconds the step says In corso, with what is missing, and the button leads to where it is done.
5. With World of Tools: its map has the same words beside the place.
6. Accessi, Oggetti speciali, Reputazioni: the button of the next step says what it shows.

## Specializations of the professions (owner request, 2027-01-01)

New files: close and open the game again. Simulated only, **NOT RUN** on Forever.

1. Professioni › a profession with the rank › Specializzazione: the paths side by side, one is **Consigliata per te** with its reason. Below the rank (225 Leatherworking, 200 Blacksmithing and Engineering) there is no such chapter; the point that reaches it makes it appear.
2. Who has a specialization: its card says **È la tua**. If it does not, note the profession and the rank.
3. The steps agree with the journal and the bags: a quest done is behind, each thing to hand in counts bags and bank.
4. **Mostra dove si prende**, **Mostra dove prendere la ricetta** and **Mostra i nemici** open the map on the right place.
5. **Li compro o li ordino**: the steps lead to the orders. The choice stays after /reload.
6. **In Panoramica** adds the card; a click on it opens this chapter.
7. Alchemy, Enchanting, Herbalism, Skinning, Cooking, Fishing, First Aid: no second chapter. Tailoring and Mining from 230: **Missione speciale**.
8. Blacksmithing 200, level 40: The Way of the Weaponsmith (or The Art of the Armorsmith) is not offered; after the choice with Krathok Moltenfist in Orgrimmar it is.
9. Who begins Engineering again: at 225 the book in Tanaris offers the choice. Blacksmithing: Krathok does.
10. After an update of the game, whether Leatherworking can be changed: then take `[165]` out of `Data.fixed` and put it in `Data.book.professions`.
11. Blacksmithing and Mining together: from Panoramica Smelt Dark Iron opens its own card. In Cerca, **specializzazione** and the name of a path open the chapter.
12. **Scegli questa** opens the guide of that path; **Cambia scelta** goes back to the comparison and **Torna alla guida** to the steps. The choice stays after /reload.
13. Guidami, started on that profession: the window says SPECIALIZZAZIONE with the same step as the page. Take the quest, loot one of the things asked for, hand it in: the window moves on within a second or two, without opening Viperium. **Portami qui** leads to the person, the merchant or the enemies.
14. With a step that needs a higher rank, Guidami shows the ranks; at that rank the specialization comes back.
15. Hand in the last quest: the card says **È la tua** and Guidami goes on with the ranks.
16. With the joystick: LB RB change the chapter, A on a path chooses it, X starts Guidami on it.
17. Guidami on a piece to make: with a recipe just learned at the trainer the step becomes the crafting at once, with its materials; with the pattern bought and still in the bags it says to use it; on a character whose profession was never opened it asks to open it. With Mining, **Mappa** on Mithril Bar opens where to farm.
18. A character with the rank who never chose: after the login the notice **Specializzazione sbloccata** comes once and opens the chapter. Before opening it, the chapter and the card of the profession blink; after, never again, also after a reload. With the joystick the same, and the card says «Specializzazione». Diagnostica › Prove has «Specializzazione sbloccata».

## Rounded corners (owner, 2027-01-01)

Simulated tests and offline pictures only: **NOT RUN** on Forever. New files: close and open the game.

1. Open **Guidami** of a profession and of a dungeon over a light ground (snow, sand). Expected: round corners, a golden frame in relief with a thin dark line all around, nothing square sticking out of the corners.
2. Look at the gold button and the dark one. Expected: round corners, the shade of the gold from bottom to top without bands or cuts; under the pointer no square appears.
3. Change the UI scale (small, normal, large) and the size of the window. Expected: lines of the same weight on the four sides, neither missing nor blurred; corners of the same size, not stretched on wide buttons.
4. **Opzioni**: switches, selectors with two or more parts, number fields. Expected: only the two ends of a selector are round.
5. **Diagnostica › Prove**: a notice, the race window, the group window, the recruiting. Expected: the same frame.
6. **Panoramica**, **Equipaggiamento**, **Percorso BIS**, **Dungeon e Raid**: cards with a picture. Expected: the picture never sticks out of the round corners; the chosen slot is joined to the board below; the chosen card has a thick round line.
7. **Classe › Talenti** and **Missioni di classe**, **Calendario**, **Compagni › Cerca compagni**: icons, days, chosen rows. Expected: the gold mark of a chosen row stands inside the corners, the pointer lights a round box.
8. **The main window**: open it over a light ground, with the menu narrow and wide, and change its size. Expected: no gems, four round corners of the same size, nothing of the menu or of a page out of them; the handle at the bottom right can still be dragged.
9. **Diagnostica › Prove**, the loot of a raid: the list, a roll, the record. Expected: round corners without gems, the medallion over the frame, round buttons.

If the corners are twice as large, or half, the client counts the scale of a texture in another way: say so with a picture.

## Viperium with the joystick (owner, 2027-01-01)

Automated: `tests/gamepad_wheel.lua`, `tests/gamepad_writing.lua`, `tests/gamepad_boards.lua`, `tests/gamepad_pages.lua` (the joystick wanders at random in every page; `PRESSES=500 lua tests/run.lua gamepad_pages` for a long walk), the rehearsal `wheel`, the previews `joystick-*`. In the game the owner saw only the first wheel open. **NOT RUN** on Forever for everything else. There are new files: close and open the game again. With a joystick and its interface on.

The wheel

1. At the login one line in the chat says how it opens. **Opzioni → Joystick** is on and says the same: keys with LT, or the two sticks. Without the row, the addon does not see the joystick interface.
0. **First of all, which keys open it** (after 3.137.0, where none did): on a PlayStation joystick Share alone, and again to close it; L2 + Start; L2 + Share and L2 + touchpad for the window; both sticks for a second; a click on the button of the minimap, then Start. While L2 is held the abilities of the bar must work as before, and Start alone opens the wheel of the game. If one does nothing, the line `WHEEL-01` of Diagnostica says what was heard.
2. **LT + Menu**: the wheel opens. Point the right stick at a segment: it lights up with a sound, follows the stick and stays lit until it is let go; then that page opens. The camera does not turn meanwhile. Compare with the wheel of the game: place, light, distances, sounds. (3.130.0 and 3.131.0 closed the wheel at the first move. If it happens again, go straight to **Diagnostica → Raccogli diagnostica** and keep the line `WHEEL-01`: it names each stick the game spoke of, how far it was pushed and what closed the wheel.)
3. LB and RB turn the wheel; B closes it, or goes back to the page it was opened from; Menu closes it and the wheel of the game opens, at the first press. LT + Menu with the wheel open closes it and it stays closed.
4. Again LT + Menu and LT + View with the bags or the map of the game open.

A page

5. The page takes the whole screen, with the line of the buttons at its foot; nothing of the game is seen behind it and nothing is cut at the sides, also with another scale of the interface. The cross, or the left stick, moves the gold frame: everything on the page can be reached, and what is chosen is always in sight. Held down, it goes on by itself.
6. A opens, B comes back to the same row, and from the first page closes. X presses the golden button. Y opens **Altro** from the right; there left and right change a choice, and B closes it.
7. LB and RB, LT and RT turn the names that carry their picture. LT + Menu and LT + View do not turn anything.
8. The right stick scrolls. Open the page while walking: the character goes on until the left stick is let go, and only then the stick moves the choice. The words of an item or of a button appear by themselves beside the window.
9. A drop-down opens our list; the first press of A within a third of a second does nothing.
10. View closes the page and gives the joystick back; LT + View opens it where it was. Opened then with the mouse, the window is small again, in its place, with its menu and its buttons. After B and after View every button works in the game, also one held down meanwhile.

Writing

11. A whisper from a friend: a notice with the name and **LT + View Rispondi**. LT + View: the text and the answers; A sends the lit one, the chat shows it and the joystick is back to the game. Again within five minutes of another whisper, with the window open too.
12. **Scrivi** in a search for a dungeon: the sentence with the name of the dungeon and the role. **Scrivi altro…**: letters, suggested words, X deletes (held, it goes on), Y is a space, B goes back to the sentences.
13. **Cerca**: the letters open by themselves, only the useful ones are lit, the results are on the right. The field of a search on another page opens the letters and the page follows. A field of numbers changes with left and right.

Over the game. **Diagnostica → Prove** shows each of them without waiting for it, and LT + View reaches what a rehearsal shows too, down to the strip at its end.

14. A notice: A, X, Y and B do what the line under it says, and its time stops meanwhile. With two notices the cross goes from one to the other.
15. Guidami in a dungeon or of a profession, window closed: LT + View takes it; LB and RB change step, Y moves it and A leaves it there, also after a /reload; B gives the joystick back and it stays.
16. Raid loot, in two or more: A Need, X Greed, B Pass, and the joystick is back to the game.

The game

17. Begin a fight with the wheel open, then with a page: it closes and the abilities answer at once; LT + View after the fight brings the page back. A whisper that came in the fight has its notice after it. In the fight LT + Menu writes only one line in the chat.
18. Then change target ten times: no "has been blocked". As administrator, no new row in **Diagnostica → Blocchi**.
19. **Opzioni → Joystick** off: LT + Menu and LT + View do what they did before. Off after a /reload too.

Later additions

20. The first page opened with the joystick shows the sheet of the buttons, once; A closes it. Again from **Opzioni → Tasti del joystick**. The pictures are those of the joystick in use.
21. The card beside the wheel follows the lit page and covers nothing.
22. The note of an order and of an event: ready lines go in and out, B keeps them.
23. Discord and Telegram in the menu of the guild: the phone reads the code from the screen.
24. The joystick shakes shortly with the raid loot and a search for companions; not with the option off.
25. In **Missioni** LT and RT go from one zone to the next; in **Membri** the search lights only the letters that go on, and A opens one of the members on the right.

Pages made for the joystick

26. **Panoramica**: the large part follows the choice at once, with its picture; A does what its button says. With an event to answer it is the first card, and X signs you up with your role; with two roles there is only «Rispondi».
27. With a page open: an invite to a group, a loot to roll, a trade, a quest shared by a companion. The page leaves and the question of the game answers to the joystick. Once answered, the page comes back by itself within a second. With a ready check, a summon, a resurrection or a duel it leaves and stays away, as after a fight or a death. Open a page while running: the character stops when the stick is let go.
28. A notice with a page open: a line at the foot with its words, nothing over the page; LT + View opens its card at the top right, and B gives the page back. With the mouse the notices are where they were.
29. **Altro** of Panoramica: the choice of the followed guides opens and closes with B.
30. **Membri**: the sheet follows the choice, also while the cross is held down; LT and RT change the list and the names beside say which comes next; A opens the profile and B comes back to the same member. «Altro → Cerca nome» and «Invita nel gruppo».
31. **Compagni** and **Eventi**: as Membri. X on a search is «Mi interessa», on an event «Ci sono»; on the own search X does nothing, and «Altro» has «Ferma la ricerca» under its name; A opens the page of the mouse, larger, and B comes back to the same row. The last row begins a group or an event.
32. **Dungeon e Raid**: LT and RT go through «Al tuo livello», «Tutti» and «Raid»; A opens a dungeon and B comes back to its picture. In a dungeon LB and RB turn Boss, Missioni and Bottino. In a boss LT and RT change boss and keep the chapter, the faces at the sides are those before and after, the right stick scrolls the long guides, A on a piece opens its comparison. The words, the drawings and the frame around a choice must be as large as the rest (they are in a scaled frame).
33. **B goes back where you were**: A on a piece of a dungeon, then B: the same loot, on the same piece. A on a boss, RT twice, B: the dungeon, on the boss seen last. X «Cerca compagni» and B: the same dungeon. A card of Panoramica and B: Panoramica, on that card. A page chosen from the wheel: B closes it, or goes up its path. In a dungeon far below your level, without «Cerca compagni», the last row of the loot ends above «Portami qui».
34. **Equipaggiamento**: the page opens on a slot of the grid and what stands beside follows the choice. LT and RT change the choice of the slot, when it has more than one; X puts on what is in the bags (also in the game: the piece is worn, and the page and the choice go on to the next slot with something to put on), A opens the guide and B comes back to the same slot. Taking the mouse the page is that of before, not enlarged.
35. **Percorso BIS**: LT and RT go through «Dove andare», «Intanto» and «Mancano»; LB and RB change the goal and its numbers. X is «Portami qui» or the first step of a piece, A opens the detail, larger, and B comes back to the same row. «Altro → Scegli la build» opens the list of the builds, closed by B.
36. **The pages still of the mouse** (the guide of a profession, the form and the page of an order in Artigianato, Gare, Opzioni, the own search of a dungeon): every word as large as those around the page, nothing cut at the right or under the line at the foot, the frame around what is chosen, lists and tooltips as large as the page. Taking the mouse they are as before.
37. **Notifiche, Cerca, Scaglie, Quadro**: LT and RT turn the lists, also where LB and RB do nothing. A on a notice opens it and B comes back to it, now read. Cerca from the wheel opens on the letters; «B» shows what was found, by kind, X writes again, A opens a result and B comes back to it. In Scaglie, who may, gives them from «Altro», and B comes back. In Quadro the names of the missing pieces arrive after a moment; «Altro → Ultimi 30 giorni» changes the numbers.
38. **Artigianato**: LT and RT turn the orders; the sheet says who gives the materials and how many arrived. X takes an order or does its next step, and the frame stays on that order. «Annulla» and «Rinuncia» are only in «Altro» and ask first; B keeps the order. In «Cosa si può ordinare» the professions are among the lists, X opens the form, «Altro → Cerca una ricetta» opens the letters and the list takes the words as its name. «Cambia» in the form, then A on another recipe, leads back to the form with the rest as it was. A notice of an order opens that order.
39. **Professioni, Reputazioni, Scoperte**: the large picture follows the choice and never covers the tabs; the picture of a discovery is the map of its zone. LT and RT change the group where there is one. A opens one over the pictures, B comes back to the same picture. In Professioni, Guidami goes on while the page is closed, and a new rank is on the picture. Opening Viperium with the mouse right after, the page is as before.
40. **The page of an event and of a search**: the frame begins on «Ci sono» or «Mi interessa», the cross also goes to the roles and to the other answers, left and right change the role. After each answer the frame is on it and the seats on the left are right. LB and RB go to «Risposte» and, for a raid, to the reserves and back. The right stick scrolls the left part. Who organizes: X on an answer invites, «Altro» gives a place, «Cancella» asks first and B keeps the event. In the own search of companions for a quest each one who answered has «Invita» and «Scrivi».
41. **A profile, a reputation, Classe**: the name with its picture over the whole width, the chapters turned by LB and RB, nothing cut by the line at the foot, the last lines fading where more follow. LT and RT go to the next member or reputation and keep the chapter. X on a profile writes; «Altro» invites and compares. In Classe «Altro → Cambia build» opens the list and the chosen build is on the page; LT leaves the class quests as RT led there. After turning chapters B goes back on the member that was opened, not on the first of the list. Opening the same pages with the mouse right after, each has its head again.
42. **The forms**: new event, new search, an order, an announcement, the rules of a raid, Opzioni. Left and right change the row without moving the frame; A opens its list over the panel at the side, and the chosen entry is in sight; B closes the list and not the form. A text written with the letters is on its row at once. The day opens the month, turned by LB and RB. X publishes from any row, and when it cannot the reason is over it until a choice changes. B after X leads to what was made. In an order «Altro» takes a material away. In the rules each choice is kept at once and seen by another player. In Opzioni there are no menu, size and shortcut of the window; switching the joystick off gives the window back to the mouse.
43. **Soft reserve**: with two places free A on one leads to the best pieces; X reserves and the frame stays on the piece, which says «Tua»; X there does nothing more and «Altro → Togli» gives it up. With both places taken the other pieces have no X and say why. Who organizes takes another player from «Chi ha scelto», chooses for them, and B leads back to their own. LB and RB turn the four chapters from here too.
44. **Maps**: in a dungeon «Mappa e strada», RB, «Mappe»: the map is whole on the screen, LT and RT light the stop and change map when the next one is elsewhere, «Cosa fare qui» opens the boss and B comes back to the stop, also from another boss. Every stop of the way is there once, those of the tavern of Blackrock Depths too. From a profession «Dove farmare»: the zones with LB and RB, the areas with LT and RT, X closes the window and leaves the small map with the arrow on that area. From a piece that several enemies hold, the map with their points: X leads where most of them are, B goes back to the piece. The names and the pictures of the client's maps are sharp at this size.
45. **Gare and Tornei**: LT and RT turn the races on and over; A opens one, LB and RB its «Classifica», B leads back to the list with the same race chosen. X takes part and the frame stays on that button. Who organizes makes a race: each row with left and right, the points and the prizes in the same form, the loot that counts added and taken away with X. A result by hand and the closing say who is still missing. In a tournament «Altro» adds a stage and opens the points, where «Aggiungi un gildano» gives a row to who is chosen; closing and removing ask first. The other player sees each change. Then: the day turned with left and right is the one written on its row; in the form X adds a piece and only «Altro» takes it away; «Chiudi e dichiara» asks with the red button, to hold; B from «Guarda la classifica» leads to the race; the letters stand over the search of a zone, a piece or a member; X takes part also in a race chosen after one that is over.
46. **Missioni**: LT and RT light the stop on the map and change the panel; X closes the window, the small one of the round is there and the arrow points at the first stop. Opened again, X says «Continua» and «Altro» has «Salta questa fermata» and «Ferma la guida». «Cambia zona»: X on a zone starts it, A shows it, «Altro» puts it off, B goes back to the round. In «Tutte» X leads to the quest and A opens the journal without «has been blocked». A quest opened from Equipaggiamento is the chosen row.
47. **Reclutamento**: X on «Campagna ferma» asks the look of the button, with the look drawn beside it, and X again begins. X on «Campagna attiva» does nothing; «Altro» leaves it. Somebody writes: the card does not cover the page, its words are at the foot and LT with View gives it the joystick. In «Contatti» X opens the answer and A the line that invites. In «Testi» X opens the form, a text is written with the letters and X saves. With the window closed the card is where it was before.
48. **Discord e Telegram**: the code in the sheet of each channel is read by a phone from the sofa and opens the invite. X on somebody who is in the game writes to them, A opens the profile.
49. **Accessi da sbloccare**: each key opens on the step that comes next and X shows the right place on the map. «Altro» puts it in Panoramica.
50. **Ricette**: «Altro» › «Apri» the profession opens its window without «has been blocked», and the list is right once it is read. X on a missing recipe asks for it, and the same row in «Altro» has «Ritira». With a copy in the bags, «Le tue» offers it with X and the sheet says who could use it.
51. **Registro delle Scaglie** (who may see it): A on a character opens the movements, A on a movement all there is to know of it, and B goes back each time to the row it came from. The search is in «Altro».
52. **Raid di gilda**: on «Le tue sere» X says that you can come and the choice stays on that evening; taking it back is in «Altro». With an event in the calendar X opens it and B comes back to the roster. An officer sees «Squadra», with A that opens the profile.
53. **Artigianato**: the page of an order you take, from «Prendi in carico» to the delivery. Less and more change how many, X records the step and, pressed twice at once, does not record the next one too. «Altro» cancels only after a question. In «Profilo artigiano» left and right register a profession, and A on the same one among «Le tue ricette» opens its window without «has been blocked».
54. **Professioni** and **Scoperte**: a profession opened with X on «Guidami» leaves the screen to the game with the small window of the guide; back on the page «Altro» has «Smetti di guidarmi». On a bag or an object X leads there and the piece shows its card when the choice is on it.
55. **Amministrazione** (administrator only): left and right on a rank or a permission change nothing; A opens the list, which begins on the present choice, and the new one reaches another player; A twice changes nothing. «Alza alla tua versione» and «Ripristina i gradi del roster» ask first, and the red button is held down. **Dati di chi è offline**: X on any row asks, and the line under «Cerca altre copie» says how it went. **Quadro** › «Altro» › Reclutamento: A on a campaign opens its numbers, B goes back to it.
56. **Opzioni › Suoni**: left and right on a row change the sound and it is heard at once; X plays it again, A opens the list and B closes it without a change. «Altro» has «Ripristina i suoni iniziali» only after a change. **Avvisi**: X shows a notice at the foot of the page, and after closing the window the notices come where and as large as chosen. **Scoperte › Feste del gioco**: LB and RB turn the chapters, LT and RT lead to the special items. **A quest of a dungeon** (A on it in the chapter Missioni): X is the next step, LT and RT the other quests, B the list.
57. **After the first real game with the joystick.** Professioni, a step: the cross goes down into «Dove farmare» and the other buttons, and they are in «Altro». Missioni › In gruppo: icons and «esp.» whole. Classe, Professioni: the picture is seen behind the title. Equipaggiamento on the stronger ring: the choices for the other one, and no row cut at the bottom. The wheel opened from a page closes it; B then leaves the game, and the key of the window (LT + View) brings back the same page.
58. **The smaller text with the joystick**: from where one plays, the notes under the names in a list are read without effort; Classe › Rotazione and Talenti stand whole on the screen.
59. **Opzioni, «Tasto della ruota» and «Tasto della finestra».** Choose RT with R3 for the wheel: the sentence over it and the sheet «Tasti del joystick» name the new keys. Close the window: RT + R3 opens the wheel and no ping is placed, RT + R3 again closes it, LT + Menu does nothing of ours any more. R3 alone still pings and the abilities with RT held work as before. The same with L3: the character does not start to run. Give the window the keys of the wheel: the two change places. On a PlayStation joystick another choice for the wheel turns Share off, and the first entry of the list brings it back. After a /reload the choice is still there.

## Fishing and Cooking, and every material with its merchant (owner, 2027-01-01)

Automated tests: `tests/auction_prices.lua`, `tests/guidami.lua`, `tests/item_sources.lua`. **NOT RUN** on Forever. In game:

1. Fishing and Cooking together at Cooking 225-284, without clams in the bags: the step is to fish Raw Spotted Yellowtail at Tanaris, or to learn its recipe from Gikkix.
2. With clams already in the bags or in the bank: the step is to cook them, and milk and spices have a merchant, a zone and **Mappa**. After the last one the step goes fishing: it never asks for more clams.
3. Ice Cold Milk in Orgrimmar: the merchant the guide names sells it.
4. With Fishing 130-204: the step is to fish Raw Spotted Yellowtail in Stranglethorn Vale, and the coast there gives it. Below 130 it says where to raise Fishing; at 75/75 it names the trainer.

## Damage of one school of magic (2027-01-01)

`/reload` is enough. **NOT RUN** on Forever. Needs a Mage, a Warlock, a Shadow Priest, a Balance Druid or an Elemental Shaman.

1. **Equipaggiamento**, open an item with "+N Fire Damage" (or another school), in the bags or from a link: the comparison has a line **Fire Damage** with that number, and no warning that something is missing.
2. A Fire Mage gains from it, a Frost Mage does not; the other way round with Frost Damage.
3. An item with Spell Piercing (Banshee Finger, Boots of the Shrieker) has its line for a caster and is suggested as the others.
4. **Impostazioni › Diagnostica**, the probe of the worn items: no key with `?` such as `?ITEM_MOD_FIRE_DAMAGE…`. Report it with its name if there is one.

## Sets of the raids and recipes (2027-01-01)

1. A level 60 character: **Percorso BIS** with the raids, or **Lo voglio** on a piece of the class set (the helm of Onyxia). Its guide must list the raid, the corrupted piece, the quest of Loren Ravenlock, the things of the dungeon and the hand-in.
2. With the corrupted piece in the bags its step is done and the raid is gone from the guide: the next step is the quest, and **Mostra dove si prende** must lead to Loren Ravenlock, in Mount Hyjal. **Percorso BIS** has moved the piece under the dungeon.
3. Soft reserve of a raid, filter of the best pieces: the corrupted piece of the class is there with **BIS** and its slot when the list of the build has a piece of the set.
4. At the hand-in: is the piece chosen among the versions of the class? If not, tell us: the addon says so.
5. After the hand-in the corrupted piece is no longer among the best pieces of the soft reserve, nor **BIS** in the window of the loot. Can the quest be taken again for another version? The addon goes by what the client says of it.

## Open doubts of the dungeon guides (2027-01-01)

`/reload` is enough. What the sources could not settle, to look at when you are there. **NOT RUN** on Forever.

1. Stratholme from the main entrance, without the Key to the City: does the gate in the east of the city open? With the mouse on it the game says what it asks.
2. Beyond it Barthilas is in front of the chapel and does not run away. Does the gate in the north, to the ziggurats, ask for his key?
3. From the service entrance he runs as soon as it opens, and waits before the Slaughterhouse.
4. Krol'dok Stronghold, the Krol'dok Gate and the door behind Zarmok: which key and how much Lockpicking does the game ask (255 expected)? Does the whole group pass with one key?
5. Shaper's Terrace with the four panels fed and Vitrix still alive: does the Titan Panel work?

## Equipment of the low levels (2027-01-01)

`/reload` is enough. **NOT RUN** on Forever. Needs a Horde character below level 10 and one between 10 and 15.

1. **Equipaggiamento** below level 10: after a few seconds most slots have a piece or **Qui sei già a posto**. If all of them stay empty, send **Impostazioni › Diagnostica**: the client names the build in a way we did not expect.
2. Open a quest reward: the quest, the ones before it and who gives it are right, and the character can take it.
3. Open a piece of a merchant: he is in the land where the character is, where the map says, and sells it at that price. Is a piece he sells bound when bought?
4. Head, neck, shoulders, rings and trinkets without a piece: the page says that they come with the dungeons.
5. No piece of Zephras Isle for who is not there; on the isle they appear.

## The round of Missioni (owner, 2027-01-01)

Close the game and open it again first: there are new files. The simulator covers the rules and the looks; these need the client.

1. Open **Missioni**: a zone that suits the level, its map with the numbers of the list, nothing that the character cannot take. **Cambia zona** lists the others.
2. **Guidami**: the window opens and the arrow leads to the first stop. Take, finish and turn in a quest: the window and the arrow go on by themselves, within a second or two.
3. Take a quest of the zone that is not in the round: it joins without a question. Leave the zone: the window says how to go back (see "How to get to the round"). Enter a dungeon: it leaves the place to the Guidami of the dungeon.
4. `/reload` halfway: the same stops, and the window where it was.
5. **Salta** twice on a stop: first it goes last, then out, and **Rimetti** brings it back.
6. **Abbandona** on a grey quest: the confirmation names it, and after it exactly that quest is gone from the journal. Nobody has tried this call in Forever: no "has been blocked" may appear. Try it also right after a fight.
7. Fight with the window open: no error and no "has been blocked".
8. With the joystick: LB and RB go through the chapters, LT and RT through the stops.
9. Abandon a quest of the round that another one follows: both leave the round. In a group an elite quest of the zone is among the stops, and out of the group it is not.
10. At a new character of level 1 to 5 the zone is the one of the race. **Cambia zona** never has Zephras Isle, unless one is there.
11. Press **Abbandona** on a quest in the journal of the game and leave its question open; in Missioni open **Abbandona** on another one, answer **Tienila**, then answer yes to the game: only the quest the game asked about is gone.
12. Hand in the last quest of a round: the window goes from that stop to the next zone, without "giro finito" for a moment in between.

## What a quest asks before it is offered

`tests/quest_needs.lua` covers the words, the order of the steps and when a need is met. In the game, not tried yet:

1. With Dire Maul never entered, **Dungeon & Raid** › Dire Maul (East) › **Missioni** › Shards of the Felvine: the first step is to enter Dire Maul once, any wing, and its button leads to the entrance.
2. Enter and leave. The step is gone, and Rabine Saturna in Silithus offers A Reliquary of Purity. If she does not, write what was done before she did.
3. Blackmaw Hold › The Twin Bears with a character below Neutral with Timbermaw Hold: the first step is the standing, and its button opens the page of the reputation.
4. Lower Blackrock Spire › Warlord's Command with a character who never spoke to Warlord Goretooth: Blood and Thunder comes first.
5. **Reputazioni**, a chain half done: the next quest is under «Da fare», the ones after it under «Più avanti» with the one that comes first.

## Road and quests on the maps of the guides (2027-01-01)

**NOT RUN** on Forever.

1. Dungeon e Raid > Dire Maul (East) > Mappa e strada: light arrows from the entrance, 1 on Pusillin, 2 on Lethtendris, and so on over the three maps. Under **Percorso** two cards side by side, with what each gives, leaves out and lasts; a click on **Dritti ad Alzzin** and the road starts from the drop.
2. Blackrock Depths: change **Percorso** among the four; every map follows. Without the Shadowforge Key the gates say «serve la chiave»; with it they do not.
3. With a quest of one of these dungeons in the journal: its blue sign on the map, the line under **Le tue missioni qui** with its count, and a click on the line opens its page. Accept, finish or abandon one with the page open: the map follows.
4. With Commander Gor'shak in the journal and complete: blue arrows from Gerstahn to the cells. Without it none.
5. Another dungeon, such as Maraudon or Stratholme: arrows, cards and quests here too, since 2027-01-01.
6. With a quest that a way does not touch in the journal (Pusillin's on **Dritti ad Alzzin**): its card says that it stays out.
7. Do the arrows turn with the road, all of them light on dark?
8. Inside: do Nagmara and the Rugged Traveler stand where the map says?

## Every step of Guidami over the real map (2027-01-01)

Automated tests: `tests/dungeon_walk_data.lua`, `tests/map_art.lua`. **NOT RUN** on Forever.

1. Dire Maul West and North, both ways of North: is the line always on the floor, and is the ramp of Slip'kik's hall where the map draws it?
2. Dire Maul North, every boss killed: does Mizzle come, and does his chest close the last step?
3. Upper Blackrock Spire: do the seven rooms of the runes and the Rookery lie on the right floor?
4. Wailing Caverns, the tunnel to Pythas and Skum: does the map show it?

## The way through Lower Blackrock Spire (2027-01-02)

No new file. **NOT RUN** on Forever.

1. At the portal: does the map start from the west of the great hall, as the minimap, and is the passage to the right halfway through it?
2. Do the two floors of the first map join without a visible break, and do the stairs come where the sign is?
3. After Mother Smolderweb: does the way to Urok and Zigris run inside lit rooms?
4. In **Larga** at Omokk: is «Strategia» whole? Do the arrows move towards the boss, without jerks?
5. In Upper Blackrock Spire: is the passage to the left the one of the door?

## The size of the window of Guidami in a dungeon (2027-01-01)

One new file: close and open the game again. Automated tests: `tests/dungeon_walk_sizes.lua`, `tests/gamepad_boards.lua`. **NOT RUN** on Forever.

1. In a dungeon drag the corner up, then to the right: do the parts follow the hand, without jumps? The same with the lines of the wheel open. Does a double click bring the first size back?
2. The wheel in the header, **Larga** and **Bassa**: are the words whole, in the letters of the game? In **Bassa** is the whole way read at a glance?
3. **Mappa** in **Bassa**: the window grows, and after **Fatto** it is low again. Pressed twice and then **Larga**: the map is there. In the hall of Sunken Temple, a window of about 400 x 220 shows the map without an error.
4. A fight in **Bassa** and in **Larga**: are the abilities enough? **Posizioni** pressed before the fight holds during it.
5. /reload: the size, the map put away and the place are the same.

## The nearest anvil, forge or fire (owner, 2027-01-01)

Two new files: close and open the game again. Automated tests: `tests/guidami.lua`. **NOT RUN** on Forever. In game:

1. Blacksmithing or Engineering with all the materials in the bags, away from a city: the step names the nearest anvil, **Portami qui** leads there and the craft works beside it.
2. The same for a bar to smelt: a forge.
3. Cooking with a campfire kit, or a Simple Wood and a Flint and Tinder, in the bags, far from any fire: no place, only how to light one. Does the kit work where he stands?
4. Cooking in Orgrimmar: a fire a few steps away, on the ground and reachable.
5. Inside an instance: the station of the city of the hearthstone.

## Engineering and Mining together (owner, 2027-01-01)

Automated tests: `tests/profession_pairs.lua`, `tests/guidami.lua` and the sweep of the offline preview. **NOT RUN** on Forever. In game, with a character that has both:

1. **Professioni** shows one card, Engineering e Mining, and the page both ranks.
2. Guidami says where to dig the stone or the ore that is missing, then to smelt the bars beside a forge, then the craft beside an anvil.
3. With a low Mining the step names the rank to reach and the price at the auction house.

## A new version told over the game (owner, 2027-01-01)

Needs the app 0.3.16; the owner saw the notice in the game on 2027-01-01 (3.152.0). Automated: `cargo test -p viperium-desktop-core` and `desktop/tests/banner.ps1` on Windows, with a full-screen window that stands for the game. The rest is **NOT RUN** with Forever:

1. With the game open and in front, wait for the app to install a new version: at the top of the game a notice for 8 seconds (12 before 0.3.17) with the version, and `/reload` or close and reopen. The character keeps moving and the clicks reach the game.
2. The same in full screen and in a window.
3. With the game behind another window: the Windows notification at once, the notice when the game comes back in front.
4. From the app 0.3.17: a click on the X closes it, the next key still moves the character, and a click on the rest of the notice reaches the game. Turning the view from elsewhere and ending over the X does not close it.

## Steps of Guidami that end with words (owner, 2027-01-01)

Status: **NOT RUN** on Forever.

1. Dire Maul East, Old Ironbark: one of the group speaks to him, the others do not. When he breaks the door the window goes to Alzzin for everybody. Once more speaking to him before the window is on his step, and with a `/reload` after. If it stays, run `/dump C_ChatInfo.InChatMessagingLockdown()` there and write the answer, with the exact words he said.
2. The same in Zul'Farrak (opening the cages; Weegli who goes to the door) and in Shadowfang Keep (Adamant who leaves).
3. Dire Maul North, all the bosses: hand in the quest of Knot, his step closes.
4. A step without a sign, as the first pylon of Dire Maul West, has in gold that Fatto is to be pressed.
5. Floor Vasca: Hydrospawn and Zevrim can both be read.
6. Any dungeon: the map is from close up, with **Tutta** in a corner and the N in another. Compare it with a minimap that does not turn.

## The map of Guidami from close up, and the game's own maps (owner, 2027-01-01)

Automated tests: `tests/map_art.lua`, `tests/dungeon_walk_data.lua`. **NOT RUN** on Forever. In game:

1. Dungeon e Raid > Dire Maul (East) > Mappa e strada: behind the signs there is the brown map of the game, not our grey plan. Nothing bright green.
2. Guidami in Dire Maul East at Lethtendris: the platform, the ladder named Rampa, the way from the north. **Tutta** and **Vicino** change the map, also at the next step.
3. Is the ramp where the map says, and is the way around the platform right?
4. Blackrock Depths and another Classic dungeon: the game's map there too, whole.

## How to get to the round of Missioni (2027-01-01)

`tests/quest_tours.lua`, the rehearsal of the round and the previews `giro-viaggio` and `giro-volo` cover it. **NOT RUN** on Forever. Close and open the game after the update.

1. In a town, open the map of the flight master and close it. In **Missioni** choose a zone that is not where you are and press **Guidami**: the window says «Raggiungi …» with a flight you have. Without that flight it names another town.
2. Is the arrow on the flight master, and then on the ship or the zeppelin? In flight the window says «In volo» and the arrow is hidden.
3. Land, then walk into the zone: «Raggiungi …» goes away by itself and the first stop is near where you came in.
4. Leave the zone halfway: the window says how to go back. Press **Portami qui** of a dungeon: the arrow stays on the dungeon from zone to zone. Come back: the stop is the one of before.
5. Finish a round with a quest to hand in elsewhere: the last stop is there. **Salta** ends the round.
6. At Thunder Bluff, does the arrow take the lift into account? Write what it does.

## The window of Guidami for the quests (2027-01-01)

`tests/quest_tours.lua` (details, things to do, preparation), `tests/gamepad_boards.lua` (size), the rehearsal of the round and the previews `giro-*` cover it. **NOT RUN** on Forever. Close and open the game after the update.

1. At a stop where something is to be killed: is there the figure of the creature, turned to you and whole? If only an icon is there, write for which creature.
2. Kill one: the count, the bar and the words («Uccidine altri 6») follow within a second or two.
3. Far from a bank, with something of a quest in it: start a round in another zone. «Passa dalla banca» names it and the arrow leads to a banker. Take it: the row goes away.
4. With a tradeable item of a quest that you do not have: its price and its age, or the line that it can be looked for at the auction. Until you choose, the arrow stays on the way to the zone; **Lo compro** moves it to the auctioneer of a city of the Horde, **Me lo procuro** goes on to the zone. Reach the zone: none of this comes back. With the pages of Stranglethorn: three or four at a time, and the window stays on the screen.
5. Drag the corner: wide, narrow, low. Nothing goes out of the frame, and the top left corner stays still. `/reload`: the same size. A double click puts it back.
6. Close it to the header during a hunt: what to do and the count are still there.
7. A quest with steps (Morrowgrain Research): are they right? Write the wrong ones with the name of the quest.
8. At an enemy to kill (Beware of Pterrordax): only the figure is in the square, without swords under it, also after some kills. Under the name there are small swords and «Basta ucciderli». At an enemy that must leave something (Shizzle's Flyer): the picture of the item and «Devono lasciarti gli oggetti».
9. The figures of a flying creature, a large one and a person: whole, a little to the side, not too dark; the level can be read. Under the title the piece of the stop of now is gold.
10. With something of a quest of the round in the bank (Morrowgrain) and the round already begun: at its stop the window says «In banca ne hai …» with the right number. Go to Gadgetzan, or to any town with a bank: «Passa dalla banca» names it, the arrow leads to the banker, and once it is taken the round goes on. Another time press **Salta**: at the next bank it is not proposed again. If the number is missing, open the bank once and look again; write whether it came then.

## Room in the journal (2027-01-02)

`tests/quest_tours.lua`, `tests/gamepad_forms.lua`, the rehearsal "Fai spazio nel diario" and the previews `progressione-esperienza-spazio*` and `joystick-missioni-spazio*` cover it. **NOT RUN** on Forever. Close and open the game after the update.

1. **Missioni › Fai spazio**: is the number of places the one of the journal of the game? Write both if they differ (the client may count hidden quests).
2. No class quest, key, access, dungeon, bag or tool of the special rewards, quest of a profession, and nothing of the round under way is in the list. A quest just taken whose reward is better than what you wear is not there either.
3. **Abbandona** on a quest you do not want: the question names it and what is lost: experience, items, a reward that is a gain, the quests it opens. **Tienila** changes nothing. Answer yes: exactly that quest is gone from the journal, the list and the number follow. No "has been blocked" may appear.
4. In a fight the button is off and says why.
5. With the joystick: A opens the question, a short press of A on the red button does nothing, B goes back.

## The sounds of the addon (owner, 2027-01-01)

Automated tests (`tests/sounds.lua`, the preview pages `impostazioni-suoni*`) cover what each thing starts with, the choices, the silence, the old switches and the page, also with the gamepad interface. **NOT RUN** on Forever:

1. Opzioni › Suoni: press **Ascolta** on some rows, then choose each sound of the list once. Every one is heard as soon as it is chosen. Tell us which are silent (the row says so), too loud, too long or hardly fit their name; **Salita di livello** is played by its number. Keep a list open for ten seconds and move over it: it does not flicker.
2. Turn the sound of the game off and press **Ascolta**: the row may say that the game did not play it. Tell us whether it does.
3. Put **Annunci** on **Nessuno** and **Eventi a cui partecipi** on **Sveglia**, then run their notices from Diagnostica › Prove: the first is silent, the second is the alarm.
4. Turn **Suoni di Viperium** off: the other rows go away, no notice is heard and, with the joystick, neither is the wheel. Turn it on again: the choices of before are there. **Ripristina** puts them back and goes away.
5. `/reload`: the choices stay.
6. With the joystick: reach a list with the cross, A opens it, the cross and A choose, B closes it without changing anything.
7. Who had turned off "Suono degli avvisi" before the update finds the notices on **Nessuno**.

## The quick group search and the searches that wait (owner, 2027-01-01)

Automated tests (`tests/group_offers.lua`, `tests/group_calls.lua`, `tests/rehearsals.lua`, the preview pages `gruppo-rapido*` and `gruppo-proposta*`) cover who is called, the answers, the silence, being busy, the pulse, the sound, the panel and the joystick. Alone, from Diagnostica › Prove: **Due ricerche mentre sei occupato**, **Riquadro rapido**, **Dungeon che ti serve**. **NOT RUN** on Forever:

1. The button with the two heads is beside the minimap without any search, and covers neither the one of Viperium nor those of the game. Opzioni › Generali › "Cerca gruppo accanto alla minimappa" takes it away.
2. Click it: the window opens beside it, whole on the screen. The emblems of the roles are sharp, and a click ticks one or more. Choose a Dungeon, press **Cerca gruppo**: the search starts and the window closes. Stop it and click again: that Dungeon is the first and already chosen. Drag the window by its title: it opens there from now on. Escape closes it.
   - **Tutti**: the list scrolls with the wheel and holds the dungeons of every level, red those too high and grey those too low. Is any without a picture, or with the wrong levels?
   - No line is cut off, and each can be read over its picture.
   - **Missioni, bg, altro** opens Compagni.
   - A guildmate searches: they are in "Cercano adesso" with the places taken, and the gold button says **Mi interessa**. Keep the pointer on the window while another starts: nothing moves until it is away.
3. With a guildmate (A searches, B reads): B hears one sound, the button pulses with "1", the card stays. Leave it for five minutes: it is still there and silent. **Mi interessa**: A gets "Vuole unirsi al tuo gruppo".
4. B fights when A searches: no card and no sound, the number without the pulse. Some seconds after the fight the card comes with "Mentre eri occupato". The same in a Dungeon, a battleground and in a group with somebody else.
5. A withdraws the search while B is busy: nothing comes afterwards, and the number goes.
6. B with the game behind another window: the icon of the game flashes in the bar of Windows until B goes back to it. Tell us also if it does not. Opzioni › Avvisi › "Icona che lampeggia per i gruppi" stops it.
7. **Silenzia per oggi**: the next search changes only the number. In the panel **Riattiva** ends the silence.
8. Two searches together: "1 di 2", then "2 di 2" after the answer. A third one that starts while a card is on the screen is heard too.
9. A leaves the game without stopping the search: within two minutes the card and the number of B go, and the quick panel offers that Dungeon as **Cerca gruppo**.
10. With the joystick: the wheel, Triangolo (Y), then Quadrato (X) starts the search. On the card X (A) answers, Cerchio (B) is "Non ora", R1 (RB) is the silence. No "Viperium has been blocked".

## The cancelled orders and the register of Artigianato (owner, 2027-01-02)

Automated: `tests/crafting.lua` and `tests/crafting_pages.lua`. **NOT RUN** on Forever:

1. **Artigianato › Ordini** with an order cancelled more than three days ago: it is not in **Richiesti da me** nor in **Tutti**, and is not counted. One cancelled yesterday is still there.
2. As an officer, **Registro**: both are there with the artisan they were for, and so are the direct orders asked of you. A direct order between two others is not.
3. The same with the joystick. A member who is not an officer does not see **Registro**.

## The book of Dire Maul and what to bring in Missioni di classe (owner, 2027-01-02)

Automated: `tests/class_quests.lua` and the preview pages `missioni-classe-libro` and `missioni-classe-materiali`. **NOT RUN** on Forever:

1. **Classe › Missioni di classe › Il sigillo di Eldre'Thalas** without the book: the first step is **Procurati il libro**, open, with the three entrances of Dire Maul on its map. **Mappa** opens the map of Feralas on one of them.
2. With the book in the bags or in the bank the first step is done and the second is open. It stays done once the quest is in the journal.
3. **Cosa portare**: each thing has where it comes from under its name, whole. Try the charger of the Paladin, which has eight.
4. The same with the joystick.

## Pieces that come from a quest (owner, 2027-01-02)

Automated: `tests/quest_lead.lua`, `tests/equipment_choices.lua`, `tests/quest_tours.lua` and the preview pages `progressione-equipaggiamento-guida-missione-*`. **NOT RUN** on Forever:

1. **Equipaggiamento › Penelope's Rose**, before the first quest: the step to do now says that Eva Sarkhoff has no exclamation mark and that one talks to her to the end. In Caer Darrow, read her whole story: **does she offer Doctor Theolen Krastinov, the Butcher?** Is the mark missing before?
2. **Mostra dove si prende**: the map and the arrow say the same.
3. The steps **Completa** say the Dungeon, what to do and to whom it is handed in. In the journal, the step to do now does too.
4. A character above the level of the piece reads one step for it, at the start; one below reads **per indossarlo** before **Indossalo**.
5. **Missioni › Guidami** with a quest that asks to talk to somebody: **Parla con**, not **Uccidi**.
6. The same with the joystick: the long list scrolls with the right stick.

## Steps of Guidami that go on without «Fatto» (NOT RUN on Forever)

1. Dire Maul West, Tendris dead: the window says **Magister Kalendris**, the way to the door and under it «Dopo: ...». **Fantasmi** shows the way inside. Press nothing and pull him: his strategy opens. After a wipe the window is at Kalendris, not at the door.
2. The same without pressing **Fatto** at the first pylon: once Tendris is dead the window goes on, and **Tappe** lists the pylon as passed over.
3. Illyanna dead without pressing at the two pylons: the window goes on. The start of Immol'thar closes every pylon.
4. Dire Maul North, the tribute, with no courtyard key in the bags: taking it from the chest closes the road past Mol'dar and Kreeg.
5. Blackmaw Hold, straight to Varrox: on the road to the jump the window says **Clawbert e Blackmaw Behemoth**, and the start of that fight closes the jump.
6. Onyxia's Lair: the Warders are on the road to her, and her pull closes it.
7. **Avanti** on a road shows the next map, **Indietro** comes back.

## «Indietro» in the bar (owner, 2027-01-02, NOT RUN on Forever)

Close and open the game again: there is a new file.

1. Dungeon › Dire Maul (West) › Mappa e strada: **Indietro** is at the top left. Press it: the page of Dire Maul. Again: the list of the dungeons, where it is gone.
2. From Panoramica open a dungeon or an event from a card: **Indietro** gives back Panoramica. Open the same event again and press the tab **Calendario**: the calendar.
3. In the path, press the gold name of the dungeon: its page. Press the small arrow beside it: the list of the dungeons, and the page does not change.
4. In the guide of a boss go from Guida to Bottino and back a few times, then **Indietro** once: the page of the dungeon.
5. Eventi › Nuovo evento, Gare › Nuova gara, Compagni › Crea un gruppo: **Indietro** leaves the form, and nothing else says «Indietro» in the page.
6. Make the window as small as it goes: the button is an arrow, and the words «Indietro» come with the pointer.
7. With the joystick interface: no button, B as before, also after the mouse was used.

## Words of a form left with B, and smaller corrections (2027-01-02)

Simulated only, **NOT RUN** on Forever. `/reload` is enough.

1. With the joystick, in Eventi: new event, write a description, B, new event again: the description is there. Publish it, new event: empty. The same with an announcement, a race and the notes of an order for the same item.
2. With the joystick, in Raid di gilda: **Metti in calendario** on an evening opens the form on that evening.
3. Equipaggiamento, a piece of a Dungeon that no boss leaves: its step says **Sconfiggi i nemici comuni**; one from a chest says **Cerca**.
4. Guidami on a specialization, with a material to gather: the window has the row **Zona**.

## Who can make an item (owner, 2027-01-02, NOT RUN on Forever)

1. Hold the pointer on something a member of the guild can make, in the bags, in a link of the chat and at the auction house: «Lo fanno» with the names, in green who is online. The first time it may come a moment later.
2. On something nobody makes there is no line.
3. Opzioni › «Chi può farlo nel riquadro degli oggetti» turns it off.

## Milestones of the guild, and who comes and goes (owner, 2027-01-02, NOT RUN on Forever)

1. At the first login nothing appears: the first reading is the starting point. Play until a member reaches 60, or a profession 300: within a minute or two Panoramica › In gilda has the row under the announcement, with **Complimenti**.
2. Press it: one line in the guild chat, and the button becomes the date. After /reload it does not come back. Your own 60 has no button.
3. With the joystick, in the row **In gilda**: X congratulates, A opens the profile.
4. Gilda › Quadro (leader, deputies, administrator), last block: «Entrate e uscite» says from when it counts. After somebody joins: the name with the day. After somebody leaves: the name two or three minutes later, not at once.
5. Log in several times with a slow connection: nobody must ever appear as gone who is still there. This is the one to report.

## Crafts that wait for days (owner, 2027-01-02, NOT RUN on Forever)

The first thing to learn is whether `C_TradeSkillUI.GetRecipeCooldown` answers on Forever: step 1 tells it.

1. With an alchemist or a tailor registered in Artigianato, make a transmute or a Mooncloth, leave the profession window open for two seconds and look at Artigianato › Cosa si può ordinare: under your name, «tra 2 giorni» or the hours. If nothing is there, send the diagnostics with the profession window open: the line `C_TradeSkillUI.GetRecipeCooldown`.
2. Another member sees the same beside you, and «pronto» when it is over.
3. When the wait ends: one notice, «Attesa finita», once, also if you were out of the game then.
4. Opzioni › Avvisi, «Professioni e ricette» turns it off. Diagnostica › Prove has «Creazione di nuovo pronta» and «Traguardi della gilda».

## Who can enter the next Raid (owner, 2027-01-02, NOT RUN on Forever)

Close and open the game again: there are new files. Alone: Diagnostica › Prove has «Raid di gilda», «Accessi di tutti», «Davanti a un Raid con un altro gruppo», «Resoconto della serata», «Cosa manca prima di un Raid» and «Chi ha tutto prima di un Raid».

1. The first thing to learn is whether the client lists the Raids already begun. After a boss of a Raid, Gilda › Raid di gilda with an evening in the calendar: the character that killed it with others is «già iniziato, fino a …»; in an event of the same Raid «Prima del raid» has **La tua settimana**.
2. The same with at least half a group of the guild: nobody is busy.
3. Onyxia's Lair in the calendar: who has the Drakefire Amulet, in the bags or in the bank, is among those who can enter. The others say at which step they are.
4. A member with the version before: «accesso non noto», and the title says of how many nothing is known.
5. Dungeon › Accessi da sbloccare: on the right who is at your same step, at the others, and who has the key. **Cerca insieme** opens the search with that step; nothing is sent before you press there.
6. In a raid group of strangers, with the same Raid of the guild in the calendar this week, walk to its door: the window comes once. **Ho capito** closes it for that event, **Vedi l'evento** opens it. In the group of the guild, or after «Non posso», it never comes.

## The evening of a Raid (owner, 2027-01-02, NOT RUN on Forever)

1. An event of the calendar for a Raid, and a group at least half of the guild. Pull a boss, wipe, pull again and kill it: nothing appears in the fight.
2. Go out: within a minute the event has the tab **Resoconto**, with two squares for that boss, the second one full, and the time. The next day Soft reserve and Regole are gone.
3. A member who was not there sees the same, without the loot.
4. Two who were there saw a different number of tries (one came late): after both are out the pages are the same, with the higher one.
5. **Strategia** opens the guide of the first boss that is still standing.
6. Who had said «Ci sono» and was not there: only who organizes reads the name.
7. /reload in the middle of the evening: the tries before it are still there.
8. The day after, a member who was away logs in when nobody of that Raid is in the game: no **Resoconto**. Within two minutes of the login of one of them it is there.

## Before a Raid, bags and repairs (owner, 2027-01-02, NOT RUN on Forever)

1. An event of the calendar for a Raid of tomorrow, answered: «Prima del raid» has **Nelle borse** and **Riparazioni**. Compare them with the bags and with the worst piece of the character window. **Vedi** opens what to carry in the guide of the class.
2. Drink the last potion, or repair: the rows follow within a few seconds.
3. With a broken piece its sign is red.
4. In the last hour, two members or more: Tutte le risposte says «8 su 9 hanno tutto, di uno non si sa». Who organizes sees beside each name what is missing, the others only beside their own.
5. Half an hour before: one notice, only to who lacks something, once also after /reload. Opzioni › Avvisi has «Cosa manca prima di un Raid».
6. Who organizes logs in twenty minutes before: within a minute the list is complete.
7. A quarter of an hour after the beginning the list is the one of always.
8. If **Riparazioni** never appears, send the diagnostics: the client does not give `GetInventoryItemDurability`.

## Who is ready for a Raid of ten (owner, 2027-01-02, NOT RUN on Forever)

1. Calendar: a Raid of ten (The Barrow Deeps) with some answers «Ci sono». Gilda › Raid di gilda, section Squadra: **Pronti: N su M**, and «non noti» for who has an earlier version or no profile yet.
2. As an officer, the detail of the squad: each name says **Pronto** or **Manca** with level, access or equipment.
3. Who you know to be well equipped is ready, who has just reached 60 with quest pieces is not. If not so, write down the build and the percentage of the row: the threshold is in `PreRaidData.enough`.
4. With an event of more than ten places the word does not appear.
5. With the joystick: Raid di gilda, the sheet of the Raid and the list Squadra say the same.

## Rosters made by the officers (owner, 2027-01-02, NOT RUN on Forever)

Automated tests: `tests/raid_roster.lua` (weeks, records, forged and old ones, who decides), `tests/raid_roster_page.lua` (the page, the form, the event, the question of two events), `tests/gamepad_forms.lua` (the joystick) and, with many clients, `tests/random_offers.lua`.

Close and open the game again: there are new files. Alone: Diagnostica › Prove has «Roster dei Raid», «Nessun roster», «Nuovo roster», «Entrato nel roster» and «Squadra raid, vista da un ufficiale».

1. An officer, Gilda › Raid di gilda: **Nuovo roster**, The Barrow Deeps, **Crea il roster**. With people in the roster of before, «Il roster di oggi (N)» is offered and they are in at once. The others read a notice within a minute; «Apri» leads there.
2. A member clicks two evenings, changes the hours and presses **Mi propongo**. The officer sees a number on the entry of the menu, a row in Panoramica and «1 proposta» in the page, with what is missing or «può entrare».
3. The officer presses **Accetta**: the member reads the notice and «Sei nel roster». With **Più avanti** the member reads nothing new and the officer finds the name below.
4. The member presses **Esci** and asks again: it has to be accepted again.
5. **Quando ci siamo**: the evenings with most people, in the order of who can. Click another one, and another day below: the names say who can. **Metti in calendario** opens the form with name, seats, day and hour of the roster. After saving, the page shows the date with the answers.
6. A second roster for the same Raid: two cards on top. A raid made from Calendario asks «Per quale roster?».
7. Two events at the same hours: «Ci sono» to the second asks which to keep; the other becomes «Non posso». In the other roster the name says «con …».
8. Log out with the officer, enter with a third player who was offline: once somebody of the guild is there, the rosters arrive within a few minutes. A member who leaves while an officer is offline is out also for that officer, at the next login.
9. After a week the evenings of always read «di solito» and Panoramica asks once: **Confermo**. Late in the evening, after the hour of the roster, «Quando ci siamo» does not propose today.
10. In the smallest window and with the scale of Opzioni at its largest nothing is cut. With the joystick: LT and RT turn Raid, Le tue sere, Sere, Proposte, Roster, Squadra; X says an evening and never takes it back, which is in «Altro».

## Merchants of a feast (owner, 2027-01-02, NOT RUN on Forever)

Needs a character who met a merchant of the feast, or a guild that did.

1. Leatherworking at 290, after 2 January at 6: the guide and Guidami no longer say «Impara Winter Boots». With nothing better by price they say Runic Leather Headband, from Jase Farlane at Light's Hope Chapel.
2. Ricette, Pattern: Winter Boots: «Venditore» ends with «solo durante l’evento Winter Veil».
3. During a feast (Darkmoon Faire from 8 February in Mulgore, or the next Winter Veil), a recipe of its merchants in Guidami has the row «Resta fino a» with day and hour.

## Chips beside a title (owner, 2027-01-02)

1. Equipaggiamento, a piece to get that is in the pre-raid list (Living Crown): «Impegno: breve» and «Bis pre-raid» are whole and «Cosa cambia» is free, while the window is made narrower and wider.
2. Gare, a hidden race with a long title: the title is cut, «Nascosta» and the time left are whole.

## Arrow to far places and World of Tools 1.4.2 (owner, 2027-01-02, NOT RUN on Forever)

1. Without World of Tools, in Orgrimmar, press **Mappa** on a person of Undercity: the arrow says «Zeppelin per Undercity» and points to the tower. Once there it goes on to the person.
2. From a zone with a known flight to a place two zones away: «Vola a …» with the name of the flight master. During the flight «In volo», then the place.
3. In the zone of the place the arrow is as before, and closes on arrival. In a dungeon it says the zone.
4. Diagnostica › Prove, «Freccia verso un posto»: after ten seconds the far place with the zeppelin.
5. With World of Tools 1.4.2, **Raccogli diagnostica**: the line `PROBE prices` has `gear=both dungeon=both professions=worldOfTools`. Without those words its settings are not where Viperium looks for them.

## Small arrow (owner, 2027-01-02, NOT RUN on Forever)

1. Without World of Tools, press **Mappa** on a person of the same city: only the arrow, the distance and the name, without a box. It reads well on sand, snow and in the dark.
2. The pointer on the arrow: the destination, the way and the three things the mouse does. A click beside the arrow, on its words, turns the camera as always.
3. Drag it elsewhere, `/reload`, choose a place again: it is where you left it. A right click takes it away, also in a fight.
4. With the joystick, LT + View on the arrow: RB takes it away, B only gives the joystick back.

## Gear+ inside Viperium (owner, 2027-01-02, NOT RUN on Forever)

1. Without World of Tools, open the character window: beside it «Il tuo equipaggiamento». The percentage is that of Percorso BIS at level 60. It never covers the tabs or the statistics of the game, also on a small screen.
2. **Indossa** on a piece in the bags: it is put on and the row goes away. In a fight the button is off and says why.
3. The cross closes the panel and a small button stays; it opens it again, also after a `/reload`. On the tabs Reputation and Skills there is nothing of it.
4. In a dungeon with Group Loot, a green or better piece: one or two lines under the window of the roll, which do not cover the one below. With somebody of the guild in the group who gains more, the name and how much. Rolling is as quick as before.
5. Open the bags, one window for all and one each: an arrow on the pieces of «Da indossare subito», and on no other. Move one: the arrow follows. Put it on: the arrow goes.
6. With World of Tools, open the character window: Gear+ is there and of Viperium only the small button. Open it, **Tieni solo Viperium**: the panel of Gear+, its numbers on the items and its hint on the roll are gone. The arrows of Backpack+ follow the weights after a `/reload`.
7. Opzioni › «Consigli sui pezzi», **Com'era prima**: everything of Gear+ is back, with the weights chosen before. Look in its own settings too.
8. With the joystick none of the three is there and the game never says that Viperium did something forbidden.
9. Diagnostica › Prove: «Il tuo equipaggiamento» and the line under the roll.
