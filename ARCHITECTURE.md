# Viperium — architettura tecnica

## A1. Struttura e dipendenze
Separare runtime installabile `Viperium/` da documentazione, test, script e riferimenti. Il TOC è il manifesto esplicito dell'ordine di caricamento; ricavare Interface e compatibilità dal client Forever, non indovinarli. Namespace unico, niente globali accidentali; moduli registrati con lifecycle Initialize/Enable/Disable interno, API pubbliche minime, adapter Blizzard, servizi puri e UI nativa. Dipendenza UI → servizi applicativi → dominio → persistenza/trasporto attraverso interfacce; eventi interni tipizzati e unsubscribe. Evitare framework e livelli senza utilità. Ogni modulo ha responsabilità, schema, operazioni, test e stringhe itIT. Core disponibile prima dei moduli; caricamento UI e scansioni onerose differiti.

## A2. Persistenza e autorizzazione
SavedVariables account-wide con schema versionato (`ViperiumDB`, schema 2): `local` (preferenze, statistiche, inventario/banca cache per GUID, snapshot dei propri personaggi, registro tecnico per personaggio), `guilds` (partizioni per identità gilda/region/ruleset verificabili), `migration` e diagnostica locale. `ViperiumDebugLog` e `ViperiumTestReport` esistono solo nelle build di debug. Il namespace di prova `PilotC` della linea 2.31 non è stato importato. Usare GUID ove disponibili, nomi completi normalizzati solo come fallback; non assumere ID nativo della gilda sempre disponibile. Niente serializzazione di funzioni. Separare stato derivato e cache dai dati autorevoli. Backup prima di migrazioni distruttive; versione futura sconosciuta => sola lettura. Non scrivere dati di test nel DB reale.

Autorizzazione a tre stati: UNKNOWN, AUTHORIZED, DENIED. Verifica nome gilda normalizzato e hash SHA-256 fornito dal committente, nessun nome in chiaro nei file distribuibili. UNKNOWN blocca trasmissione e scritture condivise; richiedere roster e riprovare con backoff. DENIED a seguito di conferma, non semplice nil. Un alt non appartenente non può leggere dati gilda ma non cancella la partizione di altri alt ancora membri. Cancellare dati e code attribuibili al personaggio uscito; eliminare partizione completa soltanto quando non restano personaggi autorizzati conosciuti o il committente conferma. Non attribuire a un alt autorizzazioni senza prova di associazione; privilegiare l'inoltro delle sole snapshot proprie. SavedVariables su disco al logout/reload, non cancellazione remota garantita. Conservare preferenze/statistiche private.

Permessi: mappa configurabile di capability a rank, pubblicata soltanto dall'amministratore dell'addon (nome esatto in `Base.lua`, risolto nel roster verificato; vedi "Addon administrator" sotto). Non confondere rank index con nome o identità permanente; gestire cambi di roster. Controllo anche lato ricevente. Configurazioni versionate per revisione; insieme chiuso di capability, nessuna escalation oltre la configurazione. Roster assente o incongruente => quarantena/richiesta di verifica per operazioni privilegiate. L'autorità storica di operazioni inoltrate non è dimostrabile crittograficamente: assumere cooperazione dei client, tracciare origine e relay, verificare quanto possibile; non promettere protezione contro client modificati.

## A3. Protocollo

