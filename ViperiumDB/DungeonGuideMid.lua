local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Strategy guide, dungeons from level 26 to 55. Format in DungeonGuideLow.lua.

add("excavationWetlands", {
    route = {
        "Scendi nella palude: Saltspine è vicino al lago.",
        "Attraversa la palude fino al bosco dei raptor, dove caccia Shadetooth.",
        "Supera lo scavo degli orchi Dragonmaw. Highland Horror è a nord ed è facoltativo.",
        "A sud, usa l'Archival Panel accanto alla colonna per svegliare il Relic Guardian.",
    },
    tips = {
        "Le malattie sono il pericolo costante: porta chi sa curarle.",
        "Molti nemici chiamano aiuto: tira gruppi piccoli.",
    },
    mobs = {
        {
            "Thicket Stalker",
            "watch",
            "Raptor nascosti nell'erba alta: avanza piano e libera i cespugli.",
            "Ability_Hunter_Pet_Raptor",
        },
        { "Dragonmaw Warder", "tank", "Blocca con la rete e riduce le cure sul tank.", 12294 },
        { "Dragonmaw Saboteur", "move", "Lancia bombe ad area: spostati.", "INV_Misc_Bomb_05" },
        { "Highland Spider", "dispel", "Il suo veleno si accumula: toglilo presto.", 1316489 },
    },
    bosses = {
        [260322] = {
            "Tiralo su un punto asciutto e già libero.",
            "range",
            {
                1316382,
                "Dust Storm",
                "range",
                "Fa mancare i colpi a chi è vicino: healer e distanza lontani.",
            },
            { 3604, "Tendon Rip", "watch", "Rallenta il tank." },
        },
        [260325] = {
            "Il più difficile. Uccidi i due Thicket Hunter e conserva gli stordimenti per il finale.",
            "adds",
            { 17230, "Infected Wound", "dispel", "Il tank riceve meno cure: togli la malattia." },
            { 14100, "Terrifying Roar", "watch", "Combatti al margine del bosco, a zona libera." },
            { 1284435, "Enrage", "interrupt", "Stordiscilo più volte mentre è infuriato." },
        },
        [260326] = {
            "Boss finale. Spinge e stordisce il tank di continuo.",
            "wall",
            {
                8078,
                "Thunderclap",
                "range",
                "Rallenta chi è vicino: resta fuori se non devi colpirlo da vicino.",
            },
            { 10101, "Knock Away", "tank", "Stai lontano dai bordi, con le spalle a una parete." },
        },
        [260808] = {
            "Facoltativo. Tiralo senza gli slime vicini.",
            "interrupt",
            { 7948, "Wild Regeneration", "interrupt", "Si cura: interrompilo." },
            { 339, "Entangling Roots", "dispel", "Radici su tutto il gruppo, durano a lungo." },
        },
    },
})

add("cityOfDalaran", {
    route = {
        "Parti dalle fogne, lato sud, e raggiungi il centro: Atrexis.",
        "Nella stanza più a nord puoi evocare Lyn con il Tome of Dalaran.",
        "Esci e sali le scale: Arcane Anomaly. Torna nelle fogne per Mana Devourer.",
        "In piazza parla con i maghi per abbassare la barriera di Fel Ancient.",
        "Segui la strada a nord: Unstable Sentinel, poi Arcanic Enigma a est del pozzo.",
        "Sali sulla torre: un portale porta allo Shade of the Archmage.",
    },
    tips = {
        "Quasi tutti i nemici ignorano i danni arcani e resistono ai sanguinamenti.",
        "Nell'ultima sala non uscire mai: il boss si azzera e può non tornare.",
    },
    mobs = {
        { "Mana Phantom", "interrupt", "Brucia il mana: interrompilo e uccidilo per primo.", 20817 },
        {
            "Saturated Remnant",
            "stack",
            "Morendo lascia un campo che ridà mana: restaci dentro.",
            "Spell_Nature_ManaRegenTotem",
        },
        { "Angry Tome", "kill", "Eliminali prima di tirare Unstable Sentinel.", "INV_Misc_Book_09" },
    },
    bosses = {
        [247126] = {
            "Facile. Uccidi gli scheletri e lascia al tank il tempo di prenderli.",
            "adds",
            { 1303266, "Raise Dead", "kill", "Evoca scheletri: colpiscili insieme al boss." },
            { 6713, "Disarm", "tank", "Il tank perde l'arma: uno scudo aiuta." },
        },
        [245999] = {
            "Un raggio ruota attorno al boss: giragli intorno senza farti toccare.",
            "move",
            { 1241501, "Focal Blast", "move", "Uccide chi resta fermo. Guarda da che parte gira." },
            { 15230, "Arcane Bolt", "heal", "Danno su un giocatore." },
            {
                0,
                "Nemici ai bordi",
                "watch",
                "Resta sulla piattaforma, o ne tiri altri.",
                "INV_Misc_GroupNeedMore",
            },
        },
        [246003] = {
            "Lascia pozze velenose a terra: spostati di continuo.",
            "move",
            { 1240706, "Fel Timbers", "move", "Pozze verdi: esci subito." },
            { 22994, "Entangle", "dispel", "Blocca due giocatori: liberali se sono in una pozza." },
        },
        [246017] = {
            "Quando si carica, chi è vicino scappa.",
            "range",
            { 1241329, "Malfunction", "move", "Esplode entro 25 metri: allontanati mentre lancia." },
        },
        [246008] = {
            "Prosciuga il mana di tutti: è una corsa contro il tempo.",
            "simple",
            { 1240750, "Debilitate", "heal", "Danno e 200 mana in meno a tutti." },
            { 1240738, "Drain Vitality", "heal", "Danno nel tempo sul tank." },
            {
                0,
                "Nemici vicini",
                "tank",
                "Libera la zona: altrimenti si uniscono allo scontro.",
                "INV_Misc_GroupNeedMore",
            },
        },
        [246016] = {
            "Uccidi i due Mana Phantom, poi il boss.",
            "adds",
            { 1240869, "Manamorph", "dispel", "Trasforma un compagno per 8 secondi: liberalo." },
            { 1224125, "Silence", "range", "Zittisce vicino al boss: healer lontano." },
            { 1304455, "Manaling", "kill", "Piccoli nemici: colpiscili insieme al boss." },
        },
        [247032] = {
            "Boss segreto, evocato con il Tome of Dalaran. State molto lontani.",
            "range",
            { 17228, "Shadow Bolt Volley", "range", "Danno forte a tutti. Oltre 30 metri pare non arrivi." },
            { 1304473, "Curse of Thorns", "dispel", "Chi attacca si ferisce: toglila ai corpo a corpo." },
            { 1303266, "Raise Dead", "kill", "Due scheletri da abbattere." },
        },
        [246020] = {
            "Boss finale. State larghi e lontani, poi colpite forte quando finisce il mana.",
            "spread",
            { 28450, "Arcane Explosion", "range", "Colpisce entro 20 metri: distanza massima." },
            { 1241515, "Bounding Mana", "spread", "Rimbalza su un giocatore e chi ha vicino." },
            { 1303598, "Mass Polymorph", "watch", "Trasforma il gruppo quando finisce il mana." },
            { 1303599, "Evocation", "watch", "Recupera il mana: è il momento di usare tutto." },
        },
    },
})

