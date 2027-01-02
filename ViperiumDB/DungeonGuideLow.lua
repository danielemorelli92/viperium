local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Strategy guide, dungeons up to level 40. Written for Viperium from the
-- facts of published guides (REFERENCES.md); spells keep the client's names.
-- Boss: { summary, plan, { spell ID, name, action, advice, icon }, ... }.
-- `tank`, `healer`, `damage`: what that role does here, when the line of the plan
-- (L.dungeonGuidePlans) would tell it something else.
-- Enemy: { name, action, advice, icon }. The spell ID is 0 for a creature or
-- an event, which has an icon instead: the ID of a spell with a fitting one
-- or a file of Interface\Icons.

add("ragefireChasm", {
    route = {
        "Attraversa le sale dei trogg: la grotta di Oggleflint è a destra della prima.",
        "Prosegui nella zona dei Searing Blade, a piccoli gruppi.",
        "Taragaman sta sulla piattaforma al centro dell'incrocio, sopra la lava.",
        "Prendi la rampa di destra per Bazzalan, poi chiudi con Jergosh nell'ultima sala.",
    },
    tips = { "I nemici stanno in gruppi da 2 a 4: tirane uno alla volta e aspetta il mana dell'healer." },
    mobs = {
        {
            "Ragefire Shaman",
            "interrupt",
            "Interrompi la sua cura, altrimenti il gruppo di trogg non muore mai.",
            11986,
        },
        {
            "Searing Blade Warlock",
            "kill",
            "È il nemico più pericoloso. Nasconditi dietro un angolo: smette di lanciare e ti viene incontro.",
            20791,
        },
    },
    bosses = {
        [11517] = {
            "Due trogg lo proteggono. Bloccane uno, uccidi l'altro e poi passa al boss.",
            "control",
            { 15496, "Cleave", "face", "Il tank lo gira verso il muro, gli altri restano dietro." },
        },
        [11520] = {
            "Combatti al centro della piattaforma: chi viene lanciato vicino al bordo finisce nella lava.",
            "range",
            {
                18072,
                "Uppercut",
                "tank",
                "Tienilo lontano dai bordi, così il volo non ti porta nella lava.",
            },
            {
                11970,
                "Fire Nova",
                "range",
                "Colpisce chi gli sta vicino. Chi attacca a distanza resta lontano.",
            },
        },
        [11518] = {
            "Due guardie ai lati. Bloccane una, uccidi l'altra e poi concentratevi su di lui.",
            "control",
            { 20800, "Immolate", "heal", "Fuoco su un giocatore: tienilo curato." },
            {
                18267,
                "Curse of Weakness",
                "dispel",
                "Riduce i danni del tank, che fatica a tenere i nemici.",
            },
        },
        [11519] = {
            "Tira prima la guardia alla sua sinistra, blocca l'altra e abbattilo in fretta.",
            "control",
            {
                14873,
                "Sinister Strike",
                "tank",
                "Colpisce forte un solo bersaglio: tieni il tank a vita alta.",
            },
            { 2818, "Deadly Poison", "dispel", "Togli il veleno dal tank." },
        },
    },
})

