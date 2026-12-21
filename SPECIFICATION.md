# Viperium — specifica funzionale 1.0

## S1. Obiettivo e perimetro

Addon unitario per WoW Forever, localizzato in italiano, destinato alla collaborazione di una gilda. Valorizzare i membri, aiutare i nuovi arrivati, distribuire ricette e risorse, individuare upgrade, organizzare gruppi ed eventi, senza obblighi o valutazioni personali punitive. Nessuna asta interna nella 1.0. Nessuna duplicazione del tracking di World of Tools. Moduli interni indipendenti ma nessun interruttore utente per disattivarli: l'utente sceglie la sezione, personalizza i widget e silenzia le notifiche. Funzioni indisponibili (ad es. raid non ancora accessibili) non sono mostrate come operative.

**Prima della 1.0:** fondamenta, membri, professioni, artigiani, ordini, upgrade, distribuzione e richieste di ricette, eventi, ricerca gruppo/assistenza, competizioni, dashboard e notifiche. Amministrazione, permessi e comunicazioni essenziali integrate. Raccogliere eventi per il futuro sistema punti e statistiche personali senza interfacce dedicate.

**Dopo la 1.0:** banca e tesoreria, mercato/asta interna, gestione avanzata raid e loot, obiettivi collettivi, sondaggi e storico analitico avanzato, valuta/punti e ricompense, statistiche personali visibili, gare di artigianato, Bingo e corse. Eventi raid ordinari sono distinti dalla gestione avanzata raid: disponibili solo se il contenuto esiste ed è accessibile. Annunci essenziali in 1.0 sono una proposta di perimetro minimo, non un nuovo modulo complesso.

## S2. Accesso e riservatezza

- Nome generico Viperium, logo geometrico quadrato senza testo, nessun riferimento esplicito alla gilda autorizzata nel codice, documenti distribuiti, metadata, asset o log. Hash del nome normalizzato come filtro d'accesso, non autenticazione crittografica. Nessuna password e nessun server esterno. Verificare conformità Blizzard e CurseForge prima di pubblicare.
- Controllo all'accesso e dopo cambiamenti di appartenenza; distinguere stato sconosciuto, autorizzato, non autorizzato. In stato sconosciuto bloccare scambio dati e scritture condivise senza cancellare. In caso di uscita accertata, revocare funzionalità, cancellare i dati condivisi pertinenti, code e cache, preservare preferenze e statistiche private. Un alt esterno non deve provocare la perdita dei dati legittimi di un altro personaggio ancora membro. Definizione tecnica in ARCHITECTURE.md.
- Condivisione limitata alla gilda; dati personali privati (inventario, banca personale, denaro, ore di gioco, uso UI, note locali) non sincronizzati. Nessuna promessa di protezione da client modificati o da ex membri che abbiano copiato i file. Non crittografare in 1.0.
- Distribuzione auspicata tramite progetto CurseForge Unlisted con aggiornamenti automatici; verifica pratica obbligatoria.

## S3. Registro membri e alt

Dati automatici, se disponibili: GUID, nome/server, razza, classe, livello, grado, online/offline, ultimo logout/accesso noto, equipaggiamento per slot con link/ID e varianti, talenti effettivi, competenze armi/armature, ruolo stimato, professioni primarie/secondarie, livelli, specializzazioni, ricette note, versione e ultimo aggiornamento per categoria. Non inferire dati sconosciuti. Le quest attive necessarie alla collaborazione possono essere condivise come soli identificativi pertinenti; niente cronologia completa delle quest.

Dati manuali: registrazione artigiano per personaggio/professione, associazione main/alt, correzione del ruolo. Nessuna preferenza PvE/PvP obbligatoria di profilo; eventuale modalità di valutazione è futura o opzionale dopo verifica dell'utilità. Profili, talenti, equipaggiamento, professioni e ricette sono visibili a tutti i membri Viperium, senza opt-out. Associazione alt confermata dall'utente, non dedotta come identità certa dalla sola installazione. Consentire cambio main; dati di ogni personaggio separati. Non rivelare personaggi fuori gilda.