add("gnomeregan", {
    route = {
        "L'Orda arriva con il teletrasporto, vicino all'ascensore.",
        "Hall of Gears: Viscous Fallout, fra i nemici irradiati.",
        "Nella grotta parla con Emi Shortfuse per l'evento di Grubbis.",
        "Launch Bay: Electrocutioner 6000. Engineering Labs: Crowd Pummeler.",
        "Nell'ultimo corridoio resta sempre sul lato sinistro, fino a Thermaplugg.",
    },
    tips = {
        "Nel corridoio finale basta un passo di troppo per attirare tutta la sala: tieni a freno i famigli.",
        "La porta sul retro si apre con la Workshop Key o con un ladro.",
    },
    mobs = {
        {
            "Mobile Alert System",
            "kill",
            "Se l'allarme suona a lungo chiama rinforzi: distruggilo subito.",
            "INV_Misc_Bell_01",
        },
        { "Dark Iron Agent", "move", "Piazza mine: allontanati o distruggile.", 11802 },
        { "Arcane Nullifier X-21", "watch", "Riflette la magia: i maghi si fermano.", 10831 },
        { "Irradiated Pillager", "dispel", "Le sue scariche possono lasciare una malattia.", 9771 },
        { "Holdout Medic", "kill", "Cura gli altri: uccidilo per primo.", "INV_Misc_Bandage_12" },
    },
    bosses = {
        [7361] = {
            "Evento a ondate: difendi Emi finché non fa saltare le due grotte.",
            "adds",
            {
                0,
                "Ondate",
                "kill",
                "Recupera mana fra un'ondata e l'altra. Grubbis arriva alla fine.",
                "INV_Misc_GroupNeedMore",
            },
        },
        [7079] = {
            "Libera tutta la zona attorno, poi tiralo da solo.",
            "simple",
        },
        [6235] = {
            "Fulmini che rimbalzano: state larghi.",
            "spread",
            { 11085, "Chain Bolt", "spread", "Rimbalza fra chi è vicino." },
            { 11082, "Megavolt", "heal", "Scarica su chi lo circonda." },
        },
        [6229] = {
            "Spinge e colpisce davanti a sé: spalle al muro.",
            "wall",
            { 8374, "Arcing Smash", "face", "Colpo frontale: davanti solo il tank." },
            { 10887, "Crowd Pummel", "tank", "Lancia via chi è vicino." },
            { 5568, "Trample", "range", "Danno a chi gli sta attorno." },
        },
        [7800] = {
            "Le bombe che camminano sono il vero nemico: ferma i sei distributori.",
            "adds",
            {
                0,
                "Walking Bomb",
                "kill",
                "Un giocatore preme i pulsanti dei distributori, gli altri abbattono le bombe.",
                "INV_Misc_Bomb_04",
            },
            { 11130, "Knock Away", "tank", "Allontana il tank: tienilo con le spalle al muro." },
        },
        [6228] = {
            "Raro, nel tunnel verso Thermaplugg.",
            "adds",
            { 10870, "Summon Burning Servant", "kill", "Uccidi il servitore di fuoco." },
            { 9053, "Fireball", "interrupt", "Interrompi le palle di fuoco." },
        },
    },
})