add("hallOfThanes", {
    route = {
        "Entra da Old Ironforge e scendi fino in fondo al percorso.",
        "Faldrim pattuglia la sua sala: libera un angolo e aspettalo lì.",
        "Affronta Magmatus, poi Plunder.",
        "Chiudi con Durgen, circondato da golem e Looter.",
    },
    tips = { "Le bombe degli Engineer si vedono arrivare: basta spostarsi." },
    mobs = {
        {
            "Dark Iron Looter",
            "kill",
            "Colpiscono in fretta: in tanti svuotano la vita del tank. Uccidili per primi.",
            "Ability_DualWield",
        },
        {
            "Dark Iron Engineer",
            "move",
            "Lancia bombe in un punto preciso. Esci dall'area.",
            "INV_Misc_Bomb_05",
        },
        {
            "Dark Iron Summoner",
            "kill",
            "Lancia palle di fuoco da lontano. Mettiti dietro un pilastro per farlo avvicinare.",
            1291218,
        },
        {
            "Lesser Stone Golem",
            "control",
            "Colpisce forte. Tirane uno alla volta, o blocca gli altri.",
            5568,
        },
    },
    bosses = {
        [261306] = {
            "Libera parte della sala e tiralo quando la ronda lo porta vicino a voi.",
            "simple",
            { 26048, "Mind Blast", "interrupt", "Danno d'ombra sul bersaglio: interrompilo se potete." },
            { 1292602, "Anvilmar's Curse", "dispel", "Resta 10 minuti sul tank: toglila se potete." },
        },
        [261316] = {
            "Porta il boss lontano dal gruppo e uccidi prima il Summoner che lo accompagna.",
            "adds",
            {
                0,
                "Onda di fuoco",
                "heal",
                "Fuoco su tutti i vicini. L'healer tiene pronte le cure.",
                "Spell_Fire_SelfDestruct",
            },
            { 1293228, "Combust", "heal", "Brucia un giocatore a caso: curalo subito." },
        },
        [261311] = {
            "Spinge chi è vicino e carica un giocatore a caso: combatti lontano dagli altri nemici.",
            "wall",
            {
                10101,
                "Knock Away",
                "tank",
                "Tank con le spalle al muro, in una zona libera. Healer e tiratori lontani.",
            },
        },
        [261319] = {
            "Uccidi prima i Looter, poi i due golem uno alla volta, infine il boss.",
            "adds",
            { 26070, "Fear", "watch", "Fa scappare il gruppo: tiralo nella sala precedente, già vuota." },
            { 12054, "Rend", "heal", "Sanguinamento forte sul tank." },
        },
    },
})

add("wailingCaverns", {
    route = {
        "Il percorso è libero: servono i quattro Lord of the Fang per liberare Naralex.",
        "Verdan apre la scorciatoia della cascata alle sue spalle.",
        "Con i quattro Lord morti, parla con il Disciple of Naralex all'ingresso e scortalo.",
        "Dopo la seconda ondata compare Mutanus, il boss finale.",
    },
    tips = {
        "Il sonno dei druidi è il vero pericolo: decidete prima chi lo interrompe.",
        "Se il Disciple muore l'evento finisce fino al reset del dungeon.",
    },
    mobs = {
        {
            "Druid of the Fang",
            "interrupt",
            "Addormenta l'healer e si cura. Affrontatene uno alla volta e interrompete il sonno.",
            8040,
        },
    },
    bosses = {
        [3669] = {
            "Elimina prima i tre pitoni. A metà scontro diventa un serpente e colpisce più forte.",
            "interrupt",
            { 8040, "Druid's Slumber", "interrupt", "La priorità: non deve addormentare l'healer." },
            { 5187, "Healing Touch", "interrupt", "Interrompi anche la cura." },
            { 7965, "Cobrahn Serpent Form", "tank", "Da serpente fa molti più danni al tank." },
        },
        [3671] = {
            "Blocca il druido che arriva con lei e interrompi ogni sonno.",
            "interrupt",
            { 700, "Sleep", "interrupt", "Due giocatori addormentati insieme bastano per perdere." },
            { 5187, "Healing Touch", "interrupt", "Si cura se la lasciate fare." },
            { 8148, "Thorns Aura", "heal", "Chi la colpisce da vicino subisce danni." },
        },
        [3653] = {
            "Una tartaruga con molta {armatura|Armor}: lo scontro è lungo ma tranquillo.",
            "simple",
            { 13496, "Dazed", "tank", "Non dargli le spalle, o ti rallenta." },
        },
        [3670] = {
            "Elimina lo Shambler, blocca il druido vicino e resta addosso a Pythas.",
            "interrupt",
            { 700, "Sleep", "interrupt", "Tenete sempre un'interruzione pronta." },
            { 8147, "Thunderclap", "range", "Colpisce e rallenta chi è vicino." },
            { 5187, "Healing Touch", "interrupt", "Interrompi la cura." },
        },
        [3674] = {
            "Boss facoltativo. Il fulmine rimbalza fra chi combatte vicino.",
            "spread",
            { 6254, "Chained Bolt", "spread", "Rimbalza su tre giocatori vicini: state larghi." },
        },
        [3673] = {
            "Si può tirare da solo: è il più facile dei quattro Lord.",
            "interrupt",
            { 700, "Sleep", "interrupt", "Come per gli altri druidi, va fermato subito." },
            { 5187, "Healing Touch", "interrupt", "Interrompi la cura." },
        },
        [5775] = {
            "Blocca a terra tutti quelli che ha vicino. Va ucciso per aprire la scorciatoia.",
            "range",
            {
                8142,
                "Grasping Vines",
                "range",
                "Blocca entro 10 metri: chi attacca a distanza stia al massimo.",
            },
        },
        [3654] = {
            "Arriva alla fine dell'evento di Naralex. Fa scappare e addormenta il gruppo.",
            "range",
            { 8150, "Thundercrack", "range", "Danno forte a chi è vicino. A distanza stai al massimo." },
            { 7399, "Terrify", "watch", "Un giocatore scappa: libera la zona prima dell'evento." },
            { 7967, "Naralex's Nightmare", "dispel", "Addormenta: svegliate prima l'healer." },
        },
        [5912] = {
            "Raro, con altri nemici attorno. Blocca un druido e uccidi l'altro prima del drago.",
            "adds",
            {
                0,
                "Guardie druide",
                "interrupt",
                "Interrompi il loro sonno: il tank è già sotto pressione.",
                "Spell_Nature_Sleep",
            },
        },
    },
})

