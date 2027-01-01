# Viperium 3.0.0: guida al collaudo in gioco

Questa guida è il punto di partenza per provare la 3.0.0 nel client. È divisa in sessioni brevi, da fare in ordine. Le prove tecniche corrispondenti sono in [TESTING.md](../TESTING.md#300-client-sessions).

## Regole per tutte le sessioni

- **Stesso ZIP per tutti.** Tutti i client devono avere la stessa 3.0.0 **debug**. Le versioni 2.x non comunicano con la 3.0: i loro messaggi vengono scartati.
- **Errori Lua visibili.** Una volta per installazione lancia `/console scriptErrors 1`.
- **Altri addon.** Fai la prima prova con solo Viperium attivo. Ripetila poi con World of Tools attivo.
- **Cosa segnalare.** Per ogni anomalia annota la pagina, l'azione appena fatta e cosa è apparso. Per un errore Lua copia il testo completo. Allega uno screenshot quando serve.
- **Riservatezza.** Negli screenshot e nei testi copiati oscura i nomi dei personaggi e della gilda. Non incollare mai l'hash in chat pubblica né in una issue.
- **Rapporto di collaudo.** All'inizio della sessione lancia `/vm collaudo nuovo`. Alla fine apri **Impostazioni › Diagnostica**, premi **Esporta collaudo** e copia con **Ctrl+C**.

### Dove si trovano le pagine

Dal nuovo aspetto (dopo la 3.23.1) il menu a sinistra è di soli simboli: il mouse sopra un simbolo mostra il nome e le pagine. Il tasto in fondo lo allarga con i nomi. Le sessioni qui sotto usano ancora i nomi vecchi: questa tabella dice dove si trova ora ogni pagina.

| Voce del menu | Schede | Nome vecchio |
|---|---|---|
| Panoramica | | Home |
| Percorso BIS (dal livello 56) | Cosa fare, Cosa mi manca | Obiettivi › Percorso, Equipaggiamento, La mia lista |
| Equipaggiamento | | Progressione › Equipaggiamento, Per me |
| Classe | Guida PvE, Guida PvP, Missioni di classe | Guida di classe |
| Professioni | Le mie professioni, Ricette | Progressione › Professioni, Artigianato › Ricette |
| Missioni | | Progressione › Esperienza |
| Dungeon | Dungeon e Raid (in ogni dungeon: Guida, Bottino, Missioni), Accessi da sbloccare | Dungeon & Raid › Consigliate, Guida, Bottini; Progressione › Sblocca accesso |
| Reputazioni | | Progressione › Reputazioni |
| Scoperte | Oggetti speciali, Feste del gioco | Curiosità & Mondo › Collezione, Eventi mondiali |
| Compagni | Chi puoi aiutare, Cerca compagni | Dungeon & Raid › Gruppi |
| Artigianato | Ordini, Cosa si può ordinare, Profilo artigiano | Artigianato › Ordini |
| Raid di gilda | | Obiettivi › Raid e gilda |
| Eventi | Calendario, Gare, Tornei | Eventi › Calendario, Competizioni, Tornei |
| Gilda | Membri, Annunci, Scaglie, Discord e Telegram, Quadro | Gilda; Tesoro › Bottega |

La riga in alto a destra ha la ricerca, **Notifiche** e **Opzioni**, con le schede Generali, Avvisi, Dati e diagnostica, dati di chi è offline e Amministrazione.

- **Diagnostica**: nelle build debug la vedono tutti; in produzione solo l'amministratore.
- **Amministrazione**: la vede solo l'amministratore (Muzio).

Per aprire la finestra usa `/vm` o `/viperium`, il pulsante sulla minimappa oppure la combinazione di tasti (Opzioni › Finestra › Apri con la combinazione). **Esc** chiude la finestra.

## Sessione 0 · Installazione (amministratore, 15 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1 | In gioco lancia `/run print(GetBuildInfo())` e `/run print(WOW_PROJECT_ID)`. | Versione 1.60.1, build 71542, interface 16001, progetto 18. **Riporta** i valori. Se l'interface è diverso o Viperium compare come «non aggiornato», attiva «Carica AddOn non aggiornati» e segnalalo. |
| 2 | Chiudi il gioco e installa lo ZIP con `Install-Viperium.ps1` sopra la versione esistente. Se la cartella degli AddOns non è quella predefinita, aggiungi `-AddOnsPath`. | Al login nessun errore Lua. In **Impostazioni › Opzioni** compare «Versione 3.0.0 · Debug». |
| 3 | Lancia `/vm hash`. | Compare «Hash della gilda corrente: …». Comunica il valore solo in privato a chi prepara il pacchetto. |
| 4 | Apri la finestra. | La schermata di caricamento spunta Gilda, Accesso e Roster di gilda, poi si apre la Home. |

Un pacchetto senza l'hash della gilda resta chiuso e lo dice nella finestra: chiedine uno configurato.

**Riporta:** i valori del passo 1, eventuali errori Lua (testo completo) e dove si ferma la schermata di caricamento.

## Sessione 1 · Da solo, sull'amministratore (1–2 ore)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Grafica | Apri ogni gruppo e ogni scheda della tabella, più le schede di Impostazioni. Prova la finestra alla dimensione minima e a quella normale. | Nessun testo tagliato o sovrapposto, nessun comando coperto. |
| 2. Comandi | Prova `/vm`, Esc e la combinazione di tasti. Sulla minimappa: clic sinistro, clic destro e trascinamento. Poi `/reload`. | Il clic sinistro apre o chiude Viperium. Il clic destro apre **Notifiche**. Dopo il reload la posizione del pulsante resta. |
| 3. Amministrazione | Apri **Impostazioni › Amministrazione**. Controlla la tabella «Permessi per grado» e assegna i gradi con i menu a tendina. Poi apri **Diagnostica**. | La pagina è visibile e la mappatura risulta «salvata dall'amministratore». In Diagnostica c'è il log tecnico del personaggio. |
| 4. Equipaggiamento | In **Progressione › Equipaggiamento** cambia un pezzo con la pagina aperta. Con un pezzo migliore nelle borse premi **Indossa**, fuori dal combattimento. Usa **Confronta** con un oggetto che dà colpire. Con un tank lancia `/run print(GetExpertise())` e confronta due scudi. | La pagina si aggiorna automaticamente. Il pezzo indossato perde il segno «in borsa» e si apre il posto successivo. La riga del colpire mostra il valore attuale e quello con l'oggetto. **Riporta** i due valori e quello del pannello personaggio. |
| 5. Esperienza | In **Progressione › Esperienza** prova i filtri Zone, Missioni e Di classe. Su una missione premi **Apri nel diario**. | Ogni filtro mostra il suo elenco e la missione si apre nel diario. |
| 6. Professioni | In **Progressione › Professioni** premi **Mostra sulla mappa** su un passo con un PNG. Prima metti a mano un tuo segnalino sulla mappa. | Si apre la mappa del PNG. Il tuo segnalino non viene sostituito. |
| 7. Guidami | Solo con un Leatherworker che ha Skinning: premi **Guidami** e chiudi Viperium. Sposta la finestra dal titolo, ridimensionala dall'angolo, comprimila, poi `/reload`. Completa una tappa con un prelievo dalla banca o un acquisto parziale. Apri la professione una volta e rientra nel gioco. | La finestra resta dove l'hai messa, con la stessa misura. La tappa si aggiorna con le quantità reali. Dopo il rientro non chiede di nuovo di aprire la professione. Guidami esiste solo nelle build debug. |
| 8. Calendario | In **Eventi › Calendario** crea una serie settimanale di 2 eventi da 1 minuto e iscriviti al primo. Cambia una preferenza in **Notifiche**, poi `/reload`. | L'ora è quella scelta, arrivano gli avvisi di inizio e fine, la preferenza resta dopo il reload. |
| 9. Tesoro | Apri **Tesoro › Bottega**. Passa il mouse sugli oggetti. | Compare «Non ancora attiva». **Riscatta** non fa nulla. I tooltip degli oggetti funzionano. |

**Riporta:** il rapporto esportato, uno screenshot per pagina e l'elenco delle anomalie.

## Sessione 2 · Due client: amministratore e un membro di grado basso (2 ore)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Permessi | Il membro apre Viperium dopo che l'amministratore ha salvato la mappatura. Prova un'azione riservata a un grado più alto del suo, per esempio creare una competizione con un Armigero o un Novizio. | Il membro riceve la mappatura e l'azione gli viene negata. Il membro non vede Amministrazione, il selettore «Prova grado» né le righe dei membri senza Viperium. |
| 2. Profili e ricette | Aprite a vicenda il profilo in **Gilda › Membri**. In **Artigianato › Ricette** richiedete una ricetta che l'altro possiede. | I profili si caricano. Chi possiede la ricetta riceve l'avviso. |
| 3. Ordine per posta | Ordine personale per 4 unità. L'artigiano preme **Prendi in carico** e il richiedente conferma. L'artigiano usa **Prepara spedizione** e spedisce tutto con due allegati. Il destinatario ritira in due volte. | L'ordine è **completato quando l'artigiano ha spedito tutta la quantità**. Il ritiro non serve a completarlo, ma il registro lo mostra a parte. Il richiedente riceve un solo avviso. **Riporta** le quantità spedite e ricevute e lo stato finale. |
| 4. Scambio | Con un secondo ordine per scambio, annulla uno scambio e poi concludilo. Con un Incantatore prova anche un ordine di servizio. | La consegna viene contata una sola volta, solo allo scambio concluso. Il servizio si completa solo con la conferma del richiedente. |
| 5. Calendario | Evento con 1 posto riservato. Iscrivetevi, poi l'organizzatore invita l'iscritto dal calendario. | L'invito nativo arriva. L'ordine della coda cambia come previsto alla chiusura delle iscrizioni. |
| 6. Gara pubblica | In **Eventi › Gare** crea una gara breve con «Scaglie ai primi posti» 100 e 50. Assegna punti a entrambi e sigilla dopo la fine. | Il primo riceve «+100 Scaglie a fine gara», il secondo «+50». **Tesoro** mostra il saldo e il movimento. |
| 7. Gara nascosta | Crea una gara «Nascosta» con 100 Scaglie al primo. Assegna punti a entrambi e sigilla. | Durante la gara ognuno vede solo i propri punti e «Classifica nascosta fino alla fine della gara.». Dopo il sigillo la classifica diventa pubblica per tutti, il vincitore riceve «+100 Scaglie» senza un secondo avviso di punti. |
| 8. Torneo e duello | Crea un torneo con «Premi in Scaglie», collega la gara pubblica e chiudi il torneo. Registra un duello assistito. | Il torneo somma le tappe. Alla chiusura il podio riceve le Scaglie. |
| 9. Segnali | In **Compagni › Cerca compagni** pubblica una ricerca per un dungeon, poi fermala. Pubblicane un altro: l'amministratore lo ritira con **Ritira (moderazione)**. | In entrambi i casi il segnale sparisce per tutti. |
| 10. Ricerca compagni | A cerca compagni per un dungeon dove B ha una missione nel diario. B è del livello giusto. | A sente un suono e vede il riquadro «Cerchi compagni». A B arriva la scheda «Questo dungeon ti serve» con ciò che gli serve e il tasto sulla minimappa pulsa con il numero. Un terzo gildano senza niente da fare lì riceve la scheda «Cercano compagni». Le schede restano finché si risponde. |
| 11. Risposta | B sceglie il ruolo e preme **Mi interessa**. A preme **Invita** nel riquadro. | A riceve un solo avviso con il ruolo di B, il posto si riempie e il numero sul tasto sale. L'invito di gioco arriva a B. |
| 12. Fine | A nasconde il riquadro, lo riapre dal tasto, poi preme **Ferma la ricerca**. | Nascondere non ferma la ricerca. Dopo lo stop il tasto resta e riapre il riquadro rapido; la ricerca sparisce anche per B. |
| 13. Fuori gilda | A avvia una ricerca per un dungeon, apre **Dettagli** e preme **Cerca fuori gilda**, poi **Pubblica il gruppo**. | Compaiono i giocatori e i gruppi che il Cerca gruppo del gioco mostra per lo stesso dungeon, senza gildani. L’annuncio compare nel gioco; se il gioco lo rifiuta, il tasto apre la sua finestra: scrivi quale delle due è successa. B vede «Esterno» al posto di chi non è in gilda. Alla fine **Togli l’annuncio**. |

**Riporta:** un rapporto per client per tutta la sessione.

## Sessione 3 · Tre client (1 ora)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Recupero offline | A pubblica un annuncio mentre C è offline. B lo riceve e resta online. A si scollega. C entra, apre **Impostazioni › Copie condivise** e preme **Cerca copie**. | C recupera l'annuncio con autore e ora originali. C non vede l'ordine personale della sessione 2. |
| 2. Prese in carico simultanee | Due artigiani premono **Prendi in carico** insieme sullo stesso ordine pubblico. | Un solo artigiano ottiene l'ordine. |
| 3. Sigillo dell'amministratore | Una gara pubblica finisce e l'organizzatore non la sigilla. L'amministratore la trova tra le gare attive, «Da chiudere», e la chiude. | I membri vedono «Chiusura dell'amministratore» e il risultato. |

**Riporta:** da Diagnostica, invii falliti, limitazioni dei messaggi e picchi del ciclo addon.

## Sessione 4 · Campi di battaglia (quando capita una partita)

Segui i passi 1–9 di [TESTING.md](../TESTING.md#battleground-honor-competitions-owner-2026-12-21). La gara usa il tipo «Campi di battaglia».

**Riporta:**
- il testo di `COMBATLOG_HONORGAIN` e `COMBATLOG_HONORAWARD`;
- `IsInInstance()` dentro il campo;
- `GetBattlefieldWinner()`, `GetBattlefieldArenaFaction()` e la fazione che ha vinto;
- l'Onore della tabella punteggi confrontato con la somma della chat;
- l'ID istanza di ogni campo, soprattutto Darkspear Islands (atteso 2997);
- che un guadagno di Onore fuori dal campo non dia punti.

## Sessione 5 · Candidato di release

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1 | Installa il pacchetto **production** sopra la debug, poi su un'installazione pulita. | Dati e preferenze restano. In Opzioni compare «Operativa». Diagnostica sparisce per chi non è amministratore. |
| 2 | Gioca una sessione con World of Tools attivo, con raccolta e segnalini sulla mappa. | Nessun conflitto con i segnalini e nessuna funzione doppia. |
| 3 | Su due client, l'amministratore alza la versione minima con `/vm minimo <x.y.z>` e poi la riabbassa. | Il client sotto il minimo si sospende. Quando il minimo scende compare in chat «La tua versione è di nuovo accettata» e `/reload` lo riattiva. Il minimo più basso vale solo per i client che non si erano ancora sospesi. |

## Sessione 6 · Funzioni completate il 23 dicembre (30 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Tempo di gioco | Entra con un personaggio e aspetta 30 secondi. Poi scrivi `/played`. | Nei 30 secondi in chat non compare nessuna riga sul tempo di gioco. Con `/played` la riga compare come sempre. |
| 2. Percorsi | Con un personaggio dell'Orda che ha Alchimia, Forgiatura, Incantamento, Ingegneria o Sartoria sotto il massimo del grado, apri **Progressione › Professioni** e la sua scheda. Prova **Successiva** e **Segui corrente**. | Vedi la ricetta della tappa, quante crearne (stima), i materiali con quelli in borsa e le tre tappe dopo. I nomi dei materiali si caricano entro pochi secondi. |
| 3. Dove impararla | Su una ricetta che non hai, controlla la riga «Dove impararla» e premi il pulsante della mappa. | La mappa si apre sulla zona giusta e il PNG vende o insegna davvero quella ricetta. **Riporta** ogni PNG sbagliato. |
| 4. Riquadro della gara | Crea una gara pubblica breve con premi 100, 50 e 25, iscrivi due personaggi e assegna punti a entrambi. Chiudi Viperium. | Compare il riquadro con punti, posto, distacco, Scaglie in palio e tempo. I nuovi punti volano verso il riquadro. Al sorpasso compare «Ora sei 1°!» per circa due secondi. |
| 5. Posizione | Trascina il riquadro dal titolo, poi `/reload`. Chiudilo con la X. | Resta dove l'hai messo. Dopo la X non torna per quella gara fino al prossimo ingresso. |
| 6. Gara nascosta | Ripeti il passo 4 con una gara «Nascosta». | Il riquadro mostra solo i tuoi punti e «Classifica nascosta fino alla fine». |
| 7. Guidami | Sul pacchetto **production**, con un Leatherworker, apri **Progressione › Professioni › Conciatura**. | Il pulsante **Guidami** c'è e funziona come nella versione debug. |

**Riporta:** eventuali errori Lua, uno screenshot del riquadro in gioco e i PNG o le quantità che non tornano.

## Sessione 7 · Sblocca accesso (10 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Nome | Apri **Progressione › Sblocca accesso**, anche con la finestra al minimo. | Il nome della scheda si legge intero e «Attunement» non compare più. |
| 2. Passi | Con un personaggio dell'Orda apri City of Dalaran, Scholomance, UBRS e Barrow Deeps. | Prima leggi che basta un membro, poi «Come averla per te» con i passi. Le missioni già consegnate hanno la spunta, quella nel diario è evidenziata. |
| 3. Mappa | Premi **Mostra sulla mappa** su ogni voce. | La mappa si apre sulla zona della prossima tappa. |
| 4. Chiave | Con una chiave in borsa apri la sua voce. | Tutti i passi hanno la spunta e la voce mostra «In borsa». |
| 5. Dalaran | Se fai la catena, guarda quando arriva la Dalaran Sewer Key. | **Riporta** se la ricevi accettando Heart of Disruption o solo consegnandola: le fonti non concordano. |

## Sessione 8 · Dungeon & Raid, spedizioni consigliate (10 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Missioni | Apri **Dungeon & Raid › Consigliate** su una spedizione con missioni nel diario. | Quelle finite sono in «Da consegnare», le altre in «Da completare» con i progressi uguali al diario. |
| 2. Progressi | Avanza un obiettivo e torna sulla pagina. | Il numero e la barra si aggiornano entro pochi secondi. |
| 3. Bottino | Guarda «Bottino per te» a Maraudon. | Ogni oggetto ha icona, boss e miglioramento. **Riporta** un oggetto utile che manca. |
| 4. Profilo | Con una sola build: in **Equipaggiamento › Per me** scegli Orso, poi torna su Consigliate. | Il titolo diventa «Bottino per te · Orso» e l'elenco cambia. |
| 5. Doppia build | Con la doppia specializzazione apri Consigliate, poi **Dungeon & Raid › Bottini**. | Il titolo nomina le due build («Gatto e Cura») e ogni oggetto dice per quale serve. **Riporta** il titolo se manca la seconda build o se è sbagliata. |
| 6. Per me | Con la doppia specializzazione apri **Equipaggiamento › Per me** su «Automatica». | Compaiono anche gli oggetti utili solo alla seconda build, con il suo nome accanto alla fonte. |
| 7. Cambio build | Cambia specializzazione e riapri Consigliate. | Le due build restano nel titolo, con quella attiva per prima. |
| 8. Diagnostica | Apri **Impostazioni › Diagnostica** ed esporta. | **Riporta** la riga `PROBE talents \| second`. |
| 9. QuestIT | Con QuestIT attivo guarda «Da completare». | Gli obiettivi sono in italiano come in QuestIT. |

## Sessione 9 · Dati corretti giocando (due membri, 20 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Prezzi | Il primo apre un venditore di materiali e il venditore di una reputazione. Aspettate tre minuti. | Il secondo, senza andarci, vede quei prezzi: nella scheda della ricompensa sparisce «circa». |
| 2. Sconto | Confrontate lo stesso venditore con due personaggi di reputazione diversa. | Ognuno vede il proprio prezzo. **Riporta** i due prezzi e le reputazioni. |
| 3. Pesca | Pescate entrambi nella stessa zona. | In **Impostazioni › Diagnostica** la riga «Dati raccolti in gioco» conta i pesci di tutti e due, una volta sola. |
| 4. Materiali | Saccheggia e scuoia creature che danno un materiale delle professioni. | Il numero dei materiali nella stessa riga aumenta. |
| 5. Rientro | Uno esce, l'altro apre un altro venditore e aspetta tre minuti, poi il primo rientra. | Dopo circa un minuto il primo ha anche i prezzi nuovi. |

## Sessione 10 · Differenze tra i dati e il gioco (Muzio e un altro membro, 40 minuti)

| Passo | Cosa fare | Esito atteso |
|---|---|---|
| 1. Missioni | Il membro apre la finestra di alcune missioni da chi le dà e da chi le ritira, mentre Muzio è online. | Dopo cinque minuti al massimo, fuori da dungeon e combattimenti, in **Impostazioni › Diagnostica › Differenze** Muzio vede solo quelle con un posto diverso dai dati. **Riporta** quelle che compaiono ma sono giuste. |
| 1b. Falsi allarmi | Dopo l'aggiornamento Muzio apre **Differenze**. Poi apre Camp Mojache (missione 7492) da uno degli araldi di Undercity o Thunder Bluff e Legends of Maraudon da Cavindra. | Le 15 righe esportate il 28 dicembre non ci sono più, e non ne compaiono di nuove per queste due missioni. |
| 2. Offline | Muzio esce, il membro apre un'altra missione fuori posto e fa `/reload`. Muzio rientra. | La differenza arriva entro dieci minuti, una volta sola. |
| 2b. Lunga assenza | Muzio resta fuori almeno un giorno mentre più membri giocano, poi rientra e resta collegato un'ora. | Le differenze arrivano a poco a poco, senza scatti. Se sono più di 100 la pagina mostra le prime 100 e dice quante sono. |
| 3. Già note | Il membro riapre la stessa missione, fa `/reload` e la riapre ancora. Se potete, la apre anche un terzo membro. | L'elenco non cambia: la riga resta una sola, con il numero di chi l'ha vista. |
| 4. Prezzi | Il membro apre venditori e maestri. Aspettate tre minuti. | Compaiono solo i prezzi diversi dai dati, non quelli scontati dalla reputazione. |
| 5. Bottino | Il membro apre il corpo di un boss in un dungeon, da solo o in gruppo con i tiri per gli oggetti. | Compaiono solo gli oggetti che i dati danno a un altro boss o a nessuno. Se non compare nulla va bene. **Riporta** gli oggetti che compaiono ma nella pagina del dungeon ci sono. |
| 6. Reputazione | Il membro consegna una missione elencata in **Reputazioni** e annota i punti scritti in chat. | Compare solo se i punti sono diversi da quelli della pagina. |
| 7. Ricette | Il membro apre un venditore che ha ricette. Aspettate tre minuti. | Compare solo se i dati non danno quel venditore per la ricetta. |
| 8. Esporta | Muzio preme **Esporta**, poi Ctrl+C, e incolla il testo nella chat del progetto. | Il testo è intero e non contiene nomi di membri. Poi **Togli le esportate** svuota l'elenco. |