add("razorfenKraul", {
    route = {
        "Il labirinto di rovi passa sopra e sotto sé stesso: segui l'ordine dei boss.",
        "Roogug, Aggem, Jargba e Ramtusk. Halmgar, raro, è sul pianoro dopo Ramtusk.",
        "Uccidi il Seer e i due Ward Guardian per liberare Agathelos.",
        "Nella grotta può esserci Blind Hunter. Charlga è in fondo, nella sua capanna.",
    },
    tips = { "Quasi ogni boss arriva con due aiutanti: porta un modo sicuro per bloccarne uno." },
    mobs = {
        {
            "Razorfen Spearhide",
            "move",
            "Quando inizia a girare su sé stesso allontanati.",
            "Ability_Whirlwind",
        },
        { "Death's Head Priest", "interrupt", "Cura i compagni: uccidilo per primo.", "Spell_Holy_Heal" },
    },
    bosses = {
        [6168] = {
            "Facoltativo. Uccidi il Seer, blocca l'elementale di pietra.",
            "control",
            {
                0,
                "Stone Rumbler",
                "control",
                "Bloccalo per proteggere il tank.",
                "Spell_Nature_EarthElemental_Totem",
            },
        },
        [4424] = {
            "Evoca di continuo spiriti di cinghiale con poca vita.",
            "adds",
            {
                0,
                "Boar Spirit",
                "kill",
                "Uccidili subito, prima che arrivino all'healer.",
                "Ability_Hunter_Pet_Boar",
            },
        },
        [4428] = {
            "Uccidi prima l'Acolyte, poi il Groundshaker, infine Jargba.",
            "adds",
            { 14515, "Dominate Mind", "dispel", "Controlla un compagno: dissolvi, non ucciderlo." },
            { 14033, "Mana Burn", "interrupt", "L'Acolyte brucia il mana: interrompilo." },
            { 9613, "Shadow Bolt", "tank", "È più forte se nessuno gli sta vicino." },
        },
        [4420] = {
            "Uccidi o blocca i due Spearhide, poi Ramtusk.",
            "adds",
            { 8259, "Whirling Barrage", "move", "Gli Spearhide girano: allontanati." },
            { 15548, "Thunderclap", "heal", "Colpisce forte il tank: aiutate l'healer." },
        },
        [4422] = {
            "Fa molti danni. Restate tutti vicini per evitare la carica.",
            "stack",
            { 8260, "Rushing Charge", "stack", "Carica chi è lontano, poi colpisce più forte." },
            {
                0,
                "Finta morte",
                "watch",
                "Continua a colpirlo, o si rialza più forte.",
                "Ability_Rogue_FeignDeath",
            },
        },
        [4421] = {
            "Boss finale. Tienila a metà rampa, fuori dalla capanna, e state larghi.",
            "interrupt",
            { 8292, "Chain Bolt", "spread", "Rimbalza fra chi è vicino." },
            { 0, "Cura", "interrupt", "Interrompi più lanci che puoi.", "Spell_Holy_Heal" },
            { 8361, "Purity", "watch", "Per pochi secondi è immune e si pulisce dai malus." },
        },
        [4425] = {
            "Raro. Uccidi prima i pipistrelli vicini.",
            "range",
            { 8281, "Sonic Burst", "range", "Zittisce per 10 secondi: maghi lontani, o fermatevi." },
        },
        [4842] = {
            "Raro. Libera la sua piattaforma, poi uccidi l'elementale e i totem.",
            "adds",
            { 9532, "Lightning Bolt", "interrupt", "Interrompi i fulmini." },
            { 2484, "Earthbind Totem", "kill", "Distruggi i totem: rallentano." },
        },
    },
})

add("drownedCity", {
    route = {
        "Entra dalla grotta sommersa: Zul'Alai sbarra la strada.",
        "Scendi le scale a sinistra, nella zona dei naga: Var'Taka e la prima Glowing Pearl.",
        "Sott'acqua, facoltativo: uccidi tutti gli Undying Offering per evocare Primeval Elemental.",
        "Ala nord dei pirati: Captain Dreadrise e la seconda perla, sotto la sua nave.",
        "Con le due perle attive cade la barriera a ovest: Deathless Marrow, poi Min'loth.",
    },
    tips = {
        "Porta qualcosa per respirare sott'acqua.",
        "I cristalli instabili esplodono e spingono chi è vicino: non colpirli.",
    },
    mobs = {
        {
            "Brinescale Priestess",
            "interrupt",
            "Cura i naga: interrompila e uccidila per prima.",
            "Spell_Holy_Heal",
        },
        {
            "Deathless Guardian",
            "kill",
            "Stordisce con lo scudo: è il primo da abbattere.",
            "INV_Shield_05",
        },
        {
            "Undying Offering",
            "watch",
            "Uccidili tutti solo se volete Primeval Elemental.",
            "Spell_Shadow_AnimateDead",
        },
    },
    bosses = {
        [258905] = {
            "Al 30% si infuria e si cura: tenete i colpi più forti per quel momento.",
            "range",
            {
                1282504,
                "Monstrous Slam",
                "move",
                "Stordisce chi è vicino per 3 secondi: esci mentre lancia.",
            },
            { 1282519, "Rotted Strike", "dispel", "Rallenta il tank: toglilo per primo." },
            {
                1282511,
                "Undying Oath",
                "watch",
                "Dal 30% attacca più in fretta e si cura: abbattilo subito.",
            },
        },
        [258924] = {
            "Uccidi le due Priestess che lo curano, poi lui.",
            "adds",
            { 15284, "Cleave", "face", "Davanti resta solo il tank." },
            { 1282615, "Harpoon", "move", "Ti tira a sé: togliti subito da davanti." },
        },
        [260042] = {
            "Libera la ronda attorno. Chi finisce nella bolla va liberato subito.",
            "interrupt",
            { 1282842, "Embrine", "kill", "Chiude un compagno in una bolla: rompetela prima che anneghi." },
            { 1282860, "Waterbolt Volley", "interrupt", "Colpisce tutto il gruppo: interrompila." },
        },
        [260202] = {
            "Arrivano ondate di naga. Uccidine alcuni, poi concentratevi sul boss.",
            "adds",
            {
                0,
                "Deathless Guardian",
                "kill",
                "Ogni aiutante ucciso aumenta i danni del boss del 20%.",
                "INV_Shield_05",
            },
            { 1283034, "Bloodbolt", "heal", "Danno a tutto il gruppo." },
        },
        [263886] = {
            "Facoltativo. La difficoltà è arrivarci: nella sua stanza puoi risalire a respirare.",
            "interrupt",
            { 1290980, "Freeze Water", "range", "Rallenta chi è vicino." },
            { 1290978, "Waterbolt", "interrupt", "Interrompi i colpi sul tank." },
        },
        [264177] = {
            "Raro e semplice, se non attiri altri nemici.",
            "spread",
            { 1291692, "Throw Dynamite", "spread", "Dinamite ad area sul tank: state larghi." },
        },
        [264172] = {
            "Raro. I cinque murloc che lo accompagnano sono la parte difficile.",
            "adds",
            {
                0,
                "Saltscale Murloc",
                "kill",
                "Fanno sanguinare: uccidili prima del boss.",
                "INV_Misc_MonsterScales_14",
            },
        },
        [260468] = {
            "Raro, nella zona dei pirati.",
            "simple",
            { 1291712, "Head Smash", "tank", "Stordisce il tank per un momento." },
        },
        [260243] = {
            "Due fasi: a vita zero torna intero e diventa un serpente.",
            "interrupt",
            { 1283250, "Drench", "interrupt", "Prima fase: danno ad area da interrompere." },
            { 1283233, "Deluge", "tank", "Prima fase: colpo pesante sul tank." },
            {
                1283313,
                "Poison Bolt Volley",
                "dispel",
                "Seconda fase: veleno su tutti, da togliere o curare.",
            },
            { 12096, "Fear", "watch", "Seconda fase: fa scappare. Un Tremor Totem aiuta." },
        },
    },
})

