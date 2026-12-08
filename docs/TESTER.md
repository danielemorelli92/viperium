# Viperium 2.12.0 per il collaudo di gilda

## Preparazione

Installate tutti lo stesso ZIP debug. Il tester entra in gioco con un personaggio della gilda e può continuare a giocare normalmente. Per la parte passiva gli basta restare collegato. Il referente controlla in **Opzioni** che la versione sia **2.12.0 · Debug** e prepara una ricetta di un artigiano registrato, un oggetto cedibile e, se disponibile, una ricetta in più da usare nello scambio.

Su **Muzio Visconti**, apri **Diagnostica → Avvia collaudo** per il rapporto locale e usa `/vm collaudo osserva Nome Tester` per avviare quello remoto. Scrivi il nome effettivo del personaggio, anche se contiene spazi. La prima sintesi conferma l’avvio. Alla fine di ogni sessione usa `/vm collaudo leggi Nome Tester` e copia la sintesi che si apre. La finestra dura 45 minuti. Se serve un secondo blocco, esporta prima il rapporto in corso.

Il pacchetto debug permette a Muzio di avviare la raccolta e chiedere una sintesi tecnica mentre il tester è online. La risposta contiene conteggi di operazioni osservate, errori Lua e tempi del ciclo addon. Le verifiche visive, il testo completo del log e il riepilogo delle pagine visitate restano sui singoli client. Se vuoi inviare anche il rapporto locale, apri **Diagnostica → Esporta collaudo** e premi **Ctrl+C**. Il comando `/vm collaudo tecnico` apre una cattura approfondita per riprodurre problemi specifici, inclusi quelli della casa d’aste.

## Sessione 1 · il referente agisce, il tester resta online

| Passo | Cosa fare | Esito da verificare |
|---|---|---|
| **1. Avvio e profilo** | Su Muzio, apri Panoramica e Membri. Apri il profilo del tester, passando una volta tra equipaggiamento e professioni. | Il client è autorizzato, il profilo si carica e nome, livello, classe e grado concordano con il roster. Un dato ancora in lettura ha uno stato riconoscibile. |
| **2. Pubblicazioni e notifiche** | Con un personaggio autorizzato pubblica un breve annuncio, un evento imminente e una ricerca per spedizione. Iscriviti all’evento sul tuo personaggio e verifica gli avvisi di inizio e fine. | Il tester riceve gli aggiornamenti pertinenti. Nella sintesi cerca `announcement_received`, `calendar_sync_applied` e `group_sync_applied`. Gli avvisi tecnici si consultano in **Notifiche** con la preferenza predefinita. |
| **3. Ricette e offerte** | Cerca una ricetta mancante già posseduta dal tester come copia cedibile, se disponibile. Pubblica anche un equipaggiamento cedibile dalle tue borse e poi ritiralo. | La richiesta dà al possessore un avviso privato (`recipe_request_notified`). La modifica dell’offerta arriva al tester (`gear_offer_received`). Se la ricetta o l’oggetto adatto mancano, segna **da provare**. |
| **4. Consigli e grafica** | Sul tuo personaggio confronta un equipaggiamento utilizzabile e, se rientri nel livello, apri una missione catalogata da accettare con la relativa mappa. Passa in rassegna le schermate della tabella qui sotto a finestra stretta e larga. | Il confronto spiega la stima e mostra correttamente gli slot. La missione indicata apre la zona del PNG. I comandi rimangono leggibili e raggiungibili. Il rapporto locale elenca le pagine visitate nelle due larghezze. |
| **5. Gare e tornei** | Usa una gara breve per una raccolta ordinaria con un oggetto a punteggio. Finalizza la gara pubblica e collegala a un torneo con una seconda tappa manuale già svolta. | Il punteggio sale per il bottino valido, il relativo avviso riguarda il beneficiario e il torneo conserva tappe e totale corretti dopo la finalizzazione. Verifica a schermo chi riceve l’avviso quando il tester può guardare. |

Esporta il tuo collaudo e leggi una sola sintesi remota. I contatori confermano l’arrivo di un aggiornamento o la registrazione di un avviso. Verifica a schermo il contenuto mostrato e l’esito delle azioni.

## Sessione 2 · pochi minuti con il tester al PC

1. **Invito.** Chiedi al tester di iscriversi a un evento, confermalo nella formazione e invitalo dal calendario. Chiedigli di accettare l’invito e controlla che il gruppo nativo si formi. Usa la stessa occasione per verificare che una spedizione preselezioni solo le missioni pertinenti già nel diario. Se il tester ha una missione diversa o è fuori fascia PvP, verifica l’esito atteso nella lista dei gruppi.
2. **Materiali e ordine per posta.** Crea un ordine personale di un articolo economico e fai premere **Prendi in carico** all’artigiano. Conferma l’assegnazione automatica e confronta le viste dei due personaggi. Fornisci due tipi di materiali con un unico commercio. Controlla il registro prima di proseguire.
3. **Posta ordinaria.** L’artigiano spedisce tutta la quantità in una lettera con un titolo libero. L’ordine deve risultare completato dopo l’invio confermato, con la quantità ricevuta ancora a zero. Ritira l’allegato e controlla che il registro indichi separatamente il ritiro. Se uno dei passaggi resta a zero, esporta il collaudo dal personaggio che ha appena inviato o ritirato. Usa **Prepara spedizione** in una prova distinta se vuoi isolare la bozza assistita.
4. **Spedizione e avvisi.** Un gildano seleziona **Mi interessa** da una ricerca per spedizione e poi ritira l’interesse. L’autore controlla entrambi gli aggiornamenti. Iscriviti a un evento breve e verifica che gli avvisi di inizio e fine rimangano finché premi la X.
5. **Esiti da vedere sul tester.** Chiedi un controllo alla schermata **Notifiche** per l’avviso ricetta, agli ordini per la consegna e a un’offerta equipaggiamento ricevuta. Verifica che al tester manchi il selettore **Prova grado**. Se serve verificare i risultati riservati, usa la stessa sessione per una gara nascosta e un duello assistito.

