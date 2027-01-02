# Viperium — decision log and open issues

Confirmed by owner: name Viperium; Italian UI; GitHub; hash-based membership gate without explicit guild name; no external server; best-effort cleanup after leaving; private local stats without UI until after 1.0; roster-only entries visible to officers (superseded in 3.0.0: administrator only, see "Addon administrator"); always shared recipe knowledge; class and actual talent build inform upgrade; artisans per profession accept both order types, opt out by unregistering; materials specified by order issuer; personal/public orders, release and cancel, trade/mail recognition; recipe proximity ranking with stale data low, long-lasting wants and ownership check; adaptive/custom dashboard, artisan widget default; no user module toggles; events/groups/competitions in 1.0; Armigero event types limited to dungeon/PvP/progression/social/custom; competition types fishing/gathering/hunting/duel/custom only (battlegrounds added on 2026-12-21); market/bank/advanced raid later; future points derived from events, retroactive configuration by leader/deputy, negative recalculation allowed, historic purchase cost fixed; details after 1.0; original implementation informed by other addons, prioritize speed and maintainability.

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
- Use a dedicated prefix and verified sender. Hidden scores and corrections stay with the organizer until the seal (superseded from the seal: see "Hidden competitions are revealed at the seal"). Keep scoring operations in local SavedVariables during a disconnection and retry them before sealing. Local hints never add score.


### Final 0.8 review candidate

- Scope pending score submissions and receipts to their original character. Retry even after finalization to recover lost positive receipts or learn that an uncommitted operation was excluded. Organizer receipt outcomes leave the final ledger unchanged. Keep legacy pending rows whose author cannot be proven without resending them.
- Expose retained finalized outcomes in **Storico gare** after the active journal expires. Store title and visibility with the outcome. A hidden archive remains scoped to the organizer, including when a different character opens the same SavedVariables file. Superseded: a sealed hidden competition is public; only outcomes kept hidden by earlier versions stay organizer-only (see "Hidden competitions are revealed at the seal").

## Corrective alpha before 0.9

- Use Italian civil time by default in scheduling forms, lists and day boundaries. Display dates and times without a time zone label. Keep UTC epochs in storage and on the wire. Recurring occurrences keep the same local hour. New ambiguous inputs use the first occurrence of the time, edits retain the existing offset, and nonexistent inputs are rejected. If a recurrence lands in the spring clock gap, move that occurrence forward by one hour.
- Ordinary roster events mark verification due and reuse the previous snapshot until the next read. Check current identity and roster authority before privileged operations. If the native character and club still match, a failed read keeps the last view available for up to eight seconds while network traffic and privileged actions pause. Confirmed membership changes invalidate that view immediately. Reuse identical indexes to avoid invalidating displayed catalogs.
- Limit the private test leader override to debug deployments. Production accepts the native leader and explicitly delegated policy. The native leader may need to reapply policy saved by the debug-only authority.
- Feature publications are scoped by guild, character and module. Pace feature traffic centrally and rotate access to the send slot. Retain bounded authored publications across reload and retry failures with backoff. A platform send result signifies transport acceptance. Application receipts remain specific to the flows that define them.
- Negotiate compact profile pages over the existing whisper transport. Reuse the profession name and common observation timestamp within each page, and omit empty output fields. Fall back to the legacy request when a peer does not respond. Profile invalidations contain a fixed marker and never carry the profile itself.
- Allow a listing to close recruitment before its planned departure and label the two times separately. Validate the actual calendar types and prevent custom titles from presenting restricted activities as ordinary events.
- Allow 30 seconds after a competition ends for result reconciliation. Once sealed, late submissions can receive exclusion receipts. New archive entries distinguish enrollment from attendance supported by an accepted result. On-demand public archive recovery uses the original organizer and limits each reply to four outcomes.

## 0.8.0-alpha.4 order and live-check behavior

- Use the default 21-day order deadline and a ten-second per-character creation interval. Remind the issuer at weeks one and two, three days before expiry and when the order expires. Closed orders leave the general board. Completed orders remain visible to participants for one day, with the local issuer's evidence preserved when the archived summary replaces the active record. Cancelled ones remain for three days from their last change (owner, 2027-01-02: two or three), longer while materials or goods are to be given back; `Order.faded` hides them from the lists only, so the notice to who was offline still comes. The register, for officers, has every public order and the direct ones of who looks at it (`Order.recorded`), until the archive takes them after 30 days.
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
- Record only stable event identifiers, beneficiaries, timestamps, verified origin and minimal metadata. A completed help request identifies the requester. It does not infer a helper. Keep personal order and hidden competition events in character partitions (for hidden competitions, only outcomes sealed by earlier versions; see "Hidden competitions are revealed at the seal"). Score correction events are derived when the full finalized ledger is locally available. No balances or points are calculated.

## 0.9.0-alpha.2 acceptance candidate

- Checkpoint the last verified session per character and guild. For a known absence of at least 90 seconds, classify a dated update as offline when its original time falls strictly between the last checkpoint and the new session start. Reconcile retained relevant records and later direct responses. The inbox displays recoverable unread updates. Incomplete evidence leaves the update in its ordinary category.
- Backfill retained finalizations in bounded per-character passes. Preserve stable identifiers and old private partitions. A late authorized group moderation that voids a completion adds a linked reversal and preserves the original event. Sources already pruned or missing verifiable result visibility remain unavailable for backfill.
- Request at most four public previews from one confirmed online peer per search. Serve snapshots only from ordinary stores on the receiver-authenticated whisper channel. Pace traffic using the shared send budget. Retry a partial exchange once. Preserve original timestamps and show the reported author and verified forwarding member. Peers cannot transfer author authority through the addon message channel.
- Keep previews in transient per-guild memory and outside every authoritative store. Direct records take precedence. Scope the projection to public announcements, calendar entries, public crafting orders, group listings, recipe listings, and public competitions and their results. Personal orders, hidden competitions until their seal, hidden archives of earlier versions, profiles and finalized participant ledgers have separate privacy or transfer rules. A forwarded terminal record only suppresses its preview.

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
- Use the accepted public ledger to deliver public score notices. Hidden competitions send only the recipient's gain, timestamp and event and entry identifiers using the paced durable whisper outbox. Retain recipient-scoped deduplication through reload and keep the hidden standings scoped to the organizer until the seal (superseded from the seal: see "Hidden competitions are revealed at the seal").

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
- Hunting credits a killing blow from the player's own pet or guardian. How it is recognized: see "Hunting without the combat log".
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
- The release floor becomes a revisioned administrator record: the latest decision wins and can lower the floor, because the owner disliked an irreversible floor. The compiled floor remains a lower bound.
- Only the administrator sees the administration page and its navigation entry; a debug role preview hides it too (owner, 2026-12-21). Members see their role in Overview and Diagnostics.
- Muzio is not the native guild leader (owner). Blocked clients keep a minimal listener to accept a rollback (see "Completing the planned functions").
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
- Competitions: the addon administrator may seal a public competition from the end plus the reconciliation window, whether the organizer left the roster or simply never sealed. He must hold the ledger without gaps (`competitionLedgerIncomplete` otherwise). Receivers accept his seal without the organizer in the roster, store who sealed it (`seal.actor`) and accept the roster and ledger he relays after sealing; he resends them on recovery. Ended competitions whose organizer left stay listed so the seal and its outcome are visible. Hidden competitions cannot be sealed by the administrator because only the organizer holds their scores before the seal (confirmed on 2026-12-22, see "Hidden competitions are revealed at the seal"). The first seal a client accepts wins, so a truly simultaneous organizer and administrator seal could diverge; the window makes this unlikely. Cancellation stays final, also for a competition whose organizer left.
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
- Points are recomputed from the competition's current state, never from an earlier copy. A competition that became hidden shows no provisional points; at the seal its totals become public with the rest of its outcome and the tournament organizer publishes them as the confirmed stage (superseded private relay: see "Hidden competitions are revealed at the seal"). A sealed start is final and replaces the stage date.
- Tournament participants (points in a stage or enrolment in a linked competition) get `noticeTournamentStageMoved` (competitions, high) when a stage's start changes; members enrolled in that competition already receive `noticeCompetitionChanged` and get no second notice.

## Merging the 2.31 handoff line (2026-12-21)

- The 3.0 review line wins wherever the owner decided on 2026-12-21: version and minimum 3.0.0, no 2.14 compatibility, technical faults in the technical log, the administration page for the administrator only, guild networking on. The 2.31 test namespace (`PilotC` SavedVariables, disabled addon messages) is not carried over, and its isolation fixture was removed.
- The 2.31 features are kept and adapted to the 3.0 APIs. Owner (2026-12-21): crafting (Artigiani) and equipment are back in normal builds. Diagnostics, and with it the technical log, is shown only to the addon administrator (the guild technician) or on debug builds; before the roster loads, the character's own name is compared so the page stays reachable during access problems (local view only, no authority). The PilotC namespace and its SavedVariables are dropped (owner: acceptable). The unused 2.18 "Fonti per slot" page code was removed (owner gave free hand).
- Gear scoring is one engine, version 6: the version 5 weights, talent rules (now with class and rank limits), off-hand factor and hit/expertise caps, plus the 2.31 build models, build status, partial-result gates and comparison contract. A declared preferred role still overrides the inferred one. Canonical reader stats are projected to score keys; shield block rating keeps its own key.
- Hand-edited generated catalogues are moved into reviewed sources (`catalogues/zone_quest_supplement.json`, `personalEquipmentSlots` in `catalogues/dungeons.json`) so the generators stay the only writers of `ZoneQuestData.lua` and `DungeonData.lua`.

## Equipment branch review (2026-12-21)

- `work/equipaggiamento-attunement` (checkpoint `2a3d2db`, 2.18) is an earlier state of the 2.31 equipment, progression and attunement work. No source was restored from it; its tests and offline coverage tools were ported (see `docs/handoff/BRANCHES.md`). Its assertions follow the later decisions where they differ: engine 5 weights, scored block value, wand DPS for Priest healers, hit and expertise caps, "Da verificare" rows for unverified results, artisan offers instead of the player's own crafting as a source, and the single personal list instead of the "Per me / In gilda / Confronta" tabs and the "Fonti per slot" page.
- Shield block value: a model that weighs it (the tank tables) scores it as a stat; a model that does not (healers, casters, physical) shows a known change beside the score in a manual comparison and never recommends on it. An absent block value on a shield is unknown, not none (superseded below, ws/fixes).
- Item data arrivals stay coalesced into one revision per second, except for an item the current inventory scan already compared: that scan restarts at once, because the coalesced revision does not retire it.
- A held loadout drops its hit and expertise cap state together with the rating conversions it was built from.

## Fixes after the merge (ws/fixes, 2026-12-21)

- Shield block value, engine 7. The 1.60.1.71346 client item export (MattJCR/wowforeverultimatecalculator `items.json` at d8a869f, the same export used for engine 5) gives stat 48 (block value, `BLOCK_VALUE` in `GetItemStats`) to 245 of 361 real shields, values that follow item level (for example 33 on item 1203 at level 54), and none to the other 116, among them Draconian Deflector 12602, which blocks in every era. So `GetItemStats` reports the shield's own block value for most shields but not all, and an absent value cannot be read as zero. The reader falls back to the tooltip line built from `SHIELD_BLOCK_TEMPLATE` ("%d Block") when the structured stat is absent; the structured stat always wins and the two are never added. When the model weighs block value (tank tables) and either shield of a comparison still has no readable value, the comparison is partial (`blockValueUnknown`, "Valore di blocco dello scudo non leggibile: confronto non conclusivo."), never a recommendation and therefore not a personal suggestion. Models that do not weigh block value are unaffected. In game: whether `SHIELD_BLOCK_TEMPLATE` exists on Forever and what the tooltip of a shield without stat 48 shows.
- Gear engine review (engine 7, together with the block value change):
  - Cat weights now follow the timesaver.gg Forever Feral set (dated 2026-12-01, page checked 2026-12-21) in the physical unit of half an attack power: weapon DPS 7 (14 AP), Agility 1.15, Strength 1, AP 0.5, 1% hit 14, 1% crit 16, Stamina 0.15. On Forever, unlike Classic Era, form attacks use the equipped weapon's DPS (normalized 1.0 s Cat and 2.5 s Bear swings; Blizzard Forever class deep dive as quoted on the official forums and in the timesaver/kami-labs weapon guides), which is why the Bear table already valued it at 14 AP. The old Cat table valued 1 DPS at about 1.9 AP. Haste and dodge keep their earlier attack power ratio; expertise stays unweighted (no source).
  - A Druid with a tank role, declared or observed in a committed build, uses the Bear model even without Feral talents: Druids tank only in Bear Form and the generic tank table values parry and block, which Bears do not have. A Druid without a tank role still needs committed Feral talents for the Cat model, because a damage role does not tell Cat from Balance. Retribution keeps its talent gate: without ranks the Retribution table differs from the generic physical one mainly in Seal of Command and two-hand rules that need those ranks, so the generic fallback loses little.
  - Generic melee and tank weights are expressed per 1% from the level-60 conversion (hit 10, crit 14, haste 10, expertise 10, dodge 12 ratings per 1%). For the player's own character the client conversion now values a rating change at the current level, so it is no longer partial below level 60 when the conversion is readable. Without a conversion (another member, a client that does not answer) it stays partial below 60 and raw at 60, as before. Casters, healers and Hunters keep raw weights: the reader measures melee conversions only and spell or ranged ratings may convert differently.
  - Other members stay on the generic model with their declared role (the Bear case above aside), and armor suggestions for them stay conditional. Kept: their combat and talent categories travel as separately timestamped records that merge independently, so a relayed snapshot can pair a new role with old talents, and the item proficiency of another member is inferred, not read. Both are marked partial rather than guessed.
- Pre-3.0 profile negotiation removed. The release envelope already drops packets from clients below the 3.0.0 minimum, and every 3.0 client requests profile pages with `V` first, so the `V`→`C`→`Q` fallback, the responder's `C`/`Q` encodings and the uncompressed `R` recipe row only served clients that can no longer reach the profile transport. A 3.0 requester now retries `V` once and then asks the next candidate; `Q` and `C` requests are ignored. 3.0.0 peers stay compatible in both directions. Local SavedVariables migrations (notification modes, schema 1) are data migrations, not wire compatibility, and are kept.
- The recipe exchange no longer reads the `F` hint whisper. No 3.0 build sends it (only the decoder remained, "for older clients"), and packets from clients below the minimum are dropped by the envelope; its notice key `noticeRecipeHint` is retired and stored entries are filtered from the history like any unknown key.

## Restyling phase 1: shell and navigation (ws/shell, 2026-12-21)

- The shell follows the owner-approved mockup and `restyling/design-tokens.md`; the tokens live in `Theme` (colors, chip and button kinds, text styles, sizes) with helpers for panels, chips, badges, token buttons, tabs and table rows that the page restyles will use.
- Navigation (owner choice, 21 December): the rail holds the mockup groups and each group's pages are tabs, as in the mockup; the tools sit behind the banner gear as the tabs of Impostazioni, as in the mockup's settings page. The gear opens Opzioni and the bell opens Notifiche. Visibility gates are unchanged: Diagnostica follows `pageAvailable`, Amministrazione only for the administrator, Copie condivise only with member access, and the guild groups only with member access.
- Tesoro (the mockup's Scaglie shop, ways to earn them and their ranking) has no rail item: no feature behind it exists yet, and competition points stay in Competizioni. Superseded by "Scaglie, first version": Tesoro is a rail item with its Bottega tab.
- No global search in the banner; searches stay inside the pages that need them.
- Titles use the native serif (Morpheus) at the mockup sizes (superseded on 2026-12-28: the owner found it hard to read, so titles use the client standard font too, a step smaller because it is wider); body text uses the client standard font a step below the mockup's web sizes, where Friz Quadrata runs wider than the web font. The mockup's corner gems, stone grain, rail badges, character card and "Comprimi menu" are left out of this phase.
- Minimum window 724×542 keeps the old minimum content area; window sizes saved by the old shell are reset (the position is kept).

## Restyling phase 2: Home, Avventure and loading screen (ws/pa, 2026-12-21)

- Home opens with a "Da fare oggi" panel (next commitment with a date tile, guild requests for you, one button each), then the recommendation cards, the guild counters as stat tiles and the progression goals as a compact strip; the longer goal text moved to tooltips. The mockup's lists inside the summary panels (open orders, upcoming events, groups by name) and the sync/version footer need data plumbing the counters do not have, so the counters and their customisation menu stay.
- Avventure keeps the carousel of recommendations: filters are chips, the selection is a hero on the illustration or zone map with its actions, details are panels in two columns, and dungeon loot that improves the character is grouped by boss or source. The full loot browser stays behind "Bottino". Superseded on 2026-12-22 (see "Recommendations by page"): Avventure recommends expeditions only, without filters.
- The guild read shows the loading screen of the mockup; the guild name comes from the client at run time and the checklist only marks what the client has confirmed (guild, access, roster).
- `Theme.filterChip`/`selectFilterChip` is the generic toggle chip for in-page filters.

## Scaglie, first version (owner, 2026-12-21)

- Owner: "Quante scaglie vengono guadagnate ad ogni evento saranno decise col tempo. Per adesso implementiamo che tornei e competizioni possono fornire scaglie decise dall'organizzatore per i primi posti (di default 0 se non viene messo nulla). La pagina per riscattare le scaglie ci sarà ma non sarà attiva." Scaglie come only from competitions and tournaments; nothing for logins, attendance, orders or manual assignments, and no Scaglie ranks. Administration has no Scaglie assignment or approval.
- Data: competitions and tournaments carry optional `prizes = { first, second, third }`, integers from 0 to 10000; an empty place is 0, and a race whose three places are all 0 stores no table (`prizes = nil`). Receivers validate them like every other field. On the wire they are an optional trailing field `S<first>,<second>,<third>`, sent only when a place is worth something, after the optional `D` of a competition event (`E`), after the level range of a revision (`V`) and after the stage map of a tournament header (`T`); an all-zero, negative, over-cap, non-integer or extra field makes the packet invalid. Races without prizes keep the earlier bytes. Records are fragmented as before (18 frames of the 255-byte limit), so three short integers fit. No version bump.
- Edits: a competition's prizes change like the schedule, only before the start (they count as a structural change and enrolled members get `noticeCompetitionChanged`). A tournament's prizes are fixed at creation with its title and dates; receivers refuse a header that changes them.
- Superseded on 2026-12-22 (see "Hidden competitions are revealed at the seal"): hidden competitions now carry prizes, credited from the standings their seal makes public. The earlier rule refused them because the final totals never became public.
- Ledger: there is no balance authority. Every client derives the same credits:
  - A competition stores, when its seal is accepted (`storeOutcome`), its prizes and its prize standings on the archived outcome (`competitionResults[key].prizes` and `.standings`: the entries ranked 1–3 with more than 0 points, each `{ rank, members }`, from the sealed roster and ledger) so they survive the 14-day pruning. The places are not stored: every client derives them in the ledger pass (see "Scaglie ties"). The archive packet (`Z`) carries them in two optional fields after the participants: the prizes (`S<first>,<second>,<third>`) and the standings (`<rank>:<member>+<member>,…`, each member being its 1-based position in the packet's participant list; an entry may have no members). Receivers refuse the packet when only one of the two is present, a position is unknown or repeated, or a rank is not 1 plus the number of entries ranked above. A cancelled competition is never sealed and awards nothing.
  - A tournament credits its places once it is closed and the client holds every stage named by the closing header: confirmed stages count their confirmed totals, void stages nothing. Its standings are computed from the stored tournament, which is never pruned.
  - Places follow the standings' competition ranking (an entry needs more than 0 points). Entries tied on points are ordered by the Scaglie held before the race; see "Scaglie ties". The organizer's tie-break at the seal decides only the winner shown, not the prizes.
  - Team competitions: each member of a placed team still enrolled at the seal receives the team's place prize; members who left after the start do not.
  - The balance is the sum of a member's credits; Movimenti lists them (date, race, place, +N). Nothing is spent yet.
- Notice: `noticeScaglieWon` ("+N Scaglie a fine gara", category `scaglie`, preference row "Vinci Scaglie a fine gara", tier medium) once per credit of the local player, remembered per character in `guild.scaglieNoticed`; credits older than seven days (a client that was away) are marked without a notice.
- Tesoro: a rail item with one tab (Bottega): balance, prizes of the last seven days, the next race with prizes, Movimenti and the Bottega preview. The Bottega is not active: "Non ancora attiva" chip, "In arrivo" band, dimmed fixed placeholder items from the mockup (Runecloth Bag and Flask of the Titans with their real icons and tooltips, a gold conversion and a tournament entry, without stock counts) and a disabled Riscatta. "Come guadagnarle" and "Classifica" are left out (only races earn Scaglie, and there are no ranks). The banner balance chip of the mockup is left out of this change because the shell belongs to the restyling.
- Race HUD: implemented as `RaceHud.lua` (see "Completing the planned functions").

## Scaglie ties (owner, 2026-12-22)

- Owner, confirmed reading: "a pari punti vince chi ha più Scaglie già accumulate prima della gara; se sono pari anche lì, posto a pari merito". Supersedes the earlier rule where every entry tied on points received the shared place's prize.
- Among entries tied on points, the one whose members held more Scaglie before the race takes the higher place. Entries with equal Scaglie share the place, each receives its prize and the following places are skipped (1, 1, 3). A team entry counts the sum of its members' balances (the members enrolled at the seal). The loser of a tie can receive a lower place's prize even when the shared place is worth 0.
- "Before the race" means the credits of races finalized strictly earlier: a competition at its seal time, a tournament at its close time. Races finalized at the same second are ordered by race id (`c:<key>` / `t:<key>`, string order).
- Ledger pass (`Scaglie.ledger`): every finalized race with prizes is sorted by finalization time and id and awarded in that order against a running per-member balance, so there is no recursion and every client holding the same races derives the same places, whatever order it learnt them in. A client missing an earlier race may place a later tie differently until that race arrives; the result then converges. The pass is recomputed on demand (bounded by the races held), not memoized.
- The organizer's tie-break at the seal still does not affect prizes: the Scaglie rule replaces it. Tournament prizes stay fixed at creation and the cap stays 10000 per place.
- A closed tournament's standings show the credited Scaglie from the ledger; before it closes they show the prize of the current shared place.

## Hidden competitions are revealed at the seal (owner, 2026-12-22)

- Owner: "Correggi le gare nascoste. Quello che devono fare è nascondere il punteggio durante la partita ma una volta terminata la leaderboard diventa visibile come una gara normale." Supersedes every earlier rule that kept a hidden competition's standings, ledger, archive or totals with its organizer after the seal; the older bullets point here.
- During the race nothing changes: the organizer alone holds the ledger and the standings; entries are not broadcast; corrections travel by whisper to the organizer; each participant receives only their own positive gains (`G`, durable whisper outbox) and sees their sum ("Punti guadagnati", which leaves out negative corrections) beside "Classifica nascosta fino alla fine della gara". The card shows a "Nascosta" chip until the seal. Tournament stages linked to a hidden competition show no provisional points.
- At the seal the competition becomes public, reusing the public path: the seal (`F`) now carries the tie winner and reason like a public one, and the organizer then broadcasts the whole ledger as ordinary `L` entries, the packets a public competition sends during the race. They go through the durable guild outbox in batches of 24 while it holds fewer than 64 rows; the next sequence to send (`publishing`) is saved so a reload resumes. Receivers accept `L` for a hidden competition only once they hold its seal, then store the outcome exactly like a public one (archive, `pointLedger`, tournament totals, Scaglie standings, finalizations, result notice) once roster and ledger are complete; "Risultato in sincronizzazione" shows until then. The organizer's recovery answer sends the sealed ledger like a public one, and the archive packet (`Z`) serves clients that missed the race. A gain already whispered is not notified again when the published ledger arrives. No new packet and no wire change beyond the `F` fields; limits unchanged.
- Every new outcome is stored with `hidden = false`. Outcomes kept hidden by earlier versions (`hidden = true`, `privatePointLedger`, private finalizations) stay organizer-only and are never published.
- Scaglie: hidden competitions may carry prizes; validation and the form no longer refuse them. They are credited from the standings the seal publishes, like any competition.
- Tournaments: a linked hidden stage takes the public final totals stored with the outcome. The private relay of hidden totals to the tournament organizer is removed; `I` remains a catch-up request any client may make for a sealed outcome's public totals. A hidden competition still cannot be chosen as a new stage while it runs; once sealed it is offered like a public result.
- Administrator seal: still refused for hidden competitions (organizer and receivers). Before the seal only the organizer holds the ledger; participants hold only their own positive gains, without entries, corrections or other members' points, so they cannot rebuild the standings. If the organizer leaves without sealing, the hidden scores are unrecoverable and the competition stays unsealed.

## Recommendations by page (owner decision B, 2026-12-22)

- Question: should Avventure › Consigliate keep only dungeons, dropping quest zones, class quests and profession advice? Owner: "Scegli tu l'organizzazione migliore qui". Chosen organization: no feature loss, duplicates removed, each recommendation on the page that owns its subject.
- Avventure › Consigliate recommends expeditions only: the carousel of recommended dungeons with the hero, "Crea gruppo", "Bottino", "Confronta oggetto" and the detail panels (journal quests, quests to pick up, chains, quest rewards, loot that improves the character by boss or source). The filter chips (Tutte, Zone, Professioni, Missioni, Di classe, Da accettare, Spedizioni) are gone. The mockup's "Per il tuo personaggio" cards (Missioni, Zone, Raccolta) are not drawn there for the same reason.
- Progressione › Esperienza gets three chips: Zone (the earlier page: zone quests and "Zone consigliate", plus "Mostra sulla mappa" for the chosen zone), Missioni (the recommended quests: gear rewards, unlocks, turn-ins, journal quests and quests to accept, ranked as before) and Di classe (the class quests). In Missioni and Di classe the right column shows the chosen quest: route, rewards with icons and tooltips, "Apri nel diario" or "Apri la mappa" and "Confronta". The page still closes at level 60 for leveling, but a quest link (Home tile, Equipaggiamento source) opens it on that quest at any level; choosing Zone or opening the page without a link closes it again at the cap.
- Progressione › Professioni gets the gathering zone of the old advice: Herbalism, and Mining past the Copper and Tin hints, show "Cerca risorse adatte alla tua abilità in <zona>" below the cap (Horde routes, as before). "Home" profession tiles open that profession's guide.
- Dropped as duplicates (Professioni or Esperienza already show them): the Zone filter and its zone details (Esperienza's zone list and quest rows, from the same `QuestZones` plan); the profession rank-up rows (Professioni's rank routes from the same registry); the three craft options with material stock and the Leatherworking farm route (Professioni's next craft, shortages, material plan and farming route from the same recipe scan); the Tutte and Da accettare filters (Missioni lists offers with a "Da accettare" chip); the "Crea gruppo" action on a quest inside a dungeon (the dungeon's own card lists the quest and keeps the action).
- Professioni restores the old map button for profession rank NPCs as a compact secondary "Mostra sulla mappa": in the guide under the destination for a step naming an NPC (rank trainer, book or quest giver, First Aid vendor and doctor; the Cooking rank at the Pesca e Cucina cap) in place of "Apri mappa", and beside or below the Guidami action for `skinning_trainer`, `skinning_skillup` and the Leatherworking rank trainer. It opens the world map on the NPC's zone; with registry coordinates (books and quests) on an actionable rank step it also places a user waypoint (`C_Map.CanSetUserWaypointOnMap`, `UiMapPoint.CreateFromCoordinates`, `C_Map.SetUserWaypoint`). Waypoint ownership: a user waypoint the player placed is never replaced (the map still opens); Viperium replaces only absent waypoints or the one it placed last in the session, and never sets super tracking, so World of Tools and native tracking keep ownership of tracking. Every API is guarded and the button does nothing in combat.
- Links follow the content: `Activities.page(row)` routes Home recommendation tiles and Equipaggiamento sources (expeditions to Avventure, quests and zones to Esperienza, profession rows to Professioni). Data and logic modules (`Activities`, `QuestZones`, `ProfessionAdvice`, `ActivityReader`) are unchanged; `ActivityDetails` keeps only the quest and dungeon sections.

## Maps and World of Tools (2026-12-22)

- Owner: tighter World of Tools integration; map buttons must not open the client's map beside the addon's. Every map button goes through `WorldMap.open`.
- The World of Tools license forbids using its code as a reference without written permission. The owner stated on 2026-12-22 that they hold permission from the authors of the reference addons, World of Tools included. No code is copied.
- World of Tools 1.3.6 moves to its own map a place another addon marks on the client's map (`_fdjKey` and `target` on a canvas child). `WorldMap.open` marks the place that way, then opens the client's map: World of Tools closes it and centers its own there, also when already open. This relies on its internals, not on a documented interface; if they change, the client's map opens on the zone as without the addon.
- Without coordinates the mark goes to the zone's center, named after the zone. "Apri nel diario" needs nothing: World of Tools already takes over the client's quest details.
- Simulated tests only: **NOT RUN** on Forever.
## Home suggestions, reputation guide and Home settings (owner request, 2026-12-22)

- Owner: Home must never say there is nothing to do, at low level or at 60; it advises where to quest, which professions to raise and which reputations are useful, with an efficient guide. The overview configuration was left to us ("mano libera").
- (Superseded by "New layout and navigation" and "What waits for the player".) Home has two strips: "In gilda oggi" (only when something concerns the character) and "Consigliati per te", always filled. `HomeAdvice` words and orders what the Progressione services already compute (`core.activities`) plus the reputation guide; it adds no second recommendation engine. Each subject gets one row before any gets a second. Below 60 the order is quests, professions, expeditions, reputations; at 60 expeditions, reputations, professions. When nothing can be read, the expedition finder is proposed. While data loads Home says so instead of guessing.
- Progressione gets a "Reputazioni" tab, built like the profession guide. `ReputationGuide` holds data and pure logic, `LocaleReputations` the Italian texts, `ReputationView` the page. Data are static and reviewed by hand; sources and open points are in docs/FOREVER-REPUTATIONS.md.
- "Personalizza la Home" replaces the nested card menus, manual mode, dragging, sizes, pins and "always show": one leading subject, eight switches, a per-character option, reset. Cards hidden with the old menu stay hidden (`visibility` and `hidden` are still read); manual order, sizes and pins are ignored. An artisan with no compatible order no longer gets an empty orders card.
- `Mostra sulla mappa` in Reputazioni appears only when the shared `addon.WorldMap` module is present.

## Equipaggiamento evidence, estimates and the saved list (in-game report, 2026-12-22)

- Report (3.0.1, level 48 Feral): Per me showed only a "Da verificare · 8 migliorie" group of items worse than the worn ones, without icon, slot, replaced item, gain, tooltip or detail; Serpent Gloves were listed against Glyphed Mitts, which World of Tools' Gear+ rates −4.0% Bear and −6.6% Cat; and every first open of a session waited on the loading card.
- Root cause of the empty list: `GetItemInfo` returns no setID for an item outside any set, and that nil counted as "set identity unverified", so no ordinary comparison reached observed data confidence and nothing was ever a confirmed recommendation. A complete tooltip read without a "Set name (n/m)" line now confirms the absence (`metadata.set` known, value `false`); a secret or invalid setID stays unverified. An "Equip:" line whose numbers are all values of known `GetItemStats` equip stats (spell power, attack power, ratings, block value, mana regeneration) is that stat and no longer an unknown effect; a percentage line or an unmatched amount still is.
- The scoring itself was right in sign: the reproduction test gives Serpent Gloves −9.56 Cat and −17.8 Bear points against Glyphed Mitts. "Da verificare" rows were incomplete comparisons listed without checking their gain. Now only an incomplete comparison with a positive gain is kept, as an ordinary row of its slot and catalogue source marked "stima parziale" with its comparison (icon, slot, replaced item, gain, tooltip with the worn item, detail with where to find it). A replaced item whose new link is unread, a build change or an armor outside the preference still drop it. The "Da verificare" group is gone.
- The gain is shown as a share of the whole worn score (`gainPercent = delta / equippedScore`, Gear+ style); the detail adds the gain per role the class can fill (Druid: Orso, Gatto, Equilibrio, Cura; Warrior, Paladin, Priest, Shaman: their roles), from role contexts the scan prepares, so opening the detail starts no service comparison. On a representative level-45 leather kit the Serpent case gives −3.1% Bear and −2.1% Cat: same sign as Gear+, Bear close, Cat smaller because the Cat weights value weapon DPS at 14 attack power (timesaver.gg Forever), which makes the weapon a large share of the Cat total.
- Saved list: the last complete automatic Per me list of all sources (at most 60 rows: texts, item ID and link, gain, source group) is stored in the character's private record (`upgradeSnapshot`) under a key of addon version, engine version, level, class, worn item links, role and talents. When the key matches, the first open shows it at once as read-only rows (icon and tooltip, no detail) while the scan runs; the scan's list replaces it and is saved again. Any change of the key retires it. The scan itself still recomputes everything.
## Progressione tracking and layout (lead brief, 2026-12-22)

- Esperienza opens on the quest list ("Prossime tappe") instead of the zone list; the Zone/Missioni/Di classe strip is replaced by the three columns of the board, a zone click filters the list to that zone and "‹ Tutte" returns. Recommendation functions (`Activities`, `QuestZones`, `RewardExperience`, `ProfessionAdvice`) are unchanged.
- "Traccia" and "Traccia la prossima tappa" go through `Navigation.track`: a journal quest is added to the objective tracker (`C_QuestLog.AddQuestWatch`, else `AddQuestWatch(GetQuestLogIndexByID)`), a quest already watched is left alone, nothing is removed or reordered. When coordinates are known a user waypoint follows the waypoint-ownership rule above (only absent or Viperium's own); super tracking is never set. The world map opens only when no quest was watched or a waypoint was placed. Nothing runs in combat.
- Professioni overview cards never read live stock: the next step comes from the rank model (the Pesca e Cucina stage from ranks and recipes), so opening the page performs no item count query (FARM-03 gate).
## Dungeon loot page (2026-12-22)

- Owner: "i bottini dei dungeon vanno organizzati meglio", with AtlasLoot and dungeon journal addons as references. The flat picker of "Bottino" becomes a page, Avventure › Bottini, third tab next to Consigliate and Gruppi.
- The class filter is on by default and hides what the class does not wear: its own armor type, plus the lighter one for warriors, paladins, hunters and shamans below level 40, the weapons it can train, its relics and shields. Recipes, quest items and items the client does not know always stay listed. "Tutti" shows everything.
- Recipes appear on many sources, so the whole-dungeon list shows each once at the end with its sources; a single source lists its own.
- Owner: the loot must be WoW Forever's, not Classic's. A pair stays in the catalogue only if a dataset describing Forever lists it; sources built on Classic tables do not count alone. Evidence levels are in REFERENCES.md.
- Drop chances are left out: the available figures come from GPL or community data and are not verified for Forever.
- Raids are in the catalogue with `raid = true` and form their own section in the dungeon list.
- A search of three letters or more also covers every other dungeon, grouped by dungeon after the current one, for at most 200 items. It respects the class and slot filters.
## Guidami window and profession reads (2026-12-22)

- Owner, after testing 3.0.3: the Guidami label near the minimap could be neither moved nor resized and its behaviour had to be rethought; the step "Apri Conciatura e verifica Nightscape Pants…" stayed after he opened Leatherworking.
- Guidami is a step window (`GuidamiFrame.lua`) in the manner of guide addons' step windows, written from scratch: header with the profession (client name) and rank bar, the current step (kind, place, icon, title, up to three material counts with bars, the detail line), the step after, and actions **Mappa** (`WorldMap.open` on the vendor, trainer or zone of the step), **Professione** (craft and read steps: `ProfessionsUtil.OpenProfessionFrameToRecipe`, else `C_TradeSkillUI.OpenTradeSkill`, pcall-guarded, never in combat) and **Percorso** (opens the page). The header drags it, the corner resizes it within 240–460 × 96–420 (the height is a cap: the step after, the detail line and extra material lines drop first), the header button collapses it to one line, × stops guiding (same as the minimap pause). Place (top-center as screen fractions), size and collapsed state are saved per character in the private record (`guidami`), no longer account-wide in settings. Default place: right side, left of the minimap and objective tracker column, below the buffs. It fades to 45% in combat instead of hiding (farming fights are constant). There is no skip/mark-done: every step completes from observed bags, bank, mail, skill and recipes, so a manual skip would only desynchronize the plan; the Raccogli/Asta switch on the page remains the way to change a source.
- Gates: Guidami was debug-only until "Completing the planned functions"; the world map zone label keeps the exact build 71542 gate because it hooks the map canvas internals (`OnMapChanged`, canvas pan/scale). The window and its map button use only public APIs and need no build gate.
- Profession reads (`ProfessionAdvice.capture` from the owned trade skill scan, keyed by the parent skill line, 165 for Leatherworking whatever the client language) are saved per character (`professionCaptures`, schema 1, validated copy) and restored once per session by `Activities:professionCaptures()`. They are dropped when a recipe is learned (`NEW_RECIPE_LEARNED`), a profession is dropped, or a tracked craft completes; a rank or cap change makes them stale through the planner's rank check. Home and Professioni consume the restored reads, so profession suggestions survive a relog.
- Root cause of the stuck step: a read that lacked the route recipe (not yet learned from the trainer) produced the same "open and check" text as a missing read. The step now says, in order: read the window ("Apri Leatherworking per leggere ricette e colori"), learn the recipe (trainer name and zone, map button), meet unmet requirements, or check the recipe in the window when it is learned but gives no points.
- While no batch is planned, the Materiali column previews the band's catalogue materials (totals with the bag count, or per craft) instead of staying empty.

## Per me loading, dungeon pool and build menu (in-game report on 3.0.5, 2026-12-22)

- Report (level 49 Feral Druid): Per me loaded slowly, showed the list for an instant and went back to the reading caption for several cycles; it suggested only two items from low dungeons; the build menu was full of notes.
- Item arrivals never retire comparisons. `GET_ITEM_INFO_RECEIVED` fires for every request, also for items the client already knew, so a cached item is read again and kept when its read is unchanged (`Upgrades:itemChanged`, fingerprint of name, link, slot, levels, set, uniqueness, stats and tooltip state). A newly arrived or changed item only advances `arrivalRevision` (and `rereadAt` for a changed one); `personalRevision` no longer moves on arrivals, so the comparisons already on screen stay current. Measured with `tests/upgrade_loading.lua` (simulated client, items unknown at login, 0.3-1.5 s arrivals, another addon reading worn items every 1.5 s, a skill-up every 10 s): before, 66 scan restarts in 90 s and no list at all; after, the list at 1.8 s, settled at 5.4 s, 11 passes, no return to loading.
- The Per me scan is never restarted for an arrival. When a pass ends with items still loading, the arrivals are read in a follow-up pass, coalesced (0.6 s of quiet, at most 2 s), that reuses every final comparison of the same character, level, gear, build and personal revision (`Suggestions.measure` memo; a bag change or a turn-in also keeps it, bag capacity results excepted); partial comparisons are measured again. The published rows stay until the pass replaces them. Unanswered requests get at most 3 more passes, 8 s apart. A changed read of an item the pass used compares everything again. Slices are bounded to 40 steps or 4 ms and run every frame while a pass works; item requests go out 16 at a time, at most four batches per second.
- `SKILL_LINES_CHANGED` retires the build and the item reads only when the trained skills change (trained weapon skills, armor proficiencies, profession specializations); a skill-up refreshes the saved ranks 5 s later and keeps the build snapshot.
- The first list waits for the first pass and at most 3 s (was 12) for the activity, offer and guild scans. The saved list is written only from a finished list.
- Dungeon candidates come from `DungeonCatalogue.slotItems` over the whole catalogue instead of the reviewed `personalEquipmentSlots` list (now unused): items the class wears (`DungeonLootModel.forClass`), from dungeons whose level range starts at most 3 levels above the character and ends at most 12 below, raids only at 60, higher dungeons first. An item whose required level is above the character's is skipped without counting as missing data; required levels are kept in the private record (`upgradeItemLevels`, keyed on the engine version) so they are not requested again. Rings, trinkets and weapons stay outside the ten Per me slots, as before (superseded the same day, see "Per me rings, trinkets and weapons").
- The build menu lists "Automatica (<role>)" and the class's role profiles: class models first named by role (Druid Orso and Gatto), then the generic profile of each role no model covers (Druid Equilibrio and Cura; Paladin Difesa and Cura beside Castigo; Warrior Difesa and Danni fisici; Priest Cura and Danni magici; Shaman their three roles); a class with no role table gets the generic profile of its damage kind. Keys (`model:*`, `generic:*`) are unchanged. Detected configuration, last observation, the verification note and the manual coverage notes are rows of Diagnostica.
- Simulated tests only: **NOT RUN** on Forever.

## Per me rings, trinkets and weapons (owner question on 3.0.6, 2026-12-22)

- Owner (level 49 Feral Druid): many dungeon items are better than his gear but Per me showed few. Part of the answer: Per me covered ten slots; rings, trinkets, weapons and the ranged slot were never in its pool, and for a Feral the weapon is a large share of the score (timesaver.gg Forever Cat weights: 1 weapon DPS = 14 attack power, already in `DruidUpgrade`, which keeps weapon DPS in forms on Forever).
- Per me now has seventeen slot groups: the ten armor slots plus `Finger0Slot`, `Finger1Slot`, `Trinket0Slot`, `Trinket1Slot`, `MainHandSlot`, `SecondaryHandSlot`, `RangedSlot`. These come from `DungeonCatalogue.slotItems` only (`RewardEquipmentReader.catalogueCandidate` without a reviewed baseline item), with the same level and dungeon filters and the same bounded requests.
- An item that fits more than one slot (rings, trinkets, one-hand weapons) is in the catalogue of each slot but is measured once. `Upgrade.compare` already evaluates every slot it fits and keeps the best gain, which is the replacement of the weaker item (or the empty slot); the row joins the group of that slot. A ring, trinket or one-hander whose ID is already worn in one of its slots is skipped unless the client says it is not unique-equipped (`item.unique == false`); the engine's unique rule covers the rest.
- Hands follow the engine's rules (`replacements`): a two-hander replaces main and off hand (their combined score), a one-hander against a worn two-hander replaces the main hand alone, a one-hand weapon goes to the off hand only with `CanDualWield`, shields and held items replace the off hand. While a two-hander is worn the off-hand catalogue is not read at all.
- Weapon proficiency: the class filter of the loot page (`DungeonLootModel.forClass`) plus the trained weapon skills of the profile (`combat.skills`, read with `C_SkillInfo.GetSkillLineInfoByID`): a weapon kind whose skill line is not trained is left out before any item request. When no weapon skill has been read the class filter stands alone.
- Trinkets: "Use:"/"Equip:" effects outside the offline fixture models stay unknown (`effectChanges`), which makes the comparison partial. A partial comparison is never a confirmed upgrade; it is listed as "stima parziale" only when the stats alone gain (existing rule), and a trinket with no valued stats has no gain and is not listed.
- Bug found on the way: candidates were accepted only when their inventory type equalled one type per slot, so robes (`INVTYPE_ROBE`, 38 of the 137 chest items of the catalogue) were dropped as a mismatch. Acceptance now uses `Upgrade.slotOptions`.
- Pool for a level-49 Druid over the real catalogue and the 1.60.1.71346 item export (offline count): ten armor slots 119 candidates (93 wearable at level 49), rings/trinkets/weapons 138 more (with Staves and one-hand Maces trained, 73 wearable and trained: 19 rings, 9 trinkets, 36 main-hand, 9 off-hand items; 111 with every druid weapon skill). No relic for druids in the catalogue range.
- Simulated tests only: **NOT RUN** on Forever.

## Per me with a build chosen by hand (owner report on 3.0.7, 2026-12-23)
- Owner (level-50 Feral Druid): "Selezionando come build orso-difesa non c'è nulla di consigliato." Root cause: the manual path of `UpgradeSuggestions.inventory` compared only the bags and the bank (`manualEstimates`); the catalogue pass ran only for a committed automatic build, and Activities, artisan offers and guild listings are skipped for a manual selection. With nothing better in the bags the list was always empty, for every class and profile.
- A manual selection now runs the same catalogue pass (`catalogueCandidates`, all Per me slots except main hand, off hand and ranged, which `Service:measure` still refuses for a hand-picked build) and scores each candidate with `scoreManualCandidate`: accepted when `Suggestions.manualEstimate` holds (simulation-only open points, known eligibility, positive delta) for that selection. Routes are built with `RewardEquipment.buildCache(..., accept)`. Activities quest rewards, artisan offers and guild listings stay automatic-only (their lists are pre-filtered by the automatic build).
- Comparisons are per profile: the memo key carries the selection key, a finished manual estimate is kept in the memo, the view keeps one selection object per (character, class, key) and the last scan of each profile (`profileScans`), so switching back reuses comparisons and shows the list at once while the scan rechecks character, level, gear and build.
- Item cache generation raised from 256 to 1024 entries: the catalogue of a level (each item under its ID and its link) overflowed two 256-entry generations, so every pass and every profile switch read items again.
- The item detail shows the catalogue routes and bag/bank copies of an estimate too (no action buttons for a manual estimate).
- Verified with a parametrized fixture (`tests/upgrade_profiles.lua`): Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock and Druid, automatic and every menu profile, each gets neck, cloak, chest, ring and trinket suggestions. Simulated tests only: **NOT RUN** on Forever.
## Per me with a build chosen by hand: every source (owner request on 3.0.8, 2026-12-23)
- Owner: manual builds should give the same kinds of suggestions as the automatic one. Four exclusions are removed. `Service:measure` refused main hand, off hand, ranged and bags for a manual selection; `UpgradeSuggestions.inventory` skipped those catalogue slots; `UpgradeView:readPersonal` skipped Activities, artisan offers and guild listings; and those three lists are filtered by the automatic build (Activities keeps a quest only when something about it is worth showing, `offerRows` and `GearOffers:options` keep only automatic gains).
- Same rules as the automatic build, per selection. Proficiency is `C_PlayerInfo.CanUseItem` plus the trained weapon skills of the saved profile (a property of the character, not of the build). Dual wield is the observed `CanDualWield`. Hand rules, two-hander vs main+off and the weaker ring/trinket slot come from `Upgrade.compare` unchanged. Oils and stones: `temporaryHands` also samples the hands for a manual selection. An enchant whose share of the worn item is unverified (`enchantInclusionUnverified:*`) is accepted in a manual estimate, as `isRecommendation` accepts it in the automatic list. A catalogue item whose only open point is an unscored Use/Equip spell (`effectPartial`, items marked `effectPartialOnly` by the reader) is admitted as an estimate, as the automatic build lists such items among its estimates. Owned copies and the other sources still need a complete estimate. Bags are compared by capacity (`Bag.compare`), which no build changes; the automatic build lists them too.
- Sources for a manual selection are scored inside the same inventory pass (one coroutine, the scan's memo keyed by selection, saved in `profileScans`). Inputs are `Activities.result.rewardQuests` (every candidate quest with item rewards, a new field; the existing quest lists and their priority are unchanged), `Service:offerRows(step, true, manual)` (an optional argument with the profile's loadout, the memoized measure and the manual test) and `GearOffers:list`. A finished pass runs a follow-up pass only when that data really changes: the reward quest/item key, the listing table, or the artisans and the identity of their recipe tables. Item arrivals keep using the existing follow-up passes. The automatic offer and guild scans are not run in manual mode; the activity scan keeps its schedule (manual mode calls `snapshot()` like the automatic one).
- Rows: `Suggestions.manualRows` returns the owned estimates and one acquisition row per item (none for an item owned or already in a catalogue slot); the source menu lists their kinds. Manual results stay outside `sourceGroups` (simulation).
- Fixed on the way: a loot (`BAG_UPDATE_DELAYED`) emptied a manual list for a moment because `retirePilotIfStale` dropped the projection for any manual selection that was not current. It now keeps a list that `refreshingList` admits, as the automatic path does.
- Not changed: rating conversions, the hit/expertise cap state and talent-based attribute bonuses are still not applied to a manual selection. Below level 60, a rating change on a manual estimate therefore stays partial and is not listed. Superseded by "Rating conversions for hand-picked builds" (3.1.0).
- Verified with fixtures (`tests/upgrade_profiles.lua` for every class and menu profile: catalogue, a proficient weapon, a quest reward, an artisan offer, a guild listing; `tests/equip_per_me_manual.lua`; `tests/upgrade_loading.lua` switch and event measurements). Simulated tests only: **NOT RUN** on Forever.

## Tracking and trainers (in-game report on 3.0.7, 2026-12-23)

- A press on "Traccia" or "Traccia la prossima tappa" may set `C_SuperTrack.SetSuperTrackedQuestID`: the press is the player's request, like Guidami's. It replaces the earlier "super tracking is never set" for journal quests only; user waypoints keep the ownership rule and are never super tracked.
- Trainers: the capital of the hearthstone (`GetBindLocation`, city or English district name) when it teaches the needed cap, else the documented trainer. The player's position is not used: automatic refreshes make no map query. Silken Thread vendors keep their earlier order (current capital, hearthstone, Orgrimmar).
- Recipes with one documented trainer keep it. Una's list (icy-veins NPC 3007) has no Nightscape Pants; Wowhead Forever comments place it with Hahrana Ironhide, Camp Mojache.
## Login preload, loading screen and read cache (owner request, 2026-12-23)

- Owner: "assicurati che la cache per salvare informazioni venga utilizzata in modo da non richiederle. Inoltre al login i caricamenti lunghi dovrebbero essere pre-caricati e l'addon dovrebbe mostrare la schermata di caricamento che c'è nel mockup fino a fine di questo caricamento".
- **Preload** (`Preload.lua`): starts on the first `PLAYER_ENTERING_WORLD` of the session and runs six steps in order from an `OnUpdate` pump on the Main event frame: Roster di gilda (core ready), Ordini e calendario (guild channel started), Profili e professioni (committed build, saved profession reads, reputation plan), Catalogo dei bottini (dungeon slot index, 150 items per slice), Equipaggiamento consigliato (the automatic Per me scan, first pass and the follow-up passes while items arrive) and Attività consigliate (Activities snapshot, which includes the profession advice). One slice per step per frame, more steps in the same frame only while 6 ms remain; the Per me and Activities scans keep their own 4 ms / 2.5 ms slices. Nothing runs in combat (`InCombatLockdown` or `UnitAffectingCombat`), and only out-of-combat time counts towards the timeouts. Each step has a timeout (15, 5, 6, 5, 10, 12 s) after which it is marked `partial`; a character outside the authorized guild ends the guild steps as `skipped`. The whole preload is capped at 30 active seconds. `Preload:progress()` gives steps done, total and the current label; the Diagnostica export adds one `preload |` line.
- Only the automatic build is preloaded: a hand-picked Per me build is a choice of the open page and is not saved across sessions. The page takes the preloaded scan over when it is built (`Service:takePreloadScan`); the scan checks itself that character, level, gear, bags and build are unchanged and starts again otherwise, so a stale preload cannot show wrong rows. Guild sync with other members is network traffic and is not waited for.
- **Loading screen**: the existing `LoadingView.screen` board, now over the whole window under the banner (rail and title hidden, clicks taken) as on the "Caricamento" board, with the preload's six steps (✓ done, … under way, ! partial, – skipped) and a bar of finished steps. It shows only if the window is opened while the preload runs, for at most 20 s from its first display, then the requested page is built; it never shows again in that session, and a window opened after the preload never shows it. A deep link (a notice, a comparison, "Cerca aiuto in gilda", a navigation with a card or target) ends the screen at once. Pages are not built while the screen shows, so the page and the preload never run the same scan twice.
- **Read cache** (`ReadCache.lua`):
  - item reads of the active character (`record.itemReads` in the private record): the parsed `UpgradeReader.item` of a plain item ID (and the same read for its default link), keyed by addon version, upgrade engine, client build and level, because tooltip requirement lines are character and level dependent. Stored as one compact string per item with a per-store string table (about 1.1 KB per item; plain tables would take several KB in the SavedVariables file). At most 400 items, trimmed least recently used first when 440 are reached; reads unused for 14 days, or of another version or build, are pruned at login for every character. Dropped on an eligibility change (talents, trained skills, level: `Service:invalidateEligibility`) and when an arrival shows the client's data changed. A `CanUseItem` yes is saved with the read and used only for reads restored from the save (a no is always asked again: it may only mean the client had not loaded the item).
  - quest titles and item names the client had to load (`settings.readNames`, account-wide): keyed by addon version, client build and locale, at most 800 of each kind; `NameCatalog.questName/itemName` fall back on them, so Activities no longer requests them again.
  - `upgradeItemLevels` gains the build key and is pruned with the item reads.
  - session caches: the reputation plan (`ReputationGuide.read`, again after a reputation, skill, quest or level event or after 60 s) and map names (`NameCatalog.zoneName`).
  - not persisted, on purpose: the guild roster and access state (authorization must come from the live client), the Activities result and the Per me comparisons (quest log, zone, bags and gear change between sessions; the saved Per me list `upgradeSnapshot` already covers the first paint).

## Rating conversions for hand-picked builds (owner report, 3.1.0, 2026-12-23)

- Owner (level-50 Feral Druid, "Orso · difesa · scelta a mano"): items with dodge, hit, crit and other ratings were never suggested. Root cause: `Service:loadout` read the client conversions, the hit/expertise state and the talent-based attribute bonuses only for the automatic build (`own and not selection`), so below level 60 every rating change of a manual estimate was `ratingPartial` (or `capUnknown` for hit and expertise) and `Suggestions.manualEstimate` refused it.
- **Rating conversions.** Rating per percent depends on the character's level, not on the build. `Service:ratingConversions(member)` (the former inline read: `UnitLevel` equal to the roster level, `UpgradeReader.ratingFactors` once per level) now feeds the automatic build and a build chosen by hand alike, for the stats the context weights per percent: the Bear, Cat and Retribution models and the generic `TANK` and non-Hunter `physical` tables, exactly the scope of the automatic build. Generic casters, healers and Hunters keep raw weights, as documented ("Fixes after the merge"). Another member is never compared with a hand-picked build (`Service:loadout` returns nil), and a client that gives no conversion leaves the estimate partial and unlisted below 60, as before.
- **Hit and expertise cap state: applied.** The current percentage (`UpgradeReader.combatState`: the character pane's `GetCombatRatingBonus(CR_HIT_*)` plus `Get*HitModifier()`, and `GetExpertise()`) comes from the character's gear, race, weapon skill and committed talents, which a role chosen by hand does not change. What depends on the role is the target, and it already comes from the chosen context: `capRules` picks melee, ranged or spell hit by the chosen scale and gives a tank the second expertise band up to the parry cap (0.4), while a damage dealer stops at 6.5%. The dual-wield band past the hit cap uses the observed `CanDualWield`, now passed to `Upgrade.manualContext` (the cap bands were built before dual wield was set, so a manual melee had no past-cap value).
- **Talent-based attribute bonuses: the character's committed ranks only.** For a hand-picked build `applyLocalAttributeTalent` reads the ranks from the committed scoring profile (`MemberProfiles:scoringProfile`, never a rank the chosen role would assume) and the observed primary stat (`combat.primary`), and the scale gate from the chosen context. So a Shaman with Ancestral Knowledge and Intellect as primary keeps the bonus in a hand-picked caster or healer profile, and does not get it in a physical one; a Druid's Heart of the Wild or Living Spirit applies only to the caster or healer scale it was sourced for. Nothing applies without a committed build. The ratios, nodes and the 1.60.1.71346 build check are unchanged. The older `mode` simulation of `Service:compare` keeps no talent bonus.
- **Cache keys.** The cached conversions carry `Service.ratingRevision`, moved by `Service:setRatingFactors` whenever they change (a level, an eligibility change, a lagging level read). The loadout carries it; the Per me memo key appends it; a scan records it after its loadout (`itemObservation.ratings`) and restarts, without reusing its memo, when the service's revision differs. A level-up already restarted through `scan.level`; the revision also covers a conversion change at the same level and the per-profile scans kept in `profileScans`. ReadCache and Preload are unchanged (item reads stay keyed by level; the preload scans the automatic build only).
- **Not available: defense, parry and block rating.** The reader measures `CR_DODGE`, `CR_HIT_MELEE`, `CR_CRIT_MELEE`, `CR_HASTE_MELEE` and `CR_EXPERTISE` only (`UpgradeReader.ratingFactors`), and no table weights defense, parry or block rating per percent (Bear `percentages`, Paladin `Paladin.weights`, `level60RatingsPerPercent`). Defense also has no sourced level-60 rating per skill point in `docs/research/gear/scoring/forever-stat-weights-71542.md` (parry 15 and block 5 per 1% are sourced, but are not read from the client). So below level 60 a defense, parry or block rating change stays partial for the automatic build and for a hand-picked build alike, and an item whose only gain is defense is not listed. Making it complete needs a client read of `CR_DEFENSE_SKILL`, `CR_PARRY` and `CR_BLOCK` through `GetCombatRatingBonusForCombatRatingValue` checked on Forever, and a sourced per-percent (or per-skill) weight for defense.
- Verified with fixtures: `tests/upgrade_profiles.lua` at level 50 with a client that answers conversions (Bear, Cat, Warrior and Paladin `generic:TANK`, Rogue `generic:physical`: the rating items of neck, cloak and chest are listed, the neck estimate has no rating or cap mark; the same scan is kept with the same conversions and restarted after they change), without an answer (still partial, not listed), and defense (partial); `tests/upgrade_evidence.lua` U21 for Ancestral Knowledge in a manual profile; `tests/equip_per_me_manual.lua` now allows the level and conversion reads in manual mode and still forbids talent and specialization getters. Simulated tests only: **NOT RUN** on Forever.

## Defense, parry and block readout (3.1.1)

- Defense, parry and block rating stay unscored below level 60. No sourced weight for defense skill exists in the repo and the client conversions were never confirmed on Forever. `UpgradeReader.defenseReadout` only reports what the client answers (CR_DEFENSE_SKILL, CR_PARRY, CR_BLOCK through GetCombatRatingBonusForCombatRatingValue per 100 rating, GetCombatRating, GetCombatRatingBonus, UnitDefense and the dodge, parry and block chances) as a Diagnostica line. Scoring waits for the owner to confirm the numbers in game.

## Completing the planned functions (2026-12-23)

Owner: "Voglio un addon che contenga tutte le funzioni previste, funzionanti al 100%". The specification and the mockup were compared with the code; these were the gaps. The readings below are ours, and each can be changed by the owner.

- **Leveling routes** (`ProfessionRoutes.lua`): Alchemy, Blacksmithing, Enchanting, Engineering and Tailoring get the steps of the Wowhead Forever leveling guides, for Horde characters like the other guides. The crafts of a step are the guide's average scaled to the points left, always labelled "stima"; materials per craft are exact. The live recipe read only adds the line about another craft already covered by the bags. A recipe not known to be learned names its source; the Enchanting trainer above 225 is Annora, inside Uldaman. The old Blacksmithing material check is no longer reachable below the cap.
- **Guidami in production.** "All planned functions" is read as including Guidami, so its debug gates are gone. The world map zone label keeps the exact build 71542 gate and the diagnostics stay debug-only.
- **Race window** (`RaceHud.lua`, `UI:refreshRace`): presents the local ledger only. The place and prize use `Scaglie.award`, tie rule included. Points arrive when the organizer confirms them, so the "+N pt" starts from the middle of the screen and not from the target. One race at a time, the first to end. Closing hides that race for the session. Sounds follow the notification sound preference.
- **Suspended client**: `Release:listen` accepts only the administrator's release record in the guild channel, saves it and asks for `/reload`. It sends nothing and resumes nothing by itself, because a reload rebuilds every service safely. A client that is offline when the floor is lowered hears it at the administrator's next login or change.
- **Played time** (`PlayedTime.lua`): one `RequestTimePlayed` 12 s after login. The chat windows that listen to `TIME_PLAYED_MSG` are unregistered for that answer only and registered again on the next frame, or after 10 s without an answer.
- Left out on purpose: redeeming in the Bottega (owner: later version), auction prices and CurseForge publication.
- Simulated tests only: **NOT RUN** on Forever.

## Forever probe in the diagnostics report (3.2.1)

- Goal: one in-game session of the guild technician (level-50 Feral Druid, 1.60.1.71619) confirms every assumption at once. `ForeverProbe.lua` (debug builds only, removed from production packages like the other debug files) appends compact `PROBE <section> | key=value` lines to "Raccogli diagnostica", after every existing line, so earlier report parsers and tests are unaffected.
- Inventory of what the code assumes and the line that confirms it: the level-60 rating table and the client conversions (`PROBE cr`, `PROBE scoring`: every `CR_*` global the client defines, `GetCombatRatingBonusForCombatRatingValue` per 100, `GetCombatRating`, `GetCombatRatingBonus`, then `UpgradeReader.ratingFactors` and `combatState` as scored); the spell and ranged rating scope that keeps casters, healers and Hunters on raw weights (`CR_HIT_SPELL`, `CR_CRIT_SPELL`, `CR_HASTE_*` against melee); the character pane (`PROBE stats/physical/damage/crit/spell/defense/hit/power`, the Camelot PaperDollFrameStats calls); the Feral form assumptions of engine 7 (normalized 1.0 s Cat and 2.5 s Bear swings, Agility to AP in Cat, Strength in Bear: `UnitAttackSpeed`, `UnitAttackPower`, `UnitStat` read in each form, `PROBE forms`); the talent and role reads behind the Bear/Cat choice (`PROBE talents`: the live committed read and `MemberProfiles:scoringProfile`, Feral ranks, `DruidUpgrade.scale`); weapon skills (`PROBE skills`); temporary enchants (`PROBE enchant`: `C_Item.GetWeaponEnchantInfo` per `Enum.WeaponSlot`, the legacy `GetWeaponEnchantInfo`, and `UpgradeReader.temporary`); the shield block value of engine 7 (`PROBE shield`: stat 48 of item 1203 and the tooltip of 12602, `PROBE strings` for `SHIELD_BLOCK_TEMPLATE` and the other parsed templates); unmapped `GetItemStats` keys such as school damage (`PROBE itemstats`, `?` marks a key the reader does not map); the Interface number (`PROBE header`); and the existence of every guarded client function (`PROBE api`).
- Build gates found by the inventory: talent-based attribute bonuses, the manual Druid form read and the Hunter, Rogue and Shaman notes were verified on 1.60.1.71346; the Guidami recipe opening and the world map farming layer (with its Guidami zone label) on 1.60.1.71542. They used to need exactly that build, so on the owner's 71619 all of them were off.
- **Build gates: same client, verified build or later (3.2.1).** The owner confirmed that the live build is the latest one of the same 1.60.1 client, so data verified on an earlier build of that client stays valid. Every gate now reads `addon.buildAtLeast(client, "1.60.1", <verified build>)` (Base.lua): same version string, numeric build at least the verified one; a non-numeric or missing build, a lower build or another client version is off. The project checks stay where they were (UI world map layer, Guidami recipe opening), and each gate's comment names its verified build. This supersedes the exact-build wording of the Guidami world map label entries above. Tests cover lower → off, verified → on, newer → on and another version → off (`tests/forever_probe.lua`, the Arcane Mind test in `tests/upgrade_evidence.lua`, `checks/farm-inventory-gate.lua guidami-*`, `checks/guardian-gloves-relog.lua` with a native `ProfessionsUtil` source). `PROBE gates` prints each gate as `name[>=build]=on|off`.
- Further probe sections asked by other threads: `PROBE played` (type of `RequestTimePlayed`, `NUM_CHAT_WINDOWS`, `ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG")`, and whether the private record has `playedSeconds` and `playedByLevel[level]`, as set/unset only, never the values); `PROBE racehud` (`SOUNDKIT.LOOT_WINDOW_COIN_SOUND` and `LEVEL_UP`, `UIParent` centre and size); `PROBE professions` (the profession APIs and `WOW_PROJECT_ID`, then with a profession window open the route recipe of the current rank from `ProfessionRoutes.step(skill, "Horde")`: `GetRecipeInfo(id).learned` and the `GetRecipeSchematic` reagents next to the route's own materials, otherwise `no window`); `PROBE spellnames`, `PROBE itemnames` (an uncached item prints `loading` and is requested, so the next press names it) and `PROBE maps` (route vendor maps, a bounded search under Kalimdor 1414 for a map named Hyjal, `GetBestMapForUnit`). Spell, item and map names are game data, not personal data.
- Every read goes through `pcall` and `Platform:plain`: a missing function prints `missing`, a failing call `error`, a secret value `secret`. Privacy: no character name (only class, race and level tokens), no guild name or hash, no GUID, no realm; equipped items by ID only, tooltip text only for the two catalogue shields. `tests/ui_smoke.lua` scans the whole report for the guild name, its digest, the stored hash, member names and GUIDs; `tests/forever_probe.lua` covers missing functions, a failing call and secret values.

## Auction prices of the materials (owner request, 2026-12-23)

Owner: World of Tools is used for auctions today; use our own algorithms when it is missing, reproduce what is missing, and connect Auctionator too. This supersedes "auction prices" in the list left out above.

- **Sources** (`AuctionPrices.lua`): World of Tools, Auctionator, own readings. The most recent day wins, in that order on the same day. A merchant price replaces an auction price that is not lower.
- **World of Tools** has no public price function, so its SavedVariables are read (`auctionData`, layout of 1.3.6). Its license and its AGENTS.md forbid use as a reference without written permission; the owner stated on 2026-12-22 that they hold the authors' permission. No code is copied. A changed layout gives no price, never an error.
- **Auctionator** is used only through the public functions it offers to other addons. Its AGENTS.md forbids use as a reference: its scan code was not used.
- **Own readings** follow the idea of a quick reading at every visit, with a different method: `C_AuctionHouse.SearchForItemKeys` for the tracked materials only (100 per request) instead of a scan of the whole house. A search by the player or another addon cancels it. It is skipped when Auctionator is loaded or World of Tools scanned in the last 7 days, because two searches replace each other's list. Browse results of any search are read too. The neutral houses are ignored: they are another market.
- A lowest price under half of the median of at least three earlier days is taken for a bait: the median is used.
- **Cheapest recipe**: cost of what is missing for 5 points, with 1 craft a point for orange, 1.5 for yellow and 4 for green (estimates), over learned recipes with every price known. It is a line next to the suggested step; it does not replace the step of the guide.
- Simulated tests only: **NOT RUN** on Forever.

## Per me after a timed-out preload (owner report, 3.2.1, 2026-12-23)

- Owner (level-50 Feral Druid, about 400 catalogue reads): the login preload ended with `equipment=partial` (the 10 s step timeout), then Equipaggiamento › Per me kept loading. Diagnostica stayed at `snapshot=loading | generation=5` over three presses minutes apart: the fifth pass of the preload's scan was still unfinished and had never published a list.
- **Root cause.** (1) The equipment step timed out mid-pass and the preload stopped, so nothing advanced the scan until the page was open: the page's own slices (a few milliseconds per frame, only while Per me is on screen) were the only thing moving it. (2) The page waited for the whole first pass before it showed anything (`blocking = worker and not rows`), with no bound. On slow reads that pass outlasts a short visit, so every visit showed loading and the generation never moved. (3) A restart before the first pass finished (new gear or bags: an oil, an auction house visit, `loadoutRevision 1/5 bagRevision 1/7`) dropped the unfinished pass and its rows, and the page went back to loading from nothing. (4) An item the client never sends, or knows with no stats (`GetItemStats` answers nil, as for 11122 and the ranged 263411 in the probe), stayed `upgradeLoading` forever: every pass was `pending`, and every unrelated `GET_ITEM_INFO_RECEIVED` for it started another follow-up pass, so the page never settled. The "wait while a worn piece is read" rule (`equipmentComparisonPending`) was not involved: the report has `pending=false`.
- **Resumable scan.** A scan the equipment step leaves unfinished goes on after the preload (`Preload:continueScan`, one slice per frame out of combat, at most `Preload.backgroundCap` = 90 active seconds), until its first pass is over or the page takes it over. The page takes the same scan (`Service:takePreloadScan`) and continues it; it never starts from zero because the step timed out. The Main.lua frame stops its `OnUpdate` once `Preload:idle()`.
- **Bounded first list.** The page shows a list at once when the preload handed over a scan, and otherwise after `firstListWait` = 2 s: past that, an unfinished pass shows its live list (`Suggestions.listRows`, the rows table the worker is filling) as a provisional list, made again at most once a second and when the pass ends. An empty provisional list reads "Nessuna miglioria per ora · N oggetti letti" instead of the loading message. A restart before any pass finished keeps that live list as `scan.provisional`, so a list on screen never goes back to loading.
- **Bounded wait for items.** Inside the Per me scan, an item still `upgradeLoading` `Service.itemWait` = 10 s after the first read that found it loading is set aside for the session (`Service.unavailable`, reason `upgradeItemUnreadable`): the scan stops counting it as pending and stops asking for it. A worn piece set aside leaves its slot unknown (comparisons for that slot stay incomplete), a catalogue item is left out. An arrival that makes the item readable brings it back and its comparisons are made again (`rereadAt`). Confronta and the other callers keep their own waiting.
- **Diagnostica.** After the `snapshot=` line, Equipaggiamento · Per me adds `scan | phase=… | worker=… | pass=… | elapsed=… | since_first=… | read=… | rows=… | provisional=… | waiting=N:ids | set_aside=N:ids | retry=… | from_preload=… | list=loading/provisional/saved_snapshot/published | loading_reason=… | reading_for=…`. The phase is the worker's (`loadout`, `catalogue`, `bags`, `score`, `sources`); the reason says why the page still loads (`first_pass`, `secondary_scans`, `build_transition`, `provisional_list`, `follow_up_pass`, `retry_due`, `equipment_reread`). Times are measured to the last slice and the last page read, so the line makes no client read. Waiting and set-aside items are printed by ID (at most 8) with their count; they are catalogue or equipped item IDs, as in the `Equip` lines. The preload line adds `background=running/done/capped/none` with its active seconds.
- Verified with `tests/login_preload.lua` 6a–6c: data shaped like the owner's (347 catalogue reads, one in four never arrives, one in eight known with no stats, worn trinkets with nil and empty stats, slow reads, equipment step timed out mid-pass). On c9360fd: first list 5.6 s after the preload, 5.3 s even 30 s later (the scan had not moved), 6.7 s for a fresh scan, and the page never settled. Now: first list at once after the timed-out preload and after the background pass, 2.4 s for a fresh scan, no loading cycle across a gear and bag change mid-pass, settled with 110 items set aside. Simulated tests only: **NOT RUN** on Forever.

## Scoring from the Forever probe (3.2.2)

Input: the owner's 3.2.1 diagnostics report (client 1.60.1.71619, level-50 Feral Druid). Engine version 8.

- **Rating conversions.** The client read the level-60 table at level 50, for melee, ranged and spell alike. `Upgrade.applyRatingFactors` sets a conversion for every stat a model weighs per percent: the player's own client reading first (for the scored attack kind: spell for casters and healers, ranged for Hunters, melee otherwise), else the level-60 table. Other members, a client that does not answer and levels below 60 no longer leave a rating change partial. The hit and expertise caps take the same fallback (`Upgrade.capFactors`); another member's current hit and expertise stay unknown, so a change of those stays `capUnknown`. A held loadout whose client conversions are retired falls back to the table and drops its cap state.
- **Generic roles per percent.** The "spell or ranged ratings may convert differently" reason for raw weights is answered: they do not. Tank, physical (Hunters included), caster and healer tables now derive per-percent weights from their sourced per-rating weights and the table. No new weight was introduced.
- **Unmapped keys.** Resistances (holy, fire, nature, frost, shadow, arcane, as `<SCHOOL>_RESISTANCE` and `RESISTANCE1..6_NAME`, with or without `ITEM_MOD_..._SHORT`) and `ATTACK_POWER_VS_<BEAST|DEMON|DRAGONKIN|ELEMENTAL|GIANT|HUMANOID|MECHANICAL|UNDEAD>` are known stats with zero weight; the repository has no rule for conditional attack power. They show in the comparison detail with 0 points. The repository's item catalogues carry item IDs only, no stat keys, so the probe keys were the only unmapped keys found. School spell damage (`ITEM_MOD_<SCHOOL>_DAMAGE_DONE_SHORT`) stays deliberately unknown (class-specific value, existing tests).
- **Shield block value**: the tooltip fallback already parsed `SHIELD_BLOCK_TEMPLATE`; a test now covers the probe's `"%s Block"` form.
- **Temporary enchants** are confirmed on 71619 (`docs/FOREVER-API.md`). No gate depended on the API being unconfirmed; an active oil or stone is named and does not count (owner, 2026-12-25).
- **Defense.** One rating is one defense point (per100 = 100), but the probe read `GetCombatRating(CR_DEFENSE_SKILL)` = 0 with 9 rating worn and `UnitDefense` is missing. Tanks keep their sourced per-rating defense weight, now also below level 60. `Upgrade.defensePerPoint` stays nil (TODO: the owner's test removing 6 defense without Agility). Setting it to `{ miss = 0.04, dodge = 0.04, parry = 0.04, block = 0.04, critTaken = 0.04 }` replaces the tank defense weight with the avoidance a point gives: Bear miss and dodge (miss at the dodge weight before Natural Reaction), Warrior and Paladin miss, dodge, parry and block. No source values crit taken, so it adds nothing until one is sourced: enabling the flag today would lower a Bear's defense from 1.77 to 0.18 per point and raise a Warrior's from 1.0 to 2.24. Tests run with the flag on and off.
- **Missing client functions on 71619**: `UnitDefense`, `GetItemIcon`, `C_SpecializationInfo.GetNumSpecGroups`, `CombatLogGetCurrentEventInfo`. Every use was already guarded; `Widgets.setItem` adds `GetItemInfoInstant` as the last icon source.
- Simulated tests only: **NOT RUN** on Forever.

## Defense confirmed in game (3.2.2)

- Owner's test on 71619: removing the neck 274385 and the ring 274642 (6 defense, no Agility) moved dodge from 22.724% to 22.484%, exactly 0.04% per point; Agility stayed 127 and `GetCombatRating(CR_DEFENSE_SKILL)` stayed 0. `Upgrade.defensePerPoint` is now on: 0.04% miss, dodge, parry, block and crit taken per point, each tank model valuing only what it can use (Bear: miss, dodge, crit taken; Warrior and Paladin tanks: all five).
- Crit taken is valued as a miss: a critical hit deals twice the damage, so 1% fewer crits saves one normal hit per hundred, as 1% more avoidance does. This replaces the per-rating defense weights (Bear 1.77, Warrior 1.0), which came from sources where defense also bought crit immunity at level 70.

## Technical log: access pauses are not faults (3.2.3)

- Owner report: the Diagnostica technical log listed "L'accesso ai dati condivisi è stato sospeso" (Errore) several times a day for several versions. Cause: every time the client briefly reported no guild (`IsInGuild` false, no guild club, no `GetGuildInfo` name: a loading screen, zoning or a reload), `Core:refresh` evaluated the state as `unknown/checking` and `clearSession` logged an access fault before the session came back on the next read.
- Now only a real loss of access is logged: a denial (hash mismatch, another guild) or a change from one guild key to another. A pause is not logged. Entries already in the log stay until "Svuota" or the 30-day limit.
## Per me steady list (3.2.3, owner report on 3.2.2)

Owner: after the 3.2.2 fix the list no longer loads, but it updates in short bursts and the docked detail disappears and reappears for a few seconds after opening.

- **Cause.** The docked detail was tied to the row object and to a finished pass: `openPersonalDetail` refused any entry while `scan.worker` ran, so every follow-up pass (arrivals, retries, offer and activity scans coming back) made the open detail stale, the reopen failed, the wide pane closed it and showed the empty panel, and the end of the pass auto-picked an item again (often a different one). Each projection rebuild (every few seconds even when idle, because the offer scan hands back a new table) also reopened the detail from scratch, resetting its scroll. Provisional rebuilds ran once a second whatever they showed.
- **Selection by identity.** The selection is the item (identity, else link, else ID) and its slot. After a rebuild the view looks for it on the visible page, then on every page, and hands the new entry to `UpgradeItemDetailView:rebind`, which only swaps entry, projection, callbacks and route objects when `Detail:signature` (everything the panel draws: gain, level, quality, icon, status inputs, replaced item, role percents, stat changes, routes, catalogue sources) is unchanged; otherwise it draws again without hiding the pane and keeps the scroll for the same item. An item no longer listed keeps its panel, stale, while `scan.worker` or a provisional list runs; once the pass is over a docked panel closes and the first item is picked as before.
- **Updating rows.** A row picked during a pass opens through a `canShow` callback (entry in the current projection, owner's result current or kept by `refreshingList`): the panel shows as updating with its actions disabled; the strict `isCurrent` gate for actions is unchanged. The automatic pick of a wide pane still waits for a current list (strict), so nothing is auto-picked on a list that is about to change.
- **Updating marker.** "In aggiornamento" takes the gain caption's line instead of inserting a line, so it never moves the panel.
- **Refresh rate.** From one provisional list to the next (same pass table, no outdated build), the view builds the new projection but adopts it only if `View:listSignature` (row identities, order and every displayed cell) differs; otherwise it keeps the old one and takes the new offer, activity and guild tables. Rows have no action during a pass, and the publish always rebuilds.
- **Rows in place.** Row, band and action frames are anchored again only when their position changes. The page is kept by the identity of its top row unless it is the first page or the player turned it.
- Verified with `tests/login_preload.lua` section 7 (owner-shaped data, fresh scan, a row picked on the provisional list, 60 s of later passes): detail never hidden, drawn once for one change of its item, selection never lost, no page or scroll move, no provisional rebuild without a visible change (4 skipped). On cac9691 the same test fails: no detail on the pick, the auto-picked detail hidden for 125 frames, drawn 12 times, 3 no-change provisional rebuilds. Simulated tests only: **NOT RUN** on Forever.
## Map buttons and recipe prices (owner request, 2026-12-23)

- `WorldMap.makeRoom` runs before any map opens and closes the main window (`WorldMap.beforeOpen`, set by the UI). Quest maps go through `Navigation.openQuest` for the same reason. Closing the map does not reopen the window. Guidami's window is separate and stays.
- Recipe prices are never estimated: no verified Forever source lists them. They are the last ones shown by a trainer (saved per character, as reputation can change them) or by a merchant for a route pattern (per realm and faction, limited stock included).
## Sblocca accesso (owner request, 2026-12-23)

- The tab "Attunement" is "Sblocca accesso" everywhere, old release notes included. Internal names (`rewardAccess`, preview views) stay.
- Where one member's key opens for the group, the page says so first and then shows the personal route (`RewardKeys.lua`, texts in `L.accessKeyRoutes`). Progress comes from read-only item counts and quest flags of the current character and is never shared. A finished quest closes the steps before it; an unreadable fact leaves the step to do.
- Routes checked for the Horde only are not shown to the Alliance. The Barrow Deeps quest IDs are not known, so its steps carry no progress.
- Sources disagree on whether the Dalaran Sewer Key comes on accepting or completing Heart of Disruption: the step only says the quest gives it.
## Reputation rewards page (owner feedback on 3.2.2, 2026-12-23)

- Owner: make the rewards easier to reach, perhaps on a page of their own, with a filter for what the character can use by class; some lists looked incomplete.
- The chosen reputation has two tabs, "Guida" and "Ricompense". The tab stays while browsing the list on the left, so comparing the rewards of several reputations takes one click each. The guide keeps up to six next rewards and a link to all of them.
- "Ricompense" lists by reaction, consumables last, and opens on "Per me". The chosen reward shows the points left, the requirement, its level versions, the vendor, the map button and the client's own tooltip text. In a narrow window the reward replaces the list, with a link back.
- One rule decides what a class uses: `DungeonLootModel.forClass`, shared with Avventure › Bottini. Since 2027-01-01 both pages ask `UpgradeSuggestions.suits`, which adds the lighter armor that may be suggested to one of the builds: a piece counted as an improvement was listed under the other classes. "Per me" does not hide what only needs a level, a skill rank or a standing.
- A reward sold at several levels is one row (`versions`), shown at the best level the character can use. Consumables (`minor`) are listed but never become the next goal.
- Next goals and Home suggestions now also skip rewards of other classes.
- Rewards without a Forever source or item ID are left out and listed in docs/FOREVER-REPUTATIONS.md, not guessed.

## Loading everything at login (owner request, 3.2.4, 2026-12-23)

- Owner: Artigianato › Ricette › Ricette mancanti stayed on "Lettura delle ricette in corso…" on every open; "once inside the addon I want only local, fast updates". He also accepted keeping the loading screen until the preload is over, with visible progress and a button to enter at once.
- **Root cause (Ricette mancanti).** `RecipeChecklist:read` checked 8 catalogue items every 0.5 s, whether or not the client had to be asked, and kept nothing across logins. Leatherworking has 433 candidate items: about 27 s for a pass, plus 8 s before the retry pass of unresolved items, on every session (53.5 s in `tests/page_loading.lua` on 5b3c785). A trade-skill event (`TRADE_SKILL_LIST_UPDATE`) restarted the pass from zero.
- **Recipe reads saved** (`ReadCache.recipe`, `ReadCache.rememberRecipe`): the parsed recipe of `RecipeItemReader.read` (spell, profession, rank, level, name, bind, restriction, specialization) is kept in `settings.recipeReads`, account-wide, because nothing in it depends on the character (the requirement lines are parsed without their color). Key: addon version, client build and locale; schema checked; bounded to `recipeLimit` = 2000 entries, least recently used out; pruned at login like the other stores. Only complete reads are kept (a name and a known bind); a read still waiting for the server is never saved, and an item the client never resolves is read again next session (it is not stored as a negative). `Exchange:metadataFor` uses session memo, then the saved read, then the client, and says which (fourth return value).
- **Checklist budget.** Items already read cost no client request and are checked at once (up to 600 per slice); only client reads are bounded (8 per 0.5 s on the page, 24 per frame in the preload); the retry pass waits 8 s on the page, 3 s in the preload. Learned/unlearned status is read live every time (it is local and cheap), so the missing list is never stale; it is not itself saved.
- **Preload step 7, "Ricette delle professioni"** (timeout 20 s): reads the catalogue of each profession of the character, then warms bags, bank and the board lists (`find("bags"|"O"|"W")`). `done` when every item resolved, `partial` when some never answered (they stay "da verificare" on the page, which goes on with the same job). A warm login reads the 433 Leatherworking recipes from the save with zero client requests.
- **Gear offers.** Equipaggiamento › In gilda sent its guild probe when the page opened and held an empty list on "Lettura delle offerte di gilda…" for 3 s for the replies. The Ordini step (and the recipes step, if the channel was not ready yet) now sends the probe; only the first probe of the session holds the empty list, later probes (every 90 s) update it in place.
- **Avventure consigliate after a level-up.** A level change dropped the recommendations and showed the skeleton for the new scan (about 3 s); the last recommendations now stay on screen and are replaced in place.
- **Loading screen until the end.** `Preload.screenCap` (20 s) is gone: the screen stays while the preload runs. What bounds it is unchanged in kind: per-step timeouts (15, 5, 6, 5, 10, 12, 20 s; a step that never answers ends `partial` and the preload moves on) and the global active-time cap, raised from 30 to 60 s because a seventh step was added and the screen now waits for it. Combat pause, the 6 ms frame budget and deep links ending the screen are unchanged. The screen shows "N/7 · current step" above the bar and an "Entra subito" button: it ends the screen and builds the requested page with what is ready, while the preload continues in the background (same path as a deep link). The button is hidden on the guild-check screen (no preload running).
- **Audit** (`tests/page_loading.lua`, run by `scripts/check.sh`): the preview fixture guild plus the Leatherworking catalogue, real 0.1 s frames, the preload run to its end, then every view of `Fixtures.views` (98) opened in turn, counting the seconds until no skeleton (`LoadingView`) and no loading line (the Locale keys with "Lettura/Caricamento/Sto leggendo/in corso") is on screen. Before (5b3c785): Ricette mancanti 53.5 s, In gilda 3.5 s, Avventure consigliate 3.0 s (after a level change), every other view 0 s. After: every view 0 s; the check fails if any listed view opens on a loading state or any view stays loading past 30 s. Item arrivals are instant in this world; the server latency case is in `tests/login_preload.lua` (cold login with items that arrive in 0.3–1.5 s, warm login, items that never arrive).
- Not moved to the preload: the game calendar events of Eventi › Calendario (an opt-in toggle that asks the server when pressed), per-row "Caricamento oggetto…" names in Bottini and the race window (rows update in place as names arrive), the artisans' recipes of Artigianato › Nuovo ordine (network replies from other members, shown only while the list is empty). Simulated tests only: **NOT RUN** on Forever.
## Recommended expeditions: quests and loot (owner report on 3.2.3, 2026-12-23)

- Owner (level-50 Feral Druid, active build Cat): Maraudon showed "Nel bottino noto non c'è niente che ti migliori" while useful items drop there, and quests to hand in could not be told from quests to do.
- **Loot, causes found in the code.** `Loot.evaluate` kept only complete gains for the automatic build, while Per me also lists partial estimates; it ignored the profile chosen by hand in Per me; and it said nothing about items that serve the other role. Which of the three hid the owner's items is not confirmed: no in-game report names an item.
- `Loot.useful` is a separate list for the page. `loot.upgrades` (complete gains, best per slot) keeps feeding the Home, the priority of an expedition and Per me, so their counts do not change. The estimate rule is shared with Per me (`Suggestions.likelyGain`). The companion role is tank with physical damage and caster with healer, which share armor. The chosen profile lives on the upgrade service (`chosenProfile`) for the session, as before in the view.
- **Quests.** A quest ready to hand in goes to `turnIn` of its expedition and does not raise its priority: the dungeon has nothing left to do for it. Objectives come from `C_QuestLog.GetQuestObjectives`, in the game's own words; without an answer the row has only a hint.
## Listed learning prices and procuring first (owner request, 2026-12-23)

- `ProfessionCosts.lua` holds published prices, which supersedes "recipe prices are never estimated": they are always shown with "circa". Sources: classicwowforever.com and timesaver.gg, equal wherever both list a price. The owner's trainer asked 36 silver for Nightscape Pants (listed 40) and 4 gold 50 silver for Artisan (listed 5 gold), which fits a 10% discount. foreverwiki.net and wow-forever.gg carry other figures labelled Classic data and were not used. Missing prices stay missing.
- The step order of the Leatherworking batch: gather or auction purchase of the missing quantity, then bank and mail, then crafts. Missing = total - bags - last stock read in bank and mail. An unread or stale reserve is checked first, because the missing quantity is unknown. When only vendor supplies are missing, the bank stays first.
- Guidami titles the step "Procurati" while the source is not chosen on the page; the page card keeps "Raccogli" beside its Raccogli/Asta switch.
- The rank notice uses the open trainer's list, matched by the English service name the Italian client shows ("Artisan Leatherworking"), or the documented cap of the recipe's trainer. It needs the rank's level and skill.
## One recommended recipe, grouped Home, item-led reputations (owner request, 2026-12-23)

- Owner: at Leatherworking 205 Home said Tough Scorpid Gloves, the guide Nightscape Pants and the materials box Nightscape Headband. Three separate choosers existed (`ProfessionAdvice.craftOptions`, the guide bands, `Prices:cheapest`). `ProfessionChoice` is now the only one for what the player reads; Home repeats the text of `RewardRecipeMaterialsView.nextStep`.
- Rule: the guide's recipe, unless a learned recipe costs under 90% of it per point (owned materials free, both at the same prices, estimated crafts per point by colour). The cost of learning is not counted. The margin keeps small price changes from moving the advice. Without a reading of the current rank or a full price there is no comparison.
- A recipe outside the guide is planned in lots of five (exact counts only inside a documented orange range), then the colour is read again.
- Home suggestions are chosen as before (one for each subject in turn), then shown grouped by subject. The row chips naming the subject are gone: the caption says it.
- Reputation rewards are compared by `ReputationGains`, a few for each refresh while Home is open. They start after Home has been open for a second and after the login search of Per me, so they never change the order in which Per me reads its items. Current level and class only, recipes and consumables excluded. What can be taken now comes first, then the fewest missing points; PvP reputations last. A reputation without an improvement is not proposed on Home.
## Reputation items at login (owner request, 3.2.4, 2026-12-23)

- Owner: no waiting once inside the addon. Since the grouped Home, its reputation items appeared a few seconds after opening it: `ReputationGains` compared the rewards only while Home was open, 12 per refresh (0.5 s), after Home had been open for a second and after the Per me scan of the login. Measured on the login test world with improving rewards: the first item 7.3 s after opening Home on a cold login, 4.4 s on a warm one; Ricompense "Per me" showed 115 (cold) and 97 (warm) of 245 names as "Caricamento…".
- **One comparison per session.** `core.reputationGains` replaces the copy each Home kept. Preload step 8, "Ricompense delle reputazioni" (timeout 8 s, after every other step so Per me keeps its read order), asks the client for the names of every reward the Ricompense "Per me" list and the faction detail show (16 per frame, at most 5 s of waiting, saved in `ReadCache` names; a saved name asks nothing), and runs the comparison within what is left of the frame budget (up to 40 items per frame). Afterwards `Core:tick` runs a slice (12 items, 4 ms) every 0.5 s, out of combat, only when a pass is due. Home only reads the result and redraws when it or the standings change.
- **Invalidation.** A new pass starts on a new character, a level (`context.level`), new gear or a new build (`Upgrades.personalRevision`, moved by `dirty(true)`; nothing runs while `equipmentComparisonPending`). The last complete result stays on screen until the pass ends: no loading state. A standing change (UPDATE_FACTION) compares nothing: which rewards are compared depends on level and class only; the pick of one item per reputation (`ReputationGuide.upgrades`) is made at each draw with the new standings.
- **No double comparison.** Comparisons go through `Upgrades:measure`, whose item reads come from `ReadCache` when saved. The Per me scan memo is not shared: its keys are bag links and catalogue items, which barely overlap the reward IDs, and it lives only inside a scan resume. A client item still loading is asked again after 0.5 s, at most 20 times a pass (it was once per refresh).
- **Item store bound 400 → 600.** Per me already keeps about 400 reads on the owner's character; the 70–170 wearable rewards would push the oldest catalogue reads out at every login and the next login would ask the client again. 600 reads are about 660 KB in the SavedVariables file.
- Ricompense needs no comparison: its "Per me" filter is by class and profession data. Its names now come from the preload (saved for the next logins). The pages still call the client name function first, as before, and fall back to the saved name.
- Cost: the cold preload of the test world takes 14.7 s instead of 12.7 s; a warm one 3.4 s with no client request. An item that never arrives ends the step `partial` by its timeout and the background slices go on.

## Italian names from QuestIT (owner request, 2026-12-23)

- `GameNames.lua` reads the names that come from the game. It covers items, recipes, characters and quests; zones, professions, factions and class spells are not included (those inside our texts: below).
- QuestIT 1.0.5 publishes no interface for other addons. The module calls the functions its own compatibility files use (`Viewer.ItemNameIT`, `Viewer.ItalianTitle`, `Interface.SpellName`, `Npc.NameByName`, `Search.Find`, `Core.Enabled`, `Core.NameLevel`) and reads one table, `NpcNamesByIDIT`. Each call is guarded: after a QuestIT change the names go back to English instead of raising errors.
- Names are read live, so the player's QuestIT settings apply. No QuestIT text or data is copied into Viperium (its translations have their own license).
- Translate on the way to the screen only. Saved data, comparisons and everything sent to the guild keep the original name: group quest names go out in English, and each member reads them in their own language. `NameCatalog.itemName` and `questName` return the shown name and, if translated, the original; picker rows carry it as `original`.
- A character name shared by creatures that QuestIT translates differently stays in English.

### Names inside our own texts (owner request, 2026-12-28)

- Owner: statistics are translated only with QuestIT active; without it, names stay in English everywhere, in the guides and in the rest of the addon.
- A text writes the name in both languages, `{Tempra|Stamina}`, with article and preposition inside where they differ: `{l’Orso|il Bear}`. `Terms.lua` chooses once, at load, in every text of the `Locale*.lua` files and ViperiumDB. No later file sees the braces, and no page had to change. Rejected: two copies of the texts (they would drift apart) and a replacement on the way to the screen (Italian words such as "forza" or "difesa" are names only in some sentences).
- Italian needs QuestIT loaded, its language on Italian and its interface area on. QuestIT is an optional dependency, so that it and its settings load first. A change of its settings shows after `/reload`.
- **Monile.** The word of 2026-12-27 is the Italian name of a trinket, so it follows the same rule: "monile" with QuestIT, "Trinket" without.
- Names: statistics, resources, classes, specializations and druid forms, professions, slots, reputation ranks, factions, battlegrounds, places, events of the game. Not names, always Italian: ordinary prose, what an ability is for ("Difesa", "Cura"), damage described in words ("danni di gelo"), kinds of enemies ("lo sciamano che lo accompagna"), activities of ours (Raccolta, Caccia). "Dungeon" and "Raid" do not change.
- **Words of QuestIT** (owner, 2026-12-31: the translation comes from QuestIT). Our Italian words are those of its dictionary (1.0.5): Impatto, Celerità, Forma Felina, Postura da Difesa, Affinità Animale. They stay in the text because of the articles around them.
- **Abilities, items, places, characters and quests in the sentences of the class guides** are asked of QuestIT by their English name (`GameNames.prose`), whole names only, longest first. The guides are translated at load; the steps of the class quests on their way to the page, because `ClassGuideQuestPlaces` finds the places by the English name. QuestIT's own setting for the level of the names applies: with its default ability names stay in English. The article before a name is adapted to the Italian one by its ending ("lo Stealth", "la Furtività"); ordinals and participles are not.
- The tests run without QuestIT; `tests/preview.lua --italian` lints the pages with it. `tests/test_terms.py` refuses the commonest names written in Italian alone.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Loot page redesign and instance pictures (owner request, 2026-12-23)

- Owner: the loot page is confusing and needs pictures, with boss icons as in DungeonJournal; every dungeon needs a picture made for wide, low frames. The page follows the mockup the owner approved on the same day.
- **One path instead of filters.** Dungeon, boss, item. The slot menu and the dungeon drop-down are gone: the search covers items and bosses of every instance, and the choice of a dungeon is a page of pictures.
- **Portraits** come from the client (`SetPortraitTextureFromCreatureDisplayID`), so no game art ships with the addon. The client needs the model first, so the call is made off-screen and applied after three seconds; until then, or without the function, the boss shows its initial. That the function works this way on Forever is taken from DungeonJournal's behavior and is **not verified** in game.
- **Gains** use the same builds and rules as Consigliate (`Loot.builds`, `Suggestions.likelyGain`), so an item has the same value in both pages.
- **Pictures.** One per instance, dark, with few subjects at two thirds of the width and a calm left side for text. The owner chose this style on Maraudon. A crop of the sides keeps the subject at the same share of the frame, so titles stay clear in the narrower tiles too. They come before the client's own art, which stays as the icon source.
- **Size.** 1024 x 128, 24 bits: about 393 KB each and 14 MB for 37. DXT1 would be six times smaller but shows bands in dark gradients.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Recipes known at login (owner report on 3.3.0, 2026-12-23)

- Owner: after login Ricette mancanti listed only three bank copies until he opened the profession window, and opening it showed "Lettura delle ricette in corso…" again. He asked whether Viperium could open and close a profession window by itself during the loading.
- **Cause of the short list.** A catalogue recipe entered the list only when the client said `learned == false` (`RecipeItemReader.learned`: `C_TradeSkillUI.GetRecipeInfo`). The client answers that only while the window of that profession is open. With the window closed nearly every recipe was unknown and stayed out; the only recipes listed were the few the client answered for anyway. The saved set of the last window read (`profile.recipes[skill].values`, `RecipeReader.scan`) was used for "learned" only, never for "not learned".
- **Cause of the second reading.** `TRADE_SKILL_LIST_UPDATE` and `TRADE_SKILL_DATA_SOURCE_CHANGED` (fired when the window opens) and `NEW_RECIPE_LEARNED` called `RecipeChecklist:invalidate()`, which dropped every job: the catalogue was read again from item one with the loading panel.
- **Opening the window without a click is not possible.** `C_TradeSkillUI.OpenTradeSkill(skillLineID)` is restricted to a hardware event (warcraft.wiki.gg, `#hwevent`); Blizzard's own code calls it only from player actions (`OpenProfessionUIToSkillLine`, `ProfessionsUtil.OpenProfessionFrameToRecipe`). Calling it from the preload would fail or raise the "action blocked" message. `CastSpell`/`CastSpellByName` are protected. The reference addons (OneForAll, Altoholic for Forever) do the same as Viperium now: save the known recipes when the window is open and use them later. Sources: https://warcraft.wiki.gg/wiki/API_C_TradeSkillUI.OpenTradeSkill, https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Professions/Blizzard_Professions_Bootstrap.lua, https://wowinterface.com/forums/showthread.php?p=341898.
- **What Viperium does instead.**
  - The saved set decides: a recipe in it is known; with a saved set and no live answer, a recipe outside it is missing (`RecipeExchange:learning`). The live answer of an open window still wins. A recipe learned while Viperium was off shows as missing until the next open of the window, which corrects it.
  - The checklist is updated in place (`RecipeChecklist:relearn` / `recheck`): the trade-skill events, a learned recipe and a new saved set bump a revision; each job rechecks only the recipes it already holds, with no client read and no loading state.
  - First time (nothing saved): the unknown recipes stay out, as they cannot be told apart, and the page says "Ricette conosciute non ancora lette" with an "Apri <professione>" button. The click (a hardware event) opens the window; once the read is saved, or after 6 s, Viperium closes it with `C_TradeSkillUI.CloseTradeSkill`. Never in combat, never over a window the player has open. Listing the whole catalogue as "da verificare" was rejected: about 200 rows, most of them already known, would not be honest about what is missing.
- Simulated tests and offline previews only: **NOT RUN** on Forever. To check in game: open Ricette mancanti right after login (full list, no reading), then open Leatherworking (no reading, the list updates), and `PROBE learned` in Diagnostica (`165=saved:N`).
## Owned equipment and several sets (owner request, 2026-12-28)

- Owner: he keeps a tank set and a healing set, and asked whether bags and bank count. They were listed as candidates, but every gain was measured against the worn pieces. Of the choices offered (share the sets with the guild, only for oneself, leave it) he chose **only for oneself**: the profile and the wire are unchanged.
- **`OwnedGear`** puts the best owned pieces on a copy of the loadout, for each build: worn, bags, and bank as last seen. Rings and trinkets count as pairs, weapons as one choice. The candidates of a slot are ordered by their own score and only the first few are compared (`Upgrade.trial`, without evidence). Set bonuses count only as far as single swaps show them.
- **What is compared with what.** A piece still to get: with the owned set (`Service:loadoutOwned`, `loadoutBoth`, `compare` with `recommended`). A piece in the bags: with the worn one of the active build only, because it just has to be put on; pieces of the other set are not improvements. The ones to put on now are those of the owned set (`OwnedGear.toWear`). Asked by hand: with the worn piece.
- **One percentage for a piece of the bags** (2027-01-01): its share is of what is worn now, also among the ones to put on, which are tried one after the other. Before, the same piece had two numbers on one page. The shares of the pieces to put on now add up to the gain of wearing them all.
- An owned piece counts whatever the age of the bank visit. The hit and expertise the client reads are those of the worn pieces, so the difference is added or taken.
- Comparisons are retired only when the best owned set of a build changes (`OwnedGear.refresh`, at most every two seconds, never in combat): ordinary loot costs a look at the list.
- **Obiettivi** takes the role of the sign-up for the next raid: the build in play, else the second specialization, else the role alone.
- **A place without better pieces** (owner's screenshots, 2026-12-28): the worn piece compared with itself, a lighter armor and a piece that scores lower are answers. Only a piece the client has not answered for is missing data, and once the reading is over it does not hide the answer of the others. Rings and trinkets are compared with the weaker of the two, so the stronger one is judged by the second best choice (`EquipmentChoices.build`, `Suggestions.wornWorth`). Only a piece known in full enters the owned set.
- Simulated tests only: **NOT RUN** on Forever.

## Two builds of a dual specialization (owner request, 2026-12-23)

- Owner: with two specializations the addon must consider both builds; an expedition shows the items that improve at least one of them.
- `ProfileReader.otherBuild` reads the committed talents of the talent group not in play, twice like the active one, with `ranksPurchased` because the client may not report ranks of an inactive configuration as active. The result lives in `MemberProfiles.otherBuild` for the session: never saved, never shared.
- **Role of the second build.** `GetSpecialization` takes a talent group, but no Forever client has confirmed that it answers for it. The talent trees decide instead: ranks per `TraitNodeInfo.groupIDs`, trees in the order of `C_Traits.GetGroupDisplayInfoByTreeID` (what the native talent window uses), accepted only when the same rule finds the active specialization. Without tree data the native answer counts only when it differs from the active one. Otherwise there is no second build and the page works as with one.
- `DungeonLoot.builds` returns the active and the second build; `Loot.useful` rows carry `builds` (label, gain, comparison per build), used by Consigliate and Bottini, for the Home and Gruppi to reuse. Reputation rewards count for the build they improve most.
- With two builds the profile chosen by hand in Per me does not filter the loot pages: it was the way to look at the other build. Two builds valued alike (two Feral groups) keep the companion role ("come Orso").
- The hit and expertise caps of the second build use the character's current percentages, which include the active talents.
- Everywhere else one comparison per item is kept (`Service:measureBoth`, `pairBuilds`): the one of the active build when it improves, otherwise the one of the second. `result.builds` names the builds that gain and `ComparisonPresentation.buildNote` words them. This covers the automatic list of Per me, quest rewards, artisan and guild offers and the recipe notices. A profile chosen by hand in Per me still shows that profile alone. The item detail and the comparison page show the comparison they are opened with.
- Sources and mocks only: **NOT RUN** on Forever.

## Per me ready at login (owner report on 3.3.0, 2026-12-23)

- Owner: after the login preload, Per me (Gatto, by source, groups folded) showed its groups and still said "Cerco le migliorie per il tuo equipaggiamento…" under them. He wants no long loads after entering: the search must end during the loading screen.
- **Cause of the caption.** `UpgradeView:refreshList` counted only item rows, not source group headers. With every group folded, a page has headers only, so `count == 0`, and any `pending` state (a follow-up pass, a retry due, the offers retry) chose `L.upgradePersonalReading`. The caption had nothing to do with a first load. With nothing pending, the same count showed "Nessuna miglioria trovata." under the folded groups.
- **Cause of the late search** (measured on the owner-shaped fixture of `tests/login_preload.lua` section 9: about 400 slow catalogue reads, one in four never arrives, the recipe world and the reputation rewards in the preload):
  - The equipment step had a 10 s timeout. The first pass alone took about 8.3 s. The follow-up pass for the items that arrived started at 11 s, the step timed out, and the pass then **stood still** while the recipe and reputation steps ran (16 s). `Preload:continueScan` ran only after the whole preload. It finished 10.4 s after the preload ended.
  - Arrivals of items Per me never waited on started its follow-up passes. `Service:itemChanged` counted any item the service had requested, including reputation rewards that `ReputationGains` compared, in `arrivalRevision`. Every scan whose list still had a pending item (there always is one when items never arrive) took that as a reason for a new pass.
- **Changes.**
  - Per me follow-ups and retry counting use `Service.personalArrivals`. It counts only arrivals of items a Per me pass found loading (`personalWaits`, kept across passes), items it had set aside that became readable, and changed reads. `arrivalRevision` still counts every relevant arrival for the memo and the reread logic.
  - The equipment step runs the first pass, then the follow-ups for the items that arrive. It is done when 2 s (`followUpLatest`) pass after the last pass with no awaited arrival. Items that never arrive stay pending, and the step is "done". Timeout 30 s (was 10 s).
  - Once the equipment step is over, `Preload:continueScan` drives the scan on every frame during the later steps and after the preload, within the frame budget: an unfinished pass, a follow-up or a bounded retry (at most 3, 8 s apart). `Preload:idle` waits until the scan is settled, the page takes it over, or `backgroundCap` (90 active seconds) runs out.
  - The global cap went from 60 to 75 active seconds (+15 s), so the longer equipment step still leaves time for the recipe and reputation steps when the client is slow. "Entra subito" is unchanged.
  - Caption: source group headers count as rows. "Cerco le migliorie…" shows only when Per me has no list at all, neither its own nor the saved one (`upgradeSnapshot`). A pass over a list on screen shows no caption; rows whose comparison is out of date keep their own "In aggiornamento" title.
- **Measured** (simulated, owner-shaped fixture, cold login):

  | | before | after |
  | --- | --- | --- |
  | preload total | 27.4 s (equipment partial) | 36.6 s (equipment done) |
  | equipment step | 10.1 s (timeout) | 19.4 s |
  | last Per me pass ended | 10.4 s after the preload end | 4.1 s before the preload end |
  | passes after the preload | 1 | 0 |
  | reading caption on open, groups folded | yes | no |
  | reading frames over 60 s with the page open | 57 of 600 | 0 of 600 |

  The fixture with an item that never arrives now ends in 32.4 s instead of 39.7 s: the equipment step no longer waits out its timeout. The cold and warm logins of the plain fixture are unchanged (14.5 s and 3.3 s).
- **Saved list.** On a warm login, opened through "Entra subito" before the equipment step, Per me shows the list the last session saved (`upgradeSnapshot`) at once. The new list replaces it in place, with no frame of reading and none without a list.
- **Not changed.** The reputations step still ends partial on the owner-shaped fixture (8 s is not enough for its comparisons at that read cost; Core:tick finishes them). Raising it to 15 s was not enough either and lengthened the preload, so it stays at 8 s.
- Simulated tests only: **NOT RUN** on Forever. To check in game: log in, wait for the loading screen to close, open Equipaggiamento › Per me, fold every group of "Per fonte". No "Cerco le migliorie…" should appear, and the Diagnostica scan line should show `worker=none`.
## Guidami trusts the last stock read (owner report on 3.3.0, 2026-12-23)

- Owner: rely on the last stock read, and do not say that the step depends on it. Supersedes "An unread or stale reserve is checked first" for a stock that was read earlier.
- A bank or mail read earlier gives a normal `withdraw` action (`saved = true`) and lowers what is missing, as a live read does. `verify_reserve` stays only for a stock that changed after its read or cannot be read: counting it could count leather already withdrawn twice.
- A bank or mail never read creates no step. Telling the player about data not read yet belongs to Home.
- **Button.** The owner left the choice open. Guidami moved from below the steps to the guide banner, 160 x 34, gold while off and secondary while running, so the page has one clear start. "Professioni" sits to its left; on narrow pages both take their own row.
- Simulated tests and offline previews only: **NOT RUN** on Forever.
- Objectives in Consigliate go through QuestIT (`Viewer.ObjectiveTextIT`) when the player runs it.
## Home: next step by level, expeditions with names, missing readings (owner request, 2026-12-23)

- Owner, on 3.3.0: Home still showed a wrong item, because it named the recipe of the craft step while the guide was at the bank. Home now never names a craft: every step that is not gathering reads "Prosegui la professione al prossimo passo" with the profession's own icon.
- `ProfessionStep.read` gives Home the kind of the current step. For Leatherworking it plans the same batch as the guide (`FarmLeatherworkingSlice.coverage`) and asks the guide which action comes first (`RewardRecipeMaterialsView.currentAction`, taken out of `presentFarming` with no change of behaviour). The source chosen on the guide page (Raccogli/Asta) belongs to that page and is not known to Home, which assumes gathering.
- Level rule: the item of the recommended recipe must ask for a level not above the character's. No required level counts as suitable, and so does an item the client has not loaded yet (it is requested, and Home reads it again within five seconds). A rank or a target that waits for a higher level is not suggested either. The guide itself hides nothing.
- Expeditions read `loot.useful` (both builds of a dual specialization, from `DungeonLoot`) and split quests into to take (`source` set) and to complete (in the log). Quests ready to hand in are left out: they need no run. Rows useful only for a companion role (`kind = "role"`) are left out: they are not a build of the character.
- `HomeData.missing` lists readings never made, not old ones: the owner wants the last reading trusted. The mailbox is asked only for Horde Leatherworking, the only guide that counts it; the auction house only for crafting professions with no price from any source. Nothing is asked until the character's professions are known.
## Complete reputation guides (owner request, 2026-12-23)

- Owner: the guides are squeezed into a small panel; each reputation needs a detail page with its complete guide and its own picture, with free choice of style.
- **A page over the whole tab**, opened from the overview. The overview keeps one thing to do now, the quests left and the rewards. The page has six chapters instead of one long text, and each fact is a card of one or two lines.
- **Data and texts apart.** `ReputationJourney` holds phases, sources, quests and people with numbers and places; `LocaleReputationTowns` and `LocaleReputationZones` hold the Italian texts in the same order; a test keeps them aligned. `ReputationGuide` keeps the short steps used by Home and the overview.
- **Progress is calculated, never written in the texts**: completions left come from the standing, quests from the quest log. A quest whose ID is not known is listed as "Da controllare in gioco".
- **Disagreements between guides are said in the text** where they change what to do, and listed in docs/FOREVER-REPUTATIONS.md.
- **Pictures** follow the instance pictures the owner approved: dark, few subjects at two thirds of the width, 1024 x 128, 24 bits, about 7.5 MB for 19. The list shows the same file cropped to its subject.
## Dungeon strategy guide (owner request, 2026-12-23)

- Owner: a page with the guide of the selected dungeon, for enemies and bosses, based on guides found online, with pictures to make it clear; layout left to Viperium.
- A tab of its own (Avventure › Guida) with the layout of Bottini, because the two pages answer questions about the same dungeon. One selection for both; a button switches page and keeps the boss.
- Pictures: the instance cover, the client's boss portraits and spell icons, and a drawing of the positions made of original shapes. No screenshot or map of a guide is used.
- Thirteen plans instead of a drawing for each of 322 encounters: the drawing shows the rule that matters most (stay at the sides, spread, adds first), and the cards the exceptions.
- Unknown is said, not filled in: encounters without a published guide show a neutral text, Classic-only ones carry a note.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Data completion (owner request, 2026-12-23)

- Owner: complete what is missing, check the data, find what can be found online.
- A value goes in only with a source: a missing boss level or recipe price stays missing. Where two sources disagree, docs/FOREVER-REPUTATIONS.md and REFERENCES.md say which one was taken.
- Quest reputation follows QuestieDB's Forever data, checked on a sample against Wowhead Forever, instead of the older guides.
- Only reputations with a reward worth buying get a guide. Gelkis and Magram are both listed, because their recipes serve different professions.
- Riverglades is an ordinary zone now: the special case for one journal quest is gone.
- Simulated tests only: **NOT RUN** on Forever.

## Group search rethought (owner request, 2026-12-23)

- Owner: a minimap button while searching, sounds, richer pages, a notice to everybody of the right level, more important and with the reason when the dungeon is useful to the reader; no open world PvP; clearer labels.
- **Who is told.** The level rules of the signal decide, as before. A reader with something to do there gets `noticeSignalDungeonNeeded` or `noticeSignalHelpNeeded` (high) instead of the ordinary notice (medium), also outside the recommended range as long as the minimum level is met. One signal gives one notice.
- **The reason is local.** `GroupNeeds` reads the recommendations already kept by Activities, DungeonLoot and RecipeChecklist. Nothing about quests, gear or recipes is sent. An item good only for the other role of the class does not raise the importance. While the recommendations are being read the notice waits, at most 20 seconds, then goes out as an ordinary one.
- **Roles of who answers.** A second packet `R|owner|id|revision|roles` follows the interest packet `J` with the same revision. Versions without it ignore `R`: their members appear without a role, and nothing else changes. The role starts from the active build and the last choice is saved per character.
- **Places.** `Model.seat` fills one tank, one healer and three damage dealers from the declared roles, single-role members first. It is a hint: nobody is assigned, and inviting stays a click of the author (`C_PartyInfo.InviteUnit`).
- **Open world PvP** (activity 6) is not published and is refused from older versions.
- **Hiding is not stopping.** The search window can be hidden; only "Ferma la ricerca" withdraws the signal.
- Simulated tests and offline previews only: **NOT RUN** on Forever. The two-player session is in docs/TESTER.md.

## The remaining pages (owner request, 2026-12-23)

- Owner: improve the look of what was not redesigned yet. The pages chosen are the competitions, the tournaments, the event card, the professions, the member profile, the announcements, the orders and the administration page; Home, Bottini, the guides, the reputations and the group search stay as they are.
- **Pictures.** Twelve original ones in the format of the reputation covers (1024 x 128, 24 bit, 393 KB each, 4.7 MB in all): dark, one subject each. Blacksmithing and Engineering reuse Blackrock Depths and Gnomeregan, battlegrounds the Warsong banner. An event without a dungeon shows one of them instead of a zone map.
- **Shared parts.** `PageParts.lua` holds the picture band, the picture row and the notice of an empty list, so that every page says "nothing here" the same way: emblem, what is missing, how to start. A list too low for the emblem keeps the words; one too low for the words hides them rather than cover its buttons.
- **Low windows.** Bands get shorter and buttons stack before a caption is cut. The picture of an announcement goes away under 340 units.
- **Administration.** Versioni and Scaglie sit one above the other beside the table, so that ranks, permissions and values are readable; the page scrolls a little more.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Desktop companion (owner request, 2026-12-23 and 2026-12-24)

- Owner: build every feature of the study, then decide what to keep, remove or change. Each one is a separate module with its own switch. Those that talk to Discord or show notices start off.
- Owner's flow: one screen that finds Forever and installs; updates on, with an advice when turned off; a tip on the window's X; start with the PC in the background; an uninstall button. Uninstalling asks about the saved data and the app itself.
- **Updates while playing** (owner). Since patch 9.0.1 the client reads new files and TOC changes at `/reload` (warcraft.wiki.gg, TOC format), so the app replaces the folder at once and tells to reload. Deleting saved data still needs the game closed, because the game writes that file again at logout.
- **Pictures of the running version** (after 3.88.0 the owner saw green squares: 74 pictures had changed name). With the game open the app keeps the `.tga` and `.blp` files that the new package no longer has, lists them in `Precedenti.txt` inside the folder and removes them once the game is closed; `.lua` files never stay. A version with new pictures asks to close and reopen the game, because nobody has verified on Forever that `/reload` finds them.
- **No return to an older version** (owner). A faulty version is suspended instead: see RELEASE.md.
- **No Windows certificate** (owner). Packages are still signed with a free key that the app verifies.
- **No external server** stays true: the app reads the public Discord widget, posts through a webhook and reads reactions with a bot token kept on the officer's PC.
- **Data in the game.** The app writes a file of a separate addon (`Viperium_Dati`, then `ViperiumDB/App.lua`: see "ViperiumDB"); the addon writes `ViperiumExport` at logout. Nothing else passes, by game rule. Rejected: memory or screen reading, key presses, traffic interception, sound or pixel channels.
- **Sharing in guild.** Prefix `VIPERIUMDS1`: `P` who is on Discord (kept for the session, 6 hours at most), `L` the Discord name a member declares, `A` the answers, accepted only from who may publish announcements. A name declared by two members identifies nobody. Discord answers never enrol: enrolment is authored by each member's client.
- **First trial** (owner, 2026-12-24): the app knows the Discord server from a repository secret and that list starts on; a new version of the app waits for the user's consent in the window, while addon updates stay automatic.
- **Looking for new versions** (owner report, 2026-12-24): every 15 minutes, at the opening of the window and with "Controlla ora", for addon and app together. GitHub allows 60 requests an hour to an address. `desktop/tests/update.ps1` tries the update of published releases on a Windows machine of GitHub: 0.1.0 and 0.2.0 both reached 0.2.1.
- **The app updating itself** (owner, 2026-12-25) is an option, off at the start: without it a new version still waits for a click. With it the app installs the version only while its window is closed, opens no window afterwards and says so in a notice. A version that did not install waits for a click or for the next start of the app. The copy from the Store does not show the option, because the Store updates its apps (support.microsoft.com, "Turn on automatic app updates"). `app-update.yml` with `alone` tries it on Windows from the current source.
- **Starting with the PC** (owner, 2026-12-24) is on by default. The app keeps the choice in its own settings, because installing it again removes the entry of Windows; it puts the entry back at the next start only if the choice is on. An entry that the user disabled in Windows is left alone.
- **No copies of the saved data** (owner, 2026-12-24): the app is a companion of the addon and holds nothing important to keep. It never writes the addon's saved data, and deletes it only on request while uninstalling.
- Simulated tests, offline previews and a Windows build only: **NOT RUN** on Forever, on a member's PC or against a real Discord server.

## Size handlers are set last (owner report on Gruppi, 2026-12-24)

- **Cause.** The client lays out pending frames as soon as a size is read, and runs their `OnSizeChanged` at that point. `Blizzard_Menu` reads the button width while a menu is made, so the hour menu of the group form ran the form's handler before the controls it places existed. The simulated client ran these handlers only between frames and never saw it.
- **Rule.** A page sets its size handlers after everything they use, then arranges itself once: a frame already laid out gets no event.
- **Check.** While a view is built, the offline preview now runs the pending size handlers at every size read and at every new widget. `scripts/check.sh` fails on a handler that comes too early. On the old code it reports the owner's error, and a second one of the same kind in the board; no other page has it.

## Races over a number of battlegrounds (owner request, 2026-12-24)

- Owner: the guild starts together and plays a set number of battlegrounds, for example three; who has not finished is waited for; the score is the best of them. Offer the average and the sum as well. The race may be stopped if somebody does not want to play them all: the missing ones are worth 0. When the time is over the organizer can close it, after a warning that shows who has not finished and how many are left, and chooses whether to go on or to wait.
- **Model.** `matches` (1 to 10) and `scoring` (1 best, 2 average, 3 sum) are optional fields of a battleground competition, editable before the start. Without them nothing changes. `Model.tally` is the only place that turns entries into points: standings, teams, Scaglie, tournaments, hidden totals and guild points all use it. The average always divides by `matches` and is rounded to a whole number. It therefore gives the same order as the sum, apart from rounding and corrections. A team adds up the scores of its members. Corrections belong to no battleground and are added to the result.
- **Entries.** Each entry carries the number of its battleground (`match`). A battleground without points leaves one entry with rule 0, amount 0, so it counts as played.
- **What is one battleground** (choices of the implementation, not of the owner). The first N of each member count and later ones are ignored. One left before its end counts with the points earned; one left without any Honor before its end does not count. A match that was already giving the player Honor before the start or the enrolment is not one of the N. A player seen outside for less than 20 seconds before the end is still in the same match. A loading screen after the end leads to another one.
- **Waiting.** `Model.finish` stays the end of the time: nobody can enrol after it and the race can be closed from there. `Model.limit` is 24 hours later: until then results count and members may leave. Closing waits 30 seconds after the last result received, so that entries still travelling are not lost.
- **Wire.** `B<matches>:<scoring>` is the last optional field of `E` and `V`; `L`, `M`, `N` and `G` end with the battleground number. Versions up to 3.4.1 drop such an event, so their members do not see the race. Other races keep the earlier format.
- **Limits.** The 512 entries of a race (1024 since 3.5) still apply: with 512, about 40 members with three battlegrounds and all three rules. In a hidden race the member's own client keeps the count, so a client that crashes before saving may give two battlegrounds the same number.
- **Hour and minute fields.** 54 units wide, they left 18 to the text, while two wide digits take up to 18.4 at 14 points. `Theme.dropdownInsets` narrows the margins of fields under 80 units, which leaves 28.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## The inner pages of competitions and tournaments (owner request, 2026-12-24)

- Owner: improve the look of every screen of competitions and tournaments, not only the loot one. The loot chooser is a separate piece of work.
- **Forms.** A form takes the page width with a panel beside it (`Parts.aside`): what the form is about, never a second set of controls. Under 620 units the panel goes away and the form keeps the width.
- **One standings row.** `Parts.standing` draws every ranking: medal, avatar, name with a line under it, bar, points, Scaglie. The bar shrinks, then goes away, before the words are cut.
- **Results.** The organizer picks the player among those enrolled; typing the full name still works, because a player may have left the list.
- **Low windows.** The kinds of competition are plain buttons instead of pictures, "Annulla" leaves the form ("Indietro" does the same), a tournament table drops the Scaglie column, and more than two page actions get their own row under the band.
- No new pictures. Simulated tests and offline previews only: **NOT RUN** on Forever.

## Tournament points by place (owner, 2026-12-24)

- Owner, from three options (place, proportion of the best score, organizer's choice): "Punti per piazzamento". Competitions have scales that cannot be compared (fish, Honor), so adding their points let one race decide a tournament.
- A stage gives 10, 8, 6, 5, 4, 3, 2, 1 to the first eight places and 1 to every later member with more than 0 points. Equal scores share the place and the following places are skipped. No points, or a negative total, earn 0. Manual stages follow the same rule from the totals the organizer enters.
- In a team competition every enrolled member takes the team's place, also a member who scored nothing. This replaces "each character's own accepted results" of RC.17. The place comes from the team standings, which include the points of members who left.
- The organizer may mark a stage as double while the tournament is open, before or after its confirmation.
- The stage record keeps the competition points; the tournament points are derived on every client (`TournamentModel.award`), so the table can change without rewriting records. Scaglie prizes follow the tournament points.
- Header flag `placement`: tournaments created by earlier versions keep the sum, so closed standings and their Scaglie never change. Wire: the header ends with "P"; a stage that is double or by team has a 12th field (`1` or `2`, then one digit per scored member with the team's place); the source answer (`I`) has an optional 5th field with the same digits. Earlier clients refuse a header with "P" and do not show the tournament.
- A team outcome sealed by an earlier version has no team places: linked to a new tournament it ranks its members by their own points.

## Fishing loot, suggested points and long races (owner, 2026-12-24)

- Owner: the list of fishable items was incomplete (Thunder Bluff showed only potions), the drop percentages are needed to choose points, and the addon should suggest them. A guild fishing race usually lasts 30 minutes. Points must not be exactly proportional: rare fish are worth much more, and the rarest catches have special scores.
- **Percentages.** `FishingData.lua` replaces the curated lists of RC.7. This supersedes, for fishing only, the rule that leaves drop chances out. A zone uses Forever shares where they are published, else the Classic loot of its waters, labelled "da verificare su Forever". A percentage nobody publishes is shown as unknown, never estimated. Hyjal has its fish and no percentages.
- **Waters.** One zone can have several waters (coast, inland, oasis). The zone share is shown first and the share in the water where the fish lives below it; the suggestion uses the higher one, since a race takes place at one spot.
- **Own catches.** With 200 catches in a zone the shares measured by this client replace the published ones. They stay on this client.
- **Suggested points.** `(best share / share) ^ 1.3`, rounded, where the best share counts for 60% at most. Trophies and catches expected less than once per angler in the race are special: 100, 125 or 150, 200 for The 1 Ring, 25 for trunks. The organizer can change every value.
- **Pace.** 22.5 seconds per catch, 80 in 30 minutes: an assumption between two published figures, used only for the preview and the suggestion.
- **Ledger.** Every catch was one entry of a ledger of 512, so ten anglers filled it in about 20 minutes and the rest was refused. Catches of fishing and gathering now accumulate per item in a run saved with the race and are submitted as totals every 30 seconds, with a budget per member, a last submission at the end and one when a member leaves. The wire format is the same. The ledger limit goes from 512 to 1024; earlier versions refuse entries over 512, and still send one entry per catch.
- Hunting races still sent one entry per kill, until 3.12.0: see "Crowded hunts".
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Quests of a group search (owner request, 2026-12-24)

- Owner: the quest choice of a dungeon search listed unrelated quests and did not point out the ones of the dungeon.
- `GroupQuests` builds the sections, `GroupQuestsView` draws them. Dungeon: journal quests of the dungeon (chosen with the dungeon, up to eight), picks from elsewhere, quests to pick up, and the rest of the journal only by search.
- **To pick up** comes from the dungeon catalogue with the same level, faction, race and prerequisite rules as Consigliate. These rows cannot be ticked: a search names only quests the author has.
- **Matching.** A quest of the catalogue belongs to its dungeon whatever the journal section. For the others the section name is compared also with the known names of the instance ("The Temple of Atal'Hakkar" for Sunken Temple), unless two activities share the name.
- "Aiuto per quest" keeps every quest, because help is asked anywhere. Quests of dungeons or with a suggested group come first. "Missioni in gruppo" has no choice: it shares the whole journal.
- Titles go through `GameNames` (QuestIT) as before; without QuestIT, or where it has no translation, they stay in English.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## In-game rehearsals (owner, 2026-12-24)

- Owner: a section to test notices in the game alone, such as a dungeon for the own level or a new announcement, and any other state that is useful to see.
- It is the tab Prove of Diagnostica, so in published versions, trials included, only the administrator's character sees it.
- A rehearsal never sends and never saves. It uses an invented guild and not the real members, so nobody can take a score or a request for a true one.
- Owner: starting a notice closes the addon window, so the screen is what a player sees when the notice arrives. It comes two seconds later. The strip with Ripeti and Torna alle prove waits until the notice is gone; opening Viperium as usual ends the rehearsal and is back on Prove. A page state opens its page instead.
- Owner: Cancella le prove removes everything the rehearsals made, and only that. It empties the invented guild; the real data is never involved. While a notice runs, a small sign at the top of the screen says that the data is invented.
- It follows the player's notice options. A notice that the options turn off does not appear, and the strip says so.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Editing, ending and deleting events (owner request, 2026-12-24)

- Owner: a tournament could not be deleted, and the administrator and the high ranks must be able to edit, end or delete any event, also one in progress and also one made by others. Supersedes "only the organizer edits" and the administrator-only close of an abandoned race.
- **Who.** `Permissions.moderates`: the ranks with "Gestione eventi altrui e moderazione" (`moderatePublic`, by default rank value 3 and up, editable in Amministrazione) and the addon administrator whatever the rank. The organizer manages their own events. Once a race is sealed or a tournament closed, only the high ranks and the administrator can delete it. Every receiver checks the same rule on the verified sender.
- **Deleting is not cancelling.** `Removals` keeps a tombstone per event (kind, owner, id, time, author) in the guild partition, 512 at most. A tombstone refuses any later copy of the event, whoever sends it. Packet `W` on the competitions prefix, 40 events at most. Whoever is entitled and online hands the deletions to a client that logs in, and answers a stale copy of a deleted event with its deletion; both are throttled.
- **Consequences.** Deleting a finished race or tournament withdraws its Scaglie, points and win. A deleted race leaves the open tournaments that hold it; closed standings never change. Deleting a tournament leaves its races.
- **A race under way** keeps what makes its points: kind, zone, rules, teams, levels, start, visibility, number of battlegrounds. Title, description, prizes and duration can change until the time is over, then only the words. "Termina ora" shortens the duration to within two minutes and keeps the results; the race is then closed as usual.
- **An open tournament** can change title, prizes and dates, as long as every stage stays inside them. "Concludi" before the end leaves out the stages without a confirmed result and names them. Two edits at the same time converge on every client: closed wins, then the higher revision, then the text order.
- **Calendar.** "Cancella" asks whether to mark the event as cancelled or to make it disappear, for one date or for the rest of the series. "Termina ora" cuts the duration to now.
- **Earlier versions** get a cancellation for races and calendar events. They do not know tournament deletions or the edits of a tournament by others, and keep showing the old state until they update.
- The banner of a tournament keeps one action at most; more go in a row under it, or beside the back link in a low window, so the cup is never covered.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Microsoft Store (owner, 2026-12-24)

- Owner: members must not see the SmartScreen warning, at no cost. The Store signs the package for free; the GitHub installer stays for the trials.
- One program for both. It recognises the package at run time, so nothing is built twice. Its data folder ends in `.store`, so it can open beside the GitHub copy and offer to replace it with its settings.
- "Chi è su Discord" starts off in the Store copy, because it shows the names of other people and the Store policies ask for consent. The owner confirmed it. Who comes from the GitHub copy keeps what was on.
- Proposed listing: free, reachable with the direct link only, because the addon serves one guild.
- A Mac version is only a possibility for now: not started.
- Owner: the section "Per gli ufficiali" of the app is hidden from everybody for now, in both copies. The code stays behind `OFFICERS` in `desktop/core/src/features/mod.rs`. Choices already made are forgotten, so posting on Discord cannot come back by itself. When the section returns, put its lines back in `docs/APP.md`, `docs/PRIVACY.md` and `desktop/store/SCHEDA.md`.

## Notices over the game (owner, 2026-12-24)

- Owner: the notices were ugly, the proposal card sat in the middle of the screen and could be neither moved nor made smaller; review every notice, much better in looks and in what it can do; a small sound that is not intrusive.
- One card for all (`NoticeCard`): plain notices, group searches and the overtaking of a race. Three at most in a column, the oldest at the chosen place; the rest waits. This supersedes "a high popup is not replaced by a lower toast": nothing is replaced any more.
- Place and size are saved with the notice preferences, for the whole account, as shares of the screen. The default is the left side over the chat. A card dragged during a rehearsal keeps its place afterwards: it is the only thing a rehearsal saves.
- The proposal opens small. Its answer is one click away in both forms.
- The notice sound is on by default. The race sounds followed the same switch and now have their own, off unless they were on.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Cheapest recipe and conversions (owner request, 2026-12-24)

- Owner: the crafting guide sometimes recommends pieces that are not the cheapest among those that still give points, and it does not propose converting owned materials when that pays (Leatherworking 210: 21 of 210 Thick Leather, 99 Heavy Leather, six for one).
- **Supersedes the 90% margin** of "One recommended recipe": any lower cost per point wins, a tie keeps the guide's recipe, and a tie between learned ones takes the one whose materials are worth less. Materials already owned are free, which is what keeps the advice steady after a purchase.
- **Expected crafts** are not rounded up any more (7.5 for five yellow points, not 8). An orange recipe with a documented yellow rank counts as yellow from there. The 1 / 1.5 / 4 crafts for a point stay estimates.
- **Stations.** For the 1-300 routes a recipe whose only unmet requirement is a place (`Enum.RecipeRequirementType.SpellFocus`: anvil, forge) is compared. An unmet tool or area is not. Leatherworking, First Aid and Cooking still require `gates == "clear"`, because their planners do; so Cooking recipes that need a fire are not compared.
- **Supplies.** `ProfessionCosts.supply` holds the base prices of unlimited merchant goods (sources in the file). A price seen at a merchant or known to Auctionator replaces them.
- **Bank** counts as owned in the comparison (`GetItemCount` with the bank). The materials to buy shown on the page still follow the bags, and the Leatherworking plan its own bank and mail reads.
- **Made materials.** `Prices:spend` buys or makes each missing unit, whichever costs less, from the saved recipes of the same profession, three levels deep. Alchemy (transmutes) and Mooncloth are left out for their cooldowns.
- A guide recipe with a missing price is still replaced when its known part alone costs more. A learned guide recipe absent from the current reading gives no more points and is replaced.
- **Conversions in the Leatherworking batch** come from every learned recipe, at its minimum yield, not only Light and Rugged Leather. They take what the bags hold beyond this batch and the later steps of the guide (one craft for each point, a floor). Rejected when the materials, sold at the auction house less 5%, are worth more than the result costs; with a price missing nothing is rejected. Skipped while a bank or mailbox read is outdated: that read comes first. Materials in the bank are not converted.
- Not counted: learning a recipe, selling what is crafted, learnable recipes the character does not know.
- Simulated tests only: **NOT RUN** on Forever.

## Resale of the crafts (owner request, 2026-12-24)

- Owner, asked whether the crafts are sold to a merchant: "it depends, if it pays I sell them at the auction house". The cost of a recipe is now net of the better income. Supersedes "selling what is crafted" in the list left out above.
- **Merchant**: the sell price of `GetItemInfo`, for any number. An item not loaded yet counts zero; its arrival redraws the page.
- **Auction house**: a lowest price read in the last 7 days, less the 5% cut. At most three pieces of the lot, or a tenth of the units on sale if that is more, minus the copies already in bags and bank. The rest goes to the merchant. The auction part never exceeds the cost of the lot's materials, so a lone absurd listing cannot decide. These limits are prudent guesses: the client shows what is on sale, not what sells. Deposits are not counted.
- A guide recipe whose product cannot be read is compared without resale on both sides.
- The products of the recipes shown in the profession window are now searched in the auction house with the materials.
- Simulated tests only: **NOT RUN** on Forever.

## Skill-up chance and green recipes (owner report, 2026-12-24)

- Owner, Leatherworking 210: Guidami said "Crea 5 × Nightscape Tunic", green, while Nightscape Pants were orange and learned. Reproduced in a test with the leather prices of the owner's screenshots and example merchant prices: net of the resale, twenty green tunics "earned" more than five pants. The income grew with every failed craft. The version and the prices on the owner's client were not seen.
- **Order** (`Prices.better`): green last; then a recipe that needs more units than the auction house has; then the lower cost for each point, where a gain counts as zero; then fewer crafts; then the larger gain, counting only what a merchant pays; then materials worth less.
- **Chance**: 1 up to the yellow rank, then `(grey - rank) / (grey - yellow)`. Used by https://umbralmarket.com/forever/professions, https://foreveranvil.com/guides/profession-leveling, https://metabot.gg/en/wow-forever/profession-leveling-calculator and the addon at https://www.curseforge.com/wow/addons/skillup-probability-forever. Matches the 93%, 90% and 87% a player reports at 72, 73 and 74 for Embossed Leather Gloves (https://gitm.gg/guides/wow-forever-leatherworking-1-150/).
- **Thresholds**: the grey rank is `maxTrivialLevel` of `GetRecipeInfo` (retail field, said to work in Forever by the addon above, **not checked by us**), else the documented Leatherworking one. A value not above the current rank is ignored, and then the old 1 / 1.5 / 4 crafts by colour apply. The yellow rank is not readable: the documented one, else bounded by the colour (green starts halfway) with a usual span of 30.
- The lot of a recipe outside the guide is its average crafts for five points, no longer five crafts.
- Compared with the online guides: they also buy or make each reagent, take the merchant's price into account (https://www.wow-professions.com/forever/leatherworking-leveling-guide picks Nightscape Pants from 205 to 235 for it) and cap auction income. Not done here: comparing recipes the character has not learned, other than the guide's; the Working Overtime perk (4% a rank), which favours no recipe much; the value of products a later step needs.
- Simulated tests only: **NOT RUN** on Forever.

## Recipes still to learn (owner request, 2026-12-24)

- Owner: "add the trainers' recipes; a crafting step can also be the one that sends me to buy the recipes", for every profession. Supersedes "learnable recipes the character does not know" in the lists left out above.
- **Data**: `TrainerRecipes.lua`, 319 recipes of eight professions with ranks and prices (sources in the file). Both sources estimate many learning ranks, and the spell IDs come from lists of another client version, matched by name and rank. Specialization, cooldown, drop-only and reputation recipes are left out. `RecipeOffers.lua` adds the documented patterns of the leveling routes, Cooking and First Aid, and any pattern seen at a visited merchant.
- **Client first**: a recipe is offered only if `GetRecipeSchematic` describes it, so a wrong or removed spell ID offers nothing. Materials and product come from there, never from the data file. That Forever describes recipes not learned yet is **not verified**; if it does not, the advice stays among the learned recipes and the guide's.
- **Price of learning**: divided by the points left before the recipe turns green, before the rank cap, at most 20. A pattern already owned costs nothing; else the cheaper of merchant and auction house. A guide recipe not learned carries it too.
- **Margin**: a recipe to learn replaces the best learned one only from 10% cheaper, because travel is not priced. No margin when the best learned one is green, or for the guide's own recipe.
- After learning, the saved profession is read again: the page asks to open it once.
- The combined Cooking and Fishing page still follows its fish route and is not compared.
- **Defect found with the preview**: `ProfessionChoice` asked for the character's profile without saying which character and always got nothing, so conversions and saved products never worked on a real client. The tests replaced that function; their stand-in now needs the character as the real one does, and two preview views cover the path.
- Simulated tests only: **NOT RUN** on Forever.

## Dropped recipes, Cooking with Fishing, gathering places (owner request, 2026-12-24)

- Owner: look for the dropped recipes in the auction house and recommend them; include Cooking with Fishing and Cooking alone; when sending someone gathering, always say the zones and the creatures to kill. Supersedes "the combined Cooking and Fishing page is not compared", "drop-only recipes are left out" and "Cooking recipes that need a fire are not compared" above.
- **Dropped recipes**: every recipe item of `RecipeItems` for the character's professions is searched when the auction house opens. One is offered only when on sale with a price at most two days old, or already in the bags, and never for a specialization or a cooldown. The two days are a guess: a single copy sells quickly.
- **Ranks**: the documented ones, else `maxTrivialLevel` of the client, else an **estimate** from the five trainer recipes nearest in rank. The estimate is not used for spells that exist only in Forever.
- **Cooking with Fishing**: the fish of the route costs nothing while Fishing is below its maximum and high enough to catch it, because it is caught for the points anyway. Otherwise it has its auction price. Time is not priced. Without a saved reading of Cooking the fish route stays.
- **Places**: `GatheringPlaces.lua`, Horde, sources in the file. Creature levels and zones come from rankedboost and are not checked in game. A material without a documented Horde place has no line rather than a guess.
- **Skinning**: if the creature of the rank is too strong, the strongest one within reach that still gives points. Light and Thick Leather have easier creatures added (Dire Mottled Boar, Fleeting Plainstrider, Starving Blisterpaw); two handoff fixtures changed their expectations for this.
- Guidami still follows only Leatherworking.
- Simulated tests only: **NOT RUN** on Forever.

## Every class and build covered (owner request, 2026-12-24)

- Owner: check that the addon handles every class, profession and build, with no holes. Professions are covered by the sections above; this one is classes and builds. The guild is Horde: nine classes, Paladins included (Undead).
- **Specializations**: recognized from the committed talents (`ClassSpecs.lua`): the tree with the most ranks, at least three, no tie, and only when it fits the role chosen in the client. Otherwise the class table is used, as before. Engine version 9. Weights and their limits: `docs/research/gear/scoring/specialization-weights.md`.
- **Shaman tank**: no published weights, so it uses the generic tank table. It can be chosen by hand.
- **Class filter**: supersedes "below level 40" for Warriors and Paladins, who keep mail until 46. With the real catalogue and the 71346 item export, levels 40 to 46 had no item for the waist, and at times none for hands, shoulders and legs.
- **Real-item check** (offline, same export): from level 30 every specialization has a dungeon item with a scored stat for each armor slot and weapon at levels 30, 40, 50 and 60, except the shoulders of Holy Paladins (30) and the wrist of Restoration Druids (40 and 50). 113 catalogue items are missing from that export and were not counted. Trinkets with stats for physical roles start after 30. Relics have no stats and are not ranked. At level 20 heads and some shoulders are missing. These are gaps of the game's loot, not of the addon.
- **Training estimate**: later ranks of a talent count only when the character has the talent.
- Still open: single-school damage has no verified stat key (scored since 2027-01-01, "Damage of one school of magic"); Rogue poisons are read only at the trainer; other members' talents are not verified by the client, so they are compared with the class table.
- Simulated tests only: **NOT RUN** on Forever.

## The addon works out the step, the guides check it (owner, 2026-12-24)

- Owner: "online guides should be a check more than a source; the cheapest step should be worked out by the addon from the context", and Guidami must follow every member, not only the owner's Leatherworking. Supersedes "a tie keeps the guide's recipe", "a guide recipe with a missing price stays" and "Guidami still follows only Leatherworking" above.
- **Without a reading of this rank** the learned recipes come from the profile, with the ranks of the client first, then the documented ones, and for a reading at most five ranks old its colour. A recipe whose ranks nobody knows is left out.
- **A guide recipe without a price** gives way to what can be compared, unless only green recipes can. The page counts the recipes left out.
- **The 10% margin** of a recipe to learn now holds for the guide's own recipe too.
- **Fallback**: the guide's recipe stays when nothing can be compared, and the page declares it. In the tests the guides are a control: every recipe of the five routes must still give points by the data of the calculation.
- **Steps up to the cap**: the comparison runs again every five points with the colours of that rank, the recipes learnable by then and what the crafts before have used. That gives the number of crafts, the recipes to come and the materials later steps need, which conversions leave alone. A step also ends where its recipe turns green. Without the learned recipes only the first points are worked out. Crafts are averages, not promises. A forecast is kept for up to 30 seconds while rank, recipe and cost are the same, because it takes tens of milliseconds outside the game.
- **Materials to make**: any learned recipe of the character's professions, except Alchemy (cooldowns), and essences three lesser to one greater and back, by the item pages of 10939, 11174 and 16202; the other pairs are assumed alike. Shards do not combine. The cost and the list of things to do share one rule.
- **Fish**: every fish the character can catch by `GatheringPlaces` is free while Fishing can grow.
- **What the guides still decide**: the disenchanting steps of Enchanting, unless a recipe costs nothing, because neither the price of the green items to buy nor what they turn into is known reliably; the steps beyond the rank cap; and everything while prices or recipes are missing. Trainers, zones and creatures stay documented facts.
- **Guidami**: `View:pathState` builds the step from what the page just worked out, `View.guided` is the followed profession. "‹ Professioni" no longer stops it. Leatherworking keeps its own plan with bank and mail reads.
- **Ranks**: the gates come from docs/FOREVER-PROFESSIONS.md, the trainers from the same tables. Annora teaches the last Enchanting rank inside Uldaman.
- `Fixtures.sweep` in the preview lint walks the twelve professions, and Cooking with Fishing, through their ranks and caps at levels 5, 30 and 60: no error and no step without words or a destination. Horde only, as the guides of the addon.
- Simulated tests only: **NOT RUN** on Forever.

## Missing data, third pass (owner request, 2026-12-24)

- The owner considers the defensive Shaman an experiment without substance for now. It is not a gap to fill, and the Tank choice stays as it is.
- A share of catches without its number of catches is shown as Forever data with its own sentence ("Percentuali delle catture registrate su Forever"), because the count is what tells the player how far to trust it.
- Owner, later the same day: uncertain or conflicting sources count as reliable and are corrected along the way; REFERENCES.md says what came from where. This supersedes leaving out a site that does not say where its catches come from, and the rule against showing reputation prices.
- Of two sources the more complete one is taken for the whole zone, never a mix. A value that contradicts itself on its own page stays empty.
- **Reputation prices** are published ones with "circa". The price a merchant shows is saved for the realm and faction and replaces them, without "circa". Prices between two published ends come from the sell price of the item, or from the closest reward of the same vendor (2026-12-26, below).
- A raid boss without a published level shows "??", which is what the client shows for it. No number is guessed.
- A recipe or reward is listed when the client has it with its standing and a Forever source names a seller that players can reach. Items that no source says anybody sells stay out, and docs/FOREVER-REPUTATIONS.md names them.
- Simulated tests only: **NOT RUN** on Forever.

## Stricter checks on what members send (owner, 2026-12-24)

- Owner: more security for access and for the messages between clients, but nothing that makes the addon slower. The repository stays public; the addon is for the guild only.
- **Trust**: the author of a packet is the sender given by the game, found in the verified roster. Whispers from outside the guild are dropped there. What a member may do is checked again by every receiver.
- **Archive of results**: accepted only from who may organize a race, as for the race itself, and at most 500 results of one organizer. An organizer who lost the rank no longer hands out old results; who already has them keeps them.
- **Races and tournaments** (owner, 2026-12-24): the only administrator is Muzio; only Signore and Vicario organize, so that nobody else can add points. This replaces "Cavaliere and above" for races and "Capitano and above" for the races of others.
  - `createRestrictedEvent` has a ceiling of 2 in `Permissions.lua`. A record saved or received with a wider digit counts as 2, Amministrazione cannot choose a lower rank, and the next save writes 2. The administrator can still narrow it to Signore.
  - `Permissions.managesRaces` (the same roles and the administrator) decides on races, tournaments, results and their deletion. "moderatePublic" stays for calendar events, announcements and orders.
  - Races of other ranks already stored are not touched: they take the results of the game and the seal of their organizer, and give their Scaglie. That organizer no longer records results by hand, changes, corrects or deletes. Raised prizes are refused. A Vicario or the Signore closes such a tournament.
  - Known effect: a member who never had a finished race of another rank, for example with a new installation, does not receive it any more, so their Tesoro lacks those Scaglie. Members on an earlier version still take races from other ranks until they update.
- **Limits for one member**: 128 deletions for who can delete only their own events (512 in all), 64 of 96 records waiting for a race, 40 of 64 waiting for a calendar event.
- **Received text**: `RecordWire.clean` removes the `|` before a letter or digit from names and notes. An equipment link with a texture or a second link is dropped, the item stays.
- **Unconfigured copies** stay closed: no command sets the guild digest. Who edits the source can still remove the check; an addon cannot prevent it.
- **Cost**, on a PC outside the game with 20 simulated clients: same traffic (82 messages, 2,040 bytes in two minutes), memory +3 KB on 9.6 MB, same time for each frame, profiles read about 5% faster. A record that waits for its race costs about 1 microsecond more, a deletion with more than 128 stored about 25.
- **Left out**: signing messages (the key would be in every copy of the addon, so it proves nothing) and encryption (the guild channel reaches only the guild, whose members have the addon).
- Compatible with 3.0.0 and later: no packet changed.
- Simulated tests only: **NOT RUN** on Forever.

## The addon corrects its data in play (owner request, 2026-12-24)

- Owner: collect the information while the guild plays, as a correction of the preliminary data, so that the addon corrects itself. The preliminary data count as good until then.
- **Collected**: merchant and trainer prices with the seller, catches by zone, materials by creature and zone, spell IDs of the boss abilities the guide only names. Only items the addon uses are recorded. Auction prices, purchases, money and inventory stay private.
- **Prices**: a discount for reputation lowers what the client shows, and its size on Forever is not known. No percentage is assumed: the character's own reading comes first, else the reading with the lowest reaction, then the highest price. One seen 30 days later wins over any older one.
- **Fishing**: the guild's catches replace the published shares from 200, or from as many as the published Forever sample has, at most 1,000. The older rule stays: 200 catches of one's own are enough for oneself. Fewer catches change nothing.
- **Materials**: three loots before an undocumented creature is proposed. Ten in another zone, and none in the documented one, before the zone of a creature is moved. Ten before a zone is added to a herb or a vein. Counts say where the guild went, not the drop chance, so they never rank creatures.
- **Trust**: the author of a row is the sender the roster verifies. For the others a member weighs at most 500 catches in a zone and 5 loots of a material in a place; the shares of a zone need two members. From three readings, a price more than twice or under half the middle one is ignored. A lone reading of a price still counts, or a small guild would never correct anything.
- **Alts**: catches are counted for each character. Those from before this version have no character, so the first one to log in shares them.
- **Not covered**: a client that is not in English does not match creature and spell names with the guide. A discount that is not from reputation shows as a plain price. A member who is always offline when the others play is not heard, because rows are not relayed.
- Simulated tests only: **NOT RUN** on Forever.

## Award log for the administrator (owner, 2026-12-24)

- Owner: "a log that lets me understand how a given character got their points and Scaglie, to check and avoid abuse". Only Muzio is administrator.
- **Who reads it**: the administrator only, a default until the owner says otherwise. The page is a tab of Tesoro, hidden from everybody else.
- **Derived results, saved history.** Balances stay derived from the races. The log appends the difference between what the races give now and what it had written, so its sum is the balance by construction, and a deletion, a cancellation, a new price of the points, a changed tournament or a recounted tie each leave a line with their cause.
- **Where it is written**: only on an installation where the administrator has signed in, from any of its characters. The other members pay nothing. It starts from the races still in the guild data; what was deleted before is not recoverable, nor is a race made and deleted while the administrator was away.
- **Authors**: an organizer passes on to who was offline also a seal made by somebody else, with no field that says so. A closing that arrives from the organizer more than ten minutes later is therefore shown as "risultato ricevuto da", and a late deletion as "notizia ricevuta da". A new field would not reach earlier versions.
- **Limits**: a race received long after its end carries only the podium, so its points are missing and the line says so. Whoever organizes a race can still write a false result; the log shows that it was written by hand, by whom and why.
- **Cost**, on a PC outside the game with 200 races of 20 members: about 10 ms and 0.9 MB on the administrator's client, 8 ms once after a race changes, nothing in between.
- Simulated tests only: **NOT RUN** on Forever.

## Where to gather (owner request, 2026-12-25)

- Owner: extract what exists to say more precisely where to farm, "maybe maps with marked zones", for fishing, herbalism, mining and skinning; then put it in the version after 3.8.0.
- **Only on request**: places are drawn in Viperium's own window, never on the game's maps. World of Tools already tracks nodes all the time.
- **Data**: 137 KB, packed in strings and opened only for the zone being looked at. Sources in REFERENCES.md.
- **Order of the zones**: what a lap of the zone gives for each second. To raise, a place counts for its chance of a point; to earn, for the auction or merchant price; for a material, only its own places. Respawn (10 minutes), share of places taken and seconds for each are assumptions, so no yield is shown, only the number of known places and a rounded duration. A zone with fewer than 12 places counts less, the current zone and continent a little more, Duskwood less. Zephras Isle needs a paid pack, so it is listed only for who is there.
- **Level**: zones and creatures up to two levels above the character. If no zone fits, those beyond are listed and marked.
- **Fallback**: without known places the documented zone of the rank (`ProfessionAdvice`, `GatheringPlaces`) stays. Fish keep the waters with the largest share of catches, because schools are only a part of them.
- **Places of the guild**: a loot more than 1.5% of the map away from every known place (4% for creatures) is told once, on a grid of 128 by 128, at most 300 for each member. It travels as a material row with a creature number from 90,000,000: earlier versions take it for an unnamed creature and ignore it, so no packet changed. A published place where nothing grows is not removed: not finding it once proves nothing.
- **Pin**: the client's own, moved to the next area when the player leaves the one reached. A pin the player set stays, and none moves in combat.
- Simulated tests only: **NOT RUN** on Forever.

## Points, Scaglie and enrolments by hand (owner, 2026-12-25)

- Owner: "the guild leader and I can freely give Scaglie or points in a race or tournament", "or take them", "and enrol or remove a member by force".
- **Who**: the administrator and the guild leader, in any race or tournament, also of others and also closed. Every client checks the verified sender. Deputies keep organizing and recording results, but the old free correction is gone for them: a new organizer refuses it. One already in a ledger, or accepted by an organizer on an earlier version, stays, or the seal of that race would no longer match.
- **Records beside the ledger**: a seal closes the ledger of a race and only its organizer writes it. A separate record works in every case and changes no packet that exists. It is never edited: the opposite one undoes it.
- **Before and after the closing**: earlier points decide places and prizes, later ones only totals, like a new price of the points. Tournament points count in its standings only, not in the balance of points.
- **Taking more than there is** is refused. A balance can still end below zero if the race that gave the Scaglie is deleted later or the two take at the same moment; it is shown as negative, not hidden.
- **Put out**: no standings, points or prizes; results stay in the ledger and count again if a responsible enrols the member again. In a team race what was done stays with the team, as for who leaves. For a tournament it also applies to its races still open; in a team race an enrolled member goes to the smallest team.
- **A cancelled or deleted race** takes these records with it. The log keeps their lines and adds the withdrawal.
- **Earlier versions** ignore the new packets: they show the old numbers until updated, then recover. An organizer on an earlier version seals the race with its own roster, which wins, and the others receive that result when they next log in. The guild leader and the deputies should update first.
- **Cost**, on a PC outside the game with 200 races and 500 decisions: 1.3 ms instead of 0.5 for the Scaglie ledger, 13 instead of 6 for the administrator's log, only after a change. A member who logs in receives one short line, and the records only if some are missing. At most 2,000 are kept.
- Simulated tests only: **NOT RUN** on Forever.

## "Cambia i punti" counts for the guild (owner, 2026-12-29)

- Owner: "yes, it must count for everybody. Only Muzio or the guild leader can do it". Before, a change stayed on the computer of who made it, and deputies could make one.
- **Record**: the latest price of each rule of a closed race (`CompetitionPrices.lua`, `guild.pointPrices`), not the new points of each member. The points are worked out from the results every client already has, so a change is one small packet however many took part. The later change wins; in the same second, the same one for everybody.
- **Who**: every client checks the sender given by the game, live and in the recovery. The recovery is the one of the decisions by hand, with letters of its own (`H`, `V`, `W`): earlier versions refuse a whole packet of decisions with something unknown in it.
- **What does not change**: places, prizes, Scaglie and tournament scores, decided at the closing.
- **Changes of earlier versions** (`guild.pointRevisions`) of the two become changes for the guild at their first login; the others are dropped, or that computer would go on showing other numbers.
- **Limit**: who has only the outcome of a race, not its results, still reads that the points are not available. Earlier versions go on showing the old points until updated.
- Simulated tests only: **NOT RUN** on Forever.

## Links to the guild's Discord and Telegram (owner request, 2026-12-25)

- Owner: a simple way to reach the two guild channels from the addon; copying the link or opening it directly are both fine.
- **Copy, not open.** The client has `LaunchURL`, but it is protected and takes only Blizzard's own sites; `CopyToClipboard` is protected too (sources in REFERENCES.md). So the address is shown already selected and Ctrl+C is the only step. The window closes by itself afterwards.
- **Where**: at the foot of the menu, on every page. In a low window they share the line of "Comprimi menu". With the menu collapsed they show as D and T; if the window is also at its lowest, there is no room and they are hidden.
- **In the source** (owner, later the same day): the invites may be public, so they are the defaults in `GuildLinks.lua` and every member has the buttons at once. An invite the administrator saves in the game comes first, and an empty one removes the button. A damaged saved one falls back to the default.
- **Transport**: record `K` of `VIPERIUMDS1`, one for each channel with its own time, so that a second installation cannot erase the other link. The newest wins, an empty one removes the button. Earlier versions ignore it.
- **Trust**: accepted only when the sender given by the game is the administrator of the verified roster; nobody relays it, so a member gets a changed link the first time they are online together with the administrator. Only the part after `discord.gg/` or `t.me/` travels and each client writes the site itself: a received record can never point elsewhere.
- **Cost**: two small messages when the administrator logs in and, if somebody came online, at most every five minutes. The other members send nothing.
- Simulated tests only: **NOT RUN** on Forever.

## No "incomplete data" or "partial estimate" (owner request, 2026-12-25)

- Owner: never show "Dati incompleti"; say how to get the missing data or show nothing. Do not call an estimate partial, and improve it where possible.
- **Labels gone**: the comparison, Per me, the loot lists and the detail panel show the value alone. `partial` and `deltaPartial` stay inside: they still sort a gain with open evidence after the others and keep it out of recommendations. Diagnostica still names them for the administrator.
- **Missing data**: a text names the action that recovers it, or the line is not written.
- **Better values** (engine version 10): `ItemEffects` gives "Use:", "Equip:" and "Chance on hit:" lines an average value in stats when the item is read. The read is cached, so a comparison costs the same as before. Weapon procs with no published rate count at one per minute. What no rule describes gets no number.
- **Enchants do not count** (owner, 2026-12-25), on the worn item or on the other: the same enchant can go on either. The reader takes the stats from the item link without the enchant, so an enchanted item gives the same score and the same evidence as the bare one. Weapon oils and stones follow the same rule. They are still named in the details.
- Coverage and sources: docs/research/gear/scoring/item-effects.md. Item set bonuses are not valued yet.
- Simulated tests only: **NOT RUN** on Forever.

## Guidami stood still on a material without a source (owner report, 2026-12-25)

- Owner: at Leatherworking 216 Guidami stayed on "Controlla Turtle Scale Helm in Leatherworking" with the recipe open. The batch of Leatherworking knew merchants and places only for the materials of the online guides. A recipe chosen by price can ask for any other: the missing Turtle Scale and Heavy Silken Thread had no action, and the page fell back to the check of the recipe.
- **Every missing material has a step**: a merchant when one sells it (`ProfessionCosts.supply` or the best price known), else the auction house, and besides that the place of `GatheringPlaces` when there is one. The other professions use `Prices:plan`, which always names a source.
- **Units on sale**: a recipe that needs more units than the last reading found is compared after the others, not dropped: its price holds only for the units on sale. Auctionator does not tell the quantity, so there nothing changes.
- **Auction income**: it is capped at what the materials are worth, so it favoured recipes with dear materials. It still lowers the cost, but no longer decides between recipes that pay for themselves.
- **No gaps, no estimates** (owner, same day): "either it tells me how to get the missing data or it shows nothing", and a calculated number is not marked as partial. In Professioni, Guidami and "Dove farmare" the counts and prices carry no "stima" or "circa", what was not read has no column, and every other missing reading names the window to open. A test refuses those words in the texts of these pages. A recipe just read whose number of crafts is unknown is shown one craft at a time.
- Simulated tests only: **NOT RUN** on Forever.

## Discord and Telegram in the app (owner request, 2026-12-25)

- Owner: the two links in the app too, "so that we have more control there". The app can open them, which the game does not allow.
- **Same invites**: the app starts from the same defaults (`links.rs`, compared with `GuildLinks.lua` by a test) and follows what the administrator saved in the game, read from `ViperiumExport.links`. Of several game accounts the newest one counts. An addon up to 3.10.0 does not export them: the app then keeps the defaults.
- **Only the two sites**: the window asks for a channel, never for an address. The app checks the invite with the rules of the addon and writes the site itself.
- The Store copy gets the buttons with the first submission after the one in certification.

## One version with the missing corrections (owner request, 2026-12-25)

- Owner: make all the corrections that are still missing, then converge on a single version. Read as known defects, not postponed features: the shop of Scaglie stays postponed.
- **Open pull requests.** #5, #38, #40, #41, #42, #43 and #47 were compared with the release branch: everything they change is already in it.
- **Crowded hunts.** A hunt sent one result per kill: a race holds 1024 and a client keeps 64 waiting, so a crowded or long hunt refused kills. Kills now add up like catches (`Competitions.addCatch`) and travel as totals every 30 seconds, with a last one at the end. The event carries the mark `T` (`totals`), its last optional field. Versions up to 3.11 refuse such an event, so their members do not see the hunt: showing it to them would give wrong standings. A hunt created by an earlier version keeps one result per kill for everybody.
- **Item effects.** What spells, attacks and blocks set off has an average value: see docs/research/gear/scoring/item-effects.md. Damage to who strikes counts for tanks only, mana from attacks not for healers, damage added in melee only in melee.
- **Texts.** The pages the earlier pass left out (calendar, reputations, dungeon access, dungeon guide, profile) no longer say that something is unknown or to be checked without saying what to do.
- **Left out, with the reason** (estimated later, see "Item effects that are hard to estimate"). 81 dungeon items keep an effect without a number: summons, heals, absorbs, bonuses of one class spell and effects on the target have no sourced value. Set bonuses are not valued: that is a new part of the score, not a correction.
- Simulated tests only: **NOT RUN** on Forever.

## Item effects that are hard to estimate (owner request, 2026-12-25)

- Owner: estimate the items with effects that are hard to estimate too. Every dungeon item now has a value or a reason to be worth nothing (engine version 12).
- **Measured first**: `ItemEffectRates.lua` holds how often an effect goes off, its cooldown and the damage of a summon, by item ID, from the WoWSims Forever logs. It replaces the flat "one proc per minute" of the weapons; a weapon nobody measured gets two, the most common rate.
- **Estimated where nothing is measured**: `ItemEffectEstimates.lua`, one rule for each kind of line, with every assumption named at the top so that it can be corrected with what members see.
- **`survival`**: healing, absorption and damage avoided share one unit, points of Stamina, so tanks weigh them most and the others a little.
- **Only who uses it**: healer mana, bear and cat bonuses, pet damage and the off hand count only for the classes and roles that have them.
- Costs are subtracted: a slower swing, the Intellect or the health an effect takes.
- The items of raids, player versus player, crafts and quests, and the set bonuses, follow in the next sections.
- Simulated tests only: **NOT RUN** on Forever.

## Raid, crafted and player-versus-player item effects (owner request, 2026-12-25)

- Owner: optimize and improve. After the dungeon items, the others: 1,161 of the 1,228 equippable items with an effect are settled (engine version 13); the 67 left are old or unused.
- **One spell of a class** has its own file, `ItemEffectSpells.lua`: cost, amount, cooldown and duration of 31 spells at level 60, read from the WoWSims Forever spell data, and nine kinds of bonus. A line that names a spell not listed there stays open instead of getting a guess.
- **Light in game**: lines are still read once and cached, and the rules are now found by the first word of the line instead of trying them all. With four times the rules, reading a line takes no longer than before on the development machine.
- **`physicalCrit`**: a critical strike bonus "with melee and ranged attacks" counts for who fights that way, not for casters.
- Bonuses that serve only against players, in one place, one school of magic or to travel are known and worth nothing.
- Simulated tests only: **NOT RUN** on Forever.

## Guides to the game's events (owner request, 2026-12-25)

- Owner: in-depth guides to world events, shown only while the event runs. "World events" is read as the events of the game calendar, not the guild's races and tournaments.
- The tab **Nel mondo** and the Home row exist only between the start and the end of an event; there is no list of future events. Several events at once are chosen from a bar.
- The dates are in `WorldEvents.lua`, not read from the native calendar, which the client loads only when opened. A feast with moving dates needs a line for each year.
- Quest cards show done, in the journal, to do, or the level or day needed, from the client's own quest flags. A quest that needs a profession rank is not counted in what is left.
- The text column of the dungeon guides moved to `GuideBlocks.lua`, shared by both pages.
- Out-of-season guides can be read in Diagnostica › Prove. Simulated tests only: **NOT RUN** on Forever.

## Item set bonuses (owner request, 2026-12-25)

- **Found on the way**: a comparison that touched any set was marked as unverified, so pieces of a set were never suggested. The bonuses now have a value (engine version 14) and those pieces compete like the others.
- **A table, not the tooltip**: `ItemSetBonuses.lua` holds what 209 sets are worth at each number of pieces, in the stats the score weighs. The tooltip hides the threshold of an active bonus and would have to be parsed for every piece; the table costs one lookup.
- The values come from the client texts, with the rules of the item effects and, for the texts those do not read, the estimates described in docs/research/gear/scoring/item-effects.md.
- Hit and expertise of a bonus stop at the cap, like those of an item.
- One replacement at a time: the comparison does not plan two or three pieces together, so a set that pays only when complete is not suggested from its first piece.
- A set missing from the table keeps the earlier behaviour: its bonus is unknown and its pieces are not suggested.
- Simulated tests only: **NOT RUN** on Forever.

## Special quest rewards (owner request, 2026-12-25)

- The addon also proposes quests that give neither experience nor gear upgrades: sleeping bag, Duskwood torch, bags, tools, toys, companions.
- **Their own page, not Esperienza** (owner, 2026-12-25): these rewards are for collectors and do not help leveling. Progressione › Collezione works at every level, also at 60 where Esperienza is hidden.
- A bag is proposed only when it is bigger than the smallest one worn, or a bag slot is free. Bags are not in the count of the rewards obtained, because they are replaced.
- Quests that exist only during a world event belong to the event guides.
- The list is a small fixed table from public guides. The game corrects it: a quest done, a reward owned or a final quest whose journal shows another reward changes or removes the row.
- Horde quests only, like the guild.
- Simulated tests only: **NOT RUN** on Forever.

## Complete dungeon guides (owner request, 2026-12-25)

- Owner: better descriptions and guides for dungeons and raids, with pictures that help to understand, most of all for complex dungeons above level 50 such as Sunken Temple. Two examples first (Sunken Temple, Onyxia's Lair), approved the same day.
- Owner, after the examples: long dungeons and raids first, little time on small dungeons, which often need no guide. Complete guides: the three raids, Sunken Temple, Blackrock Depths, both Blackrock Spires, the three wings of Dire Maul, Scholomance, Stratholme and Maraudon. The others keep the short guide.
- Bosses show their face, never a letter: a skull stands in while the client loads the portrait.
- A complete guide adds to the format an introduction, the way in parts with a map each, the order of the encounters, and for an encounter its steps, phases and mistakes. The other guides keep the short format and the drawing of their plan.
- Maps are schemes made of the same shapes as the encounter drawings, written as data: nothing is loaded for a guide that is not open. They show order and connections, not distances. The map of the six defenders shows the order of the round, because sources give no compass points.
- `GuideTokens.tga` and `GuideFloor.tga` are twice as tall: 0.9 MB more, for all guides together. The grounds are grey and tinted, so a dungeon needs no picture of its own.
- Sources disagree on whether Onyxia can be taunted: the guide says not to count on it.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Curiosità & Mondo and the first page of an event (owner request, 2026-12-25)

- Owner: a first page for world events with a very short description and the items one can get and use; the owner is thinking of moving world events and the collection away from progression.
- **Curiosità & Mondo**, after Avventure, holds Eventi mondiali and Collezione. This supersedes "Eventi › Nel mondo" and "Progressione › Collezione" in the sections above. Eventi is left to what the guild organizes. The owner chose the name on 2026-12-25.
- Owner, 2026-12-26: Collezione is the first tab and the one the section opens on. The rail opens it every time, also after a visit to Eventi mondiali; the link on Home still opens the event.
- "Can get and use" is read as class, level and professions of the character being played. Fishing and Cooking do not hide a reward, because anyone can learn them; a recipe of a profession the character lacks is hidden, one above their rank is shown with the rank.
- The level the client reads on an item wins over the guide's when higher.
- A reward counts as owned by its quest flag, the item in bags or bank, or a learned toy. A learned companion or recipe without a quest of its own is not recognized.
- Eight rail entries do not fit the smallest window at full height: they shrink there.

## Equipment upgrades: more sources, new weights, limits (owner reports, 2026-12-25)

- **World equipment**: `WorldGearData.lua` lists 4,474 items the dungeon catalogue lacks. Its stats only choose which items to ask the client for (the best four of each kind of source and slot, above what is worn); the comparison always reads the real item.
- **Weights** (engine version 15): the WoWSims Forever simulations of each build. Where they measure nothing, the median of the other published simulations, of the earlier weights and of those other addons share. One source alone never decides. An item reported as undervalued is not a reason to raise a weight.
- **Healers**: the published simulations disagree by up to five times, because they differ in when mana runs out. The median keeps the values near those of the other addons.
- **Limit of the estimates**: an effect nobody measured is worth at most 0.5 points of stats for each item level, and at most 30% of the weapon's own damage. Measured rates are not limited.
- **Known effects without text**: the client can give an effect line without its text. `ItemEffectValues.lua` keeps what our own rules give for 911 items, used only then. That this happened to the worn items of the report is deduced from the numbers on screen, not observed in the client.
- **Order**: the list trusted the order of the scan. Rows and groups are now always sorted by the chosen column, and each slot keeps the three best of all candidates.
- **Percentage**: it stays a share of the whole gear, which makes the slots comparable. The detail says so and adds the same gain as an amount of the build's main attribute.
- Weapon procs in Cat and Bear Form keep counting: they work on Forever.
- Simulated tests only: **NOT RUN** on Forever.

## Where a quest leads (owner report, 2026-12-25)

- Owner's rule: not taken, a quest leads to where it is taken; in progress, to where it is done; finished, to where it is handed in. For every quest and on every page.
- A member with the first sleeping bag quest in the journal was sent back to where it had been taken. The catalogue knew only the starters.
- **One function for every page**: `Navigation.questPlace` answers from the state of the quest: starter, objective or turn-in. A map button of a quest never decides by itself.
- **The client first**: its own quest mark wins over our table, so a wrong row of `QuestPlaceData` does not matter where the game knows better.
- **In progress without a mark**: the first unfinished objective, from `QuestPlaceData`. A creature or item found in many spots leads to the thickest group, in the quest's own zone when it has a fair share; what is inside a dungeon leads to its entrance.
- What is bought, crafted or earned has no place: the journal opens and the chat says how to get it. Never the giver: no place is better than the wrong one.
- **Started by an item** (2026-12-26): not taken, the quest leads to where that item is found, with its name.
- **Regenerating the table** keeps the place of a giver the new archive names but no longer places: an archive can lose a character that is still there. Quests the game withdrew are dropped.
- All Horde quests are in the table, not only those of our pages, because Esperienza tracks whatever is in the journal. It is one string, so it costs its 230 KB and no tables.
- A quest without objectives counts as ready even when the client does not say so.
- Simulated tests only: **NOT RUN** on Forever.

## Automatic build and armor kinds (owner report, 2026-12-25)

- A tester's Paladin was shown as "Magico" and was advised cloth. The addon took the caster table whenever the client named Intellect as the primary stat and no build was recognized. The client's stat no longer overrides what the class can play: Warrior, Paladin, Hunter and Rogue are physical, Priest, Mage and Warlock are casters.
- Shaman and Druid play both. The tree with most points decides from the first point; only without talents, or on a tie, the client's primary stat does. A build still needs three points to be named.
- All Retribution talents count to recognize Castigo, not only those that change a weight.
- **Armor**: a suggestion is the preferred kind or one kind lighter. This narrows the earlier rule, which let any lighter piece through on its score. Cloth stays possible for Druid and Shaman (below 40) casters and healers, whose leather is scarce; not for a healing Paladin. A comparison opened by hand still answers, with the note on the armor kind.
- Engine version 16, so saved estimates are made again.
- The tester's level, talents and version are unknown: the cause is deduced from the code. Simulated tests only: **NOT RUN** on Forever.

## Class guides (owner request, 2026-12-25)

- Owner: guides to play one's class better (builds, statistics, rotation), condensed from online guides, clear, with images and animations; "not for the next version but for the one after". The Druid was the example; approved the same day ("molto meglio, implementa pure"), the other eight classes follow its format.
- **Second round (owner, same day)**: every build has a guide of its own and play against players is included; the rotation must be clearer, with a way back to the phases of the fight; the rest must explain more with images. Hence the PvE/PvP switch, the phases and the strip of abilities in `RotationPlayer`, and `GuidePictures`. Tests require phases in every rotation and a picture for every situation.
- **Pace**: an ability stays on screen for the time its note takes to read, not for its time in the fight; the meters follow the computed time.
- **Against players** the statistics are an order with reasons, taken from the guides (since 2026-12-26 with weights too, see "Builds against players"). The build is never proposed as the player's own, only chosen.
- **Place (owner, 2026-12-26 Rome time)**: a section of its own in the side menu, "Guida di classe", instead of a tab of Progressione. It follows Progressione, with the open book as icon; the dungeon guides stay in Avventure › Guida. Same frame and `GuideBlocks` column as the dungeon guides, whose style the owner liked.
- **No GIF**: the client loads textures only, so a GIF cannot be shown by an addon. `RotationPlayer` draws the animation with the client's icons and adds no files. It does work only while visible.
- **The rotation is computed** by `ClassGuide.timeline` from costs, cooldowns and durations, not drawn by hand, and a test checks that it never spends what it lacks. Rage income is illustrative. The Cat keeps the thresholds of the WoWSims Forever rotation: Ferocious Bite with 4 seconds of Rip left, and 70 energy at 5 points or 75 at 4.
- **Review against the client's data (2026-12-26)**: ranks, levels, costs, cooldowns, durations and the talents each build takes were compared with build 1.60.1.71427. Corrected, among others: Death Mark lasts 6 seconds, so the Subtlety rotation follows the WoWSims order (Death Mark at 4 points, then Rupture when it is over); Improved Scorch stacks to 5; Illumination returns 70% of the mana; Entrapment holds for 3 seconds; weapon imbues last an hour; Wizard Oil is item 20750. Advice still rests on online guides and simulations.
- **Statistics** come from the weights of `Upgrade`, so the two pages cannot disagree. Shares under 5% are not listed.
- **Talents**: `ClassTalents.lua` is generated from the client's talents (1.60.1.71427) by `scripts/generate_class_talents.py`. Tests check rows, requirements and ranks, at each level for the levelling order.
- **Texts** live in the class file, like the dungeon guides. Names of abilities and talents come from the client; the English name is only a fallback.
- **Only the player's class is built**: every class file starts with `Guide.wanted(classID)` and returns at once for the others, so nine guides cost the memory of one. Tests and preview load all of them.
- **What to fear from each class** (`Guide.threats`) is written once and shared by the eight later classes; each adds only its own answer. Names are the English ones of the client.
- Simulated tests only: **NOT RUN** on Forever.

## Differences between the data and the game (owner request, 2026-12-26)

- Owner: a missing datum is never left to be found in the game. First a value from an online source, even if not surely of Forever; the game then corrects it. Data that does not match is reported, gathered with Muzio and extracted for the correction.
- **Automatic only** (owner, the same day): "una sorta di controllo automatico, non manuale da parte degli utenti". A first version with a form on the pages was removed before any release. What the client hides (abilities of enemies) is therefore not checked.
- **Only the administrator receives** what a single client sees; no other client keeps or relays it. The rest is compared from what the guild already shares.
- **Only real differences, and none twice** (owner, the same day): "Le differenze devono essere mandate solo se sono, effettivamente, differenze" and what is already known must not be sent again and again. A member asks with a short id before sending, also after a `/reload` or another login, and one member alone sends each difference. The rows of `FieldData` are another exchange: they share what is seen, equal or not, because the addon corrects itself by comparing the members.
- **Lightness before speed** (owner, the same day): "Assicurati che non ci sia troppo traffico. Questa è una feature secondaria, non deve diventare pesante per questo motivo."
- **A text to paste**, because an addon cannot write files or open addresses. It holds IDs and no member's name, since it ends up outside the game.
- **A price** differs when most of the members who saw it are outside 80–100% of the published one: reputation and rank discounts lower it. A real price up to a fifth lower is therefore not noticed.
- **A share of fish** differs from 200 catches on, by at least 5 points and 3 standard errors.
- **A quest giver** differs beyond 4 hundredths of the map; a quest that the table lacks is reported too.
- **Loot of a boss** comes from the window of its body, whose creature ID stays readable in instances, and from the client's loot history by encounter when the group rolls. An item that no boss has in the data counts only if it is rare or better and bound when picked up: the rest falls anywhere. Items of a chest or shared by the dungeon agree. An item the data gives and nobody saw is not a difference, because loot is chance; how often an item falls is not compared either.
- **Reputation of a quest** is the change of the standing between the quest's last page and 3 seconds after it. Up to a fifth more is a race or an event; less is ignored for a character more than 5 levels above the quest, and at Exalted. Two quests at once are skipped.
- **First export from the game (2026-12-28).** None of the 15 rows was news to our sources: five merchants and two quest givers had been cut from the generated tables, which kept three merchants and one giver; two came from a walking giver and a cave shown on the continent; two from Ogom, who falls with Jammal'an; one from plans that fall from about 35 bosses; three from the lists of gathering places. So the tables that compare must be whole, even when the pages show a few. What stays out on purpose: which boss gives a plan or a jewel that falls everywhere.
- **The merchant of a recipe** differs when the data names others or none. A member shares one merchant for each recipe, so a second one appears when somebody else sees it.
- `GetLootSourceInfo` in a dungeon, `C_LootHistory` and `ENCOUNTER_LOOT_RECEIVED` on Forever rest on other addons' reports (REFERENCES.md).
- Simulated tests only: **NOT RUN** on Forever. `GetQuestID`, `QUEST_DETAIL` and `QUEST_COMPLETE` are taken from the Classic API; if Forever lacks them, quests are not checked.

## Where to find every recipe (owner request, 2026-12-26)

- Owner: every recipe gets a published source first, even an uncertain one, and what the guild sees in game corrects it. The correction uses the merchants `FieldData` already records; no new packet.
- Order of the sources: merchant seen by the guild, merchant, reputation, quest, dungeon journal, common enemies, random drop, creature, chest, container, maker, fishing. Trainer, Alliance merchant or quest and "nobody found it yet" show only when nothing else is known.
- A recipe dropped by more than eight creatures is a random drop: the page gives the range of their levels, without the lowest and highest tenth, and one creature seen dropping it.
- The list column is narrow, so it shows kind and place; names are in the recipe's own panel.

## Dungeon guide: icons, Forever data and raid maps (owner request, 2026-12-26)

- Owner's rule: a missing datum is taken online first, even when it is not certain that it is of Forever; the game corrects it later. `REFERENCES.md` gives source and certainty.
- **Icons**: a card without a spell of its own names a creature or an event and has `icon`, a spell ID or a file of the client's icons. A test refuses a card without either.
- **Enemies** keep their own name: their spell only gives the picture.
- **Raid maps** use the places published by other addons, drawn as schemes of our own.
- `classic` stays on seven encounters, whose abilities on Forever nobody has published. The entries keep the Classic data.
- Simulated tests only: **NOT RUN** on Forever.

## Reputation quests and prices completed (owner request, 2026-12-26)

- Owner: a missing figure is never left to be learned in the game. It is taken online first, even when it is not certain that it is of Forever, and the game corrects it.
- Every reputation reward has a price, a token, a currency or the quest that gives it; a test requires it. How each was derived: docs/FOREVER-REPUTATIONS.md.
- **Powderfuse** follows the game logs collected by QuestieDB against the guides: the quests of the other goblin towns give it half their points. A step can name other reputations with `quests = { ids }` and their `share`.
- Quests of raids that are not open (Ahn'Qiraj, Naxxramas) stay out of the lists.
- Simulated tests only: **NOT RUN** on Forever.

## Item scores checked against the class guides (owner request, 2026-12-26)

Owner: "in base alle informazioni che abbiamo raccolto sulle classi vedi se bisogna migliorare i punteggi sugli oggetti". Rotations, talents, advice and sources of the guides were compared with the weights; the statistic bars were not, because they come from the weights. Engine version 17.

- **Weapon speed.** The guides ask for slow weapons; the score ignored speed outside Seal of Command. The share of a weapon's value that follows its average blow is now fitted on the item runs of WoWSims Forever. This replaces the earlier rule that speed alone never ranks weapons, which held for lack of evidence; it still holds for a character whose build is not recognized. The total weight of a weapon at the usual speed does not change.
- **Seal of Command** no longer has a value of its own: the measured share includes the strikes, and both together counted them twice.
- **Off hand.** Half the main hand before talents was the damage of the swing, not its value: strikes use the main hand. The simulated weights replace it, from the same sets as the main hand.
- **Weapon type talents** follow the main hand only, and only ranks observed in committed talents.
- **Caps below 60** are those of an enemy two levels above. A dungeon boss can be three levels above for a character at the low end of the dungeon: then some more hit would still help.
- **Not changed**: the other statistics, on which guides and weights agree; Hunter bows, where simulations give speed no clear value; healers, whose guides give no numbers. The builds against players had an order and no weights; superseded the same day by "Builds against players".
- Simulated tests only: **NOT RUN** on Forever.

## Hunting without the combat log (2026-12-26)

- `CombatLogGetCurrentEventInfo` is missing on Forever and `COMBAT_LOG_EVENT_UNFILTERED` is refused, so hunting races counted no kill. The reader is removed, not kept as a fallback.
- **Own killing blows**: the `PARTY_KILL(attackerGUID, targetGUID)` event, only when the attacker is the player. It is also told for the other members of the group, whose own clients count theirs.
- **Pets**: `PARTY_KILL` does not fire when a pet lands the blow. Statistic 1487, "Total Killing Blows", includes creatures and the pet's blows and rises in the frame of the death, just before `UNIT_DIED(unitGUID)`. A death counts when a rise at most 0.2 seconds old is still unused; the player's own kills use theirs too, and each creature counts once. A stranger's creature dying in the very frame of an own kill could be taken for it; accepted as rare.
- **Cost**: `UNIT_DIED` and `CRITERIA_UPDATE` are registered only from about the start to the end of a hunt the character joined. Otherwise hunting costs one rare event.
- **Instances**: the client hides creature GUIDs there, so nothing counts inside a dungeon. The organizer can still enter points by hand.
- **Boss ability icons** cannot be learned in game: the spell ID of an enemy's cast is a secret value too, and so is who casts it. `FieldData` no longer has the row kind `A`, which no client can ever have written; missing icons need published data.
- The signals were seen in game by the authors of other addons (REFERENCES.md); warlock demons and guardians were not. In Viperium simulated tests only: **NOT RUN** on Forever.

## Public records whoever is online (completeness review, 2026-12-26)

Owner: every built-in feature must be complete. Until now a record came only from its author, so an event was invisible to who never met its organizer online, and an author who came back told nobody.

- **Announcement at login**: a member sends short marks of its own live records (`VIPERIUMK1`, one or two packets). Who lacks one asks at a random moment, and the author publishes it again to everybody, once.
- **Copies**: a member asks up to three others for the records of authors who are offline. This replaces, only for these copies, the alpha rule that nobody else may carry a record. A copy is provisional: it goes through the same permission checks as the author's packet, is marked in the store with what was known directly before it, and the author's own packet replaces it whatever its revision.
- **Limits**: nobody speaks for a member who is online; a copy is taken only from a member who was asked. Results, seals, points, Scaglie, deletions, permissions and personal orders never travel this way. A copy that its author, present for seven minutes, does not confirm is dropped.
- **Agreement**: who hands a record over must not be able to change it. Only members who heard the author pass it on, a copy never travels a second time, and it is stored when two members sent exactly the same text. One member is enough only for something new, when nobody else can answer and nobody told a different version. So a single member can never change, move or cancel what a client already holds. The price: a change made while only one other member was online reaches the rest when the author, or a second member who heard it, is there.
- **Known limit**: addons cannot sign what they send. A modified client could still invent a new record of an offline member where nobody contradicts it, and two that agree could change one, until that member comes back. The owner accepted that what cannot be prevented is not a problem; nothing with a value depends on it.
- **Traffic**: nothing in a quiet guild; at most 120 packets answer one member in five minutes. Simulated evening of four hours, 40 members, 60 to 69 logins, about 30 online at the peak, 5 events, 2 races, 1 tournament, 1 announcement and 10 orders: 1150 to 1420 packets of this kind in total, about 20 for each login, at most 230 sent by one member and 127 in the busiest minute for the whole guild. All the traffic of the addon went from about 5500 to 7500-8000 packets, partly because records that used to be missing now arrive and are answered. Versions up to 3.17 ignore the prefix and keep working as before.
- **Raids** in the calendar follow the moderation capability (Capitano and above, and the administrator): they give no points, so the rule on races does not apply. Earlier versions refuse them.
- The page "Dati di chi è offline" stays for finished races and planned signals.
- Simulated tests only: **NOT RUN** on Forever.

## Pages of a new character (2026-12-26)

Found by opening every personal page with characters from level 1 to 60, with an empty log and no profession, in both window sizes.

- **Professions to learn** (`ProfessionLearning.lua`): the advised pair follows the armor of the class, and the partner of a known profession is the one that feeds it. An advice, not a rule: all nine stay listed. A character without professions has no saved reading, so the page reads the client directly.
- **Dungeon to aim at**: the last one opened to the level, else the first to come. Raids and the dungeons inside Alliance lands are never proposed. It is a row of the page only: Home, notices and groups do not use it.
- **Zone names** come from the client, which has no Italian version on Forever; the fallback names are now the same English ones.
- Simulated tests only: **NOT RUN** on Forever.

## Builds against players (owner request, 2026-12-26)

Owner, before the official release: check that every class and build is treated completely, and fill what is missing. The nine classes were checked build by build in recognition, choice by hand, weights, guides and names. Missing were the item scores of every build against players and seven of its guides.

- **Weights** in `PvpWeights.lua`, one set for each guide with the same `id`, replacing all the weights of the base build. No simulation measures play against players: they are editorial estimates, by the owner's rule that an uncertain figure found online is better than none.
- **Agreement**: a test requires that every guide against players has weights and that its order of the primary statistics is the order of the weights.
- **Caps**: 5% hit in melee and at range, 4% for spells, 5% expertise. Dual wielding keeps a quarter of the value past the cap, because plain blows still miss.
- **Never automatic**: talents do not say whether someone is about to fight players, so the build is only chosen by hand and has its own part of the menu.
- **Survival from afar** has no guide of its own at 60: the sources know no such build against monsters. `also` in the Mischia guide sends that Hunter there; below 60 Per salire stays.
- The weights of play against monsters do not change, so the engine version stays 17.
- Bonuses that serve only against players (shorter stuns, for example) still have no value.
- Shaman tank stays an experiment of the owner, not a gap.
- Simulated tests only: **NOT RUN** on Forever.

## Refactoring and performance before the release (owner request, 2026-12-26)

Owner: after the completeness check, a refactoring and optimizations where they serve, never at the cost of performance. Everything was measured first and only what gave a real gain was changed.

- **Measured and left alone**: loading (about 170 ms of compilation and 13 MB for the whole addon), the client with the window closed (about 0.1 ms every half second), the open pages once settled (about 300 views: 0.8 ms every half second for the median one, under 2 ms for all, 3 while Bottini compares its items), the login preload and its budgets, the traffic (nothing in a quiet guild; a login costs about 9 packets and 160 bytes more than 3.17.0, for the public records of offline members).
- **Screens on demand** (`PageParts.lazy`, `CraftingView:need`): five pages built every screen when they opened. Widgets created on the first opening: Competizioni 3,748 to 945, Ordini 2,419 to 1,037, Calendario 3,806 to 2,495, Tornei 1,784 to 1,262, Gruppi 2,215 to 1,741. The month grid and the lists need theirs.
- **Home**: `ProfessionStep.read` was about 85% of the redraw every five seconds. The answer is kept 30 seconds, 5 while an item is loading, and dropped by every event that redraws Home.
- **Events of the game**: `WorldEvents.window` keeps what it found for the hour, since every event begins and ends on the hour.
- **Professions page**: `RewardRecipeMaterialsView.lua` (4,648 lines) is now seven files; no line of logic changed.
- **Guides**: the dungeon guides weigh about 1 MB in memory, mostly text that is read. Loading them later would keep the same text in the compiled code, so nothing was gained by it.
- **Pictures** stay uncompressed TGA (39 MB on disk, loaded only when shown): lighter formats show bands in the dark gradients, as already noted.
- **Check**: the 736 page dumps of the offline preview, both window sizes, are identical element by element before and after. Times are from a PC outside the game: **NOT RUN** on Forever.

## Stutters with Seguimi, and what it advises (owner report, 2026-12-26)

The owner saw Viperium jump from 0.2% to 30–70% of the CPU for an instant while crafting and buying materials.

- **Cause**: with Seguimi on, every change of the bags, zone or skill compared all the recipes and worked out the steps to the cap in one frame, often twice: 73 ms and 8.7 MB of garbage for a craft with data like the owner's. With the profession window open the whole profession was read again too, also with Seguimi off.
- **Cure**: the prices are read once for each comparison, the answers are kept while nothing they depend on changes, and what is left runs in slices (`Slices`) of 2 ms a frame. The page on the screen stays as it is until the new one is ready. A craft now takes 2–5 ms of a frame. A click still gets its answer at once.
- **A step begun is finished** (owner): the advised recipe stays until its last rank once a craft is done, something is paid or its materials are in the bags, unless it turns green or cannot be made. Saved with the character for a day (`professionSteps`).
- **The number advised is a promise** (owner, 2026-12-29; replaces the rule above): ten trousers became another recipe after six or seven, because the number is an average and the step ended at the rank it aimed at. The step now ends when its crafts are made (`count`, `made`, counted from the player's own casts), whatever the points; a green recipe, a cheaper one or a missing price do not end it. What ends it early: no more points, or materials that nobody sells and nobody has. At the cap of the profession extra crafts would give nothing, so there the least number is advised and more follow if needed. Always advising the least number was left out: it means several trips for the materials.
- **Make or buy** (owner): `Prices:worthMaking` compares, unit by unit, the finished material with its own ones at auction prices. Owned units count at what they would sell for, so prices moving a little while buying do not turn the advice around. Making out of bought materials only has to save a tenth. What the player gathers is never replaced by bought materials. A material without a price, or not on sale, never blocks the guide: the finished one is bought.
- Left as they are: a change of level, talents or equipment (4–9 ms once, then spread over five seconds) and a guild list of 600 members (5–8 ms at each change).
- Times are from the simulator: **NOT RUN** on Forever.

## Interface icons in the style of the emblem (owner request, 2026-12-26)

Owner: redo the icons of the menu and the similar ones elsewhere, nicer and closer to the style of the addon.

- The same shapes make both textures: `InterfaceIcons.tga` (white, tinted in game) is drawn by `scripts/generate_interface_icons.py`; `SectionIcons.tga` (gold and emerald) is painted over them since 2026-12-30 ("Painted icons and scenes of the app").
- `Theme.setIcon` chooses: a gold icon of 18 units or more is the painted picture; a smaller one, or one whose color has a meaning (green, muted, the text of a button), is the plain sign. Pages keep asking for an icon by name.
- New names: `guild`, `discoveries` and `classGuide` for the menu. `quest` is now a quest mark, no longer the book it shared with the class guides.
- The owner approved the preview. Offline preview only: **NOT RUN** on Forever.

## First page after an update (owner request, 2026-12-26)

- The first opening after an update is Home, no longer Opzioni. The "Novità" window opens over Home, once, and only while "Mostra le novità dopo un aggiornamento" is on. The notes stay available from Opzioni, "Novità".
- Simulated tests only: **NOT RUN** on Forever.

## Several roles for one character (owner request, 2026-12-26)

Owner: he is both tank and healer, and wants to choose more than one role.

- **Saved** as `combat.preferredRoles`, a mask with the bits of `SignalModel.roles`, next to `combat.preferred`, one valid role. The mask exists only with two or more roles.
- **On the wire** the mask is a skill line with a reserved ID (4294967295). The decoder of every version since 3.0.0 refuses a profile with an unknown record, but skips an unknown skill line, so earlier versions still read the profile, with one role.
- **Equipment** needs one role: the one of the active build when it was chosen, else the first chosen in the order Tank, Healer, DPS (`Profile.playedRole`).
- **Gruppi**: choosing roles in the profile replaces the last ones offered there. **Calendario** keeps one role for each answer, since a member takes one seat.
- **Members list** (owner): when only one profession is shown it is a main one. If only a secondary one is registered as artisan, the highest main one is shown. With too little room the tags of several roles become their initials.

## Reputazioni opens complete (owner request, 2026-12-26)

- Owner: the first time it opens the page looks out of shape while it loads, with nothing that says so. Load it ahead at the start, and show a loading state.
- **Likely cause** (read in the code, not reproduced in the game): the page was made, measured and shown in one frame, before the client had laid it out and loaded its pictures, and it was drawn again only after five seconds.
- **Ahead of time.** The reputations step of the login preload also asks for the pictures, one a frame (`Art.keep`, about 8.6 MB for 22 pictures kept loaded). Once the window is open and the preload is over, `UI:prepareReputations` makes the page in `Slices` of 2 ms, never starting in combat. In the simulator it takes four frames.
- **Loading state.** The page stays invisible behind the loading panel until two frames in a row measure the same. Missing pictures and names on screen hold it for 1.5 seconds at most. The panel appears after 0.15 seconds, so a page that is ready does not flash it.
- A resize, a change of tab and the opening of the complete guide draw once more at the next frame, for the same reason.
- Simulated tests only: **NOT RUN** on Forever.

## Avventure becomes Dungeon & Raid (owner request, 2026-12-26)

- The side menu section Avventure is called "Dungeon & Raid": the old name did not say what is inside. Gruppi stays there, although it also serves quests and battlegrounds, because it is used mostly for dungeons.
- Texts and the in-game "Novità" use the new name, so that they point to a section that exists. Internal keys and preview view names (`adventures`, `avventure-*`) stay. Earlier entries of this log and of the changelog keep the old name.
- Checked in the offline preview only: **NOT RUN** on Forever.

## The faces of the bosses load at login (owner request, 2026-12-26)

- Owner: the pictures are fine, but for a couple of seconds the skulls show instead of the faces. Load them ahead.
- **Cause**: a portrait was asked for when its row was first drawn, then waited three seconds off-screen for the model. The choice of a boss waited again, because the title needs a portrait of its own.
- **Ahead of time.** From the catalogue step of the login preload `BossPortrait.prepare` makes one portrait of every boss, one every 0.2 seconds and never in combat: first the dungeon that suits the level, then the other suited ones, the raids and the rest. About 390 portraits in 80 seconds in the simulator. It holds no step of the loading screen.
- **The open dungeon goes first**: `stock` asks for two more of each of its bosses, for the title and for the drawings of Guida.
- **Shared.** A token off the screen gives its portrait back, so Bottini and Guida use the same ones.
- The three-second wait stays: the client does not say when a model has loaded, and a portrait shown too early is a black square.
- Opened in the first seconds after the login, or on a boss chosen at once in a dungeon just opened, the skull can still show for a moment.
- The memory of the portraits is the client's and is not measured. Simulated tests only: **NOT RUN** on Forever.

## Prequests first in Dungeon & Raid (owner request, 2026-12-26)

- Owner: give the prequests more weight. The page must say what to do before looking for a group, and the dungeon quests not done yet need a redesign that makes them easier to understand and to complete.
- **`DungeonPlan`** works it out without widgets. Its answer has the chains (prequests in order, with the quests they unlock), the quests to take, the ones to do inside, the ones to hand in and the ones that wait for a level or for another quest of the dungeon. `ActivityDetails` only draws it. It replaces "Da accettare" and "Catene da iniziare o proseguire", which showed one step and the name of the next.
- **Whole chains.** The catalogue kept up to three steps beyond the dungeon. The others are in `DungeonData.steps`, apart from the dungeon quests, so that the group search and the scan of offers do not grow.
- Chains that share a step are one card. Of alternative prerequisites the one finished or in the journal counts, else the shortest way. A step of another class, race or profession is never shown.
- **Given inside** (`within`): a quest whose giver, object or item is only in the dungeon cannot be taken before, so it does not count among what is missing.
- A chain longer than four steps shows three and opens with a click. **Mappa** is only on what can be done now and goes through `Navigation.openQuestPlace`, by the rule of "Where a quest leads".
- Anthion's Parting Words now asks for The Challenge, and Blackmaw Counter-Offensive for the Timbermaw chain, as in QuestieDB 1.1.17: they were offered too early.
- Rehearsal "Prequest di un dungeon". Simulated tests and offline previews only: **NOT RUN** on Forever.

## Deleting notices, and found recipes (owner request, 2026-12-26)

- "Cancella lette (N)" in Notifiche deletes the read notices of the character in the current guild, without a confirmation. "Vecchie" was taken as "already read". Notices that stop a repeat (an unchanged opportunity, a change recovered at login) stay saved as `deleted`, unseen, until the 30 days pass: without them the same notice would come back.
- `noticeRecipeFound` is not sent when the finder can use the recipe (has the profession at any skill and is not known to have learned it) and nobody in the guild asked for it. When the learned recipes were never read, the finder counts as able to use it. A recipe of another specialization than the finder's is not theirs to use.

## The own Discord name from the list (owner request, 2026-12-26)

Replaced on 2026-12-28 by "Only the access with Discord gives the name".

- Owner: instead of typing the name, select one of those online and say "that is me"; all the alts inherit it. The text field is gone. Who is not in the list chooses when they are; a name chosen earlier stays.
- **Which characters are one player's**: those that logged in with the addon in this guild from the same saved data (`guild.members`, account-wide). The game gives no other evidence, so characters of a second game account choose for themselves. The last choice made on any of them counts for all, also for a character created later, from its first login.
- **In guild**: record `M` lists the other characters of the sender. Two characters are one player only when each names the other. Of the characters that have a name, one is believed only if all the others name it: a stranger who claims a name together with its owner's characters is not believed, and the owner still is. A new alt is shown to the others once a character that they already know has been online again. Earlier versions ignore `M`.
- One character is shown for each player: the one online, else the highest level.
- A name that another member already has is refused, with that member's name.
- Simulated tests only: **NOT RUN** on Forever.

## Scaglie with no event (owner request, 2026-12-26)

- Owner: only Muzio or the guild leader can give them, also without any kind of event. Tesoro has "Assegna o togli Scaglie" for those two. Every client checks the sender, as for the decisions in a race.
- **Scaglie only.** Points stay tied to a race or a tournament, where they mean a place.
- **Same record, no new packet.** The record is of kind `C` on the key of who decides with an id of all zeros, which no race has. Versions from 3.10 accept it and count the Scaglie; they only show "gara" beside it. A new kind would have been refused by them, together with the other records of the same packet.
- They cannot be deleted as a race: a removal of that key is refused. The opposite decision undoes one.
- The form stays open after a decision, to give Scaglie to several members, and lists the latest ones: the guild leader does not see the Registro.
- Simulated tests only: **NOT RUN** on Forever.

## Auction purchases still in the mail (owner request, 2026-12-26)

- Owner: with four materials to buy, each one bought in the auction house counts as bought and the next is shown; with all four bought the next step is the mail, then the rest.
- **What is a purchase**: `ConfirmCommoditiesPurchase` followed by `COMMODITY_PURCHASE_SUCCEEDED`, or `PlaceBid` of at least the buyout followed by `AUCTION_HOUSE_PURCHASE_COMPLETED` (one item). A lower bid is not one: once won, the item is found when the mail is read.
- **Never twice**: a purchase leaves `auctionBought` when a complete read of the mail shows it. What the bags gain at the mailbox (up to 3 seconds after it closes) is taken off the mail read last, then off the purchases not seen there. A purchase that a complete read does not show is kept for 10 minutes, because the client's list can be late, then dropped. Mail and purchases older than 30 days do not count.
- **Order**: the mail comes after the last auction purchase or material to gather, so one visit takes everything, and before what only merchants sell. This is the order Leatherworking already had.
- **Cost**: event-driven. The mail is counted again only when it is read or something is bought, and pages plan again only when a count changed.
- Simulated tests only: **NOT RUN** on Forever.

## Guides of the class quests (owner request, 2026-12-26)

- Owner: a guide for the class quests, "ben articolata e spiegata per tutte le classi" and illustrated wherever possible. Approved place: Guida di classe, a tab "Missioni" next to the builds; Home opens the guide of the quest it advises.
- **A chain is one goal**, not one quest: the list has the reward as its name ("Forma di orso"), because that is what a player looks for. Only the chains the character's race can do are shown; with two ways for the same race the page offers both and starts from the one under way.
- **Progress is read from the journal**, never saved. A quest taken or finished proves the ones before it, so an optional letter that was skipped does not hold the page back.
- **Pictures**: icons of rewards, items and abilities, the face of the bosses whose portrait is known, and the client's own map of the zone with the steps on it. Without the map picture the points stay on a plain ground, still in the right position. The other creatures have no known display ID, so they have no face.
- Who gives a quest and where it is done come from `QuestPlaces`, as for every map button. What was wrong there was corrected in `catalogues/quest_place_supplement.json`, not in the guide.
- **Left out**: Zul'Gurub, Ahn'Qiraj, Naxxramas and what starts in Molten Core (Benediction, Rhok'delar); the equipment sets every class has (Mokvar, Loren Ravenlock); the letters of level 1; quests that only give experience.
- **Sunken Temple gives all three rewards** (Icy Veins, Conquest Capped, comments on Wowhead); ForeverDB still lists a choice. The dungeon catalogue follows the first.
- Simulated tests only: **NOT RUN** on Forever.

### Names and map (owner request, 2026-12-27)

- Owner, trying Wisdom of the Guardians in game: the page led to the shrine but not to the enemy that shrinks the druid; "metti i nomi dei mob e dei luoghi cliccabili che ti mandano alla posizione stimata"; the map "è da rendere più chiara", for every class.
- **Every name with a known place is a link** in the sentences of a step, and in "Prendi da" and "Consegna a". It opens the map on the most crowded spot, in the zone of the step when the enemy lives in several. What is inside a dungeon leads to its entrance. Zones and capitals are not links: they have no single spot.
- **The map shows one step**, the one to do now, with buttons for the others. A number is a place, not a step, and the list under the map says what each one is. Marks too close move apart; the list and the links keep the true place.
- The links are the client's own inside a font string, so they wrap with the text. If a client does not hear them, the list under the map opens the same places.
- Simulated tests only: **NOT RUN** on Forever.

### What to do first, where, and how to tell (owner request, 2026-12-27)

- Owner, on the curse and poison of Wisdom of the Guardians: "basta che rimuovo le alterazioni di stato indicate e basta? In qualsiasi punto della mappa o vicino da qualche parte specifico?", then "fallo con tutte le missioni di classe di tutte le classi".
- **Three rows, always in this order**: "Prima" (done, worn or active before), "Dove" (anywhere, or the exact spot), "Riuscito se" (what the player sees). They stand under the sentence they explain: under the step, or under one of its parts.
- **Only where a doubt can arise**: using an item, an emote, an effect, an escort, a disguise, a ritual. A step that says to talk to someone, or to kill and collect, has none, and a row without an answer is left out.
- The names in the rows are links; they do not add places to the map of the step.
- Simulated tests only: **NOT RUN** on Forever.

## Crafting and gathering professions followed together (owner request, 2026-12-26)

- Owner: Blacksmithing had no Seguimi button and was not joined with Mining as Leatherworking is with Skinning; "stessa cosa per alchemy e herbalism, da convergere insieme quando hai entrambi".
- **Cause of the missing button**: the step that smelts named Mining through the rank catalogue, which has no label for it. The error stopped the page before the button was shown, only once the Mining recipes had been read. The sweep of the offline preview now covers the pairs with those recipes read.
- **Joined list** (`ProfessionPairs.lua`): the crafting row carries `gathering`, the other row leaves the list. Only for the Horde, below 300 in the crafting profession and with both ranks readable. At 300 the gathering one is a row of its own again and Seguimi passes to it.
- **Order**: what is owned, then the gathering trainer when its rank is full or must rise, raising the rank a missing material asks for, digging, buying, smelting, crafting. The auction price stays beside a rank to raise.
- **Ore instead of bars**: for a miner a bar whose ore can be dug is always smelted, also when the finished one costs less. The common smelts are written in the addon, so the Mining window need not be read first; a reading replaces them. Since 2027-01-01 the same holds for the parts that the crafting profession makes of what is dug (powders, bolts, casings, grinding stones), when the character has both professions; without the gathering one the cheaper way stays.
- **Gather or buy, always both** (owner, same day): "Poni sempre la scelta tra farmare e comprare, indicando dove farmare come scelta principale ma fornendo anche i costi stimati dall'asta", as with Skinning. Every gathering step has the auction cost of what is missing, and that of the finished bars when known; a rank to raise has it too. `farmSource` holds the choice for each material until the interface reloads, as in Leatherworking; `Choice.plan` receives it as `bought`. Fish raised with Cooking has the price without the switch: catching it is what raises Fishing.
- Engineering and Mining go together too (owner, 2027-01-01), in the same way: stones and ores to dig, bars to smelt, one card. Nobody has both Blacksmithing and Engineering with Mining: the professions are two.
- Simulated tests only: **NOT RUN** on Forever.

## One look for the windows that follow step by step (owner approval, 2026-12-28)

- Owner: "Aggiorniamo la grafica della guida dinamica in tutto l'addon migliorando dove possibile". He saw the images before and after and chose to put the new look in the trial.
- `GuideWindow.lua` holds the parts for Guidami, Seguimi in a dungeon, the arrow and the card outside a dungeon: the header with the picture of the place or the profession, the progress (a piece for each step), the ground of the step with a strip in the color of its kind, one row of actions. A new window uses them.
- **Gold is the main action only**: floors and phases are tabs, green when chosen. Back, skip and the full guide are signs with a tooltip, so that the actions fit in one row.
- Owner, the same day: "nell'addon cerca di non mettere troppo testo quando sarebbe più chiaro aggiungendo delle immagini". Guidami draws an exact place on the map of its zone (`GuideWindow.drawMap`) and drops the written zone. In a low window the map goes first and the name comes back.

## One look for every guide (owner request, 2026-12-26)

- Owner: "Assicurati che tutte le guide di tutte le professioni siano allineati graficamente. Le differenze di stile devono essere giustificate da esigenze documentate di UX", and to organise long texts and make them schematic wherever possible.
- **Reference**: the two panels Leatherworking already had. `ProfessionBoard.lua` holds the parts and `View:layoutBoard` is the only layout, for single and joined professions, gathering and secondary ones. A new guide uses them; a part that changes, changes for all.
- **Same step everywhere**: the cards are drawn from the state Seguimi uses, so page and window cannot disagree.
- **Texts**: a short name and a value, one title for each subject (`Facts.lua`). A sentence stays only where it is a single remark on the step, such as why a recipe cannot be confirmed. A place is said once, in the title or in the corner of the card.

A guide may differ only in these points. Anything else is a defect.

| Difference | Where | Reason for the player |
|---|---|---|
| No "Materiali", the path takes the whole width | Gathering, a rank to learn, disenchanting, recipes never read | There is nothing to buy or count: an empty panel would look like missing data. |
| "Materiali" below the path | Every guide, page narrower than 620 points | Side by side the names of the materials would be cut. |
| Two rank bars and "Percorso condiviso" | Joined professions | Two ranks grow together, and one explains why the other waits. |
| No "Mostra tutte le tappe" | Cooking, Fishing, First Aid, gathering | They have no fixed route: the next recipe or zone depends on the rank and on what the character knows. A list would promise steps that change. |
| Map of the zone and counts of bank and mail in the step | Leatherworking | Its batch is planned on bank, mail and bags together, and its leather comes from one zone chosen for it. |
| Strip "Precedente / Attuale / Successiva" | Leatherworking without the guided batch | Only there can another stage be opened to read how its recipe is learned. |
| "dal mercante" in place of the word that changes the source | What a merchant sells | There is no choice to make. |
| No word that changes the source for the fish | Fishing with Cooking | Catching it is what raises Fishing. |
| Icon and picture in the heading | Each profession | It tells at a glance which guide is open. |

- Simulated tests only: **NOT RUN** on Forever.

## ViperiumDB (owner request, 2026-12-27)

- Owner: give the module of the app's data an emblem, call it simply ViperiumDB, and move into it all the external data of the game that were inside Viperium.
- **What it was.** `Viperium_Dati` held no game data, only what the app writes: who is on Discord, the answers to events and suspended versions. That is now `App.lua` inside ViperiumDB.
- **What goes in.** Facts taken from outside: catalogues, places, loot, recipes, prices, and the guides. A new file of this kind goes there. A module with both facts and code is split: `<Module>Data.lua` in ViperiumDB, the code in Viperium.
- **What stays.** Rules and interface: weights of the scores, texts of the interface, event dates computed by code, pictures.
- **How they meet.** Addons share only globals. ViperiumDB leaves its table in `ViperiumData`; `Database.lua` moves the fields into the private table of Viperium and clears the global. Nothing is copied.
- **Same version only.** With ViperiumDB missing or different, Viperium opens only a notice: a page on wrong data would be worse than none. Saved data are not read or written.
- **Two packages.** The app up to 0.2.9 refuses any folder but `Viperium`, so one package alone would stop updates for everybody. See RELEASE.md.
- **Rejected.** Load on demand: Home, tooltips and Seguimi need the data from the first minute, and a load in play is a visible stop.
- **Emblem.** Three gold and emerald discs, the usual sign of a database, with the V of Viperium, drawn by `scripts/generate_interface_icons.py`.
- Simulated tests only: **NOT RUN** on Forever, and the new app not run on a member's PC.

## World of Tools 1.3.9: arrow and quest details (owner request, 2026-12-27)

- Owner: review the updates of World of Tools, update the links and integrate better. Viperium never depends on it: **each integration has an equivalent of ours, used when World of Tools is missing**.
- Checked 1.3.6 against 1.3.9 (2026-12-26). The layout of the prices, their server keys and the hand-over of a map place are unchanged. No code is copied.
- **Defect found**: World of Tools keeps the client's pin on the target of its arrow, for tracked quests too. `WorldMap.placePin` took that pin for the player's and kept it, so the place never reached the arrow. The pin noted in `WorldOfToolsCharDB.arrowWorldPin` now gives way, unless it is `claimed` (put there by the player).
- **One arrow** (`Pointer.lua`), in this order: TomTom's public functions (World of Tools answers to them when its option is on); World of Tools' arrow, which follows the client's pin, checked one second later in its list of places; our own window. An unknown layout ends in our window.
- This supersedes "no arrow of our own" in the older coexistence notes and, for the TomTom interface only, the ban on writing to its list: places are temporary, named, and only those Viperium added are removed.
- **Seguimi** moves the arrow with its steps only after the player asked for it from its window.
- **Quest details**: `WorldOfToolsAPI` version 1 offers the open quest and a corner of its page. The client's details have the same button through `QuestMapFrame_ShowQuestDetails`. World of Tools hides that corner while its CodexIT button is on.
- Left out: Professions +, GPS +, Stat +, Journey + and Gear + have no public functions, and Viperium has its own professions, gathering and equipment pages.
- Simulated tests only: **NOT RUN** on Forever.

## How to get a piece of equipment (owner request, 2026-12-27)

- Owner: the pieces "Nel mondo" could not be opened to see how to get them, nor was it written anywhere. For those to craft: can I make it, and if not, what do I do to get the recipe, when I have the profession.
- **Defect found**: the section existed, below the stats and out of sight, with only the kind of source and a name. It now comes before **Cosa cambia**: it is what the panel is opened for.
- `ItemSources` turns a source into rows of `Facts` and one place for the map; `ItemSourceData.lua` holds the facts, read only for the item that is opened. A description is kept for three seconds, because the page asks again at every refresh.
- **Random drops** name no creature. The databases list hundreds with an unknown chance, and sending somebody to one of them would be false: the level of the enemies, the three zones with most of them and the auction house instead.
- **Recipes** reuse `RecipeSources` and the learned recipes the addon already saves. Without the profession the recipe is not explained, as the owner asked; who can make it in the guild is.
- **Quests** lead to the first of the chain still to do.
- **Rank gear**: only what a Horde merchant of Forever sells. The epic pieces are the rare ones improved with a seal, so they show both prices.
- Owner, same day: also a map, or marks on the map, of where the enemies that drop the piece are. `SourceMapView` draws them on the client's picture of the zone, in the panel and larger in a window. It draws nothing on the game's maps, as "Dove farmare": the client's map gives way to the one of World of Tools when that is installed. The button still leads to the game's map with the pin.
- For random drops the points are the enemies of the item's levels that the database lists as dropping it, on a grid of 50 by 50. The zones are now counted on those alone: before, friendly creatures and other levels counted too, and some items named a zone with no enemy of their level.
- Rare enemies often had only a point in the game's coordinates, inside the squares of more than one zone: the nearest creature with a known zone decides. It agrees with the zone of the item database for all the 219 pairs that have one.
- Simulated tests only: **NOT RUN** on Forever.

## Zone maps with every place (owner request, 2026-12-27)

- Owner: nearly all the maps of the addon look empty, as if never explored; they must be fully detailed.
- **Defect found**: the client keeps the picture of a zone in two parts. `C_Map.GetMapArtLayerTextures` gives only the ground; the places are separate pictures that the client's own map adds once discovered. Viperium drew the ground alone, so even discovered places were missing.
- `MapOverlayData.lua` (ViperiumDB) lists those pictures for the 45 zones of Forever that have them, by map art. They are file IDs of textures already in the client: no image is added to the packages. Cities, continents and dungeon floors have none and were already complete.
- `MapArt` is now the only drawer of zone pictures, in place of three copies of the same code. An art that is not in the list, after a change of the client, shows the places the character has discovered.
- A picture already drawn at the same size is not drawn again.
- The game's own world map is untouched: there the undiscovered places stay hidden, as the game wants.
- Simulated tests only: **NOT RUN** on Forever.

## Seguimi in a dungeon, trial (owner request, 2026-12-27)

- Owner: a guide that says what to do from where you are, and sums up the strategy before each boss. Sunken Temple first; other dungeons only if it proves useful there. On 2026-12-27 the owner asked to have it in a trial version that the app installs, not in a package to install by hand.
- **Rooms, not coordinates.** `UnitPosition`, `C_Map.GetPlayerMapPosition` and `GetPlayerFacing` give nothing in instances. The name of the room does not need the camera or the player's tracked quest.
- **Estimated position: studied, left out of the trial.** Other addons track flight masters one after the other and solve the camera from where the client draws each marker. The distance they used before closed with build 71309 (5 December). It hides the tracked quest's marker, pauses in combat, and needs the camera at certain angles; a patch can close it.
- **The room never ticks a boss.** Only an encounter, a body or the player does. Jammal'an's death proves the six defenders dead, because his door opens after them.
- **Detours** (Atal'alarion, Avatar of Hakkar) are offered in one line and come in front only when the group goes there.
- **The entrance hall has no name**, so a place without one is taken for it: unless the last named room is on the floor of the step in front. Coming in, also after a death, always starts from it. Owner: which of the four corridors, and in what order, is what is missing most.
- Owner, on the first pictures: less text, more images. Captions stay under 40 characters (a test checks it), the way is a dotted line, the summary became the drawing of the positions, and the defenders are clicked on the map.
- **Balconies have the name of the hall they face** (seen in the game by the owner, 2026-12-27: "The Pit of Refuse" beside a statue). `landings` ties them to their ring while its step is open. Seven places read by the owner the same day (3.23.1): the balcony of Mijan is "The Pit of Sacrifice" and can be reached without passing "Hall of the Cursed"; the entrance hall, the stairs above and the passages below all have no name, and the client gives no map number. So with the defenders alive that name means a balcony, unless the group comes from the rooms of that floor: whoever jumps down too early sees the ring. A place without a name belongs to the ring only for `passage` seconds, 45 by the statues and 180 by the defenders, fights left out (our estimates): after that it is the entrance hall, which the owner saw taken for the ring on 2026-12-27. Going out of the instance forgets the last room.
- **Only inside** (owner, 2026-12-28): the window opens by itself on every way in, also after it was closed, and goes on the way out with its minimap button; no page opens it from outside. The place is read again every half second, because the events of a zone may come before the client knows the new one.
- The optional first detour is proposed first, with "Salta", so that the order is the one numbered on the map.
- **After a wipe, from the entrance** (owner, 2026-12-29: "dovrebbe mostrare la strada dall'inizio fino al boss in cui ti trovi ora"). Going out with something already done starts it, because the client does not tell a wipe from another reason to leave: the way in is the same. The step where the group was stays in front until the end of the way, whatever rooms it passes. The way is computed from those drawn for the steps (`DungeonWalkReturn`), so it follows every correction of them; `back` in a Walk file adds only what no step draws: passages between maps, doors with a key, roads that shut. Computed once for each step, not every second.
- **The dots of the way flow** (owner, 2026-12-29). One script on the drawing (`Diagram:drawTrail`), 30 moves a second on the same textures, about 15 to 40 of them; no script without a way, and the client stops it with the window closed, reduced or on the strategy.
- **Width and transparency of the window** (owner, 2026-12-29: it "occupava troppo spazio"). The width is dragged from the corner, with no line of its own under the gear (owner, same day: "non serve Dimensione"). The player chooses the width only: the height follows from the step, so nothing is cut and nothing scrolls. The texts keep their size, because a scaled window would make the names on the map unreadable; tokens get smaller instead, and a narrow window puts the signs in a second row. The transparency stops at 70% and the grounds under the header and the step at 40%, so words stay readable over a bright place.
- **The target cannot open the strategy**: creature names and GUIDs are secret in instances.

## New layout and navigation (owner request, 2026-12-28)

It replaces the shell of "Restyling phase 1", the Home and its settings, "Per me" and the picture bands. Older sections keep the names of the pages of their time; docs/TESTER.md has the table from old to new.

- Owner: the content was squeezed by a header of fixed height and by side bars, sometimes two. Prototype first, approved the same day; approval to develop is not approval to publish a version.
- **Menu of symbols, narrow by default.** The owner refused a navigation that lives only in the home page, and also six generic verbs ("fa confondere"): twelve entries with concrete names. `settings.railWide` widens it; under 880 units it stays narrow.
- **Reputazioni is under Esplora** (owner, 2026-12-31), no longer under Migliora: the page lists the reputations, what they give and their guides, and measures no improvement of the character. Its contents stay as they are until the page is redone.
- **One bar.** `Shell.lua` draws the menu, the flyout and the bar. A view gives its path with `shellPath`; the sub-pages of Eventi keep their own "Indietro" line, because the way back there depends on where the player came from.
- **No boxes around sections, tables and lists.** `Theme.panel` is a section without box, `Theme.area` an invisible frame, `Theme.dialog` the box of a true dialog, `Theme.plate` the fill of a true card.
- **Shared parts**: `ListTable` (one table: columns that drop when narrow, rows built only in sight, a row that opens in place), `PictureCard` (dungeons, zones, competitions), `StepList` (numbered steps), `Theme.part`. A new page uses these before drawing its own.
- **Guides followed** (`Guides`): one rule for everybody chooses four, the player edits them per character, at most eight, and can go back to the choice of the addon. The owner did not want an order such as "the next thing to do".
- **Few choices per piece** (`EquipmentChoices`): at most five. The effort weighs on the gain (now 1, short 0.9, long 0.6, guild 0.75), so a small gain at hand comes before a slightly larger one that takes weeks. The best piece of the guild is second and never left out; what one gets alone has priority over being helped.
- **Confronta is inactive**, not deleted: the owner finds it useless as a page of its own. "Prova un oggetto" was refused.
- **Who can be helped** (`HelpMatches`): computed on the client of the helper from what is already shared; nothing new travels and nobody is written to. Limits against expensive gifts at low level: green for anybody, blue from level 50, never epic, within 8 levels of the member, only for an empty slot or a gain of 2% or more for the member's build (`EquipmentChoices.much`). At first it was a piece 12 levels behind: the owner refused item level alone as a basis. A profile older than 14 days says nothing.
- **Bags** (2026-12-30, the example of the owner of 2026-12-28: "gli manca ancora uno slot per la borsa o ha ancora borse piccole"). Two numbers travel with the profile (`combat.bags`, an extra `W` line): the size of the smallest ordinary bag worn and of the largest one a quest gives now. What is in the bags is never shared. A proposal is larger than both, so the quest has priority, and never over `BagUpgrade.fair` (6 places, 2 more every ten levels), so that no costly bag goes to a low level; blue ones from level 50, never an epic, as for the pieces. At most six rows, after the pieces, the smallest worn first: with many members short of a bag they filled the page. In "Può aiutare te" the bag is the last row, because places are no score. The first reading after the update waits for the next change of the profile.
- **Page of who can be helped** (owner, 2026-12-28: "meno testo e più schematico"): icons and one or two words in each cell, no sentences. The rule of the list moved to the tooltip of its title. An empty list is a sign with two words, and the two stand side by side.
- **Squad of a raid** (`Squads`): the calendar event is the squad, so there is no second list to keep. Only the equipment counts, against the pre-raid best in slot of the build (owner, 2026-12-28): not the item level alone, not the guide read; potions perhaps later, with a number the guild chooses, and raids will ask for different things. The first version shared four yes/no answers; it was never released and is gone from the wire: worn pieces and talents are already in the profile.
- **Best lists** (`PreRaidData`, `PreRaid`): two for each build, before the raids (`lists`) and with the open ones (`raid`), from published guides and not computed by us, so that members find the same names there. A pre-raid piece changes only when two sources agree against it. Obiettivi measures the pre-raid list only: it says who is ready for a raid. The gain is measured by our comparison, so a piece the list prefers but our weights do not is no gap. The pieces are put on one after the other; rings and trinkets count as pairs and weapons as one choice. The hit cap is left out, because it is known only for the player. The "ready" threshold came on 2027-01-02 ("Who is ready for a Raid of ten").
- **Obiettivi, road to the raids** (2026-12-28; the owner left the choice to us after seeing the picture): the page is icons first. `GearRoad` puts for each place the worn piece, the pre-raid one and the one with the raids side by side; bags and bank count as owned, only for the player. A worn piece our comparison finds better than the pre-raid one counts as reached (`fit.beaten`). What can be had without a raid comes first. The percentage and the squad still measure the pre-raid list.
- **Bar under a piece** (owner, 2026-12-28, first try of 3.24.0): full and green when there is practically nothing better, almost empty and red when far behind, one bar for each piece. It was full and gold for "much to gain" and read the other way round. Its length is the score of the worn piece over the score of the best choice shown for that place, both for the build; the color goes from red to gold to green with it. The counts on top keep saying how much of the whole equipment a change is worth.
- **Tank or healer** (`ClassSpecs.playedRole`): the committed talents come before the declared role and the one of the client when these say tank and the tree heals, or the reverse. A Balance Druid never tanks. The owner has a set for each and was measured as a Bear with healing talents; whether the declaration or the client said tank was not read. Fury, Feral and a declared damage role keep the old rule.
- **Mark in Equipaggiamento**: a piece says "Bis pre-raid", "Bis raid" or "Bis" (in both lists) and is never cut from the five choices.
- **Finished dungeons** (`GuildRuns`): key, time and number of guildmates of the newest 16 runs of 30 days. Never names, loot or failed attempts. Two members who report the same dungeon within two minutes were together. The owner tells the guild in person, so the addon shows no notice about it.
- **Board of the guild** (`GuildBoard`): only for who may moderate. At first gear was set against members within three levels (replaced on 2026-12-31, below). Personal orders are left out. It lists, it does not act.
- **Wire**: runs travel as extra `W` lines of the profile, with numbers versions without them ignore. No new message kind.
- **Equipment on the board** (owner, 2026-12-31; `GearShare`, `GuildGearView`). The pre-raid list only says something at 60; below it the board counts empty places and pieces 5 item levels under the character. The average of the neighbours was dropped: when all are behind nobody looks behind. The number shown first is how many places gain 2% or more, the percentage second, because builds are not comparable with each other. No "ready" mark here.
- **Best owned piece, not best of the last days** (owner, 2026-12-31): worn, bags and bank as last seen; what was sold is gone. This narrows the rule of 2026-12-28 that nothing of the sets is shared: for each place with a large gain the one piece that counts travels with the profile, with where it is. Every client of the guild receives it, only the Quadro (leader, deputies, administrator) shows it. At most one message every 5 minutes for this alone, none below 60 and none the first time.
- **Raid di gilda counts the same pieces as the Quadro** (owner, 2026-12-31): `Squads` takes the result a member shares, so that the two pages never disagree. The percentage and the names of the places are shown there, not the pieces.
- **Where the pieces come from**: of the 480 places of the 29 pre-raid lists 22% come from dungeons and 20% from professions, so both are listed; merchants, quests and reputations are each one's own work and show in the detail only.
- **One switch for artisans.** The profile of an artisan says once whether orders are welcome, instead of once for each profession.
- **Banner pictures** of Home, Gilda, Avventure and Eventi are gone with the banner; the others are still used by the cards.
- Rehearsals in Diagnostica › Prove cover the squad, the board and who can be helped.
- Still open: rules of the Bottega, a cap on the Scaglie of artisans, notes inside an order, whether the menu opens wide the first time.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Page of a dungeon quest (owner request, 2026-12-28)

The owner asked for a page for each dungeon quest, as DungeonJournal has or better, and approved the development on the two pictures shown to him: every quest with the data at hand, steps and drawings starting from the long dungeons.

- **A list and a page.** The list keeps the order of `DungeonPlan`, so it never disagrees with the page of the dungeon.
- **Steps, not prose.** Our texts are short lines written for the addon, not the text of the game or of another addon. Names stay as the game writes them.
- **An objective belongs to the step that names it.** The order of the client's objectives is not trusted. What matches no step is listed apart under "Nel diario", so a count is never put on the wrong step.
- **A boss no guide draws is on the map of Seguimi** (2026-12-30), the others faded. Kormok, and Jarien and Sothos, are called by the player and have no place there: their two quests show no map.
- **The maps are those of the dungeon guides.** One drawing to correct, not two. A quest has a drawing of its own only where the guide has none (`DungeonQuestDrawings`).
- **Experience only where it is known**: nothing is written for the others. What the client says wins.
- **Party**: who has the quest is shown only if the client answers `C_QuestLog.IsUnitOnQuest`; the addon says that a quest can be shared but does not share it.
- **The zone is in the page** (owner request, 2026-12-28): a quest still to take shows the map of the zone of its giver without leaving the addon, drawn by the map of the class quests. Only what comes next is marked, with the number of its step; a quest under way in the dungeon has no zone map, the drawings of the guide are enough.
- **Inside a dungeon is not the zone outside.** `QuestPlaceData` puts who is inside at the entrance. `DungeonEntrances` recognizes those points, so the text says the dungeon and the mark says "Ingresso".
- Rehearsal in Diagnostica › Prove: "Una missione di dungeon".

## The way to a dungeon (owner request, 2026-12-28)

- Owner: one button that leads to the entrance; what is needed to get in appears just outside, only if the button was used, with "Non mostrare più"; nothing at all where nothing is needed. The caption is his: "Portami qui".
- **Seguimi stays inside.** The card outside is another window with one fact in it; it goes away on the way in.
- **Optional keys are not mentioned** (Shadowforge Key, Workshop Key, Scepter of Celebras, Mallet of Zul'Farrak, Brooch of the Wardens): one enters without them. Who already carries their own Drakefire Amulet sees nothing.
- **"Non mostrare più" is for one dungeon and the whole account**: it is the player who knows, not the character.
- **The way ends** inside, after two hours, when the arrow is closed or when another place is chosen. It survives a `/reload`.
- **Two doors of Stratholme, one button each**; where two ways are as good (Blackrock Mountain, Barrow Deeps) the nearest is taken without asking.
- Rehearsal in Diagnostica › Prove: "Davanti a un dungeon con la chiave".

## Quests to share in the dungeon (owner request, 2026-12-28)

- Owner: check and tell which quests of the dungeon one is in can be shared with one person or more. One companion is enough for a quest to be listed.
- **A window of its own**, not part of Seguimi: it matters for a moment, also in the dungeons and for the players without Seguimi.
- **The addon shares, on a click only.** This replaces "does not share it" of the page of a dungeon quest: a list with no button would send the player to look for each quest in the journal.
- **Only quests done in the dungeon**, by the data or by their section in the journal; the other wings of the same instance count. A prequest done outside is left out.
- **Only who says it can take the quest is named** (owner report from the game, 2026-12-28: the window named members who had the quest, had finished it or could not take it). `IsUnitOnQuest` called missing quests that were there, and nothing in the client tells about finished ones. Every Viperium now reads its own journal, with the prerequisites of `DungeonPlan`, and whispers the list to the guildmates of its party. A missing alert is better than a false one: who does not answer (not in the guild, no addon, older version) is never named. An affirmative `IsUnitOnQuest` still excludes.
- **Whispers in one's own party only**, quest IDs and nothing else, on a change of the list. A list is accepted only from who is in the party.
- Each member is proposed once for each quest: 30 seconds after the click, or once the window is closed, that pair is not shown again until `/reload`. A new member or a new quest brings the window back.
- **Party only.** In a raid group the members of one's own party are read.
- Rehearsal in Diagnostica › Prove: "Missioni da condividere nel dungeon". Simulated tests and previews only: **NOT RUN** on Forever.

## Search outside the guild (owner request, 2026-12-28)

- Owner: fill the places left once the guild has been asked, after a look at "LFG - How It Should Be" and "LFG Forever". Rules and pictures were approved the same day before development; the rules are in SPECIFICATION.md.
- **Guild first.** The outside search never starts by itself: it is put in front after ten minutes or when nobody else in the guild fits. Interested members count as seated, so only the places really free are looked for, and an invite is refused when there are none.
- **The game's group finder is the only source.** Chat channels are not read: it would be constant work and the names of the dungeons are localized. Nobody is found who did not list themselves.
- **Every action is a click.** The client asks for one to search and to list a group, and no automatic invite or whisper is wanted. Two seconds between contacts, also against double clicks.
- **Listing is an attempt.** Neither addon we read calls `CreateListing`; when the client refuses or stays silent for six seconds, the button opens the game's own window.
- **No paid carry.** The fourth style of the game (carry) is not offered.
- **Outsiders are never named to the guild or stored** (the recruiting campaigns have their own rule, 2026-12-29). The author sends three counts (`X|owner|id|revision|tank|healer|damage`), taken only from the author of the search and with a growing revision. Versions without it ignore the line. Listings and conversations live in memory until `/reload`.
- **A member the client hides is neither guild nor outsider**: nothing is told until the identity can be read.
- **Conversations** open only for who was found, asked or invited, or for whoever writes while the group is listed. Whispers of guildmates stay in the chat. At most 20 conversations of 40 lines.
- **Full group**: only when the last place is taken while the search is open, so a search started with a full party is not closed.
- Only five-man dungeons for now; quests, battlegrounds and raids after the first tries.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Long dungeons in the window that follows the group (2026-12-28)

- Owner: prepare Blackrock Depths with great care, study how to improve the window, for the other dungeons too; sooner or later every dungeon and raid gets one.
- **The way first.** No group does all of Blackrock Depths, so a dungeon may have `routes`. The window asks before the first step and marks the ways that suit the player (key held, quest active). It never chooses alone. Our choice, to be judged in the game.
- **Steps without a boss.** The lock or the braziers are ticked by hand or by the first room beyond them, because the client gives no event for them.
- **Any order.** Being in the room of a step puts it in front; "Tappe" goes to any step by hand. No separate notion of free groups: it would do the same with more rules.
- **What cannot be undone waits** (2026-12-28, after the owner lost the way to Bael'Gar): a step that shuts the way to others (`after`) is not put in front by its room while they are open, and a step whose way is shut says how to reach it now (`shut`).
- **Quests.** Only the player's own, read from the journal, a caption each. A detour they need stops being a detour.
- **Opening by itself** (owner, 2026-12-28): an option turns it off. Our reading: on by default, and with it off the button beside the minimap stays.

## The maps of the dungeons keep the real proportions (owner, 2026-12-28)

- Owner, trying Blackrock Depths in the game: the map was not clear at all. "L'immagine va bene astratta ma le strade devono avere proporzioni e direzioni corrette."
- **A plan instead of boxes.** `DungeonPlans` takes roads and rooms in pixels of the client's map of the floor and `DungeonGuideDiagram` draws them as strokes: north up, one scale for both directions, junctions open. Any dungeon can use it: Blackrock Depths first, then, for the owner's words of 2026-12-29 ("precise rispetto alla mappa che sennò faccio fatica a ritrovarmici"), the others one by one.
- **One map for what is walked together.** A floor too big for the window is split where the group takes a door or a stair, and floors that share their coordinates and lie side by side are on one map (Lower Blackrock Spire). `Plans.place` turns the ways of a walk from pixels to its maps, `Plans.points` reads them from a text.
- **Not the client's own picture**: the owner accepts an abstract image, and some languages of the client lack those files.
- The room of the group is lit instead of a ring around a point, because the addon knows the room and not the exact place.
- **Every dungeon** (owner, 2026-12-29: "cerca di rendere le varie immagini precise rispetto alla mappa che sennò faccio fatica a ritrovarmici"). The dungeons up to the Scarlet Monastery and City of Dalaran, Ruins of Lordaeron, Excavation Site and Hall of Thanes follow. The links between the rooms are compared with written guides too, after the wrong way out of the arena of Blackrock Depths.
- **Where two ways cross at different heights** (Wailing Caverns, Razorfen Kraul) the upper one has another ground. Where whole rooms lie on one another, or one map would be too small to read, there are more maps: the top of the tower of Shadowfang Keep, the two halves of Razorfen Kraul.
- A token may stand a little beside its boss when two would cover each other; roads and rooms never move.
- Previews only, laid over the map of the client to compare them: **NOT RUN** on Forever.
- **The raids and four dungeons below 44** (2026-12-29, owner: "cerca di rendere le varie immagini precise rispetto alla mappa che sennò faccio fatica a ritrovarmici"): Hyjal Summit, The Barrow Deeps, Onyxia's Lair, The Drowned City, Gnomeregan, Blackfathom Deeps and Razorfen Downs. Every floor of the client is a map of its own, so the platform of The Wild King and The Forgotten Pool have one too. Labels are short, because the window is getting narrower.
- Where the map and our captions disagreed, the written guides decided (REFERENCES.md): Gnomeregan was wrong. In The Barrow Deeps the map also has a tunnel from Blackmaw Den up to Amethrax, which no guide names: it is drawn and mentioned, but no way uses it.

## Eight more dungeons on their real plans (owner, 2026-12-29)

- Owner: the pictures of every dungeon must be precise against the map, otherwise it is hard to find one's way. Zul'Farrak, the three wings of Dire Maul, Blackmaw Hold, Shaper's Terrace, Uldaman, Krol'dok, Sunken Temple and Alcaz Prison now use `DungeonPlans`.
- **One floor, one map, unless levels overlap.** Dire Maul West has the corridor of the ghosts on its own, North its throne; Blackmaw Hold has six maps. Shaper's Terrace is one wide map cut in three, otherwise it would be too small.
- **Sunken Temple**: only the floor of the dragons changed, because its rooms were in the wrong places. Entrance (turned on 2026-12-31, see "North at the top"), statues and ring stay as the owner tried and approved them, and so does that floor without names.
- **Captions follow the drawing**: with north up, "left" and "right" became compass points where a turn could be misread.
- **Steps ticked by hand** were added where one way crosses two maps and nothing dies in between: `portico` and `cell` in Dire Maul West, `north` and `descent` in Blackmaw Hold.
- Uncertain places, drawn as the sources say: the Krol'dok Gate, the cell of Mason, Katerina and Folkar in Alcaz Prison.
- Links between rooms checked on written guides as well as on the pictures (REFERENCES.md). Previews laid over the maps only: **NOT RUN** on Forever.

## Seguimi leads to the merchant (owner, 2026-12-28)

- Owner, on a step that named a merchant with only "Percorso" below: a button that takes him there. He chose the captions **Portami qui** and **Torna alla guida** (it was "Percorso").
- Read as valid for every step with an exact place: merchants, trainers, quest givers. A step that names only a zone keeps **Mappa**. Both use `WorldMap.open`, the one way to lead to a place.
- `ProfessionAdvice.located` adds the spot of a merchant to a place that has only its map; it never moves somebody to another map.
- When the captions do not fit on one row, **Torna alla guida** goes below.

## The three wings of Dire Maul in the window that follows the group (2026-12-28)

- The client gives one instance for the three wings and names hardly any room, so the room alone cannot tell them apart as in Blackrock Spire. In order: the nearest door seen just before coming in, the room name if there is one, a boss of another wing, the wing of a saved run. **Apri Seguimi** on the page of a wing always wins: the player knows better.
- **East** asks between the whole wing and the jump, **North** between the tribute and every boss; **West** has one way, because every pylon is needed.
- The guide pages and the window share the same maps (`addon.DireMaulMaps`), drawn once.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## New window of the app for PC (owner request, 2026-12-28)

- Owner: wider than tall, in the current style of the addon, with the automatic updates in the first page and a line that says what they do: with both off, one switch turns on the addon and the app together; then each has its own, as always in Opzioni. Pictures shown first, approved the same day.
- **960 x 560**, at least 760 x 480: it fits a laptop with the screen enlarged by Windows. Four pages in a menu with names, because there is room for them.
- Colors from `Theme.lua`, icons from the same shapes and materials as the addon. The pictures cut from its textures were small and blurred: the owner asked for better ones. Icons and scenes are paintings since 2026-12-30 ("Painted icons and scenes of the app").
- The page Discord shows the boxes of the sign in only when `View` carries `discord_me`.

## Access with Discord and a live list (owner request, 2026-12-28)

- Owner: the list of who is on Discord in the app too, a way to say who one is there, passed to the addon by itself; "Accedi con Discord" instead of a choice from the list; in the game the list renews itself or with a button that touches nothing else. Rules and pictures approved the same day before development.
- **No secret**: the source is public, so the app is a public client with PKCE. It asks for `identify` and `guilds.members.read` only and never for the email. The token stays in the Windows Credential Manager.
- **The name, not the identity, reaches the addon.** An addon cannot prove to the others what a file on its PC says: who edits it by hand can still claim a name. The rules for a name claimed twice stay as they were.
- The app gives the name that the public list shows (nickname on the server, display name or user name), because the list has no usable identifiers.
- An expired access keeps the name in the game and asks to sign in again; "Scollega" removes it. Since 3.32 no name is chosen by hand ("Only the access with Discord gives the name").
- Superseded on 2026-12-29 by "Only two entries in the list of addons": **how the list arrived without `/reload`**: the game reads the file of an addon when it loads it, and one marked LoadOnDemand can wait. The app keeps 40 small copies current; each loads once in a session. Supersedes "Nothing else passes, by game rule" of "Desktop companion" for this direction only. Screen capture, sounds and key presses stay rejected.
- **The app creates the copies**, not the package: who has no app has no extra addons in the list, and an older addon does not ask for them.
- **Blizzard's rules** (read 2026-12-28): the UI Add-On Development Policy has nothing against it. The EULA forbids in general to modify the game or to read its data with unauthorized software; read literally it also covers what the app already did. The owner was told and chose to go on.
- **Traffic**: the first client that finds the list ten minutes old loads a copy and tells the guild. An unchanged list costs one message. A useless copy, with the app closed, doubles the wait up to an hour.
- Simulated tests, offline previews and builds only: **NOT RUN** on Forever nor against Discord.

## Only the access with Discord gives the name (owner request, 2026-12-28)

- Owner: with the access in the app, "Sono io" in the game is redundant and less safe. The page no longer lets anyone pick a name; without one it says to sign in from the app.
- **Names chosen by hand are dropped**, here and in the guild: they cannot be told from the others, so the names now have a record of their own (`I`, saved in `identities`). `L` and the saved `names` are ignored. Who signed in with the app has the name again at the next login.
- Cost accepted: a member without the app, or with an addon older than 3.32, is in the list but not matched to a character.
- An addon still cannot prove what a file on its PC says: this removes the easy way to claim a name, not every way.

## Complete review of the code (owner request, 2026-12-29)

What the review of 3.43.0 and 3.44.0 decided, where a later change could undo it. Where a section above says something else, this one holds.

**Whole addon**
- A caught error goes to the client's own error handler, also in the published package (`addon.fault`): once for each text, at most 50 in a session, never in the chat. A debug build also writes it in its log. In the automated tests such an error fails the test.
- `Theme.hint` is the only way to give a control its tooltip. The files of a family begin alike (`CompetitionX.lua`), the first one makes the table; each file begins with a comment that says what it holds.
- What is read only for the test report is in files named `Diagnostics...`, which the published package leaves out.
- The order of the TOC is tested (`tests/load_order.lua`): no file may take a name of the addon, while it loads, before the file that makes it.
- What a character of the player did for everybody stays when it leaves the guild: tournaments it closed, prices and places it told. Everything else of that character goes (`StoreDeparture`).
- Only a new rank of a profession, or a skill learned for the first time, starts the advice again: the points of weapons and defense change none of it.
- A large profile is written and read in one frame (300 recipes: about 4 and 9 ms, once in a transfer of 80 seconds).

**Races**
- A departure is told also after the closing, by the organizer or by who closed the race, with the team that keeps the points: `Q|owner|id|member|at|revision|team`. Versions up to 3.42 read only the form without the team, which goes first to who does not say what it holds.
- An edit made now is judged by its time, one that is told again by the results already made. Of two edits of the organizer the later one wins, whatever its number; an edit that its author lost in a crash of the game is given back by a manager who has it.
- The seal with more results wins, and the results of the organizer always replace others with the same numbers (no longer "the first seal a client accepts"). Who closed a race repeats its seal at login.
- Every greeting is preceded, for each race, by what the client has of it (`C`, at most 233 bytes): only the rest is told. What the organizer no longer has after a crash leaves the others too, and who made it sends it again: its game is the only one that adds results, so its numbers rule.
- 14 days after its end the results of a race are joined, one row for each member and rule. Only the points and their correction are needed after that.

**Calendar and groups**
- The answer to a login goes on in pieces: 8 packets every 3 seconds, written when their turn comes.
- Calendario and Gruppi are drawn once in a second of the server when nobody touches them; a click, a message or a change draws them at once. The forms and Fuori gilda follow what is typed and what the game answers.
- The listing of a search that expired, or that a moderator closed, is left to the game (to verify on Forever). Only **Ferma la ricerca** takes it away at once, and says when it could not.

**Crafting and recipes**
- An answer about the recipes begins when the one before has left the queue, and goes to the whole guild once when three or more members wait, as for the orders and the registrations.
- "Senza artigiano" counts from the day the order was made (7 and 14 days), not from its deadline. The saved field `order.reminderWeeks` stands beside `reminderPhase`, which is still read; neither is sent.
- An order archived as expired is not closed for ever: a later version that is open takes it out of the archive. A completed or cancelled one stays there.
- A claim that cannot be confirmed any more is forgotten by the requester; an artisan still there repeats its own every 12 seconds.
- The catalogue is read once (256 recipes in a slice) and kept until a registration, a profile or the roster changes; the search works on these rows.

**Professions**
- The first page of Leatherworking and the sample recipe of Blacksmithing are gone: nothing showed them any more. The gate 71542 of the button that opened Guardian Gloves went with them.
- Recipes on a cooldown of days are never compared, learned or not (`RecipeOffers.cooldowns`): a profession is not raised with one craft in some days.
- A comparison is given again for 30 seconds only with the same key (`question` in ProfessionChoiceCompare.lua): what a comparison begins to depend on goes there.
- `stock` may know of more than the client counts: the fish that the player catches is worth any number, so it is always asked.

**Dungeons**
- A way does not touch itself (way back after a wipe): each way is followed as it is drawn, and only different ways join where they touch. A Walk file where a way can be left at its own crossing gives the short cut as a way of its own.
- The way back is worked out in one frame (1 to 3 ms) and kept until a kill, the route, the quests or the bags change.
- One order of the bosses on every page: the one of the guide. A dungeon without a guide keeps the order of its data.
- The line of a role in a guide (`tank`, `healer`, `damage` of a boss) is written when the one of its plan would say something else than the steps; `tests/dungeon_guide.lua` fails for a guide that forgets it.
- Every small window is dragged and put back by `GuideWindow.movable`.

**Equipment and reputations**
- `ReadCache` keeps at most 1,500 items for a character (trimmed at 1,650), about 0.4 KB each: what a level 60 with two builds looks for. A store smaller than one pass is emptied while it fills. The text of a read is written at logout only. When the fields of an item change, `ReadCache.itemSchema` goes up.
- A comparison has one shape: it is never saved or sent. The list kept for the first look (`upgradeSnapshot`) holds texts and numbers, under a key with the version of the addon.
- Item effects: the first rule that matches a line answers, in the order of the files in Viperium.toc (Attack, Defense, Class, Neutral). Before moving a rule check that no line matches two rules whose order changes.
- "Per me", the next rewards and Panoramica take what the class uses or what `UpgradeSuggestions.wearable` admits for one of the two builds, so a piece that Equipaggiamento proposes is never "Non per la tua classe". Dungeon › Bottini keeps `forClass`.

**Search and rehearsals**
- Cerca reads the names that the client already has as fast as the budget of a frame allows. Only the ones asked to the server are waited for: a second for each round, ten rounds at most.
- The rehearsals are in one file for each area; the page shows them in the order of `Rehearsal.order`.

## Only two entries in the list of addons (owner request, 2026-12-29)

- Owner: the list of addons of the game must show Viperium and ViperiumDB and nothing else; data that are not always current are fine.
- The copies loaded on demand (`ViperiumLive01`…), the records `U` and `N` and the button **Aggiorna** are removed. The game reads what the app wrote at login and on `/reload`, and the guild gets it from there. Hiding the entries was possible in the game but not on the screen of the characters.
- The app deletes the folders left by its versions 0.3.1 to 0.3.4. Those versions delete them too when the TOC of the addon no longer has `X-Viperium-Live`.

## Recruiting campaigns (owner, 2026-12-29)

- Owner: only the General channel, one message for each zone and a wait valid for all the clients; the waits are set by hand and never depend on how many texts there are. Only whispers count as answers. A campaign starts with at least one recruiter, is seen only by who accepted it and is left at any time with a visible button. The three looks are all kept. Deputies write the texts too, and every change is recorded. A recruiter can also recruit alone while they travel.
- **The zone and its General must agree** (owner, 2026-12-30): the client changes the channel some seconds after the map. The name of the channel ends with the zone it belongs to; until it does the button is off, however long it takes. A channel with the name of a zone that is never the one of the map is trusted after thirty seconds, and from then on only there; one without any zone in its name is waited for thirty seconds at each border. Zone and channel are read again at the click.
- **A click for each message.** The client asks for a key or a click to write in a channel, and no automatic message is wanted.
- **The turn is computed, not handed over.** Every client sorts the members of the zone by their last message and reads the turn from the clock of the server: ten seconds each, two of pause. Two turns let go skip a member for two minutes; who is away, idle or in a dungeon has none.
- **The copies of a zone are not told apart**: since November 20 addons cannot read the layer. One wait counts for the whole zone.
- **A recruiter** is whoever the client lets invite (`CanGuildInvite`), not a rank of ours. The campaign ends with the last one; five minutes of grace cover a reload, and after three hours it asks whether to go on.
- **Contacts are the exception to "outsiders are never stored"** (Search outside the guild). Kept: name, class, zone, state and who takes care of them, for seven days, on the clients of the recruiters. What they wrote leaves the client that received it with "Passa a un reclutatore", or once a recruiter talks with them, and only for recruiters (see the conversations below). The past campaigns hold numbers and members, never the name of who did not join.
- **A contact taken without a word** goes back to everybody after five minutes, on every client by itself. When two take one together, the first wins.
- **Written means that a message has left** (`CHAT_MSG_WHISPER_INFORM`). "Scrivi" only opens the chat, so until then the contact is taken and the five minutes run. The ready phrases and an invitation are words too.
- **One conversation, one card** (owner, 2026-12-31: a card for each whisper was a nuisance). From the first word of the recruiter the card is a line: name, "Invita", X. It never moves because somebody else writes, so nobody presses "Invita" on the wrong name; who is new has the card under it. The line leaves after five minutes without a word of either, and "Invita" stays in the page. The X holds for the conversation, which ends after a quarter of an hour of silence. After an invitation only one that went wrong brings them back.
- **A no of the recruiter is final** (owner, 2026-12-31): "Non interessato" and "Non riguarda noi" are never undone by what the person writes; who changes their mind is invited by hand. Of the second only the name stays, for the seven days of the others and out of the page, or the next whisper would be an answer again.
- **"Invita" gives the line to paste in the chat** (owner, 2026-12-30): Forever forbids addons to invite to the guild, also from a click. The window of the Discord invites opens with `/ginvite` and the name selected; Ctrl+C leaves the keyboard to the game and shows the next keys, the answer of the game closes it. Who opens it takes care of the contact. Left out because other addons found them blocked too: a macro on a protected button and the line put in the chat by the addon.
- **Who cannot invite keeps no contacts**: the ones they received go away when they leave, when the campaign ends and when they come back too late to resume it. The list is one for the characters of an account, so nothing else is touched.
- **An invitation counts once, when the game says so**: "Invito mandato" is written only by the sentence of the client, never by a click. If the client says nothing, who took care of the contact until they came into the guild counts as the one who invited; for a contact still new, the recruiter who received it. Of one that nobody took, nobody. Who declined can be invited again: the sentences are heard for a quarter of an hour more.
- **Friends are not an answer**: of the character, of Battle.net and the companions of the group, like the members of the guild.
- **The cards wait for the end of a fight and of a dungeon**, with their sound and the question on going on. What stays is the number on the button beside the minimap.
- **The outside search comes first**: a whisper to an open conversation of `OutsideSearch` is not an answer to the campaign.
- **No ranking of who sends**: people are in order of name, and there are no points or Scaglie.
- **Texts** are records with their author, the last one of each key in force. The name of the guild is `{gilda}` in the defaults, given by the client: it is never in the source. The defaults follow the message the guild used before the addon (owner, 2026-12-29), with an invitation to whisper at the end, since only whispers count.
- **The register has its own tab, Modifiche** (owner, 2026-12-30): under the texts it was long and out of place. One line for each change, the whole texts before and after it under the pointer.
- **The conversation of a contact** (owner, 2026-12-31) is kept until "Invita" or "Non interessato", at most sixty lines, and goes away with the contact after seven days. The recruiters who already hear of the contact receive it when it is handed over, when it pauses and when it closes. "Non riguarda noi" deletes it and tells nobody. What is said after the invitation is private and is not kept.
- **Who may come is marked, the others close by themselves** (owner, 2027-01-01): a contact written to stayed "In corso" for seven days, because nobody presses "Non interessato" for who just stops answering. After thirty minutes without a word it is "Senza seguito", which is not a no: a word of either side opens it again, for the recruiter who hears it. Each client comes to it from the lines it was told, so nothing travels. "Ci pensa" (state `thinking`) puts who may come in "Da risentire", together with who did not answer the invitation in half an hour and who is in another guild; who was to be invited and was not in the game goes there too. That group is of every recruiter: the first who writes or invites takes them over. It ends seven days after the last word. Who nobody answered stays in "Da contattare": the silence is ours.
- **The conversations travel when they pause** (owner, 2027-01-01: the last message is always readable): after five minutes of silence, or every fifteen minutes when they never pause, not line by line. Only for the recruiters, and without a campaign only for who already knew of the contact. After "Invita" nothing is kept, as before.
- **The outcomes are counted from the contacts**, on each client, and nothing is sent: what this client was not told is "Esito non noto". A contact that goes away after its seven days leaves one more in the numbers of its campaign, never the name.
- **The welcome is a button, never automatic** (owner, 2026-12-31): one click for a line in the chat of the guild and a whisper about Discord and help. Only who took care of the contact has it, once; the card and the page offer it for five minutes from when they came in (owner, 2027-01-01: later it makes no sense), and then the row says only "Entrato in gilda". Who came in while the recruiter was out of the game counts from the last word, so after a long absence there is no button. One text each, without rotation, written by who writes the others.
- **What each zone and hour gives** (owner, 2026-12-31): zone, three hours of the day in Italy and weekday, by who sent the message, not by who invited. Each client counts only what happened on it: its messages, the whispers it received, the newcomers its recruiter took care of, for the last message of who received the whisper. A record is one day of one member and only its author can tell it, so a repeated or late one changes nothing. The hour of an answer is the one of the whisper, at most a quarter of an hour after the message. Counts and levels only, never a name of who answered. Who is still in the guild later is left out: it says how the guild is, not how the recruiting went. The counting came before its page, because what is not counted is lost.
- **Rendimento compares the answers, not who came in**: newcomers are so few that one more would change the first place. No rate under thirty messages. Three tables and not a grid of days and hours, whose fifty-six cells would be empty for months. The average level is of who came in (owner: the average, not a band).
- In a window where the tabs do not fit, "Reclutamento" and "Discord e Telegram" are "Recluta" and "Discord".

## Wished pieces and their road (owner, 2026-12-29)

- Owner: a piece is saved when it is met, also only for its look, and the guide begins when the player wants. The list is free, twelve pieces are followed together. The addon never compares nor advises against a piece saved by hand. The others see whether you look for a piece, and an option decides it. The three choices are called Personalizzato, Pre-raid BIS and BIS. A piece that asks for a reputation leads to its guide.
- **The best pieces do not count among the twelve**: they come from the build and change with it.
- **Order of the steps**: first what the level allows, dungeons before Raids; then the place with most pieces, where one that opens another place still closed counts the pieces of both; then the lowest effort. A place never comes before the one that opens it.
- **"Intanto"**: what needs no trip of its own (orders, reputations, honor, the auction house) does not hold the road.
- **Skipped**: among the best pieces, one from before the Raids that takes days is left out only when its replacement is in a Raid already open to the character. "Lo voglio lo stesso" puts it in the list.
- **Shared by default, only the list of "Lo voglio"**: never the best pieces, nor what is in the bags or in the bank. It says what a player would like, not what they have.
- **The key is given once for each character and only when free**, outside a fight. Who takes it away does not get it again. Clicks with Shift and Ctrl belong to the game: no new click.
- "In Panoramica" (once "Segui") in the guide of a piece stays: it puts the guide on Panoramica, "Lo voglio" puts the piece in the list.
- **The row on the descriptions can be taken away** (`settings.wishRow`), not the key. A piece of the list still says "in lista": that is news, the row is a reminder.

## What waits for the player (owner choice on the design proposals, 2026-12-29)

The design review proposed sixteen changes with pictures. Owner: the four about raids first in trial versions, then the others; the buttons that wear a piece and the zone of who is online only after a try in the game. Later the same day he let these two go on without it: see "Wearing a piece and the zone of who is online".

- **An event has one set of words** (`CalendarWords`): date, length, levels, who is missing, the answer. A page asks for them and never writes its own. An hour alone is always two digits; a date is never without its month.
- **The question before the data.** The page of an event says who is missing, then asks for the answer. One click answers with the role in play; another role or another answer replaces it at once, without a second confirmation. What cannot be chosen is off and a line says why.
- **Free seats have a place each** (page of an event, Obiettivi): an empty square says more than "7/10". Over three free seats of a role the page of the event counts them on one line.
- **On top of Panoramica only what the player can close** (`HomeWaiting`): at most one event, the next within 14 days that no character of the player answered, so that who comes with another character is not asked; the pieces in the bags that Equipaggiamento would put on (`OwnedGear.toWear`, the same solution, so the numbers agree); a newer version, without a button because the app installs it. The line of the pieces goes away once looked at (`settings.shownPieces`) and only another piece brings it back. Pieces in the bank are not asked for: they are not at hand.
- **One gold button**: on Panoramica the answer to the event, on the page of an event "Ci sono". The buttons of the cards are plain.
- **Calendario opens on the agenda** and then as it was last looked at (`settings.calendarMode`, for the account). The events of the game are beside the month alone, so their switch is there only.
- A narrow day of the month has the hour alone: half a title said nothing.
- The rehearsals have Panoramica too. The invented guild has its own orders and followed guides: `Guides.of` keeps one list for each core, so that "In Panoramica" in a rehearsal does not touch the real one.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## The rest of the design proposals (owner choice, 2026-12-29)

Second group of the proposals above, from 6 to 16 without 5 and 12, which have a section of their own below.

- **A button that is off has one look**, whatever its kind: `Theme.styleButton` paints by kind and by state, and paints again when the state changes, so the order of the calls no longer matters. `Theme.allow` gives the reason, one sentence that says what is missing. No page dims a button by hand. Arrows of a list that ends and answers already explained by a line beside them have no reason of their own.
- **One gold button in Cerca compagni**: the search with something the player needs, a dungeon before the rest, among those they can join. Once answered no other takes the gold: the main thing is done. With nothing to join the gold is on "Crea un gruppo".
- The places of a group are no longer drawn on the board: "Manca: Tank, 2 Danni" already said it in words, and the squares are on the page of the search. The room goes to what the player finds there.
- The small notice of a group has the answer beside the title, so the line under it is short: name and level, or the hour of a group that leaves later before the name. Who wants to join has role and dungeon on the whole line below.
- To write to somebody is "Scrivi" everywhere.
- **The chapters of a class guide are tabs in one row**, never two: the names with their signs, the names alone when they do not fit, then a smaller font in the narrow window. A new chapter needs a name of one word. The class quests keep the list on the left: those are things to do, each with its state, not chapters.
- **The options of the notices say the effect**, not the name of a mode, and a line under the title says what "Consigliato" does. Twelve kinds in three groups; the saved values are the same as before.
- **"Gestisci la gara" holds what only an organizer does**, always in the same order and with the deletion last, in the menu of the game. What a member does (enter, leave, record, close) is a button, each on its line. An entry acts on the race for which the menu was opened, also when the page has moved to another one meanwhile. To leave a race is red only at the step that cannot be undone.
- **A race leaves the board when it is closed, not when its time is over**: whoever took part waits for the points. In progress first, then the ones the player has to close, the ones to come, the ones that somebody else closes. With nobody enrolled it leaves at the end.
- **A wrong line is named and selected** ("Inserisci punti" of a tournament): its number, what is wrong, and that no point has changed. The box has no colours of its own, the selection of the client does it.
- **One list to order from.** "Nuovo ordine" and "Cambia" open the tab "Cosa si può ordinare", which had a twin with another title and another button. An order that waits for its new recipe (`changing`) is forgotten as soon as the player goes elsewhere.
- **"Aiuto" is "Compagni"**: in a menu "Aiuto" reads as the manual of the addon. Supersedes the name chosen in the redesign.
- **"Segui" is "In Panoramica"**: "Segui", "Seguimi", "Guidami" and "Portami qui" looked alike and this one only puts a guide on Panoramica. A ring becomes a check, the words stay the same: the state is the sign, not another verb. In Percorso and "Lo voglio" to follow a piece is still "seguire", because there it does give the way.
- **A competition is always "gara"** on screen and in the message of the app on Discord. Code, records and older release notes keep "competition".
- **The role of the player first** on the page of a boss: what the character can do (`Groups:myRoles`) on a panel with the color of the role, the others below in a quieter text. With a character that can do all, or none known, the three are alike.
- **One number for a gain**: the percentage, with the points beside it where there is room and alone only when there is no percentage (`ComparisonPresentation.brief` and `worth`). Gold is an estimate, green is sure.
- **Dates, roles and big numbers have one form**: "sabato 23 gennaio, 21:02"; Tank, Healer and DPS, also in the prose of the guides, with or without QuestIT (owner, 2027-01-01: they are the standard names in the game, for Italians too; the plural does not change; "danni" stays where it is damage); the dot of the thousands (`addon.grouped`).
- **A name gets smaller before it is cut** (`Theme.fitText`), one style at a time and only when it does not fit. What is cut all the same is whole under the pointer. Diagnostics and the announcement rows were left as they are.
- **No empty scroll bar**: the bar is there only when the page is longer than its window (`Theme.styleScrollBar`, for every page).
- The experience written on top of Missioni is the one of every finished quest, in any zone: before, it was of the zone shown and read as if it were all.

## Wearing a piece and the zone of who is online (owner, 2026-12-29)

Proposals 5 and 12. The owner first wanted them after a try in the game, then told us to go on, choose what seems right, look online and publish a trial that he checks himself. Other addons already use both calls on Forever (REFERENCES.md). If the game refuses one, the page stays in order.

- **What the character has needs no guide** (owner, 2026-12-30: "Non serve una guida per prenderlo dalla banca"). A piece in the bank says "Ce l'hai già: è nella tua banca", without effort and without a button, and still counts as a choice. "Banca osservata" is gone; the lists say "In banca", with the last visit where it matters.
- **"In borsa" says the same as Panoramica** (`OwnedGear.toWear`): the pieces of the best owned set that are in the bags, never those in the bank. One list feeds the line of Panoramica, the tags, the count and the button, so the numbers agree. A slot counts once: with something to put on it is no longer among those to improve.
- **What is at hand comes first** in its slot, also when a piece still to get is worth more: it costs nothing. The page opens on one of these slots.
- **One click, one piece.** No "wear all": a piece may bind, and the game asks for each. Viperium never puts anything on without a click.
- **Two weapons** better only together say so on both, with the gain of the pair. With one of the two in the bank neither is offered.
- **Nothing is asked in a fight**: there the game would pick the piece up instead of putting it on. The button is off and says why.
- **The button never claims a success.** Once pressed it waits for the worn piece to change. After 3 seconds it says what to do and can be pressed again, this time with the ID of the item in place of its link. When the piece is on, the next one opens.
- **While the game is read again the former rows stay**, or the other tags would go off for a moment at every piece.
- **The zone comes from the guild list of the game**, so everybody online has one, not only who shares their quests: `ClubMemberInfo.zone`, else the sixth value of `GetGuildRosterInfo`. The zone that the addon of a member sends with its quests is used only when the game gives none. Who is in the list has not changed: a member sees those with Viperium, the administrator everybody. "Vicino a me" compares the two zones as the game writes them.
- **The list is asked for again every 30 seconds, only while Membri is open** (`Core:askRoster`): the game ignores who asks more than once in ten. A member who moves is not a changed roster: only the zones are taken, nothing else is worked out again.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Clicks on the pictures of the items (owner, 2026-12-30)

- Owner: Shift+click links an item in the chat and Ctrl+click shows it worn, on every picture of an item, as in the game. The link goes only in a chat line that is already open: with none open nothing happens.
- **One place knows the clicks** (`Widgets.itemClick`): `Widgets.itemIcon` gives them to a picture together with its tooltip. The game is asked for the action (`CHATLINK`, `DRESSUP`), not for the key, so who changed the keys finds their own.
- **A page sets its click with `Widgets.setItemClick`**, never with `SetScript("OnClick")` on a picture, which would take the clicks of the game away. A picture without a click of its own passes it to the button it stands on, so a row answers everywhere in the same way.
- **The dressing room comes in front of our window** until it is closed: the window covers the middle of the screen and the panel would open under it. In a fight a panel of the game does not open from an addon, and a line in the chat says to wait.
- The rule `item` of `tests/preview_lint.lua` tries every picture of every previewed page and floating window.
- The picture in the notice of an order and the one of a class quest are not items to click: they stand for the notice and for the quest.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Painted maps for Blackmaw Hold (owner report, 2026-12-30)

- Owner: the maps of Blackmaw Hold are hard to understand. As roads of one grey (`DungeonPlans.drawing`) they did not say what is high, what is water, where a bridge passes over a wood, nor how the six floors lie over one another.
- `DungeonPlans.painted` puts tokens and ways on a painting in the pixels of the floor. The seven maps, first modelled by us, are paintings since the same day: see "Painted maps".
- The seventh map, "Insieme", is a cut from the side: a scheme, not a measure. `overview` in the data shows it over the ways to choose from.
- A painted map has no lit room: a green ring marks where the way starts. The dots lie on a dark road and names on a dark plate, since the ground under them has any color.
- **North at the top** (owner, 2026-12-30: "orientare le mappe come si vedono sulla minimappa"). The drawn maps have it on the left for three floors of the hold and at the bottom for the last one; ours are turned, by the `frame` that Forever Dungeon Routes gives for each picture. The turned maps agree with the written guides: Unbound Spirit to the south-east, the hole south of the Behemoth. The cut from the side stays.
- All the other maps were compared with the places of the bosses in the coordinates of the game. Turned: both of Alcaz Prison by a quarter, the last of Hyjal Summit (Dreambound Pinnacle) by half. The flooded halls of The Drowned City, with one boss and so nothing to compare, by 52 degrees, from the `frame` of the picture. The hall of Sunken Temple was drawn as one sees it coming in, from the north: turned by half on 2026-12-31, when the owner asked again for north at the top in every map. The numbers of the corridors and the texts of the steps stay: they speak of what one sees while walking.
- The upper log of the first floor is drawn broken and off the way: the drawn maps show it so, while the plan before joined it to the corridor.
- Landing of the jump: in the water of the Behemoth's floor, from one source that says "subterranean water" and one that says "at the Behemoth". Which pool is our reading.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Forever 1.60.2 (2026-12-30)

- 1.60.2 is on the test realm with Interface 16002 ([API changes](https://warcraft.wiki.gg/wiki/Patch_1.60.2/API_changes)). Both TOC files declare `16001, 16002`: the client takes a list with commas since 10.2.7 ([TOC format](https://warcraft.wiki.gg/wiki/TOC_format)), and one that does not find its number turns the addon off as out of date.
- **What was verified on a build is good for the later versions of the game** (`addon.buildAtLeast`), not only for the later builds of the same version: each patch would have switched off the talents and forms in the scores without a word. The changes of a patch are looked at in the regular review of the game.
- **NOT RUN** on the test realm.

## Silence of bosses and battlegrounds (2026-12-30)

- While `C_ChatInfo.InChatMessagingLockdown()` is true the client refuses addon messages (code 11, `AddOnMessageLockdown`) and delivers none. `Core:tick` then sends nothing at all (`Silence`, in `ReplyTurns.lua`), so no queue spends its attempts; a code 11 that comes anyway counts as a throttle.
- **Who logged in meanwhile** asked in vain, and asks only once: when the silence ends, the client answers them as if it had just heard the question, up to five seconds later so that a whole raid does not speak at once. Someone who logged in a few seconds before the pull may still have to open the page.
- **Who was in the fight** asks the guild again as at login, once for each visit and only out of the instance, 5 to 60 seconds later. Never after each boss: twenty clients would ask together.
- **NOT RUN** on Forever.

## Files that the client does not see (2026-12-30 and 2026-12-31)

- A client that lists the files only when it opens runs, at a `/reload` after an update, the new text of the old files without the files that are new: from 3.23.1 to 3.65.0 those are 253 of `Viperium/`, and what remained was a Lua error and no window. The wiki says that since patch 9.0.1 `/reload` reads new files too ("Updates while playing"); nobody has verified it on Forever.
- **The files count themselves.** In a package the first file of each addon says how many others there are and each of them takes itself off `addon.files` (`counted`, in `scripts/package.py`). `Main.lua` starts nothing while one is left (`addon.complete`, in `Base.lua`): one line in the chat and no saved data are touched. It holds for every file, those of ViperiumDB included, whatever the reason. The files of the repository are not counted.
- Before, a list of names written by hand said what the start needed. It did not know the files that came after it: from the trials 3.87-3.115 to 3.116 the addon would have opened, never been ready and said nothing.
- A start that fails for another reason still reports its error, says so in the chat and stays off.
- **NOT RUN** on Forever.

## Panoramica never bare (owner, 2026-12-30)

- Owner: the old Panoramica was too full, but it was right that it proposed something; the new one looked empty. With no event of the guild it should show items of interest, such as a piece rather easy to get or a new bag from a quest.
- **"Alla tua portata"** (`HomeFinds`) compares nothing. It takes the pieces that Equipaggiamento kept (`UpgradeView.savedChoices`) and, also before that page was ever opened, the rewards and the loot that the advice has measured. Bags and useful items are those of Scoperte for this level.
- **What is left out**: what is owned, a quest already handed in, what takes days (`long`: Raids, reputations, honor) and a gain under 1% of the worn score.
- **In turn**: what one gets alone, a bag or a useful item, a dungeon, what somebody of the guild makes. One piece for each slot, one bag at a time, another place before the same one. The guild comes last because the addon is not for being carried.
- **Three cards, six while the guild has neither events nor groups** (two and four in the narrow window). Useful items are no longer in "Da scoprire".
- The choice is kept until something it comes from changes (`HomeFinds.current`): an open page that stands still costs nothing.
- **"Sto leggendo…" only while a reading can still bring a guide** (`Guides:waiting`). A list the player emptied is an answer, not a wait: before, each new reading of the quests wrote it again.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Panoramica for who begins (owner, 2027-01-01)

- Owner: approved from pictures, with the other three proposals to make the addon simpler. What the page of a new character said first was "Sali al livello 52" to a level 24, and "Non stai seguendo nessuna guida".
- **"Primi passi" on top** (`HomeData.steps`): the readings still to make with the words they already had at the bottom, the guides to follow and the invite to Discord. They are shown only to a character that opens the page without its bank ever read; nobody who uses the addon sees them come back. One word for each character in `settings.firstSteps` ("shown", "linked", "over"), never sent.
- **When they end** they end for good: with the last entry or with "Nascondi". What is missing later stays at the bottom. They do not end while the guides or the professions are still read, because one more entry may come.
- **Opening the invite is enough**: whether somebody joined is known only with the app, and who has no app would keep the line forever.
- **The level of the keys is the same for the first card** (`Guides.accessLevel`, 50; since later the same day 56, `BisRoad.level`): below it the best pieces before the raids are not what to do now. The zone is the first of the advice, which is already there: nothing more is worked out. No zone, or no level, no card.
- **Different from the pictures**: the two steps done in the addon have a button, and every step is 34 high instead of 28 to hold it; the card has the levels of the zone before the quests ("Livelli 15–27 · circa 15 missioni adatte"), the words of "Da scoprire"; its picture is the map of the zone. Without a card and without guides there is no title, because the invitation has its own.
- **"12 pezzi su 17"** only where pieces are counted: the Tarnished Undermine Reals keep "3 su 10".
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## New pictures (owner, 2026-12-30)

- Owner: the pictures are "still a bit ugly" and all of them should be put right for the next version; on whether to leave out maps and icons, "improve them all".
- *(Superseded on the same day, "Painted pictures"; the scripts of the scenes were removed on 2026-12-31, and stay in the history until 3.117.0.)* **Modelled, no longer drawn.** The 74 wide pictures were scenes modelled and lit in Blender, as the owner had liked in the app. Same subjects, same file names, the subject still at two thirds of the width and the left side quiet, for the titles.
- **1024 x 256** in place of 1024 x 128, still shown 6 to 1: the texture was drawn at half its height, and looked soft on a card.
- **Icons**: the same shapes, gold, emerald and meanings. `scripts/pictures/relief.py` gives each a bevel lit from the upper left; the cells are twice as large. The sign of the guidance has the same relief.
- **Maps of Blackmaw Hold**: the same outlines, places and ways, north at the top, now modelled with heights, water, trees and light. The texture holds 2048 pixels a side and is still counted on 1024, so the data did not change.
- **Maps of the other dungeons, drawings of the encounters, Seguimi**: still drawn from the data, until each has its painting ("Painted maps"). `GuideFloor.tga` is now only the relief of flagstones and rock, black with its darkness as opacity. It lies over the ground and the roads, and `Diagram:under` draws the colors as much lighter as it darkens them. Roads have a shadow outside and a lighter middle.
- **Text over a picture**: where a card is darkened as a whole (`dim` in `Art.banner`), the shade from the bottom now covers 72% of its height in place of 45%, because the new pictures are brighter (lava of Blackrock Depths). Headers with text only at the left keep the lower one.
- **No new file**, so `/reload` is enough after the update, and still uncompressed TGA: the apps installed until now refuse any other kind of picture. The package to download goes from 14 to 26 MB, the folder of the addon from 45 to 89 MB; the textures keep fewer shades, with a grain only where a picture is smooth (`finish.settle`).
- Offline previews only: **NOT RUN** on Forever.

## Painted pictures (owner, 2026-12-30)

- Owner, on the modelled scenes: "a bit fake and not very professional", and "I have ChatGPT". The owner has them painted there; we write the descriptions, cut the paintings and check them one by one. The 74 wide pictures came in ten groups on the same day: all are painted now. `scripts/pictures/painted.py` lists the painted ones, `scripts/crop_paintings.py` makes their textures.
- **Close to the game** (owner): the descriptions name the real places, people and creatures, so that a player knows the place at a glance. They stay new illustrations: the painter is given no picture of the game and is told not to make one again, with no logo and no writing.
- **Of a painting only half the height stays** (3 to 1 painted, 6 to 1 shown): what matters stands in the band of the middle, at two thirds of the width, with the left third quiet for the titles. `painted.py` moves the band up or down where a head or a point would be lost.
- **The sign of the Horde only where the Horde is.** The painter puts it on any red banner; the orcs of Blackrock Spire fight the Horde ([Warcraft Wiki](https://warcraft.wiki.gg/wiki/Blackrock_Clan)), and there it was painted over. The same for the Gordok ogres of Dire Maul North, the Dragonmaw orcs of the Wetlands and the cult hidden under Orgrimmar in Ragefire Chasm. And for the ships of the goblin ports, which take no side: Booty Bay and Ratchet.
- **A small figure that came out wrong is taken away** when the subject is good, instead of asking for the whole painting again: over the altar of Wailing Caverns the sleeping elf was a shapeless animal, and only the green light is left.
- *(Superseded on 2026-12-31, "Tidier guides, all of them": the upper buttons are gone.)* **Buttons over a picture stand on its quiet side**: in the page of a dungeon the upper ones are at the left, over the name (`View:placeUpper`), and go to the right only where the name rises under them.
- The paintings themselves (2 MB each) are kept by the owner, outside the repository.
- **They are `.blp`, the format of the client itself** (`scripts/blp.py`): less than a quarter of the weight of a `.tga` (13 MB instead of 58 for all 74) and the same look, with smaller copies inside that keep them clean in the thumbnails (`TRILINEAR`). Signs and patterns stay `.tga`: they need an exact opacity, which this format has not. `Art.painting` names the first, `Art.addonFile` the second.
- **The app comes first.** Every desktop app up to 0.3.8 refuses a package with a `.blp` in it. The app that accepts them (0.3.9) is in the Store since 2026-12-30, 18:10; a stable version with them waits some days more, until the members have it.
- Offline previews only: **NOT RUN** on Forever.

## Painted maps (owner, 2026-12-30)

*Superseded on 2026-12-31 for every place with a map in the client: see "The client's own maps behind the guides".*

- Owner: improve all the pictures, icons and maps too. The maps of the guides are painted like the wide pictures: we give the painter the plan in flat colors, and it keeps walls, doors and roads where they are.
- **The painting is only the ground.** Tokens, names, roads and the way to walk are still drawn by the addon over it, in the coordinates of the plan: a boss is moved, or a way corrected, without a new painting. On a painting the way has a dark road under its dots, or it would be lost among the details, and a ring marks where it starts.
- **The plan stays in the data**: it is what the painting was made from, what the tests check, and what a drawing shows when it has no painting.
- `scripts/pictures/painted_maps.py` says which painting is for which drawing and where the drawing lies on it; `scripts/cut_maps.py` makes the textures and writes `ViperiumDB/GuideMapPictures.lua`. The guide and Seguimi show the same texture, each its own part.
- What a guide says of a painting but only we know (the jump and the waterfall in the cut of Blackmaw Hold) is in `SIGNS`: the script draws it on the texture.
- The drawings of the encounters stand on five painted floors (stone, temple, water, cave, lava): dark and quiet, because the signs lie over them. A plan that has no painting keeps the drawn ground and its relief.
- North is up and the shapes are those of the plans. What the painter adds outside the walls (rocks, roots, water) is decoration.
- Offline previews only: **NOT RUN** on Forever.

## The client's own maps behind the guides (owner, 2026-12-31)

- Owner: the paintings "seem too different from the real maps". Of two ways tried on Blackrock Depths and Zul'Farrak, the client's map behind our signs or a painting made from it, the owner chose the first. It takes the place of the paintings, and of our flat plan where the client has the map.
- **No picture in the addon.** `drawing.chart` holds the numbers of the client's twelve files and the part to show, `MapArt.drawPart` draws them. *(Until 2027-01-01 the files were asked to `C_Map` by uiMapID: two screenshots of the owner in Dire Maul show our plan, so Forever has no answer there. Forever Dungeon Routes says the same, that the game has no dungeon maps of its own, and uses the files.)* `scripts/generate_guide_charts.py` writes `ViperiumDB/GuideCharts.lua`.
- **Signs and ways stay ours**, where they were: the plans were measured in the pixels of these maps (1002 by 668). Every drawing was compared with every floor of its dungeon, and the roads fall on the light ground of one floor alone.
- The upper floor of Blackrock Spire has files but no map of its own: its twelve numbers are in the table.
- A little darker than in the client (`chartShade`), because names and signs lie over it.
- **Clients in Italian, Russian and Spanish (Mexico) lack those files** and would draw them bright green, by the notes of Forever Dungeon Routes: there `MapArt.chart` never asks for them. The plans stay in the data.
- **The eleven new places have no map, but the client has the rooms of its minimap**, each a picture by its number. `drawing.chart.rooms` lists them (`ViperiumDB/GuideRooms.lua`, written by `scripts/generate_guide_rooms.py`): file, place in the pixels of our drawing, corners and layer. `MapArt.drawRooms` lays them whole on a dark ground and the frame clips them. The table is text, read when a guide opens.
- Floors that we draw with the north at the top while the reference has them turned use its rows laid north up (Alcaz, Dalaran, the pool of The Drowned City) or its rows turned by quarters (Blackmaw Hold). On every floor each place that we name stands on a room: a test holds it.
- **Without rooms**, by the reference: Hyjal Summit 2, 4 and 5 and the sewers of Dalaran. Left out by us: the bridge and the hut in Blackmaw Hold, because the hut has no picture and the boss would stand on nothing.
- **The three languages without the files of the maps** get the rooms of the classic places (`GuideRoomsClassic.lua`, which the other clients leave at its first lines), and the plan where a named place would stand on no room.
- `SetTexture` answers false for a file that is not there: with none of the files the drawing goes back to ours for the session.
- **Shadowfang Keep** was drawn in yards, with two floors of the client on one drawing. Now every page is one floor: courtyard and hall of Springvale (310), kitchens and dining hall (311), walls (316), Fenrus (313), top (315). `yards` in `GuideCharts.lua` says where each map starts and its pixels for a yard, found by laying the ways on the light ground: the same shift of 8 and 4 yards on the first three. The way to Razorclaw stays whole on the courtyard and ends on the roof of the kitchens, because a step has one map and the client names no room there; the next page starts from the kitchens.
- Still with a plan: the upper floors of Sunken Temple, for which the client has one map only.
- **NOT RUN** on Forever: seen only offline, with the client's tiles that another addon carries, never copied here.

## Green pictures after 3.88.0 (owner, 2026-12-30)

- Owner: many green screens after the update to 3.88.0, with the game not yet opened again. Green is what the client shows for a picture it does not find.
- **Why, by our reading**: the app replaces the folder also while the game runs. The 74 pictures changed name there (from `.tga` to `.blp`), so the old version, still running, asked for files that were gone. It ends when the game is opened again.
- The published package was read again: 78 pictures, all whole, with the header, the sizes and the smaller copies that the BLP files of three addons for Forever have (Dungeon Maps Forever 1.2.2, OneForAll 6.21.0, World of Tools 1.3.9).
- The one difference left was the path: those addons write it without the ending, and now `Art.painting` does too.
- **NOT RUN** on Forever: whether the pictures are right after opening the game again is still to be seen.

## Painted icons and scenes of the app (owner, 2026-12-30)

- The 25 icons in gold and emerald of the addon and the 13 of the app are paintings of the same shapes, with the same meaning: the painter was given our drawings on white sheets, four or six at a time. `scripts/pictures/painted_icons.py` says which icon is where, `scripts/cut_icons.py` cuts them off the white and makes both sets, so the addon and the app always have the same.
- They are a little lighter than the paint (`LIGHTER`), which was too deep for a button of 26 pixels on a dark window.
- Below 18 pixels the plain white sign stays: a painting blurs there. The emblem, the signs and the tokens of the maps are tinted in game and stay drawn.
- A new icon is drawn first in `scripts/generate_interface_icons.py`, for the white sign and as the model for the painter.
- The four scenes of the app (camp, portal, trophy and the wide portal of the first start) are paintings too: `scripts/cut_scenes.py` cuts them. The banners in them are plain cloth: a painter does not write the emblem right.

## Portami qui on every quest (owner, 2026-12-30)

- Owner, on Blackmaw Magic to hand in: "Portami qui" should be there too, with a sign when the position is inside the dungeon.
- **Why it was missing**: the page showed it for a quest of the journal only when the client had `QuestMapFrame_OpenToQuestDetails`. The screenshot shows neither that button nor "Apri nel diario", so we deduce that the client of the owner lacks it. Now that function decides only "Apri nel diario".
- **The rule of "Where a quest leads" stays**: a finished quest leads to who takes it back, also when that is far from its dungeon. Blackmaw Magic leads to Mulgore, not to Blackmaw Hold.
- **Inside**: `Navigation.questPlace` says it (`inside`), so every map button of a quest leads to the entrance the same way, with its stops. The data give the entrance as the point of what is inside. Where the dungeon is not known the point of the entrance stays and the sign too.
- The client's own mark still wins, except when all the places of that stage are inside: there it could only be the entrance again.
- The button is never "Già tracciata" on this page: the client follows a quest by itself, and who closed the arrow must be able to have it back.
- **Cerca aiuto in gilda** is not offered for a quest that is only to be handed in.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Quests handed in leave at once (owner, 2026-12-30)

- The owner saw a quest already handed in still "Da consegnare". A scan of the advice runs 2.5 ms at a time and is published at its end, after the loot of the dungeons; if the equipment changes meanwhile it is thrown away. Until then the old list stayed.
- `QUEST_TURNED_IN` and `QUEST_LOG_UPDATE` now take the quests that left the journal out of the advice on screen, without a scan. A scan that had already read one drops it when it publishes. The scan itself is not faster, and nothing more runs per frame.

## What a piece asks for (owner, 2026-12-30)

- Owner: check in depth the road to the pre-raid and the BIS; a piece that is sold may ask for a reputation too, and then its farming belongs in the guide.
- **A price is not only money.** `PieceCostData` says what a piece asks for besides it: the chain of Mokvar, the Tarnished Undermine Real, the things a quest wants. `PieceCosts` reads how far the character is. The same answer feeds the guide of the piece, the road and the effort of Equipaggiamento, so the three cannot disagree.
- **One row for one errand**: the pieces of the chain share a row of "Intanto", those paid in Real another one. The pieces of the first set to hand in are steps of the road in their dungeon.
- **Profession-only pieces**: who lacks the profession gets the second choice of `PreRaidData.makers`. While the professions of a member are not known, the first choice stays.
- **Random world drops** are "Lungo": no road leads to them.
- The layout of the page is unchanged: the owner chooses the new one from pictures.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Percorso BIS (owner, 2026-12-31)

- **From level 56 only** (owner, 2027-01-01): at level 10 the page spoke of dungeons of level 55. `BisRoad.open` is the one rule, and `addon.pageAvailable` asks it, so menu, search, links and Novità follow; an unknown level counts as too low. Our reading of the same words: also the first card of Panoramica, "Hai i pezzi" before a raid, the guide of a raid of the guild (it opens that page) and the line of the tooltip. In the wheel the places never move: its own is dimmed and says «dal livello 56» (empty, the owner took it for a fault, 2027-01-02); nothing lights up there, and letting the stick go opens nothing. The signs "BIS" on the choices of Equipaggiamento and the rehearsals of Diagnostica stay.
- Owner: the road was "very hidden and not clear". The layout was approved from pictures ("Sì, sviluppala"): an entry of the menu, the first card of Panoramica, the tabs Cosa fare, Cosa mi manca, I miei «Lo voglio». Obiettivi becomes Raid di gilda.
- **The goal**: a saved choice stays. Who never chose sees the own pieces when some are followed, else the pre-raid list.
- **Personalizzato counts** the followed pieces found since the list was last empty, because a piece found leaves the list.
- **The twelve places** on top of the old page are gone: the list says what is followed, and its limit stays.
- **Panoramica**: with four guides they take two rows beside the road, so no place stays empty; in a narrow window they go under it. The card comes from a reading in slices and never slows the opening.
- **Adesso** below the level of the first dungeon is called "Il primo posto" and says from which level it begins.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Soft reserve and hard reserve (owner, 2026-12-31)

- Owner: the number of soft reserves is configurable and starts from the raid; the hard reserves are chosen by who organizes, if any. The guild does not raid yet: the clearest designs found online are the model. The rest was agreed with the review thread.
- **Words**: "Riserva" is already the answer of the bench. Here one says "Prenota", "Prenotato da", "Soft reserve", "Hard reserve".
- **The raid is chosen, never guessed** from the title: a wrong list of loot would be worse than none.
- **The count follows the raid** until it is touched, and going back to the advised number follows it again. Where the count drops, the first pieces chosen stay valid; the others are kept and marked.
- **A piece the guild takes later** stays written but does not count: the player reads it and chooses another. After the closing nobody loses a piece.
- **Closing**: a clock on every client (15 minutes before) needs nobody online. By hand, who organizes sends the final list with the closing, so a choice that crossed it on its way does not split the guild. A raid moved closer never makes void what was chosen before.
- **After the closing** who organizes changes the choices of others, never his own.
- **Hidden until the closing** hides names and pieces from the pages and the items. The data are on every client all the same: it is courtesy, not a secret. Who organizes sees the pieces of a member while choosing for them.
- **Left for later**: rolls, the register of the evening, who is outside the guild (`!sr`, softres.it).
- Simulated tests and offline previews only: **NOT RUN** on Forever.

### What can be reserved (owner, 2026-12-31)

- Owner: equipment, recipes and single quest items can be reserved; mounts, toys and collections cannot. Class books and the Onyxia Hide Backpack can. It must be easy for him to go back to how it was.
- `Reserves.bookable` lets in the equipment of the catalogue, the recipes of `RecipeItems` and a short list by ID (set pieces to hand in, class books, quest items, the backpack). The game gives tokens, mounts and shards the same type, so what is unknown stays out. A test names what is out in the three raids.
- The rule is only for soft reserves: a mount can still be a hard reserve.
- The switch travels as the invites of the guild do (record `K`, channel `R`): only the administrator sends it, and it reaches a member when both are online. Until then a client uses the rule above. Versions before this one ignore it and show every piece.
- A piece chosen before and no longer allowed stays written, does not count and says so; the next choice drops it. With the switch on it counts again. This holds for closed lists too, and the page of the switch says so.
- Who was offline when the switch changed reads the old rule until they meet the administrator: when the addon hands out the loot, the client of the master looter must decide.

### Pieces handed in, and other builds (owner, 2026-12-31)

- Owner: three healer-looking pieces were shown to a Bear as "3 pezzi per te". They were the pieces of the first set to hand in. A piece that is only handed in is named after the one it becomes, for every class and build.
- Owner: a selector at the top to see the road of another build. Our reading: it is a way to look at this page, so it is not saved and the build in play stays the one of the rest of the addon.
- Owner: a click on a card opens a detail "not so short, but well explained". Every card of a place and every errand has one; a single piece outside the dungeons opens its own guide, which already explains it. The rows of Poi therefore no longer open the dungeon at once: its preparation is a button of the steps.

### Order of the steps (owner, 2026-12-31)

- Owner: the first step could not be finished at his level (56) and the second could. First the steps he can do at once, from the simplest, then a step to reach the level the next one asks for, then that one. For every class and build.
- Our reading: a step is ready when all its pieces can be had, so what is handed in waits for the level of the chain (58) and a quest for its own. The level to wear a piece does not count: it can be taken before.
- Simplest: no raid, then the effort the addon already shows (Breve, Lungo), then nothing to unlock or to carry, then the lowest level, then more pieces. This replaces the earlier order by number of pieces. A place still comes before the one it opens.

### "Lo voglio" is hidden (owner, 2026-12-31)

- Owner: it is not as useful as he thought. First "remove it completely", then "do not delete it, just hide it for now", with no reference left in the addon.
- `Wishes.enabled = false` hides it all: tab, goal **Personalizzato**, buttons, tooltip lines, dressing room, key, options, rehearsals, and the sharing with the guild, sent and heard. The saved lists stay in the settings untouched: a piece found meanwhile does not leave them.
- The words of the old releases in Novità no longer name it.
- To bring it back: `Wishes.enabled = true` in `Wishes.lua`, and in `Bindings.xml` the binding `VIPERIUM_WISH` (category `ADDONS`) that calls `ViperiumWish()`.
- The reserves of a Raid share the hook of the tooltips and go on as before. An older version still sends its list: the prefix is not registered, so nothing arrives.

### Before the raid (owner, 2027-01-01)

- Owner: chose all eight proposals to make the addon simpler, this one among the first two. Four rows under the answer to a raid still to come, for who may come and has not said no.
- **Two differences from the picture he chose.** "Pezzi pre-raid" and "Strategie" have a sign of their own and not a circle to tick: they are not tasks, and the owner wants no thresholds and no "ready" on raids. The line on Panoramica is there only while no soft reserve is chosen: who took one of two did it on purpose.
- **One gold button**: "Ci sono" until the answer, then "Scegli". Who sits on the bench may reserve, so for them too the gold goes to "Scegli".
- **A raid without its raid chosen** has only the pre-raid pieces: the raid is never guessed from the title.
- The count of the pieces is the one of Percorso BIS, read in slices; Panoramica never asks for it on behalf of this line.
- "Ne hai scelte" leaves the notes on the left while the rows are there, and comes back when the raid has begun.

### Handing out the loot (owner, 2026-12-31)

- Owner: with reserves Master Loot is required; the window opens for everybody with the body of the boss; a roll with time, based only on `/roll`; Need, Greed and Pass with the names of the client; a die with a hundred faces that stops on the number; a record. The pictures he approved are the model of the windows.
- **One client decides.** The one of the master looter, as the game says it: it lists the pieces, counts the rolls and writes the record. Messages that decide something are accepted only from that member; everybody else can only ask, say to be there and say what a roll is for.
- **Who opens the body** may be any member (owner): the client of who opened it sends the item numbers (`L`), and the master looter's client lists them only within minutes of a boss, only when they belong to a boss of the raid it is in. The piece still leaves the body from the master looter alone.
- **Seconds of a roll**: 10, or 15, 20, 30 as the master looter chooses; the message of the start carries them, so no rule of the event changes. With somebody without the addon never less than 15.
- **The evenings gone by** (`LootLog.lua`): the owner wants the hand-over registered "for the log", and a new evening erased the one before. Our choice: the last twelve, on the clients that were there, never sent again; only what went to somebody or to the bank. They go away with the data of the guild.
- **Who has a hard reserve** is written before, as proposed to the owner with the rest: a row of its own (`N`), which older versions ignore, so they go on showing the reason. A reason chosen later takes the place of the name. It can be written also after the closing. With a second copy of the piece, or when that person is not there, the master looter chooses.
- **Words in the chat at a click.** In a raid the client may drop lines written without a press: who may roll and for how long is in the line of **Avvia tiro**, the winner in that of **Consegna**. The lines of the clock are only a help.
- **Which raid it is**: `DungeonLootModel.current` goes by the instance number, published but not checked in the game; if it were wrong, by the floor of Onyxia on the client's map or the English name of the instance.
- **The number is never ours.** The button sends `/roll`; the value comes from the line of the chat, on every client. The die starts only when the line has arrived and has no number of its own until then.
- **When numbers cannot be read** (the client may mark chat lines as secret), the presses still arrive and the master looter chooses by hand. The addon finds it out by itself at the first roll.
- **Patience needs a proof.** Somebody is waited for after the end only when they had pressed in time, their signals had stopped or the game says they are disconnected. Without one a late roll does not count, but the master looter can accept it.
- **No button to press by mistake.** One large button; what undoes a result is under **Altro** and asks again, with the safe answer as the large one (owner's comment).
- **Who has no addon** plays with a plain `/roll`, which counts as Need. The chat is written only when somebody in the group has not shown the addon.
- **A roll stops when a boss begins**: during a fight the client stops the messages of addons, so the piece waits.
- **Outsiders** have a row by name (`O`), written by who organizes, because their GUID is unknown before the raid. Versions before this one do not read it.
- The die is a film of 64 frames for the turns, moved along its way by the code; two films with different numbers in sight, so that a result is never on the die twice.

## Who sells it, and where the creature stands (owner, 2026-12-31)

- Owner: a guide that sends the player to a merchant gives the name and the coordinates. The addon only knew three merchants, all for Silken Thread; `SupplyMerchantsData` now has those of every supply and of the recipes on sale. The nearest of the zone the player is in, else the one with most supplies in the city of the hearthstone, else in Orgrimmar.
- Owner: he went to the point of a pattern dropped by Jadefire Trickster and found nobody, and asked for the area, as Wowhead shows it. A creature with more than one known place opens the window of `SourceMapView` with all of them (`ItemSources.show`), whose button leads to the game's map. The arrow goes to the most crowded point, which was the edge of the area before.
- Creatures inside a dungeon have no points: the guide of the dungeon is the way there.
- Times and places come from the published data: **NOT RUN** on Forever.

## Tidier class guides (owner request, 2026-12-31)

- Owner: the selectors of the class guides are too much on top of each other; a cleaner page, less information side by side. The order was reviewed with the thread that checks the design. Read as valid for every class, PvE, PvP and Missioni di classe.
- **One level of choice in sight.** Of the four rows (tabs of the shell, builds, chapters, choice inside a chapter) only the tabs of the shell and the chapters are rows. The build changes rarely and starts on the player's, so it is a menu; the choice inside a chapter changes one block, so it is at the right of the title of that block (`View:choiceTitle`), smaller than a chapter.
- **Chapters**: names of one word, no icons. Statistics and consumables are one, `gear`, the mistakes are in `overview`. This replaces the icons decided in "The rest of the design proposals"; one row, never two, still holds.
- **An ability is explained once.** Most of "Le abilità che contano" repeated the priorities: its label is now on the first row of the ability in the order, its text in the hint of the row, and the list keeps only the others. The rules have no icons, because they are those of the row over them.
- Simulated tests only: **NOT RUN** on Forever.

## Tidier guides, all of them (owner request, 2026-12-31)

- Owner: have the other guides checked too and put them in order like those of the classes. The points come from the thread that checks the design, one guide at a time.
- **The same rules on every guide**: one row of chapters under the picture, with names only (`PageParts.chapters`); a choice that changes the page is a menu in the picture, a choice that changes one block is at the right of its title; one gold button; each fact once; what is not needed now in one line that opens (`GuideBlocks:fold`); no text under a button, also in the smallest window. "In Panoramica" has its words and its sign but no box, at the end of the row of the chapters.
- **Page of a dungeon**: Missioni and Bottino were both a button and a section at the bottom; now they are chapters, with their numbers there and not under the name. The gold button is what the player does next: Cerca compagni from outside, Apri Seguimi inside. The picture is 108 high in place of 150, so the 27 bosses of Blackrock Depths fit in one screen.
- The list of the quests is the same widget as its page (`DungeonQuestsView` without a heading): a quest still opens on the page of its own, and the path leads back to the chapter.
- **Page of a boss**: the player's role is first, because most of what the others do is the same in every fight of that kind (907 sentences of 966). With phases, with more than four abilities or in a narrow window the abilities go under the page, over its whole width.
- **Professions**, all together through `ProfessionBoard.lua` and `View:layoutBoard`: only the current step is open, and the kind of step has no heading of its own because its title begins with it (Impara, Raccogli, Compra, Crea). A later step is one line that opens its materials. How a recipe is learned is a sentence, not a list of names and values: it is read once, in order.
- The bags are counted only in the materials (100/280); the step says what is in the bank and in the mail, which the count does not include. The two buttons Raccogli/Asta of each material are one word that a click changes: with four materials they were eight buttons.
- The merchant with zone and coordinates stays under the materials, not behind "Perché questa ricetta?": the owner asked to see it on the same day.
- **Class quests**: the step to do now was said three times (a card on top, the map, the list), so a player looked at one step and read another. Now a step and its map open together, one at a time, and the line that was clicked stays where it is on the screen. A quest asked for by another page opens on its own step.
- What it gives is a row of pictures: the words about each are in the tooltip, for items under those of the game (`itemNote`). The zones of a map are over it, not on it, where they would cover the marks. A quest opens with its open step on screen, one done line over it, when the lines before it would fill more than half of the page. This supersedes the buttons for the other steps in "Names and map" and the order of the page in "Guides of the class quests"; links, numbers and the three rows stay.
- **What to bring is a list, with where each thing is found under its name** (owner, 2027-01-02: it was not clear where the book of the Priest is taken). In the tooltip nobody found it. A quest that begins from a book of Dire Maul has the book as its first step, `ClassGuideContent.book`: a step without a quest, done when the item is owned or the next step has begun. The places are the same for the nine books of the seal and for Nostro's Compendium.
- **Game events**: the event is a choice of the whole page, so it is a menu in the picture, there only with two at once. The kind of a reward (pet, toy) is in its tooltip; "Da fare" is said by the page itself.
- **Special items**: 18 rewards do not need two rows of filters. The kinds are titles, in the order of their first reward, so what to get first stays on top.
- **Reputations** wait for a page of their own later (owner, the same day; done on 2027-01-01, "One road for a reputation"): only two defects were fixed. The next rewards can belong to two standings, and each row names its own.
- Simulated tests only: **NOT RUN** on Forever.

## Guides in the app for PC (owner request, 2026-12-30)

- Owner, from the members who test the app: the guides of dungeons, raids and classes inside the app too, for every class and not only the player's. Started after the guides of the addon had their new order, and it follows the same rules: one row of chapters, the choice of the page is a menu in the picture, the choice of a block is beside its title.
- **One source.** The texts stay in the addon; `scripts/generate_app_guides.lua` loads it outside the game and writes pages made of generic blocks. The app draws blocks, so a changed guide needs no change to the app, and `check.sh` says when the file is old.
- **They travel with the addon**, in a file of `ViperiumDB` that no TOC names: the app of the Store changes only when the owner submits it, the addon at every version. The guides of the installed addon win over those inside the app, so app and game say the same. The game does not load the file, so it costs only its size (about 300 KB compressed). The package with one folder does not have it: only apps before these pages use it.
- **No picture of the game**: icons, portraits and maps of the client cannot be distributed. The app has our signs, paintings and drawn maps. In a drawing a spell is a letter with its name underneath, because names over the tokens covered them.
- What depends on the player stays in the addon: loot for the character, state of the quests, Seguimi.
- Item names, which only the client gives to the addon, are in `catalogues/guide_item_names.tsv`.
- The pages were opened in Chromium with invented states; the program on Windows is built and started by the CI. Not tried by the owner yet.
- Owner, 2026-12-31: the pages are fine; he asked for our own versions of the pictures of the game. Original drawings of the same subject, never copies or tracings of the icons. So that they need no new submission, 0.3.12 already shows pictures that come with the guides, by the name of the ability, item or boss; there are none yet.
- Owner, 2026-12-31: one submission to the Store, when our pictures are ready too. The app names a picture by its file and the package of the addon carries its content (`scripts/cut_guide_pictures.py`), so the copy inside the app and the one of the addon show the same.
- Our pictures point the way the icon of the game does (owner, 2026-12-31); some thirty were mirrored or turned for it. One drawing may stand for several boss abilities or talents, and those follow no single icon. The icons of the game were only looked at beside ours and are not in the repository.

## Statistics that exist but that few items have (owner's question, 2026-12-31)

- Owner: he read "Expertise" and did not remember it in the game. **It is in Forever**: Blizzard announced it at BlizzCon in place of weapon skill ([method.gg](https://www.method.gg/wow-forever/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more)), the client converts 10 rating to 1% and 72 items have it (WoWSims Forever, read on 2026-12-31). The weights and the caps of Equipaggiamento stay.
- The guides showed it first for several builds, because the list says what a point is worth. Of 7,901 items, expertise is on 72, block rating on 28, parry on 23 and haste on 12: these now come last, under "Su pochi oggetti", and the scale of the list and of the weapon damage is that of the best statistic that can be looked for (`ClassGuide.stats`).
- Parry cap of a raid boss: kept at 14% (WoWSims Forever, Icy Veins of 2026-12-20). [MaxDPS](https://maxdps.com/forever/stat-caps) says 16.5%: **not verified** in game.

## Check of what came after 3.65.0 (owner request, 2026-12-31)

- Read: 219 commits, 3.65.0 to 3.117.0. Tried outside the game: the saved data of 3.86.0 opened by 3.117.0, a guild with both versions, 886 pages and 20 events of the game for their speed, every control of 1,044 pages. The thirteen defects are in the changelog; "Files that the client does not see" says how the first cannot come back.
- **What several clients agree on is played at random.** Reading the code found two of the thirteen; the other eleven came from thousands of evenings in which simulated members join, leave, reload and press in any order, with late messages. The players stay in the tests (TESTING.md, `tests/random_*.lua`), and each defect has its own short test.
- **The evening of the loot is as who gives the loot now has it** (`hear.I`): the revisions of a piece count only among the words of one member. When the loot passes, who takes it over tells the evening again.
- **What comes after a closing that this client knows waits**, in place of being refused (`early` in `CalendarArrivals.lua`): the word that moved the event may still be on its way. A copy of the calendar is believed at once, as before.
- **Who starts to recruit hears of every held zone** (`tellZones`): from who wrote, also when they write alone, and for who has left the game from the first of the campaign, with the name of who wrote. Who comes back hears also of the people let go while they were away (`briefRecruiter`).
- Known and left as they are, because they heal alone: a piece known to the others but not to who has just taken over the loot; a member and who gives the loot who come back in the same few seconds (the next roll brings the evening); a recruiter who presses in the first seconds after the login, before the others have answered. Nor does anybody speak for a zone when who wrote there has left the game and nobody else takes part any more: a choice among who is only online would cost whispers from all of them, for one message a few minutes early.
- **One helper for what the pages repeated.** A line of text is `Theme.textLine`, the title of a block `Theme.blockTitle`; the width and the rows of a scroll come from `Widgets.layScroll`, a row that opens something from `Widgets.openingRow`, a count in words from `Widgets.counted`, facts on one line from `addon.joined`. About forty copies of these are gone.
- **A member of the roster has `target`, never `name`.** `Widgets.memberName` shows it, `Service:memberName` for who is known only by its GUID (recruiting). Who is not in the guild takes the same shape (`RaidReserves`), so a page never asks which one it has.
- The pages were compared before and after, all 2,080 drawings: the same.
- The scripts of the modelled scenes are gone (7,000 lines): every wide picture is painted. `scripts/pictures/ground.py` keeps what the relief of the grounds needs.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## A new event in few clicks (owner, 2027-01-01)

The owner approved the eight proposals to make the addon simpler, the event first. The picture he saw and what was made differ in two things:

- **The maximum level stays empty.** The picture wrote it. An event refuses the signup of who is above it, and a member of a higher level who comes to help is what the guild wants. The recommended levels are on the button of the dungeon. Who wants a limit writes it.
- **The event has no new field for the dungeon.** The title is the name of the dungeon and is recognized again when the event is opened, in every language of the catalogue, the longest name first. Nothing new travels and earlier versions read the event as before. A raid goes on saying its own with the soft reserves, never guessed from the title (see "Soft reserve and hard reserve"): an older raid event without them opens with no raid chosen, and saving it changes nothing.

How it fills (`CalendarPlan.lua`):

- The five dungeons at hand are those of the last events of the guild, then those of `Catalogue.byLevel`, the same rule as the first dungeon to aim at. One chosen from the list takes the fifth place.
- Place: the zone of the entrance, not the name of the dungeon as before. Who reads it knows where to go.
- Seats of a raid: those of the last event for it, if it reserved seats by role; else 10 (2, 2, 6), 20 (2, 5, 13) and 40 (4, 8, 28) from our guides. A raid without reserved seats says nothing of who is needed.
- Hour: that of the last event created by this character, else 21:00. Today if an hour is left, else tomorrow; the day open in the calendar wins.
- Another choice rewrites only what is still as the choice before wrote it. A minimum level taken away stays away. Another kind of event starts again from its own seats, also where others were written: two DPS for a dungeon mean nothing for a raid of twenty.
- In a narrow window the dungeons at hand are those that stand on two lines with **Tutti i dungeon**; the chosen one is always among them.
- **Indietro** and **Annulla** of a form opened from a dungeon, the Quadro or Raid di gilda go back to that page as it was.
- **Altre opzioni** starts open when the event being changed uses one of them. An event with the name of the dungeon as place, as earlier versions wrote it, counts as usual.
- Minutes go by quarters, plus those the event already had. Races and groups keep every minute.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## What a piece is worth, on the tooltip of the game (owner, 2027-01-01)

- Owner chose it among eight proposals; the rows and their cases are in the sheet of the design thread. `GainTooltip.lua` writes them, before those of the reserves.
- **One number for a piece.** A piece of the bags or of the bank is compared with what is worn (`OwnedGear.toWear`, then the copies of the scan), any other with the best owned pieces, by `DungeonLoot.value`. Nothing is counted in another way, and a test reads every piece of the dungeons and every choice of Equipaggiamento in both places.
- **With two builds the one in play gives the number**, the second only when it alone improves or the first is an estimate. Equipaggiamento did so, the loot took the higher: in the test data 20 pieces out of 184 had two percentages. The tooltip names the builds ("Fury e Tank +10,9%"). With one build the loot of every dungeon was compared before and after, 707 rows: the same.
- **"Il tuo è meglio" only when it is sure**: a complete comparison, a lower score, and a piece that is in none of the best sets of the player. The healing set of a tank is not worse, it is for something else. Where a worth is missing (an effect without a value, an enchant that may be counted twice) there is no row.
- A gain that would be written "0%" is not written.
- A piece of the lists with an effect that has no value keeps its **Percorso BIS** row: the list is known also when the comparison is not complete.
- **A piece is compared once** and its words are kept by link, until equipment, level, build or owned pieces change; in a fight only what is known is shown. Outside the game: about 2 ms for the first piece after a change, 0.1 ms for another one, 0.01 ms for the same one again.
- Different from the picture: no empty line above the rows, which would make every tooltip of the game taller.
- Simulated tests only: **NOT RUN** on Forever.

## Who brings the materials of an order (2027-01-01)

- Proposal 6 of the thread that checks the design, approved by the owner on 2027-01-01: one choice over the materials in place of a + and − on every row.
- **Li do io** is the first choice: an order with its materials is easier to take. Before, every material began on the artisan.
- **Un po’ a testa** begins from what is in the bags when the choice is made or the quantity changes; what the player sets by hand stays. The numbers do not follow the bags while the form is open, or they would change under the player.
- With **Li mette l’artigiano** a missing material is grey and not gold: nothing is asked of the player.
- Without known materials the choice is not there. The window for a material added by hand asks for the promised amount only with **Un po’ a testa**.
- The two columns are side by side only where each has the room of its choices: in the compact window (900) the materials go under the order.
- Only the form changed: the published order has the same fields.
- Simulated tests only: **NOT RUN** on Forever.

## Eleven refinements of the pages (2027-01-01)

- Proposal 8 of the thread that checks the design, approved by the owner on 2027-01-01.
- **One way back.** Where the path in the top bar leads back, the path is the way and the page adds nothing: **Annulla** of a new order and the back button of the lists of Equipaggiamento are gone. Everywhere else `Theme.backLink`, at the top left. The detail of a piece that covers the list of the small window has the link, because the path does not know that step.
- **Loot of a source.** The order by gain waits until the whole source is compared and the pointer is out of the list: a row never moves while it is read. The open source is compared before the rest of its dungeon. In a search the order stays the one of the dungeons.
- **Signs of the quests.** Two files of the client, `AvailableQuestIcon` and `ActiveQuestIcon`; the grey one is the second without its colour. A quest only known from the catalogue has the sign of one to accept.
- **Soft reserve.** "The first free" is the first row of **Migliori per me** that can be reserved now: a piece the guild keeps, one already chosen and one nobody reserves do not count. In the other lists no button is gold.
- **Publish button.** In the dungeon search the list takes the height of its dungeons, so the button follows it; it reaches the bottom only when the list fills the page.
- **Picture of a dungeon.** It ends before the gain, and is not there when less than 90 points are left.
- **Chi puoi aiutare.** The words take two lines, with a wider column: shortened they would say less than the numbers did.
- **Filters of the events.** The second row costs 28 points of the month in the small window.
- **Key of the window.** The new key takes the place of the old one. A taken key is asked about and never taken in silence. Not in combat, when the game refuses it. The game's own page of the keys shows the same one.

## What the client refuses to the addon (owner, 2027-01-01)

The owner asked for the cause of the popup that only the member with the gamepad sees, for a sweep in Diagnostica that finds it, and for a local list of the forbidden functions with the rules for addons.

- **The cause**: first an inference, from the interface code of build 71619 and from what authors of other addons traced in the game (REFERENCES.md). The owner reproduced the popup with the sweep of 3.124.0 or later (2027-01-01): every refusal came after the step of the whisper.
- **The whisper**: `ChatFrameUtil.SendTell` writes `LAST_ACTIVE_CHAT_EDIT_BOX` from our code. As the chat takes the focus, `FocusGamepad` reads it and then puts the buttons of the chat in the list of the active ones, which `SetPreferredGamepadInteractTarget` depends on. The mark on the chat line stays until `/reload`. With the gamepad interface the player now writes in a window of ours (`WhisperWindow.lua`) and the message leaves with `SendChatMessage`. With mouse and keyboard the chat opens as before.
- **Why the sweep said OK**: an entry taken out of a list leaves its mark on the empty place after the last one, which a loop reads and the sweep did not. It now reads that place and the two chat values, counts the refusals during each step, and waits eight seconds at the end.
- **One place for the client's own windows**: `GameWindows.lua` says whether the gamepad interface is on and notes what the addon opened. It is asked at each use, because the player can change it while the game runs.
- **Mouse and keyboard change in one thing only**: the map opens with `C_Map.OpenWorldMap` instead of the older global.
- **The dropdowns stay the client's control**; only what a press opens changes with the gamepad interface (`ChoiceList.lua`). Pages describe a menu once.
- **The refusals travel with Differenze**, as a report of kind `blocked`: one for each different refusal and version, however often it repeats. An administrator with an older version rejects it, and the member asks again more and more rarely.
- **Nothing of ours in the lists the client reads, with the gamepad interface** (2027-01-02): the popup came back on 3.155.0 for the member with the gamepad. What was left and the sweep did not look at were `UISpecialFrames` (five windows of ours) and the commands of the chat; other addons had traced the same popup to both. With that interface neither is filled, and `/vm` is heard after the client says that it does not know it. With mouse and keyboard both stay, because Escape and the help line of the chat matter there. It is the most probable cause, not one seen in the game.
- **The record looks by itself**: every five seconds with the gamepad interface the watched values are read, and a refusal keeps up to four files of the client that were running. Without this the reports said only "no action", which is true of every cause that is not a button of ours.
- **The chat command stays**, with a hint: taking it away could leave a member without a way to open the window.
- **The command of the chat leaves the same mark** by the same way: the client closes its chat line after our code has run.
- **The list fails the checks**: a new use of a listed function needs its reason in `catalogues/restricted_uses.json` (docs/ADDON-RULES.md).
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Novità by entry of the menu (owner, 2027-01-01)

- Owner: more schematic than a plain list, perhaps by category, the details left to us. And no advice to reload or to open the game again: who sees the list has already done it, or the new notes would not be there. A start without some of its files still says it in the chat, in place of the addon (`Main.lua`).
- **By entry of the menu, then by kind.** A member looks for what they use; the versions in which it came say nothing to them. In an entry what is new comes first, then better, then fixed, the latest version before.
- **Only what this member can open.** A note about a page they do not have (Quadro, Reclutamento for who does not recruit) is left out and not counted; the app and what is everywhere stay. With nothing left the window does not open and the notes count as read.
- **Opzioni › Novità** opens the whole update again for the session, because a click on a note closes the window; afterwards the notes of the running version.
- **A note is data**: `{ page, kind, title, detail }` in `LocaleReleases.lua`, whose comment has the rules. A test holds the page, the kind, the lengths and the missing advice. Instructions for the update belong to the notes on GitHub.
- The notes before 3.65.0 left the addon: that entry already sums up what came before it, and CHANGELOG.md has them all. What a later trial corrected or replaced is not told.

## Names in the menu at the first installation (owner, 2027-01-01)

- Owner: all eight proposals for an easier addon (Max, 2027-01-01), this is the seventh. It changes "Menu of symbols, narrow by default" only for who has no saved data: `Store.open` creates the settings with `railWide`. An update changes nothing, because the settings are there already.
- **A number is a promise**: a click on the entry opens what was counted (`UI:openGroup`), not the first page nor the last one seen. Inside the entry the click does nothing while there is a number, so that it never takes away what one is reading.
- The wide menu takes 146 pixels from every page. In the normal window seventeen places cut a text that the narrow menu showed whole. They now give it room, a second line or smaller letters; only two change words: "Da migliorare molto" loses "molto" where the column of the Quadro is short, and a group for a dungeon leaves out the word "Dungeon" where the line is short.
- Not solved: at about 880 pixels, the narrowest window with the wide menu, the tabs of Opzioni of the administrator and one sentence are still cut. The menu can be narrowed there.
- `check.sh` draws every page also with the wide menu (`--wide`).
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Cerca understands everyday words (owner, 2027-01-01)

- Fifth of the eight proposals of Max. Of 108 everyday words 64 found nothing, and some found the wrong thing ("quest" gave The Questioner). `SearchWords.lua` holds only data: to teach a word is to add it there. `tests/search_words.lua` holds the first answer of each.
- **Order**: a word of the table, a name that begins so, a word that begins so, the rest; pages before bosses. With two letters only whole words and the beginning of a word count, also for items and members.
- **Pages go above the items** only when the first one is a word of the table or a name that begins so. The rule does not look at the items, whose names arrive later: nothing moves under the mouse, and Enter does not change.
- **The rows around a dungeon** come only when one dungeon alone is at the top. "sm" and "dm" are four dungeons: sixteen rows would hide them. "Cerca compagni per …" is there when the game lists the dungeon for that character.
- **At the last level** Esperienza is closed: quest words open Missioni di classe and the words of leveling open Percorso BIS. Soft reserve words open Raid di gilda while no raid of the player has its reserves.
- The name of another class finds nothing, because the guide shows only the player's own.
- Different from the image: the signs of the rows are those of the menu, and the path of the access says Dungeon, where the page is now. The page of the general options is called "Opzioni" in the results, because "Generali" alone says nothing.
- A dungeon has other names that the page does not show ("Maglio Infausto"): they count as words and not as names, or "ma" would give Dire Maul before Maraudon.
- "/vm" with a word that is no command searches it, so the old list of the commands moved to "/vm aiuto". "/vm cerca" looked for the other addons: nobody but who tests needs it, and it is now "/vm sincronizza". Closed commands (`diagnosi`, `collaudo`) still give the help.
- No history of the searches is kept.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## What to do for a quest, said in words (owner report, 2027-01-01)

- Owner, on the guide of Thrall's Resolve: he could not tell whether the three quests before it were done, taken or still to take, and the map showed a point without saying what for. "Improve it for similar goals too."
- **One reading for every page**: `QuestLead.read` gives the state, the title, who or what, where, and the caption of the map button; the place is still the one of `Navigation.questPlace` ("Where a quest leads").
- **A step says what to do, not only the name of the quest** (owner, 2027-01-02, from the page of Penelope's Rose: the giver showed nothing at the place on the map). `QuestLead.work` takes it from the guide of the dungeon quests, else from the notes written by hand, else from what the data ask for; `QuestLead.people` says who gives it and who takes it back. The quest to take now has its «Completa» as the next step.
- **Who shows no exclamation mark** is in `QuestTakenData`, by quest or by character, and `QuestLead.from` adds it to the sentence. Only what a source says is there: a wrong line would send people to read stories for nothing.
- **The level to wear a piece** comes after the quests only for who lacks it, as «per indossarlo»: a step already done after one still to do read as a mistake.
- **One line for each quest** (`Sources.chain`): up to four ahead, else three and "Poi altre N missioni"; up to three behind, else one line with their names. Only the next step has buttons, as before.
- All the quests a quest asks for count, not only the first missing one. Where one of several is enough, the one done counts, then the one in the journal.
- **The point has words**: a strip on top of the client's map, outside its canvas like the one of Guidami, until the map closes; the same words go to the arrow, TomTom and World of Tools. Nothing is drawn on the map itself.
- Both strips stand at `WorldMap.noteLevel` (9500): the client draws the explored areas as a pin as large as the map (level 2002) and other pins up to 9000, in the same strata. The strip is 360 wide, clear of the floor menu on the small map.
- No quest may wait for itself: 95183 and 95427 closed a circle in the item database, so `generate_world_gear.py` takes theirs from `catalogues/zone_quests.json` (`BEFORE`). Should another appear, the first quest of a chain always counts as one that can be taken.
- Simulated tests and offline previews only: **NOT RUN** on Forever. To look at first: the strip on the real map, and with World of Tools.

## Specializations of the professions (owner request, 2027-01-01)

- Owner: crafting should guide not only through the ranks but also to the specializations with their quests, for every profession: which one suits him, where to go, what to do step by step, besides what he has already done.
- **A chapter of the page of a profession**, beside the ranks. Same parts as Accessi: cards, steps, a side column ("One look for every guide").
- **Facts as they are in Forever** (`SpecializationData`): only Blacksmithing, Leatherworking and Engineering have a choice. Mining and Tailoring have one special quest each, shown in the same place.
- **The advice** is a short table, class and way of playing, and always says why. Who would wear nothing of what the profession makes is advised the path the guild has the least. A mastery follows the weapon in the hand. Our choice, to be corrected by use.
- **Made or bought**: by default the character makes what the quests ask for, so Armorsmith includes the quests that teach the Ornate Mithril plans; the other choice leads to the orders of the guild and the auction house.
- **The next quest is open, the later ones take a line each** with what they want, so that materials can be put aside.
- **Learned** means the spell of the specialization, or its last quest done with the rank it asks for: a wrong answer of the client must not send somebody to begin again. Changing is shown as what it costs, never advised.
- **Leatherworking has no steps to change** (`Data.fixed`): who began the profession again on Forever had the same specialization, and the book had nothing to choose. Sending somebody to lose the profession for nothing is worse than saying that it cannot be done. A path closed by another one leaves Panoramica.
- **Nothing of it for the character**: a rule without a path (a Shaman who heals or casts, for Blacksmithing) is advised what the guild has the least, and the reason says so.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## First the choice of a specialization, then its guide (owner request, 2027-01-02)

- Owner: first describe the specializations and ask which one he wants, then show how to get it with the guide, with the way to change during it or after. Guidami puts what the chosen one asks for before the ranks. They are shown only when the points are those the game asks for. Approved on pictures.
- **Two moments.** The paths stand side by side, each with whom it is for, what only it makes, what is left to do and its button. Chosen one, the page is its guide, with **Cambia scelta** (or **Confronta le altre** once it is learned).
- **The choice here is only about the guide** and says so: in the game it counts with the last quest. Nothing done is lost by changing it. In Panoramica the new one takes the place of the old one.
- **What the game says wins**: another path learned since the choice is the one shown. Who has one and chooses another sees what changing takes, and Guidami never sends anybody to give up a profession.
- **The chapter appears with the rank** of the first path, 225 for Leatherworking and 200 for Blacksmithing and Engineering, and a mastery at 250 with Weaponsmith. Below it, and in the professions that have none, there is no second chapter, nothing in Cerca and nothing suggested in Panoramica. A rank lost afterwards (profession begun anew) hides it again. With a special quest alone the chapter is called **Missione speciale**.
- **Guidami**: the steps are those of the page, with the same number. What can be done before what cannot: a piece whose recipe asks for a higher rank waits. When nothing else is left, or the level is too low, the ranks go on and the specialization comes back by itself. Blacksmithing at 300 does not hand over to Mining while its specialization is open.
- **Recipes never read are not "not known"**: the step asks to open the profession, instead of sending to a merchant somebody who has the recipe. A pattern in the bags is used before anything is bought. What the character can gather itself opens the zones where to farm, the auction house after it.
- **Special quests** (Smelt Dark Iron, Shadoweave Mask) keep a card of their own beside the followed path. They are not chosen, so Guidami does not put them first: our choice.
- The joystick has the same two moments in its page of Professioni.
- **A painting for each specialization** (owner), ten in all, painted and cut as the others ("Painted pictures"); the special quests keep the picture of their profession. Two subjects came out small: `painted.py` can now cut a share of the width also at the right.
- **The specialization unlocked** (owner, 2027-01-02): a notice when the requirements are met, and the new section blinks on the page of the profession until it is opened the first time. Our reading: the requirement is the rank, which is what makes the section appear; the level is the first step of its guide. Told once for each character and profession, not to who has or follows a path; who had the rank before this version is told once too. The special quests of Mining and Tailoring and the masteries send no notice. Only an edge blinks, slowly, so that the texts stay still. With the joystick the card has the word «Specializzazione» too: an edge alone would look like the frame of the choice.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Merchants that lack a supply (owner, 2027-01-01)

- Owner, in the game: Shadi Mistrunner does not sell Rune Thread, which the guide sent him to buy from her. The stocks of QuestieDB are those of Classic; `generate_supply_merchants.py` now corrects them with one rule for all the merchants of trade goods (REFERENCES.md).
- The addon corrects the rest from the merchant windows the player opens: a supply of the data that is not there is remembered for that merchant, and the next one is named. A sold out item stays in the window, so limited stock is not mistaken for a missing item. A window not read whole, or with none of the supplies of that merchant, proves nothing: a filter or a reputation may hide them.
- If nobody is left for a supply, all of its merchants are named again: a doubtful place is better than none.
- The guild is not told: each finding goes once to the administrator with the slow traffic of `DataReports` (kind `stock`), and the next version corrects it for everybody. A new row of `FieldData` would be sent by every member to every other.
- A merchant that sells a supply the data does not give it is not reported: there are many, and they send nobody to the wrong place.

## Rounded corners (owner, 2027-01-01)

The owner saw that nearly every box had sharp corners, unlike the rest of the game. He chose the proposal with pictures on 2027-01-01.

- **What stands over the game has a raised frame, what stands inside a page a thin line.** Over the world the relief detaches the window and resembles the frames around it; on a page with forty boxes it would draw the eye away from the content. The main window kept its own frame and gems for one version; then the owner asked to take the gems away and round it too (2027-01-01): the same raised frame, with larger corners (10 units) and a dark seam inside, four units wide as before, over everything, so that the straight corners of the menu and of the pages end under it.
- **Corners**: 8 units on the windows, 5 on boxes, buttons and fields, 3 under 24 units of height (labels, low buttons, small slots).
- **Straight on purpose**: the inner sides of adjacent buttons, the side of a chosen row with the gold mark, the side of a tab joined to the board under it, lines of tables.
- **One white picture, tinted**, whose corners the client keeps (`SetTextureSliceMargins`, in Blizzard's documentation of the `forever` branch): one texture where there were four lines. Pictures are twice as large as shown, with a scale of one half, to stay sharp. Without that function the boxes keep their straight corners.
- **The color of a rounded texture is a tint**: `Theme.shape` replaces its `SetColorTexture`, which would take the picture away, so that no page has to know.
- **No masks**: a picture stands 1.5 units inside and the line over it hides its corners. The frame of a window goes two units out and one in, so nothing inside had to move.
- **The mark of a chosen box** with a line around it stands on the left side between the two corners; a box without a line is straight on that side (`right`). The chosen slot of Equipaggiamento is round only on top, because the board below continues it.
- **The border of a picture is one line over it** (`Theme.pictureEdge`), no longer a larger square behind it. Under 28 units it has the small corners.
- Bars under 6 units and the plain tracks of the professions stay straight: too low for two corners. So do the scroll bars, the rail and bar of the main window and the plans of the dungeons.
- **The windows of the loot** had cut corners with four gems. They follow the main window: the same frame, the thin line inside it, rounded buttons and labels (our reading of the owner's request, 2027-01-01). The small gems beside their headings stay.
- The windows and the shared controls came first (3.129.0), the boxes of the pages after (3.130.0).

## Viperium with the joystick (owner, 2027-01-01)

- Owner: whoever plays everything with the joystick, without other addons, must move in Viperium easily, with a wholly different approach to menus. The owner chose the wheel over the side menu with the cross. The rest of the proposal waits for what this trial shows.
- **A frame of ours hears the buttons**, and only while the wheel is open or a page has the joystick. The navigation of the client is not entered: code of an addon there leaves the mark that ends in "has been blocked" (docs/ADDON-RULES.md).
- **Two keys, not a frame that always listens** (how they are heard changed, see below): LT + Menu and LT + View, because the client can make Shift, Ctrl or Alt of LT. Only free keys are taken, and free means also in the separate set of keys of the gamepad interface. They are laid over the keys of the player (`SetOverrideBinding`, as other joystick addons do) and never saved, so nothing of the player is changed. Both sticks held for a second take their place.
- **The game comes first**: the left stick and the clicks of the sticks always go on to it, Menu on the wheel opens its own, and the start of a fight gives everything back.
- **As like the wheel of the client as it can be** (owner, after the first try, 2027-01-01): its art (`SetAtlas`, nothing copied), its place, sounds and distances (half way out lights, a fifth opens), and its light, which jumps from a segment to the next: the client has no other movement there. The signs, the names and Panoramica in the middle are ours.
- **Only the stick named "Camera" counts**, as in `InputAxisBinding.lua`. The raw stick and the one without the dead zone report the same move with different lengths: together they closed the wheel at once. This was read in the code, not seen: so the report of Diagnostica says what the wheel heard the last time it was open and what closed it (`WHEEL-01`). It stays in memory and goes nowhere by itself.
- **The buttons are written as the client writes them** (`GetBindingText`), with their picture on the joystick in use: on a PlayStation one there is no A.
- **No trial any more**: the wheel and the pages answer whenever the client shows its gamepad interface, since who has no mouse cannot press a button to start them. A switch in Opzioni turns them off. The interface is asked for at each beat of the addon: the client has no event for it, and its own list of listeners is not ours to join.
- **The pages say nothing of the joystick.** At each press the frames on screen are read from the window down, and what a click would press is a stop, where it stands (`GamepadStops.lua`). A new page works without a line of its own, and nothing can be forgotten. Only what a frame cannot tell is marked where it is built: a group of options is one thing (`Theme.turning`), a row of names turns with LB RB or LT RT, a control leads back.
- **A row is one stop**: its buttons are in «Altro» with Y, its golden one under X. A golden button alone on the page is no stop: X presses it from anywhere.
- **Every board over a page is found by its strata** (`FULLSCREEN_DIALOG`), so the joystick enters a list, a question or «Altro» by itself and B closes it. A new board over the window keeps that strata.
- **LT and RT act when let go** and only if nothing else was pressed, and are read from the state of the keys: the client may keep them for its Shift and its Ctrl.
- **A sentence leaves with one press** (owner: ready answers to whispers, 2027-01-01). The player always presses; the addon never writes by itself. A sentence whose name, role or item is not known is left out. The ones used last are kept in the settings as templates, without the names; nothing of a received whisper is saved, and it can be answered for five minutes.
- **The text lives in the field of the page** (`Letters.lua`): the letters write in it, so every page works as with the keyboard. `OnTextChanged` says "not typed" for them: who only follows what is typed asks `Theme.typed`. The chat of the client is never touched.
- **Notes** (`field.notes`): each line is put in or taken out of the text of the field, so what was written by hand stays.
- **The invite is a QR code** (`QRCode.lua`, our own encoder from ISO/IEC 18004, 29 or 33 modules): an addon can neither open an address nor copy it, and the joystick has no Ctrl+C. Only with the joystick interface. Four codes, both invites included, were read back by OpenCV; `tests/gamepad_writing.lua` keeps the sum of one.
- **The card beside the wheel** stands to its left: to its right the client's wheel leaves no room. The wheel itself stays as that of the client. Its lines come from `HomeWaiting.list`, read once at the opening.
- **Vibration** (`Keys.shake`) only for what runs out, a quarter of a second, through `C_GamePad.SetVibration`, which the documentation of the client does not restrict.
- **LT + View goes to what waits for an answer**: loot, whisper, notices by age, campaign. With none of them it is the window where it is open, else what stands on the screen (Seguimi, Guidami, group, race), else the window where it was (`GamepadBoards.lua`).
- **In a fight the window hides**, also one left open with View: it stands in the middle of the screen, where who has no mouse cannot close it. LT + View brings it back afterwards.
- **The window stays as large until it closes**: shrinking at each look at the game would make it jump.
- **On a board there is no «Altro»**: what stands on one of its rows, as the X of a title, is a stop beside the row.
- **A whisper put aside with B waits no more**, so that the next LT + View goes to what is under it. One that came in a fight, or behind another, has its notice later; one that belongs to a conversation of the campaign has only the card of the campaign.
- **The answers of a board have buttons of their own** and no choice to move: A Need, X Greed, B Pass as in the roll of the client (`GroupLootFrame.lua`). For a third of a second after it is taken nothing answers, because the thumb may already be down. On what is there to stay B only gives the joystick back.
- **What the client saw go down it sees come up**: a release is kept only when its press was. By a note in the code of 1.60.1 (`ClassActionFlyout.lua`) the client tells of a release only the frame that kept its press, so in the game nothing may ever have stayed down.
- Searched for other roads to "has been blocked" (2027-01-01): in the simulator, with every function of the client's Lua watched, the joystick alone reaches only its tooltip, its comparison of items, the size of our own parts and the position on the map. In the code of 1.60.1 the refused call (`UpdateInteractIcons`) reads none of these. **The comparison stays with the joystick too**: `GameTooltip_ShowCompareItem` only asks the client (`C_TooltipComparison.CompareItem`), which draws it from an event of its own, made for calls from addons (`TooltipComparisonManager.lua`), and a tooltip filled by an addon is filled by the client's own code (`CreateSecureDelegate` in `TooltipDataHandler.lua`). A search in the code, not a proof from the game.
- **The chord is heard, not bound** (owner's first real try, 3.137.0, 2027-01-01). In the gamepad interface Menu always arrives alone: `GamePadEmulateShift` still says `PADLTRIGGER`, so the addon believed in a key that never came and had also put the sticks to sleep. A frame now hears Menu and View, **only while LT is held** and outside of a fight, so that a mistake in it cannot take the joystick from the game. The override stays for who plays without that interface.
- **Keys the client uses** (`GamepadPersistentInputLegend.lua`, its `Bindings.xml`): L3 auto-run, R3 ping, LB and RB targets, both together the shortcuts, LT and RT with cross and letters the action bars, the letters alone fixed actions, Menu the radial, View the focus of the windows. **Share is free**: on a PlayStation joystick (`PADSOCIAL`; View is the left of the touchpad there) it opens the wheel alone, and its state is only read, as Blizzard does in `ClassActionFlyout.lua`. On an Xbox one Windows takes it for its pictures.
- **The two keys can be chosen** (owner, 2027-01-02, "va bene"; `Wheel.offers`, `Wheel.choose`). Only LT or RT with Menu, View, L3 or R3: with a trigger held the cross and the letters are the action bars, and a free "press the key you want" would let somebody lose an ability. A chord with an action of its own is left out. Taking the keys of the other one makes them change places, so neither is ever without; the sticks for a second always work, and the two rows say so. Share is the keys of the wheel on a PlayStation joystick only while nothing else is chosen. Inside a page Menu and View alone stay what they are. Saved in `settings.joystickKeys`, empty without a choice; a value that is not understood counts as none. With the joystick the rows change only from their list, not by left and right.
- **A way in without keys**: the button of the minimap gives the joystick to the window it opens.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Pages made for the joystick (owner, 2027-01-01)

- Owner, with the wheel working: the pages are still thought for the mouse; **the whole addon** needs a version for the joystick. Four pictures were approved the same day ("mi piace tutto"); the size of the window is ours to choose, then it is looked at again. It replaces "the left stick always goes on to the game", "the window stays as large until it closes" and "View leaves the window open" of the section above.
- **The whole screen, always 790 units high** (`GamepadStage.lua`, the one place where the size stands; 680 until 3.156.0): a page has the same room on every screen and its main words are as large as 26 pixels at 1080. On very wide screens it stays in the middle. The stage is the same window dressed otherwise, so every page works in it before it has a version of its own.
- **Under the questions of the client** (strata HIGH, not DIALOG), and away when one comes, in a fight and at a death: who has no mouse could not move the page from over them. After a question that leaves the player where they were (an invite, the roles, a loot roll, a trade, a shared quest: `asked` in `GamepadStage.lua`) the page comes back with the joystick once its window is gone (`questions`, looked at twice a second for two minutes at most), unless the player went on to something else or that window was never seen. After a ready check, a summon, a resurrection, a duel, a fight or a death the player is playing: LT + View opens the page where it was.
- **View closes the page**: left open without the joystick it would hide the whole game.
- **The left stick is the cross while a page is open**: the character would walk unseen. One already pushed when the page opens goes on walking until it is let go.
- **A page of its own only where it is needed** (`padViews` in `UIPages.lua`): the view of the joystick takes the same data as that of the mouse and only draws it. Panoramica (`PadHome.lua`) asks `Dashboard` for everything, so no rule stands in two places.
- **What is still of the mouse is a third larger** (`Stage.zoom`, 1.35): on the whole screen its words would be too small for who sits away from it. `UI:refreshPage` scales the pane of a page without a version of its own; a page that has one only for its board scales the rest itself (`Stage.suit`). With the mouse the pane is at 1 again. A page that measures the window, not its pane, divides by the scale.
- **Five forms for all pages** (shelves, list with its sheet, sheet, form, map). The first is `PadShelves.lua`: large above, what the chosen card is and what A and X do; the page moves by whole shelves. Only what can be stopped on has a border.
- **A list and its sheet** (`PadList.lua`): the page gives names of lists, rows and sheets, and the sheet of a row is made only when the choice stops there. What was a filter for the mouse is a list of its own, turned by LT and RT between its neighbours; a list with nobody is not named. Without a bar the last row fades and a line says «3 di 15».
- **Compagni and Eventi go on from the views of the mouse** (`PadGroups.lua` and `PadCalendar.lua` inherit from them): only the board is another, so rules, answers and texts stay in one place. The page of one search or event and the forms are still those of the mouse. Eventi has only the agenda: month and week are for who points at a day. What can be begun (a group, an event) is the last row of the list and in «Altro». X is never what takes something back: withdrawing a search or an interest is in «Altro», where what concerns the chosen row stands first, under its name.
- **A sheet** (`PadSheet.lua`): who it is about on top, its chapters in the bar, and only the chapter scrolls. What it shares with the mouse (the blocks of the guides, the drawings, the row of bosses, the quests) is the same widget in a frame scaled by 1.35, so nothing of it is written twice. The picture behind is darkened, because its figures are not the boss on the page.
- **The page of an event and of a search** (`PadCard.lua`, used by `PadEvent.lua` and `PadCompany.lua`; supersedes "the page of one search or event is still that of the mouse"): a sheet with the answers in a column at its side, since answering is what the page is for. They are all in sight, so they are stops of the cross, the golden one too, and «Altro» does not repeat them (`inSight`); it has only what takes back or changes the thing. After a press the answers are written again on other buttons, so the choice is put at the place that was pressed. At any other redraw it stays on the same answer, known by its `key` or by its caption: «Scrivi» stands beside each person, so there the key has the person in it, or the choice would jump to the first one. What a page says of a thing is written by `PadFacts.lua`, the same as in the sheet of a list. The own search of a dungeon is still that of the mouse. The reserves of a raid (`PadReserves.lua`) are lists as those of `PadList.lua`, and the four chapters of the raid stand over each of its pages.
- **Notifiche, Cerca, Scaglie and Quadro** (`PadNotices.lua`, `PadSearch.lua`, `PadScales.lua`, `PadBoard.lua`) are lists with their sheet; what they count and say comes from the views of the mouse, which give it out as functions. What was a wall of columns on the Quadro is a list for each, one column at a time. Giving Scaglie by hand and the campaigns are still those of the mouse, a third larger. Cerca opens on the letters (`view.asking`), and on its list when it comes back from a result.
- **Professioni, Reputazioni and Scoperte** (`PadGallery.lua`) stand over the view of the mouse instead of making a second one: Guidami, the minimap and the preparation in the background know that view, and a second would work out everything twice. The page of the joystick asks it what to show, and shows or hides its pane when something is opened.
- **The head of the joystick over a page of the mouse** (`PadCover.lua`; a profile, a reputation, Classe in `PadClass.lua`): what these pages say is long and already drawn by chapters, so the page of the mouse keeps drawing it a third larger and only loses its own head (`bare`, `covered`). Their bars at the side stay there unseen, and the last lines fade instead. With the mouse the page has its head and its place again, because it is the same view. In Classe the chapters stand under the head: the bar has the three guides, and LT and RT turn them also in the quests, which have no chapters (`farTabs`), or the button that led there would not lead back.
- **The forms** (`PadForm.lua`; `PadEventForm.lua`, `PadGroupForm.lua`, `PadOrderForm.lua`, `PadAnnouncements.lua`, `PadRules.lua`, `PadOptions.lua`; supersedes "the forms are still those of the mouse"): a page with fields, lists and steppers side by side needs the pointer, so each choice is one row and all are alike. What changes with left and right is said by the two arrows; A opens the list, over the panel at the side so that the other rows stay in sight, or the letters. A list begins on what is chosen now (`ChoiceList.lua`): from its first entry, A pressed twice in Amministrazione took a rank away from the whole guild. What changes everybody with one press is asked with the red button, to hold down. What a choice means is written only for the chosen row, beside the golden button, where the reason that stops it is too: a refusal stays until a choice changes, then the row speaks again. After X, B leads to what was made, chosen in its list (`List:point`). X never takes anything back, as a second press would: giving up a reserve is in «Altro». The rules, the checks and what is sent stay those of the mouse: each form is that view, or presses its controls (Opzioni), and only draws them otherwise. The fields of the letters are never shown, and the client may not say that the text of a field never shown has changed: `Letters.lua` tells it itself (`wrote`). The switch of the joystick in Opzioni is changed only by A, because a slip of the cross would take the page away from who is using it.
- **The maps** (`PadRoute.lua` for a dungeon, `PadMap.lua` for the world): a map is as large as the page and one place at a time is told beside it, because words written on a map are too small from far away and a cross does not point well at scattered signs. So LT and RT go through the places in the order they are walked, and the signs are no stops. In a dungeon the stops are the steps of Seguimi, so the page says the same as the guide that walks along; where there is none, what the guide says of the map and then its bosses. A stop is there once, on the first map that draws it. The boss opened from a stop keeps the maps in the path of the bar, so B comes back to the stop. A map over the whole page closes when another page opens, from the wheel or from a notice. «Dove farmare» is chosen on the whole screen and X leaves only its small window, which goes on by itself while the player gathers. Both keep what they know in the views of the mouse (`GatheringMapView.lua`, `SourceMapView.lua`).
- **Missioni** (`PadQuests.lua`, the round in `PadTour.lua`): the round is the same of `QuestTourPage.lua`, drawn on the map of that page; only the panel beside it is new. The numbers on the map are no stops, as on the other maps. X starts the guide and leaves the screen to the game; on a round already followed it only goes back to the game, because X never undoes, and «Ferma la guida» is in «Altro». In the list of the zones X starts at once and A shows the round first.
- **Discord e Telegram** (`PadDiscord.lua`) draws the code of the invite in the sheet, with the same function of the window of the link (`LinkWindow.drawCode`), because an address cannot be copied without a keyboard. **Accessi** (`PadAccess.lua`) has the steps as rows, since each has a text of its own; how the door opens and who else can open it is the first row. The amulet of Onyxia is what the steps lead to, so it is said there and is not a step. **Ricette** (`PadRecipes.lua`) has a list for each profession in place of the menu, without the groups by rank: it opens on the first recipe at the skill of the character. A request made with X lasts 14 days, as with the mouse, and «Altro» has 30 days and no end.
- **Reclutamento** (`PadRecruit.lua`): what each player may see is still decided in `RecruitView.lua`. X writes to a contact and A invites, in this order, because the line that invites is copied with the keyboard. To leave or stop the campaign is never on X: it is in «Altro». The looks in the choice of the button are the real ones of `RecruitLooks.lua`, filled as an example, and answer to nothing. The card of the contacts (`RecruitCard.lua`) follows the rule of the notices: unseen over a page on the whole screen until the joystick is given to it, with its words at the foot.
- **Gare and Tornei** (`PadRaces.lua`, `PadRaceForm.lua`, `PadTournaments.lua`) are the views of the mouse with their screens drawn again: the fields of the mouse stay there unseen and keep the values, so what is checked and saved is the same with both. The choice of the loot that counts for fishing and «Assegna o togli» are still the pages of the mouse, larger. In a tournament the filter by date is not offered: the stages are already in order. The points of a stage have a row for each member, since a table of fields needs the pointer. What closes or removes is asked with the confirmation of the game first, also the closing of a race: its button is the golden one, and X pressed twice would close it for good. In the loot that counts X only adds a piece, «Altro» takes it away. The page of the standings opened from the race has its own place in the path of the bar, so B leads back to the race.
- **What is said in chat is also at the foot** (`GamepadPage.say`, called by `Widgets.printLine`), for five seconds in the place of the notices, because the chat is behind a page on the whole screen. Recruiting alone, X does nothing on the state of the campaign: the other step would begin one for the whole guild.
- **X is looked for when it is pressed**: the golden button of a list is that of the chosen entry and may come after the page was read, so a page without one is read again at X. «Altro» and the questions never remember the last answer: on another page the same row is another action.
- **Artigianato** (`PadCrafting.lua`) is the view of the mouse with its two lists replaced: what an order allows comes from `Board:actions`, whose first is X when it is a next step; what is left goes to «Altro», since it takes something back or is seldom wanted. The form of an order, its page and the profile are still those of the mouse. The recipes can be a thousand and the page is drawn twice a second, so their entries are kept until the rows change. Who opens a page from elsewhere uses `UI:viewOf`, never `ui.crafting`, which with the joystick may not exist.
- **LT and RT always turn the names of the lists**, also on a page without tabs, where LB and RB have nothing to do: the picture beside a name must be the button that turns it (`bar.far`).
- **The chapter stays from a boss to the next**: who reads the loot of one wants that of the next. Up to three abilities stand beside the best piece of the boss, more of them on two columns. The quests are a chapter of the dungeon, not of each boss.
- **B follows the pages walked, not the path in the bar** (`GamepadTrail.lua`): with the path, B from the comparison of a piece of a dungeon went to the start of Equipaggiamento, and from a card of Panoramica to the list its page belongs to. Each press that leads to another page leaves a step, with what was chosen there and how deep in its path the new page was met: what is opened inside that page goes back first. A page chosen from the wheel, a name in the bar or a notice begins anew, and then B follows the path as before. Inside one page the choice goes back on what was opened, also when chapters, members or dungeons were turned meanwhile.
- **The loot is a chapter, not a page**: a link to a piece (`UI:navigate`) goes to the boss that has it, or to the dungeon for what a chest holds.
- **Equipaggiamento is one board with two dresses** (`PadEquipment.lua`): the page scans the bags and the guild while it is open, so a second view would do it twice. On the whole screen the same board is scaled by 1.35 and placed otherwise. What the mouse clicks, the slot and its choices, the joystick sees by stopping there. The dungeons with more pieces stay below; the filters are of the mouse.
- **Percorso BIS has lists, not tabs** (`PadBis.lua`): what one does travelling, what goes on meanwhile and the places of the character. Words, reasons and ways come from `WishRoadView` and `BisGearView`, which here have no frames; only the detail of a card is that of the mouse, in a scaled frame. «Mancano» counts only what is missing, and what is there comes last. The names are shorter than those of the mouse, because the one shown has its neighbours beside it.
- **X answers an event at once only when one role is possible**: with more the player chooses, on the page of the event.
- **Notices over a page** are a line at the foot, beside the button of the wheel: in the upper corner they covered the name and the facts of a sheet. The card itself stays there unseen, and shows in that corner, as large as the page, once LT + View gives it the joystick. Its time runs as always.
- Simulated tests and offline previews only: **NOT RUN** on Forever.
- **Registro delle Scaglie** is one list that goes deeper, from the characters to the movements to the facts of one, with the way in the bar: B follows it back to the row left.
- **Raid di gilda** turns its lists with LT and RT. An evening is said with X and taken back only from «Altro», because X never undoes.
- **The page of an order** (`PadOrder.lua`) never asks for a number to be written: how many are sent or received is turned with two buttons from all that is left. After a step X waits a second, because the step that follows comes on the same button.
- **Amministrazione** is a form where the cross changes nothing: each choice goes to the whole guild at once, so it is made only from its list.
- **Diagnostica** keeps the page of the mouse, larger: it is a tool for who develops the addon, with texts to be copied with a keyboard.
- **Suoni and Avvisi** (`PadSounds.lua`, `PadNoticeOptions.lua`) are forms of their own, because their pages of the mouse are tables of small buttons. X belongs to the chosen sound and only plays it; on the switch of all the sounds there is none. **Feste del gioco and a quest of a dungeon** (`PadOver.lua`) keep what is drawn for the mouse under the head of the joystick. A test goes through the pages of the menu: a new one without its own for the joystick makes it fail.
- **The guide of a profession and the page of a discovery** keep the steps drawn for the mouse under the head of the joystick (`PadCover.lua`), since what they say is already one thing after the other.
- **The wheel closes the window** (owner, 2027-01-02, after a guild member played with it): opened again with the window on the screen, the wheel takes its place, and B goes to the game. It replaces "B goes back to the page"; over a board (an answer, a guide) B still goes back to it.
- **The text goes down, the rows do not** (owner, 2027-01-02, on a picture before and after: "Sì, su tutte le pagine"): 790 units instead of 680 make the words 14% smaller, and rows of lists, forms and facts are made taller so that on the screen they are as high as before. 790 is the limit: under it the main words would be smaller than the 26 pixels at 1080 that Microsoft asks for who sits away. `padNote` is only for what is secondary. In Classe the sentence of the build stands only in «In breve».
- **`SetPoint` always with both offsets.** With one alone the client took it as zero (seen in the lists of 3.155.0: icons at the edge, cut), while the simulator used it. `tests/preview_client.lua` refuses it now.
- **A button drawn over a card is a stop of its own, also when it is a sibling of the card**: what counts is where it stands (`laid` in `GamepadStops.lua`). `Fixtures.reached` fails every preview with a control that the cross cannot reach.
- **The picture of a head stands a level over the window**: on the same level as the window's ground it was not seen in the game. The cause is our reading of a screenshot, to be confirmed there.

## Cooking goes on with the fish (owner, 2027-01-01)

- Owner, at Cooking 235: the joined path of Fishing and Cooking sent him to gather 116 Zesty Clam Meat for Undermine Clam Chowder. It must say where to fish, and cook the catch. Supersedes, for the joined path, "other food can win" and "at the cap of Fishing the fish has its auction price": a recipe counts only when what it asks for is fished within reach, or already gathered, and the rest is sold by merchants.
- What is already gathered is cooked before going to fish, as long as it lasts: `ready` comes before the cost, and the page says so instead of "Conviene questa". A recipe still to learn is never `ready`.
- A batch of gathered food starts with enough of it for the points compared. Once begun it goes on to the last craft the food is enough for (`most`), and never asks for more of it, also when an older version had promised more crafts: with 40 clams of 116 the page asked for the other 76.
- The fish to catch costs nothing and counts as owned, but its step is begun only once some is in the bags: until then gathered food takes its place.
- The fish of the last stage is caught in Stranglethorn Vale from Fishing 130 and at Tanaris from 205 (`lowerWaters`, `stageWaters`). Lower than that the step is where to raise Fishing, or who teaches its next rank; no longer to buy the fish.
- Waters compared for a fish: a share read from fewer than 300 catches counts three points less, so that Stranglethorn Vale (14% of 8,246) comes before Swamp of Sorrows (16% of 122).
- Cooking without Fishing is chosen by cost as before.
- Owner, same day: "Compra 58 × Ice Cold Milk" did not say where. The supplies now include the 21 other materials of a recipe that merchants sell without a limit, and an item of no list has the merchants the guild saw selling it. Limited stock has no merchant named: it would be a promise.

## One road for a reputation (2027-01-01)

- The owner had put this page off to later (2026-12-31) and on 2027-01-01 asked to carry on what was left. It follows the picture and the rules of the thread that checks the design ("Tidier guides, all of them"); the owner has not seen it yet.
- **Three chapters**: Come salire, Missioni, Ricompense. In breve, Percorso, Dove fare punti and Consigli answered the same question, and Personaggi was a list to look for; now they are one page (`ReputationRoad.lua`).
- **The line of the standings is gone**: the stages say it. Those behind are one line, and a standing the character never had to climb (a town of the goblins under Neutral) is not named. The stage of now starts from the standing of the character.
- **The thing to do comes from the steps, the rest from the stages**: the gold button is that of the step, the only one of the page. The sources are rows with the points and the times left; how and where open under the row. One that gives nothing more is not shown.
- Every source must be in a stage, or the page would never show it (`tests/reputations.lua`).
- What the next standing opens: three rewards of that standing only, the one in the title. The merchant is among the people, no longer repeated.
- The icons of the advice went away with their cards.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## Damage of one school of magic (2027-01-01)

- Found while going through what had stayed open: "+88 Shadow Damage" was an unknown stat, so the comparison was partial and the item was never recommended. 287 entries of the item database have one, among them the weapons a Shadow Priest or a Warlock looks for.
- It had been left out until the key of the client was verified. The strings of the Forever client name all six (`ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT`); holy was already read that way. Waiting for a proof in the game helped nobody: the owner's rule is to start from what is found online and correct it with the game.
- **A point counts for the share of the damage that the build deals with that school**, published where a source has it and an estimate elsewhere (`specialization-weights.md`). It never counts for a healer.
- The same held for Spell Piercing, Physical Damage and Health every 5 seconds (about 180 more entries): the first two have a weight, the third is known and weighs nothing. An unknown stat leaves the whole item out, so a stat of little worth is still better known than not.
- The data of the world equipment hold it too, in capital letters, generated again from the same two sources; five books and rings that had no other stat came in.
- Simulated tests only: **NOT RUN** on Forever.

## Evenings played at random: what every client must agree on (2027-01-01)

Races, tournaments, events, group searches, announcements, orders, recipes, pieces given away, reserves, loot and recruiting, played at random on three to nine simulated clients with lag, reloads, closed games and bosses (`tests/random_*.lua`). What they found was corrected in these ways. Nothing of it was seen in the game: **NOT RUN** on Forever.

- **The first closing of a race is the one**: when two people close it, or one closes it while another edits it, every client keeps the earlier seal (then the lower GUID), also in place of one it had. An edit later than that seal is undone and asked for again.
- **A race closed while one was away** was known only once its organizer came back or the page was opened, so the Scaglie were missing. A seal for a race that a client does not have makes it ask, once in a session.
- **Who has no tournaments asks for them too** at login: one short packet more. Everybody asks for them also after a silence, as for the rest.
- **Who enrols after an end it had not heard of** is out of the race once the edit arrives, and its results stop leaving: for the others the enrolment never counted.
- **Deletions are repeated**: at login a client tells the guild its own of the last three days (eight at most), and who opens the calendar or logs in gets those known to who may delete, on the guild channel when several wait. Before, an event stayed for who came back while the author of the deletion was away.
- **Silence of a boss, again**. Who comes out of an instance asks what it missed, but who is still fighting does not hear it. So who comes out also says when it heard nothing (`Z|from|to|...`, one packet on the prefix of the calendar: ten spans, and the last one goes on over what follows), and only who asked in one of those spans and had no answer whispers `Z` to have one. Older versions ignore both. Who logged in during the silence is answered by what it asked, no longer by whether it was heard in some way since. The time of each service's question is kept (`state.asked`), with ten seconds before it for the wait in the queue: with the last question alone, one of the calendar lost during a fight was hidden by one of the searches a few seconds later.
- **The organizer's own race before a late edit**: the organizer's client keeps how the race was, up to three edits back and whoever made them, until a closing arrives. A closing from before the edit brings that back: nobody else may tell the organizer what their race was.
- **A closing wins over an edit its author had not heard of** (`Model.unheard`): one made later, or one that moved the end past the closing. Every client takes the closing and nobody who knows of it takes the edit, so what was already told and given is never withdrawn. The edit stays void also while its own author, who has not heard of the closing, goes on telling it. A cancellation is final in the same way: on an edited race it counts also after the end, because who cancelled may not have heard that the race got shorter. Who left without the closer having heard of it stays in the standings, as the closing names them.
- **A closing is told only by who can make its outcome** (`answersFor`): a seal is of who tells it. An organizer with another roster, who told a manager's closing as its own, took away from that manager the right to tell who took part, and nobody else ever had the outcome.
- **Missing stages of a tournament**: who changed it last may lack a stage too, because results and doubles can be changed without having the others. So whoever misses one asks the last editor, the organizer and then every other manager online, one each half minute, with a pause that doubles after each round that brought nothing (ten minutes at most). A change of a stage takes a revision above the announced one, not above the held one: two different stages with one number were never exchanged. The organizer's client goes on asking also after it has changed the tournament itself, and a stage whose last change is not here yet does not follow its race meanwhile: it would be written over.
- **The same stage changed by two people who had not heard of each other** has one number and two contents, and nobody misses anything to ask for. A manager's client that sees the other content gives one of the two a new number (`acceptStage`). Every client chooses with the same rule (`precedes`), so two managers who do it together say the same: results that closed by themselves give way to what a person chose, because they come again; then the fixed order of the contents. Not with what a third member hands over, which its author may still replace.
- **Profiles for who counts the whole guild**: nothing asked for the profile of a member who is not an artisan unless their page was opened, and a change told while one was away or in a fight was never known. The Quadro and Raid di gilda now ask in the background, one member at a time and only while open, for the profiles that are missing, changed or read more than twelve hours before: what was read the evening before is read again, what was read in the afternoon is not. First the missing ones, then the oldest (`MemberProfiles:requestOld`). An answer that cannot be read counts as none, with a pause that grows up to ten minutes: it came again, whole, every half minute, and before all the others. Measured with 50 simulated members online, 25 of them with 200 recipes, all unknown: 21 minutes, 1723 whispers, at most two a second; after that nothing for twelve hours.
- **Two rows for one member in the reserves**: what the member chose and what who organizes wrote for them are both kept (`loot` has the one that counts, `spare` the other) and compared again whenever the rules, the date or the closing change. Before, the one that had lost was thrown away, and a closing heard later brought nothing back. It replaces, for these rows, the wait of what came after a closing.
- **Recruiting**: a message holds its zone also when who wrote it cannot invite and the listener does not know of the campaign, and after a silence one asks the others again.
- **A contact that came from the others stays theirs too**: what a recruiter does with it outside the campaign is told as in it. And a client that hears of a contact in an older state than its own answers with what it knows: the last word may have been lost with a closed game, and the briefing of who joins again went only one way.
- **A list of wanted pieces is told at login** ("Lo voglio", hidden for now): who asked before its author came had no other way to know it.
- **A contact that ran out on its own** ("taken" for five minutes without a word) is only a guess of that client: it compares what it hears with the take, never with the guess, or two clients would correct each other for ever. What happened after the take still wins, also when it is heard later. Who joins a campaign for the first time hears first of all who wait, then of the last twenty people let go in the last day, because the list may hold them from an earlier one: the queue takes sixty packets, and the news of who takes a contact wait in it. Who came into the guild is not told: each client sees them in the list of its members.

## Pages as a member sees them (2027-01-01)

Our choices, from a tour of every page with simulated members wearing real items of the game, not tried in the game.

- **Nothing compared is not «good»**: a slot counts as «già ottimo» only when the scan compared at least one piece for it, or for the slot paired with it (rings, trinkets, main hand for the off hand). The catalogue has few pieces below level 15, and nothing is compared until the client tells the specialization. A gain is an answer as much as a refusal: with two weak rings every ring is a gain for the weaker one, and the stronger one still reads that it can be improved. Pieces that the character cannot wear are no answer. The list kept for the next login remembers the slots without one.
- **Accessi da sbloccare** opens on the key that suits the level: Dalaran below `Guides.accessLevel`, the first of the list from there on. What is chosen stays. The card of a key says from which level it serves, only to who is below it.
- **Professions** keep the client's name in what is stored and sent; `GameNames.profession` changes it only on screen and only with QuestIT. The steps of a guide that waits for the profession window keep the client's name, which is the one to look for.

## The round of Missioni (owner, 2027-01-01)

The owner asked for a page that says quest by quest what to take, to leave and to abandon, as RestedXP does, and approved the pictures with the window in the rounded corners of the addon. It replaces the zone cards and "Prossime tappe"; `RewardExperience` is gone. Not tried in the game.

- **One zone at a time**, chosen by experience, then by what is followed (dungeons, gathering) and by useful rewards. A reward counts when it fills an empty slot or is a fifth better than what is worn; below level 40 only a weapon weighs on the zone.
- **Which zones**: those with quests for the level, the starting ones only for the race of the character or for who is there, Zephras Isle (a paid pack) only for who is there. A zone is worth what can be handed in, half of what is only done there and a quarter of what is still to be taken. The one where the character stands counts half more and one on another continent less (0.7, 0.5 below level 20): a round that gives a little more does not pay a journey. Before, who was level 3 was sent to the starting zone of another race, and the proposed zone changed at every quest. A zone whose quests lead nowhere in it is left out: its round would be over before it begins.
- **With nothing left near the level it looks again** (`scan.wide`): quests up to five levels above, escorts, those that end in another zone, and every other zone that has a quest for the level, as the few of level 29 in Mulgore. Before, who had done the quests of their level found an empty page between 14 and 29. Simulated characters of the four races, who do all they are proposed, now get to 59 without one when they also kill what they meet, and to 46 when they fight almost only for the quests: there the quests are really finished, and the window says so and names the dungeons.
- **What is in a round**: all that can be handed in, up to twelve quests to do, and up to six of those still to be taken. What was in it stays after a /reload, a level and another scan, its zone is always among the proposed ones, and it is never among what to abandon. A quest leaves when it is abandoned or skipped twice, and what follows it leaves with it. One is taken after those it follows, all of `all` and one of `any`; of those that exclude each other one is proposed; `QuestNeeds` says what else it asks.
- **Consegna only when nothing is missing**: an objective whose place nobody knows is among what is done meanwhile, and its quest has no stop to hand it in until the client says it is ready.
- **Salta is about now**: the stop goes after all that does not wait for it, and when its turn has come it stays. Who takes a skipped quest all the same has it in the round as the others.
- **In a group** the elite quests are in the round too; alone again they leave it.
- **Stops, not quests, are numbered**: the same number in the list, on the map and in the window. Words: Prendi, Non prendere (with the reason), Abbandona.
- **Nothing changes by time.** Only a fact changes the round, and the stop of now stays until it is done, skipped or impossible. So the arrow never jumps.
- **No time is shown**, because it would be our guess: the page says which part of a level the round is worth.
- **Abandoning** is proposed at the end of a round, or before only when the journal has no room. One quest at a time, after a click and a confirmation with what is lost; never class quests, keys, accesses, dungeons or what is followed.
- **The rounds wait for the rest of the login**: they are worked out last and ask the client for the rewards it does not know only from the first time the page is looked at, or for the round under way. Asking before made Equipaggiamento late by two seconds in the simulator.
- **When they are worked out**: for other quests in the journal, another level or a group (`Plan.sign`), not at each creature killed. They are a job of `Slices` after the advice, which waits for whatever the player is looking at (`patient`); who waits for them has the scan go on at every frame (`Activities:hurry`). After the last stop the window waits for them too, and does not say that the round is over just before it proposes the next one.
- **The question of the client comes first**: `SetAbandonQuest` also chooses what the client's own "Abbandona" asks about. After the items of a quest are named, or a quest is abandoned here, the one it was asking about is put back, or its "Yes" would take away ours.
- **How to get there is part of the round** (owner, 2027-01-01, after the first try in the game: at Thunder Bluff the round of Un'Goro began straight from a stop there). Out of the zone of the stop, page and window say «Raggiungi …»: the flight to take and from whom, the ship or zeppelin, or only the arrow when it is as quick on foot. It closes itself on arrival. This replaces the window that hid itself out of the zone: who leaves mid-round reads how to go back, and ✕ still closes it. On the way the arrow stays with who took it meanwhile (`Tours:point`): a guide to a dungeon ends when another one takes the arrow.
- **Only known flights**: the towns are read when the map of a flight master is opened; until then all those of the side are taken as known. `Journey` picks the way with the least time over flights, crossings and roads; the time is a guess used to compare and is never shown.
- **A quest done in the round and handed in in another zone** is the last stop, when it is less than twenty minutes away; «Salta» leaves it in the journal.
- **The round begins where the player comes in**, and is put in order again on arrival if nothing is done yet. What still goes back and forth are quests that open one after the other: measured against the best order, no more than a few hundredths are left.
- At level 60 the page stays closed, as before, and a round under way ends.

## Road and quests on the maps of the guides (owner request, 2027-01-01)

- Owner: on the maps of the dungeons the road to follow, where quests are taken and handed in, and optional ways for the quests one is doing. He saw the pictures and chose to try **Dire Maul and Blackrock Depths first**, then the others. A dungeon gets it with an entry in `DungeonMapMarks` (ViperiumDB), also an empty one.
- **The roads are those of Seguimi**: one drawing to correct. A stretch walked there and back has its dots once. They stand still: the order is told by the numbers, and a page with six maps moves nothing.
- **Numbers belong to the map** there: the lines beside it have a point instead, or the same number would mean two things. The pylons of Dire Maul West keep theirs in the name.
- **Blue is the player's quests**, gold the road. A sign is there only for a quest in the journal or one that can be accepted now inside; a complete one only where it is handed in inside. So a map without quests stays as plain as before.
- **A detour** is a step that the way chosen does not need, shown to who has a quest that still asks for it.
- Our additions: the choice of the way, the closed doors. The choice lasts until the addon is loaded again.
- The library of Dire Maul North has no drawn door: its quests are in the list only.
- Owner, after seeing them in the game (2027-01-01): make clear what taking one way rather than another means, and show the direction. So each way is a card: what it gives, what it leaves out, how long, when it suits, which of the player's quests stay out. All of them are on the page together, because they are there to be compared; the name alone («Salto») said nothing and is now «Dritti ad Alzzin».
- **Small arrows instead of dots**, still: an animation on up to eight maps of one page would cost time at every frame for what an arrow already says. A stretch walked both ways points as the first time; the numbers say the rest.
- The other dungeons and raids were shown on 2027-01-01, when the owner asked to go on with all those left. The twelve short guides take the maps of Seguimi, with the way in words beside the first.
- Simulated tests and offline previews only: **NOT RUN** on Forever.

## The nearest anvil, forge or fire (owner, 2027-01-01)

- Owner: when a craft needs an anvil, a forge or a campfire, the guide should show one near him.
- **Nearest** is by distance in yards on the continent (`UnitPosition`), across the zones. Where the client hides the position, in an instance or on an isle without a station, it is the one of the city of the hearthstone, else of Orgrimmar.
- **Only among friends** (`generate_craft_stations.py`): an anvil in an enemy camp or in an Alliance town is no help. Braziers and lamps, which the client counts as fires, are left out: many hang on walls.
- **A fire is lit on the spot** by who has a campfire kit, or a Simple Wood and a Flint and Tinder, outdoors: the step says so, names the plainest kit, and sends to a fire only within 300 yards (our choice). Without wood it shows the nearest one and says what lights one.
- Within 30 yards of the station there is no arrow: the button of the profession comes first.
- A camp feature (Tanning Rack, Loom, Master Forge) has no place on the map: it is named, with where a player puts it.
- The station is part of the craft, not a step of its own: it is looked for again each time the step is worked out.
- Simulated tests only: **NOT RUN** on Forever.

## The roster of the raids (owner, 2027-01-01)

> Replaced on 2027-01-02 by the rosters of the officers, below. Never judged in the game.

- Owner: approved from pictures, with "Sì, entra chi vuole": everybody enters with a click, an officer can add or take away and chooses who comes only when the seats are not enough.
- **Who is up for it, not who was chosen**: at 60 there are few, and the trouble is filling the seats. So no "Titolari" and "Panchina", only «Al 60» and «In arrivo» with the level. Candidatures, seats kept, people from outside and attendance are left out.
- **One roster, without a raid in its name**, in Raid di gilda: the event says which raid. `Event.lineup` does not change; who comes when the seats are short is still decided in the event.
- **Evenings** are Friday, Saturday and Sunday only, to choose a date. They are counted for members at 60, for the seats of the raid that needs the fewest people while none is in the calendar. The best evening fills most seats, then has most people. A member with more roles counts for the one with the largest part of its seats free.
- **Its own small message** (`VIPERIUMRR1`) and not a line of the profile: profiles are heavy and only travel when asked for. Each client tells its own word and the decisions it took, nothing of the others. One exception: a decision whose author may not create raids any more is told again, with its own time, by who may; otherwise who joins later would see another roster.
- **The later one holds** between the word of a member and the decision of an officer, so who was taken away can come back with a click. A decision the member answered later is not told any more.
- **Who has not entered the game for 14 days** is neither shown nor counted (our choice); the page says so.
- Who answered the raid without being in the roster is listed under «Fuori dal roster»: otherwise the page would hide somebody who comes.
- Simulated tests only: **NOT RUN** on Forever.

## The party and the roles of a dungeon search (owner, 2027-01-01)

- Owner: who is invited straight into the party counts too, also without the addon, and the roles of the party should be those of the addon.
- **Who counts.** A client in the same party as the author reads the party itself. The others get a `P` packet from the author: the guild members in the party, by GUID with their role mask. Outsiders stay numbers in the `X` packet, never named to the guild. Older versions ignore `P`: they keep missing who never answered.
- **The party comes first** (`SignalModel.seat`): who is in it always holds a place, even with a role already taken, before who only pressed «Mi interessa».
- **Roles.** Someone listed in the search has the role of the addon; someone who only came along has the one of the party. A single role is used as it is, more than one become the role of the place held.
- **Setting them** (`PartyRoles`): `UnitSetRole`, for oneself at once; the leader for a guild member with one role, after six seconds. Never for outsiders, never in combat. One request for each role, so a change by hand stays until the player chooses again in the addon, also after a loading screen and when another member leads (not after `/reload`). Nothing is asked where the game itself hides the choice of a role (`CanShowSetRoleButton`, groups of the dungeon finder).
- **The last place.** The search closes twelve seconds after the party is full, not at once: who took the last place reads the own role there, and who leads waits six seconds before setting it.
- **Refusal.** The documentation of the client marks the function as restricted without saying how; a report of July 2026 on another version says only in combat. If the role has not changed after four seconds it is not asked again by itself, only after a choice of the role in Compagni.
- Simulated tests only: **NOT RUN** on Forever.

## The map of Seguimi from close up (owner, 2027-01-01)

- Owner, at Lethtendris: show the ramp and the place in the room, "instead of this map too wide and with little detail".
- **The view holds the boss and as much of the way to him as fits**, from its end back: 260 pixels of the client's map wide (`near` in `DungeonWalkHudMap.lua`), up to 450 when that is enough for the whole way. A floor hardly larger than that stays whole; so do the way back after a wipe and the other floors. The way comes in from the edge, where the group does.
- **Tutta / Vicino** in a free corner of the map; the choice stays. The text of the step says the turns before the view.
- The ramp is a ladder in gold (`ramp` of the step) with its name (`close`), because the dark road under the dots covered the one of the client's map. The way now goes round the platform of Lethtendris, as on that map, and not through it.
- **Not the player's own place**: inside an instance the client does not give it. The estimate that some addons make from other signs was not looked into.
- Approved by the owner on 2027-01-01 ("va bene ma orientala verso nord"): on in every dungeon.
- **North**: the maps already had it at the top. Compared with the owner's two screenshots, whose minimap does not turn: platform, ramp, corridors and the round hall of Alzzin lie the same way. What was missing is the sign, an N in a free corner (`Diagram.corner`), only on maps drawn from the client's ones.
- Offline previews only: **NOT RUN** on Forever.

## How a step of Seguimi without a boss ends (owner, 2027-01-01)

- Owner, in the hall of Alzzin with the window still on Old Ironbark: "Perché qui non mi aggiorna?". The step waited for Fatto and did not say so.
- **The words of the creature close it** (`says` in the data of the walk, `Walk.hear`): `CHAT_MSG_MONSTER_SAY`, `_YELL` and `_EMOTE` reach everybody near, so also who did not speak to him. Ironbark has three: what he answers to who speaks to him, the emote at the door and the line after it. They count before his step is in front, before a way is chosen and with the window closed, and stay after a reload; who was not near is left with Fatto. Only phrases found in a source are used, never guessed ones; Mizzle has none that surely comes with the chest.
- These events are `SecretInChatMessagingLockdown`: outside that lockdown the text can be read, in it nothing happens. Whether it is on between one boss and the next of a dungeon is not known (TESTING.md asks it already): so Fatto stays, and the card says to press it if the step does not go on.
- Not used: `GOSSIP_SHOW`, which only who speaks receives; what lives beyond the door, because its Warpwood Crushers are elsewhere in the wing too.
- **Handing in a quest** closes the thing to do where it is handed in (third field of `quests`): Knot.
- **The card says how a step ends** when the client does not tell (`Walk.ending`): by hand, by voice, or by opening the body of a boss that is no encounter. Not where the tip already speaks of Fatto.
- Names on a map that fall on one another: the one to reach keeps its place, the other goes above its token, or away (`Diagram:partLabels`).
- **NOT RUN** on Forever.

## The sounds are chosen (owner, 2027-01-01)

- Owner: "customizzare pure i suoni che si sentono (o silenziarlo del tutto) attraverso le opzioni", from a default that can be changed.
- **One place for every sound** (`Sounds.lua`): a new one is a row of `groups` with the choice it starts with and a name in `LocaleSounds.lua`, and is played with `Sounds.play(core, kind)`. Nothing else calls `PlaySound`, but for the wheel of the joystick, which has the sounds of the one of the game.
- **A page of its own**, beside Avvisi: twenty-five rows did not fit in the panel of the look of the notices, which now has a button to it.
- **Only sounds of the game** (`SOUNDKIT`), no files of ours: nothing to download, and they follow the volume of its effects.
- The client's `SOUNDKIT` has no `LEVEL_UP`, which would be silent: a level gained is played by its number, 888 (`Spells/LevelUp.ogg`, warcraft.wiki.gg, API PlaySound), then by the ready check. A test holds the names that the client has: a new one is looked up there first (`Blizzard_SharedXML/Mainline/SoundKitConstants.lua`).
- The page is brought up to date twice a second, as every page: a list is made again only when its choice changes, or the open one would flicker and lose clicks.
- **It starts as it sounded before**, the race silent included. The three switches `sound`, `groupSounds` and `raceSounds` are turned into choices once (`Sounds.migrate`). Only what differs from the start is saved.
- The pause of eight seconds between notices counts for each sound: a notice with a sound of its own is not lost behind the one before.
- **NOT RUN** on Forever.

## Every step of Seguimi over the real map (owner, 2027-01-01)

The owner asked to check the other wings of Dire Maul, then every other dungeon and raid.

- Every way was laid over the client's map of its floor, outside the repository, and moved where it crossed a wall. Dungeons without a client map could not be checked this way: theirs follow our drawings.
- A floor that the client's map lacks (`partial` in `scripts/generate_guide_rooms.py`) is drawn with the rooms of the minimap for everyone.
- `Walk.absent` decides what the map of a run leaves out: the things to do of another way and the steps whose quest the player has not. A boss left alive on purpose stays on the map, because the group meets him.
- A step may give the width of its close view (`zoom`) where the floor is small, and its `ramps` are drawn in both views.

## The group search in two clicks and the searches that wait (owner, 2027-01-01)

- Owner, after using it in the game: the way to a search "va bene ma non deve essere l'unico modo di arrivarci perché alla lunga stanca", and guildmates with the addon "spesso non si sono nemmeno accorti che cercavamo gruppo"; something to close on purpose, put off when one is already in a battleground, a Dungeon, a Raid or a fight. Approved on images, with "una pulse o simile oltre al numero", off in fights and in Dungeons.
- **Measured before**: five clicks from any page, seven buttons with the joystick; the card went away after 25 seconds, and in an instance it came and was lost.
- **The button is always beside the minimap.** With a search of one's own it is as before; otherwise it opens the quick panel (`GroupQuick`). The first row is what a click is most likely for: a search of the guild with a place for you, then the last Dungeon searched, then the closest to the level. A Dungeon that somebody already searches for is joined, so the guild does not split in two groups of two. The choice stays under the pointer while the list changes.
- **What waits is kept, not queued** (`Groups:offers`): each search with its state (open, joined, later), whether it was heard, looked at and came while busy. It is read again each second, so a group that fills up or closes simply is not there any more, and a `/reload` loses nothing. Older versions of the addon need nothing: all of it is on the client of who reads.
- **Busy is a fight, an instance or any group.** Who is in a group that is not full still gets only the number: a card would ask them to leave it. After that, four seconds of calm before the first card. A fight leaves an open card where it is; an instance or a group takes it away.
- **No timer and no cross** on a search: a cross would leave open whether it was refused. Who wants to join one's own group still goes after its time, because the list in Compagni keeps them.
- **One sound and one flash for the searches that arrive together**, also while another card waits on the screen: who does not look would miss the second. Those that follow an answer were heard already. The sound is the one of its category in Opzioni › Suoni.
- **Who left the game without closing a search** neither asks nor holds its dungeon, though the search stays open for two hours: the card and the number go with the author's presence, and the quick panel starts a new search. One planned for later waits for its author.
- **A place for the player** (`fittingRoles`): with the roles they chose, otherwise with those of the class. When only another role of the class is free, the answer carries that one.
- The same person, the same kind and the same activity within thirty minutes: the answer to the first holds, without a second sound. Who had joined the first is asked again, because their answer went with it.
- "Per oggi" ends at six in the morning of Rome: who plays after midnight is still in the same evening.
- `FlashClientIcon` only asks Windows for attention and does nothing when the game is in front.
- **NOT RUN** on Forever.

## The quick group search as a Looking for Group (owner, 2027-01-02)

- Owner, on a screenshot: "«Tutti i dungeon» e «Altre ricerche» non sembrano cliccabili", larger if needed, and "dev'essere una sorta di looking for group". Approved on a before and after image. It supersedes the look and the three rows of the entry above, not its rules.
- **The shape is the one of the game's own window** (458 by 535 on Forever): the roles large on top with a box to tick, a list with name and levels, the large button at the foot on the right. Ours is 420 wide and about 500 high.
- **Every Dungeon is in the list**, so there is no link to a longer one: "Del tuo livello" and "Tutti" choose what it holds. The order is as before: the last one searched, those with something for the player, the closest to the level.
- **The searches of the guild stand apart**, two at most: among the dungeons a request for a quest looked like a dungeon, and there the gold button does something else. What is left of the list gets shorter, so the window hardly grows.
- **Nothing moves under the pointer**: while it is on the window a new search shows on the row of its Dungeon, and finds its place in "Cercano adesso" once the pointer is away.
- **A word that does something has a box.** Two gold words side by side read as titles. The link that ends the silence is a button too.
- A Dungeon that the client lists as one while we have its wings takes the picture of one of them.
- **NOT RUN** on Forever.

## One name for the guide: Guidami (owner, 2027-01-01)

- Owner: "ogni ricorrenza di Seguimi chiamiamola Guidami". The player never reads "Seguimi" again, in the older notes of Novità too.
- Where the two stood together the name says what for: "Guidami nelle professioni" and "Guidami nei Dungeon" in Opzioni and beside the minimap. Each keeps its own switch and its own button.
- The code, its comments and the older entries here and in CHANGELOG.md still say Seguimi for the guide of a dungeon (`DungeonWalk`). A test (`tests/search_words.lua`) keeps the word out of the texts; only the search knows it.

## The size of the window of Guidami in a dungeon (owner, 2027-01-01)

The owner found its least height too large, and asked for a window wider than tall, for content that adapts to a smaller one, and perhaps for a map to hide and open again.

- The height chosen with the corner is a ceiling, never a minimum. Without one the window is as tall as its content, as before.
- `Window.choose` takes the parts one by one in order of importance (`DungeonWalkHudLayout.lua`). The quests and the advice come before the map: almost half of the advices say what to do first or what not to do. Words never shrink and nothing goes in silence (the «!»).
- What appears by itself stays within the ceiling; what a button opens (Mappa, Strategia, Tappe) may pass it, for that step only, and never changes the size chosen.
- The map has one button, always among the others. A cross on it was tried and left out: it looked like the one of the window, and B of the joystick pressed it.
- The map of the road and the drawing of a fight are remembered apart (`unmapped`, `unplaced`). Closing one that was there only because its button was pressed remembers nothing (`peeked`): in a larger window it is there again. A ready shape brings both back, since its words say where the map is.
- The corner gives the height of the step alone: not that of the lines under the wheel, of the folded window or of a list. LB and RB of the joystick do nothing where the step is not shown.
- The ready shapes are the only way to a size with a joystick, which cannot drag the corner.
- The parts for any guide window are in `GuideWindow.lua` and speak of a figure, not of a map.

## The window of Guidami for the quests (owner, 2027-01-01)

The owner asked for what is needed to do the quest, short and clear, prettier, and resizable. Approved on pictures (two rounds: in the first one the name of a quest read as an order).

- The first line is always an action with its number, then who or what, then «Missione: name» with the yellow sign. A name of a quest never stands alone.
- The preparation looks at every quest of the round, not at the next one, and only before the first journey: once in the zone, skipped or answered, it does not come back. The choice between buying and farming is the player's, so there is no advice, only the price and its age.
- What lies in the bank is another matter (owner, 2027-01-02: several Morrowgrain in the bank, "non me lo segna, né mi ha detto di prenderli quando ero in città prima a Tanaris"). The preparation was over once in the zone, and the window never looked at the bank. Now `Pack:passing` proposes it at any moment of the round within 400 yards of a banker, or anywhere in a capital; nobody is sent to a bank from afar. **Salta** leaves those items there until the round is over. The count of the quest stays the one of the game, and the window adds «In banca ne hai N». When the client does not count the bank from afar, the last time it was open holds.
- What can be traded is what the data marks as goods or what has a price, unless the client says that it binds when picked up; until the client has loaded an item, it is not named. An item to be used that is missing is not named: only the quest gives it.
- The arrow goes to the bank or, after **Lo compro**, to the auction house: until the player has chosen it stays on the way to the zone. Only the auction houses of the Horde: the neutral ones are another market, with other prices.
- Two quests may ask for the same item, and the client counts those in the bags for both: what is missing is the sum.
- The window never grows past 600 or 72% of the screen: the preparation shows as many things as fit (the pages of Stranglethorn are 15) and the others come as these are answered.
- Cloth, metals and gems are in many chests and veins: no single one is named as the place to have them (`generate_quest_details.py`).
- In a low window the parts go in this order: reward and what comes after, what is done meanwhile, the map, the steps, the other things to do here (a line with how many), the large figure, the quest and what follows. What not to take becomes a line with the count, never nothing.
- The figure is `PlayerModel:SetCreature` on the bare ground of its square, never over a picture (owner, 2027-01-02: "carina l'animazione però non con sotto quelle spade"). The icon comes back when the client refuses the figure or has not loaded it after two seconds (`Sheet.patience`).
- What is wanted of the enemies has its own sign under the name (owner, same message): swords and «Basta ucciderli», or the item and «Devono lasciarti gli oggetti». Nothing for what lies on the ground or is sold. In a low window only the picture is left, before the action.
- The look of this window is left to us as long as it stays easy to use (owner, same day: "puoi personalizzarla come meglio credi mantenendo un buon UX"). A warning for enemies with similar names was offered and refused.
- Instructions are written by hand, at most three steps and one warning, and only where creature, item and count do not say enough.

## Floors one over the other in one map (owner, 2027-01-02)

The owner did not find the way to Highlord Omokk clear, with a screenshot where the minimap could be compared.

- A way that crosses floors within one step, without a name of a room to tell them apart, is drawn on one map made of rectangles of each floor (`PATCHES` in `scripts/generate_guide_charts.py`): all of it is seen at once and nobody has to press a button halfway. The other choice, one step for each floor, would have waited for a click.
- The way is drawn with arrows that move, as the owner had asked for the maps of the guides.
- Where the player stands cannot be shown: the client gives no position inside an instance. The green ring is where the way of the step starts.

## Room in the journal (owner, 2027-01-02)

The owner asked whether Missioni says what to abandon, and said yes to having it at any time. It is a chapter of the page, not a window, so mouse and joystick find it in the same place.

- **Order**: the experience the quest still gives, more when part of it is done, plus that of the quests it opens (three on, those the addon knows), half when it takes a group. By its own experience alone the first places went to the first step of long chains: 247 of the 1,255 quests of the Horde under 60 open others that give three times as much or more. No single quest is called useless: the player sees zone, progress and worth, and chooses.
- **Never listed**: what `Plan` already protects at the end of a round (class, dungeons, chains, useful rewards), the quests the addon itself sends the player to whatever they give (`Facts.serves`: keys, accesses, special rewards up to their last level, specializations, ranks of a profession and every quest that asks for one), those of a standing that is followed, those whose reward the client has still to load, what is ready to hand in, the round under way, what was answered with **Tienila**, and quests whose experience is not known.
- **One at a time**, after a question with what is lost. `Tours:drop` is the only way to abandon, for this page and for the window of the round: it checks again that the quest is in the journal and unfinished, that the client allows it and that there is no fight. Half a second must pass before the answer, or a double click would give it.
- Without the limit from the client, 40.

## Fewer steps of Guidami that wait for «Fatto» (owner, 2027-01-02)

- Owner, at the door north of Dire Maul West: "non va avanti in automatico?", and then, to the proposal of using rooms and enemies or joining the road to the boss that follows: "certo, cerca di farlo funzionare così".
- **What can tell**: in an instance the client hides the names and the IDs of creatures, and gives no position. Left are the room, the start and the end of an encounter, an item, a quest handed in and some of what creatures say. Dire Maul, Blackmaw Hold inside, Krol'dok and Onyxia's Lair have no useful room, so their roads are joined to the boss.
- **A road (`walk`)** is not counted nor listed. `Walk.plan` gives with it the step it leads to and its caption, both shown because nothing tells when the road is over. «Avanti» turns the map, and forgetting it costs nothing.
- **The start of the fight** closes the roads to that boss and the things to do in his `proves`, never another boss. They are noted as guessed, and «Indietro» opens them again. An item closes them only when it is found during the run.
- **A pylon left behind** is passed over, not done: the steps show it, and the advice at Immol'thar says to look there when he cannot be hit.
- **Still by hand**: what is really to be done where no boss follows or a quest asks for it (Annora, the prisoners of Blackrock Depths, the eggs of the Rookery, the chest of the tribute).

## One «Indietro» for every inner page (owner, 2027-01-02)

Owner, from the page of a map: "Comunque da qui come vado indietro?". The picture before and after was approved the same day. It replaces "One way back" of the eleven refinements.

- **One place**: the start of the bar, with words and a border. The links of the single pages (`Theme.pageBack`) are hidden in the window while the bar stands for them, and come back with the joystick and in the window of the rehearsals, which have no such button. Where the page repeats the title of the link, it moves up into that row. A card that covers a list only in a small window keeps its link, and the button does the same.
- **Where it leads**: first to the page one came from, when nothing else was opened inside the new one since; then out of what is open, by the link of the page; then a step up the path. It is the rule B of the joystick already had, with the same memory (`GamepadTrail`).
- **What is no step**: the menu and the tabs are a new beginning. Going up the path or to a page already walked goes back to it and forgets what came after, so Guida and Bottino never make the way longer. A page holds one thing at a time: what it had before is not there to go back to.
- **The path**: gold is what leads to a page. The name and its list are two buttons, so the entry "Vai a" of the list is gone.
- **The tab of the open page** works while something is open inside: who came from Panoramica straight to an event would otherwise have no way to the calendar.

## Words of a form left with B (joystick, 2027-01-02)

- B goes one step back and must not ask, so a form left with B forgets nothing: `Form.unsent` keeps the words of a **new** form until `Form.sent`, for the session only and never saved.
- Only what was typed comes back (title, description, prize, notes). Days and numbers start from now, because an old hour would be wrong. An order gets its notes back only for the same item.
- A form opened from a button that already says what it is for (a dungeon, a guild raid) keeps its own title. What is being changed has the words of its record.

## Raids of the guild: who can enter, what each one has, how the evening went (owner, 2027-01-02)

Owner, on the pictures: "Sì, tutte e tre", and then "intanto sviluppa, poi facciamo i test". These are 1, 2, 7 and 3 of the same list. Nothing here has been seen in the real game: where the client does not answer, nothing is shown.

- **Each character speaks only for itself** (`EntryShare`, in its profile as `combat.entry`): how far it is on the way to each key and amulet, whether it has the item, the Raids begun this week. Yes or no, never where the item is. Nobody deduces it of another: who has an earlier version is «accesso non noto», in no number of those who can or cannot.
- **«Già impegnato»** is only who began that Raid with others, in a week that ends after the event begins. Who killed a boss with at least half a group of the guild goes on with the same evening. `GetSavedInstanceInfo` lists also Raids that are over or extended: a line that does not hold counts for nothing.
- The number of the Raid begun (its second value) travels too, and no page uses it yet: two groups of the guild in the same Raid have two numbers, and who began with one cannot enter with the other. It is there for the day of the parallel rosters, because a released version would drop a longer row.
- The amulet is personal only for Onyxia. For The Barrow Deeps one Brooch in the Raid is enough, and only for the last bosses, so nobody is «senza». Hyjal Summit asks for nothing.
- **The window at the door** comes once for each event and does nothing to the group. Who the client hides counts as of the guild: better no window than a wrong one.
- **The report** (`RaidReport`) belongs to an event, or it is not written. Two stories become one with the same rule for all: the most tries, the earliest fall, everybody seen. Accepted only from who says to have been there. Of who is not of the guild only the number; who had said «Ci sono» and was not there is named to who organizes, without a word on it. The loot is not sent again: who was not there has no such block. No damage or healing, ever.
- Who logs in when nobody of that Raid is in the game asks in vain, and asks again when one of them logs in. What was to be told before going back in waits again at the exit: everybody comes out together, and one speaks for all.
- **Bags and repairs** (`RaidCheck`): nobody can read what others carry, so each client reads its own character, never inside an instance, and tells three outcomes: the worst piece in hundredths, a potion or elixir yes or no, a food yes or no. What is in the bags and how many stays on the client. This is as far as the rule "never transmit bank or inventory" goes here, and it was written so in the project the owner approved. What was not read is neither shown nor sent: never «manca» for something unknown.
- It is told only by who answered «Ci sono» or «Riserva», from an hour before to a quarter of an hour after the beginning, again only if it changes and at most every five minutes, and forgotten after. Who organizes and was away, or in a boss fight, says from when it has heard nothing, and only who spoke since then repeats it.
- **What counts as a potion, an elixir or a food** is chosen by class and role together: a healer does not need attack power, a Warrior no mana. A Druid, a Shaman, a Hunter or a Paladin who does damage may be of two kinds: one thing of either is enough. Scrolls, bandages, oils, stones and runes are left out.
- No Raid asks for its own protection potions here: our guides do not name any. When they do, the row is the place.
- The words are facts («un pezzo al 34%, nessuna pozione»), never «non pronto»: a piece at 34% can enter a Raid. The word «pronto» belongs to the rule of who is ready for a Raid of ten.
- The active bonuses are not checked: the client may hide them, and before the door they are not there yet.

## Four small functions from the list of what was missing (owner, 2027-01-02)

Owner, on a list of nine functions: "Mi piacciono tutti tranne il 9 che poi lo gestiremo a parte". These are 5, 6, 8 and 4; no new page for any of them.

- **Who can make an item** (`MakersTooltip`): everybody whose shared recipes make it, not only the registered artisans, as Cerca does: the line says who knows, and how to ask is between them. Read a slice at a time and at most every twenty seconds, because at the login the profiles come one after the other. It never asks anybody for a profile.
- **Milestones** (`GuildDiary`): only 60, a profession at 300 and the first time the guild finishes a Raid, found by comparing what this client saved with what it reads. The first reading of a member, or of one profession of theirs, is only the starting point: who joins at 60 has reached nothing here. A Raid counts with at least two guildmates; a client that later hears of an older one takes the milestone away. Limit accepted: profiles carry 30 days of runs, so a Raid finished before then by somebody whose profile never arrived could be told as the first.
- **Complimenti** is always a click: one line, once for each milestone and client, one of four sentences at random. Nobody is asked to congratulate themselves: one's own milestone, or that of an own alt, has no button.
- **Who came and who left**: kept on every client, as the guild roster is there for all, but shown only in the Quadro to who already sees it. 180 days, nothing travels, and it goes with the guild's data when the last character of the player leaves the guild. A member has left when missing from two complete lists at least a minute apart. A list does not count when a member of it cannot be read, when the game says the guild is larger, or when more than half are missing. The day is often known only as an interval, «tra il 2 e il 4 gen», and for who was there at the first reading there are no days in the guild.
- **Crafts with a wait** (`CraftWaits`): `C_TradeSkillUI.GetRecipeCooldown`, in the player's own open window and after a craft. No list is needed for Forever's own recipes (Transmute: Legionite): when the window opens every learned recipe is asked, and one with a wait of an hour or more is kept. «No wait» never ends a wait already read, because the client can answer before it is ready. Each recipe keeps its own time: waits that transmutes share are not worked out. Shared as `combat.waits`, one `W` line for each recipe from `rolesLine - 500` down, twenty at most; only for the professions in which the player is a registered artisan. The lines from `- 400` to `- 499` belong to `EntryShare`.

## Who is ready for a Raid of ten (owner, 2027-01-02)

- Asked when a member is "pronto" for a Raid of ten, with our advice of level 60, access and enough equipment, the owner answered "per adesso solo 1", the first of three questions. The other two, `!sr` for outsiders and a cap on the Scaglie of artisans, wait.
- **One rule** (`RaidReady.of`), for every page that says «pronto». The week already taken is another question (`EntryShare.state`), and so are bags and repairs.
- **Enough is a different share for each build** (`PreRaidData.enough`), our choice: ordinary pieces of level 50 to 60 are worth from 30% to 90% of the pre-raid list depending on the build, so one number for all would call every healer druid unready. Estimated offline (REFERENCES.md, "Enough for a raid"); to be corrected with the real numbers of the guild.
- **What is not known is never missing**: a third state, counted apart.
- Shown only for events of at most ten places: the owner decided nothing for the larger Raids.

## Rosters made by the officers (owner, 2027-01-02)

- Owner: "si crea un roster, le persone si propongono, gli ufficiali accettano. Magari nel roster possiamo fare in modo che le persone possano dichiarare quando potrebbero essere liberi in questa settimana", and "in futuro ci saranno più roster paralleli che fanno certi tipi di content". Approved from pictures ("Sì, sviluppali"), several from the start. It replaces the roster where everybody entered by themselves. What follows beyond those words is our choice.
- **One roster does one thing**: a Raid or the Dungeons at 60. Each has other seats, another access and another lock. Another content is another roster, which can start from the members of this one.
- **Who may create raids decides**: makes, changes, closes, accepts, adds who has no addon and takes away. «Lo guida» only tells whom to ask.
- **An evening and a hour, not a yes to a roster**: each one says on which of the next seven days it is free and from when until when, once for every roster. What was never said reads «non l’ha detto», not «non può». The evenings of always count until said otherwise («di solito») and ask for one word a week, only of who is in a roster or asks to be. Before the first confirmation a click is the usual evening.
- **The three evenings are computed, not chosen by us** (the owner asked): those of the next seven days when most of who is accepted is free, and the page says so. Any other day is one click away.
- **An evening has an hour**: the one that fills most seats, the earliest when they are equal. Only who can stay for the whole time counts: three hours for a Raid, two for a Dungeon. Today is not proposed any more once its hour is gone.
- **A proposal never lets anybody in**, and only who leaves cancels what an officer accepted: who asks before hearing that it was let in stays in. Who leaves and asks again is accepted again.
- **The officers repeat who left**, for thirty days, with who is in and who asks. An officer who was away then would still have the name among those let in, and a player who goes on from another computer, where nothing of it is saved, would lose what was asked there or be in again at the first click on an evening. What was said from any computer of the player holds, the later moment of each thing.
- **«Più avanti», never a refusal**: who still lacks level, access or equipment goes there by itself and comes back by itself; an officer can also put somebody there. The person reads what is missing, never that it was set aside.
- **«Accetta i pronti» only for ten seats at most**, because the owner decided what "pronto" is only for a Raid of ten. For larger Raids level and access are shown, the equipment is not judged.
- **Busy is who has a seat** in another event at those hours. Who is in its queue, or answered «Forse», stays free. Two answers «Ci sono» at the same hours are not prevented: the player chooses which to keep.
- **Two events of the same Raid**: the one made from a roster belongs to it; one made elsewhere goes to the only roster of that Raid or, when they are more, to the one the officer picks. Without a pick it belongs to none, and has a row of its own under the rosters that opens it.
- **Two rosters of one Raid in the same week**: who began it with one of them cannot enter with the other, and the page does not say so yet: a lock begun with the guild counts as free for both. The number of the lock travels already (`lock`, EntryShare.lua). When it is used: a member is free only for the roster whose group has that number, the one that had a date in this week of the Raid, and busy for a roster that has not begun yet.
- **The characters of a player** share the evenings only on the computer of the player. Nothing that is sent tells that two characters are of one person, so the time when the week was said stays there.
- **Carried over**: the members of the roster of 3.148.0 can be taken into the first new roster, with their evenings. An earlier version does not see the new rosters.
- Simulated tests only: **NOT RUN** on Forever.

## Merchants of a feast (owner, 2027-01-02)

Owner, at 290 in Leatherworking, an hour after Winter Veil: the merchant the guide sent to was nowhere to be found. Our reading, not a request in words: the guide must not advise what nobody sells today.

- What exists only during a feast is in `season` of each guide of `WorldEventGuides.lua`: merchants by name, items, quests and containers. A merchant's name is enough, because patterns unknown to our data come from the windows members open and keep only who sold them.
- While the feast runs the recipe competes like the others, and the page and the window say until when. Once it is over the price seen stays saved but counts for nothing: another recipe is advised, unless somebody auctions the pattern. A step already begun gives way too, as long as its recipe is not learned.
- Supplies sold only there (Holiday Spices, Holiday Spirits) have no merchant out of the feast, so their dishes need the auction house.
- Without the time of the realm a feast counts as over: a trip for nothing is worse than a recipe less.

## World of Tools 1.4.2: who does what (owner, 2027-01-02)

- Owner: go over all its functions again; for each one we use, have our own that takes its place where it is missing, and a better one; advise turning on or off what gets in the way of ours, as Gear+.
- **Read for compatibility only**: saved settings, the public interface, the place list and the prices. What its tools do comes from its public release notes. No code, text or layout is taken: its license forbids it.
- **From 1.3.9.1 to 1.4.2 nothing we use changed**: `auctionData` with its server keys, the hand-over of a map place, `arrowWorldPin` and `wayList`, `WorldOfToolsAPI` version 1 and the corner of the quest details.
- **Each one has ours**: prices (own reading, guild, merchants, bait removed), arrow, map with a strip of words, the button on the client's quest details. The arrow was the weak one: on another continent it named the zone and nothing else. It now leads to what to take first (`Journey`, already used by the quest rounds). In the zone of the place, or where the client hides the position, it is as before.
- **Its settings can be changed by us**: an addon may write the saved variables of another, and World of Tools reads most of its own each time. There is no function for it, so `ToolsOverlap` writes only names that exist with a true or false value, in the settings in use (account, or character with its `useChar`), only after a press, and keeps what was there to put it back. Turning a whole tool on or off, and the names on its arrow (`arrowTomTom`), count from a `/reload`.
- **Two numbers for one piece, two windows in a dungeon, two next steps in a profession, two guides that move one arrow**: those are the overlaps. Left alone: what opens only when asked (its journal and lists), what we use when it is there (arrow, map, prices) and the arrows of its bags, where we cannot draw.
- Never taken away without one of ours: the hints on the loot roll and the panel beside the character stay until Viperium has its own.
- Simulated tests only: **NOT RUN** on Forever.

## Gear+ inside Viperium (owner, 2027-01-02)

Owner: "Gear+ che vorrei integrarlo direttamente nel nostro addon con i nostri pesi"; on the pictures, "Sì, tutto": the panel beside the character, the line under the roll, the sign in the bags, in a trial first. Supersedes the last two points on Gear+ of the section above.

- **No second calculation.** The panel (`GearBeside`), the line (`RollHint`) and the arrows (`BagMarks`) say what Equipaggiamento, Percorso BIS and the item tooltips already say: the same numbers, from the same functions, in slices.
- **One arrow for each place, not on every better piece**: three better helms would ask for a choice the addon has already made.
- **The percentage of the panel** is that of the Percorso BIS, from level 60, where there is a list. Before, the panel says only what improves the character now, without a percentage: there is no set to be near to.
- **The roll says who needs it more, never who should have it**: the gain of the members of the guild in the group is worked out from what they share already. Nothing is sent, and who has no Viperium is not guessed.
- **Nothing is written on the frames of the client.** Ours are made outside and put beside, or on a button of the bags; only `hooksecurefunc` and `HookScript`. With the joystick they are not made at all (docs/ADDON-RULES.md).
- **The weights for Backpack+** go in its own list of scales, under the name «Viperium» and the build, and the one chosen before is remembered for each character. Its list holds 20: with no room nothing is added and its arrows stay as they are.
- **Gear+ is turned off only by a press**, in Opzioni or in the panel, for what overlaps: numbers, roll and panel. The rest of that tool stays. Until the choice the panel of Viperium is only a small button, so the two never stand one on the other.
- Simulated tests only: **NOT RUN** on Forever.

## A small arrow (owner, 2027-01-02)

Owner, on the picture of the arrow in its box: "facciamo qualcosa di poco invasivo tipo quella di world of tools".

- **No ground, no cross, two short lines** with an outline, so they read on any land. What to take first takes the place of the destination, which is in the tooltip: it is what one looks for at that moment.
- **Only the arrow takes the mouse** (`SetHitRectInsets`): around it the clicks go to the game. Without a direction (in flight, on another continent) there is no arrow and the words take it.
- **A right click takes it away**, and the tooltip says so. With the joystick it is RB, never X, which does not undo.
- The arrow is the picture Viperium already had. Nothing is taken from World of Tools.