add("razorfenDowns", {
    route = {
        "Scendi la spirale: suona il gong tre volte, un'ondata alla volta, per Tuten'kash.",
        "Mordresh è fra gli scheletri attorno al fuoco, Glutton più avanti.",
        "Plaguemaw compare se scorti Belnistrasz e difendi il suo rito.",
        "Amnennar è in cima alla spirale, nella sua tenda.",
    },
    tips = { "Porta chi toglie veleni e malattie: qui servono quasi sempre." },
    mobs = {
        {
            "Death's Head Geomancer",
            "interrupt",
            "Lancia ombra ed evoca scheletri: uccidilo per primo.",
            9613,
        },
        { "Tomb Reaver", "dispel", "Blocca con le ragnatele e avvelena.", 745 },
        { "Splinterbone Captain", "heal", "Stordisce il tank per 3 secondi.", 8208 },
        { "Skeletal Frostweaver", "interrupt", "Dardi di gelo continui.", 15043 },
        { "Withered Spearhide", "dispel", "Le sue frecce lasciano una malattia.", 11397 },
    },
    bosses = {
        [7355] = {
            "Libera ogni ondata prima di suonare di nuovo. Poi gira il ragno verso il muro.",
            "cleave",
            { 12252, "Web Spray", "face", "Ragnatele davanti a lui: solo il tank." },
            { 12254, "Virulent Poison", "dispel", "Togli il veleno." },
            { 12255, "Curse of Tuten'kash", "dispel", "Togli la maledizione." },
        },
        [7356] = {
            "Mentre Belnistrasz compie il rito, un giocatore tiene lontani i nemici che arrivano.",
            "adds",
            { 12946, "Putrid Stench", "heal", "Danno a chi è vicino." },
            { 12947, "Withered Touch", "dispel", "Malattia sul tank." },
        },
        [7357] = {
            "Libera gli scheletri: l'ultimo gruppo lo attira. Ha poca armatura.",
            "interrupt",
            { 12466, "Fireball", "interrupt", "Interrompi le palle di fuoco." },
            { 12470, "Fire Nova", "range", "Esplode su chi è vicino." },
        },
        [8567] = {
            "Semplice: uscite dalle nubi e curate il finale.",
            "move",
            { 12627, "Disease Cloud", "move", "Nube infetta attorno a lui." },
            { 12795, "Enrage", "tank", "A vita bassa colpisce più in fretta." },
        },
        [7354] = {
            "Raro. Può controllare il tank o l'healer.",
            "interrupt",
            { 12039, "Heal", "interrupt", "Interrompi la cura per prima." },
            { 11659, "Shadow Bolt", "interrupt", "Poi i dardi d'ombra." },
            { 7645, "Dominate Mind", "control", "Blocca il compagno controllato, non ucciderlo." },
        },
        [7358] = {
            "Restate vicini al tank e colpite subito ogni spettro evocato.",
            "stack",
            { 12642, "Summon Frost Spectres", "kill", "Cambia bersaglio appena compaiono." },
            { 15530, "Frostbolt", "interrupt", "Interrompi i dardi di gelo." },
            { 15531, "Frost Nova", "stack", "Congela: vicini al tank nessuno resta scoperto." },
            { 13009, "Amnennar's Wrath", "heal", "Danno di gelo a tutto il gruppo." },
        },
    },
})