Registro con ricerca e filtri nome/classe/livello/grado/ruolo/professione/ricetta/online/artigiano. Profilo: panoramica, equipaggiamento, talenti, professioni/ricette; azioni contatta, invita, ordine personale se idoneo. Solo l'amministratore dell'addon (S12) vede anche righe dei membri senza Viperium, diagnostica e versione altrui. Distinguere rilevato, non rilevato, incompatibile, offline; l'assenza di risposta non prova la mancata installazione. Non nascondere informazioni del roster nativo di WoW.

Aggiornamenti event-driven al login, cambi equipaggiamento/livello/talenti/professioni/ricette/grado, apertura professione, ecc.; acquisizione delle ricette potrebbe richiedere apertura della relativa UI. Gli alt possono ridistribuire snapshot precedentemente acquisiti. Per categoria salvare observedAt, syncedAt, lastLogoutAt. Attendibilità = distanza tra rilevazione e data attuale se online, oppure ultimo logout noto se offline (non tempo trascorso da oggi). Se il logout non è noto indicare incertezza; eventuali stime non sono orari esatti. Uno snapshot sincronizzato oggi non diventa una rilevazione di oggi. Proposta iniziale: aggiornamento completo a fine sessione quando praticabile; online soglie 24h/7g/30g per dati non aggiornati, offline confrontare rispetto al logout e segnalare incoerenze. Dati parziali non equivalgono a lista vuota.

Statistiche private: registrare tempo totale e per livello se disponibile tramite API, durata sessioni e totale per personaggio/aggregato dei personaggi rilevati (non sommare due volte snapshot). Nessuna UI dedicata in 1.0, nessun invio a gilda. Non usare statistiche per classifiche dei membri.

## S4. Professioni e artigiani

Il catalogo delle ricette degli artigiani registrati è accessibile a tutti i gildani. Usa la ricetta appresa, la professione associata e il risultato osservato per proporre un nuovo ordine. Mostra requisiti, ingredienti, quantità del risultato ed eventuali vincoli di specializzazione. Consenti ricerca per nome e filtro per professione. Un elenco incompleto lascia aperta la possibilità che altre ricette siano disponibili.

L'utente si registra come artigiano per professione e personaggio; accetta sia ordini personali sia pubblici senza opzioni distinte. Non dichiara disponibilità materiali propri: è l'emittente a indicare cosa fornisce o chiede. Può uscire e rientrare facilmente dall'elenco; gli ordini già accettati restano assegnati salvo rinuncia o annullamento. Se perde la professione o la ricetta, segnalare incompatibilità. Dashboard automatica include il widget degli ordini disponibili per gli artigiani.

## S5. Ordini di artigianato

Qualsiasi membro può scegliere una ricetta che un altro artigiano registrato in gilda risulta in grado di produrre. L’ordine personale è rivolto a un artigiano idoneo e visibile ai soggetti interessati. Quello pubblico è disponibile in gilda agli artigiani compatibili. L’ordine include ricetta, oggetto e quantità, materiali promessi e mancanti, destinatario, metodo preferito, scadenza e note facoltative. Il flusso standard richiede un risultato trasferibile. Incantamenti e altri servizi diretti richiedono un flusso assistito se supportato. Restano applicabili i vincoli del progetto su inventario, oro e transazioni.

Durate: 12h, 24h, 3g, 7g, 14g, 21g (default). Proroga del richiedente, anche per riaprire un ordine scaduto. UTC/tempo server, scadenza valutata al login e durante l'uso, nessun job mentre tutti sono offline. Avvisi non invasivi.

| Stato | Regola |
|---|---|
| Aperto | Disponibile per presa in carico, personale riservato al destinatario |
| Presa in carico provvisoria | Attendere conferma dell'assegnazione prima di produrre/consegnare materiali |
| Assegnato | Artigiano confermato |
| In attesa materiali | Artigiano richiede materiali, registrare consegne parziali |
| In lavorazione | Facoltativo, produzione eventualmente rilevata |
| Spedito/parzialmente consegnato | Allegati inviati o quantità ricevuta inferiore alla richiesta |
| Completato | Quantità richiesta ricevuta, evidenza coerente o conferma manuale esplicita |
| Annullato / Scaduto | Stati terminali, preservare evidenze e materiali da restituire |

