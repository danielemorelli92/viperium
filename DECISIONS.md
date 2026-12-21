# Viperium — decision log and open issues

Confirmed by owner: name Viperium; Italian UI; GitHub; hash-based membership gate without explicit guild name; no external server; best-effort cleanup after leaving; private local stats without UI until after 1.0; roster-only entries visible to officers; always shared recipe knowledge; class and actual talent build inform upgrade; artisans per profession accept both order types, opt out by unregistering; materials specified by order issuer; personal/public orders, release and cancel, trade/mail recognition; recipe proximity ranking with stale data low, long-lasting wants and ownership check; adaptive/custom dashboard, artisan widget default; no user module toggles; events/groups/competitions in 1.0; Armigero event types limited to dungeon/PvP/progression/social/custom; competition types fishing/gathering/hunting/duel/custom only; market/bank/advanced raid later; future points derived from events, retroactive configuration by leader/deputy, negative recalculation allowed, historic purchase cost fixed; details after 1.0; original implementation informed by other addons, prioritize speed and maintainability.

Proposed defaults to validate in implementation: order expiry 12h/1d/3d default/7d/14d, recipe wants 7/14/30/60/90 days or no expiry; notifications 30-day history; grid layout and weights; optional compensation; announcements minimal in 1.0; privacy of personal orders (no officer access by default); claim tentative/owner confirmation where possible; partial delivery and manual reconciliation. See detailed specification. These defaults can be adjusted without delaying the architecture work.

Open questions / risks:
1. Actual Forever API build and permissions; transport, profession, talent, transaction and competition provenance must be verified in game. No guarantee of full automation.
2. No central server: eventual convergence only, no global atomic claim, no cryptographic proof of historical actor through relay. Private orders may be unavailable until one party comes online. Retain evidence of real deliveries during conflicts.
3. Membership hash is bypassable and guessable; check platform policies, no security promise; ensure no hardcoded guild name or secrets in release. Account alt cleanup must preserve authorized data. Guild identity beyond name to be verified.
4. Bank cache only as fresh as last bank opening, no cross-alt live inventory; decide scope of recipe ownership with owner if needed. Unknown is not proof of absence.
5. Stats weights are heuristic and cannot promise real DPS, role inference or exact upgrades for special effects. Validate fixtures and label estimates. PvE/PvP preference not a mandatory field.
6. Distribution Unlisted and auto-updates not verified; name/slug not reserved. Project license not selected; do not import reference code. If using GPL code later, comply with source/redistribution conditions. No prohibition on redistribution through misleading licensing.
7. Future event retention and currency: do not expose personal order metadata by default; later decide beneficiary aggregation, allowed events, evidence and spending. Keep no balances in v1.0.
8. Exact UI and logo remain preliminary. Validate image format in client.

## Milestone 0.1 implementation

- Pin the TOC to Interface 16001, based on identified Forever exports and the owner's build report for 1.60.1.71139, project 18. Keep sender shape, restrictions and runtime behavior open pending live checks.
- Scope private settings to the account and notice history to each character. Use the Club ID and region with the project ID for guild partitions. Require a confirmed membership change before cleanup and preserve a current partition whose name hash no longer matches.
- Use a reviewed, roster-based rank mapping. The native leader controls mapping and delegation. A single verified deputy may tighten capability cutoffs within the authoritative leader revision. Old-parent edits expire or are ignored after authority changes.
- Allow peers to discover each other without officers. Recover policy from its direct author and require receiver-side verification. Earlier accepted policy can be restored from local storage while its native authority remains valid. Historical relays never grant privilege.
- Use fixed-size messages and native UI in the first alpha. Fragmentation, profile relays, and domain tombstones belong with the larger domain records introduced by their milestones.
- Package only TOC-declared files and identify the installer backup by a project marker. The preliminary logo concept remains outside the runtime package.

## Authorization setup after the first alpha

- The owner approved tracking the expected guild digest directly in the private development source during the alpha. The installer and review ZIP carry that same digest, so players need no setup command. Runtime guild verification still gates shared features.

- Superseding decision for alpha.5 and later. Use the `VIPERIUM_GUILD_HASH` repository secret at GitHub Actions packaging time. The tracked source has an empty placeholder and the review archive contains the expected digest.

- Earlier private alphas assigned temporary leader-equivalent authority to the designated test character. RC.22 replaces it with a local session preview. The actual guild leader can reapply policy revisions that depended on the old exception.

- Default role mapping is automatic when the native roster verifies the leader and exactly six configured ranks. A saved guild policy takes precedence. The leader still selects the deputy explicitly.

## Milestone 0.2 private profile alpha

- Open member details through the directory's visibility gate. Recheck that selection after roster or permission changes.
- Store direct equipment and profession observations under local settings, keyed by authorized guild partition and character GUID. A confirmed departure retires that character's observations. Unreadable slots and skills retain their earlier timestamps. A confirmed empty gear slot replaces a previous item. A same-ID gear link cached while a variant is unresolved retains its original link timestamp.
- Keep native member details in the runtime roster and verify personal observations on a single client before building profile transport. Group manual checks for this increment in one alpha.
- Allow a current guild member to read previously observed profiles from this installation when the other character is still in the verified roster. A locally observed snapshot confirms Viperium use for directory visibility. Keep timestamps per character and avoid inferring any main/alt association.
- Keep one committed talent snapshot per character for the last observed active configuration. Preserve its original timestamp across incomplete reads and character switches. Resolve talent names from client data and display the entry ID if the name is unavailable. Member filter options come from the same visible directory as the result rows.
- Keep a single explicit main/secondary group per guild and saved installation. Link eligible local characters from the current character's profile. A linked secondary can take over as main. Show a link only while both characters are in the verified roster. A confirmed departure prunes that character's link, and a main's departure clears the group.
- Record positive learned recipe observations from the player's open profession pane. Confirm the recipe's native base profession and preserve its original observation date if a later list omits it. The alpha keeps recipe observations and character links in local SavedVariables.
- Use a separate whisper prefix for public profile requests and bounded responses. Give policy traffic priority. Verify every sender against the current roster, stop reads when guild identity becomes unavailable, and permit relay only from the sender's own locally captured data. Received data has a separate cache and does not become relay source data. A profile relationship is informational and never grants policy authority.
- Merge by observation time with direct ownership preferred for equal times. Carry original observation and logout times through relay. Stamp local receipt separately. Page recipe rows in stable profession and recipe order. An omitted recipe or partial observation keeps the last known positive evidence.
- Cache personal containers only. Scan purchased character-bank tabs while the bank is open. Session totals use the monotonic clock. Server play totals replace earlier reports when `TIME_PLAYED_MSG` arrives from the native `/played` command.

## Runtime refactor before the 0.2 client gate

- Keep guild policy and member profiles as separate services scoped to the authorized Core session. Keep observations, profile encoding and fragment handling separate so protocol changes can be tested without profile collection or UI logic.
- Keep schema 2 and the existing policy and profile packet formats. The profile send boundary requires a recipient. Policy application checks the live guild identity even when invoked directly.
- Use the alpha.9 build for the consolidated 0.2 client checks. Keep the existing live acceptance conditions.

