local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of the Temple of Atal'Hakkar: three maps, then for each
-- encounter the steps, the drawings of its own and the mistakes to avoid.
-- Boss: { summary, plan, abilities..., steps, mistakes, draw or phases }.
-- Phase: { title, text, abilities..., draw }.
-- Part of the way: { title, steps..., draw }. Drawings: DungeonGuideDiagram.

-- The floor of the dragons, in the pixels of the client's own map (uiMapID 220): the
-- roads and the distances are the real ones, north at the top. The format is in
-- GuideContents.lua. Each way to a room to the east or west goes around by the south
-- or by the north. WalkSunkenTemple.lua uses the same map.
local sacrifice, chosen = "The Pit of Sacrifice", "Lair of the Chosen"
local fallen, dreamer = "Sanctum of the Fallen God", "Chamber of the Dreamer"
local pit = addon.DungeonPlans.drawing({ 180, 132, 640, 510 }, "temple", {
    { 22, 500, 140, 500, 210 },
    { 204, 501, 304, room = sacrifice },
    { 52, 440, 262, 300, 178, 236, 178, 236, 264 },
    { 52, 440, 346, 300, 428, 236, 428, 236, 348 },
    { 52, 562, 346, 702, 428, 766, 428, 766, 348 },
    { 52, 562, 262, 622, 226 },
    { 104, 240, 256, 240, 354, room = fallen },
    { 104, 762, 240, 762, 354, room = chosen },
    { 52, 501, 390, 501, 550 },
    { 74, 420, 581, 576, 581 },
    { 50, 570, 583, 626, 583 },
    { 100, 670, 530, 670, 636, room = dreamer },
    { 56, 501, 304, tint = "dark", over = true },
}, {
    { 5721, 444, 296, text = "Dreamscythe" },
    { 5720, 558, 296, text = "Weaver" },
    { 5710, 762, 276, text = "Jammal'an" },
    { 5711, 762, 336, text = "Ogom", with = 5710 },
    { 8443, 240, 300, text = "Avatar" },
    { 5719, 456, 578, text = "Morphaz" },
    { 5722, 540, 578, text = "Hazzas" },
    { 5709, 670, 580, text = "Eranikus" },
})
addon.SunkenTemplePit = pit

-- A drake against the wall, the hole of the hall behind the group.
local drake = {
    ground = "temple",
    shapes = {
        { "wall", 0.045, 0.5, 14, 170, "gold" },
        { "cone", 0.2, 0.5, 150, 130, "danger", true },
        { "pit", 0.88, 0.5, 120, 120, "dark" },
    },
    tokens = {
        { "tank", 0.13, 0.5 },
        { "melee", 0.42, 0.8 },
        { "healer", 0.55, 0.2 },
        { "ranged", 0.6, 0.72 },
        { "watch", 0.88, 0.46, text = "Buco", color = "danger" },
    },
    boss = 0.34,
}