The 2.0 release envelope carries the sender's declared numeric version and mode on every data packet. `Core` checks the major and effective minimum before dispatching to feature codecs, including policy, relays and debug-network packets. The existing inner schema and its validations still apply. The small, separate `VIPERIUMVER1` guild presence packet crosses major boundaries so native clients can learn about a required upgrade. Its version and mode are self-reported. Only the addon administrator's direct roster-resolved `V2` presence changes another client's release policy. It carries a revisioned floor record, so the latest decision wins and the floor can go down as well as up. The compiled floor stays a lower bound; the latest record is retained in the verified guild partition. Clients suspend the addon on receipt or on a subsequent login once their effective floor excludes them. A suspended client stops listening and resumes only after an upgrade. The protocol relies on the native sender and existing receiver-side permission checks. Client code and self-reported metadata provide no build attestation.
Usare `C_ChatInfo.RegisterAddonMessagePrefix`, `SendAddonMessage`/`CHAT_MSG_ADDON` se confermati nel client. `GUILD` per entità pubbliche; whisper a membri verificati per snapshot mirati e ordini personali/diagnostica riservata. Nessun invio automatico di messaggi visibili in chat. Prefisso corto e versionato; verificare limiti e throttling effettivi in Forever. Librerie candidate AceComm, ChatThrottleLib, LibSerialize, LibDeflate, AceDB (scegliere solo necessarie). Frammenti con ID, indice, totale, checksum non crittografico se utile, TTL, limiti dimensione/numero e decompressione; non eseguire codice ricevuto. Validare tipo, schema, range, stringhe, mittente, capability e stato. Proteggere da replay e abuso di risorse. Code prioritarie (stati ordini/eventi > profili > snapshot), debounce, rate limit, backoff e cancellazione all'uscita. Nessuna scansione per frame.

Envelope logico: protocolVersion, operationId (unico, ad es. GUID + sessione + contatore persistente), entityType, entityId, operationType, revision/baseRevision, timestamp (server), actorId, payload, eventuale correlationId. Il mittente diretto deriva dall'evento Blizzard; non fidarsi di actorId dichiarato per azioni dirette. L'inoltro di storico da peer non può provare autenticità di origine: distinguere operazioni dirette e replica, verificare owner e metadati, evitare escalation da snapshot, documentare threat model. Timestamp non è prova causale. Conservare revisioni e dipendenze sufficienti a ricostruire ordine; dedup per ID. Evitare sovrascrittura dell'intero DB ricevuto.

Presenza: un HELLO per sessione e una risposta WELCOME per peer (vedi "Guild presence and traffic"); i moduli usano richieste mirate, snapshot, ACK applicativo per operazioni critiche e retry con limiti. Peer scelto con jitter e soppressione risposte duplicate; trasferimenti grandi whisper. Convergenza eventuale; nessun ufficiale online necessario per operazioni ordinarie. Nessun recupero se tutte le copie pertinenti sono perse. Non dichiarare sync completa se nessun peer disponibile. Snapshot e delta idempotenti, tombstone per cancellazioni/scadenze (non resuscitare record), retention definita per tipo. Non eliminare eventi per futura valuta. Versioni addon/schema/protocollo separate; negoziare compatibilità, isolare scritture di versioni incompatibili.

## A4. Conflitti e ordini
Snapshot profilo per categoria: proprietario della rilevazione, observedAt e revisione; un alt inoltra senza alterare observedAt. Unknown non cancella dato noto. Per profili scegliere rilevazione proprietaria più recente, tie-break deterministico. Iscrizione: ultimo intento valido del partecipante; eventi: revisioni autorizzate organizzatore/moderatori. Ordini: macchina a stati con baseRevision, assegnazione (claimId), mittente e vincoli. Due claim sulla stessa revisione: ordinare deterministicamente con timestamp server dichiarato e operationId; nessuna pretesa di first-arrival globale. Preferire conferma esplicita del richiedente se disponibile; claim provvisorio finché non confermato e avvisare prima di scambiare materiali. Conflitti tardivi non devono annullare silenziosamente una consegna reale; conservare evidenza e segnalare riconciliazione. Non promettere consenso definitivo con client offline. Una sola assegnazione effettiva per ordine/revisione; rilascio e annullamento non possono resuscitare stati terminali; modifica scadenza versionata. Quantità parziali tracciate e deduplicate. Scadenza in base a server time, valutata localmente anche dopo offline.

Ordini personali realmente mirati: solo richiedente e destinatario/assegnatario, copie locali presso loro e alt autorizzati solo se associazione verificata e opportuno. Se entrambi offline nessun peer generico può recuperarli; nessuna replica pubblica. Una nuova copia si sincronizza quando il soggetto interessato torna online. Non inviare contenuto privato per future statistiche pubbliche. Gli ufficiali non leggono automaticamente gli ordini privati; per dispute i soggetti possono fornire evidenze volontariamente.

