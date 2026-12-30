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
        version = "3.64.0",
        lines = {
            "Reclutamento: «Invita» apre un riquadro con il comando già pronto. Lo copi, lo incolli in chat e premi Invio: Forever accetta l'invito solo da lì.",
            "Reclutamento: un contatto risulta «Invito mandato» solo quando il gioco lo conferma.",
        },
    },
    {
        version = "3.63.0",
        lines = {
            "Reclutamento: «Modifiche» ha la sua scheda, con una riga per ogni cambio di testi e attese.",
            "Alcaz Prison, Hyjal Summit e The Drowned City: nord in alto anche in queste mappe, come sulla minimappa.",
        },
    },
    {
        version = "3.62.0",
        lines = {
            "Blackmaw Hold: tutte le mappe hanno il nord in alto, come la minimappa.",
        },
    },
    {
        version = "3.61.0",
        lines = {
            "Blackmaw Hold: mappe nuove dipinte, con lago, alture, ponti e boss numerati. «Insieme» mostra tutto il dungeon visto di lato.",
            "Blackmaw Hold: chi salta dalla sporgenza ha la strada dall'acqua al Behemoth, e ogni boss dice cosa fanno tank, curatore e chi fa danno.",
            "Dopo questo aggiornamento chiudi e riapri il gioco: c'è un file nuovo.",
        },
    },
    {
        version = "3.60.0",
        lines = {
            "Reclutamento: nel tasto tondo l'attesa è un anello che si riempie, al posto dei pallini.",
        },
    },
    {
        version = "3.59.0",
        lines = {
            "Maiusc+clic su un oggetto lo mette nella chat aperta, Ctrl+clic te lo mostra addosso.",
            "Reclutamento: un contatto risulta scritto solo quando il messaggio parte.",
            "Reclutamento: la scheda di chi risponde aspetta la fine del combattimento o del dungeon.",
            "Equipaggiamento: i pezzi che hai già non contano più tra quelli da prendere in un dungeon.",
            "Opzioni: puoi togliere «Lo voglio» dagli oggetti.",
        },
    },
    {
        version = "3.58.0",
        lines = {
            "Equipaggiamento: per un pezzo che hai già in banca leggi solo che è lì, senza guida.",
        },
    },
    {
        version = "3.57.0",
        lines = {
            "Equipaggiamento: vedi quali pezzi migliori hai già in borsa e li metti con «Indossa».",
            "Gilda › Membri: la zona di chi è online, anche in «Vicino a me».",
        },
    },
    {
        version = "3.56.0",
        lines = {
            "Il menu «Aiuto» ora si chiama «Compagni». In Cerca compagni un solo pulsante dorato, sul gruppo che ti serve di più.",
            "Gare: «Gestisci la gara» raccoglie ciò che fa chi organizza, e una gara finita resta in vista finché non viene chiusa.",
            "Artigianato: ogni ordine parte da «Cosa si può ordinare».",
            "Classe: i capitoli della guida in una riga. Nella pagina di un boss viene prima il tuo ruolo.",
            "Opzioni › Avvisi: tre gruppi e scelte che dicono cosa succede.",
            "«Segui» nelle guide ora è «In Panoramica». Un pulsante spento dice perché.",
        },
    },
    {
        version = "3.55.0",
        lines = {
            "Lo voglio: salva un oggetto appena lo incontri, con Alt+V sul suo riquadro, nel camerino, dalla chat o dal bottino di un dungeon.",
            "Obiettivi › La mia lista e Percorso: i pezzi salvati e dove andare per averli, passo dopo passo, fino a dodici seguiti insieme.",
            "La gilda vede quali pezzi cerchi con «Lo voglio». Si spegne in Opzioni › Mostra alla gilda i pezzi che cerco.",
        },
    },
    {
        version = "3.54.0",
        lines = {
            "Pagina di un evento: dice subito chi manca, poi chiede «Ci sei?» con una sola fila di risposte. Chi viene è diviso per ruolo.",
            "Calendario: si apre sull'Agenda, con la tua risposta accanto a ogni evento.",
            "Panoramica: comincia da ciò che aspetta te, come un evento a cui rispondere o un pezzo migliore già nelle borse.",
            "Obiettivi › Raid e gilda: per ogni ruolo i posti presi e quelli che mancano.",
        },
    },
    {
        version = "3.53.0",
        lines = {
            "Menu laterale: nel riquadro di ogni voce la descrizione è separata dalle pagine, che ora hanno l'aspetto di pulsanti.",
        },
    },
    {
        version = "3.52.0",
        lines = {
            "Reclutamento: il tasto tondo si sposta anche durante l'attesa e mostra il tuo turno con un anello che pulsa.",
            "Reclutamento: i tre testi di partenza riprendono il messaggio già usato dalla gilda.",
        },
    },
    {
        version = "3.51.0",
        lines = {
            "Guidami: il consiglio su cosa creare non cambia più prima che i pezzi indicati siano finiti.",
        },
    },
    {
        version = "3.50.0",
        lines = {
            "Gilda › Reclutamento: chi può invitare avvia una campagna, chi accetta scrive in General a turno con un clic.",
            "Chi risponde in privato viene passato a un reclutatore, che lo contatta e lo invita.",
            "Quadro › Reclutamento: le campagne passate, per capogilda, vice e Muzio.",
        },
    },
    {
        version = "3.49.0",
        lines = {
            "Equipaggiamento: 90 pezzi venduti solo a chi ha una certa reputazione ora mostrano il grado richiesto e portano alla guida di quella reputazione.",
        },
    },
    {
        version = "3.48.0",
        lines = {
            "Codice di Equipaggiamento, Opzioni e testi riordinato all'interno: sullo schermo non cambia nulla.",
        },
    },
    {
        version = "3.47.0",
        lines = {
            "Testi più chiari: «automaticamente» al posto di «da solo» o «da sola», nell'addon e nell'app per PC.",
        },
    },
    {
        version = "3.46.0",
        lines = {
            "Storico gare: «Cambia i punti» ora vale per tutta la gilda, e chi non c'era riceve i punti nuovi al prossimo accesso. Possono usarlo solo il capogilda e Muzio.",
        },
    },
    {
        version = "3.45.0",
        lines = {
            "Nella lista degli addon del gioco restano solo Viperium e ViperiumDB: le altre cartelle le toglie l'app per PC.",
            "Discord: l'elenco cambia quando un membro con l'app entra in gioco o scrive /reload. Non c'è più «Aggiorna».",
        },
    },
    {
        version = "3.44.0",
        lines = {
            "Seconda e ultima parte del controllo completo: altri errori corretti e meno lavoro per il PC. Le pagine non cambiano aspetto.",
            "Seguimi: dopo un wipe la strada dall'entrata arriva subito, senza fermare il gioco nei dungeon lunghi.",
            "Gare: stessi risultati e premi per tutti, anche se il gioco dell'organizzatore si chiude a metà gara.",
            "Professioni e Guidami: in {Conciatura|Leatherworking} Apri mappa apre la mappa della zona, e nessun consiglio punta su ricette che si fanno una volta ogni qualche giorno.",
            "Guide dei boss: per 21 boss la parte Il tuo ruolo ora dice la cosa giusta. Più veloci le ricerche in Cerca, Artigianato e Membri.",
        },
    },
    {
        version = "3.43.0",
        lines = {
            "Prima parte di un controllo completo: più di cento errori corretti in tutto l'addon. Le pagine non cambiano aspetto.",
            "Gare, tornei, eventi e ordini: arrivano a tutti, anche quando si entra in molti insieme o dopo una disconnessione.",
            "Equipaggiamento: letti bene i pezzi incantati e quelli fatti dai gildani, e consigli giusti anche con due build.",
            "Seguimi: un wipe o una lunga attesa non ricominciano più il dungeon da capo.",
            "Profili dei gildani: si aprono in un paio di secondi, anche dopo quelli di chi non è collegato.",
        },
    },
    {
        version = "3.42.0",
        lines = {
            "Seguimi e le guide di Maraudon, Stratholme, Scholomance, Lower e Upper Blackrock Spire: mappe ridisegnate sulle piante vere, con il nord in alto.",
            "Seguimi: mappe vere anche per Zul'Farrak, Dire Maul, Blackmaw Hold, Shaper's Terrace, Uldaman, Krol'dok, Sunken Temple e Alcaz Prison.",
            "Seguimi: l'ingranaggio regola solo la trasparenza. Per la misura trascini l'angolo in basso a destra.",
        },
    },
    {
        version = "3.41.0",
        lines = {
            "Seguimi: le mappe di Hyjal Summit, The Barrow Deeps, Onyxia's Lair, The Drowned City, Gnomeregan, Blackfathom Deeps e Razorfen Downs hanno strade, curve e distanze vere, con il nord in alto.",
            "Seguimi: ridisegnate allo stesso modo anche undici dungeon, da Ragefire Chasm a City of Dalaran.",
        },
    },
    {
        version = "3.40.0",
        lines = {
            "Seguimi nei dungeon: la finestra è più piccola e la ridimensioni trascinando l'angolo in basso a destra. L'ingranaggio in alto regola anche la trasparenza.",
        },
    },
    {
        version = "3.39.0",
        lines = {
            "Seguimi: i quadratini della strada scorrono verso la meta, così la mappa mostra anche la direzione.",
        },
    },
    {
        version = "3.38.0",
        lines = {
            "Seguimi dopo un wipe: rientrando nel dungeon vedi la strada dall'entrata fino al boss dove eravate, una mappa dopo l'altra. In Tappe, «Dall'entrata» la mostra quando vuoi.",
        },
    },
    {
        version = "3.37.0",
        lines = {
            "Blackrock Depths: il meccanismo della Garrison non compare più prima di Incendius e Bael'Gar, perché chiude la loro strada per sempre. Se l'hai già usato, la guida mostra l'altra via per Bael'Gar.",
            "Blackrock Depths: i consigli su Fineous e Argelmach dicono con il loro nome quali nemici uccidere prima.",
            "Stratholme: nella sala di Balnazzar la guida ricorda prima Galford, che serve per la missione.",
        },
    },
    {
        version = "3.36.0",
        lines = {
            "Missioni da condividere: compare solo chi può davvero prenderle. Serve la 3.36 anche ai compagni.",
            "Blackrock Depths: corretta la strada per uscire dall'arena. Si esce a ovest, si sale alla Garrison e si segue l'anello degli spettatori fino a est.",
        },
    },
    {
        version = "3.35.0",
        lines = {
            "Nei dungeon un riquadro segnala le missioni che puoi condividere con chi non le ha, con «Condividi».",
            "Blackrock Depths: mappe ridisegnate sulla pianta vera, con strade, curve e distanze giuste. La stanza dove sei è illuminata.",
        },
    },
    {
        version = "3.34.0",
        lines = {
            "Nomi del gioco (statistiche, classi, professioni, luoghi) in inglese; in italiano solo con QuestIT attivo.",
        },
    },
    {
        version = "3.33.0",
        lines = {
            "Differenze: corretti i dati dalla prima esportazione, con mercanti, missioni e creature da scuoiare.",
            "Differenze: segnala solo ciò che non torna davvero e toglie automaticamente ciò che è stato corretto.",
            "Missioni: la mappa porta alla persona nella zona in cui sei, se più di una la dà.",
        },
    },
    {
        version = "3.32.0",
        lines = {
            "Discord: il tuo nome arriva solo da «Accedi con Discord» nell'app per PC. I nomi scelti a mano non valgono più.",
        },
    },
    {
        version = "3.31.0",
        lines = {
            "Novità: finestra più larga, da scorrere, che si chiude anche con Esc o cliccando fuori.",
            "App per PC: immagini nuove e ricerca del gioco su tutti i dischi.",
            "App per PC: le versioni di prova si attivano dalla prima pagina.",
        },
    },
    {
        version = "3.30.0",
        lines = {
            "Obiettivi: la strada verso i pezzi migliori della tua build, con icone, posto e prossimo passo.",
            "App per PC: nomi più chiari per gli aggiornamenti automatici.",
        },
    },
    {
        version = "3.29.0",
        lines = {
            "Discord: l'elenco di chi è online si aggiorna in gioco senza /reload, automaticamente o con «Aggiorna».",
            "App per PC: con «Accedi con Discord» la gilda riconosce i tuoi personaggi.",
        },
    },
    {
        version = "3.28.0",
        lines = {
            "App per PC: finestra nuova e più larga, con novità, chi è in vocale e prossimo evento.",
            "Gli interruttori degli aggiornamenti automatici sono nella prima pagina dell'app.",
        },
    },
    {
        version = "3.27.1",
        lines = {
            "Guide di classe, Hyjal Summit, The Barrow Deeps, Stratholme, Blackmaw Hold e Alcaz Prison aggiornate alle modifiche del gioco di dicembre.",
            "{Paladino|Paladin} Protection: rivisti collana, anello, {monili|Trinket} e scudo consigliati.",
        },
    },
    {
        version = "3.27.0",
        lines = {
            "Nuovo aspetto per Seguimi, Guidami e la freccia: immagine in alto, passo in evidenza, meno pulsanti.",
            "Guidami mostra su una piccola mappa dove si trova il mercante o il maestro.",
        },
    },
    {
        version = "3.26.1",
        lines = {
            "Equipaggiamento: «Bis raid» segna i pezzi migliori dei raid aperti, accanto a «Bis pre-raid».",
            "Pezzi pre-raid ricontrollati per tutte le build.",
        },
    },
    {
        version = "3.26.0",
        lines = {
            "Dungeon e Raid: «Portami qui» ti porta fino all'entrata, con la mappa e la freccia.",
            "Se per entrare serve qualcosa, un riquadro davanti al dungeon ti dice cosa e come averlo.",
        },
    },
    {
        version = "3.25.2",
        lines = {
            "Seguimi in Wailing Caverns, The Deadmines, Shadowfang Keep, Blackfathom Deeps, Gnomeregan e The Drowned City.",
            "Seguimi in Ragefire Chasm, The Stockade, Scarlet Monastery, Razorfen Kraul e Razorfen Downs.",
            "Seguimi in City of Dalaran, Ruins of Lordaeron, Excavation Site e Hall of Thanes.",
            "Guidami delle professioni: ogni passo è spiegato per intero, con un pulsante per aprire la professione.",
        },
    },
    {
        version = "3.25.1",
        lines = {
            "Seguimi nei Raid: The Barrow Deeps, Onyxia's Lair e Hyjal Summit.",
            "Seguimi in Dire Maul, Zul'Farrak, Uldaman, Krol'dok Stronghold e Blackmaw Hold.",
        },
    },
    {
        version = "3.25.0",
        lines = {
            "Seguimi in Stratholme, Upper Blackrock Spire e Shaper's Terrace, una tappa alla volta.",
            "Seguimi: i boss a più fasi hanno i pulsanti «Fase 1, 2, 3», con dove stare e a cosa fare attenzione.",
            "Impostazioni: puoi spegnere l'apertura di Seguimi all'entrata dei dungeon.",
            "Guidami: «Portami qui» ti porta dal venditore o dal maestro del passo.",
        },
    },
    {
        version = "3.24.9",
        lines = {
            "Seguimi in Maraudon: scegli il lato da cui entri, poi va una tappa alla volta.",
            "Seguimi in Lower Blackrock Spire: sette tappe, da Highlord Omokk a Overlord Wyrmthalak.",
            "Guidami: quando smetti, il pulsante sparisce dalla minimappa. Puoi smettere anche con il clic destro lì sopra.",
        },
    },
    {
        version = "3.24.8",
        lines = {
            "Seguimi in Blackrock Depths: scegli tra arena, Shadowforge Key, imperatore o tutto.",
            "In Seguimi il tasto «Tappe» porta a una tappa qualsiasi, e ci sono i promemoria delle tue missioni.",
            "Scholomance: Seguimi ti porta da Gandling o da tutti i boss, stanza per stanza.",
            "Guide di Blackrock Depths e Scholomance: cinque mappe nuove ciascuna.",
            "Dungeon e Raid si chiamano sempre così, senza traduzione.",
        },
    },
    {
        version = "3.24.7",
        lines = {
            "Missioni dei dungeon: la pagina mostra la mappa della zona dove prendere la missione.",
            "Se chi dà la missione è dentro un dungeon lo dice, e «Portami all'ingresso» apre la mappa sull'entrata.",
        },
    },
    {
        version = "3.24.6",
        lines = {
            "I titoli usano un carattere più leggibile in tutto l'addon.",
            "Equipaggiamento: se indossi già il pezzo migliore lo dice, con la barra piena.",
            "Equipaggiamento: barre corrette per anelli, {monili|Trinket} e pezzi che tieni in borse o banca.",
        },
    },
    {
        version = "3.24.5",
        lines = {
            "Seguimi nel dungeon: compare automaticamente quando entri e sparisce quando esci, anche dalla minimappa.",
        },
    },
    {
        version = "3.24.4",
        lines = {
            "Dungeon: il pulsante «Missioni» mostra le missioni nell'ordine in cui conviene farle, con le ricompense.",
            "Ogni missione di dungeon ha la sua pagina: i passi, dove andare, i conteggi del diario e chi nel gruppo ce l'ha.",
            "Seguimi nei dungeon: scegli il piano sotto la mappa e clicca un boss per vedere come si affronta.",
            "Se chiudi Seguimi, lo riapri dal pulsante accanto alla minimappa o dalla pagina del dungeon.",
            "Alcaz Prison: dopo Katerina la mappa resta sul piano di sotto.",
        },
    },
    {
        version = "3.24.3",
        lines = {
            "Cerca compagni: se in gilda restano posti liberi, cerca anche fuori con il Cerca gruppo del gioco (dungeon da cinque).",
            "Trovi giocatori e gruppi, con filtri, messaggi, inviti e annuncio. Tutto parte da un tuo clic.",
            "Chi puoi aiutare: icone e poche parole al posto delle frasi.",
        },
    },
    {
        version = "3.24.2",
        lines = {
            "Alcaz Prison: Seguimi ti mostra la strada, un boss alla volta, e la guida è completa.",
            "Seguimi: con «Strategia» vedi dove stare e le abilità prima di arrivare al boss.",
            "Cerca compagni: chi è già nel tuo gruppo mostra «In gruppo» al posto di «Invita».",
            "Corretto l'errore del clic destro sul pulsante della ricerca, vicino alla minimappa.",
            "Equipaggiamento: il confronto con i pezzi in borse e banca pesa meno sul gioco.",
        },
    },
    {
        version = "3.24.1",
        lines = {
            "Equipaggiamento: tra difesa e cura la build automatica segue i talenti attivi, non il ruolo dichiarato.",
            "I pezzi da ottenere si confrontano con il meglio che hai addosso, nelle borse e in banca, per ogni build.",
            "La barra sotto ogni pezzo: verde e piena se non c'è di meglio, rossa e quasi vuota se sei molto indietro.",
        },
    },
    {
        version = "3.24.0",
        lines = {
            "Nuovo aspetto: menu di simboli a sinistra e più spazio alle pagine. Il tasto in fondo al menu mostra i nomi.",
            "Equipaggiamento: al massimo cinque scelte per pezzo, con la guida per ottenerle e il segno sul bis pre-raid.",
            "Obiettivi: quanto tu e la squadra siete vicini al bis pre-raid, per il prossimo raid.",
            "Chi puoi aiutare: i compagni a cui serve qualcosa che sai fare. Cerca: oggetti, ricette, membri e pagine.",
            "Sunken Temple: la guida riconosce la sala d'ingresso e i balconi dei difensori.",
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
            "Le build scelte a mano sotto il livello 60 valutano {schivata|Dodge}, {colpire|Hit}, {critico|Crit}, {rapidità ed esperienza|Haste e Expertise} come la build automatica, così propongono anche quegli oggetti.",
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