## Milestone 0.3 review candidate

- The order issuer confirms claims and emits revisioned snapshots. Simultaneous claims on one revision use server time and character GUID as the tie-breaker among claims known to the issuer at confirmation. Clients keep intents while the issuer is offline and revalidate their revision on receipt.
- Send personal snapshots and intents only by verified whisper. Key saved personal copies and pending intents by character within the guild partition. An officer or an associated alt has the same visibility checks as any other character.
- Permit a pre-delivery release with outstanding materials. Retain the previous material holder and require reconciliation before confirming a new assignment. Terminal orders retain evidence counters and may record applicable material or shipment returns.
- Use the confirmed item bind category to gate standard orders. Unknown or restricted item data requires a later retry. The trade and mail adapters supply contextual observations that expire locally. Explicit participant confirmation updates order quantities in this alpha.
- Recovery uses the issuing character's published snapshots and targeted replies. A client can view its local copies while the issuer is offline. A new or stale copy converges when the issuer returns. The alpha avoids third-party authority on order revisions.

## Milestone 0.3 assisted reconciliation

- Leave transfer decisions to the player. Offer an explicit order action for a recent matching item, direction, participant and optional mail reference. One observed item and direction can be assigned to one order. When evidence is missing or ambiguous, accept an explicit manual quantity as a distinct source.
- Keep a bounded delivery log on the issuing character's copy. Each entry records the action, source, quantity, participant, revision and acceptance time. For an observed operation, a scoped fingerprint provides retry deduplication. Personal visibility remains scoped to the order participants. The log stays on the issuer's installation.
- Extend the order channel with targeted evidence and receipt packets. Keep the existing SavedVariables schema and manual action wire format. Orders without a specific recipe or profession and the evidence flow require the current alpha on both clients.
- Accept positive order eligibility when a registered profession and a matching learned recipe are observed. Treat missing catalog metadata as unknown.

## Milestone 0.4 and consolidated client testing

- The owner asked to defer the remaining live tests to a more advanced version and authorized further implementation. Use 0.5 as the provisional target for one consolidated session. Keep unverified outcomes open.
- Use model 1 for estimates derived from supported Forever item stats, role, primary stat and identified committed talents. Slot rules are deterministic. Unmodeled effects and inferred context lower confidence. Numerical weights await client calibration.
- Recheck local usability against the current client. Require positive weapon or armor evidence for recommendations to other characters. Leave restricted or unreadable requirements unresolved. Prefer the weakest replaced item level when ranking recipients, with relative improvement, confidence and snapshot age following.
- Treat a complete recipe requirement read as explicit metadata. The versioned profile prefix carries the new field. Earlier SavedVariables remain readable and previous unknown observations must be refreshed. Use the same candidate for paired profile tests.
- Collect post-crafting opportunities from the player's own profession pane and known registered output, away from active orders. Aggregate locally by item link, and notify through the center when compatible profiles are available. Fulfillment remains player-initiated.

### Final 0.4 review candidate

- Compare current-character bags by observed capacity. Match regular and specialty bags by family and route reagent bags only to the reagent slot. Keep container details local.
- Report native stat differences for a concrete permanently modified item only when the corresponding native stats are readable. Preserve the original item identity and context when querying its base. Display temporary enhancements, native ranks and changes in observed set membership. Set and triggered effect contributions remain unweighted until Forever supplies usable evidence.
- Retain a bounded craft result while its item data loads and recheck active assignments after the data arrives. Keep the shared scoring model behind the profile, Overview, catalog and crafting entry points.


## Milestone 0.5 recipe exchange review candidate

- Key requests and offers by verified character and taught recipe spell. Prefer structured learning information and corroborate the exact spell and base profession with the native profession API. Mark other item or requirement data as unknown when the API cannot establish it.
- Require a complete personal-bank observation before publishing a request. Show its date and flag cached observations after 24 hours. A verified equivalent in either container blocks publication. Leave the missing-bank override disabled.
- Prefer valid explicit requests. Compare known profession skill by a 15-point band and use distance and a stable GUID tie-break. Mark profession observations older than seven days as stale. Indicate when the recipient's learning status or another requirement still needs checking.
- Publish specific player-selected offers for seven days. Withdraw an offer after a complete bag scan with no transferable copy of the published item. Acquisition notifications start disabled per character. Enabling them permits one recipe hint to a verified member with a matching active request. The hint uses a whisper and expires after five minutes.
- Keep author revisions and terminal records in schema 2. Bound the journal to 128 distinct wish or offer keys per author. Derive expiry from server time. Recover snapshots directly from the author, and exclude stale, duplicate or third-party revisions.


## 2.4 personal recipe exchange

- Start with missing physical recipes from the selected local profession. Require an explicit unlearned result for a checklist entry. Use the taught spell to group equivalent items and to close a wish when the player learns or acquires a copy.
- Create wishes from checklist entries for 14 days by default. Keep the previous expiry choices in the recipe details and preserve existing wishes, including records from older clients. Keep the existing bank verification and explicit seven-day offers from bags. Mark a known bound-on-acquisition recipe as personal acquisition.
- Announce possession locally to the holder when either a request or a transferable copy arrives. Keep the sender name and exact recipe in the notice and link to the request. Store the request revision per character and guild to deduplicate across logins. A recent complete bank observation can match a request and the holder moves the copy to bags before offering it.

## Milestone 0.6 calendar review candidate

- Parse and display calendar dates in UTC. Use the native server epoch for deadlines and reminders. Generate up to eight distinct weekly occurrences at the same UTC time. An edit or cancellation applies to the selected occurrence.
- Reuse the existing event creation, ownership and moderation capabilities. Recheck peer authority against the current native roster. A co-organizer with event management permission can manage one event. The owner or a moderator chooses the co-organizer. Reserve the raid and competition kinds until playable Forever raid content and linked competitions are available. Reject explicit restricted activity labels in ordinary event text.
- Treat chosen role quotas as seat maxima. Zero leaves a role unrestricted within overall capacity. Order seat candidates by organizer priority, signup time and stable character GUID. A manual seat decision refers to the member's current signup revision. Record enrollments and availability without inferring attendance.
- Derive event expiry from server time. Keep concluded and cancelled events for 14 days. Replay a snapshot directly from its author, and preserve terminal cancellation when a nonterminal revision arrives later. Use revision, server time and author GUID to resolve concurrent nonterminal edits. A receiver needs a direct owner snapshot to establish a new event.
- Allow withdrawal after signup closes while the event is active. Notify enrolled characters with the closest reached reminder window on login and deduplicate per character, guild, occurrence and start time. Defaults use the existing notification center and popup behavior, with a calendar-specific mode selector in the calendar.
- Invoke `C_PartyInfo.InviteUnit` only from the organizer's explicit action for a confirmed, verified member outside combat and within ordinary party limits. The native client controls delivery and acceptance.


### Final 0.6 review candidate