## A5. Adapter e motori
Adapter per roster, identità, eventi, item, talenti, professioni/ricette, quest, equipaggiamento, bag/bank, trade, mail, loot, combat, time played, map/zone, party. Registrare capacità supportate per build, degradare con messaggi chiari. Non usare API protette in modo non consentito. Tutte le operazioni reali di trade, posta, inviti, crafting restano sotto controllo del giocatore. Riconciliazione transazioni con identità, item/variante/quantità, direzione, timestamp e correlazione; non marcare completato dalla mera chiusura della UI o incremento borsa. Fallback manuale motivato. Motore upgrade deterministico, separato da UI, profili di peso per classe/build/ruolo e vincoli; risultati spiegabili e cache invalidata sugli eventi. Motore ricette riusa dati canonici e indici, non trasmette inventario completo.

## A6. Eventi e performance
Registro di finalizzazioni con ID immutabili e correzioni per futura valuta; nessun saldo in 1.0. Punteggi di singola competizione separati. Usare snapshot/compattazione per dati operativi, preservare tombstone e finalizzazioni secondo retention. Testare costi su gilda piccola e simulazione di almeno 100 profili, senza fissare budget numerici non misurati: misurare memoria, CPU, byte, durata sync, code e tempi UI. Batch, elaborazione distribuita su frame a budget, evitare scansioni globali ripetute. Dashboard/eventi/notifiche reattivi; silenziare popup in combattimento.

## Runtime module boundaries

The debug package can request a bounded collation of observed counters using `LiveCheckShare`. Requests use an individual addon whisper validated against the addon administrator in the verified guild roster. The active capture is scoped to the tester character and guild, expires after 45 minutes, and shares enumerated diagnostic counts and timings. Raw logs and gameplay data remain local. The operational packager excludes this module and its debug dependencies.

| Area | Responsibility |
|---|---|
| `Main` and `Core` | Bind client events and coordinate authorized sessions and feature scheduling. |
| `GuildTransport` | Own the prefix routes, direct-message restrictions and release envelope at the guild transport boundary. Resolve native senders before dispatch. |
| `GuildPolicy` and `Permissions` | Track effective policy and pending edits. Apply the roster and revision rules independently of the UI. |
| `MemberProfiles` and `Profile` | Track observation scheduling, local ownership, peer sources and receipt. Merge observations with their original timestamps. |
| `Platform`, `RosterReader`, `ProfileReader`, `RecipeReader`, and `ContainerReader` | Read native Forever APIs and validate returned data. |
| `Store` and `Private` | Keep the existing SavedVariables structure. Record personal containers and play time in the local partition. |
| `Wire`, `Sync`, `ProfileCodec`, and `ProfileSync` | Encode packets, manage event-driven presence and policy discovery, and pace profile transfer. Profile synchronization uses callbacks for authorization checks, local data and receipt. |
| `UI`, `MembersView`, `ProfileView`, `AdminView`, `MemberDirectory`, and `Commands` | Own navigation, filters, formatting and native widgets, and route player commands to the authorized services. The window shows and refreshes the active page and retains created page state for return navigation. |
| `Theme` | Hold the restyling design tokens (palette, chip and button kinds, text styles, shell sizes) and the shared widget helpers: panels, chips, badges, token buttons, tabs and table rows. `UI` builds the shell from them: banner, rail groups and page tabs above a content anchor that the page views hang below. |

The client persists schema 2. Release 3.0.0 changed the presence and policy packets; the release envelope keeps other majors apart. Profile transport sends exclusively to resolved whisper recipients. The profile codec consumes a whitelist of known observation records. Private data readers feed only the local persistence path.

## Addon administrator

`addon.administratorName` in `Base.lua` names one character ("First Surname"); `scripts/package.py` replaces it from `VIPERIUM_ADMINISTRATOR` after validation. `Permissions.administrator` resolves it with `RosterReader.resolve` in the verified roster, so an ambiguous name, an alt or an absent character holds no power. Every receiver checks that the direct native sender of a policy or floor record is that member.