add("ruinsOfLordaeron", {
    route = {
        "Witherfang pattuglia King's Alley, vicino all'ingresso.",
        "The Baron è in fondo al corridoio a sud-est.",
        "A sud-ovest accendi il fuoco nel camino della casa in rovina: arriva Viktor.",
        "A ovest attiva la statua con gli occhi accesi: arriva The Abandoned.",
        "Bjork è nel corridoio a nord-ovest, Rath'mael al centro.",
        "Con tutti i boss morti può comparire il Lordaeron Captain, a ovest.",
    },
    tips = {
        "Gli stordimenti risolvono quasi tutto: tenetene uno per Baron, Rath'mael e le Banshee.",
        "Le pattuglie sono vicine fra loro: tira indietro i nemici, verso la zona già libera.",
    },
    mobs = {
        {
            "Venom Lurker",
            "tank",
            "Gruppi di ragni in movimento. Aspetta che passino e tirali indietro.",
            "Ability_Hunter_Pet_Spider",
        },
        {
            "Shrieking Banshee",
            "interrupt",
            "Zittisce chi lancia magie: stordiscila.",
            "Spell_Shadow_PsychicScream",
        },
        {
            "Flesh Golem",
            "tank",
            "Colpisce forte e lancia via il tank. Combatti con le spalle al muro.",
            "Ability_Creature_Disease_02",
        },
        {
            "Ragged Ghoul",
            "tank",
            "Gruppi da 3 o 4, vicini ad altri: è facile tirarne troppi.",
            "Spell_Shadow_AnimateDead",
        },
    },
    bosses = {
        [250660] = {
            "Colpisce molto forte. Il tank deve essere sempre a vita piena.",
            "cleave",
            {
                17307,
                "Knockout",
                "interrupt",
                "Danno enorme e perdita di minaccia. Stordiscilo mentre lancia.",
            },
            { 15284, "Cleave", "face", "State alle sue spalle: davanti resta solo il tank." },
        },
        [250483] = {
            "Uccidi i due ragni piccoli, poi il boss.",
            "adds",
            { 3358, "Leech Poison", "dispel", "Togli il veleno dal tank." },
        },
        [256035] = {
            "Prima arrivano cinque ondate di scheletri: sono la parte difficile.",
            "adds",
            {
                0,
                "Ondate di scheletri",
                "heal",
                "L'healer finisce il mana: usate pozioni e bende.",
                "Spell_Shadow_RaiseDead",
            },
            { 3358, "Leech Poison", "dispel", "Togli il veleno e lascia al tank il tempo di prenderlo." },
        },
        [250631] = {
            "Tre ondate di nemici, poi il boss.",
            "interrupt",
            { 1266011, "Life Drain", "interrupt", "Prosciuga il tank: stordisci o interrompi." },
            { 1220855, "Frost Nova", "range", "Blocca chi è vicino per qualche secondo." },
            { 12544, "Frost Armor", "watch", "Rallenta chi lo colpisce da vicino." },
        },
        [256097] = {
            "Scontro breve e semplice. Attento solo a dove vi spinge.",
            "wall",
            {
                1301635,
                "Anti-Magic Shield",
                "watch",
                "Per pochi istanti ignora la magia: tieni i colpi migliori.",
            },
            { 0, "Spinta", "tank", "Combatti lontano dagli altri nemici.", "Ability_Kick" },
        },
        [250657] = {
            "Libera i nemici attorno a lui, poi fermate ogni Flamestrike.",
            "interrupt",
            {
                1279983,
                "Flamestrike",
                "interrupt",
                "Uno stordimento lo annulla. Se parte, esci dal punto in cui eri.",
            },
            {
                0,
                "Onda attorno al boss",
                "heal",
                "Danni a chi è vicino, da curare.",
                "Spell_Shadow_ShadowWordPain",
            },
        },
        [255699] = {
            "Compare solo dopo tutti gli altri boss. Il pericolo è la sua lunga ronda.",
            "simple",
            {
                0,
                "Ronda",
                "tank",
                "Libera prima i nemici attorno, poi tiralo in un punto sicuro.",
                "INV_Misc_SpyGlass_02",
            },
        },
    },
})