- Default to debug for the current private deployments. Use one codebase, version and archive per build. Select production at packaging time to exclude the logger and its SavedVariables declaration.
- Preserve the native error handler and export an allowlisted record of time, category, source module and line, and selected addon stack locations. Discard original error strings, function arguments and message payloads. Keep all logging local and bounded.
- Require the event revision shown by an open edit form to remain current at submission. An organizer can reopen the form with the current event after a concurrent edit.


## Milestone 0.7 groups review candidate

- Any verified member can post or apply. Only the owner manages applications, and the existing public moderation capability allows withdrawal of a public listing. Apply automatic approval in the owner's online session. Invite actions always require an explicit click and a qualifying native party state.
- Use the proposed spontaneous and asynchronous durations. Start can be immediate or specified in UTC. The alpha uses ordinary party capacity and keeps raid listings unavailable pending positive Forever evidence. Cache active help requests across offline sessions and recover record evidence directly from its issuing member while available.
- Rank level-compatible listings using the current character's observed profile role, active selections in the native quest log, and an explicitly attached assistance zone. Share at most three selected quest IDs and an optional one-time map selection. No member location feeds the board.
- Complete help only after positive evidence for every associated quest. Accept the local turn-in event or a native completion transition following a verified own active and incomplete quest. Keep explicit manual closure available for other help.


### Final 0.7 review candidate

- Recheck readable native party size at each approval. An accepted member observed in the party consumes the native spot. Suppress a duplicate invite for the same native member. Telemetry updates keep an existing edit form valid while its editable content is unchanged.
- Preserve direct applications across temporarily incompatible roles and levels. Current listing eligibility controls approval, reservations and invites. Derive terminal display from the first verified closing action by server time, with moderation taking precedence on equal timestamps.


## Milestone 0.8 competition review candidate

- Create scheduled competitions as Cavaliere or above. Use up to four configured scoring rules, individual or two to four teams, localized instructions and an optional manual prize. Match teams on enrollment and allow switching before the start. The same definition appears in the calendar and can seed a new competition through duplication.
- Require a covered zone and event interval for positive scores. Support fishing, gathering, hunting, duel and custom modes. Use assisted scoring for fishing, gathering, custom actions and duel winners. Record one round-robin result per duel pair and suggest a remaining opponent from the current roster. Accept a native hunt only for an explicit own credited kill, the configured creature ID and zone. If the client restricts or omits that payload, use the assisted route.
- Allow an organizer or authorized moderator to submit a score or a reasoned signed correction before finalization. Only the organizer seals the result. A shared win is the default for an unresolved tie. An explicit tie selection requires an actual tie and a reason. Keep confirmed outcomes after the 14-day active journal retention period.
- Use a dedicated prefix and verified sender. Hidden scores and corrections stay with the organizer. Keep scoring operations in local SavedVariables during a disconnection and retry them before sealing. Local hints never add score.


### Final 0.8 review candidate

- Scope pending score submissions and receipts to their original character. Retry even after finalization to recover lost positive receipts or learn that an uncommitted operation was excluded. Organizer receipt outcomes leave the final ledger unchanged. Keep legacy pending rows whose author cannot be proven without resending them.
- Expose retained finalized outcomes in **Storico gare** after the active journal expires. Store title and visibility with the outcome. A hidden archive remains scoped to the organizer, including when a different character opens the same SavedVariables file.

## Corrective alpha before 0.9

- Use Italian civil time by default in scheduling forms, lists and day boundaries. Display dates and times without a time zone label. Keep UTC epochs in storage and on the wire. Recurring occurrences keep the same local hour. New ambiguous inputs use the first occurrence of the time, edits retain the existing offset, and nonexistent inputs are rejected. If a recurrence lands in the spring clock gap, move that occurrence forward by one hour.
- Ordinary roster events mark verification due and reuse the previous snapshot until the next read. Check current identity and roster authority before privileged operations. If the native character and club still match, a failed read keeps the last view available for up to eight seconds while network traffic and privileged actions pause. Confirmed membership changes invalidate that view immediately. Reuse identical indexes to avoid invalidating displayed catalogs.
- Limit the private test leader override to debug deployments. Production accepts the native leader and explicitly delegated policy. The native leader may need to reapply policy saved by the debug-only authority.
- Feature publications are scoped by guild, character and module. Pace feature traffic centrally and rotate access to the send slot. Retain bounded authored publications across reload and retry failures with backoff. A platform send result signifies transport acceptance. Application receipts remain specific to the flows that define them.
- Negotiate compact profile pages over the existing whisper transport. Reuse the profession name and common observation timestamp within each page, and omit empty output fields. Fall back to the legacy request when a peer does not respond. Profile invalidations contain a fixed marker and never carry the profile itself.
- Allow a listing to close recruitment before its planned departure and label the two times separately. Validate the actual calendar types and prevent custom titles from presenting restricted activities as ordinary events.
- Allow 30 seconds after a competition ends for result reconciliation. Once sealed, late submissions can receive exclusion receipts. New archive entries distinguish enrollment from attendance supported by an accepted result. On-demand public archive recovery uses the original organizer and limits each reply to four outcomes.

## 0.8.0-alpha.4 order and live-check behavior

- Use the default 21-day order deadline and a ten-second per-character creation interval. Remind the issuer at weeks one and two, three days before expiry and when the order expires. Closed orders leave the general board. Completed orders remain visible to participants for one day, with the local issuer's evidence preserved when the archived summary replaces the active record.
- A public claim contains the order identity, revision and server timestamp. The authenticated sender identifies the claimant. Use timestamp and then GUID to rank candidates. Other clients can display a provisional claim even while the issuer is offline. The issuer verifies eligibility and acknowledges automatically after a short reconciliation window. Private claims remain whispers.
- A confirmed reservation lasts 24 hours when no material custody, recorded shipment or receipt remains. A last-day reservation can finish its full 24 hours. Capture the effective deadline in the snapshot. Pre-deadline shipments can arrive late and remain eligible for reconciliation. The original issuer still authors shared order revisions.
- Allow Signore and Vicario to moderate public orders while retaining the existing delegated moderation capability. Preserve the separate guild-policy delegation contract and private order visibility.
- Prepare the recipient, reference and body only when the native compose form is empty. The player supplies attachments and presses Send. A bounded candidate snapshot of a native send attempt joins a subsequent success signal. The observer never treats a draft or failure as a transfer. Unreferenced outgoing mail requires a unique association.
- The debug deployment provides a one-button capture session. Read-only probes report availability, domain signals report confirmed addon state changes, and native event markers report observations. Count only known codes and log elapsed times and sampled ticker duration without raw event arguments. The production packager removes the capture and logger modules from the same source tree.

## 0.8.0-alpha.5 coordinated live checks

- The button runs isolated model fixtures in small steps and measures real client capabilities and events separately. The export labels local checks, debug transport and applied feature updates.
- Only a character with an active debug capture advertises the test protocol. Verified guild senders complete pairwise requests and responses before three participants select fixed roles. Use the same feature send budget for test and gameplay traffic.
- The author writes a synthetic fixture only to the cache peer. The verifier requests the copy after observing the author offline through the roster, checks all fragments and acknowledges the result. The debug transport does not pass its fixture to any guild data service. Production third-peer recovery remains a separate deliverable.

## 0.9.0-alpha.1 overview, notices and guild announcements

