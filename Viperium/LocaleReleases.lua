local _, addon = ...
-- Versions: updates, Novità and what changed in each one, the newest first.
local L = addon.L

L.releaseInstalled = "Versione %s · %s"
L.releaseDebug = "Debug"
L.releaseOperational = "Operativa"
L.releaseShowChanges = "Mostra le novità dopo un aggiornamento"
L.releaseWhatsNew = "Novità di Viperium"
L.releaseDebugReports = "Versioni debug segnalate negli ultimi 30 giorni"
L.releaseDebugNone = "Nessuna versione debug trovata."
L.releaseDebugPlayer = "%s · %s"
L.releaseNews = "Novità"
L.releaseNewsClose = "Chiudi"
L.releaseWhatsNewTitle = "Novità di Viperium %s"
L.releaseGotIt = "Ho capito"
L.releaseUpdate = "È disponibile Viperium %s. Stai usando la versione %s."
L.releaseBlocked =
    "Viperium %s è obsoleto e ora è sospeso. Installa la versione %s o successiva per riattivarlo."
L.releaseChanges = {
    {
        version = "3.122.0",
        lines = {
            "Nuovo ordine: una scelta sola dice chi mette i materiali: li dai tu, li mette l'artigiano o un po' a testa.",
            "Bottino: in cima i pezzi che ti migliorano. Missioni: gli stessi ! e ? del gioco. In Opzioni scegli il tasto che apre Viperium.",
        },
    },
    {
        version = "3.121.0",
        lines = {
            "Il riquadro di un oggetto dice se è meglio del tuo e se è nel tuo Percorso BIS. Si spegne in Opzioni > Durante il gioco.",
            "Panoramica per chi inizia: in cima i primi passi con l'addon e, sotto il livello 50, la zona adatta al posto del Percorso BIS.",
        },
    },
    {
        version = "3.120.0",
        lines = {
            "Nuovo evento: scegli il dungeon e il giorno, il resto si compila automaticamente. «Crea evento» c'è anche nella pagina di un dungeon, per chi può.",
            "Pagina di un raid: sotto la risposta c'è «Prima del raid», con livello e accesso, soft reserve, pezzi pre-raid e strategie. Panoramica ricorda le soft reserve da scegliere.",
        },
    },
    {
        version = "3.119.0",
        lines = {
            "I ruoli si chiamano ovunque Tank, Healer e DPS, anche nelle guide e nell'app per PC.",
            "Bottino dei Dungeon: un pezzo di armatura più leggera che può migliorarti ora sta tra i tuoi, non più sotto «Per altre classi».",
            "Equipaggiamento: un pezzo che hai in borsa mostra la stessa percentuale in tutte le pagine.",
        },
    },
    {
        version = "3.118.0",
        lines = {
            "Bottino del raid: chi entra a serata iniziata vede anche i pezzi già usciti. Due pezzi uguali non si confondono più. Se cambia chi distribuisce, tutti vedono la stessa serata.",
            "Soft reserve: una scelta fatta subito dopo la riapertura delle prenotazioni non va più persa.",
            "Reclutamento: un solo riquadro per persona. Chi rientra sa chi ha già ricevuto un no e dove si è appena scritto in General.",
            "Dopo un aggiornamento a gioco aperto, se bisogna riaprire il gioco lo dice sempre la chat.",
        },
    },
    {
        version = "3.117.0",
        lines = {
            "App per PC 0.3.15: corretti 24 elenchi delle guide che non erano allineati.",
        },
    },
    {
        version = "3.116.0",
        lines = {
            "Bottino dei Raid, con Master Loot: quando si apre il corpo di un boss tutti vedono i pezzi, i propri soft reserve e quali sono BIS o migliori per la propria build.",
            "Tiri del bottino con Need, Greed e Pass, a tempo: conta solo il numero di /roll. Il responsabile del bottino avvia il tiro e consegna. /vm bottino mostra chi ha avuto ogni pezzo e perché.",
            "Soft reserve: chi organizza può prenotare anche per chi non è in gilda, scrivendo il nome.",
            "App per PC 0.3.14: nelle guide dell'app ci sono tutte le nostre immagini, 702.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file e immagini nuovi.",
        },
    },
    {
        version = "3.115.0",
        lines = {
            "App per PC 0.3.13: le guide dell'app hanno le nostre immagini, 687 tra boss, abilità, talenti e consumabili.",
        },
    },
    {
        version = "3.114.0",
        lines = {
            "Guide di classe con QuestIT: i nomi tradotti dentro le frasi hanno l'articolo giusto, per esempio «la Furtività».",
        },
    },
    {
        version = "3.113.0",
        lines = {
            "Guide di classe: abilità, oggetti, luoghi e personaggi sono in italiano solo se QuestIT è attivo, con i nomi che usa lui. Altrimenti restano in inglese.",
            "Guide di classe: le statistiche che si trovano su pochi oggetti, come Expertise, stanno in fondo sotto «Su pochi oggetti».",
        },
    },
    {
        version = "3.112.0",
        lines = {
            "Soft reserve: si prenotano solo equipaggiamento, ricette, oggetti missione, libri di classe, pezzi dei set da consegnare e la borsa di Onyxia. Cavalcature e collezioni no.",
            "Amministrazione, Raid: un interruttore riporta le soft reserve su tutto il bottino.",
        },
    },
    {
        version = "3.111.0",
        lines = {
            "App per PC 0.3.12: due pagine nuove, Dungeon e Raid e Classi, con le guide dell'addon. Si leggono anche a gioco chiuso.",
        },
    },
    {
        version = "3.110.0",
        lines = {
            "Feste del gioco: i capitoli stanno in una riga, con due feste insieme c'è il menu «Cambia festa», e ciò che hai già sta in una riga che si apre.",
            "Oggetti speciali: una sola scelta, Da ottenere, Ottenuti o Tutti, con i tipi come titoli nella lista.",
            "Reputazioni: la lista di ciò che puoi avere si chiama «Prossime ricompense».",
        },
    },
    {
        version = "3.109.0",
        lines = {
            "Professioni: il passo da fare adesso è aperto, gli altri sono una riga. Accanto a ogni materiale scegli se raccoglierlo o comprarlo all'asta.",
            "Professioni: prezzi e motivi stanno dietro «Perché questa ricetta?».",
            "Missioni di classe: un passo aperto alla volta con la sua mappa, e i premi accanto al titolo.",
        },
    },
    {
        version = "3.108.0",
        lines = {
            "Dungeon e Raid: la pagina di ogni Dungeon ha tre capitoli, Boss, Missioni e Bottino, e un solo tasto principale: Cerca compagni fuori, Apri Seguimi dentro.",
            "La pagina di un boss comincia dal tuo ruolo, poi Come si affronta e Da evitare. Gli altri ruoli si aprono con un clic.",
        },
    },
    {
        version = "3.107.0",
        lines = {
            "Reputazioni si trova ora sotto Esplora nel menu, dopo Dungeon. La pagina è la stessa.",
        },
    },
    {
        version = "3.106.0",
        lines = {
            "Guide di classe più ordinate: la build si cambia dal menu «Cambia build» in alto, e i capitoli sono cinque, sei nel PvP.",
            "Guide di classe: ogni abilità è spiegata una volta sola, in Rotazione, passando il mouse sulla sua riga.",
        },
    },
    {
        version = "3.105.0",
        lines = {
            "Percorso BIS: due soli obiettivi tra cui scegliere, Pre-raid BIS e BIS.",
            "Dopo questo aggiornamento chiudi e riapri il gioco.",
        },
    },
    {
        version = "3.104.0",
        lines = {
            "Percorso BIS › Cosa fare: prima trovi ciò che puoi finire al tuo livello, dal più semplice. Poi un passo «Sali al livello» dice cosa si apre salendo.",
        },
    },
    {
        version = "3.103.0",
        lines = {
            "Percorso BIS: corretto l'errore al primo clic su un riquadro di Cosa fare, ora il dettaglio si apre subito.",
            "Professioni e Guidami: per ciò che si compra leggi chi lo vende, la zona e le coordinate, anche per le ricette in vendita.",
            "Oggetti lasciati dai nemici: Mostra sulla mappa fa vedere tutti i posti in cui si trova quel nemico, e la freccia porta dove ce ne sono di più.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.102.0",
        lines = {
            "Quadro › Reclutamento › Rendimento, pagina nuova: quali zone, fasce orarie e giorni danno più risposte, quanti sono entrati e a che livello.",
            "Reclutamento: in Contatti si legge l'ultima frase di chi ha scritto, con un clic si apre tutta la conversazione.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.101.0",
        lines = {
            "Reclutamento: quando un tuo contatto entra in gilda puoi dargli il benvenuto con un clic, in chat di gilda e in privato. Mai in automatico.",
            "Reclutamento: in Contatti un clic su un nome mostra tutta la conversazione fino all'invito.",
        },
    },
    {
        version = "3.100.0",
        lines = {
            "Shadowfang Keep in Seguimi: ogni piano usa la mappa del gioco. La sala da pranzo e la sala di Springvale hanno una pagina propria, così i nomi non si coprono più.",
            "Reclutamento: da ora si contano messaggi, risposte e nuovi entrati per zona, ora e giorno. La pagina con i risultati arriva più avanti.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.99.0",
        lines = {
            "Mappe dei Dungeon nuovi: 11 Dungeon e Raid di Forever mostrano le stanze vere della minimappa sotto la strada da seguire.",
            "Con il gioco in italiano anche i Dungeon classici mostrano le stanze della minimappa.",
            "Percorso BIS: in Cosa fare ogni riquadro si apre con un clic e spiega chi lascia i pezzi, dove si consegnano e i passi in ordine.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.98.0",
        lines = {
            "Mappe dei Dungeon: 25 Dungeon, ali e Raid classici mostrano la mappa del gioco nelle guide e in Seguimi, con boss, nomi e strada disegnati sopra.",
            "Blackmaw Hold e The Barrow Deeps hanno mappe dipinte. Cinque pavimenti dipinti sotto i disegni degli scontri.",
            "Percorso BIS › Cosa fare: in primo piano c'è il pezzo finale della tua build. I pezzi del primo set da consegnare stanno sotto, in «Prendi».",
            "Percorso BIS: il menu in alto a destra mostra il percorso di un'altra build della tua classe.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.97.0",
        lines = {
            "Raid di gilda: contano anche i pezzi in borsa e in banca, come nel Quadro. La pagina mostra la percentuale e i posti da migliorare, mai i pezzi.",
            "Di chi ha una versione prima della 3.96.0 contano ancora solo i pezzi addosso.",
        },
    },
    {
        version = "3.96.0",
        lines = {
            "Quadro › Equipaggiamento, per capogilda e vice: al 60 quanti posti possono migliorare molto rispetto al Bis pre-raid, con un clic sul nome i pezzi a confronto.",
            "Sotto il 60 il Quadro conta i posti vuoti e i pezzi vecchi. In fondo, i Dungeon e gli artigiani che aiutano di più.",
            "Chi è al 60 condivide con la gilda il suo pezzo migliore per ogni posto da migliorare, anche se è in borsa o in banca. Il resto di borse e banca non parte mai.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono due file nuovi.",
        },
    },
    {
        version = "3.95.0",
        lines = {
            "Reclutamento: chi segni «Non interessato» o «Non riguarda noi» non ricompare più, nemmeno se riscrive.",
        },
    },
    {
        version = "3.94.0",
        lines = {
            "Seguimi in Sunken Temple: la sala d'ingresso ha il nord in alto, come la minimappa e le altre mappe.",
            "Reclutamento: con più di tre conversazioni aperte le altre sono contate nel «+N», senza suono.",
        },
    },
    {
        version = "3.93.0",
        lines = {
            "Reclutamento: chi ti risponde ha una scheda sola. Da quando gli rispondi, anche scrivendo in chat, resta una riga silenziosa con il nome e «Invita».",
            "La X toglie la riga fino alla fine della conversazione. Chi riscrive dopo un quarto d'ora ricompare con il suo messaggio.",
        },
    },
    {
        version = "3.92.0",
        lines = {
            "Percorso BIS, pagina nuova sotto Migliora: cosa fare adesso e cosa ti manca, posto per posto. È anche la prima scheda della Panoramica.",
            "Obiettivi ora si chiama Raid di gilda.",
            "Soft reserve nei Raid: nell'evento del calendario scegli i pezzi che vuoi e vedi chi altro li vuole. Sull'oggetto compare «Prenotato da».",
            "Chi organizza sceglie il Raid, quante soft reserve a testa e, se serve, le hard reserve.",
            "Le prenotazioni si chiudono 15 minuti prima del Raid o a mano. Chi non ha scelto riceve un avviso un'ora prima della chiusura.",
            "Le soft reserve arrivano solo a chi ha questa versione.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono file nuovi.",
        },
    },
    {
        version = "3.91.0",
        lines = {
            "Pezzi pre-raid e BIS: la guida dice tutto ciò che un pezzo chiede, con quanto ti manca.",
            "Secondo set dei Dungeon: a che missione di Mokvar sei, quale pezzo del primo set portare e in quale Dungeon si trova.",
            "Pezzi di Pix Xizzix: quanti Tarnished Undermine Real hai, quanti ne mancano e quanti ne dà ogni Dungeon.",
            "Pezzi venduti con una reputazione: i punti che mancano e come farli, dentro la guida del pezzo.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: ci sono due file nuovi.",
        },
    },
    {
        version = "3.90.0",
        lines = {
            "App per PC (0.3.11): se l'addon si aggiorna mentre giochi, le immagini restano al loro posto finché non chiudi il gioco.",
        },
    },
    {
        version = "3.89.0",
        lines = {
            "Illustrazioni: corretto il modo in cui l'addon le carica, dopo i riquadri verdi della 3.88.0.",
            "Se arrivi dalla 3.87.0 o prima chiudi e riapri il gioco: finché resta aperto molte immagini sono verdi.",
        },
    },
    {
        version = "3.88.0",
        lines = {
            "Tre mappe dipinte: le grotte di The Barrow Deeps, il piano basso di Sunken Temple e la valle di Blackmaw Hold.",
            "Icone dell'addon ridipinte e illustrazioni più leggere: il pacchetto da scaricare passa da 30 a 18,5 MB.",
            "App per PC (0.3.10): icone e scene ridipinte nello stesso stile.",
            "Serve l'app per PC 0.3.9. Dopo questo aggiornamento chiudi e riapri il gioco.",
        },
    },
    {
        version = "3.87.0",
        lines = {
            "Equipaggiamento: non viene più consigliato un pezzo che hai già addosso.",
        },
    },
    -- The stable version after 3.65.0: its notes sum up the trials between them.
    {
        version = "3.86.0",
        lines = {
            "Nuove illustrazioni per dungeon, reputazioni, professioni ed eventi. Mappe dei dungeon con pavimenti di pietra e muri.",
            "Panoramica › Alla tua portata: pezzi, borse e oggetti utili che puoi avere ora, con cosa ti danno e dove si prendono.",
            "Missioni: «Portami qui» per tutte le missioni del diario, con scritto dove si fanno o a chi si consegnano.",
            "Missioni: una missione consegnata o abbandonata sparisce subito dall'elenco.",
            "Compagni › Chi puoi aiutare: chi sa fare borse vede a chi servono. La gilda vede solo quanto è grande la tua borsa più piccola, mai cosa c'è dentro.",
            "Reclutamento: un suono quando la campagna parte e quando il tasto per scrivere in General è pronto. Dopo «Scrivi» hai «Invita» a portata di clic.",
            "Guide di classe, reputazioni e guide dei dungeon ricontrollate e corrette.",
            "Pronto per la prossima versione del gioco, la 1.60.2: l'addon non si spegne con l'aggiornamento.",
            "App per PC: dopo un aggiornamento ti dice se basta /reload o se devi chiudere e riaprire il gioco. Quella del Microsoft Store trova e installa le proprie nuove versioni.",
        },
    },
    -- The first stable version after 3.23.1: its notes sum up the trials between
    -- them, or the first update of a member would list more than forty versions.
    -- What each trial changed is in CHANGELOG.md.
    {
        version = "3.65.0",
        lines = {
            "Nuovo aspetto: menu di simboli a sinistra e più spazio alle pagine. Il tasto in fondo al menu mostra i nomi.",
            "Seguimi: nei dungeon e nei Raid ti porta da un boss all'altro, con la mappa e la strategia. Compare quando entri.",
            "Dungeon: «Portami qui» fino all'entrata, le missioni nell'ordine giusto e quelle da condividere con i compagni.",
            "Equipaggiamento: al massimo cinque scelte per pezzo, con la guida per ottenerle e il segno su «Bis pre-raid» e «Bis raid».",
            "Obiettivi: quanto tu e la gilda siete vicini al prossimo Raid.",
            "Professioni: Guidami spiega ogni passo e ti porta dal mercante o dal maestro.",
            "Compagni: chi puoi aiutare, e Cerca compagni anche fuori gilda.",
            "Gilda › Reclutamento: chi vuole partecipa e scrive in General a turno, con un clic.",
            "App per PC: con «Accedi con Discord» in gioco vedi chi è online su Discord.",
            "Nomi del gioco in inglese; in italiano solo con QuestIT attivo. Più di cento errori corretti.",
        },
    },
    {
        version = "3.23.1",
        lines = {
            "Sunken Temple: la guida mostra in che ordine cliccare le statue sui balconi.",
            "La guida resta sui sei difensori finché non li hai segnati tutti.",
            "Si parte da Atal'alarion, facoltativo: con Salta passi ai difensori.",
        },
    },
    {
        version = "3.23.0",
        lines = {
            "Missioni di classe: i passi dicono cosa serve prima, dove farli e come capire se è riuscito.",
            "Nei passi i nomi si possono cliccare, e la mappa è più chiara.",
            "I trinket hanno lo stesso nome in tutto l'addon.",
        },
    },
    {
        version = "3.22.0",
        lines = {
            "Ogni pezzo di equipaggiamento dice come ottenerlo, con la mappa di dove si trova.",
            "Le mappe mostrano tutti i dettagli, anche delle zone che non hai esplorato.",
            "Sunken Temple: la guida ti accompagna passo passo dentro il dungeon.",
        },
    },
    {
        version = "3.21.0",
        lines = {
            "Una freccia ti porta al posto scelto sulla mappa e, con Seguimi, al passo dopo.",
            "Dai dettagli delle missioni di classe e dei dungeon apri la loro guida.",
            "I dati del gioco stanno ora in ViperiumDB, che l'app installa automaticamente a gioco chiuso.",
        },
    },
    {
        version = "3.20.0",
        lines = {
            "Professioni: tutte le guide hanno lo stesso aspetto, con il percorso e i materiali.",
            "{Forgiatura|Blacksmithing} con {Estrazione|Mining} e {Alchimia|Alchemy} con {Erbalismo|Herbalism} si seguono insieme, con un solo Seguimi.",
            "Per ogni materiale scegli se raccoglierlo o comprarlo all'asta, con il costo accanto.",
        },
    },
    {
        version = "3.19.0",
        lines = {
            "Guida di classe: nuova scheda Missioni, con una guida per ogni missione della tua classe.",
            "Dungeon & Raid (prima Avventure) ti dice quali missioni preparare prima di partire.",
            "Più ruoli per personaggio, icone nuove, testi più chiari e Seguimi attento a posta e asta.",
        },
    },
    {
        version = "3.18.2",
        lines = {
            "Seguimi mostra ogni passo nello stesso ordine: cosa fare, i materiali, poi dove e a che prezzo.",
            "Dopo un aggiornamento Viperium si apre sulla Home.",
        },
    },
    {
        version = "3.18.1",
        lines = {
            "Niente più scatti quando crei, compri materiali o raccogli con Seguimi attivo.",
            "Seguimi finisce il passo iniziato e ti dice se un materiale conviene crearlo o comprarlo.",
        },
    },
    {
        version = "3.18.0",
        lines = {
            "Eventi, annunci e ordini arrivano anche quando chi li ha creati non è collegato.",
            "Per me e Guida di classe: valori e guide anche per le build contro altri giocatori.",
            "Più missioni e professioni consigliate a chi inizia, e pagine più leggere da aprire.",
        },
    },
    {
        version = "3.17.0",
        lines = {
            "Ricette: per ognuna c'è scritto dove si trova. Reputazioni: missioni e prezzi completi.",
            "Le gare di caccia contano di nuovo le uccisioni. Per me: le armi sono valutate meglio.",
            "Guida dei dungeon: icone per tutte le abilità dei boss e mappe nuove per due raid.",
        },
    },
    {
        version = "3.16.0",
        lines = {
            "Nuova sezione Guida di classe: la guida della tua classe, divisa per build.",
            "Spiega come si gioca sia contro i mostri sia in PvP.",
        },
    },
    {
        version = "3.15.0",
        lines = {
            "Dungeon & Raid: guide complete per raid e dungeon lunghi, con mappe e volti dei boss.",
            "Le missioni sulla mappa portano dove si prendono, si fanno o si consegnano, secondo a che punto sei.",
            "Per me: build corretta per il {Paladino|Paladin} e niente stoffa a chi porta armature più pesanti.",
        },
    },
    {
        version = "3.14.0",
        lines = {
            "Per me: cerca migliorie ovunque, anche tra missioni, mercanti, ricette, nemici e PvP.",
            "Per me: valori più precisi per ogni build e ordine corretto per guadagno.",
            "Nuova sezione Curiosità & Mondo, con gli eventi del gioco e la Collezione.",
        },
    },
    {
        version = "3.13.0",
        lines = {
            "Nuova pagina Collezione, in Progressione: missioni con ricompense particolari, come il sacco a pelo.",
            "In Eventi, la guida agli eventi del gioco mentre sono in corso, a partire {dalla Vigilia di Grande Inverno|dal Feast of Winter Veil}.",
            "Per me: contano anche i bonus dei set e gli effetti più difficili, come evocazioni, cure e scudi.",
        },
    },
    {
        version = "3.12.0",
        lines = {
            "Gare di caccia: contano tutte le uccisioni, anche con tanti iscritti. Per vederle serve questa versione.",
            "Per me: contano molti altri effetti degli oggetti, come i danni e il mana che scattano mentre combatti.",
            "App per PC: può aggiornarsi automaticamente, se attivi l’opzione.",
        },
    },
    {
        version = "3.11.0",
        lines = {
            "Per me: gli {incantamenti|enchant} non contano più nel confronto, e contano gli effetti degli oggetti.",
            "Guidami non si ferma più sui materiali senza provenienza e sceglie meglio la ricetta che conviene.",
            "App per PC: due pulsanti aprono Discord e Telegram della gilda.",
        },
    },
    {
        version = "3.10.0",
        lines = {
            "Per me: una build scelta a mano mostra di nuovo le migliorie, anche se indossi oggetti incantati.",
            "Discord e Telegram: due pulsanti in fondo al menu. Un clic, Ctrl+C e hai il link d’invito.",
            "Gare e tornei: il capogilda può assegnare o togliere punti e Scaglie, iscrivere e rimuovere, con un motivo.",
        },
    },
    {
        version = "3.9.0",
        lines = {
            "Nuova finestra Dove farmare: le zone migliori per erbe, minerali, pelli e pesca, con la mappa delle aree più ricche.",
            "“Vai all’area” mette il segnalino sulla mappa e lo sposta quando passi alla successiva.",
            "Si apre da Progressione › Professioni e da Guidami. I posti nuovi che trovi si aggiungono per tutta la gilda.",
        },
    },
    {
        version = "3.8.0",
        lines = {
            "L’addon corregge automaticamente prezzi, pesca e materiali con quello che la gilda vede giocando.",
            "Gare e tornei li creano e li gestiscono solo Signore e Vicario.",
            "Più dati: 49 missioni di zona, percentuali di pesca per ogni zona e prezzi delle ricompense di reputazione.",
        },
    },
    {
        version = "3.7.0",
        lines = {
            "Equipaggiamento: riconosce la tua specializzazione dai talenti, per tutte le classi, e valuta gli oggetti per quella.",
            "Guidami segue tutte le professioni: cosa fare adesso, dove, con quali materiali e cosa viene dopo.",
            "Il passo più economico lo calcola l’addon dai tuoi materiali, ricette e prezzi, non più dalle guide online.",
        },
    },
    {
        version = "3.6.5",
        lines = {
            "Professioni: confronta anche le ricette che si trovano solo come bottino, se qualcuno le vende all’asta.",
            "{Cucina|Cooking}, da sola o con la {Pesca|Fishing}: ti consiglia la ricetta più conveniente anche lontano da un fuoco.",
            "Quando devi raccogliere materiali ti dice sempre la zona e, per pelli e carne, quali creature uccidere.",
        },
    },
    {
        version = "3.6.4",
        lines = {
            "Professioni e Guidami: confronta anche le ricette che non conosci ancora e ti dice dove impararle o comprarle.",
            "Le ricette verdi non vengono più consigliate se ne hai di gialle o arancioni.",
            "Guidami, {Conciatura|Leatherworking}: la proposta di convertire le pelli ora compare davvero.",
        },
    },
    {
        version = "3.6.3",
        lines = {
            "Avvisi rifatti: più piccoli e più chiari. Trascinali dove vuoi, o scegli posto e suono in Notifiche › Aspetto e suoni.",
            "Viperium non si apre più automaticamente dopo un aggiornamento: le novità ti aspettano quando lo apri tu.",
            "Professioni e Guidami: ricetta più conveniente, contando anche quanto ricavi dai pezzi, e pelli da convertire.",
        },
    },
    {
        version = "3.6.2",
        lines = {
            "Scegli gli avvisi: i suoni della ricerca compagni e gli avvisi degli eventi si possono riaccendere.",
            "Competizioni: i pulsanti di chi organizza si leggono interi anche con la finestra piccola.",
            "Un evento cancellato in gioco risulta annullato anche su Discord, con la app aggiornata.",
        },
    },
    {
        version = "3.6.1",
        lines = {
            "Cerca compagni: per un dungeon vedi solo le sue missioni, prima quelle che hai già nel diario.",
            "I clic e la rotella sopra la finestra di Viperium non arrivano più al gioco sotto.",
            "Eventi: chi li organizza e i gradi alti possono modificarli, terminarli o cancellarli anche in corso.",
        },
    },
    {
        version = "3.6.0",
        lines = {
            "Gare di pesca: il bottino di 46 zone con le percentuali di cattura e i punti suggeriti.",
            "Campi di battaglia: la gara può valere su più partite, con la migliore, la media o la somma.",
            "Tornei: ogni tappa dà punti in base al piazzamento e può valere doppio.",
            "Competizioni e tornei: pagine ridisegnate, con classifiche e storico più chiari.",
            "Dungeon & Raid › Gruppi si apre di nuovo.",
        },
    },
    {
        version = "3.5.0",
        lines = {
            "Gilda › Discord: chi è nei canali vocali, con il personaggio di chi ha scritto il proprio nome.",
            "App Viperium per PC: aggiorna l’addon automaticamente e ricorda gli eventi.",
            "Gli eventi mostrano anche le risposte date su Discord.",
        },
    },
    {
        version = "3.4.1",
        lines = {
            "Immagini nuove per professioni, competizioni, tornei e Gilda; le liste vuote spiegano come iniziare.",
            "Guida: tutti i boss hanno una strategia e le abilità hanno icona e descrizione.",
            "Reputazioni: nuove guide per Gelkis, Magram e Ravasaur; missioni di sette fazioni completate con i punti di Forever.",
            "Home conosce Riverglades, Shen’dralas e Mount Hyjal.",
        },
    },
    {
        version = "3.4.0",
        lines = {
            "Nuova ricerca compagni: schede con i posti del gruppo, avviso a chi trova missioni, oggetti o ricette nel dungeon, finestra accanto alla minimappa.",
            "Nuova pagina Dungeon & Raid › Guida: come affrontare i 37 dungeon e raid, con nemici e posizioni per ogni boss.",
            "Guide complete delle reputazioni, con immagini, missioni, punti e ricompense.",
            "Con due specializzazioni l’equipaggiamento è valutato per entrambe.",
            "Per me: un solo elenco che scorre con la rotella; si apre solo il gruppo con l’oggetto migliore.",
            "Ricette mancanti è completa al login; se la professione non è mai stata letta c’è il tasto Apri.",
            "Per me è pronto alla chiusura della schermata di caricamento.",
            "Ricette: In mio possesso mostra le ricette in borsa, in banca e nella posta.",
            "Etichette più chiare: Dungeon e Raid al posto di Spedizione e Incursione.",
        },
    },
    {
        version = "3.3.0",
        lines = {
            "Al login si caricano anche ricette e ricompense delle reputazioni; la schermata resta fino alla fine, con Entra subito.",
            "Nuova pagina Bottini con le immagini dei dungeon, i boss e le schede degli oggetti.",
            "Home raggruppata per tipo, una sola ricetta consigliata per professione e costi delle ricette in Guidami.",
            "Liste ordinabili in Ricette, Per me e In gilda; con QuestIT attivo i nomi sono in italiano.",
        },
    },
    {
        version = "3.2.3",
        lines = {
            "Le notifiche hanno una pagina tutta loro, dalla campanella; le opzioni restano in Impostazioni.",
            "Reputazioni: scheda Ricompense con filtro Per me / Tutte e liste complete.",
            "Attunement diventa Sblocca accesso e spiega come ottenere la chiave; i pulsanti della mappa chiudono la finestra.",
            "In Equipaggiamento selezione e dettaglio restano fermi mentre la lista si completa.",
        },
    },
    {
        version = "3.2.2",
        lines = {
            "Equipaggiamento non resta più in caricamento dopo il login: la lista compare subito e si completa automaticamente.",
            "Gli oggetti con {resistenze|Resistance} o {potenza d'attacco|Attack Power} contro un tipo di nemico vengono proposti normalmente.",
            "{Difesa|Defense}, {parata|Parry} e {blocco|Block} entrano nei punteggi con i valori verificati in gioco, e i rating valgono a ogni livello.",
        },
    },
    {
        version = "3.2.1",
        lines = {
            "Diagnostica mostra {difesa|Defense}, {parata|Parry} e {blocco|Block} direttamente nella tabella Stato.",
            "Professioni mostra quanto costano i materiali, con i prezzi di World of Tools, di Auctionator o letti da Viperium alla casa d'aste.",
            "Guidami sulla mappa, l'apertura delle ricette e alcune note sui talenti funzionano anche sull'ultima build del gioco.",
        },
    },
    {
        version = "3.2.0",
        lines = {
            "Professioni: percorso completo da 1 a 300 per {Alchimia|Alchemy}, {Forgiatura|Blacksmithing}, {Incantamento|Enchanting}, {Ingegneria|Engineering} e {Sartoria|Tailoring}.",
            "Durante una competizione a cui partecipi, una piccola finestra mostra punti, posizione e Scaglie in palio.",
            "Il saldo delle Scaglie compare sotto il pulsante della minimappa, e Guidami è disponibile per tutti.",
        },
    },
    {
        version = "3.1.1",
        lines = {
            "Diagnostica mostra le conversioni di {difesa|Defense}, {parata|Parry} e {blocco|Block} lette dal gioco.",
        },
    },
    {
        version = "3.1.0",
        lines = {
            "Le build scelte a mano sotto il livello 60 valutano {schivata|Dodge}, {impatto|Hit}, {critico|Crit}, {celerità e perizia|Haste e Expertise} come la build automatica, così propongono anche quegli oggetti.",
        },
    },
    {
        version = "3.0.9",
        lines = {
            "Al login Viperium prepara in anticipo i dati lenti e li salva per le volte successive. Se apri la finestra prima che abbia finito, vedi la schermata di caricamento.",
            "Le build scelte a mano propongono anche armi, ricompense delle missioni, oggetti degli artigiani e offerte della gilda.",
            "La lista di Per me non sparisce più quando sale un'abilità, raccogli un bottino o cambi equipaggiamento.",
            'Testi dell’addon riscritti in parole più semplici: meno "da verificare" e "rilevato", più indicazioni su cosa fare.',
        },
    },
    {
        version = "3.0.8",
        lines = {
            "Per me propone di nuovo oggetti anche con una build scelta a mano (per esempio {Orso|Bear} · difesa), e cambiare build non ricarica la lista.",
            "Portami alla prossima missione (prima Traccia la prossima tappa) e Mostra sulla mappa funzionano di nuovo, e gli istruttori seguono la città della tua {pietra del ritorno|Hearthstone}.",
            "Per me, Confronta, Tornei, Competizioni e Reputazioni hanno la nuova grafica del mockup.",
        },
    },
    {
        version = "3.0.7",
        lines = {
            "Per me controlla anche anelli, {monili|Trinket} e armi, rispettando le armi che sai usare, e propone di nuovo le tuniche per il torso.",
        },
    },
    {
        version = "3.0.6",
        lines = {
            "Equipaggiamento si carica molto più in fretta e non torna più al caricamento a ogni oggetto ricevuto o punto di abilità.",
            "Per me cerca le migliorie in tutti i dungeon adatti al tuo livello, non più solo in pochi dungeon di basso livello.",
            "Nuovi dettaglio dell'oggetto, Confronta e scelta della build: percentuali per ruolo, solo le statistiche che cambiano, niente testo tecnico.",
        },
    },
    {
        version = "3.0.5",
        lines = {
            "Nuova intestazione con immagine e immagini di contesto in Gilda, Sblocca accesso, Reputazioni, Eventi e Bottini.",
        },
    },
    {
        version = "3.0.4",
        lines = {
            "Guidami rifatto: una finestra che puoi spostare, ridimensionare e comprimere, con passo attuale, materiali, passo successivo e mappa.",
            "La lettura delle ricette resta salvata tra un login e l'altro: basta aprire la professione una volta.",
            "Immagini di contesto nelle pagine e bordi più netti; corretto il pulsante Bottino in Consigliate e i simboli che comparivano come rettangoli.",
        },
    },
    {
        version = "3.0.3",
        lines = {
            "Home: consigli utili a ogni livello (missioni, professioni, reputazioni) e una pagina Personalizza più semplice.",
            "Nuova pagina Progressione › Reputazioni, con passi, ricompense e mappa.",
            "Nuova pagina Dungeon & Raid › Bottini, ordinata per boss, con filtri per classe e slot e la ricerca in tutti i dungeon.",
            "Le mappe si aprono in un solo posto (anche con World of Tools); corretti Profilo artigiano e il cambio di dimensione nelle Opzioni.",
        },
    },
    {
        version = "3.0.2",
        lines = {
            'Equipaggiamento: corretta la lettura degli oggetti che faceva finire tutto in "Da verificare"; ogni riga ha icona, slot, oggetto attuale, tooltip e miglioria in percentuale per ruolo.',
            "La lista Per me resta salvata tra un login e l’altro e compare subito.",
            'Professioni, Esperienza e Sblocca accesso rifatti: percorso guidato con materiali, tre colonne per le missioni con "Traccia la prossima tappa", mappa per i passi degli attunement.',
        },
    },
    {
        version = "3.0.1",
        lines = {
            "Nuova grafica in tutte le pagine, allineata al progetto approvato: Home con le cose da fare oggi, menu comprimibile, scheda del personaggio e Scaglie in alto.",
            "Equipaggiamento rifatto: migliorie raggruppate per fonte o per slot, con il dettaglio dell’oggetto a destra.",
            "Corretti l’errore all’apertura di Progressione, i controlli sovrapposti e il testo che spariva passando il mouse sul menu.",
        },
    },
    {
        version = "3.0.0",
        lines = {
            "Progressione riunisce Equipaggiamento, Esperienza, Professioni e Sblocca accesso; per {Conciatura|Leatherworking}, Guidami ti accompagna tappa per tappa nella raccolta dei materiali.",
            "Nuove gare Campi di battaglia: ogni partecipante conta Onore, vittorie e uccisioni onorevoli in tutti i campi o in uno scelto. Le gare si possono modificare o abbandonare.",
            "I tornei seguono le gare collegate: data, titolo, annullamento e classifica nascosta passano alla tappa.",
            "Avvisi in tre livelli: gli importanti compaiono a schermo, i medi come breve avviso, i bassi restano nel centro notifiche; ogni categoria si può regolare.",
            "Artigiani: {incantamenti|enchant} ordinabili come servizio con conferma di ricezione, e ordini segnalati come incompatibili quando l’artigiano perde la professione.",
            "Calendario: eventi ricorrenti ogni giorno, settimana, due settimane o mese, annullamento anche delle date successive, posti riservati per ruolo fino alla chiusura delle iscrizioni.",
            "Viperium 3.0 non scambia dati con le versioni 2.x: aggiorna per restare in contatto con la gilda.",
        },
    },
    {
        version = "2.17.0",
        lines = {
            "Per me raggruppa indossato, alternative e fonti per dieci slot della build attiva.",
            "Le fonti coincidenti di missione o dungeon non duplicano la riga; Fonti per slot resta disponibile.",
        },
    },
    {
        version = "2.16.0",
        lines = {
            "Equipaggiamento riunisce le migliorie e le fonti per slot.",
            "Dalle fonti puoi tornare al confronto aperto e distinguere i requisiti dallo sforzo stimato.",
        },
    },
    {
        version = "2.15.2",
        lines = {
            "In Equipaggiamento trovi le prime fonti per {Mani e Dorso|Hands e Back}, quando il confronto conferma un vantaggio.",
            "Per {Collo|Neck}, Viperium può suggerire Indoctrinated Choker quando Tome of Twilight è pronta da consegnare.",
        },
    },
    {
        version = "2.15.0",
        lines = {
            "La Panoramica apre le sezioni di Equipaggiamento, Esperienza, Professioni e Sblocca accesso.",
            "Puoi scegliere lo slot da migliorare e filtrare le ricompense in base alla fonte disponibile.",
            "Professioni distingue i materiali mancanti da quelli non verificabili; Diagnostica raccoglie i controlli in un unico rapporto locale.",
        },
    },
    {
        version = "2.14.1",
        lines = {
            "Gli sblocchi di professione partono dalla missione introduttiva che hai già nel diario.",
            "Le attività hanno schede illustrate con ricompense e materiali consultabili passando sull’icona.",
            "In Spedizioni puoi consultare il bottino per boss e vedere da quali missioni cominciare.",
        },
    },
    {
        version = "2.14.0",
        lines = {
            "Attività consigliate conserva gli ultimi risultati e adatta le tab alla larghezza della finestra.",
            "La scheda Spedizioni mostra il bottino catalogato. Apri Bottino per consultare gli oggetti e i relativi tooltip.",
        },
    },
    {
        version = "2.13.0",
        lines = {
            "La Panoramica propone zone in cui fare più missioni adatte al tuo livello.",
            "Attività consigliate indica come sbloccare i gradi delle professioni, quali ricette creare e dove cercare le pelli che ti mancano.",
        },
    },
    {
        version = "2.12.0",
        lines = {
            "Nel tuo profilo, Magie e oro mostra il saldo, il grimorio e quanto potrebbero costare gli acquisti.",
            "Attività consigliate riconosce le missioni di tutte le classi e confronta più ricompense con il tuo equipaggiamento.",
        },
    },
    {
        version = "2.11.4",
        lines = {
            "Membri si apre su Solo online e raccoglie i filtri aggiuntivi in un pannello.",
            "Il profilo ha schede per riepilogo, equipaggiamento, talenti e ricette, con icone e tooltip degli oggetti.",
        },
    },
    {
        version = "2.11.3",
        lines = {
            "La Panoramica mette in primo piano ricompense e fonti in schede scorrevoli.",
            "Le ricette vincolate sono nascoste dalle ricette mancanti dello Scambio ricette.",
        },
    },
    {
        version = "2.11.2",
        lines = {
            "I consigli in Migliorie mostrano l’icona e il tooltip di ciascun oggetto.",
        },
    },
    {
        version = "2.11.1",
        lines = {
            "I consigli di equipaggiamento rispettano il tipo di {armatura|Armor} di classe e livello.",
            "Il {Paladino|Paladin} {Castigo|Retribution} ha una valutazione dedicata alle statistiche fisiche, ai danni sacri e all’arma.",
        },
    },
    {
        version = "2.11.0",
        lines = {
            "Gli ordini personali si assegnano dopo la presa in carico e una spedizione completa chiude l’ordine.",
            "Le spedizioni mostrano i gildani interessati e gli eventi imminenti hanno più spazio in Panoramica.",
            "Gli avvisi di inizio e fine possono restare a schermo fino alla chiusura.",
        },
    },
    {
        version = "2.10.1",
        lines = {
            "Il profilo artigiano spiega come rendere disponibili le proprie ricette e scegliere gli ordini.",
        },
    },
    {
        version = "2.10.0",
        lines = {
            "Azioni principali, schede attive e righe delle liste sono più facili da distinguere.",
            "Gli avvisi tecnici arrivano in Notifiche. Puoi cambiare questa preferenza per la categoria.",
        },
    },
    {
        version = "2.9.1",
        lines = {
            "Nuovo ordine parte dalle ricette degli artigiani iscritti, con ricerca e filtro per professione.",
            "Artigianato si adatta alla finestra e il modulo lascia le note facoltative.",
        },
    },
    {
        version = "2.9.0",
        lines = {
            "Attività consigliate mostra le missioni da accettare per le prime spedizioni catalogate.",
            "Nel Monastero Scarlatto ogni ala mostra le proprie missioni e il proprio bottino.",
        },
    },
    {
        version = "2.8.0",
        lines = {
            "I {Druidi|Druid} Ferali hanno stime distinte per difesa in {Orso|Bear} e danni in {Felino|Cat}.",
            "Il confronto mostra quando la mano secondaria è occupata da un’arma a due mani.",
        },
    },
    {
        version = "2.7.0",
        lines = {
            "Le schermate mostrano uno stato visivo mentre i dati sono in lettura.",
            "In Migliorie puoi offrire un pezzo delle borse e vedere subito quale sostituirebbe un suggerimento.",
        },
    },
    {
        version = "2.6.0",
        lines = {
            "Migliorie mostra le occasioni dalle tue borse, dalla banca e dalle attività rilevate.",
            "Confronta gli oggetti affiancati e prova un ruolo diverso per la stima.",
        },
    },
    {
        version = "2.5.0",
        lines = {
            "La nuova Panoramica mette in evidenza i tuoi impegni, le attività consigliate e le richieste di gilda.",
            "Navigazione, colori e pulsanti aggiornati in tutto Viperium.",
        },
    },
    {
        version = "2.4.0",
        lines = {
            "Scambio ricette mostra quelle che ti mancano e le copie offerte dai gildani.",
            "Ricevi un avviso privato quando hai una copia di una ricetta che un gildano sta cercando.",
        },
    },
    {
        version = "2.3.0",
        lines = {
            "Attività consigliate confronta il bottino dei boss con il tuo equipaggiamento in due spedizioni pilota.",
        },
    },
    {
        version = "2.2.0",
        lines = {
            "Attività consigliate mostra le missioni da accettare e come preparare una spedizione.",
        },
    },
    {
        version = "2.1.0",
        lines = {
            "La Panoramica suggerisce missioni, ricompense e spedizioni per il tuo personaggio.",
        },
    },
    {
        version = "2.0.0",
        lines = {
            "Gruppi e aiuto distingue spedizioni, campi di battaglia e PvP nel mondo.",
            "Quando scegli una spedizione, Viperium preseleziona le missioni pertinenti dal tuo diario.",
            "I tornei riuniscono i risultati di più gare in una classifica comune.",
            "Viperium ti avvisa quando è disponibile un aggiornamento.",
        },
    },
}
L.releaseFloorSaved = "Versione minima aggiornata: verrà comunicata ai membri online."
L.releaseFloorInvalid =
    "Versione minima non valida: usa una versione della stessa serie, non successiva alla tua."
L.releaseRestored = "La tua versione è di nuovo accettata. Scrivi /reload per riattivare Viperium."