- **Policy.** The administrator publishes the only policy record kind, `A` (`A|revision|at|-|ranks|caps`). Each caps digit is the lowest role holding a capability (1–6, 0 off), so the administrator can widen or narrow any capability. The capability list is closed and the guild diagnostics digit is ignored: diagnostics and configuration are administrator powers, not rank capabilities. A record wins by revision, then time, then raw text. `GuildPolicy.record` holds the record in force (nil means defaults) and the feature services read it.
- **Stored data.** Native leader (`M`) and deputy (`V`) records saved by 2.x development builds are dropped from the guild partition when SavedVariables load and are no longer parsed on the wire, so the defaults apply until the administrator publishes. The administrator's first record starts from the rank mapping in force. If the administrator leaves the roster the stored record stays in force and nobody can replace it.
- **Transport.** The administrator attaches its record to `P` broadcasts and `W` welcomes. Only the author sends its record.
- **Release floor.** The administrator's `V2|mode|version|floor|revision|at` presence carries the floor record. `/vm minimo <x.y.z>` (same major, not above the administrator's build) creates a new revision; a build with a higher compiled floor publishes one automatically, once per compiled value. A stored floor without an administrator revision is discarded. Other presence formats are ignored.
- **Diagnostics.** Rows of members without the addon, the guild report line, other members' debug versions and remote live-check summaries are shown only to the administrator. A debug role preview hides them, like any ordinary role.
- **Administration page.** The navigation entry and the page exist only for the administrator's own character; other members, and the administrator during a debug role preview, do not see them. The effective role is still shown in Overview and Diagnostics.

## Guild presence and traffic

Presence is event driven and the guild is silent while idle. Measured in the 100-client SIM (ideal delivery, no throttling): idle traffic went from about 740 packets per minute (periodic HELLO every 120 s with OFFER, REQUEST, DATA and ACK, plus a release presence from every client) to zero; a simultaneous login wave from 1775 to about 435 packets (`tests/run.lua` SIM line); one late login costs one HELLO plus one WELCOME per online peer, and the newcomer then knows every peer instead of at most four.