add("kroldokStronghold", {
    route = {
        "Slavecrusher Grox è il primo boss, vicino ai prigionieri.",
        "Prosegui fra le truppe del Twilight's Hammer: Zarmok, Ashka e Nar'gurk.",
        "Sul ponte di Toof i nemici arrivano a ondate.",
        "Overlord Mugg è l'ultimo.",
    },
    tips = {
        "Dungeon grande e pieno di nemici: una cavalcatura fa risparmiare tempo.",
        "Scegliete un bersaglio alla volta invece di colpire ad area.",
    },
    mobs = {
        { "Krol'dok Shaman", "kill", "Accelera gli altri nemici: uccidilo per primo.", 6742 },
        { "Twilight Grunt", "move", "Colpisce tutti entro 8 metri: stordiscilo o allontanati.", 1307066 },
        {
            "Twilight Outrider",
            "dispel",
            "La rete blocca il tank per 10 secondi. Fallo avvicinare da dietro un angolo.",
            14030,
        },
        {
            "Twilight Peon",
            "slow",
            "Corre ad avvisare gli altri: rallentalo o stordiscilo.",
            "INV_Misc_Head_Orc_01",
        },
        { "Krol'dok Centurion", "tank", "Riduce le cure sul tank: uccidilo dopo gli sciamani.", 16856 },
    },
    bosses = {
        [258966] = {
            "Libera gli gnoll attorno, poi uccidi i prigionieri e infine Grox.",
            "adds",
            { 1280085, "Force Compliance", "kill", "Costringe i prigionieri a combattere: abbattili prima." },
            { 11428, "Knockdown", "heal", "Stende il tank." },
            { 21049, "Bloodlust", "tank", "Fa attaccare più in fretta." },
        },
        [258972] = {
            "Tiralo da solo. Quando gira, chi è vicino scappa.",
            "range",
            { 1280011, "Rending Whirl", "move", "Danno enorme entro 8 metri." },
            { 8599, "Enrage", "tank", "Alla fine colpisce più forte." },
        },
        [259281] = {
            "Uccidi o stordisci i suoi due lupi, poi Ashka.",
            "adds",
            { 1282076, "Command: Kill!", "heal", "I lupi puntano un giocatore a caso." },
            {
                0,
                "Paura",
                "watch",
                "Un lupo può farvi scappare: libera i bordi della gabbia.",
                "Spell_Shadow_PsychicScream",
            },
        },
        [258964] = {
            "Blocca Curseweaver e Warlock. Converte i giocatori: fermatevi al 50% della loro vita.",
            "control",
            { 1280259, "Convert", "kill", "Porta il compagno al 50% di vita per liberarlo." },
            { 1280356, "Shadow Bolt Volley", "heal", "Danno d'ombra a tutti." },
        },
        [264773] = {
            "Blocca i due Shaman e tieni bassi gli aiutanti.",
            "control",
            { 16856, "Mortal Strike", "tank", "Meno cure sul tank: pericoloso con tanti nemici." },
            { 15548, "Thunderclap", "range", "Colpisce e rallenta chi è vicino." },
        },
        [258968] = {
            "Elimina i due Centurion prima di abbassargli la vita. Cambia arma due volte.",
            "adds",
            { 1282397, "Crushing Slam", "tank", "Spinge chi è vicino: spalle al muro." },
            { 1282387, "Mugg's Fury", "tank", "Attacca più in fretta." },
            { 1282394, "Set of Mauls", "heal", "Con i magli fa il 50% di danni in più." },
        },
        [262716] = {
            "Raro, a volte in una casa a sinistra della zona di Mugg. Resta alle sue spalle.",
            "cleave",
            { 15284, "Cleave", "face", "Davanti solo il tank." },
        },
    },
})

add("uldaman", {
    route = {
        "I tre nani perduti sono vicino all'inizio, Revelosh poco oltre.",
        "Con lo Staff of Prehistoria apri la stanza di Ironaya.",
        "Obsidian Sentinel è vicino all'ingresso sul retro, poi Ancient Stone Keeper.",
        "Supera Galgann e Grimlok e apri la sala finale di Archaedas.",
    },
    tips = {
        "I golem di pietra ignorano veleni e sanguinamenti: servono colpi diretti.",
        "Nei tunnel usa gli angoli: i maghi ti vengono incontro.",
    },
    mobs = {
        {
            "Shadowforge Darkcaster",
            "watch",
            "Per 10 secondi ogni magia, tua o sua, colpisce forte: smetti di lanciare.",
            "Spell_Shadow_ShadowBolt",
        },
        { "Stone Steward", "tank", "Molta armatura e molta vita: pazienza.", "INV_Misc_StoneTablet_04" },
        { "Maghi Shadowforge", "move", "Fuoco a terra: esci subito.", 11829 },
    },
    bosses = {
        [6910] = {
            "Blocca uno dei due aiutanti e abbattilo in fretta.",
            "control",
            { 16033, "Chain Lightning", "interrupt", "Interrompilo: rimbalza su tutti." },
            { 9532, "Lightning Bolt", "interrupt", "Interrompi se resta un colpo libero." },
        },
        [6906] = {
            "Tre nani insieme: blocca Baelog, uccidi Eric, poi Olaf e infine Baelog.",
            "control",
            { 20252, "Intercept", "kill", "Eric stordisce con la carica: per questo muore per primo." },
            { 8242, "Shield Slam", "tank", "Olaf colpisce con lo scudo." },
        },
        [7228] = {
            "Girala verso il muro. A distanza state larghi.",
            "cleave",
            { 8374, "Arcing Smash", "face", "Colpo frontale: solo il tank davanti." },
            { 45, "War Stomp", "range", "Stordisce chi è vicino." },
            { 18670, "Knock Away", "tank", "Lancia via il tank." },
        },
        [7023] = {
            "Al 66% e al 33% nascono due schegge: uccidile, poi torna sul boss.",
            "adds",
            { 10061, "Summon Obsidian Shard", "kill", "Schegge prima, boss dopo." },
        },
        [7206] = {
            "Le tempeste di sabbia zittiscono e rallentano.",
            "move",
            { 10094, "Sand Storms", "move", "Allontanati dai vortici, soprattutto se lanci magie." },
        },
        [7291] = {
            "Blocca un Geologist, uccidi l'altro, poi il primo e infine Galgann.",
            "control",
            { 9482, "Amplify Flames", "dispel", "Aumenta i danni di fuoco: toglilo." },
            { 11970, "Fire Nova", "range", "Esplode su chi è vicino." },
            { 3356, "Flame Lash", "face", "Tienilo girato di spalle al gruppo." },
        },
        [4854] = {
            "Uccidi prima Grimlok, poi il Geomancer e gli altri.",
            "interrupt",
            { 7289, "Shrink", "dispel", "Rimpicciolisce e indebolisce." },
            { 8292, "Chain Bolt", "interrupt", "Fulmine a catena da interrompere." },
            { 6742, "Bloodlust", "tank", "Accelera i suoi aiutanti." },
        },
        [2748] = {
            "Scontro lungo: le statue si svegliano di continuo. Uccidile appena arrivano.",
            "adds",
            { 10252, "Awaken Earthen Guardians", "kill", "Un giocatore pronto a prendere i nuovi arrivati." },
            {
                10258,
                "Awaken Vault Warder",
                "tank",
                "Verso il 20% arrivano quattro élite: muoiono con lui.",
            },
            { 6524, "Ground Tremor", "heal", "Stordisce chi è vicino: tank a vita alta." },
        },
    },
})