Chi emette può annullare o prorogare. L'artigiano può rinunciare: pubblico torna aperto (nuova generazione di assegnazione); personale torna al destinatario originale o il richiedente lo converte in pubblico. Se già spedito/recepito non riaprire automaticamente: mostrare stato e risolvere consegna. Se materiali sono stati consegnati, non presumere restituzione: segnalare e tracciare restituzione se verificabile. Moderazione Capitano+ per ordini pubblici, non accesso implicito a quelli privati.

### Transazioni assistite

Rilevare trade/mail mediante adattatori: osservare mittente/destinatario, item ID/variante, quantità, scambio confermato e non annullato, identificativo ordine nel subject per posta quando l'utente lo consente, successo invio, ritiro allegato, eventuale ritorno. In caso di ambiguità chiedere associazione/conferma; mai chiudere basandosi solo su creazione, variazione inventario o apertura trade. Contare consegne parziali e deduplicare evidenza. Spedizione completa per posta = completato; il ritiro non viene verificato e il richiedente riceve un avviso alla spedizione. Se conferma di entrambi non ottenibile, il richiedente può confermare manualmente la ricezione; annotare fonte. Stesse regole per materiali. Nessun invio, accettazione trade, spesa oro o azione protetta automatizzata. Le API effettive determinano il livello di automazione.

## S6. Motore upgrade e suggerimenti

Motore deterministico e versionato, condiviso da profilo, catalogo, dashboard e crafting. Input: equipaggiamento per slot, livello, classe, razza, talenti effettivi e ruolo (correggibile), competenze armi/armature, requisiti item, statistiche, DPS/velocità arma, effetti/set/incanti dove valutabili. Considerare slot multipli (anelli/trinket/armi), configurazioni 1H/2H, restrizioni, oggetti unici, trasferibilità. Per prima implementazione pesi statistiche per build/ruolo verificati su Forever; includere talenti e penalità/bonus di ruolo, non soltanto classe o item level. Separare confronto certo e stima; spiegare perché è consigliato, mostrare confidenza, non presentare punteggio come incremento DPS reale. Effetti non modellati indicati come tali. Supporto per borse, rinforzi e incanti con adattatori, progressivo. Nessun suggerimento equip per oggetti non utilizzabili; eventuali consigli futuri distinti.

Se un artigiano può creare un upgrade, il giocatore può confrontarlo e aprire ordine precompilato. Valutare solo ricette note, artigiani attivi per gli ordini, output e requisiti certi. Anche i non artigiani sono visibili nel catalogo. Ricalcolo incrementale quando cambia livello, equipaggiamento, talenti, profilo/ricetta di un membro o versione dei pesi.

Quando un artigiano crea per sé un oggetto non associato a un ordine, notifica non invasiva aggregata: lista membri che possono equipaggiarlo e ne trarrebbero beneficio, con priorità a chi ha equipaggiamento peggiore nello slot; miglioramento relativo e attendibilità come criteri secondari. Non inviare spam per batch; non supporre che il creatore voglia donare. L'utente può aprire la lista o ignorare. Non creare automaticamente ordini.

## S7. Distribuzione e richieste ricette

Rilevare nuove ricette fisiche nell'inventario tramite eventi e confronto locale, distinguere ricetta da item prodotto e da ricetta già appresa. Individuare candidati che hanno la professione e non conoscono la ricetta. Escludere incompatibili e chi risulta conoscerla; se possesso fisico altrui è noto tramite richiesta soddisfatta, non suggerire duplicati. Non condividere inventari.

Priorità proposta: 1) richieste esplicite ancora valide di membri compatibili; 2) artigiani con dati attendibili e vicino al requisito (circa −15/+15, lieve preferenza a chi può apprendere subito, poi distanza assoluta); 3) altri artigiani più distanti (150 richiesto: 155 prima di 250, 250 prima di 300, ceteris paribus); 4) non artigiani compatibili; 5) informazioni mancanti/obsolete, marcati incerti. A parità usare ordine stabile per ID. Dati obsoleti non fanno scavalcare dati attendibili salvo richiesta esplicita verificabile. La classifica è un suggerimento, non una regola di assegnazione. Rilevare specializzazione e altri requisiti. Valori esatti delle soglie sono tarabili.