- Render the adaptive card order when entering the overview. Refresh counts while it is open and process recipe listings in small roster batches. Automatic layout gives compatible orders priority. Manual layout keeps selected cards, widths, pinning and drag order in local settings, with an independent optional profile per character.
- Retain up to 20 recent notifications per character for up to 30 days, grouping duplicates within the existing cooldown. Leave access and transport status available in diagnostics. Preserve the legacy delivery preference as a fallback and allow category overrides. Revalidate record links against the current guild and expiry.
- Use the existing record codec and paced outbox infrastructure for announcements on a dedicated prefix. Owners edit or withdraw their own records. Authorized moderators can hide another owner's announcement. Retain the withdrawal marker until the original expiry so older packets cannot restore a withdrawn announcement.
- Record only stable event identifiers, beneficiaries, timestamps, verified origin and minimal metadata. A completed help request identifies the requester. It does not infer a helper. Keep personal order and hidden competition events in character partitions. Score correction events are derived when the full finalized ledger is locally available. No balances or points are calculated.

## 0.9.0-alpha.2 acceptance candidate

- Checkpoint the last verified session per character and guild. For a known absence of at least 90 seconds, classify a dated update as offline when its original time falls strictly between the last checkpoint and the new session start. Reconcile retained relevant records and later direct responses. The inbox displays recoverable unread updates. Incomplete evidence leaves the update in its ordinary category.
- Backfill retained finalizations in bounded per-character passes. Preserve stable identifiers and old private partitions. A late authorized group moderation that voids a completion adds a linked reversal and preserves the original event. Sources already pruned or missing verifiable result visibility remain unavailable for backfill.
- Request at most four public previews from one confirmed online peer per search. Serve snapshots only from ordinary stores on the receiver-authenticated whisper channel. Pace traffic using the shared send budget. Retry a partial exchange once. Preserve original timestamps and show the reported author and verified forwarding member. Peers cannot transfer author authority through the addon message channel.
- Keep previews in transient per-guild memory and outside every authoritative store. Direct records take precedence. Scope the projection to public announcements, calendar entries, public crafting orders, group listings, recipe listings, and public competitions and their results. Personal orders, hidden competitions, hidden archives, profiles and finalized participant ledgers have separate privacy or transfer rules. A forwarded terminal record only suppresses its preview.

## 1.0 release candidate native checks

- Start context checks only during an active debug capture. Use the same mailbox, bank and trade readers as regular operation where they apply. Sample native API availability, data readiness and outcome signals separately. Persist a bounded set of status codes in the report. Leave auction requests and transactions to the native UI.
- Test the already approved draft preparation through its explicit Viperium button. Observe subsequent player actions through native events. Keep evidence of the automatic checks separate from the staged records and order updates that arise during normal use.

## 1.0 pre-acceptance stabilization

- Authorized public-order moderators can extend an open order, change its delivery method before shipment or receipt, and cancel it. The issuer validates and applies edits. The officer board retains access to public orders that are still in active storage after closing.
- Serve up to 16 recent audit entries from the issuer in a targeted request pinned to the current revision. Export only events recorded while the order was public. The issuer keeps its full bounded local journals, including legacy history and private operations.
- Shared-quest matching starts when a character selects up to three verified active quest IDs for a 30-minute session. The scoped record contains only these IDs and its time. It uses the group transport, expires after five minutes without refresh and is kept in session memory.
- Alternate durable publications and transient replies on each record transport while using the central rate limit. Treat offline-target durable work as waiting. Slice catalog collection and sorting while the panel is visible, and schedule crafted-recipient comparisons in batches of four profiles.

## 1.0 RC.3 native evidence and recipe upgrades

- Correlate item identity, stack quantity, slot clearing and a localized personal loot message inside the observed activity window. Gathering also requires a recent allowlisted player cast and a single readable loot source of the corresponding type. Keep ambiguous and unavailable observations in the assisted workflow.
- Prepare attachments only from the explicit order draft action. Verify a fresh unbound bag-slot plan and an empty cursor. Validate each resulting slot and stop on a mismatch. The native Send action remains with the player.
- Reuse ordinary delivery intents for a unique confirmed prepared shipment, a uniquely identified pickup with a recorded shipment, or a full matching trade with both sides accepted. Preserve explicit association for ambiguous or partial trades and incomplete evidence.
- Publish a paced notice after a learning event is corroborated by the owned profession scan and a registered artisan has verified output metadata. Recipients locally compare the output and deduplicate positive notices. Existing verified profiles govern placing the order.
- Negotiate observed specialization fields separately from legacy profile formats. Resolve only positive supported profession specialization evidence. Combat scoring remains an estimate until the existing weights are calibrated.

## 1.0 RC.4 equipment pacing

- Batch equipment slot events on the existing half-second ticker. Save readable observations immediately and invalidate upgrade calculations when the observed item, variant or link readiness changes. Retry incomplete combat reads once combat ends.
- After two seconds of stable observations, allow a gear-only profile invalidation outside combat and at least five minutes after the last invalidation covering a gear change. Reuse an ordinary profile invalidation if it is already due. Full profile replies remain available on demand.
- Run private bag scans outside combat with a two-second minimum interval. Keep bank scan scheduling independent.

## 1.0 RC.5 fishing and focused diagnostics

- Observe positively classified fishing slots at the documented native `LOOT_READY` event. Reuse an early snapshot when the normal loot window opens. Keep the existing personal-receipt, slot-clear, competition and duplicate checks. Where the client never provides a readable snapshot, use assisted scoring.
- Run synthetic model fixtures in the development suite. The regular debug capture observes game events and surface outcomes. Start the dedicated multiplayer rehearsal explicitly to avoid synthetic traffic during a normal capture.

## 1.0 RC.7 fishing rule editor

- Configure fishing rules through a named loot picker with explicit points. Batch entry replaces the selected rules only after validation. Both paths use the existing item ID and points model.
- Start with a curated set of Forever fishing drops for Orgrimmar and Mulgore. Prioritize verified local catches by map and label general suggestions. Resolve names in the client and accept item links for entries outside the catalogue.
- Keep a bounded private collection of observed item IDs by zone. Use the existing personal-receipt correlation and store no player identifiers, quantities or timestamps in the collection.

## 1.0 RC.8 gathering and scheduled notices

- Reuse the loot editor for fishing and gathering. Keep their draft rules and observed item catalogues independent while preserving the original fishing data.
- Recognize documented Forever resource nodes from a single readable loot source. Use a recent matching player cast for other sources and continue to require a matching slot removal and personal receipt. Uncertain origins remain eligible for assisted verification.
- Emit an enrolled player's start or end notice on the existing maintenance cadence when within sixty seconds of the scheduled boundary. Deduplicate per character, guild, event and boundary across reload. Apply the registered calendar and competition notice preferences. A competition result remains a separate notification.

## 1.0 RC.9 enemy drops in gathering

