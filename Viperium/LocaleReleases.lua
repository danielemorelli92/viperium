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
L.releaseKinds = { new = "Nuovo", better = "Migliorato", fixed = "Corretto" }
L.releaseCounts = {
    new = { "%d novità", "%d novità" },
    better = { "%d miglioramento", "%d miglioramenti" },
    fixed = { "%d correzione", "%d correzioni" },
}
L.releaseMore = "Mostra altre %d"
L.releaseAreas = { app = "App per PC", addon = "Tutto l'addon" }
L.releaseUpdate = "È disponibile Viperium %s. Stai usando la versione %s."
L.releaseBlocked =
    "Viperium %s è obsoleto e ora è sospeso. Installa la versione %s o successiva per riattivarlo."
-- What changed in each version. A note is { page, kind, title, detail }: the page
-- where it is found ("page" or "page#screen" of Shell.groups, "app" for the app
-- for PC, "addon" for what is everywhere), "new", "better" or "fixed", a few
-- words that name the thing and one or two sentences on what it gives. Never
-- what to do after an update: who reads this has already done it. A stable
-- version sums up its trials in one entry; what is older than the entries below
-- is in CHANGELOG.md.
L.releaseChanges = {
    {
        version = "3.169.0",
        {
            "crafting",
            "new",
            "Specializzazione sbloccata",
            "Un avviso quando puoi scegliere la specializzazione di Leatherworking, Blacksmithing o Engineering. Un clic la apre.",
        },
    },
    {
        version = "3.168.0",
        {
            "addon",
            "better",
            "Freccia verso altre zone",
            "Porta prima al volo, alla nave o allo zeppelin da prendere, e dice quale e da dove parte.",
        },
        {
            "rewardExperience",
            "fixed",
            "Oggetti in banca",
            "Guidami dice quanti oggetti di missione hai in banca e ti propone di prenderli quando passi da una città.",
        },
    },
    {
        version = "3.167.0",
        {
            "rewardExperience",
            "better",
            "Guidami",
            "Si vede subito se i nemici vanno solo uccisi o se devono lasciarti oggetti. Figura più grande e senza spade sotto.",
        },
    },
    {
        version = "3.166.0",
        {
            "upgrades",
            "fixed",
            "Cosa cambia",
            "Le etichette accanto a Come prenderlo non lo coprono più.",
        },
        {
            "competitions",
            "fixed",
            "Titoli lunghi",
            "Nascosta non finisce più sul tempo che manca.",
        },
    },
    {
        version = "3.165.0",
        {
            "goals",
            "new",
            "Roster dei Raid",
            "Un ufficiale crea un roster per un Raid o per i Dungeon al 60, tu premi Mi propongo e gli ufficiali accettano.",
        },
        {
            "goals",
            "new",
            "Le tue sere",
            "Scegli in quali dei prossimi sette giorni sei libero e a che ora. Vale per tutti i roster.",
        },
        {
            "goals",
            "new",
            "Quando ci siamo",
            "Le tre sere in cui siete di più. L'ufficiale ne sceglie una e la mette in calendario.",
        },
        {
            "goals",
            "new",
            "Chi può entrare",
            "Chi può entrare quella sera, chi non ha l'accesso, chi è già impegnato e chi è pronto per un Raid da 10.",
        },
        {
            "calendar",
            "new",
            "Resoconto della serata",
            "Dopo il Raid: boss, tentativi, presenti e bottino.",
        },
        {
            "calendar",
            "new",
            "Prima del Raid",
            "Pozioni, cibo e riparazioni, con un avviso mezz'ora prima a chi manca qualcosa.",
        },
        {
            "calendar",
            "new",
            "Due eventi alla stessa ora",
            "Se dici Ci sono a tutti e due, l'addon chiede quale tieni.",
        },
        {
            "calendar",
            "new",
            "Raid con altri",
            "Un avviso se stai per entrare con altri in un Raid che la gilda ha in calendario.",
        },
        {
            "rewardAccess",
            "new",
            "Chi è al tuo stesso passo",
            "Chi in gilda è al tuo stesso passo e chi ha già la chiave. Cerca insieme apre la ricerca già pronta.",
        },
        {
            "addon",
            "new",
            "Tasti del controller",
            "In Opzioni scegli il tasto della ruota e quello della finestra.",
        },
    },
    {
        version = "3.164.0",
        {
            "crafting",
            "fixed",
            "Venditori delle feste",
            "Le loro ricette compaiono solo a festa in corso, con scritto fino a quando resta il venditore.",
        },
        {
            "crafting",
            "better",
            "Ricette",
            "Si legge a quale festa appartiene una ricetta.",
        },
    },
    {
        version = "3.163.0",
        {
            "overview",
            "new",
            "Traguardi della gilda",
            "Un gildano al 60, una professione a 300, il primo Raid concluso. Complimenti lo scrive in chat di gilda.",
        },
        {
            "addon",
            "new",
            "Chi può farlo",
            "Il riquadro di un oggetto dice chi in gilda lo può fare.",
        },
        {
            "crafting",
            "new",
            "Creazioni con attesa",
            "Trasmutazioni e simili: un avviso quando si possono rifare, e accanto all'artigiano pronto o tra quanti giorni.",
        },
        {
            "guildBoard",
            "new",
            "Entrate e uscite",
            "Chi è entrato e chi è uscito negli ultimi 7 o 30 giorni. Per capogilda e vice.",
        },
    },
    {
        version = "3.162.0",
        {
            "addon",
            "better",
            "Indietro sempre in alto",
            "In alto a sinistra in ogni pagina interna: riporta alla pagina da cui sei arrivato.",
        },
        {
            "addon",
            "better",
            "Percorso in alto",
            "I nomi in oro portano alla loro pagina, la freccetta apre l'elenco.",
        },
        {
            "upgrades",
            "better",
            "Nemici comuni e bauli",
            "I pezzi che vengono da lì dicono cosa fare.",
        },
        {
            "addon",
            "fixed",
            "Moduli col joystick",
            "Un modulo lasciato a metà ritrova ciò che avevi scritto.",
        },
    },
    {
        version = "3.161.0",
        {
            "dungeonLoot",
            "better",
            "Meno tappe da confermare",
            "I tratti di solo cammino sono uniti al boss che segue e si chiudono quando inizia lo scontro.",
        },
        {
            "dungeonLoot",
            "better",
            "Strategia già sulla strada",
            "Nome del boss, strategia e indicazione seguente si leggono mentre cammini. Avanti mostra la mappa dopo.",
        },
        {
            "dungeonLoot",
            "better",
            "Dire Maul West",
            "I due piloni dei balconi sono una tappa sola.",
        },
    },
    {
        version = "3.160.0",
        {
            "upgrades",
            "better",
            "Pezzi da missione",
            "Dicono da chi prenderla, dove si fa e cosa fare. Se chi la dà non mostra il punto esclamativo, è scritto.",
        },
        {
            "rewardExperience",
            "fixed",
            "Parla con",
            "Guidami non dice più Uccidi quando c'è solo da parlare con qualcuno.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Blackrock Spire",
            "In Lower e Upper la strada parte dall'entrata vera.",
        },
        {
            "dungeonLoot",
            "better",
            "Strada di Guidami",
            "Piccole freccette scorrono lungo il percorso.",
        },
        {
            "rewardExperience",
            "new",
            "Fai spazio",
            "Mostra quanti posti del diario sono occupati e quali missioni conviene lasciare. Chiede sempre conferma.",
        },
    },
    {
        version = "3.159.0",
        {
            "addon",
            "fixed",
            "Blocco con il joystick",
            "Chiuse altre due strade che potevano causare l'avviso «has been blocked».",
        },
        {
            "addon",
            "better",
            "/vm con il joystick",
            "In chat funziona ancora, ma non dentro una macro. Esc della tastiera non chiude più Viperium.",
        },
        {
            "classGuide",
            "better",
            "Missioni di classe",
            "Nuovo passo «Procurati il libro» per i libri di Dire Maul. Cosa portare dice dove si trova ogni oggetto.",
        },
    },
    {
        version = "3.158.0",
        {
            "addon",
            "better",
            "Ruota del joystick",
            "In alto ci sono sempre «Il tuo personaggio» e «La gilda» con i loro tasti.",
        },
        {
            "addon",
            "better",
            "Testo con il joystick",
            "Un po' più piccolo su tutte le pagine: a schermo ci sta di più, con le righe alte come prima.",
        },
        {
            "classGuide",
            "fixed",
            "Guide di classe",
            "Tolti i consigli di Classic che su Forever non valgono più.",
        },
    },
    {
        version = "3.157.0",
        {
            "addon",
            "fixed",
            "Pulsanti con il joystick",
            "Quelli dentro i riquadri si raggiungono con la croce, e stanno anche in «Altro».",
        },
        {
            "addon",
            "fixed",
            "Elenchi con il joystick",
            "Icone e valori non sono più tagliati, e l'immagine non sta più sotto i titoli.",
        },
        {
            "addon",
            "better",
            "Ruota del joystick",
            "Riaprirla chiude la finestra.",
        },
        {
            "upgrades",
            "fixed",
            "Anelli con il joystick",
            "Le proposte ci sono anche sul più forte dei due.",
        },
        {
            "crafting",
            "better",
            "Ordini annullati",
            "Spariscono dagli elenchi dopo tre giorni, se non c'è nulla da restituire. Nel Registro ci sono anche i tuoi ordini diretti.",
        },
    },
    {
        version = "3.156.0",
        {
            "groups",
            "better",
            "Finestra di Cerca gruppo",
            "Più grande, con i ruoli, chi cerca adesso e l'elenco di tutti i Dungeon con i livelli.",
        },
        {
            "rewardRecipeMaterials",
            "new",
            "Scegli la specializzazione",
            "Le strade una accanto all'altra: per chi è ognuna, cosa fa solo lei e cosa ti manca.",
        },
        {
            "rewardRecipeMaterials",
            "better",
            "Guida alla specializzazione",
            "Guidami la mette per prima: con chi parlare, quale ricetta prendere, cosa creare o raccogliere.",
        },
    },
    {
        version = "3.155.0",
        {
            "rewardExperience",
            "new",
            "Nuova finestra di Guidami",
            "Prima cosa fare e quanti ne mancano, con la figura del nemico o dell'oggetto. Istruzioni a passi per 285 missioni.",
        },
        {
            "rewardExperience",
            "new",
            "Prima di partire",
            "Dice cosa prendere in banca e cosa si può comprare all'asta, col prezzo.",
        },
        {
            "dungeonLoot",
            "new",
            "Guidami alta, larga o bassa",
            "La forma si sceglie dalla rotella, oppure trascinando l'angolo.",
        },
        {
            "dungeonLoot",
            "better",
            "Mappa che si nasconde",
            "Il tasto Mappa la chiude e la riapre. Nei boss si chiama Posizioni.",
        },
        {
            "app",
            "better",
            "Avviso sopra il gioco",
            "Con l'app per PC 0.3.17 è una riga sottile in alto. Si chiude con la X e si spegne dalle Opzioni dell'app.",
        },
    },
    {
        version = "3.154.0",
        {
            "rewardExperience",
            "better",
            "Raggiungi la zona",
            "Quando il giro è lontano, la prima fermata dice quale volo, nave o zeppelin prendere.",
        },
        {
            "groups",
            "new",
            "Cerca gruppo in due clic",
            "Dal pulsante accanto alla minimappa, sempre visibile. Pulsa finché non hai guardato le ricerche nuove.",
        },
        {
            "groups",
            "better",
            "Avvisi che restano",
            "Il riquadro di chi cerca compagni resta finché rispondi, e non esce quando sei occupato.",
        },
        {
            "addon",
            "better",
            "Guidami ovunque",
            "La guida che ti accompagna ha un solo nome: nelle professioni, nelle missioni e nei Dungeon.",
        },
        {
            "goals",
            "new",
            "Raid di gilda con il joystick",
            "Il roster e le sere a tutto schermo, in elenchi girati da LT e RT.",
        },
        {
            "rewardRecipeMaterials",
            "new",
            "Artigianato con il joystick",
            "Un ordine, una ricetta, il profilo artigiano e la guida di una professione hanno la loro pagina.",
        },
        {
            "addon",
            "new",
            "Ultime pagine per il joystick",
            "Suoni, Avvisi, Feste del gioco, Registro delle Scaglie, una scoperta e una missione di un Dungeon.",
        },
    },
    {
        version = "3.153.0",
        {
            "sounds",
            "new",
            "Scegli i suoni",
            "In Opzioni, per ogni avviso scegli il suono, lo ascolti o lo togli. Un interruttore silenzia tutto.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Guidami a Dire Maul North",
            "Uccisi tutti i boss, non chiede più di consegnare una missione a Kromcrush.",
        },
    },
    {
        version = "3.152.0",
        {
            "dungeonLoot",
            "better",
            "Mappa e strada",
            "In tutti i Dungeon e Raid: strada con le freccette, percorsi a confronto e missioni sulla mappa.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Strade di Guidami",
            "A Dire Maul West e North girano attorno a muri e piloni. Corrette le mappe di Upper Blackrock Spire e Wailing Caverns.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Nomi sulle mappe",
            "Restano dentro il bordo e non coprono gli altri segni.",
        },
        {
            "addon",
            "new",
            "Altre pagine per il joystick",
            "Annunci, Gare, Tornei, Reclutamento, Discord e Telegram, Accessi da sbloccare e Ricette a tutto schermo.",
        },
        {
            "rewardExperience",
            "new",
            "Missioni con il joystick",
            "Il giro su una mappa grande: LT e RT scelgono la fermata, X apre Guidami.",
        },
        {
            "dungeonLoot",
            "new",
            "Mappe con il joystick",
            "Percorso e mappe a tutto schermo, una tappa alla volta con LT e RT.",
        },
        {
            "goals",
            "new",
            "Soft reserve con il joystick",
            "I tuoi pezzi, tutto il bottino e chi ha scelto, in elenchi girati da LT e RT.",
        },
        {
            "calendar",
            "new",
            "Moduli con il joystick",
            "Eventi, ricerche, ordini, annunci e Opzioni: una riga per ogni scelta.",
        },
        {
            "addon",
            "fixed",
            "Tasto X del joystick",
            "In Eventi, Compagni e Gare a volte non rispondeva.",
        },
    },
    {
        version = "3.151.0",
        {
            "rewardExperience",
            "new",
            "Giro di missioni",
            "Una zona adatta a te, fermata per fermata: cosa prendere, cosa fare e cosa consegnare. In gruppo ci sono anche le élite.",
        },
        {
            "rewardExperience",
            "new",
            "Guidami",
            "Una piccola finestra dice la fermata di adesso. La freccia passa automaticamente a quella dopo.",
        },
        {
            "rewardExperience",
            "new",
            "Missioni da lasciare",
            "Quelle vecchie che rendono poco, una alla volta e solo dopo la tua conferma.",
        },
        {
            "dungeonLoot",
            "fixed",
            "Guidami dopo Old Ironbark",
            "La tappa si chiude automaticamente quando risponde o sfonda la porta. Così anche a Zul'Farrak, Shadowfang Keep e Dire Maul North.",
        },
        {
            "dungeonLoot",
            "better",
            "Guidami da vicino",
            "In tutti i Dungeon, con «Tutta» per il piano intero. Una N segna il nord e i nomi vicini non si coprono più.",
        },
        {
            "app",
            "new",
            "Avviso di aggiornamento",
            "L'app per PC 0.3.16 dice sopra il gioco quando c'è una versione nuova e cosa fare per vederla.",
        },
    },
    {
        version = "3.150.0",
        {
            "dungeonLoot",
            "fixed",
            "Mappe dei Dungeon classici",
            "Dietro le guide e dietro Guidami c'è la mappa vera del gioco.",
        },
        {
            "dungeonLoot",
            "better",
            "Guidami a Dire Maul",
            "La mappa è da vicino, con la rampa di Lethtendris. Il tasto Tutta mostra il piano intero.",
        },
    },
    {
        version = "3.149.0",
        {
            "calendar",
            "new",
            "Un evento con il joystick",
            "Cosa serve sapere a sinistra, le risposte a destra sempre in vista. X risponde, le risposte degli altri sono un capitolo.",
        },
        {
            "groups",
            "new",
            "Una ricerca con il joystick",
            "Stessa pagina degli eventi: X dice che ti interessa, il ruolo si sceglie con la croce.",
        },
        {
            "members",
            "new",
            "Il profilo con il joystick",
            "Ritratto a tutta larghezza e capitoli con LB e RB. X scrive, LT e RT passano da un membro all'altro.",
        },
        {
            "reputations",
            "new",
            "Una reputazione con il joystick",
            "Immagine in grande e capitoli con LB e RB. LT e RT passano da una reputazione all'altra.",
        },
        {
            "classGuide",
            "new",
            "Classe con il joystick",
            "I capitoli con LB e RB, da PvE a PvP con LT e RT. La build si cambia da «Altro».",
        },
    },
    {
        version = "3.148.0",
        {
            "goals",
            "new",
            "Roster dei Raid",
            "Scegli le tue sere ed entra con un clic. La pagina dice in quale sera siete di più e quali ruoli mancano.",
        },
        {
            "groups",
            "better",
            "Chi c'è davvero nel gruppo",
            "Chi è nel gruppo occupa un posto anche se l'hai invitato a mano o non ha l'addon. I posti mancanti sono giusti per tutti.",
        },
        {
            "groups",
            "new",
            "Ruoli nel gruppo",
            "Il ruolo scelto in Viperium diventa automaticamente quello del gruppo nel gioco, fuori dal combattimento.",
        },
        {
            "addon",
            "new",
            "Altre pagine per il joystick",
            "Notifiche, Cerca, Scaglie, Quadro, Artigianato, Professioni, Reputazioni e Scoperte a tutto schermo. Tutte le altre sono più grandi.",
        },
        {
            "addon",
            "fixed",
            "Testi sovrapposti",
            "Notifiche, Gare, Scaglie e Accessi da sbloccare si leggono bene anche quando c'è poco spazio.",
        },
    },
    {
        version = "3.147.0",
        {
            "bisRoad",
            "new",
            "Percorso BIS",
            "Cosa ti manca e cosa fare prima, in ordine, per il Pre-raid BIS e il BIS della tua build. È anche nella Panoramica.",
        },
        {
            "overview",
            "new",
            "Primi passi",
            "Per chi inizia. Sotto il livello 56 c'è la zona adatta al posto del Percorso BIS.",
        },
        {
            "upgrades",
            "better",
            "Guide per ottenere un pezzo",
            "Missioni, pezzi da consegnare e reputazione, con ciò che hai già fatto. Oltre 1300 oggetti in più tra i consigli, anche sotto il livello 10.",
        },
        {
            "upgrades",
            "new",
            "Quanto vale un oggetto",
            "Passandoci sopra leggi se è meglio del tuo e, dal livello 56, se è nel tuo Percorso BIS. Si spegne in Opzioni.",
        },
        {
            "upgrades",
            "new",
            "Cosa condividi al 60",
            "Il tuo pezzo migliore per ogni posto da migliorare, anche se è in borsa o in banca: lo vedono capogilda e vice. Il resto di borse e banca non parte mai.",
        },
        {
            "calendar",
            "new",
            "Soft reserve nei raid",
            "Scegli i pezzi che vuoi e vedi chi altro li vuole. Le chiude chi organizza, o 15 minuti prima del raid.",
        },
        {
            "goals",
            "new",
            "Bottino dei raid",
            "Con Master Loot tutti vedono i pezzi e tirano con Need, Greed o Pass. Le hard reserve sono già assegnate. Un registro dice chi ha avuto cosa e perché.",
        },
        {
            "calendar",
            "better",
            "Un evento in cinque clic",
            "Scegli il dungeon e il giorno, il resto si compila automaticamente.",
        },
        {
            "dungeonLoot",
            "better",
            "Guide dei Dungeon",
            "Boss, Missioni e Bottino, con le mappe vere. Anche le missioni di classe e l'amuleto di Lord Valthalak.",
        },
        {
            "dungeonLoot",
            "new",
            "Percorsi sulla mappa",
            "Dire Maul e Blackrock Depths: cosa ottieni da ogni percorso, quanto dura e dove passa la strada, con le tue missioni.",
        },
        {
            "rewardExperience",
            "better",
            "Cosa chiede una missione",
            "Il primo passo dice cosa serve prima: un Dungeon in cui essere entrati, una reputazione, una professione o un'altra missione.",
        },
        {
            "classGuide",
            "better",
            "Guide di classe",
            "Più ordinate, con talenti e rotazioni aggiornati.",
        },
        {
            "reputations",
            "better",
            "Reputazioni",
            "Ogni pagina dice cosa fare adesso e quanti punti dà. Nel menu è sotto Esplora.",
        },
        {
            "rewardRecipeMaterials",
            "new",
            "Specializzazioni delle professioni",
            "Quale fa per te e come ottenerla.",
        },
        {
            "rewardRecipeMaterials",
            "better",
            "Un passo alla volta",
            "Leggi chi vende ogni materiale e dove sono incudine, forgia o fuoco più vicini. Cooking con Fishing ed Engineering con Mining vanno insieme.",
        },
        {
            "recruiting",
            "better",
            "Reclutamento",
            "Meno riquadri e la conversazione intera. Ci pensa tiene chi può entrare in Da risentire, chi non risponde più si chiude automaticamente.",
        },
        {
            "guildBoard",
            "new",
            "Quadro per capogilda e vice",
            "Equipaggiamento della gilda e rendimento del reclutamento.",
        },
        {
            "addon",
            "new",
            "Viperium con il joystick",
            "Tutto senza mouse né tastiera, e le prime pagine fatte apposta a tutto schermo. La ruota si apre con LT + Menu, o con Share su PlayStation.",
        },
        {
            "addon",
            "better",
            "Cerca",
            "Capisce le parole di tutti i giorni, per esempio ubrs o chiave. Anche dalla chat, con /vm ubrs.",
        },
        {
            "addon",
            "better",
            "Nuovo aspetto",
            "Angoli tondi come nel gioco, icone e illustrazioni ridipinte.",
        },
        {
            "addon",
            "fixed",
            "Chi rientra in gioco",
            "Gare, tornei, eventi e reclutamento arrivano giusti anche a chi era offline.",
        },
        {
            "app",
            "new",
            "Guide nell'app",
            "Dungeon, Raid e classi si leggono anche a gioco chiuso.",
        },
    },
    {
        version = "3.86.0",
        {
            "overview",
            "new",
            "Alla tua portata",
            "Pezzi, borse e oggetti utili che puoi avere ora, con cosa ti danno e dove si prendono.",
        },
        {
            "rewardExperience",
            "new",
            "Portami qui",
            "Per tutte le missioni del diario, con scritto dove si fanno o a chi si consegnano.",
        },
        {
            "rewardExperience",
            "fixed",
            "Missioni consegnate o abbandonate",
            "Spariscono subito dall'elenco.",
        },
        {
            "groups#help",
            "new",
            "Borse per i compagni",
            "Chi sa farle vede a chi servono. La gilda vede solo quanto è grande la tua borsa più piccola, mai cosa c'è dentro.",
        },
        {
            "recruiting",
            "better",
            "Suoni e «Invita»",
            "Un suono quando la campagna parte e quando si può scrivere in General. Dopo «Scrivi» c'è «Invita».",
        },
        { "addon", "better", "Nuove illustrazioni", "Per dungeon, reputazioni, professioni ed eventi." },
        { "addon", "fixed", "Guide ricontrollate", "Classi, reputazioni e dungeon." },
        {
            "app",
            "better",
            "Aggiornamenti più chiari",
            "Dice cosa serve dopo ogni aggiornamento. Quella del Microsoft Store si aggiorna automaticamente.",
        },
    },
    {
        version = "3.65.0",
        {
            "addon",
            "new",
            "Nuovo aspetto",
            "Menu di simboli a sinistra e più spazio alle pagine. Il tasto in fondo al menu mostra i nomi.",
        },
        {
            "dungeonLoot",
            "new",
            "Guidami nei Dungeon e nei Raid",
            "Ti porta da un boss all'altro, con la mappa e la strategia. Compare quando entri.",
        },
        {
            "dungeonLoot",
            "new",
            "Portami qui",
            "Ti guida fino all'entrata, con le missioni nell'ordine giusto e quelle da condividere con i compagni.",
        },
        {
            "upgrades",
            "better",
            "Al massimo cinque scelte per pezzo",
            "Con la guida per ottenerle e il segno su «Bis pre-raid» e «Bis raid».",
        },
        { "goals", "new", "Quanto manca al prossimo raid", "Per te e per la gilda." },
        {
            "rewardRecipeMaterials",
            "better",
            "Guidami passo per passo",
            "Spiega ogni passo e ti porta dal mercante o dal maestro.",
        },
        { "groups", "new", "Cerca compagni anche fuori gilda", "E in Compagni vedi chi puoi aiutare." },
        {
            "recruiting",
            "new",
            "Reclutamento",
            "Chi vuole partecipa e scrive in General a turno, con un clic.",
        },
        { "app", "new", "Accedi con Discord", "In gioco vedi chi è online su Discord." },
        { "addon", "better", "Nomi del gioco in inglese", "In italiano solo con QuestIT attivo." },
    },
}
L.releaseFloorSaved = "Versione minima aggiornata: verrà comunicata ai membri online."
L.releaseFloorInvalid =
    "Versione minima non valida: usa una versione della stessa serie, non successiva alla tua."
L.releaseRestored = "La tua versione è di nuovo accettata. Scrivi /reload per riattivare Viperium."