add("deadmines", {
    route = {
        "Rhahk'Zor, poi i minatori attorno a Miner Johnson.",
        "Attraversa le sale di Sneed e di Gilnid, nella fonderia dei goblin.",
        "Sulla passerella della nave ti aspetta Mr. Smite.",
        "Sali sulla nave: Captain Greenskin, poi Edwin VanCleef.",
        "Cookie è più in basso, vicino all'acqua.",
    },
    tips = { "Dopo ogni boss guardati alle spalle: arrivano nuove pattuglie." },
    mobs = {
        {
            "Goblin Engineer",
            "interrupt",
            "Evoca un golem telecomandato. Stordiscilo mentre lancia e uccidi il goblin per primo.",
            3605,
        },
        {
            "Defias Squallshaper",
            "stack",
            "Congela chi è vicino. State uniti al tank e blocca uno dei maghi.",
            122,
        },
    },
    bosses = {
        [644] = {
            "Due guardie con lui: bloccane una e uccidi l'altra.",
            "control",
            { 6304, "Slam", "tank", "Colpo forte sul tank." },
        },
        [3586] = {
            "Raro. Uccidi prima i minatori che lo circondano.",
            "adds",
            { 12097, "Pierce Armor", "heal", "Toglie {armatura|Armor} al tank: servono più cure." },
        },
        [642] = {
            "Libera i Woodcarver dalla sala prima di tirarlo. Alla fine Sneed salta fuori.",
            "adds",
            { 3603, "Distracting Pain", "heal", "Danno su un giocatore." },
            { 7399, "Terrify", "watch", "Fa scappare: la sala deve essere vuota." },
        },
        [643] = {
            "Esce dal suo robot. Aspetta che il tank lo prenda, poi attaccate.",
            "simple",
            { 6713, "Disarm", "tank", "Il tank perde l'arma e un po' di minaccia." },
        },
        [1763] = {
            "Blocca il Goblin Engineer prima di iniziare.",
            "control",
            { 5213, "Molten Metal", "watch", "Rallenta e brucia un giocatore." },
        },
        [646] = {
            "Uccidi le due guardie prima che scenda al 66%. Cambia arma due volte.",
            "adds",
            { 6432, "Smite Stomp", "heal", "Stordisce tutti. Tank a vita piena prima del 66% e del 33%." },
            { 6435, "Smite Slam", "tank", "Con il martello fa i danni più alti." },
        },
        [647] = {
            "Blocca lo Squallshaper, elimina gli altri aiutanti, poi Greenskin.",
            "control",
            { 15496, "Cleave", "face", "Giralo di spalle al gruppo." },
            { 5208, "Poisoned Harpoon", "dispel", "Veleno su un giocatore." },
        },
        [639] = {
            "Uccidi le due guardie, poi VanCleef. A metà vita ne chiama altre due.",
            "adds",
            { 3391, "Thrash", "tank", "Raffica di colpi: tieni pronte le difese del tank." },
            {
                0,
                "Rinforzi al 50%",
                "interrupt",
                "Uno stordimento fra il 55% e il 51% può evitarli.",
                "Ability_Warrior_BattleShout",
            },
        },
        [645] = {
            "Boss facoltativo. Tiralo verso l'uscita, lontano dagli altri nemici.",
            "interrupt",
            { 5174, "Cookie's Cooking", "interrupt", "Si cura: interrompilo." },
            { 6306, "Acid Splash", "spread", "Acido su chi è vicino." },
        },
    },
})