add("sunkenTemple", {
    about = "Un tempio a tre piani, facile da sbagliare. L'ordine giusto è: sotterraneo se volete Atal'alarion, poi l'anello alto con i sei difensori, infine la fossa dei draghi. Calcolate molto tempo e portate chi toglie maledizioni.",
    order = { 8580, 5714, 5713, 5717, 5712, 5716, 5715, 5711, 5710, 5721, 5720, 8443, 5719, 5722, 5709 },
    parts = {
        {
            "1 · Il sotterraneo (facoltativo)",
            "Dall'ingresso prendi il corridoio di fronte a destra e scendi le scale. Non usare le due scale a chiocciola ai lati.",
            "Fai il giro del corridoio ad anello e libera i sei balconi, ognuno con una statua di serpente.",
            "Clicca le statue nell'ordine dei numeri: sud, nord, sud-ovest, sud-est, nord-ovest, nord-est. Se sbagli prendi una maledizione e si ricomincia.",
            "Atal'alarion appare al centro. Libera il fondo prima dell'ultima statua, o avrà compagnia. Per tornare, la porta a nord del fondo sale all'ingresso.",
            draw = {
                ground = "water",
                height = 250,
                shapes = {
                    { "corridor", 0.5, 0.5, 236, 236, "stone" },
                    { "pit", 0.5, 0.5, 96, 96, "water" },
                },
                tokens = {
                    { 8580, 0.5, 0.5 },
                    { "snake", 0.5, 0.8, number = 1, text = "Sud" },
                    { "snake", 0.5, 0.16, number = 2, text = "Nord" },
                    { "snake", 0.35, 0.68, number = 3, text = "Sud-ovest" },
                    { "snake", 0.65, 0.68, number = 4, text = "Sud-est" },
                    { "snake", 0.35, 0.3, number = 5, text = "Nord-ovest" },
                    { "snake", 0.65, 0.3, number = 6, text = "Nord-est" },
                },
            },
        },
        {
            "2 · L'anello alto: i sei difensori",
            "Torna all'ingresso, prendi il corridoio di fronte a sinistra e sali le scale fino in cima. Gira in senso orario: il disegno mostra l'ordine del giro, non i punti cardinali.",
            "I blocchi di pietra con le maschere indicano le scale verso ogni difensore: Gasher e Zul'Lor sono sul lato interno, gli altri quattro su quello esterno.",
            "Per ognuno: libera il pianerottolo, uccidi il difensore, risali e continua. Non scendere oltre.",
            "Morto il sesto, Jammal'an grida che lo scudo è caduto. Se ne manca uno, la porta resta chiusa.",
            draw = {
                ground = "temple",
                height = 270,
                shapes = {
                    { "corridor", 0.5, 0.48, 190, 190, "stone" },
                    { "kite", 0.5, 0.48, 44, 44, "gold" },
                },
                tokens = {
                    { 5714, 0.5, 0.1, text = "Loro" },
                    { 5713, 0.585, 0.35, text = "Gasher" },
                    { 5717, 0.72, 0.62, text = "Mijan" },
                    { 5712, 0.5, 0.84, text = "Zolo" },
                    { 5716, 0.415, 0.57, text = "Zul'Lor" },
                    { 5715, 0.28, 0.32, text = "Hukku" },
                },
            },
        },
        {
            "3 · La fossa dei draghi",
            "Dal balcone di un difensore salta giù tutti insieme, il tank per primo: i draghi attaccano subito. In alternativa, dall'ingresso prendi il corridoio a sinistra: la scala a chiocciola sale alla fossa.",
            "Non cadere nel buco al centro: porta al sotterraneo e la caduta può uccidere.",
            "Esci a sud-est e gira fino alla sala a est: uccidi Jammal'an e Ogom. Solo allora scendono Dreamscythe e Weaver, al centro.",
            "A ovest c'è la sala di Avatar of Hakkar, facoltativo: si gira da sud-ovest.",
            "In fondo al corridoio a sud Morphaz e Hazzas chiudono la strada, a est, verso lo Shade of Eranikus. Prima di lui uccidi ogni draconico del piano.",
            draw = pit,
        },
    },
    tips = {
        "Servono un tank di riserva (va bene anche un {druido|Druid} in {forma d'orso|Bear Form} o un famiglio) per Eranikus e un modo per bloccare i compagni controllati.",
        "Interrompete i sacerdoti: curano il gruppo e a vita bassa scappano verso altri nemici.",
        "Per Avatar of Hakkar porta l'Egg of Hakkar della missione The God Hakkar, oppure la Yeh'kinya's Scroll.",
    },
    mobs = {
        {
            "Sacerdoti Atal'ai",
            "interrupt",
            "Uccidili per primi. Interrompi le cure e rallentali quando scappano a vita bassa.",
            "Spell_Holy_Heal",
        },
        {
            "Atal'ai Deathwalker",
            "kite",
            "Fa scappare. Alla morte può liberare uno spirito che insegue un giocatore: corri finché svanisce.",
            5782,
        },
        {
            "Spawn of Hakkar",
            "dispel",
            "Serpente alato raro del sotterraneo. Il suo acido ferisce nel tempo: cura chi lo prende.",
            12280,
        },
        {
            "Vermi del sotterraneo",
            "watch",
            "Quelli neutrali si uniscono se combatti vicino a loro. Porta i nemici indietro.",
            "Ability_Creature_Poison_06",
        },
        {
            "Draconici della fossa",
            "tank",
            "Un gruppo alla volta, lontano dal buco. Quelli lasciati vivi arrivano tutti insieme con Eranikus.",
            "INV_Misc_Head_Dragon_01",
        },
    },
    bosses = {
        [8580] = {
            "Un colosso di pietra: colpisce forte, stordisce e lancia in aria. Il tank contro il muro, tutti gli altri alla massima distanza.",
            "wall",
            {
                12887,
                "Sweeping Slam",
                "tank",
                "Lancia in aria chi ha davanti e gli fa perdere minaccia. Con le spalle al muro resti al tuo posto.",
            },
            {
                6524,
                "Ground Tremor",
                "range",
                "Stordisce chi gli sta vicino. Chi cura non deve mai essere a portata.",
            },
            steps = {
                "Scendi nel fondo dal lato del tuo balcone, senza saltare dal centro.",
                "Il tank lo porta subito contro la parete.",
                "Dopo ogni colpo che lancia in aria ferma i danni un momento: il tank deve riprenderlo.",
            },
            mistakes = { "Healer vicino al boss: stordito lui, muore il tank." },
            draw = {
                ground = "water",
                shapes = {
                    { "wall", 0.06, 0.5, 14, 170, "gold" },
                    { "cone", 0.215, 0.5, 130, 130, "danger", true },
                    { "area", 0.33, 0.5, 150, 150, "danger" },
                },
                tokens = {
                    { "tank", 0.14, 0.5 },
                    { "melee", 0.43, 0.62 },
                    { "healer", 0.8, 0.26 },
                    { "ranged", 0.8, 0.7 },
                },
                boss = 0.32,
            },
        },
        [5714] = {
            "Difensore, lato esterno. Combatte con lo scudo: para molto e stordisce, per il resto è semplice.",
            "simple",
            {
                3639,
                "Improved Blocking",
                "kill",
                "Per 6 secondi para quasi tutti i colpi: in quel momento contano di più le magie.",
            },
            { 8242, "Shield Slam", "tank", "Ferisce il tank e lo stordisce per 2 secondi." },
            steps = { "Libera il pianerottolo, poi tiralo da solo.", "Colpitelo soprattutto da lontano." },
        },
        [5713] = {
            "Difensore, lato interno. Solo colpi in mischia, ma con due armi colpisce molto in fretta.",
            "simple",
            {
                15580,
                "Strike",
                "tank",
                "Un colpo più forte ogni 5 secondi circa: tieni alta la vita del tank.",
            },
            steps = {
                "Libera il pianerottolo, poi tiralo da solo.",
                "Stordiscilo più volte: ha poca vita e non resiste.",
            },
        },
        [5717] = {
            "Difensore, lato esterno. È l'healer: senza interruzioni lo scontro non finisce.",
            "interrupt",
            {
                11899,
                "Healing Ward",
                "kill",
                "Un totem che lo cura per 30 secondi. Cambia subito bersaglio e distruggilo.",
            },
            {
                12492,
                "Healing Wave",
                "interrupt",
                "La cura grande: tre secondi di lancio per interromperla.",
            },
            { 8362, "Renew", "dispel", "Lo cura per 20 secondi: toglilo, se puoi." },
            steps = {
                "Uno di voi pensa solo ai totem.",
                "Gli altri interrompono le cure e tengono i colpi più forti per quando non ci sono totem.",
            },
        },
        [5712] = {
            "Difensore, lato esterno. Uno sciamano che riempie la stanza di scheletri con un totem.",
            "adds",
            {
                12506,
                "Atal'ai Skeleton Totem",
                "kill",
                "Evoca scheletri per un minuto finché resta in piedi: è sempre il primo bersaglio.",
                "Spell_Nature_StoneClawTotem",
            },
            {
                12058,
                "Chain Lightning",
                "interrupt",
                "Rimbalza fra chi è vicino. Interrompila e state larghi.",
            },
            steps = {
                "Appena pianta il totem distruggetelo tutti insieme.",
                "Il tank raccoglie gli scheletri, poi tornate sul boss.",
            },
        },
        [5716] = {
            "Difensore, lato interno. Indebolisce chi lo affronta, ma ha poca vita.",
            "simple",
            {
                12530,
                "Frailty",
                "dispel",
                "Riduce le statistiche di chi gli sta vicino per un minuto: toglila dal tank.",
            },
            steps = { "Libera il pianerottolo, poi tiralo da solo e finiscilo in fretta." },
        },
        [5715] = {
            "Difensore, lato esterno. Uno stregone che chiama demoni uno dopo l'altro.",
            "interrupt",
            {
                12471,
                "Shadow Bolt",
                "interrupt",
                "È il suo danno principale: fate a turno a interromperlo.",
            },
            { 9081, "Shadow Bolt Volley", "interrupt", "Colpisce tutti i vicini: interrompila per prima." },
            {
                12790,
                "Hukku's Guardians",
                "tank",
                "Voidwalker, imp e succube. Il tank li prende, voi restate su Hukku: morto lui è finita.",
                "Spell_Shadow_SummonVoidWalker",
            },
            steps = { "Tutti su Hukku dall'inizio, demoni sul tank." },
        },
        [5710] = {
            "Combatte con Ogom. Trasforma un compagno in un berserker nemico: decidete prima chi lo blocca.",
            "control",
            {
                12480,
                "Hex of Jammal'an",
                "control",
                "Un giocatore cresce e vi attacca. Bloccalo o fallo correre a vuoto finché passa: non ucciderlo.",
            },
            {
                12468,
                "Flamestrike",
                "move",
                "Fuoco a terra su un'area ampia. State larghi e uscite subito.",
            },
            { 8376, "Earthgrab Totem", "kill", "Un totem che blocca chi è vicino: distruggilo subito." },
            { 12492, "Healing Wave", "interrupt", "Si cura: tieni sempre un'interruzione pronta." },
            steps = {
                "Libera tutta la sala con i banchi, un gruppo alla volta in un angolo: i nemici fanno scappare.",
                "Tutti su Ogom, che ha meno vita. Il tank tiene Jammal'an.",
                "Morto Ogom passate su Jammal'an, larghi, con un controllo sempre pronto.",
            },
            mistakes = {
                "Iniziare con altri troll vivi nella sala: chi è controllato li tira tutti.",
                "Stare vicini: il fuoco colpisce due o tre di voi insieme.",
            },
            draw = {
                ground = "temple",
                shapes = {
                    { "puddle", 0.62, 0.74, 96, 72, "fire" },
                    { "ring", 0.89, 0.5, 84, 84, "danger" },
                },
                tokens = {
                    { "tank", 0.14, 0.4 },
                    { 5711, 0.44, 0.24, text = "Ogom" },
                    { "melee", 0.6, 0.24 },
                    { "healer", 0.7, 0.4 },
                    { "ranged", 0.45, 0.76 },
                    { "flame", 0.62, 0.72, text = "", color = "fire" },
                    { "kill", 0.89, 0.46, "control", text = "Controllato", color = "danger" },
                },
                boss = 0.28,
            },
        },
        [5711] = {
            "L'aiutante di Jammal'an. Ha meno vita di lui e muore per primo.",
            "interrupt",
            { 12471, "Shadow Bolt", "interrupt", "Interrompi i dardi: colpiscono forte un giocatore." },
            { 11639, "Shadow Word: Pain", "dispel", "Danno nel tempo: dissolvilo presto." },
            { 12493, "Curse of Weakness", "dispel", "Riduce i danni: togli la maledizione dal tank." },
            steps = {
                "Tutti su di lui dal primo secondo, mentre il tank tiene Jammal'an.",
                "Se un compagno viene controllato, uno di voi lo blocca e gli altri restano su Ogom.",
            },
        },
        [5721] = {
            "Vola al centro della sala e scende dopo la morte di Jammal'an. Tirala da sola: Weaver segue lo stesso giro.",
            "sides",
            {
                12884,
                "Acid Breath",
                "face",
                "Soffio che può colpire tutto il gruppo: davanti c'è solo il tank.",
            },
            {
                12882,
                "Wing Flap",
                "tank",
                "Spinge via chi ha davanti. Con le spalle al muro non finisci nel buco.",
            },
            steps = {
                "Aspetta che Weaver sia lontano e tirala con un colpo da distanza.",
                "Il tank si mette contro la parete e la gira di spalle al gruppo.",
                "Attaccate dal fianco, sempre lontani dal buco.",
            },
            mistakes = { "Combattere al centro: una spinta e cadi nel sotterraneo." },
            draw = drake,
        },
        [5720] = {
            "Stesse abilità di Dreamscythe. Preparate la parete prima di tirarlo.",
            "sides",
            {
                12884,
                "Acid Breath",
                "face",
                "Soffio che può colpire tutto il gruppo: davanti c'è solo il tank.",
            },
            {
                12882,
                "Wing Flap",
                "tank",
                "Spinge via chi ha davanti. Con le spalle al muro non finisci nel buco.",
            },
            steps = {
                "Recupera mana e vita dopo Dreamscythe.",
                "Stesso posto: tank contro la parete, gli altri sul fianco.",
            },
            mistakes = { "Combattere al centro: una spinta e cadi nel sotterraneo." },
            draw = drake,
        },
        [5719] = {
            "Arriva sempre insieme a Hazzas: preparatevi a due draghi nel corridoio a sud.",
            "sides",
            {
                12884,
                "Acid Breath",
                "face",
                "Due soffi nella stessa direzione: nessuno davanti oltre al tank.",
            },
            { 12882, "Wing Flap", "tank", "Due spinte: senza parete il tank finisce su altri draconici." },
            steps = {
                "Svuota il corridoio, poi tirali indietro verso una parete libera.",
                "Il tank li tiene entrambi con il muso contro il muro.",
                "Uccidete Morphaz, poi Hazzas. L'healer si aspetti più danni del solito.",
            },
            mistakes = { "Dividere i danni fra i due: subite due soffi per tutto lo scontro." },
            draw = {
                ground = "temple",
                shapes = {
                    { "wall", 0.06, 0.5, 14, 170, "gold" },
                    { "cone", 0.23, 0.28, 140, 90, "danger", true },
                    { "cone", 0.23, 0.72, 140, 90, "danger", true },
                },
                tokens = {
                    { "tank", 0.13, 0.5 },
                    { 5719, 0.38, 0.27, text = "Per primo" },
                    { 5722, 0.38, 0.7, text = "Dopo" },
                    { "melee", 0.52, 0.34 },
                    { "healer", 0.78, 0.28 },
                    { "ranged", 0.78, 0.7 },
                },
            },
        },
        [5722] = {
            "Arriva sempre insieme a Morphaz e muore per secondo.",
            "sides",
            {
                12884,
                "Acid Breath",
                "face",
                "Due soffi nella stessa direzione: nessuno davanti oltre al tank.",
            },
            { 12882, "Wing Flap", "tank", "Due spinte: senza parete il tank finisce su altri draconici." },
            steps = { "Tenetelo girato contro il muro finché Morphaz non è morto, poi tutti su di lui." },
            draw = {
                ground = "temple",
                shapes = {
                    { "wall", 0.06, 0.5, 14, 170, "gold" },
                    { "cone", 0.23, 0.28, 140, 90, "danger", true },
                    { "cone", 0.23, 0.72, 140, 90, "danger", true },
                },
                tokens = {
                    { "tank", 0.13, 0.5 },
                    { 5719, 0.38, 0.27, text = "Per primo" },
                    { 5722, 0.38, 0.7, text = "Dopo" },
                    { "melee", 0.52, 0.34 },
                    { "healer", 0.78, 0.28 },
                    { "ranged", 0.78, 0.7 },
                },
            },
        },
        [5709] = {
            "Boss finale. Addormenta il giocatore con più minaccia: qualcuno deve essere pronto a prendere il drago al suo posto.",
            "sides",
            {
                12890,
                "Deep Slumber",
                "tank",
                "Addormenta chi ha più minaccia, per 8-15 secondi. Il secondo in minaccia prende il drago. Un Grounding Totem lo assorbe.",
            },
            {
                12891,
                "Acid Breath",
                "face",
                "Soffio davanti a lui: di spalle al gruppo per tutto lo scontro.",
            },
            {
                11876,
                "War Stomp",
                "range",
                "Stordisce chi è vicino, tank compreso. Curate prima, non dopo.",
            },
            { 3391, "Thrash", "heal", "Colpi multipli sul tank: tenetelo sempre a vita alta." },
            steps = {
                "Uccidi ogni draconico del piano: quelli vivi arrivano tutti insieme.",
                "Il tank lo gira verso la parete, su un lato della sala. Mischia sul fianco, distanza lontana da muso e coda.",
                "Un {druido|Druid} in {forma d'orso|Bear Form}, un {guerriero|Warrior} o un famiglio resta secondo in minaccia.",
                "Quando il tank dorme, la riserva prende il drago e gli altri rallentano i danni.",
            },
            mistakes = {
                "Tirarlo con draconici ancora vivi: è la causa più comune di sconfitta.",
                "Nessuna riserva: quando il tank dorme, il drago va sull'healer.",
            },
            draw = {
                ground = "temple",
                shapes = {
                    { "wall", 0.05, 0.5, 14, 170, "gold" },
                    { "cone", 0.23, 0.5, 170, 140, "danger", true },
                    { "ring", 0.4, 0.5, 170, 170, "danger" },
                },
                tokens = {
                    { "tank", 0.14, 0.5, "sleep" },
                    { "tank", 0.3, 0.8, text = "Riserva" },
                    { "melee", 0.55, 0.13 },
                    { "healer", 0.76, 0.26 },
                    { "ranged", 0.76, 0.7 },
                },
                boss = 0.4,
            },
            healer = "Tieni il tank a vita alta prima di ogni War Stomp e passa subito sulla riserva.",
        },
        [8443] = {
            "Un rito in due tempi: prima si spengono quattro fiamme sotto ondate di nemici, poi arriva l'Avatar.",
            "adds",
            phases = {
                {
                    "Prima parte · Le quattro fiamme",
                    "Libera la sala, poi usa l'uovo o la pergamena al centro. Decidete prima chi raccoglie il sangue e chi corre alle fiamme.",
                    {
                        0,
                        "Hakkari Bloodkeeper",
                        "kill",
                        "Il primo bersaglio di ogni ondata: lascia l'Hakkari Blood, che spegne una fiamma.",
                        "INV_Misc_Head_Troll_01",
                    },
                    {
                        0,
                        "Eternal Flame",
                        "move",
                        "Usa il sangue su una fiamma diversa ogni volta. Prima dell'ultima mettetevi contro il muro.",
                        "Spell_Fire_Fire",
                    },
                    {
                        0,
                        "Draconici che canalizzano",
                        "interrupt",
                        "Non lasciarli finire: cambia bersaglio appena arrivano.",
                        "INV_Misc_Head_Dragon_01",
                    },
                    draw = {
                        ground = "temple",
                        height = 210,
                        shapes = {
                            { "wall", 0.5, 0.48, 400, 170, "path" },
                            { "area", 0.5, 0.48, 70, 70, "gold" },
                            { "arrow", 0.3, 0.3, 34, 34, "safe", true },
                        },
                        tokens = {
                            { "flame", 0.17, 0.17, text = "Fiamma 1", color = "fire" },
                            { "flame", 0.83, 0.17, text = "Fiamma 2", color = "fire" },
                            { "flame", 0.17, 0.72, text = "Fiamma 3", color = "fire" },
                            { "flame", 0.83, 0.72, text = "Fiamma 4", color = "fire" },
                            { "egg", 0.5, 0.46, text = "Uovo" },
                            { "tank", 0.62, 0.22 },
                            { "kill", 0.72, 0.4, text = "Bloodkeeper", color = "danger" },
                            { "blood", 0.38, 0.32, text = "Sangue", color = "danger" },
                            { "healer", 0.41, 0.72 },
                            { "ranged", 0.58, 0.72 },
                        },
                    },
                },
                {
                    "Seconda parte · L'Avatar",
                    "Spenta l'ultima fiamma smettono di arrivare nemici. Contro il muro uscite dal combattimento: bevete e curatevi prima di attaccarlo.",
                    {
                        12888,
                        "Cause Insanity",
                        "control",
                        "Un compagno vi attacca per pochi secondi: stordiscilo o fallo scappare.",
                    },
                    {
                        12889,
                        "Curse of Tongues",
                        "dispel",
                        "Rallenta i lanci: toglila per prima cosa dall'healer.",
                    },
                    { 10892, "Shadow Word: Pain", "dispel", "Danno nel tempo: dissolvilo." },
                    draw = {
                        ground = "temple",
                        shapes = { { "ring", 0.62, 0.5, 80, 80, "danger" } },
                        tokens = {
                            { "tank", 0.24, 0.5 },
                            { "melee", 0.62, 0.45, "control", text = "Controllato" },
                            { "healer", 0.82, 0.26 },
                            { "ranged", 0.82, 0.7 },
                        },
                        boss = 0.38,
                    },
                },
            },
            mistakes = {
                "Usare il sangue due volte sulla stessa fiamma.",
                "Attaccare l'Avatar subito, senza mana.",
            },
        },
    },
})