Qualunque membro può cercare una ricetta della propria professione anche se non ha ancora skill sufficiente. Scadenze proposte 7/14/30/60/90 giorni o senza scadenza. Rimozione per annullamento, scadenza, acquisizione fisica o apprendimento. Non permettere richiesta di ricetta appresa o posseduta in inventario/banca personale; se banca non scansionata o incompleta, chiedere di aprirla prima di pubblicare (oppure segnalare verifica mancante e conferma esplicita, da approvare). Cache aggiornata alla visita della banca, non certezza a distanza. Non interpretare assenza da cache sconosciuta come assenza reale. Identificare ricette equivalenti. Deduplicare richieste dello stesso personaggio per ricetta. Notifica se disponibile presso altro membro che ha pubblicato disponibilità o acquisisce ricetta utile; non pubblicare automaticamente tutto il suo inventario.

## S8. Calendario ed eventi

Calendario proprietario, mensile/agenda settimanale/lista, sincronizzato. Tipi: dungeon, PvP, progressione (quest/leveling/reputazioni), sociale, personalizzato; raid se disponibile; competizione collegata al modulo dedicato. Titolo, descrizione, data/ora e durata, ritrovo, min/max livello facoltativi, cap, quote ruoli, termine iscrizioni, responsabili, ricorrenza (modello semplice, generare singole occorrenze: ogni giorno, settimana, due settimane o mese nello stesso giorno della settimana, fino a 8 occorrenze entro l’orizzonte; modifiche per singola occorrenza, annullamento della singola occorrenza o di questa e delle successive), eventuali modifiche/annullamento. Iscrizioni: confermato, incerto, riserva, non disponibile; lista d'attesa quando pieno, promozione e inviti assistiti. Non confondere iscrizione con partecipazione accertata. Responsabile e moderatori gestiscono composizione. Promemoria 24h/1h/15min solo iscritti, notifiche configurabili, nessuna penalità assenze. Le modifiche avvenute mentre l’iscritto era offline arrivano al rientro come un unico riepilogo.

Armigero può creare dungeon/PvP/progressione/sociale/personalizzato; Cavaliere+ anche raid e competizioni; Novizio solo partecipazione. Capitano+ moderano tutti; Cavaliere/Armigero gestiscono propri eventi. Nessun aggiramento tramite tipo personalizzato. Se contenuto raid non esiste o non è accessibile, nascondere/disabilitare coerentemente; non assumere data di apertura.

## S9. Guild activity signals and assistance

Any verified guild member can post and withdraw their own signal. Members coordinate in chat or through the native game controls. Each signal starts immediately unless a future date and time are chosen. The board and Overview display the scheduled time. Immediate listings and scheduled listings remain visible for two hours after their start. Questing together is a one-hour, immediate opt-in signal.

- **Questing together.** Share the current zone and the active quest IDs after explicit opt-in. The addon updates the signal while it is active. Recipients receive an alert if they share an active quest or are questing in the same zone. Members within five levels see the signal in Overview. Recipient-side journal and location comparisons stay local.
- **Quest assistance.** Select one quest by name. Determine the alert threshold automatically from the quest requirement or the available quest difficulty. If no level is readable, show the request on the board. Eligible guild members receive an alert. The author can withdraw the signal, and turning in the selected quest also closes it.
- **Dungeons.** Select a dungeon from the native catalogue and any combination of active quests, experience and loot. Preselect relevant unfinished quests from the journal when changing dungeons, and allow the author to add or remove quests before publishing. By default, the list uses the character’s recommended level range. A toggle shows all dungeon levels. Read the activity’s native minimum and suggested range automatically. Roles the author can cover are optional. Players at or above the minimum see it in Overview. Alerts go to players in the recommended range. Players above the range see an experience warning when the author wants XP.
- **PvP.** Provide separate Battleground and World PvP tabs in the search form and board. Select any battleground or choose a specific one from a list with level eligibility. Use Forever matchmaking brackets for battleground alerts and show level mismatches and compatible linked alts in the board. World PvP is open to all levels and supports an optional zone by name or current location. A generic battleground signal includes any specific battleground whose bracket the two players share.
- **Debug role.** The addon administrator (S12) can preview guild roles in the addon title bar. Reset to the native role by default each session. Guild permissions and persisted policy derive their authority from the verified native roster. Production packages omit the selector.

## S10. Competizioni