- Keep the gathering category and add an optional source in its existing editor. The organizer chooses item IDs and points per unit. A selected item can score from a verified creature source inside the event scope.
- Require one readable creature source and matching amount per awarded slot, a slot-clear event and unambiguous personal loot confirmation. Route loot with compatible skinning evidence through the existing gathering path. Keep multi-source results in the assisted workflow.
- Encode the opt-in only on new competitions that enable it. Older clients cannot join those competitions and continue to exchange the previous format for other competitions. Validate the new ledger source at receipt and preserve its distinction in the audit.

## 1.0 RC.10 personal competition points

- Notify the beneficiary of each accepted positive result or correction using the shared ledger. Personal notice preferences inherit the competition setting until explicitly changed. Keep rapid popups in the existing bounded queue and recent notices in the notification center.
- Use the accepted public ledger to deliver public score notices. Hidden competitions send only the recipient's gain, timestamp and event and entry identifiers using the paced durable whisper outbox. Retain recipient-scoped deduplication through reload and keep the hidden standings scoped to the organizer.

## 1.0 RC.17 multi-stage tournaments

- The organizer sets inclusive Italian civil dates. A stage belongs to the day it starts. Add individual totals across selected stages, with shared first place at equal totals. Linked team competitions contribute each character's own accepted results.
- Permit previously played stages with organizer-entered totals. Link public competitions only. Preserve confirmed scores and stage metadata independently of the live competition ledger, and recover missed public totals from the original competition organizer. Unconfirmed linked stages now follow their competition: see "Linked tournament stages follow their competition".


## RC.22 guild activity signals

Use a lightweight guild board for opt-in quest matching, single-quest help, dungeon interest and PvP. Keep manual coordination in chat and in the native client. Schedule future activities for up to seven days ahead and display the start on both the board and Overview. The owner supplied Forever's battleground entry levels and brackets, including the 51–60 Alterac Valley exception. A generic battleground signal may match through Alterac even when the ordinary brackets differ.

## Notification priority tiers (S11)

- Register every notice key once with its preference category and tier. High: personal orders, own order updates and deadlines, wanted recipe available, event reminders and changes, announcements. Prefix and access errors moved to low on 2026-12-21 (see "Owner review: events, signals and competitions"). Medium: compatible public orders, held recipe requested, item ready for an order, recipe upgrades, group and assistance signals, new competitions, personal competition points. Low: crafted item opportunities, found recipes, new events, competition results, shared quests and a single failed send. Unknown keys are low and never stored.
- Without an explicit choice a category follows the tier: high popup and center, medium small toast and center, low center only. Shared quests have their own category, disabled by default. An explicit popup choice shows high keys as popups and other keys as small toasts. Context flags from producers (offline recap, expired order, calendar mode, item crafted by the player) still keep a notice in the center.
- Migrate saved preferences once (version 2): keep explicit category choices, copy an explicit group choice to shared quests, turn the legacy global "center" or "off" mode into explicit category choices and treat the legacy "popup" value as the default. Newer versions are left untouched.
- Keep 30 days of private per-character history with a hard bound of 500 entries. Do not repeat an unchanged opportunity (same key, scope and guild) still in the history. A high popup is not replaced by a lower toast. Combat-deferred popups are dropped when read or no longer visible.

## Order revival and shipment notice

- The issuer can extend an expired order that is neither cancelled nor completed. The new deadline is server time plus the chosen duration, as for any extension, and is always later than the effective reservation deadline, so the order is open again. A lapsed reservation without custody, shipment or receipt is then released by the existing 24-hour rule. Moderators can still extend only open public orders. Revival counts towards the 16 active orders. The snapshot format is unchanged.
- A postal order is completed when its full quantity is dispatched; pickup is not verified. When an applied shipment completes the order, the issuer's client records a local marker and notifies the requester once. The marker is not published. Archiving after 30 days accepts such an order with an uncollected shipment, while the material balance must still be settled.
- A personal order is assigned only after the target artisan's own claim, which the issuer confirms immediately. No other path assigns it.
## Events workstream review

- Calendar reminders reach every enrolled response except unavailable ("N"), including uncertain and reserve. Members who never answered receive nothing. The owner confirmed this behavior.
- A response keeps its original signup time on the wire (`at`) while the member stays signed up with any status other than unavailable. Role and status changes therefore keep the seat order, and a role change after the signup deadline keeps a seated member eligible. After the deadline only role changes and withdrawals are possible, and a new signup after it remains ineligible. Withdrawing and signing up again starts a new signup time. Receivers still accept a later signup time in a revision, because a peer that missed a withdrawal and a new signup must apply it; such a member is ordered by that later time.
- Each client derives seat changes from its own lineup. Gaining a seat (from the waiting list or a promoted reserve) and moving from a seat back to the waiting list notify the member through the calendar notice preference. Lineups computed within 60 seconds of the member's own new revision only set the baseline, so a fresh signup that meets earlier signups does not raise a false notice. No new message is sent.
- Competition cancellation is final. A seal never clears a cancellation. A valid cancellation always predates the seal because it must be issued before the event ends, so a client that sealed first accepts the later cancellation, removes the stored outcome and records linked `competitionAttendanceVoided` and `competitionWinVoided` finalizations. An archive reply is refused for a competition held locally as cancelled.
- Hunting credits a killing blow from the player's own pet or guardian (combat log affiliation mine with pet or guardian type, or the current `UnitGUID("pet")`). `PARTY_KILL` is not reported for pet killing blows, so a companion damage event with a non-negative overkill must be followed by the creature's `UNIT_DIED` within three seconds. The creature GUID still deduplicates the credit.
- The guild plays Horde only. The dungeon and quest generators keep the reviewed JSON intact and omit, behind the `HORDE_ONLY` switch, every quest marked Alliance or limited to Alliance races (1, 3, 4, 7 and 33), plus quests that require one of them. References to omitted quests are removed from alternative and exclusion lists. Forever race 33 is the Alliance High Order Skyborne and 34 the Horde Windshaper Skyborne, so quests open to 34 stay. The zone quest snapshot already contains only Horde-startable quests.
- The automatic overview weights follow S11 (action 30, frequency 25, recent 20, relevance 15, urgency 10). The previous 30/20/20/15/15 values came with the imported initial history and had no recorded decision. A registered artisan always sees the available orders card in automatic mode, with an empty-state label at zero, until the card's visibility is chosen or the manual layout is used.
## Competition departures and organizer edits