add("shadowfangKeep", {
    route = {
        "Attraversa le celle e il cortile: qui trovi Rethilgore, i destrieri e Razorclaw.",
        "Baron Silverlaine nella sala da pranzo, poi Commander Springvale.",
        "Sali le mura: Odo e, se c'è, il Deathsworn Captain.",
        "Fenrus, Nandos e infine Arugal in cima alla torre.",
    },
    tips = {
        "Prima di Fenrus una pattuglia può attirare tutta la sala: tira pochi nemici fino alla porta.",
        "Contro i Moonwalker servono danni fisici: porta almeno un altro corpo a corpo.",
    },
    mobs = {
        {
            "Shadowfang Moonwalker",
            "watch",
            "Per 10 secondi ignora la magia: colpiscilo con le armi.",
            24021,
        },
        { "Wailing Guardsman", "range", "Zittisce entro 5 metri: l'healer stia lontano.", 7074 },
    },
    bosses = {
        [3914] = {
            "Tira solo due dei nemici attorno, uccidi il Worg e poi il boss.",
            "control",
            { 7295, "Soul Drain", "heal", "Prosciuga un giocatore: poco danno." },
        },
        [3864] = {
            "Tirandone uno arrivano tutti e tre. Blocca un cavallo e uccidi gli altri in ordine.",
            "control",
            { 7139, "Fel Stomp", "heal", "Colpisce fortissimo: healer pronto dal primo secondo." },
        },
        [3886] = {
            "Libera la stanza e aspetta la pattuglia prima di tirarlo.",
            "simple",
            { 7485, "Butcher Drain", "heal", "Prosciuga il tank: poco danno." },
        },
        [3887] = {
            "Rende quasi inutili le cure sul tank: aiutate l'healer.",
            "simple",
            { 7068, "Veil of Shadow", "dispel", "Cure ridotte del 75%. Toglila subito: è una maledizione." },
        },
        [4278] = {
            "Uccidi prima l'Haunted Servitor e tieni il Guardsman lontano dai maghi.",
            "adds",
            { 1026, "Holy Light", "interrupt", "Si cura molto: interrompi ogni lancio." },
            { 5588, "Hammer of Justice", "heal", "Stordisce il tank per qualche secondo." },
        },
        [4279] = {
            "Uccidi i due pipistrelli prima di Odo.",
            "adds",
            { 7481, "Howling Rage", "tank", "Diventa sempre più forte: non allungare lo scontro." },
        },
        [3872] = {
            "Raro. Tienilo lontano dai Guardsman.",
            "cleave",
            { 15496, "Cleave", "face", "Giralo di spalle al gruppo." },
            { 9080, "Hamstring", "watch", "Rallenta il tank." },
        },
        [4274] = {
            "Scontro semplice. Il pericolo è la sala che viene prima.",
            "simple",
            { 7125, "Toxic Saliva", "heal", "Danno nel tempo sul tank." },
        },
        [3927] = {
            "Uccidi i quattro Worg attorno a lui, poi ogni lupo che chiama.",
            "adds",
            { 7487, "Call Bleak Worg", "kill", "Uccidi subito ogni lupo evocato." },
        },
        [4275] = {
            "Si teletrasporta di continuo. A distanza salite sulla piattaforma, gli altri lo aspettano lì.",
            "interrupt",
            { 22709, "Void Bolt", "interrupt", "Il suo colpo più forte: interrompilo o cura subito." },
            { 7621, "Arugal's Curse", "dispel", "Trasforma un compagno in un Worg ostile." },
            { 7587, "Shadow Port", "watch", "Non inseguirlo verso l'healer: aspetta che torni." },
            { 7803, "Thundershock", "range", "Colpisce chi gli sta vicino." },
        },
        [4627] = {
            "Quando Fenrus muore appaiono quattro Voidwalker nella sua stanza: prendili subito.",
            "adds",
            healer = "Aspetta che il tank li abbia presi, poi cura.",
            {
                0,
                "Quattro Voidwalker",
                "tank",
                "Vanno verso chi cura: il tank li raccoglie appena appaiono.",
                "Spell_Shadow_SummonVoidWalker",
            },
            { 0, "Danni ad area", "kill", "Non sono élite: uccidili insieme.", "Spell_Shadow_RainOfFire" },
        },
    },
})