- **Announce.** `Sync` sends one HELLO (`H|nonce`, guild) per session: after authorization or a guild change (a new `Sync`), after a reload, and on a manual search with a 30 s cooldown. The presence packets are `H`, `B` (beacon) and `P` (policy) on the guild channel and `W` (WELCOME) on whispers; nothing else is accepted on `VIPERIUM`.
- **Reply.** A client that has already announced answers a HELLO once per nonce, with a 10 s per-peer cooldown, through a `W` (WELCOME) whisper after a jittered delay that grows with the number of known peers (at most about 24 s). A policy author answers first and attaches its own policy record. With three or more newcomers waiting, one guild beacon (`B` carrying the sender's own announce nonce) replaces the whispers, at most every 20 s, and the author adds its `P` broadcast. A HELLO heard before the client's own announce gets no reply because that announce will reach its sender.
- **Presence.** Every packet that `GuildTransport` accepts from a roster-resolved sender marks the sender present in `sync.peers` (value `math.huge`, kept for existing expiry checks). Presence ends only when the client's own native roster shows the character Offline or OnlineMobile, or removes it. A 30 s grace protects a HELLO that arrives before the roster shows its sender online. No departure packet exists because each client observes the roster itself.
- **Release.** Ordinary packets carry the sender's release in their envelope. Only the administrator sends `VIPERIUMVER1` presence (`V2`): once per session, and again (at most every 30 s) when it observes a member on an older release, including an excluded major.
- **Recovery.** An artisan answers a crafting HELLO with its registrations and orders once per continuous presence of the requester (ten minutes at most), since the requester received later changes live.
- **Versions.** 3.0.0 removed the 2.x OFFER, REQUEST, DATA and ACK handshake and its nonce tag, because no 2.x client is distributed. The release envelope refuses packets from another major.

## Progression, farming and notices

| Area | Responsibility |
|---|---|
| `RewardEquipment`, `RewardEquipmentReader`, `RewardEquipmentView` | Progressione → Equipaggiamento: reviewed catalogue candidates per slot, measured with `Upgrades` and grouped by source; `UpgradeItemDetailView` and `ComparisonPresentation` render the item detail and the shared comparison wording. |
| `RewardExperience`, `RewardAccess`, `RewardDalaran`, `RewardWorldSources`, `RewardEvidence` and their views | Progressione → Esperienza and Attunement: quests to do and turn in, confirmed access chains and reputation sources, from observations of the current character only. |
| `RewardRecipeMaterials`, `ProfessionAdvice` | Progressione → Professioni: rank, next unlock, readable skill-up recipes and materials. |
| `FarmSlicePlanner`, `FarmLeatherworkingSlice`, `FarmZoneMap`, `RewardRecipeMaterialsView` | The Leatherworking farm plan toward the cap and the Guidami route (current stop, vendor point, minimap and world map overlays). Pure planning is separate from the view; no tracking API is written. |
| `Notifications`, `NoticeSession` | Per-character notice history with high, medium and low tiers, category preferences, combat deferral and the offline summary. |
| `TechnicalLog` | Per-character log of technical faults, shown on the Diagnostics page (administrator or debug builds only). |
| `Release`, `ReleaseView` | Release envelope, minimum floor and the "Novità di Viperium" notes of the current major. |
| `DebugLog`, `LiveChecks`, `LiveSurfaceChecks`, `LiveCheckNetwork`, `DebugRole` | Debug builds only: local log, live-check report and the administrator's role preview. |

## Crafting runtime

| Area | Responsibility |
|---|---|
| `Order` | Revisioned transitions, role checks, quantity constraints, expiry and material reconciliation. |
| `Crafting` | Character-scoped persistence, artisan registration and recipe eligibility, order creation, maintenance and retry of pending intents. Methods are split across `Crafting` (storage and lifecycle), `CraftingSync` (snapshot replies, queries and acceptance), `CraftingActions` (claims, moderation, issuer claim selection and application of authenticated intents) and `CraftingDelivery` (mail drafts, delivery evidence and evidence results), all mixed into one service table. |
| `OrderWire`, `OrderTransport` and `FragmentBuffer` | Bounded versioned fragmentation, sender-scoped assembly, expiry, snapshots and targeted commands. `RecordTransport` shares the buffer implementation with its own capacity and transfer keys. |
| `DeliveryReader` and `DeliveryObservations` | Read native partner, slots and mail context. Retain transient suggestions for explicit player confirmation. |
| `CraftingBoardView` and `CraftingView` | Responsive board and recipe selector, registration, order drafts, details and delivery history. `CraftingView` owns the shell, tabs, layout and registration; `CraftingFormView` adds the order draft, material editor and recipe detail; `CraftingDetailView` adds order detail, actions and audit history. |

The `VIPERIUMO1` prefix leaves the 0.2 policy and profile protocols intact. Schema 2 adds optional crafting records inside the verified guild partition. Public order state originates from the issuer and is published on GUILD or sent directly for recovery. Personal snapshots and operation intents require verified whisper routing and matching recipient identity. Claimed revisions are updated by the issuer, with retries of the same base revision and actor. Expiry is derived from server time and terminal evidence is retained. Native transaction observations never apply an order transition.

The order prefix also accepts targeted evidence requests and receipts. The issuer checks the current revision and actor, then records accepted delivery quantities locally with their source. A repeated receipt request can recover the original outcome without changing quantities. Evidence tokens, raw native observations and the local delivery log are excluded from board snapshots. The client collects mail observations only when the complete relevant inbox data is readable. Native observations supply suggestions and explicit confirmation invokes the existing order transitions.

RC.3 correlates narrowly matched native results with the same delivery intents. An explicit draft can populate exact attachments with `MailAttachments`, which validates every slot and can stop for review. A secure observation of the native pickup attempt supplies a candidate inbox position. Receipt confirmation also requires the matching snapshot delta and an outstanding shipment.

`OrderAudit` exposes a revision-bound whisper for recent public movements. The issuer checks the requesting officer's current authority. Each event records its visibility when written, including across conversion from personal to public. `CraftCatalog` reads profile groups independently of order mutations and works with `SlicedSort` to spread large queries over several frames.

The catalogue and order picker require an active registration for a profession still known by the artisan and a learned recipe with an observed output. Catalogue refresh tracks roster changes, registration revisions and relevant profile changes. The order picker groups identical recipe and profession pairs from eligible peers. It uses the best available reagent metadata to prefill the draft. The order service rechecks guild membership, registration, learned output and transferability before saving. Drafts expose optional notes and encode an empty reason.

The 2.11 order board derives completion from full postal dispatch and tracks physical receipt independently. The compatible wire representation keeps the dispatch and receipt counters separate. Ordinary mail associates a confirmed transfer with a single matching order using sender or recipient, item and quantity. A witnessed pickup also uses an attachment snapshot and its delta. Unambiguous multi-reagent receipts are applied through the existing revisioned evidence transaction, one acknowledged entry at a time.

## Equipment comparison runtime

`Upgrade` evaluates loadout changes without client calls. `UpgradeReader` reads item variants, stats, native usage and uniqueness. `Upgrades` builds a loadout from the verified guild profile, caches item metadata, and reuses the comparison for manual queries, known artisan output and post-crafting candidates. `UpgradeView` presents the comparison and hands an explicitly selected offer to the existing order form.

`DruidUpgrade` selects separate Bear and Cat scales. A tank role (declared, or observed in a committed build) selects Bear without talent evidence; Cat needs committed Feral talents. Both scales value weapon DPS at 14 attack power, because Forever form attacks use the weapon's DPS. Bear gives more weight to mitigation. Natural Reaction increases the value of dodge for Bear, since dodges can also generate rage. The loadout caches native rating conversions by local character level; the specific models and the generic melee and tank tables value converted ratings per 1%. Remote comparisons and unavailable conversions use raw rating weights and mark differing ratings as partial below level 60, or for a model weighted per 1%. Since engine 7 a weighted comparison with an unreadable shield block value is partial. Hand coverage is part of the equipment result so a known empty offhand blocked by a two-handed weapon is displayed without adding a second item to the baseline.

`PaladinUpgrade` selects a Retribution scale from the damage role or the observed committed talents. Its weapon evaluation separates DPS from damage per swing for the observed Seal of Command talent. The automatic sources share the class and level armor preference at item measurement. Native usability and remote observed proficiencies remain separate checks. Manual comparisons can show usable armor outside that preference.

The profile exchange prefix is `VIPERIUM-P3`. Recipe rows distinguish readable empty requirements from unknown requirements. Profile and guild data remain in schema 2 and order message formats are unchanged. Native craft observations and computed comparisons stay local.

Profile pages are requested with `V` and use the compact page format with observed specialization fields; the pre-3.0 `C` and `Q` requests and the uncompressed `R` recipe row were removed with the 3.0.0 minimum. A bounded guild `U` packet announces a newly verified artisan recipe using its public profession, recipe and output IDs. Equipment comparison and notice deduplication stay local.

`UpgradeSuggestions` checks private inventory in bounded batches and combines the results with the existing activity snapshot and cached craftable offers. It invalidates local comparisons when the observed loadout or inventory changes. `UpgradeComparisonView` separates the equipped slots from the proposed item and renders weighted and unweighted stat changes. A temporary scoring mode is scoped to the comparison. The guild pages retain the existing crafting and recipient flows.

`GearOffers` sends selected physical equipment variants on `VIPERIUMG1` through the guild transport and durable outbox. The verified sender supplies the record's owner. Each owner and item ID has one revisioned entry. A withdrawal remains in the journal until the original offer expires and protects against replay. Replies come from the author. A complete bag read is required to offer or automatically withdraw a copy. Remote readers score each valid offer locally. All other inventory contents and quantities stay private.

`LoadingView` is a shared native placeholder attached to the section waiting for data. It animates while visible and clears its update handler when hidden. The authorization screen distinguishes incomplete native identity data from denial. Recipe and equipment views preserve completed projections while later reads refresh, and report partial or unavailable data separately.

`BagUpgrade` compares the current character's equipped containers privately by capacity and family. The same view distinguishes bag capacity from weighted equipment points. `UpgradeReader` keeps native modification and effect information beside the original stat vector. `Upgrade` counts readable set pieces before and after replacement. `Upgrades` retains a short local queue for attributed craft results awaiting item metadata.


## Recipe exchange runtime

| Area | Responsibility |
|---|---|
| `RecipeItemReader` | Identify physical recipes, corroborate their taught spell and read native constraints. |
| `RecipeExchangeModel` | Validate compact packets, compute expiry and sort recipient evidence. |
| `RecipeItems` / `RecipeChecklist` | Index candidate physical recipes by profession. Read bounded batches for the selected profession and combine confirmed missing spells with private ownership and explicit guild listings. |
| `RecipeDemand` | Match authorized active requests to transferable copies in private bag or recent bank observations. Persist local acknowledgement by requester and request revision. |
| `RecipeExchange` | Read the private container snapshots, reconcile own wishes and offers, and pace listing recovery on `VIPERIUMR1`. |
| `RecipeExchangeView` | Present the personal checklist, bag list, existing requests, availability and recipient suggestions. |

The recipe prefix keeps schema 2. The journal is scoped to the verified guild and record author. Public records contain one deliberately selected item plus its taught spell, base profession, state, revision and server times. Recovery uses direct authoritative replies. Current builds notify the holder locally; the pre-3.0 `F` hint whisper is no longer read. Raw container content, stack sizes, bank scans and inventory comparisons stay in the local partition.


## Calendar runtime

| Area | Responsibility |
|---|---|
| `CalendarDate` | Parse UTC inputs and compute calendar dates and browse ranges independently of the PC's zone. |
| `CalendarEvent` | Validate full event snapshots and deterministically resolve seats from RSVP and organizer revisions. |
| `CalendarWire` and `RecordTransport` | Carry bounded checksummed snapshots and direct actions on `VIPERIUMC1`, pace traffic, and recover missing data directly from verified sources. |
| `Calendar` | Apply guild policy, persist events and enrollments, associate co-organizers, schedule reminders and request explicit party invites. |
| `CalendarForm` and `CalendarView` | Provide Italian native views, editing, enrollment and composition controls. |

Schema 2 persists calendar records in the verified guild partition and reminder preferences locally per character. The sender supplies its own versioned RSVP directly. Only the organizer, scoped co-organizer and officers with the relevant capability can update an event or select the lineup. Seat selections target one signup revision. No earlier module needs a protocol or data migration.


## Guild activity signals

`SignalModel` validates four signal types and determines dashboard and notification eligibility. It derives separate battleground and World PvP categories from the stored PvP activity. `SignalReader` reads the native journal, map and dungeon catalogue. `Groups` manages publication, withdrawal, local matching and expiry. `GroupsView` offers named selection, optional time and roles, and the level or experience explanation. `DungeonDraftView` owns the dungeon form’s role cards and bounded pool of scrollable catalogue rows. `PvpDraftView` shows battleground brackets and availability or the optional World PvP zone. Each dungeon member may share or retract their own interest through a revisioned record tied to the active listing. Organization and chat remain player actions.

`SignalWire` uses the common bounded record framing on `VIPERIUMG2`. Direct snapshots belong to the verified sender, use durable outbox retries, and supersede any tentative copy. `SignalCopies` asks at most two recently verified peers for a small batch of scheduled signals from offline authors. Copied records appear with provenance. They stay in memory and trigger neither a popup nor further relay. Schema 2 retains the old group history for finalization backfill and stores new signals in `guild.signals`.

Questing shares a coarse zone and a bounded set of active quest IDs only after the author's explicit opt-in. Recipient matching is local. The service refreshes changed questing signals at most every 30 seconds, coalesces native reads and uses the existing guild-wide send budget. Withdrawal records expire alongside their original signals.

The debug build includes a session-local guild role preview for the addon administrator. The role shown by the UI and the displayed permissions can be previewed. Authorization of state changes, the guild policy and packet validation use the native roster.

## Personal activity suggestions

`ActivityReader` reads quest rewards and known spells through the native client. The optional, independently installed QuestieDB supplies class requirements and explicit next-quest links. `Activities` reuses `Upgrades` and the dungeon matcher in `SignalReader`. It reads the journal only when a visible surface requests suggestions, coalesces invalidations and slices reward comparisons. The dungeon list is cached by level. Results stay in the local session and never enter guild traffic. `ActivitiesView` offers a manual carousel. Its group shortcut seeds the existing editable guild draft.

`DungeonData` is generated from Viperium's reviewed dungeon catalogue. `DungeonCatalogue` maps native dungeon activities to catalogue entries and resolves explicit quest-to-wing relationships independently of an optional reference addon. Unique game map IDs identify the single-instance entries. The Scarlet Monastery wings use exact labels because they share an instance map. A known quest's associations take precedence over journal header and map guesses. `ActivityReader` applies local faction, class, level and prerequisite checks and uses catalogue rewards when native rewards are unavailable. `SignalReader` preselects only active objective quests in a group draft. [Catalogue provenance](REFERENCES.md#29-standalone-dungeon-quests-and-loot).

## Competition runtime

`CompetitionModel` validates scope and sorts standings. `CompetitionWire` and `RecordTransport` carry bounded records on the dedicated `VIPERIUMX1` prefix. `Competitions` keeps enrollments, pending verified submissions, the organizer's append-only ledger and finalized outcomes. `CompetitionEvidence` maps positive native observations and assisted hints to the service. `BattlegroundHonor` reads the player's own Honor chat lines, battleground winner and instance type for battleground competitions; the service accumulates them in a saved run per competition and character and submits it as ledger entries when the player leaves the battleground or the competition ends. `CompetitionView` owns the native Italian competition controls. `CompetitionRuleDraft` owns editing rules and resolving item names in bounded batches. The calendar displays references from the competition schedule, so a competition has one authoritative start time and cancellation state.

An organizer accepts entries from verified participants or moderating officers. Native candidates and moderation requests use direct whispers with retry and receipt. Raw game GUIDs used for provenance are converted locally to scoped fingerprints. Hidden standings, audit and winners stay at the organizer. A targeted award notice shares the beneficiary's own positive score increment. Public finalization includes a roster digest and the last ledger sequence, so the receiver can wait for complete evidence before preserving the outcome. Results retain participation and winning status without a currency balance.


Pending score operations and acknowledgements are isolated by character within the guild record. A verified organizer can confirm a committed entry or reject an excluded submission using a private receipt. The archive view uses the immutable final participation and winner records and enforces each competition's original visibility.

## Tournament runtime

`TournamentModel` aggregates points by individual character across selected stage start dates. The Italian civil date range becomes an inclusive first day and an exclusive next midnight. `Tournaments` persists the owner's revisioned tournament header and exact stage revisions in the guild partition. The transport publishes the small header and only the changed stage. Recovery locates headers, then requests the missing tournament from its verified organizer. A reader with incomplete revisions displays a partial board without a definitive winner.

`Scaglie` holds the place prizes of competitions and tournaments (validation, the optional `S` wire field) and derives the Scaglie ledger: awards stored on archived competition outcomes at the seal and awards computed from closed tournaments with every stage held. It keeps no balance and has no authority; `TreasuryView` (Tesoro) reads the local player's movements and `ScaglieUI` draws the prize inputs and summaries shared by the race views.

A stage can contain an organizer's verified manual totals or the individual totals from a public finalized competition. Confirmed stages preserve these totals independently of the live competition ledger. If its tournament organizer missed the finalized source, they can recover the public totals from that competition's organizer after the ledger expires. Active public stages contribute provisional points while their ledger is available. The final tournament closes only after the referenced stage versions are all confirmed. Its result has no effect on future guild currency. `TournamentView` provides the stage controls and per-member breakdown with native frames.