Chiedi la seconda sintesi solo se la cattura precedente è già stata esportata o se vuoi conservare un rapporto separato. Per un errore basta annotare la pagina, l’azione appena eseguita e ciò che è apparso.

## Passaggio grafico del referente

Scorri la lista a finestra stretta e ripetila a finestra larga, da circa 940 px. Concentrati su leggibilità, stato selezionato, testi lunghi, uscita dai dettagli e comandi coperti. Fai una sola prova di trascinamento e ridimensionamento e controlla che posizione e dimensioni restino dopo `/reload`.

| Pagine | Cosa guardare |
|---|---|
| **Panoramica, Attività consigliate** | Le schede quadrate mostrano premio e fonte. Prova frecce e rotellina, il tooltip di un premio e il clic sulla scheda. Allargando la finestra compaiono più schede. Il caricamento lascia spazio ai dati o a uno stato vuoto comprensibile. |
| **Membri e profilo** | Dopo un ricaricamento la lista parte da **Solo online**. Apri **Tutti gli stati**, applica un filtro e visita il profilo di un membro. Controlla le quattro schede, passa sull’icona di un oggetto e torna alla lista. Il filtro e il membro selezionato restano riconoscibili. |
| **Annunci** | Anteprima e pubblicazione si distinguono. |
| **Artigianato, Migliorie, Scambio ricette** | Tabelle leggibili, spiegazione sopra le professioni, modulo ordine adattabile, confronto a due mani coerente, icone e tooltip in **Migliorie → Per me**, ricerca e azioni delle ricette accessibili. Cerca una ricetta vincolata e verifica che sia assente dalle ricette mancanti. |
| **Calendario, Gruppi e aiuto** | Mese e agenda leggibili, vista selezionata riconoscibile, filtri e moduli di missioni, aiuto, spedizioni, battleground e PvP esterno utilizzabili. |
| **Competizioni, Tornei** | Azione principale riconoscibile, regole e classifica leggibili, totale e dettaglio delle tappe distinguibili. |
| **Notifiche, Copie condivise, Diagnostica** | Dettagli leggibili, provenienza delle copie visibile, rapporto scorrevole nelle due larghezze, avvisi tecnici nel centro notifiche. |
| **Amministrazione, Opzioni** | Le azioni seguono il grado effettivo, l’utente trova la versione e le preferenze, il selettore debug resta riservato a Muzio. |

## Magie, oro e missioni di classe

1. Apri **Membri → tuo personaggio → Magie e oro** e confronta il saldo con le borse. In **Conosciute**, confronta un rango con il Grimorio.
2. Visita un istruttore di classe. I prezzi nella scheda devono passare dal listino indicativo ai costi mostrati dall’istruttore. Se acquisti una magia, verifica che scompaia da **Da acquistare**, compaia tra le **Conosciute** e aggiorni il saldo. Un’abilità bloccata dai prerequisiti resta separata dal totale acquistabile.
3. Apri il profilo di un altro gildano da un secondo client e verifica che **Magie e oro** sia riservata ai personaggi già rilevati localmente. In **Attività consigliate → Di classe**, confronta una missione con il Diario e controlla che una ricompensa già imparata dai talenti o dal Grimorio non sia riproposta come sblocco.

## Verifiche da completare con la combinazione adatta

- **Tre client.** A pubblica un annuncio mentre C è offline. B lo riceve e resta online. A si scollega. C entra e recupera l’annuncio da **Copie condivise**. Verifica nome dell’autore, provenienza, orario originale e assenza dell’ordine personale nella ricerca di C. Se serve isolare un errore di trasporto, usa `/vm collaudo rete` sui tre client.
- **Stabilità.** Durante la prova a tre, esercita due candidature sullo stesso ordine pubblico. Nella stessa sessione controlla i picchi di durata del ciclo e le eventuali limitazioni dei messaggi. Se hai World of Tools attivo, lascialo attivo durante una delle prove di raccolta.
- **Varianti mirate.** In una successiva sessione verifica una ricetta con specializzazione, un confronto per una build diversa, una serie settimanale con avvisi, una gara con punteggio nascosto, e un caso di reso o rettifica se il flusso è usato dalla gilda. Usa un artigiano o un personaggio già adatto al caso.
- **Distribuzione.** Il referente verifica installazione e aggiornamento della build operativa, conservazione dei dati e visibilità dei soli comandi operativi. I controlli della casa d’aste, la pesca di base, la lettura base della banca e i singoli eventi Lua già confermati si ripetono se emerge una regressione.

## Integrazione e modalità autonoma (requisito 2026-12-08)

Ripeti le prove di Panoramica, Professioni, reperimento materiali e apertura della mappa con World of Tools attivo e poi con World of Tools assente o disabilitato per il personaggio. Le funzioni autonome approvate devono funzionare anche senza il componente esterno; quando è attivo non devono apparire pin, indicatori o avvisi duplicati. Prova configurazioni diverse su due personaggi/client, un reload e un cambio zona; controlla la modalità e il motivo del fallback in Diagnostica. Per pesca/raccolta verifica che il punteggio venga attribuito una sola volta. Registra versione di Forever e del componente esterno, azione svolta ed esito effettivo senza esportare dati privati. Queste prove sono da completare, non risultati già ottenuti.