1.0: pesca, raccolta materiali, caccia, torneo di duelli (assistito), competizione personalizzata (configurabile/manuale). Esclusi artigianato, Bingo, corsa. Organizzatori Cavaliere+, moderatori Capitano+, partecipanti tutti. Evento collegato al calendario; data/durata/zona, individuale o squadre, requisiti, regole, item/azioni validi e punti della gara, spareggi, premi, classifica visibile o nascosta, modelli duplicabili. I punti di gara NON sono la futura valuta interna.

Contare azioni effettive durante intervallo e zona validi, non semplice presenza item in borsa. Distinguere pesca da trade/mail, raccolta da trasferimenti, kill accreditate da altri eventi; usare solo prove API verificabili. Se non determinabile, modalità assistita/manuale dichiarata. Registro evento per partecipante, deduplica, recupero disconnessioni, snapshot e correzioni autorizzate con motivazione. Non ricostruire attività avvenute senza addon attivo se non verificabili. Classifica live non definitiva; finalizzazione organizzatore, gestione pareggi, premi manuali. Nessun anticheat assoluto lato client. Registrare vittoria/partecipazione finalizzata per futuro sistema punti senza attribuire saldo in 1.0.

Un partecipante può abbandonare la gara prima della fine. Prima dell'inizio è un semplice ritiro e può iscriversi di nuovo; dopo l'inizio l'abbandono è definitivo: i punti già registrati restano nel registro (e alla squadra, nelle gare a squadre), ma il partecipante non entra nella classifica individuale né nell'esito finale. Solo l'organizzatore modifica la gara (i moderatori possono solo annullarla): prima dell'inizio titolo, descrizione, premio, inizio, durata, zona, regole e punti, visibilità e drop nemici; dopo l'inizio solo descrizione e premio. Tipo, squadre e livelli restano fissi. Vale la revisione più recente; gli iscritti ricevono un avviso se cambiano orario, durata, zona o regole.

Nelle gare di Raccolta, il responsabile può includere il bottino personale verificato dei nemici. I punti dipendono dagli oggetti selezionati nel regolamento e dalla quantità ricevuta. L'opzione è disattivata per impostazione iniziale.

## S11. Dashboard, UI e notifiche