add("blackfathomDeeps", {
    route = {
        "Ghamoo-ra è nella prima sala.",
        "Un passaggio sott'acqua a destra porta alla grotta di Lady Sarevess.",
        "Libera la sala dei murloc e affronta Gelihast. L'altare dietro di lui dà un bonus.",
        "Uccidi Kelris, poi accendi i quattro bracieri: un'ondata per ciascuno.",
        "La porta si apre su Aku'mai.",
    },
    tips = {
        "Accendi un braciere alla volta, solo quando l'healer ha mana.",
        "L'ondata delle tartarughe è la più dura: un secondo giocatore ne tiene una.",
    },
    mobs = {
        {
            "Fallenroot Hellcaller",
            "interrupt",
            "Brucia il mana dell'healer: interrompilo e uccidilo per primo.",
            20817,
        },
        {
            "Aku'mai Snapjaw",
            "kite",
            "Le tartarughe dei bracieri colpiscono forte: allontanane una.",
            "Ability_Hunter_Pet_Turtle",
        },
    },
    bosses = {
        [4887] = {
            "Molta {armatura|Armor}: scontro lungo, ma facile.",
            "spread",
            { 5568, "Trample", "spread", "Danno a chi è vicino." },
        },
        [4831] = {
            "Due naga la proteggono. Bloccane una, uccidi l'altra e poi Sarevess.",
            "control",
            { 8435, "Forked Lightning", "face", "Fulmini davanti a lei: girala verso il muro." },
            { 865, "Frost Nova", "range", "Congela chi è vicino." },
            { 246, "Slow", "dispel", "Rallenta un giocatore." },
        },
        [6243] = {
            "Svuota la sala dei murloc prima di tirarlo.",
            "simple",
            { 6533, "Net", "tank", "Blocca il tank: gli altri non si allontanino." },
        },
        [12902] = {
            "Uno sciamano che combatte con i fulmini e si copre con uno scudo.",
            "interrupt",
            {
                12167,
                "Lightning Bolt",
                "interrupt",
                "Un dardo ogni pochi secondi: è quasi tutto il suo danno.",
            },
            {
                12550,
                "Lightning Shield",
                "dispel",
                "Ferisce chi lo colpisce. Dissolvilo, o la mischia aspetta che si consumi.",
            },
        },
        [4830] = {
            "Boss facoltativo sott'acqua. Il pericolo è finire l'aria.",
            "simple",
            { 0, "Respiro", "watch", "Risali prima che la barra finisca.", "Spell_Shadow_DemonBreath" },
        },
        [4832] = {
            "Poco pericoloso, se l'healer resta sveglio.",
            "interrupt",
            { 8399, "Sleep", "interrupt", "Addormenta: tieni il tank a vita alta." },
            { 15587, "Mind Blast", "heal", "Danno d'ombra su un giocatore." },
        },
        [4829] = {
            "Colpisce forte il tank. Spostati dalle nubi, così l'healer pensa solo a lui.",
            "move",
            { 3815, "Poison Cloud", "move", "Nube che resta a terra: esci subito." },
            { 3490, "Frenzied Rage", "tank", "Attacca molto più in fretta per 5 secondi." },
        },
        [12876] = {
            "Un elementale d'acqua legato a una missione: appare quando si usa la Fathom Stone, sott'acqua.",
            "interrupt",
            { 15043, "Frostbolt", "interrupt", "Interrompi i dardi di gelo." },
            {
                15531,
                "Frost Nova",
                "range",
                "Blocca chi gli sta vicino fino a 8 secondi: chi cura e chi lancia resta lontano.",
            },
        },
    },
})

add("stockade", {
    route = {
        "Per l'{Orda|Horde} l'ingresso è dentro Stormwind: arrivarci è la parte più difficile.",
        "Avanza cella per cella. Targorr di solito è in fondo al corridoio nord.",
        "Libera i corridoi attorno a Dextren prima di affrontarlo.",
    },
    tips = { "I boss hanno quasi sempre due guardie: bloccane una, uccidi l'altra, poi il boss." },
    mobs = {
        { "Defias Prisoner", "tank", "Disarma il tank: aspetta qualche secondo prima di attaccare.", 6713 },
    },
    bosses = {
        [1696] = {
            "Blocca una guardia, uccidi l'altra, poi Targorr.",
            "control",
            { 8599, "Enrage", "tank", "Quando si infuria colpisce molto più forte." },
            { 3391, "Thrash", "heal", "Colpi multipli sul tank." },
        },
        [1666] = {
            "Come Targorr: una guardia bloccata, una uccisa, poi il boss.",
            "control",
            { 8242, "Shield Slam", "tank", "Colpo di scudo sul tank." },
        },
        [1717] = {
            "Due guardie e fulmini che rimbalzano.",
            "spread",
            { 421, "Chain Lightning", "spread", "State larghi: rimbalza fra chi è vicino." },
            { 6742, "Bloodlust", "tank", "Fa attaccare più in fretta un nemico." },
        },
        [1663] = {
            "Il suo urlo fa scappare tutti: i corridoi devono essere vuoti.",
            "simple",
            { 5246, "Intimidating Shout", "watch", "Combatti lontano dalle celle ancora piene." },
        },
        [1716] = {
            "Stordisce il gruppo con le bombe fumogene.",
            "simple",
            { 7964, "Smoke Bomb", "heal", "Tank a vita piena prima dello stordimento." },
        },
        [1720] = { "Raro. Libera le guardie attorno e abbattilo.", "simple" },
    },
})