- The owner left the missing competition features to our judgement. A participant leaves with a departure packet (`Q|owner|id|member|at|revision`) whose revision follows the member's enrolment. Before the start it is a withdrawal and a later enrolment with a higher revision restores the member. From the start it is final: entries already accepted stay in the ledger, the organizer accepts no new ones, the member has no individual standing and is left out of the stored outcome, while a team keeps the points the member earned for it. The organizer cannot override this yet. Receivers accept a departure only from the member or as the organizer's relay; the departure tombstone refuses older enrolments and the organizer and the member resend it on recovery until the seal.
- Only the organizer edits. A revision snapshot (`V`) carries the editable fields, a revision number and the edit time; the highest revision wins. Before the start every editable field may change within creation validation; from the start only the description and the prize. Kind, teams, level range and creation time never change. Receivers refuse a structural or title change at or after the new start, after the stored start when no revision was missed, or once a non-correction entry exists, and any revision issued after a cancellation or a seal. Enrolled members receive `noticeCompetitionChanged` (competitions, high) for schedule, zone, drop option or rule changes. Recovery sends the current event followed by its revision.
- Only the organizer edits. A revision snapshot (`V`) carries the editable fields, a revision number and the edit time; the highest revision wins. Before the start every editable field may change within creation validation; from the start only the description and the prize. Kind and creation time never change. Teams and level range became editable before the start (owner, Q6): see below. Receivers refuse a structural or title change at or after the new start, after the stored start when no revision was missed, or once a non-correction entry exists, and any revision issued after a cancellation or a seal. Enrolled members receive `noticeCompetitionChanged` (competitions, high) for schedule, zone, drop option or rule changes. Recovery sends the current event followed by its revision.
- Deployed 2.14 clients drop the unknown `V` and `Q` packets. They keep the event as first received (a client that first learns the event later receives the current fields) and keep a departed member until the organizer's sealed roster replaces theirs, so their standings can differ before the seal while the stored outcome converges. They can still create, join, score and finalize with new clients.
- Teams and level range before the start (Q6): the `V` snapshot appends teams, minimum and maximum level (17 fields; no client with the earlier 14-field `V` was distributed). The organizer's client refuses (`competitionEnrolmentKept`) an edit that would leave an enrolled member with an invalid team (fewer teams than their team number, or a switch between individual and team play) or that excludes an enrolled member whose roster level was inside the previous range; members are not moved or removed automatically, so the organizer asks them to change team or withdraw first. Receivers apply a valid revision without this check because their roster and enrolments may lag. Enrolled members are notified of these changes like schedule changes.
## Calendar recurrence patterns

- A new series repeats daily, weekly (default), every two weeks or monthly, up to 8 occurrences, and must stay within the 180-day horizon (a monthly series reaches about six occurrences). Each occurrence remains an ordinary event with its own id; the existing series id groups them and nothing new travels.
- Monthly repeats the same weekday of the month, not the same day of the month. Guild evenings are planned by weekday, and a day-of-month rule would move the evening across the week and needs a policy for the 29th to 31st. A start on days 1–28 keeps its ordinal (first to fourth); a start from the 29th is always the last such weekday and repeats as "last". The fourth weekday stays the fourth even in months with five.
- Every occurrence keeps the Rome civil start time across clock changes. A time in the spring gap moves forward one hour; an ambiguous autumn time follows the offset of the first occurrence. The signup deadline keeps its civil lead before each occurrence's own start and never passes it.
- Creation stays all or nothing and counts every occurrence against the per-owner and total event limits.
- Edits apply to one occurrence. The organizer, assistant or a moderator can cancel one occurrence or this and the following ones; the latter cancels every later active occurrence of the series the character may manage, all or nothing, as ordinary cancellation snapshots.
- Changes to answered events (any status except unavailable) made while the character was offline are not notifications (owner, Q8). They are listed in a box on the calendar page ("Mentre eri offline…"), in start order with cancelled events marked, in place of the agenda. Opening an event from the box removes that entry; "Chiudi" removes them all. The list is private per character and guild, kept in the local settings across reloads (at most 64 events), never sent, and does not depend on the calendar notice mode. Changes received while online keep one `noticeCalendarChanged` each. The former `noticeCalendarRecap` key is removed and stored entries with it are no longer shown.

## Event-driven guild presence

- The owner asked for presence announced at login and answered by peers, with departures taken from the native roster and no client traffic while nobody logs in. Replace the 120 s HELLO cycle and the per-client 120 s release presence with one tagged HELLO per session, one jittered WELCOME whisper per peer (or one shared guild beacon during a login wave), and local roster-based departure. Keep no periodic fallback: any accepted packet repairs a missed presence and the manual search re-announces. Accept that a member who disables the addon while staying online remains listed until the character logs out.
- The 2.14 handshake and the nonce tag that marked the new HELLO were removed in 3.0.0 (see "No legacy clients").
- Only the native leader broadcasts release presence, once per session and when it sees an older release in a packet envelope. Superseded by "Addon administrator": the administrator now sends it.
- Live checks pending in Forever: roster presence events on logout and login, whisper and guild throttle under a login wave, and `OnlineMobile` for characters using the companion app.
## Addon administrator

- The owner decided that all permissions are managed by Muzio, the addon administrator with special powers, and that the guild leader is not the reference (Q9, Q10). Diagnostics are for Muzio only (Q11). The hardcoded name is acceptable (Q12) and distributed builds always embed the guild digest (Q8).
- The administrator is the exact character name in `Base.lua` (`Muzio Visconti`), resolved in the verified native roster. Alts hold no power. `VIPERIUM_ADMINISTRATOR` lets the packager build for another administrator; a new administrator means a new build. If the administrator is absent from the roster the policy in force stays and nobody changes it.
- Replace the native leader and delegated deputy authority with administrator records. The administrator may widen as well as narrow capabilities, up to Novizio; the capability list stays closed and diagnostics and configuration cannot be granted. Signore and Vicario keep their rank capabilities from S12. The delegate command is removed.
- Leader and deputy records are gone: the administrator's record is the only policy authority and the defaults apply until it exists (see "No legacy clients").
- The release floor becomes a revisioned administrator record: the latest decision wins and can lower the floor, because the owner disliked an irreversible floor. The compiled floor remains a lower bound. A suspended client cannot hear a later rollback and needs an upgrade.
- Only the administrator sees the administration page and its navigation entry; a debug role preview hides it too (owner, 2026-12-21). Members see their role in Overview and Diagnostics.
- Muzio is not the native guild leader (owner). Open: whether blocked clients should keep a minimal listener to accept a rollback.
## Service orders and artisan incompatibility (S4, S5)

- Forever's 1.60.1 export has no legacy Craft frame. Enchanting uses the Professions frame and `C_TradeSkillUI`, so the existing recipe scan already sees enchants. The local reader marks `recipeType == Enchant` as `output.enchant`. The profile wire format is unchanged, so remote clients treat a readable schematic without an output item as a service. [Research note](docs/research/professions/method/enchanting-services-71139.md).
- A service order stores `service = true`, item 0 and method 1 (trade). It cannot change method, mail evidence is refused, and shipment never completes it. The artisan may record "servizio eseguito", but only the requester's confirmation (manual, or one click on trade evidence) completes it. Materials work as in item orders.
- Trade evidence is a staged enchantment in slot 7 ("Will not be traded") from the order partner, followed by a completed trade. The add-on only offers it as a suggestion and never casts or accepts anything. The text of the enchantment is shown but not matched against the recipe, because its form is unverified in the client.
- Wire: a service snapshot carries item 0, which no item order uses, with recipe set, trade method and no variant. Every registered artisan whose profile shows the service recipe is offered services; there is no capability announcement.
- Incompatibility: a recipe is never forgotten without its profession in Classic-era rules, so only a retired profession (`Profile.retireReplacedProfessions`) that is absent from the current list counts as evidence. The artisan gets `noticeArtisanIncompatible` once per lost profession that backs a registration or an open order. Every client derives the "Incompatibile" flag for open orders from the artisan's shared profile, without new traffic. Registrations and assignments are not changed automatically.