Finestra unica con navigazione laterale: panoramica, membri, artigianato/ordini, ricette, eventi, gruppi/assistenza, competizioni, amministrazione (permessi in sola lettura per i membri, modificabili solo dall'amministratore). Catalogo accessibile da artigianato. Centro notifiche e impostazioni. Comando /viperium, icona minimappa, eventuale tasto configurabile. Ridimensionamento/posizione persistenti; stile WoW essenziale geometrico, smeraldo #32694E, oro #C1A36A, antracite #141B18; componenti nativi, localizzazione italiana per tutte le stringhe proprie, link e nomi di gioco dal client (non tradurre arbitrariamente contenuti mancanti).

Dashboard: widget upgrade, ordini personali/disponibili/in lavorazione, ricette, eventi, gruppi, assistenza, competizioni, online, annunci, accessi rapidi. Modalità automatica con punteggio iniziale azione 30%, frequenza 25%, recente 20%, pertinenza 15%, urgenza 10%; configurabile nel codice. Artigiani vedono sempre ordini disponibili in modalità automatica, salvo personalizzazione esplicita. Layout stabile durante l'uso; riordina all'apertura quando utile. Modalità manuale: aggiungi/rimuovi, trascina, dimensioni predefinite di griglia, pin, ripristina, profilo per personaggio o comune. Nessun widget punti/statistiche personali in 1.0. Uso UI privato.

Notifiche unificate: alte (ordini personali, aggiornamento proprio ordine, scadenze, ricetta ricercata disponibile, promemoria/modifica evento, annunci, errori tecnici rilevanti), medie (ordine pubblico compatibile, materiali, upgrade, ricetta utile, gruppo/assistenza, competizione imminente), basse (oggetto creato utile, nuovi eventi, risultati competizione, quest condivise). Quest condivise disattivate inizialmente; altre attive salvo preferenza. Alta popup+centro, media toast piccolo+centro, bassa solo centro. Per categoria scegliere popup/solo centro/off, suoni/posizione/durata. Raggruppare, deduplica, cooldown, rinviare popup durante combattimento, niente ripetizione di opportunità ignorate senza cambiamento, riepilogo offline se ricostruibile, invalidare notifiche obsolete. Centro cliccabile apre entità. Storico locale 30 giorni (proposta), lettura/preferenze private. Problemi tecnici essenziali sempre disponibili in diagnostica, anche se toast silenziati.

## S12. Permessi e amministrazione

Mappatura predefinita dei sei gradi, dal più alto al più basso: Signore, Vicario, Capitano, Cavaliere, Armigero, Novizio. Nomi e rank ID non cablati nelle regole; configurazione verificata dal roster. Nessuna modifica automatica dei gradi nativi.

**Amministratore dell'addon.** Tutti i permessi sono gestiti da un solo amministratore con poteri speciali: il personaggio con il nome esatto definito nella build (oggi Muzio Visconti), risolto nel roster nativo verificato. Nessun alt e nessun grado nativo, nemmeno il capogilda, ne eredita i poteri. Un nuovo amministratore richiede una nuova build. L'amministratore configura mappatura dei gradi e permessi granulari, sia allargandoli sia restringendoli, e decide la versione minima richiesta (S2, RELEASE.md), anche abbassandola. Diagnostica gilda, membri senza addon, versioni altrui e sintesi di debug remote sono riservate a lui. Se l'amministratore non è nel roster nessuno modifica la configurazione e quella in vigore resta valida. Signore e Vicario conservano le capacità di grado della tabella (moderazione, annunci, eventi).

| Azione | Signore | Vicario | Capitano | Cavaliere | Armigero | Novizio |
|---|---|---|---|---|---|---|
| Profili, ricette, ordini, artigiani, gruppi, assistenza, iscrizioni | sì | sì | sì | sì | sì | sì |
| Annunci essenziali | sì | sì | sì | no | no | no |
| Membri senza addon, diagnostica gilda, versioni altrui | solo amministratore | | | | | |
| Creare eventi ordinari | sì | sì | sì | sì | sì | no |
| Creare competizioni/raid (se disponibili) | sì | sì | sì | sì | no | no |
| Gestire propri eventi | sì | sì | sì | sì | sì | no |
| Moderare eventi/competizioni/annunci pubblici e richieste pubbliche | sì | sì | sì | no | no | no |
| Configurare permessi, impostazioni gilda e versione minima | solo amministratore | | | | | |
| Configurare valori punti (post 1.0) | sì | sì | no | no | no | no |

Ordini personali e dati privati non sono leggibili agli ufficiali per il solo grado. Permessi granulari configurabili dall'amministratore entro un insieme chiuso di capacità (nessuna capacità sconosciuta, diagnostica e configurazione non delegabili). Gli altri membri vedono i permessi in vigore in sola lettura. Una configurazione salvata dal capogilda con versioni precedenti resta valida finché l'amministratore non pubblica la propria. Verifica lato ricevente; moderazione tracciata. Configurazione condivisa versionata, diagnostica sincronizzazione/versioni, integrità e storico amministrativo minimo. Annunci essenziali: testo, autore, data, scadenza, modifica/ritiro e notifica, senza implementare sondaggi o obiettivi prima della fase futura.

## S13. Fondamenta punti (solo registrazione in 1.0)

Eventi di dominio finalizzati e deduplicati (es. vittoria/partecipazione a competizione, ordine completato, assistenza confermata) con ID, beneficiario stabile, tipo, data, origine, metadati minimi, riferimento a entità e correzioni. Non assegnare né mostrare punti in 1.0. Non memorizzare saldi autorevoli; dopo 1.0 ricavare saldo dal registro e configurazione corrente di Signore/Vicario, anche retroattivamente e con saldo negativo da ricalcolo. Costi delle ricompense già acquisite fissati nell'evento di spesa. Eventi di rettifica invece di riscrittura silenziosa. Nessuna regola definitiva su quali eventi generano punti, trasferimenti, premi o saldo per persona/alt: rimandare, preservando ID personaggio per futura aggregazione. Evitare log di attività indiscriminato; solo eventi necessari alla collaborazione e alle finalizzazioni previste. Compattazione non elimina eventi utili al ricalcolo. Eventi privati non diventano automaticamente pubblici per i punti: il futuro regolamento dovrà risolvere questa tensione prima di attivare i premi.