add("scarletGraveyard", {
    route = {
        "Interrogator Vishas è all'inizio, fra i carcerieri.",
        "Attraversa il cimitero fino alla cripta di Bloodmage Thalnos.",
        "I tre rari compaiono fra le tombe, uno alla volta.",
    },
    tips = { "Un Unfettered Spirit da solo indica un punto dove può comparire un raro." },
    mobs = {
        {
            "Scarlet Scryer",
            "interrupt",
            "Lancia ombra da lontano. Nasconditi dietro un angolo per farlo avvicinare.",
            9613,
        },
        { "Anguished Dead", "dispel", "Il più pericoloso: la sua maledizione blocca le cure.", 7068 },
        { "Haunting Phantasm", "kill", "Evoca un'illusione: uccidilo in fretta.", "Spell_Shadow_Haunting" },
    },
    bosses = {
        [3983] = {
            "Scontro semplice. Non attirare altri nemici.",
            "simple",
            { 9034, "Immolate", "heal", "Fuoco nel tempo su un giocatore." },
        },
        [6490] = {
            "Raro. Fa scappare il gruppo: libera la zona prima di iniziare.",
            "simple",
            { 7399, "Terrify", "watch", "Attento ai nemici vicini." },
            { 5137, "Call of the Grave", "dispel", "Può farti male anche dopo che è morto." },
            { 9373, "Soul Siphon", "interrupt", "Prosciuga un giocatore." },
        },
        [6488] = {
            "Raro. Attaccatelo da dietro.",
            "cleave",
            { 15496, "Cleave", "face", "Davanti resta solo il tank." },
        },
        [6489] = {
            "Raro. Una nube di veleno fa danni a tutti.",
            "move",
            { 3815, "Poison Cloud", "move", "Esci dalla nube, l'healer controlla il gruppo." },
            { 21007, "Curse of Weakness", "dispel", "Riduce i danni fisici." },
        },
        [4543] = {
            "Fa molti danni magici ad area. State larghi.",
            "spread",
            { 8814, "Flame Spike", "move", "Fuoco a terra: spostati." },
            { 12470, "Fire Nova", "range", "Esplode su chi gli sta vicino." },
            { 9613, "Shadow Bolt", "interrupt", "Interrompilo quando puoi." },
        },
    },
})

add("scarletLibrary", {
    route = {
        "Il portale è a destra nella sala d'ingresso del monastero.",
        "Houndmaster Loksey è il primo boss, con i suoi tre cani.",
        "Attraversa le sale fino ad Arcanist Doan.",
        "La Scarlet Key è nel forziere della sua stanza: apre Armory e Cathedral.",
    },
    tips = {
        "Chi scappa chiama altri nemici: rallentalo o stordiscilo. È la causa più comune di sconfitta.",
    },
    mobs = {
        { "Scarlet Chaplain", "interrupt", "Si cura e si protegge: uccidilo per primo.", 6065 },
        {
            "Scarlet Diviner",
            "interrupt",
            "Palle di fuoco da lontano. Fallo avvicinare da dietro un angolo.",
            9053,
        },
        { "Scarlet Monk", "tank", "Interrompe i maghi a calci: tienilo sul tank.", 11978 },
    },
    bosses = {
        [3974] = {
            "Blocca un cane, uccidi gli altri due, poi Loksey.",
            "control",
            { 6742, "Bloodlust", "tank", "A vita bassa attacca molto più in fretta." },
            { 11549, "Battle Shout", "watch", "Aumenta i danni dei suoi cani." },
        },
        [6487] = {
            "Tienilo al centro. Quando prepara Detonation correte tutti ai bordi.",
            "move",
            tank = "Tienilo al centro. Quando prepara Detonation corri ai bordi o dietro un pilastro.",
            { 9435, "Detonation", "move", "Danno enorme al centro: corri ai bordi o dietro un pilastro." },
            { 13323, "Polymorph", "dispel", "Trasforma un compagno: liberalo." },
            { 8988, "Silence", "range", "Zittisce chi è vicino: l'healer resti ai bordi." },
            { 9433, "Arcane Explosion", "heal", "Danno ad area da curare." },
        },
    },
})