## No legacy clients (3.0.0)

- The owner confirmed that no 2.14.x or earlier client is distributed in the guild. The compatibility layers added for mixed 2.14/2.15 operation are removed, and the release becomes 3.0.0 with minimum 3.0.0 because RELEASE.md requires a new major for an incompatible application protocol. The release envelope already refuses other majors, so the inner presence format keeps protocol digit 1.
- Presence uses only `H` (HELLO), `B` (beacon) and `P` (policy) on the guild channel and `W` (WELCOME) on whispers. The OFFER, REQUEST, DATA and ACK handshake, the `7a9c` nonce tag and the 2.14 `Sync` fixture are gone.
- Policy records are administrator records (`A`) only. Leader (`M`) and deputy (`V`) records are no longer parsed, and stored ones from the owner's 2.x development installs are dropped when SavedVariables load: the defaults apply until Muzio publishes, and his first record starts from the automatic mapping. Muzio is not the guild leader, so the `V1` floor bridge and `V1` parsing are removed, and a stored floor without an administrator revision is discarded.
- Competition revision (`V`) and departure (`Q`) packets are ordinary packets; the 2.14 wire fixture is removed.
- Service orders drop the `V|s` capability and the stored per-artisan support table; item 0 marks a service.
- Kept on purpose: the calendar's tolerance for a later signup time (needed after missed revisions), the profile codec's skip of unknown weapon skill lines (forward robustness), the release envelope, the minimum floor and the version comparison. Older compatibility paths from before 2.0 (compact profile negotiation fallback, legacy profile encoding) are outside this change.
- Wire compatibility: a service snapshot carries a 22nd field `s` and item 0. 2.14.x clients accept only 20 or 21 fields with an item of at least 1, so they drop it. Artisans running a client that supports services send `V|s` (ignored by earlier clients) with their registration and HELLO answer. Services are offered only to artisans seen sending it, because an earlier client would never see the order.
- Services apply to Enchanting (skill line 333) only (owner, Q12). A schematic without an output item in any other profession (Basic Campfire places a world object) can be neither ordered nor offered, and a service snapshot for another profession is refused at receipt. The research note records the no-output recipes found.
- Incompatibility: a recipe is never forgotten without its profession in Classic-era rules, so only a retired profession (`Profile.retireReplacedProfessions`) that is absent from the current list counts as evidence. The artisan gets `noticeArtisanIncompatible` once per lost profession that backs a registration or an open order. Every client derives the "Incompatibile" flag for open orders from the artisan's shared profile, without new traffic.
- Owner decision (Q11): losing a profession also ends the artisan's registration for it. On that evidence the artisan's client withdraws the registration (an ordinary `R` packet) and sends the ordinary release intent for every open order it holds in that profession; the issuer applies and publishes it, so a public order returns to the board and a personal order returns open to its target. Delivered materials stay recorded with the former artisan, and the issuer still records their return as for any release. An order with a recorded shipment or receipt cannot be released and keeps the flag; the issuer may cancel it. The one-time notice says that the registration was removed and the orders released.

## Owner review: events, signals and competitions (2026-12-21)