add("zulfarrak", {
    route = {
        "Theka è nella sala degli scarabei, Antu'sul nella grotta vicina.",
        "Zum'rah è nel cimitero: non aprire tombe inutilmente.",
        "Libera Bly e i prigionieri in cima alla piramide e difendi le scale.",
        "Velratha e il gong di Gahz'rilla sono vicino all'acqua.",
        "Chief Ukorz è l'ultimo, con Ruuzlu.",
    },
    tips = {
        "Sulle scale combattete in alto e usate gli attacchi ad area.",
        "Dopo le scale fermatevi a recuperare: arrivano Nekrum e Sezz'ziz.",
    },
    mobs = {
        {
            "Sandfury Shadowhunter",
            "dispel",
            "Trasforma il tank e tutti i nemici cambiano bersaglio. Dissolvi subito o tieni lui bloccato.",
            11641,
        },
    },
    bosses = {
        [7272] = {
            "Semplice. Al 30% ignora danni fisici e d'ombra per 30 secondi.",
            "simple",
            { 8600, "Fevered Plague", "dispel", "Togli la malattia." },
            {
                11089,
                "Theka Transform",
                "watch",
                "Resisti: servono fuoco, gelo o arcano. Gli scarabei dopo.",
            },
        },
        [8127] = {
            "Uccidi i basilischi ad area, distruggi i totem e ferma ogni cura.",
            "interrupt",
            { 11895, "Healing Wave of Antu'sul", "interrupt", "Lo riporta quasi a vita piena." },
            { 11899, "Healing Ward", "kill", "Distruggi il totem." },
            { 8376, "Earthgrab Totem", "kill", "Blocca i vicini: abbattilo." },
        },
        [7271] = {
            "Interrompi più che puoi e uccidi gli zombi appena escono dalle tombe.",
            "interrupt",
            { 12491, "Healing Wave", "interrupt", "Prima la cura." },
            { 15245, "Shadow Bolt Volley", "interrupt", "Poi il danno su tutti." },
            { 11086, "Ward of Zum'rah", "kill", "Distruggi il totem." },
        },
        [7796] = {
            "Arriva dopo le scale con Sezz'ziz. Uccidi prima lui.",
            "adds",
            { 0, "Sezz'ziz", "interrupt", "Uno di voi resta sul sacerdote e ferma le cure.", 12039 },
        },
        [7275] = {
            "Il sacerdote delle scale. Muore dopo Nekrum.",
            "interrupt",
            { 12039, "Heal", "interrupt", "Mai lasciargli finire la cura." },
            { 13704, "Psychic Scream", "watch", "Fa scappare chi è vicino." },
            { 8362, "Renew", "dispel", "Toglilo, se puoi." },
        },
        [7604] = {
            "Facoltativo, se gli parli dopo le scale. Uccidi prima i suoi compagni.",
            "adds",
            { 0, "Murta Grimgut", "kill", "È l'healer: va per prima.", "Spell_Holy_FlashHeal" },
            { 0, "Oro Eyegouge", "interrupt", "Danni ad area.", "Spell_Shadow_RainOfFire" },
            { 11972, "Shield Bash", "watch", "Interrompe i maghi." },
        },
        [7795] = {
            "La sua sala è piena di élite: tirala da sola.",
            "interrupt",
            { 12491, "Healing Wave", "interrupt", "Interrompi la cura." },
        },
        [7273] = {
            "Boss evocato con il gong. Libera la sala, spalle al muro e tutti vicini al tank.",
            "wall",
            { 11902, "Gahz'rilla Slam", "stack", "Lancia in aria: contro il muro non voli lontano." },
            { 11836, "Freeze Solid", "dispel", "Congela un giocatore." },
            { 11131, "Icicle", "heal", "Danno di gelo." },
        },
        [10082] = {
            "Raro. Portalo subito in mischia.",
            "stack",
            { 12551, "Frost Shot", "dispel", "Rallenta e ferisce." },
            { 6533, "Net", "watch", "Blocca un giocatore." },
        },
        [7797] = {
            "Combatte insieme a Ukorz e muore per primo.",
            "cleave",
            { 15496, "Cleave", "face", "Entrambi girati di spalle al gruppo." },
        },
        [7267] = {
            "Uccidi prima Ruuzlu, poi Ukorz. Tutti alle loro spalle.",
            "cleave",
            { 11837, "Wide Slash", "face", "Colpo frontale molto ampio." },
            { 7366, "Berserker Stance", "tank", "Più danni a vita bassa." },
        },
        [10080] = {
            "Raro, a sud della vasca di Gahz'rilla. Chi lancia magie gli stia lontano.",
            "range",
            { 15615, "Pummel", "range", "Interrompe le magie di chi è vicino." },
            { 13730, "Demoralizing Shout", "watch", "Riduce l'attacco di chi è vicino." },
            { 14516, "Strike", "heal", "Un colpo più forte sul tank." },
        },
        [10081] = {
            "Raro, tra il cimitero di Zum'rah e la scala del tempio. Togli il veleno al tank.",
            "simple",
            { 12251, "Virulent Poison", "dispel", "Danni nel tempo: togli il veleno." },
            { 15667, "Sinister Strike", "heal", "Un colpo più forte sul tank." },
        },
    },
})