add("scarletArmory", {
    route = {
        "Serve la Scarlet Key, dalla Library. La porta è in fondo a destra.",
        "Avanza a gruppi di 2 o 3 nemici, attento alle pattuglie nei corridoi.",
        "Herod ti aspetta nell'ultima sala rotonda.",
    },
    tips = { "Dopo la morte di Herod arrivano più di 20 reclute: state uniti e usate gli attacchi ad area." },
    mobs = {
        { "Scarlet Evoker", "interrupt", "Palle di fuoco e scudo di fiamme: uccidilo presto.", 133 },
        { "Scarlet Protector", "interrupt", "Cura i compagni: interrompilo.", 2054 },
        { "Scarlet Myrmidon", "tank", "A vita bassa si infuria: finiscilo in fretta.", 8599 },
        { "Scarlet Guardsman", "watch", "Disarma il tank.", 676 },
    },
    bosses = {
        [3975] = {
            "Tank al centro, chi attacca a distanza sulle scale. Quando gira su sé stesso, scappate tutti.",
            "range",
            { 8989, "Whirlwind", "move", "Esci dal centro, anche il tank: non si può reggere." },
            { 22540, "Cleave", "face", "Davanti resta solo il tank." },
            { 8260, "Rushing Charge", "watch", "Carica un giocatore lontano." },
            { 8269, "Enrage", "tank", "A vita bassa colpisce più forte." },
        },
    },
})

add("scarletCathedral", {
    route = {
        "Serve la Scarlet Key. La porta è a sinistra nella sala d'ingresso.",
        "Libera tutto il cortile, poi la cappella e le stanze laterali.",
        "Fairbanks è in una stanza laterale nascosta.",
        "Solo a cappella vuota tira Mograine: chiama tutti i nemici rimasti.",
    },
    tips = { "Non toccare Mograine finché resta anche un solo gruppo nella cappella." },
    mobs = {
        { "Scarlet Abbot", "interrupt", "Cura gli altri: interrompilo e uccidilo per primo.", 2054 },
        { "Scarlet Wizard", "range", "Esplosioni arcane attorno a sé: state lontani.", 1449 },
        { "Scarlet Champion", "tank", "Colpisce forte il tank.", 17284 },
    },
    bosses = {
        [4542] = {
            "Boss nascosto. Sembra morto finché non lo tocchi.",
            "interrupt",
            { 12039, "Heal", "interrupt", "Si cura: interrompilo." },
            { 8282, "Curse of Blood", "dispel", "Aumenta i danni fisici subiti." },
            { 6213, "Fear", "watch", "Fa scappare un giocatore." },
        },
        [3976] = {
            "Uccidilo una prima volta. Poi arriva Whitemane, che lo resuscita.",
            "simple",
            { 853, "Hammer of Justice", "heal", "Stordisce il tank per qualche secondo." },
            { 642, "Divine Shield", "watch", "Diventa immune: aspetta che finisca." },
        },
        [3977] = {
            "Addormenta tutti e resuscita Mograine. Poi il tank tiene lui e il gruppo abbatte lei.",
            "adds",
            tank = "Quando Mograine torna, tieni lui: il gruppo abbatte lei.",
            damage = "Colpisci lei: a Mograine pensa il tank.",
            { 9256, "Deep Sleep", "watch", "Non si evita: preparati a riprendere subito." },
            { 9232, "Scarlet Resurrection", "watch", "Mograine torna a vita piena." },
            { 12039, "Heal", "interrupt", "Interrompi ogni cura." },
            { 22187, "Power Word: Shield", "dispel", "Togli lo scudo, se puoi." },
        },
    },
})
