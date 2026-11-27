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
| T07 | Officers see roster-only and uncertain addon status; ordinary members see addon profiles. No private inventory/bank/stats or local usage in any outbound payload. |
| T08 | Artisans register per profession, accept both order types; removal retains accepted orders; dashboard defaults show compatible orders. |
| T09 | Public order create/claim/release/reclaim/extend/cancel/expire; two concurrent claims; materials partial, refund warning; no state resurrection. |
| T10 | Personal order data never sent on GUILD; only verified interested peers; offline unavailable clearly indicated. |
| T11 | Trade successful vs cancelled/closed; correct partner, item, quantity, partial deliveries and multiple ambiguous orders; manually reconcile when uncertain. |
| T12 | Mail send, pickup, partial attachments, return, duplicate events; do not complete on send alone; missing API fallback manual, no automatic transfer. |
| T13 | Upgrade score validates eligibility, class/talents/role, slot, weapons, ring/trinket slots, negative changes, unknown stats; explanations and lower-quality recipients prioritized. |
| T14 | Recipe candidate ranking around required skill, explicit wants, stale/unknown, already learned, incompatibility; own bags/bank block duplicate requests, stale bank warning; acquired or learned/expired/manual close. |
| T15 | Calendar ordinary vs restricted types, capacity/waitlist, edits, cancellation, reminders, roles and time zone; Novizio cannot create, Armigero cannot create competitions/raid. |
| T16 | All ranks search/assist; matching quests/roles, expiry and offline requests, no unauthorized invites, moderation restricted. |
| T17 | Fishing/gathering/hunting provenance counted only within valid event; trade/mail/purchased items excluded; disconnection and duplicates, teams/ties and corrections; unsupported detection assisted. |
| T18 | Duel and custom competition assisted, organizer finalization, score/visibility, history; excluded types absent in 1.0. |
| T19 | Finalized event IDs deduped and preserved after compaction; no currency/points balances shown or assigned. |
| T20 | Dashboard manual/adaptive/pin/reset and per-character/shared profiles; stable while open; notification categories, cooldown, offline reconciliation, expiry, combat suppression. |
| T21 | Italian UI strings complete; layout/resizing, minimap, slash command; coexist with World of Tools, no duplicated map features. |
| T22 | Stress simulated roster, repeated logins, large recipe catalog; report CPU/memory/network/UI metrics and fixes; no excessive messages or frame stalls. |
| T23 | Clean install/upgrade from previous milestone and restore backup; package contains only runtime files, assets and required licenses. |
| T24 | Unlisted distribution trial on actual CurseForge app; direct install and update verified, otherwise document alternative before rollout. |

Release gate: all mandatory tests pass or explicit owner-approved limitation with safe fallback, no unverified automatic completion advertised as working, no critical errors or privacy violations. Tests not run must be labeled NOT RUN. Regression tests required for bugs.

## Milestone 0.1 validation scope

| Check | Offline coverage | Forever client |
|---|---|---|
| T01 | Delayed membership, confirmed loss, wrong hash and safe alt partition preservation | NOT RUN |
| T02 | Prefix enum handling, ordinary peer discovery, no-officer convergence of the handshake, concurrent login | NOT RUN |
| T03 | Channel, size, version, shape, stale revision, replay and actor validation | NOT RUN |
| T04 | Direct policy recovery, revision ordering and schema 1 fixture migration. Domain tombstones and larger snapshots remain with the corresponding domain modules | NOT RUN |
| T05 | Verified leader/deputy authority, concurrent edits, demotion and escalation protection | NOT RUN |
| T20/T21 | Native entry point with mock UI, Italian labels and deferred combat notification | NOT RUN |
| T23 | Reproducible archive, extracted file list and PowerShell install/reinstall in a temporary directory | NOT RUN |

The owner confirmed the project and build identifiers. This is a build check and supplies no results for the functional tests above. See the [client checklist](docs/DEVELOPMENT.md#client-verification-checklist-for-the-next-phase). Other acceptance scenarios are outside the 0.1 implementation and are NOT RUN.

The offline run passed 17 Lua scenarios and three packaging tests. In the 100-client simultaneous login simulation, all clients confirmed at least one peer within 65 simulated seconds. The run emitted 100 HELLO and 365 OFFER messages, plus direct exchanges for 1,390 messages in total. The largest local queue observed contained five entries. The PowerShell installer checks passed in a temporary filesystem under Linux. Hosted Actions and native Windows remain pending.