add("maraudon", {
    about = "Grotte grandi con due ingressi e una terza strada più breve. Il giro completo è lungo: con lo Scepter of Celebras si arriva direttamente alla parte finale.",
    order = { 13282, 12258, 12236, 12237, 12225, 12203, 13601, 13596, 12201 },
    parts = {
        {
            "1 · I due lati",
            "Superate le grotte esterne: la strada si divide. Destra e cristalli arancioni per Noxxion, sinistra e cristalli viola per Vyletongue.",
            "Lato arancione: Noxxion, poi Razorlash.",
            "Lato viola: Lord Vyletongue. Restate al livello alto, senza scendere le rampe.",
            "I due lati si uniscono alle Poison Falls, da Celebras. Lì può esserci anche Meshlok, raro.",
            "Morto Celebras fate la sua missione: lo Scepter of Celebras vi risparmia tutto questo la prossima volta.",
            draw = {
                ground = "cave",
                height = 230,
                shapes = {
                    { "wall", 0.38, 0.22, 300, 28, "fire", 0.4 },
                    { "wall", 0.38, 0.68, 300, 28, "path" },
                    { "wall", 0.66, 0.45, 28, 134, "path" },
                },
                tokens = {
                    { "door", 0.09, 0.2, text = "Arancione", color = "fire" },
                    { 13282, 0.29, 0.2, text = "Noxxion" },
                    { 12258, 0.48, 0.2, text = "Razorlash" },
                    { "door", 0.09, 0.66, text = "Viola" },
                    { 12236, 0.38, 0.66, text = "Vyletongue" },
                    { 12225, 0.66, 0.43, text = "Celebras" },
                    { 12237, 0.86, 0.43, text = "Meshlok" },
                },
            },
        },
        {
            "2 · Earth Song Falls",
            "Dal salto, o con lo scettro dalla strada centrale, arrivate in fondo.",
            "Landslide è in cima alla rampa a spirale. Gizlock è lì vicino.",
            "Rotgrip nuota sotto la piattaforma della principessa: prima uccidete le idre.",
            "Princess Theradras è sulla piattaforma più grande.",
            draw = {
                ground = "water",
                height = 230,
                shapes = {
                    { "wall", 0.42, 0.24, 330, 28, "path" },
                    { "wall", 0.72, 0.44, 28, 130, "path" },
                    { "area", 0.38, 0.7, 220, 90, "water" },
                },
                tokens = {
                    { "arrow", 0.1, 0.22, text = "Scettro" },
                    { 12203, 0.31, 0.22, text = "Landslide" },
                    { 13601, 0.52, 0.22, text = "Gizlock" },
                    { 13596, 0.38, 0.66, text = "Rotgrip" },
                    { 12201, 0.72, 0.66, text = "Theradras" },
                },
            },
        },
    },
    tips = {
        "Se vuoi solo la parte finale usa lo scettro e salta la prima metà.",
        "Attento alle spinte: in fondo un volo ti porta in mezzo ad altri nemici.",
    },
    mobs = {
        {
            "Putridus Shadowstalker",
            "watch",
            "Pattuglia invisibile nella Wicked Grotto: avanza piano.",
            "Ability_Stealth",
        },
        { "Deeprot Tangler", "dispel", "Blocca con le radici.", 12747 },
        {
            "Subterranean Diemetradon",
            "range",
            "Zittisce ad area: maghi lontani. Arrivano sempre in gruppo.",
            "Ability_Hunter_Pet_Crocolisk",
        },
        {
            "Theradrim Guardian",
            "kill",
            "Alla morte si divide in schegge: colpiscile insieme.",
            "Spell_Nature_EarthElemental_Totem",
        },
        { "Primordial Behemoth", "tank", "Colpisce fortissimo: uno alla volta.", "INV_Misc_MonsterClaw_03" },
    },
    bosses = {
        [13282] = {
            "Si divide in piccole copie, poi si ricompone. Uccidi le copie e ricomincia.",
            "adds",
            { 21687, "Toxic Volley", "dispel", "Veleno su tutto il gruppo." },
            { 18072, "Uppercut", "tank", "Lancia via il tank: portalo fuori dalla pozza." },
        },
        [12258] = {
            "Facoltativo. Tank davanti, gli altri dietro o molto lontani.",
            "cleave",
            { 15284, "Cleave", "face", "Davanti resta solo il tank." },
            { 15976, "Puncture", "heal", "Ferita che dura 10 secondi." },
        },
        [12236] = {
            "Restate tutti addosso al tank: così non può usare l'arco. Le guardie dopo.",
            "stack",
            { 14443, "Multi-Shot", "stack", "Non lo usa se siete tutti vicini." },
            { 1953, "Blink", "move", "Si sposta: raggiungetelo subito tutti insieme." },
            { 7964, "Smoke Bomb", "heal", "Stordisce chi è vicino." },
        },
        [12237] = {
            "Raro. Tank lontano dal gruppo, a distanza state larghi.",
            "range",
            { 15501, "Earth Shock", "watch", "Interrompe i maghi." },
            { 11876, "War Stomp", "range", "Stordisce chi è vicino." },
        },
        [12225] = {
            "Evoca alberi di continuo: uccidi prima lui.",
            "interrupt",
            { 9739, "Wrath", "interrupt", "Interrompi i lanci." },
            { 12747, "Entangling Roots", "dispel", "Blocca un giocatore." },
            { 21793, "Twisted Tranquility", "move", "Allontanati finché dura." },
            { 6913, "Force of Nature", "tank", "Il tank tiene gli alberi, voi colpite il boss." },
        },
        [12203] = {
            "Tank spalle al muro, gli altri lontani. Le schegge spariscono quando muore.",
            "wall",
            { 10101, "Knock Away", "tank", "Contro il muro non voli via." },
            { 5568, "Trample", "range", "Danno a chi è vicino." },
            {
                0,
                "Theradrim Shardling",
                "watch",
                "Non perdere tempo sulle schegge.",
                "Spell_Nature_EarthElemental_Totem",
            },
        },
        [13601] = {
            "Giralo di spalle e restate tutti vicini: usa meno bombe.",
            "cleave",
            { 13183, "Goblin Dragon Gun", "face", "Fiamme davanti a lui: solo il tank." },
            { 8858, "Bomb", "stack", "Le lancia a chi è lontano." },
        },
        [13596] = {
            "Un coccodrillo che colpisce fortissimo. Lascia al tank il primo colpo.",
            "simple",
            { 16495, "Fatal Bite", "heal", "Morso pesante: tank a vita alta." },
            { 15976, "Puncture", "heal", "Ferita che dura 10 secondi." },
            steps = {
                "Uccidete le idre nella vasca, una alla volta.",
                "Tiratelo da lontano e portatelo in superficie: sott'acqua si rischia di finire il fiato.",
                "Il tank usa una difesa quando la vita scende dopo Fatal Bite.",
            },
        },
        [12201] = {
            "Boss finale. Combattete in fondo alla grotta, a distanza state al massimo.",
            "range",
            {
                21869,
                "Repulsive Gaze",
                "watch",
                "Fa scappare: usate Tremor Totem, Fear Ward o Berserker Rage.",
            },
            { 21868, "Dust Field", "range", "Danno a chi le sta attorno." },
            { 9483, "Boulder", "heal", "Masso su chi è lontano." },
            steps = {
                "Il tank la porta in fondo alla piattaforma, contro la parete.",
                "Curatori e distanza alla massima portata: Dust Field non li raggiunge.",
                "Durante Dust Field la mischia viene spinta via: aspettate e tornate insieme.",
                "Chi può toglie la paura al tank per primo.",
            },
            mistakes = { "Combattere vicino al bordo: la spinta vi butta di sotto." },
            draw = {
                ground = "cave",
                height = 210,
                shapes = {
                    { "wall", 0.05, 0.42, 14, 150, "gold" },
                    { "ring", 0.26, 0.42, 170, 170, "danger" },
                },
                tokens = {
                    { "tank", 0.13, 0.4, "totem" },
                    { "melee", 0.39, 0.4 },
                    { "healer", 0.66, 0.2 },
                    { "ranged", 0.8, 0.6 },
                    { "ranged", 0.6, 0.64 },
                },
                boss = 0.26,
                bossY = 0.4,
            },
        },
    },
})

