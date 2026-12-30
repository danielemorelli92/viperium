local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Blackmaw Hold. Format in GuideSunkenTemple.lua.
-- The maps are painted by scripts/generate_dungeon_maps.py, with the same parts of the
-- floors and places in the texture. Their frames and proportions are those of the drawn maps
-- of the dungeon that players use (REFERENCES.md): the client has none of its own. The north is
-- at the top on every floor, as on the minimap: inside the hold those maps are turned. WalkBlackmawHold.lua uses the same maps.
local painted = addon.DungeonPlans.painted

local maps = {
    -- The dungeon cut open, from the side: what lies over what. In its own pixels.
    whole = painted({ 0, 0, 530, 480 }, { "blackmaw", 412, 713, 335, 303 }, {
        { "door", 44, 98, text = "Entrata" },
        { 247206, 131, 44, text = "1" },
        { 247195, 172, 188, text = "2" },
        { 247198, 332, 150, text = "3" },
        { 247231, 486, 190, text = "4" },
        { 247209, 262, 262, text = "5" },
        { 247207, 432, 344, text = "6" },
        { 247234, 300, 428, text = "7" },
    }),
    -- The open valley in front of the hold: the peak is the highest ground, the thicket
    -- the lowest, under the bridge.
    outside = painted({ 132, 60, 740, 560 }, { "blackmaw", 0, 0, 472, 357 }, {
        { "door", 196, 448, text = "Entrata" },
        { 247206, 418, 462, text = "1 · Impaan" },
        { "door", 488, 206, text = "Grotta" },
        { "door", 712, 200, text = "Dalla grotta" },
        { 247198, 660, 440, text = "3 · Bonesnout" },
        { 269104, 782, 545, text = "Raro" },
        { "door", 790, 322, text = "Forte" },
    }),
    grotto = painted({ 150, 84, 740, 508 }, { "blackmaw", 474, 0, 480, 330 }, {
        { "door", 580, 518, text = "Entrata" },
        { 247195, 266, 286, text = "2 · Withermaw" },
        { "door", 812, 436, text = "Boschetto" },
    }),
    -- From the bridge to the hut of the bound spirit.
    hold = painted({ -26, 66, 650, 640 }, { "blackmaw", 0, 359, 341, 336 }, {
        { "door", 30, 312, text = "Ponte" },
        { "watch", 120, 336, text = "Salto", task = "jump" },
        { 247231, 478, 588, text = "4 · Unbound Spirit" },
        { "stairs", 468, 318, text = "Giù: Bloodmane", task = "north" },
    }),
    -- From the passage under the first floor to Bloodmane and down.
    elders = painted({ -40, 316, 640, 570 }, { "blackmaw", 343, 359, 339, 302 }, {
        { "stairs", 412, 746, text = "Arrivo" },
        { 247209, 424, 448, text = "5 · Bloodmane" },
        { "stairs", 72, 566, text = "Giù: Behemoth", task = "descent" },
    }),
    -- Down to the Behemoth and the hole behind him.
    burrow = painted({ 50, 286, 490, 470 }, { "blackmaw", 684, 359, 338, 324 }, {
        { "stairs", 160, 344, text = "Arrivo" },
        { 269111, 368, 508, text = "Raro" },
        { 247207, 438, 566, text = "6 · Behemoth" },
        { "door", 450, 656, text = "Buco", task = "hole" },
    }),
    -- Under the hole: the pool and the last boss.
    depths = painted({ 205, 95, 480, 450 }, { "blackmaw", 0, 713, 328, 307 }, {
        { "watch", 557, 415, text = "Caduta" },
        { 247234, 378, 248, text = "7 · Varrox" },
        { "door", 283, 163, text = "Barrow Deeps" },
    }),
}

-- WalkBlackmawHold.lua takes them from here.
addon.BlackmawHoldMaps = maps

