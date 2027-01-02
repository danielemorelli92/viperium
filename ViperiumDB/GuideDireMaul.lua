local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guides of the three wings of Dire Maul. Format in
-- GuideSunkenTemple.lua. The maps are floor plans in the pixels of the client's own
-- maps, uiMapID 239 and 240 (East), 236 to 238 (West) and 235 (North), so roads and
-- distances are the real ones; north is at the top. The format is in
-- GuideContents.lua. WalkDireMaul.lua uses the same maps.
local drawing = addon.DungeonPlans.drawing

-- The room of Hydrospawn beside the Conservatory: both are on the map 240.
local poolRoom = {
    { 98, 553, 372, 553, 586 },
    { 40, 527, 384, 527, 574, tint = "water", over = true },
    { 48, 574, 384, 574, 434, tint = "water", over = true },
    { 48, 574, 520, 574, 574, tint = "water", over = true },
    { 50, 574, 440, 574, 514, tint = "hall", over = true },
    { 14, 578, 374, 580, 358, 600, 346, 618, 357, 621, 380, 621, 460, 598, 462 },
    { 16, 530, 583, 530, 605, 494, 607 },
    { 16, 575, 583, 577, 602, 600, 618, 624, 614, 641, 590, 638, 568, 625, 552 },
    { 200, 401, 324, 401, 626 },
    { 20, 403, 326, 397, 400, 412, 450, 395, 505, 440, 560, 490, 607, tint = "path", over = true },
}