add("alcazPrison", {
    route = {
        "L'ingresso è nei sotterranei della fortezza, su Alcaz Island.",
        "Passa i naga fino a Tidemistress Ca'zass.",
        "Svuota le tre celle vicine, poi affronta Overseer Wrex.",
        "Lascia The Questioner per dopo: prima libera il resto del dungeon.",
        "Katerina, poi Zarla Ober, che si rivela come Blazeroar.",
    },
    tips = { "Alla consegna della missione finale fate tutti insieme: il PNG sparisce dopo il primo." },
    mobs = {
        { "Strashaz Enchantress", "interrupt", "Trasforma i giocatori e lancia gelo su tutti.", 12737 },
        {
            "Strashaz Soldier",
            "stack",
            "Carica chi è oltre 8 metri: restate vicini, alle loro spalle.",
            1270802,
        },
        { "Alcaz Chaplain", "kill", "Cura tutti: è sempre il primo bersaglio.", 15586 },
        { "Defias Truthfinder", "dispel", "Dolore d'ombra da togliere subito.", 14032 },
        { "Renegade Conjurer", "control", "Gruppi da 4 o 5: bloccane uno prima di iniziare.", 14034 },
    },
    bosses = {
        [255997] = {
            "Blocca o uccidi le due Enchantress, poi porta il boss fuori dalla bufera.",
            "move",
            { 1271375, "Blizzard", "move", "La lancia su di sé: il tank la sposta." },
            { 15532, "Frost Nova", "dispel", "Libera chi resta bloccato nella bufera." },
            { 8398, "Frostbolt Volley", "interrupt", "Gelo su tutto il gruppo." },
        },
        [255391] = {
            "Aspetta che la ronda lo allontani dalle celle, poi tiralo.",
            "simple",
            { 16856, "Mortal Strike", "tank", "Dimezza le cure per 5 secondi: usa una difesa." },
            { 9128, "Battle Shout", "watch", "Aumenta i danni." },
        },
        [256236] = {
            "Semplice, se il resto del dungeon è già vuoto.",
            "simple",
            { 17620, "Drain Life", "dispel", "Si cura con la tua vita: toglilo." },
            { 12054, "Rend", "heal", "Sanguinamento sul tank." },
        },
        [257016] = {
            "Blocca o uccidi i due Chaplain, poi Katerina.",
            "control",
            {
                1271761,
                "Grievous Garrote",
                "heal",
                "Finisce solo se il bersaglio torna oltre il 90% di vita.",
            },
            { 3583, "Deadly Poison", "dispel", "Togli subito il veleno dal tank." },
        },
        [255702] = {
            "Due fasi. Al 30% Zarla diventa un drago con la vita piena.",
            "sides",
            { 18399, "Flamestrike", "move", "Prima fase: esci dal fuoco." },
            { 9573, "Flame Breath", "face", "Seconda fase: soffio fortissimo sul tank." },
            { 1271593, "Fear", "watch", "Fa scappare tutti tranne il tank: Tremor Totem." },
            { 1271604, "Searing Scales", "heal", "Danno continuo a tutto il gruppo." },
        },
    },
})