add("blackmawHold", {
    about = "Una valle all'aperto e poi un forte di furbolg sotto terra, 55-60. Fuori i boss sono tre, dentro quattro. Il ponte sospeso porta dentro: chi lo prende subito salta Impaan, Withermaw e Bonesnout.",
    order = {
        247206,
        247412,
        247195,
        250034,
        247198,
        269104,
        247231,
        247209,
        269111,
        247207,
        247234,
        269151,
    },
    parts = {
        {
            "Com'è fatto",
            "Fuori tre boss: Impaan in cima al Defiled Peak, Withermaw nella grotta, Bonesnout sotto il ponte.",
            "Il ponte sospeso entra nel forte. Da lì si scende sempre: Unbound Spirit, Bloodmane, Behemoth, Varrox.",
            "La linea verde è il salto dalla sporgenza: porta al Behemoth e lascia indietro Unbound Spirit e Bloodmane.",
            draw = maps.whole,
        },
        {
            "1 · La valle",
            "Dall'entrata segui la strada verso est. Qui fuori si può andare a cavallo.",
            "Il sentiero a spirale a sud sale sul Defiled Peak, da Impaan. Morto lui può apparire Mopes, raro.",
            "Torna giù. La grotta di Withermaw è a nord, a est del lago.",
            "La grotta esce nel boschetto di Bonesnout, sotto il ponte. Il raro Moontouched Wanderer sta più a sud.",
            "Per il forte risali la rampa sul lato ovest del boschetto e passa il ponte sospeso.",
            draw = maps.outside,
        },
        {
            "2 · La Festering Grotto",
            "Vai fino al gradino e salta giù: sono pochi metri, ma non si risale.",
            "Withermaw gira in fondo, vicino alla pozza. Libera attorno prima di iniziare: fa scappare tutti.",
            "Poi prendi il giro a nord ed esci a est, nel boschetto.",
            "Nella grotta può esserci la rara Tunnelweb Matriarch, invisibile.",
            draw = maps.grotto,
        },
        {
            "3 · Il forte",
            "Passato il ponte, di fronte c'è una sporgenza. Con una caduta lenta si salta fino al Behemoth, ma si perdono due boss.",
            "Per farli tutti vai a sinistra, segui il corridoio e passa il ponte fatto con un tronco.",
            "Al bivio a destra c'è Unbound Spirit: si inizia parlando con Elder Bramblesnap.",
            "Torna al bivio e vai a destra: la strada a est porta giù da Bloodmane.",
            draw = maps.hold,
        },
        {
            "4 · Bloodmane",
            "Arrivi da sud. Segui l'arco attorno alla pozza, con il muro sempre a destra, fino alla sala verde.",
            "Il Totem of Ursol è nella sala, dal lato opposto al boss.",
            "Esci dalla sala a ovest. Lungo la strada il Flesh-Eating Lasher scambia la Fel-Tainted Flesh con dei semi.",
            "Oltre la seconda pozza, in fondo, si scende al piano del Behemoth.",
            draw = maps.elders,
        },
        {
            "5 · Il Behemoth",
            "Segui la strada: dopo la curva la sala rossa è a destra. Lì davanti può esserci il raro Gortek.",
            "Il Totem of Ursoc è poco prima della sala del Behemoth, con un gruppo di guardia.",
            "Dietro il Behemoth c'è un buco che brilla: si cade nella pozza di Varrox, l'ultimo boss.",
            draw = maps.burrow,
        },
        {
            "6 · Varrox",
            "Si esce dalla pozza e lui è davanti, nel cerchio viola.",
            "Per tornare su salta nella corrente della pozza. Dietro Varrox c'è un ingresso di The Barrow Deeps.",
            draw = maps.depths,
        },
    },
    tips = {
        "Servono cure per malattie, veleni e magie, e un modo per fermare la paura.",
        "Fear Ward e Tremor Totem valgono molto: fanno scappare Withermaw, Varrox e vari nemici comuni.",
        "La Feathered Charm Necklace, che inizia A Lost Memento, cade da satiri e imp. La prende uno solo: accordatevi.",
    },
    mobs = {
        {
            "Legashi Plaguebringer",
            "kill",
            "Evoca sciami di ratti e non si può interrompere: stordiscilo o uccidilo in fretta.",
            "Spell_Shadow_AbominationExplosion",
        },
        {
            "Blackmaw Champion",
            "kill",
            "Il suo urlo fa scappare tutti: è il primo bersaglio, lontano dagli altri gruppi.",
            1324618,
        },
        { "Blackmaw Berserker", "control", "Quando si infuria, stordiscilo.", 8269 },
        { "Blackmaw Headhunter", "dispel", "Frecce avvelenate: togli il veleno.", 1323656 },
        {
            "Bloated Grizzly",
            "move",
            "Esplode quando muore e lascia una malattia: allontanati subito.",
            1302497,
        },
        {
            "Legashi Summoner",
            "interrupt",
            "Fa scappare ed evoca imp che esplodono: non ucciderli tutti insieme.",
            1323802,
        },
    },
    bosses = {
        [247206] = {
            "Finché ha i suoi imp non subisce quasi danni: uccidi prima loro.",
            "adds",
            { 1243312, "Imps!!", "kill", "Riduce del 99% i danni sul boss: colpisci gli imp ad area." },
            {
                0,
                "Shadow Bolt",
                "interrupt",
                "Danni d'ombra sul tank: interrompi quando puoi.",
                "Spell_Shadow_ShadowBolt",
            },
            steps = {
                "Liberate la cima prima di iniziare.",
                "Quando chiama i tre imp, tutti su di loro.",
                "Tenete le abilità forti per quando gli imp sono morti.",
            },
            tank = "Tieni il boss fermo e raccogli i tre imp quando li chiama.",
            healer = "Il danno arriva dagli imp. Tieni pronti Fear Ward o Tremor Totem: può far scappare.",
            damage = "Imp ad area appena arrivano, poi il boss. Tieni le abilità forti per dopo.",
            mistakes = { "Colpire il boss con gli imp vivi: sono danni sprecati." },
        },
        [247198] = {
            "È protetto da quattro Legashi Ritualist: abbatteteli per togliere lo scudo.",
            "range",
            {
                1277406,
                "Profane Bulwark",
                "kill",
                "Ogni Ritualist vivo toglie un quarto dei danni sul boss.",
            },
            { 1277364, "Desecration", "move", "Terreno corrotto: esci." },
            {
                5568,
                "Trample",
                "range",
                "Ferisce chi è vicino e può stordire: guaritore e tiratori lontani.",
            },
            steps = {
                "Aspettate che la ronda lo allontani e uccidete i quattro Ritualist, uno alla volta.",
                "Poi il tank prende il boss. Guaritore e tiratori restano lontani.",
                "Quando sta per stordire, chi può si allontana.",
            },
            tank = "Non ingaggiarlo finché i quattro Ritualist sono vivi.",
            healer = "Resta lontano: il suo calpestio stordisce chi è vicino.",
            damage = "Prima i quattro Ritualist, uno alla volta. Poi il boss, a distanza se puoi.",
            mistakes = { "Tirarlo con i quattro Ritualist vivi: non subisce nessun danno." },
        },
        [247195] = {
            "Le larve escono di continuo: puliscile ad area.",
            "adds",
            { 1302780, "Writhing Mass", "kill", "Genera larve attorno a voi." },
            { 1242884, "Roar", "watch", "Fa scappare a lungo: Tremor Totem o Fear Ward." },
            { 1242907, "Maul", "tank", "Colpo pesante sul tank." },
            steps = {
                "Liberate bene attorno: chi scappa può tirare altri gruppi.",
                "Il tank raccoglie le larve, gli altri le uccidono ad area appena escono.",
                "Dopo l'urlo, liberate per primo il guaritore.",
            },
            tank = "Raccogli le larve e tieni una difesa per Maul.",
            healer = "Togli le malattie. Fear Ward su di te o sul tank prima dell'urlo.",
            damage = "Larve ad area appena escono, poi il boss.",
            mistakes = { "Ignorare le larve: finiscono tutte sul guaritore." },
        },
        [247209] = {
            "State larghi e interrompi i fulmini. I lupi restano anche dopo la sua morte.",
            "interrupt",
            { 1245324, "Chain Lightning", "interrupt", "Rimbalza fra chi è vicino." },
            { 1245338, "Feral Spirit", "tank", "Due lupi: il tank li prende e li tiene fino alla fine." },
            steps = {
                "Uccidete prima i Blackmaw Devotee nella sala.",
                "Il tank tiene boss e lupi, gli altri restano distanti fra loro.",
                "Prima lo sciamano, poi i lupi.",
            },
            tank = "Prendi subito i due lupi: colpiscono forte e restano fino alla fine.",
            healer = "Stai largo dagli altri. Il danno maggiore è sul tank, con i due lupi addosso.",
            damage = "Interrompi Chain Lightning a turno. Prima lui, poi i lupi.",
            mistakes = { "Rilassarsi alla sua morte: i lupi continuano ad attaccare." },
        },
        [247207] = {
            "Uccidi prima Clawbert. Poi il Behemoth gira su sé stesso: portatelo in giro.",
            "kite",
            {
                1244981,
                "Lightning Bolt",
                "interrupt",
                "Interrompi i fulmini e il ruggito del Behemoth, che stordisce.",
            },
            { 1245095, "Best Served Cold", "move", "Il Behemoth insegue girando: scappa." },
            steps = {
                "Il tank li tiene entrambi. Tutti i danni su Clawbert.",
                "Morto Clawbert, il Behemoth lo mangia, si cura e diventa più forte.",
                "Quando gira, il tank lo porta in giro e chi è in mischia si stacca.",
            },
            tank = "Tienili entrambi. Quando il Behemoth gira su sé stesso, portalo in giro.",
            healer = "Cura al massimo quando muore Clawbert: poi il Behemoth stordisce e gira.",
            damage = "Prima Clawbert, poi il Behemoth. Interrompi i ruggiti e staccati quando gira.",
            mistakes = { "Dividere i danni fra i due: la vita persa dal Behemoth torna." },
        },
        [247231] = {
            "Parla con Elder Bramblesnap per iniziare, poi distruggi i tre totem.",
            "adds",
            {
                0,
                "Profane Totem",
                "kill",
                "Bramblesnap li rende vulnerabili uno alla volta: colpiteli subito.",
                "Spell_Nature_StoneClawTotem",
            },
            { 1248131, "Fireball", "interrupt", "Interrompi le palle di fuoco." },
            { 1248008, "Fire Nova", "range", "Brucia chi è vicino." },
            steps = {
                "Bevete, poi parlate con Elder Bramblesnap.",
                "Il tank raccoglie ragni, lupi e orsi e li tiene lontani dal guaritore.",
                "Appena un totem si può colpire, tutti su quello. Poi di nuovo le bestie.",
                "Caduti i tre totem, tutti sullo spirito: è la parte facile.",
            },
            tank = "Raccogli ragni, lupi e orsi. Sposta il gruppo di nemici da Fire Nova.",
            healer = "Il momento duro sono le bestie, non lo spirito: risparmia mana per i totem.",
            damage = "Colpisci il totem su cui lavora Bramblesnap, poi le bestie. Interrompi Fireball.",
            mistakes = { "Lasciare che le bestie si accumulino: travolgono il tank." },
        },
        [247234] = {
            "Interrompi paura e dardi. Chi viene attirato dal boss esplode: lontani da lui.",
            "move",
            {
                1246456,
                "Crimson Wrest",
                "move",
                "Un compagno cammina verso il boss ed esplode. Resta una pozza: esci.",
            },
            { 1246362, "Nightmare Detonation", "move", "Le sfere rosse a terra esplodono: allontanati." },
            { 1247087, "Fear", "interrupt", "Fa scappare, anche dentro le pozze." },
            { 9081, "Shadow Bolt Volley", "interrupt", "Danno a tutto il gruppo." },
            steps = {
                "Il tank lo tiene verso il bordo della sala.",
                "Quando un compagno va verso il boss, tutti gli altri si allontanano da lui.",
                "Dopo l'esplosione il tank sposta il boss lontano dalla pozza.",
                "Dividetevi le interruzioni: prima la paura, poi i dardi.",
            },
            tank = "Tienilo vicino al bordo e spostalo a ogni pozza.",
            healer = "Tieni tutti a vita alta: chi viene attirato prende un colpo forte.",
            damage = "Lontano da chi viene attirato. Interrompi Fear e Shadow Bolt Volley.",
            mistakes = {
                "Restare vicino al compagno che cammina: l'esplosione colpisce tutti.",
                "Combattere al centro: dopo due pozze non c'è più spazio.",
            },
            draw = {
                ground = "cave",
                height = 230,
                shapes = {
                    { "area", 0.4, 0.46, 250, 190, "stone" },
                    { "ring", 0.4, 0.44, 150, 130, "danger" },
                    { "puddle", 0.52, 0.72, 90, 60, "danger" },
                    { "arrow", 0.68, 0.3, 40, 40, "safe" },
                },
                tokens = {
                    { "tank", 0.26, 0.42 },
                    { "melee", 0.8, 0.26 },
                    { "healer", 0.9, 0.5 },
                    { "ranged", 0.8, 0.74 },
                    { "watch", 0.53, 0.3, text = "Attirato", color = "danger" },
                },
                boss = 0.4,
                bossY = 0.42,
            },
        },
        [269104] = {
            "Raro, a sud di Bonesnout. Colpisce più forte nel finale.",
            "simple",
            { 15798, "Moonfire", "dispel", "Danno nel tempo." },
            { 8599, "Enrage", "tank", "Tieni una difesa o uno stordimento per la fine." },
        },
        [269111] = {
            "Raro, vicino alla rampa prima del Behemoth. Uno sciamano: interrompi i fulmini.",
            "interrupt",
            { 9532, "Lightning Bolt", "interrupt", "Il suo danno principale." },
            { 13281, "Earth Shock", "range", "Interrompe chi lancia: guaritore lontano." },
        },
        [250034] = {
            "Rara, nella Festering Grotto. Attacca di sorpresa da invisibile.",
            "simple",
            { 744, "Poison", "dispel", "Togli il veleno." },
            { 745, "Web", "watch", "Blocca un giocatore." },
        },
        [247412] = {
            "Raro, può apparire vicino a Impaan dopo la sua morte. Interrompi i dardi d'ombra.",
            "interrupt",
            { 9613, "Shadow Bolt", "interrupt", "Il suo unico danno importante." },
        },
        [269151] = { "Rara. Le guide non le attribuiscono abilità particolari.", "simple" },
    },
})