local function with(list, more)
    local result = { unpack(list) }
    for _, stroke in ipairs(more) do
        result[#result + 1] = stroke
    end
    return result
end

local maps = {
    -- East: the ring of halls around the drop, the hidden corridor and its hall, the
    -- side room of Lethtendris.
    quarter = drawing({ 26, 100, 870, 470 }, "temple", {
        { 16, 68, 270, 70, 246, 112, 246 },
        { 44, 122, 196, 122, 510 },
        { 62, 104, 508, 344, 508 },
        { 44, 324, 150, 324, 530 },
        { 60, 186, 160, 340, 160 },
        { 146, 223, 196, 223, 470, tint = "dark" },
        { 24, 340, 175, 550, 175 },
        { 16, 548, 177, 562, 220, 580, 248, 620, 251 },
        { 64, 612, 254, 870, 254 },
        { 72, 743, 280, 743, 320 },
        { 14, 440, 180, 440, 214 },
        { 108, 414, 209, 414, 460 },
        { 24, 460, 420, 512, 420 },
        { 58, 439, 292, 439, 380, tint = "hall", over = true },
        { 14, 438, 384, 438, 440, tint = "path", over = true },
    }, {
        { "door", 68, 262, text = "Entrata" },
        { 14354, 752, 292, text = "Pusillin" },
        { 14327, 428, 322, text = "Lethtendris" },
        { "stairs", 494, 420, text = "Alla vasca" },
        { "move", 220, 320, text = "Salto", task = "jump" },
    }),
    pool = drawing({ 372, 330, 290, 306 }, "temple", poolRoom, {
        { "stairs", 627, 556, text = "Lethtendris" },
        { 13280, 526, 478, text = "Hydrospawn" },
        { 11490, 576, 482, text = "Zevrim" },
        { "watch", 421, 539, text = "Ironbark", task = "ironbark" },
    }),
    conservatory = drawing(
        { 262, 62, 460, 592 },
        "cave",
        with(poolRoom, {
            { 14, 403, 330, 403, 230, 411, 202, 432, 192, 476, 190 },
            { 228, 588, 188 },
            { 13, 470, 175, 405, 172, 380, 195, 370, 230, 350, 262, 300, 290, 283, 305, 281, 356 },
            { 30, 281, 354, 281, 384 },
            { 92, 562, 192, 620, 192, tint = "hall", over = true },
        }),
        {
            { "door", 505, 607, text = "Vasca" },
            { "watch", 421, 539, text = "Ironbark", task = "ironbark" },
            { "door", 403, 312, text = "Porta" },
            { 11492, 556, 188, text = "Alzzin" },
            { 16097, 612, 200, text = "Isalien" },
        }
    ),
    -- West: the garden and the court on the ground, with the portico around the court;
    -- the ghosts' corridor to the north; the balconies above; the prison below.
    court = drawing({ 236, 96, 752, 516 }, "temple", {
        { 498, 534, 354, 884, 354 },
        { 24, 880, 293, 934, 293, 934, 340 },
        { 24, 880, 520, 934, 520, 934, 480 },
        { 40, 934, 364, 934, 456 },
        { 256, 450, 354, 540, 354 },
        { 30, 456, 241, 271, 241, 271, 467, 456, 467 },
        { 206, 298, 355, 444, 355 },
        { 42, 380, 354, 470, 354 },
        { 120, 713, 210, 713, 498, tint = "hall", over = true },
        { 18, 446, 325, 466, 325, tint = "dark", over = true },
        { 18, 446, 384, 466, 384, tint = "dark", over = true },
        { 18, 502, 325, 520, 325, tint = "dark", over = true },
        { 18, 502, 384, 520, 384, tint = "dark", over = true },
        { 4, 388, 335, 388, 373, tint = "stone", over = true },
        { 4, 402, 335, 402, 373, tint = "stone", over = true },
        { 4, 416, 335, 416, 373, tint = "stone", over = true },
        { 4, 430, 335, 430, 373, tint = "stone", over = true },
    }, {
        { "door", 934, 484, text = "Entrata" },
        { "control", 710, 357, number = 1, text = "Pilone", task = "pylon1" },
        { 11489, 336, 372, text = "Tendris" },
        { "door", 292, 290, text = "Prigione", task = "cell" },
        { "door", 392, 230, text = "Kalendris", task = "portico" },
    }),
    ghosts = drawing({ 262, 54, 380, 306 }, "temple", {
        { 108, 285, 118, 622, 118 },
        { 112, 341, 120, 341, 420 },
        { 50, 565, 166, 565, 190 },
        { 40, 397, 84, 490, 84, tint = "path", over = true },
        { 4, 366, 64, 366, 110, 490, 110, tint = "stone", over = true },
        { 3, 412, 66, 412, 102, tint = "stone", over = true },
        { 3, 430, 66, 430, 102, tint = "stone", over = true },
        { 3, 448, 66, 448, 102, tint = "stone", over = true },
        { 3, 466, 66, 466, 102, tint = "stone", over = true },
        { 3, 484, 66, 484, 102, tint = "stone", over = true },
    }, {
        { "door", 565, 176, text = "Corte" },
        { 11487, 332, 295, text = "Kalendris" },
        { 11467, 323, 95, text = "Tsu'zee" },
        { "stairs", 424, 84, text = "Balconi" },
    }),
    balconies = drawing({ 126, 94, 404, 518 }, "temple", {
        { 110, 190, 103, 190, 604 },
        { 110, 135, 158, 515, 158 },
        { 110, 135, 549, 515, 549 },
        { 34, 485, 158, 485, 549 },
        { 36, 222, 128, 290, 128, tint = "path", over = true },
        { 214, 250, 353, 463, 353, tint = "dark" },
    }, {
        { "stairs", 238, 128, text = "Rampe" },
        { "control", 422, 156, number = 2, text = "Pilone", task = "pylon2" },
        { "watch", 486, 352, text = "Ancient" },
        { "control", 396, 552, number = 3, text = "Pilone", task = "pylon3" },
        { 11488, 202, 538, text = "Illyanna" },
    }),
    prison = drawing({ 126, 48, 750, 566 }, "stone", {
        { 416, 345, 381 },
        { 416, 408, 381 },
        { 416, 345, 381, 408, 381 },
        { 24, 604, 390, 668, 379, 688, 348, 700, 290, 722, 266, 800, 265 },
        { 16, 556, 256, 590, 218, 602, 180 },
        { 126, 580, 127, 856, 127 },
        { 14, 662, 127, 770, 127, tint = "dark", over = true },
        { 30, 676, 160, 738, 160, tint = "path", over = true },
        { 200, 350, 383, tint = "hall", over = true },
    }, {
        { "door", 772, 265, text = "Corte" },
        { "control", 456, 539, number = 4, text = "Pilone", task = "pylon4" },
        { "control", 451, 230, number = 5, text = "Pilone", task = "pylon5" },
        { 11496, 322, 366, text = "Immol'thar" },
        { 14506, 392, 410, text = "Hel'nurath" },
        { 11486, 616, 156, text = "Principe" },
        { "stairs", 790, 128, text = "Athenaeum" },
    }),
    -- North: the two courtyards, the halls of Slip'kik, the throne.
    commons = drawing({ 396, 424, 416, 226 }, "stone", {
        { 174, 414, 518, 580, 518 },
        { 162, 578, 522, 798, 522 },
        { 26, 718, 596, 718, 630 },
        { 20, 390, 520, 420, 520 },
        { 22, 583, 484, 583, 508, tint = "dark", over = true },
        { 22, 583, 536, 583, 558, tint = "dark", over = true },
        { 82, 463, 521, 529, 521, tint = "hall", over = true },
        { 92, 626, 522, 760, 522, tint = "hall", over = true },
    }, {
        { "door", 718, 612, text = "Entrata" },
        { 14326, 694, 508, text = "Mol'dar" },
        { 14322, 612, 455, text = "Kreeg" },
        { 14321, 476, 494, text = "Fengus" },
        { "watch", 506, 540, text = "Baule", task = "courtyard" },
        { "door", 412, 520, text = "Porta" },
    }),
    halls = drawing({ 204, 306, 242, 240 }, "stone", {
        { 18, 446, 520, 312, 520, 290, 512, 276, 497, 269, 470, 268, 440 },
        { 50, 215, 375, 290, 375 },
        { 34, 231, 390, 231, 456 },
        { 40, 268, 390, 268, 458 },
        { 14, 285, 390, 286, 437, 318, 437, 318, 420 },
        { 22, 318, 428, 318, 350 },
        { 40, 318, 352, 318, 296 },
        { 6, 232, 408, 232, 446, tint = "path", over = true },
        { 6, 242, 408, 242, 446, tint = "path", over = true },
    }, {
        { "door", 426, 520, text = "Cortile" },
        { 14323, 260, 372, text = "Slip'kik" },
        { "slow", 268, 428, text = "Trappola", task = "trap" },
        { "watch", 291, 374, text = "Knot", task = "knot" },
        { "stairs", 233, 426, text = "Sali" },
        { "watch", 224, 364, text = "Cesta", task = "tannin" },
        { "door", 304, 437, text = "Porta" },
        { 14325, 318, 332, text = "Kromcrush" },
    }),
    throne = drawing({ 212, 82, 212, 268 }, "stone", {
        { 164, 318, 177 },
        { 88, 318, 220, 318, 284 },
        { 40, 318, 280, 318, 360 },
        { 96, 318, 176, tint = "hall", over = true },
    }, {
        { 14325, 318, 326, text = "Kromcrush" },
        { 14324, 338, 200, text = "Cho'Rush" },
        { 11501, 300, 160, text = "Gordok" },
        { "watch", 352, 150, text = "Baule", task = "tribute" },
    }),
}
-- WalkDireMaul.lua takes them from here.
addon.DireMaulMaps = maps

add("direMaulEast", {
    about = "La più breve delle tre ali e quella che apre le altre: Pusillin lascia la Crescent Key. Fatela prendere a tutti quelli che non ce l'hanno.",
    order = { 14354, 14327, 13280, 11490, 11492, 16097 },
    parts = {
        {
            "1 · Warpwood Quarter",
            "Vicino all'entrata parla con Pusillin e inseguilo attorno al quartiere, poi nel corridoio a nord, The Hidden Reach. Ogni volta che si ferma, parlagli di nuovo.",
            "In fondo, su una piccola piattaforma, combatte: lascia la Crescent Key. Fatela prendere a chi non ce l'ha.",
            "Tornando indietro, la stanza laterale saltata prima porta a Lethtendris: la rampa è in fondo.",
            "Se la chiave vi basta già, dall'entrata si può saltare giù nella Conservatory, a vita piena.",
            draw = maps.quarter,
        },
        {
            "2 · La vasca",
            "Dai piedi della rampa di Lethtendris il corridoio curvo scende alla vasca di Hydrospawn.",
            "Liberate prima tutto attorno all'acqua.",
            "Per Zevrim: porta a nord della vasca, poi si sale sulla sua piattaforma.",
            "Dopo Zevrim saltate giù nella vasca e prendete la porta a sud-ovest.",
            draw = maps.pool,
        },
        {
            "3 · Conservatory e Alzzin",
            "Morto Zevrim, parlate con Old Ironbark: abbatte la porta a nord.",
            "Sulla rampa liberate tutti i Warpwood Crusher e le piante in basso: altrimenti si uniscono ad Alzzin.",
            "Durante lo scontro si apre un tunnel: è l'uscita, con i filoni di Rich Thorium.",
            draw = maps.conservatory,
        },
    },
    tips = { "Alcuni nemici sono legati fra loro: se tiri un Tangler arrivano anche gli alberi." },
    mobs = {
        { "Baccelli", "dispel", "Bloccano e avvelenano chi passa vicino.", "Ability_Creature_Poison_06" },
        {
            "Satiri invisibili",
            "watch",
            "Attaccano di sorpresa: healer al centro del gruppo.",
            "Ability_Stealth",
        },
    },
    bosses = {
        [14354] = {
            "Alla fine della corsa combatte con quattro imp: colpiteli insieme.",
            "adds",
            { 17145, "Blast Wave", "range", "Fuoco su chi è vicino." },
            { 15242, "Fireball", "interrupt", "Interrompi le palle di fuoco." },
            { 22735, "Spirit of Runn Tum", "watch", "Attacca più in fretta e può riflettere le magie." },
        },
        [14327] = {
            "Uccidi prima il suo imp Pimgib, poi lei.",
            "interrupt",
            { 22709, "Void Bolt", "interrupt", "È il colpo più forte: interrompilo." },
            { 14887, "Shadow Bolt Volley", "heal", "Danno a tutto il gruppo." },
            { 13338, "Curse of Tongues", "dispel", "Rallenta i lanci." },
        },
        [13280] = {
            "Evoca piccoli elementali: il tank li raccoglie.",
            "adds",
            { 22714, "Summon Hydrolings", "kill", "Colpiscili ad area." },
            { 22421, "Massive Geyser", "range", "Lancia in aria chi è vicino." },
            { 22419, "Riptide", "heal", "Danno d'acqua." },
        },
        [11490] = {
            "Solleva un giocatore e lo prosciuga: curatelo subito.",
            "simple",
            { 22651, "Sacrifice", "heal", "Tutte le cure sul bersaglio." },
            { 22478, "Intense Pain", "dispel", "Danno d'ombra nel tempo su più di voi: dissolvilo." },
            steps = {
                "Distanza e healer alla massima portata.",
                "Quando porta un compagno sull'altare tutte le cure vanno su di lui. Divine Shield e Ice Block lo liberano.",
            },
        },
        [11492] = {
            "Cambia forma di continuo. Al 35% arrivano molti piccoli nemici.",
            "adds",
            {
                0,
                "Aiutanti al 35%",
                "kill",
                "Tenete gli attacchi ad area per questo momento.",
                "Spell_Shadow_SummonImp",
            },
            { 22662, "Wither", "dispel", "Indebolisce: toglilo." },
            { 22689, "Mangle", "heal", "Forma ferale: sanguinamento sul tank." },
            { 10101, "Knock Away", "tank", "Lancia via il tank." },
            steps = {
                "Libera la rampa, poi tiralo.",
                "A ogni cambio di forma perde la minaccia: calma con i danni finché il tank lo riprende.",
                "Al 35% fermatevi sul boss e pulite gli aiutanti ad area.",
            },
            mistakes = { "Consumare gli attacchi ad area prima del 35%." },
        },
        [16097] = {
            "Si evoca con il Brazier nella stanza di Alzzin. Prima Empyrean, poi lei.",
            "adds",
            damage = "È immune a stordimenti e paura.",
            { 27639, "Call Pet", "kill", "Chiama Empyrean: uccidilo per primo." },
            { 27637, "Regrowth", "interrupt", "Si cura: interrompi." },
            { 27636, "Starshards", "heal", "Danni arcani su un bersaglio: curalo." },
            { 14443, "Multi-Shot", "heal", "Colpisce più compagni insieme." },
            { 12024, "Net", "dispel", "Blocca un compagno sul posto." },
        },
    },
})

add("direMaulWest", {
    about = "Si tratta di spegnere cinque piloni: finché uno è acceso, Immol'thar resta protetto. Si entra a ovest del cortile centrale con la Crescent Key.",
    order = { 11489, 11467, 11487, 11488, 11496, 14506, 11486 },
    parts = {
        {
            "1 · Giardino e corte",
            "Il primo pilone è nel giardino, davanti all'entrata. Un pilone si spegne quando muoiono tutti gli elementali attorno.",
            "Scendete nella corte: prima tutti gli Ancient, poi Tendris Warpwood.",
            "Da Tendris risalite la scala: la porta verso Kalendris è a nord, sotto il portico attorno alla corte.",
            draw = maps.court,
        },
        {
            "2 · Il corridoio dei fantasmi",
            "Magister Kalendris è nel corridoio a sinistra.",
            "Le rampe per i balconi partono vicino alla porta. In fondo, a nord-ovest, può comparire Tsu'zee, rara.",
            draw = maps.ghosts,
        },
        {
            "3 · I balconi",
            "Le rampe a nord portano ai balconi attorno alla corte. Fate il giro in senso orario.",
            "Sul lato nord c'è il secondo pilone, sul lato sud il terzo. Illyanna Ravenoak è nell'angolo a sud-ovest.",
            "Lo Shen'dralar Ancient, sul lato est, dà The Madness Within: prendetela prima di Immol'thar.",
            draw = maps.balconies,
        },
        {
            "4 · Prigione e Athenaeum",
            "Dal ponte a est si salta giù nella corte. La porta chiusa è nell'angolo a nord-ovest, dietro Tendris: si apre con la Crescent Key.",
            "In fondo al tunnel c'è la sala di Immol'thar. Entrando, un pilone è a sinistra e uno a destra.",
            "Morto lui, dall'ingresso della sala il passaggio a nord porta all'Athenaeum, dal principe Tortheldrin.",
            draw = maps.prison,
        },
    },
    tips = {
        "Lord Hel'nurath compare solo durante la missione della cavalcatura {degli stregoni|dei Warlock}.",
    },
    mobs = {
        {
            "Guardiani dei piloni",
            "kill",
            "Elementali arcani: uno alla volta, lontano dagli altri.",
            "Spell_Nature_WispSplode",
        },
        {
            "Ancient e treant",
            "watch",
            "Liberali prima di Tendris, o si uniscono a lui.",
            "Spell_Nature_ForceOfNature",
        },
    },
    bosses = {
        [11489] = {
            "Libera prima tutti gli alberi della sala.",
            "simple",
            { 5568, "Trample", "range", "Danno a chi è vicino." },
            { 22994, "Entangle", "dispel", "Blocca i giocatori." },
        },
        [11467] = {
            "Raro. Una ladra: colpisce alle spalle.",
            "simple",
            { 7159, "Backstab", "heal", "Colpo pesante alle spalle." },
            { 21060, "Blind", "watch", "Acceca un giocatore." },
            { 12540, "Gouge", "watch", "Il tank perde il controllo per poco." },
        },
        [11487] = {
            "Interrompi più che puoi.",
            "interrupt",
            { 22919, "Mind Flay", "interrupt", "Prosciuga e rallenta: interrompi." },
            { 17287, "Mind Blast", "interrupt", "Danno su un giocatore." },
            { 7645, "Dominate Mind", "control", "Blocca il compagno controllato." },
        },
        [11488] = {
            "Uccidi prima lei, poi l'orso Ferra. Restatele addosso.",
            "stack",
            { 14295, "Volley", "stack", "Colpisce chi è lontano." },
            { 22910, "Immolation Trap", "move", "Non passare sulle trappole." },
        },
        [11496] = {
            "Uccidi gli occhi che genera. Al 50% si infuria.",
            "adds",
            { 22899, "Eye of Immol'thar", "kill", "Cambia bersaglio appena compaiono." },
            {
                0,
                "Teletrasporto",
                "tank",
                "Richiama un giocatore: il tank lo riprende subito.",
                "Spell_Arcane_Blink",
            },
            { 16128, "Infected Bite", "dispel", "Togli la malattia." },
            { 8269, "Enrage", "heal", "Dal 50% colpisce più forte." },
            steps = {
                "Combattetelo dove si trova, poco fuori dal centro.",
                "Un attaccante a distanza pensa solo agli occhi.",
                "Quando teletrasporta un compagno, il tank provoca subito: la minaccia si azzera.",
                "Dal 50% colpisce molto più forte: difese pronte e danni al massimo.",
            },
            tank = "Tienilo dove si trova. Quando teletrasporta un compagno provoca subito: la minaccia si azzera.",
            mistakes = { "Ignorare gli occhi: lanciano di continuo e presto sono troppi." },
            draw = {
                ground = "stone",
                height = 210,
                shapes = { { "area", 0.4, 0.42, 200, 170, "stone" } },
                tokens = {
                    { "tank", 0.27, 0.4 },
                    { "melee", 0.53, 0.4 },
                    { "healer", 0.4, 0.78 },
                    { "ranged", 0.66, 0.62, text = "Sugli occhi" },
                    { "watch", 0.85, 0.2, text = "Occhio", color = "danger" },
                    { "watch", 0.85, 0.62, text = "", color = "danger" },
                    { "watch", 0.08, 0.2, text = "", color = "danger" },
                },
                boss = 0.4,
                bossY = 0.38,
            },
        },
        [14506] = {
            "Solo per la missione {dello stregone|del Warlock}: resisti alle ondate del rito, poi arriva.",
            "adds",
        },
        [11486] = {
            "Tienilo in un angolo e aspetta ad attaccare quando il tank perde l'aggro.",
            "range",
            { 22920, "Arcane Blast", "tank", "Azzera la minaccia del tank." },
            { 15578, "Whirlwind", "move", "Gira su sé stesso: allontanati." },
            { 20537, "Counterspell", "watch", "Interrompe i maghi." },
            steps = {
                "Il tank lo mette in un angolo: le spinte non lo spostano.",
                "Dopo Arcane Blast fermate i danni finché il tank lo riprende.",
                "Quando gira su sé stesso la mischia esce.",
            },
            tank = "Tienilo in un angolo: le spinte non ti spostano. Dopo Arcane Blast riprendilo subito.",
        },
    },
})

add("direMaulNorth", {
    about = "L'ala degli ogre. Si può fare in due modi: uccidere tutti, oppure il tributo, dove si uccide solo King Gordok e le guardie vive riempiono il baule finale.",
    order = { 14326, 14322, 14321, 14323, 14325, 14324, 11501 },
    parts = {
        {
            "1 · Gordok Commons",
            "Tirate Mol'dar verso l'entrata: lascia la chiave della porta interna.",
            "Poi a nord c'è Kreeg, e a ovest il cortile di Fengus. La Gordok Courtyard Key è nel baule al centro del cortile.",
            "La porta chiusa in fondo a ovest porta alle Halls of Destruction.",
            draw = maps.commons,
        },
        {
            "2 · Halls of Destruction",
            "Seguite il corridoio fino alla sala di Slip'kik. Knot Thimblejack è lì, incatenato.",
            "La rampa sale sulla piattaforma: in un angolo c'è l'Ogre Tannin Basket. Aprendolo arriva un ogre.",
            "Oltre la porta interna c'è Captain Kromcrush.",
            draw = maps.halls,
        },
        {
            "3 · Il trono",
            "Da Kromcrush sempre dritto a nord: nella sala rotonda ci sono Cho'Rush e King Gordok.",
            draw = maps.throne,
        },
        {
            "4 · Il giro del tributo",
            "Portate Frost Oil, Thorium Widget, 4 Bolt of Runecloth, 8 Rugged Leather, 2 Rune Thread e un {ladro|Rogue}, o una carica, per la porta interna.",
            "Passate Mol'dar e Kreeg senza farvi vedere. Quando Fengus è lontano, prendete la chiave dal baule.",
            "Quando Slip'kik si allontana, riparate la Broken Trap: al ritorno resta congelato.",
            "Prendete l'Ogre Tannin di sopra e portate tutto a Knot, senza liberarlo prima: vi dà la Gordok Ogre Suit.",
            "Uno solo, con il travestimento addosso, parla con Kromcrush. Poi muore solo King Gordok: Cho'Rush resta vivo.",
            "Alla fine parlate con Mizzle: compare il baule del tributo.",
            draw = maps.halls,
        },
    },
    tips = { "Nel giro normale puoi uccidere tutti, ma il baule finale avrà meno premi." },
    mobs = {
        {
            "Wandering Eye of Kilrogg",
            "kill",
            "Se ti vede chiama rinforzi: uccidilo all'istante.",
            "INV_Misc_Eye_01",
        },
    },
    bosses = {
        [14326] = {
            "Per il tributo va lasciato vivo.",
            "wall",
            { 10101, "Knock Away", "tank", "Spalle al muro." },
            { 15749, "Shield Charge", "stack", "Carica chi è lontano." },
            { 8269, "Enrage", "heal", "Colpisce più forte nel finale." },
        },
        [14322] = {
            "Facoltativo: ucciderlo riduce il tributo.",
            "range",
            { 15577, "Whirlwind", "move", "Gira su sé stesso: allontanati." },
            { 16740, "War Stomp", "range", "Stordisce chi è vicino." },
            { 22833, "Booze Spit", "face", "Davanti solo il tank." },
        },
        [14321] = {
            "Per il tributo passagli dietro senza farti vedere.",
            "wall",
            { 10101, "Knock Away", "tank", "Spalle al muro." },
            { 15749, "Shield Charge", "stack", "Carica chi è lontano." },
            { 8269, "Enrage", "heal", "Colpisce più forte nel finale." },
        },
        [14323] = {
            "Per il tributo bloccalo con la trappola riparata.",
            "wall",
            { 10101, "Knock Away", "tank", "Spalle al muro." },
            { 11972, "Shield Bash", "watch", "Interrompe i maghi." },
            { 8269, "Enrage", "heal", "Colpisce più forte nel finale." },
        },
        [14325] = {
            "Al 50% chiama due Reaver: bloccateli. Per il tributo parlagli con il travestimento.",
            "control",
            { 22860, "Call Reavers", "control", "Tenete il controllo pronto per il 50%." },
            { 22859, "Mortal Cleave", "face", "Meno cure: davanti solo il tank." },
            { 22857, "Retaliation", "watch", "Restituisce i colpi: chi è in mischia si ferma." },
        },
        [14324] = {
            "Nel giro normale muore prima di Gordok. Per il tributo tenetelo solo occupato.",
            "interrupt",
            { 11642, "Heal", "interrupt", "Cura Gordok: interrompi." },
            { 17194, "Mind Blast", "interrupt", "Danno su un giocatore." },
            { 22884, "Psychic Scream", "watch", "Fa scappare chi è vicino." },
        },
        [11501] = {
            "Boss finale. Per il tributo colpite solo lui, niente attacchi ad area.",
            "stack",
            { 22886, "Berserker Charge", "stack", "Carica chi è lontano." },
            { 15708, "Mortal Strike", "tank", "Meno cure sul tank." },
            { 16727, "War Stomp", "heal", "Stordisce chi è vicino." },
            steps = {
                "Tributo: il tank prende Gordok e tutti colpiscono solo lui, il più in fretta possibile.",
                "Un giocatore tiene occupato Cho'Rush e interrompe le sue cure, senza ucciderlo.",
                "Giro normale: prima Cho'Rush, poi Gordok.",
            },
            mistakes = { "Attacchi ad area durante il tributo: se muore Cho'Rush perdete parte del premio." },
            draw = {
                ground = "stone",
                height = 210,
                shapes = { { "ring", 0.82, 0.42, 110, 110, "danger" } },
                tokens = {
                    { "tank", 0.14, 0.4 },
                    { "melee", 0.42, 0.4 },
                    { "ranged", 0.42, 0.78 },
                    { "healer", 0.24, 0.8 },
                    { 14324, 0.86, 0.4, text = "Cho'Rush" },
                    { "melee", 0.65, 0.4, "interrupt", text = "Interrompe" },
                },
                boss = 0.28,
                bossY = 0.4,
            },
        },
    },
})