- Technical faults (rejected prefix, suspended shared-data access, failed addon send) are not player notifications (owner): they are recorded in a per-character technical log (`ViperiumDB.local.technicalLog`, 50 rows, 30 days, a repeat within five minutes raises the count) listed on the Diagnostics page. The "Avvisi tecnici" notice category is gone; stored `noticeChat`, `noticeAccess` and `noticeSend` entries are dropped from history on load.
- Calendar role quotas are reserved seats (option b). Before and at the signup deadline a seat reserved for a role is held for it: a member of another role is seated only if enough seats remain for every unfilled reservation, while the reserved role may also use free seats. Once the server time passes `event.cutoff`, unfilled reserved seats go to the remaining queue in order (promoted members first, then signup time); seats taken under a reservation stay. A quota of 0 reserves nothing; events without quotas keep plain queue order. New and edited events cannot reserve more seats than their capacity (`calendarQuotaTooMany`); stored events are not rejected.
- Every client derives the lineup from the same data and its own server time. Clients evaluating it a few seconds apart around the deadline may briefly disagree on the seats freed by it; they converge within the 10-second calendar maintenance cycle, which also raises the seat-change notices. No message is sent.
- Queue time: a member who moves from uncertain (U) to confirmed (C) or reserve (R) gets the time of that answer as signup time (owner: immediate confirmations have priority). Role changes, switches between C and R and going back to U keep the first signup time, as decided in the events workstream review. The rule is applied by the sender; receivers already accept a later time.
- Group signals: besides the author, the addon administrator and the roles Signore and Vicario (role 1 or 2 in the policy in force, the native leader included) can withdraw any signal. The moderator sends `M|owner|id|at` on the guild channel; receivers check the authority against the verified roster, close the signal and store `moderator` and `moderatedAt` with it. A moderation for a signal not yet seen is kept (at most 64, eight days) and applied when the signal arrives. The author's client republishes the closure as an ordinary closed snapshot, and the moderator resends the moderation on recovery. Capitano keeps no signal moderation.
- Competitions: the addon administrator may seal a public competition from the end plus the reconciliation window, whether the organizer left the roster or simply never sealed. He must hold the ledger without gaps (`competitionLedgerIncomplete` otherwise). Receivers accept his seal without the organizer in the roster, store who sealed it (`seal.actor`) and accept the roster and ledger he relays after sealing; he resends them on recovery. Ended competitions whose organizer left stay listed so the seal and its outcome are visible. Hidden competitions cannot be sealed by the administrator because only the organizer holds their scores. The first seal a client accepts wins, so a truly simultaneous organizer and administrator seal could diverge; the window makes this unlikely. Cancellation stays final, also for a competition whose organizer left.
- Battleground Honor competitions are in scope (owner, 2026-12-21: "sono eventi che vogliamo organizzare di gilda"), replacing the earlier out-of-scope decision. They are a sixth competition kind, `battleground`, with the same enrolment, teams, level range, hidden scores, sealing, administrator seal, archive and tournament links as the other kinds. Attribution rules ([research](docs/research/guild/competitions/battleground-honor.md)):
  - Each participant's own client scores only what it observes for itself; nobody scores another member's Honor. The organizer accepts the entries as for fishing or hunting (`N` submissions, source "Rilevata").
  - A competition covers every battleground or one battleground (owner, 2026-12-21: "permetti entrambe le possibilità, sia limitata che non"). Its zone field holds the marker `4294967295` for every battleground, or the instance ID of the chosen battleground as `GetInstanceInfo()` reports it (8th return, the client's `Map.ID`, not a uiMapID): Warsong Gulch 489, Arathi Basin 529, Darkspear Islands 2997, Alterac Valley 30. Validation accepts only these values for the kind, so an unknown ID is refused on creation, edit and receipt; other kinds may not use the marker. The organizer may change the choice before the start like any other field. A gain counts only while `IsInInstance()` reports a `pvp` instance, between the start and the end of the competition and after the member enrolled; for a limited competition `GetInstanceInfo()` must also report its instance. When the instance ID cannot be read the limited competition takes nothing (the competition for every battleground still does) and the Diagnostics page counts it beside the current instance ID. 489, 529 and 30 match the classic instance IDs; 2997 comes from a third-party export of the 1.60.1 client data and is unverified in game.
  - Honor earned outside a battleground (quests, mark turn-ins, world PvP) does not count (owner-confirmed, 2026-12-21: "non conta, esatto"). Honor earned before the start or after the end is ignored as well.
  - Honor comes from the numeric amount of `CHAT_MSG_COMBAT_HONOR_GAIN`, matched against the client's own `COMBATLOG_HONORGAIN*` (kill, also one honorable kill) and `COMBATLOG_HONORAWARD` (objectives and match rewards) strings, so the locale does not matter. A repeated callback with the same chat line ID is dropped. The Honor currency event (`CURRENCY_DISPLAY_UPDATE`, currency 1901) and the balance are not scored; the currency change is only counted on the Diagnostics page to compare with the chat amounts.
  - A win counts once per battleground visit, when `PVP_MATCH_COMPLETE`'s winner (or `GetBattlefieldWinner()`) equals the player's side (`GetBattlefieldArenaFaction()`, else `UnitFactionGroup`; 0 Horde, 1 Alliance).
  - Rules: points per Honor point (rule 1), per battleground won (rule 2) and per honorable kill (rule 3); the organizer picks any of them, 1–1000 points each. The default is one point per Honor point.
  - Gains accumulate in a run per competition and character (saved with the competition, so a reload keeps it) and become ledger entries when the player leaves the battleground or the competition ends: one entry per rule and visit, split into amounts of at most 1000 because the wire caps an amount at 1000. A long match costs a handful of the 512 ledger entries instead of one per kill.
  - A missing string or API disables that source without errors; the Diagnostics page shows which sources are readable and the session counters. Organizer corrections and assisted results remain available.
  - Limits: none of these sources has been observed in a live Forever battleground yet (see TESTING.md); the side numbering of the winner, the exact Honor currency ID and whether every Honor gain produces a chat line are unverified. A client without the addon running, or reloaded in the middle of a match, cannot score what it did not see. 3.0 clients without this kind ignore battleground competitions.
## Upgrade engine 5: hit caps and tank weights (S6)

- Owner-approved. Hit and expertise are piecewise for the player's own comparisons: full weight to the boss cap (8% melee/ranged, 17% spell; expertise 6.5%, tanks 0.4 up to 14%), zero past it (0.1 for dual-wielding melee). The current percentage comes from the client as the character pane computes it; the replaced items' contribution is removed first. Remote members cannot be read, so their hit stays uncapped and the comparison is partial. The cap assumes a level-63 boss at every level.
- Tank tables: Protection Warrior (timesaver.gg, matching Wowhead), Protection Paladin (timesaver.gg, spell power units) and Bear (mean of the Wowhead Pawn and method.gg WoWSims sets). Stamina keeps its earlier anchor. Shaman has no published tank weights and uses the Warrior table. Paladin expertise and haste and the Shaman fallback are assumptions. Sources and units: `docs/research/gear/scoring/forever-stat-weights-71542.md`.

## Linked tournament stages follow their competition (S10)

- Owner decision: a competition linked as a tournament stage stays editable and its edits propagate to the stage. The tournament organizer remains the only publisher of stage records; the competition organizer may be someone else.
- The tournament organizer's client derives date, title, visibility and state of each unconfirmed linked stage from the latest competition revision it holds (12-second maintenance) and republishes a new stage revision when they differ. Other clients show the same derivation from their own copy of the competition, so they agree even before the republished stage arrives; receivers keep the existing checks (owner authority, header revision, date window, one stage per competition).
- A cancelled competition makes the stage "cancelled" and a competition moved outside the tournament dates makes it "outside" (it keeps its last valid day and returns when the competition moves back). Both score 0, need no confirmation to close the tournament and may be removed by the organizer. The stage record carries the state in the confirmed digit (2 cancelled, 3 outside) and an 11th visibility field.
- Points are recomputed from the competition's current state, never from an earlier copy. A competition that became hidden shows no provisional points; at the seal its organizer keeps the totals privately and gives them (`I`) only to a tournament organizer whose open tournament links it, who publishes them as the confirmed stage. A sealed start is final and replaces the stage date.
- Tournament participants (points in a stage or enrolment in a linked competition) get `noticeTournamentStageMoved` (competitions, high) when a stage's start changes; members enrolled in that competition already receive `noticeCompetitionChanged` and get no second notice.

## Merging the 2.31 handoff line (2026-12-21)

- The 3.0 review line wins wherever the owner decided on 2026-12-21: version and minimum 3.0.0, no 2.14 compatibility, technical faults in the technical log, the administration page for the administrator only, guild networking on. The 2.31 test namespace (`PilotC` SavedVariables, disabled addon messages) is not carried over, and its isolation fixture was removed.
- The 2.31 features are kept and adapted to the 3.0 APIs. Owner (2026-12-21): crafting (Artigiani) and equipment are back in normal builds. Diagnostics, and with it the technical log, is shown only to the addon administrator (the guild technician) or on debug builds; before the roster loads, the character's own name is compared so the page stays reachable during access problems (local view only, no authority). The PilotC namespace and its SavedVariables are dropped (owner: acceptable). The unused 2.18 "Fonti per slot" page code was removed (owner gave free hand).
- Gear scoring is one engine, version 6: the version 5 weights, talent rules (now with class and rank limits), off-hand factor and hit/expertise caps, plus the 2.31 build models, build status, partial-result gates and comparison contract. A declared preferred role still overrides the inferred one. Canonical reader stats are projected to score keys; shield block rating keeps its own key.
- Hand-edited generated catalogues are moved into reviewed sources (`catalogues/zone_quest_supplement.json`, `personalEquipmentSlots` in `catalogues/dungeons.json`) so the generators stay the only writers of `ZoneQuestData.lua` and `DungeonData.lua`.

## Equipment branch review (2026-12-21)

- `work/equipaggiamento-attunement` (checkpoint `2a3d2db`, 2.18) is an earlier state of the 2.31 equipment, progression and attunement work. No source was restored from it; its tests and offline coverage tools were ported (see `docs/handoff/BRANCHES.md`). Its assertions follow the later decisions where they differ: engine 5 weights, scored block value, wand DPS for Priest healers, hit and expertise caps, "Da verificare" rows for unverified results, artisan offers instead of the player's own crafting as a source, and the single personal list instead of the "Per me / In gilda / Confronta" tabs and the "Fonti per slot" page.
- Shield block value: a model that weighs it (the tank tables) scores it as a stat; a model that does not (healers, casters, physical) shows a known change beside the score in a manual comparison and never recommends on it. An absent block value counts as none, like any absent item stat; the 2.31 line only marked such comparisons partial because block value had no weight.
- Item data arrivals stay coalesced into one revision per second, except for an item the current inventory scan already compared: that scan restarts at once, because the coalesced revision does not retire it.
- A held loadout drops its hit and expertise cap state together with the rating conversions it was built from.
