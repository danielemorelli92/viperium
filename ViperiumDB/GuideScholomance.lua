local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Scholomance. Format in GuideSunkenTemple.lua.
-- The maps are floor plans (DungeonPlans in GuideContents.lua) in pixels of the
-- client's maps 306-309. Left and right in the texts are those of who walks in from
-- the portal. WalkScholomance.lua uses the same maps.
local drawing, points = addon.DungeonPlans.drawing, addon.DungeonPlans.points

local reliquary, summoning = "The Reliquary", "Chamber of Summoning"
local ossuary, viewing, laboratory = "The Great Ossuary", "The Viewing Room", "The Laboratory"
local study = "Headmaster's Study"
local secrets, damned, coven = "Hall of Secrets", "Hall of the Damned", "The Coven"
local shadow, family, ravenian = "The Shadow Vault", "Barov Family Vault", "Vault of the Ravenian"

-- The bridge and, down the stairs on both sides, the first hall (floor 306).
local entry = drawing({ 368, 206, 512, 306 }, "stone", {
    { room = reliquary, 22, points("391,432 391,380 400,368 450,366") },
    { room = reliquary, 70, points("449,366 587,366") },
    { room = reliquary, 26, points("587,365 620,365") },
    { room = reliquary, 38, points("631,268 631,458") },
    { room = reliquary, 44, points("630,220 630,272") },
    { room = reliquary, 44, points("630,454 630,500") },
    { room = reliquary, 150, points("727,220 727,500") },
    { room = reliquary, 155, points("800,360 865,360") },
    { tint = "dark", over = true, 4, points("651,274 651,452") },
}, {
    { "door", 391, 424, text = "Entrata" },
    { "stairs", 631, 322, text = "Scendi" },
    { 14861, 724, 374, text = "Blood Steward" },
    { "watch", 816, 322, text = "Atto", task = "southshore" },
    { "door", 676, 232, text = "Sala grande" },
})

-- The middle of the dungeon, floor 307, on two maps: the big hall with the
-- crossing, then the Great Ossuary beside the Viewing Room. The crossing has no
-- name in the client.
local middle = {
    { room = summoning, 46, points("600,176 640,176") },
    { room = summoning, 30, points("558,172 604,172") },
    { room = summoning, 110, points("400,173 561,173") },
    { room = summoning, 24, points("489,120 489,88") },
    { room = summoning, 36, points("489,94 489,80") },
    { room = summoning, 40, points("489,58") },
    { 26, points("404,177 386,177") },
    { 66, points("358,128 358,244") },
    { 122, points("361,240 361,388") },
    { 22, points("304,313 290,313") },
    { 40, points("265,333 265,200") },
    { 24, points("264,313 294,313") },
    { 18, points("420,312 468,312") },
    { 116, points("465,310 563,310") },
    { 16, points("540,366 540,412") },
    { room = ossuary, 22, points("360,388 360,398") },
    { room = ossuary, 126, points("329,396 329,549") },
    { room = ossuary, 31, points("366,547 366,628 298,628 298,568") },
    { room = viewing, 148, points("504,409 504,565") },
    { room = viewing, 18, points("574,459 592,459") },
    { room = viewing, 41, points("609,475 609,342") },
    { room = viewing, 20, points("481,563 481,582") },
    { room = viewing, 37, points("402,596 502,596") },
    { tint = "dark", over = true, 4, points("456,455 502,455 502,409") },
}
local hall = drawing({ 236, 28, 424, 384 }, "stone", middle, {
    { "door", 630, 174, text = "Ponte" },
    { 10506, 489, 62, text = "Kirtonos" },
    { "stairs", 264, 262, text = "Jandice" },
    { "door", 360, 380, text = "Ossuary" },
    { "door", 438, 312, text = "Chiusa" },
    { "door", 540, 382, text = "Viewing Room" },
})
local classes = drawing({ 236, 376, 424, 276 }, "stone", middle, {
    { "door", 360, 398, text = "Bivio" },
    { "watch", 291, 420, text = "Atto", task = "tarren" },
    { "stairs", 297, 590, text = "Rattlegore" },
    { "door", 540, 394, text = "Entrata" },
    { 10433, 446, 430, text = "Marduk" },
    { 10432, 528, 505, text = "Vectus" },
    { "stairs", 607, 416, text = "Cripta" },
    { "stairs", 424, 594, text = "Ras" },
})

-- Down the stairs of the crossing (floor 308).
local jandice = drawing({ 254, 50, 356, 170 }, "stone", {
    { 137, points("282,128 526,128") },
    { 24, points("524,94 580,94") },
    { tint = "dark", over = true, 8, points("341,76 341,181") },
    { tint = "dark", over = true, 8, points("404,76 404,181") },
    { tint = "dark", over = true, 8, points("462,76 462,181") },
}, {
    { "stairs", 290, 137, text = "Bivio" },
    { 10503, 548, 94, text = "Jandice" },
})

-- Under the Great Ossuary (floor 308).
local rattlegore = drawing({ 150, 334, 340, 294 }, "stone", {
    { room = ossuary, 183, points("316,346 316,520") },
    { room = ossuary, 16, points("283,518 283,532") },
    { room = ossuary, 34, points("355,537 355,602 282,602 282,528") },
}, {
    { "stairs", 355, 560, text = "Sali" },
    { 11622, 318, 428, text = "Rattlegore" },
})

-- Down the stairs of the Viewing Room (floor 309).
local lab = drawing({ 252, 360, 330, 296 }, "stone", {
    { room = viewing, 28, points("389,400 501,400") },
    { room = laboratory, 13, points("402,410 402,442") },
    { room = laboratory, 83, points("405,440 405,497") },
    { room = laboratory, 64, points("405,494 405,512") },
    { room = laboratory, 83, points("405,509 405,565") },
    { room = laboratory, 64, points("405,562 405,582") },
    { room = laboratory, 83, points("405,579 405,647") },
}, {
    { "stairs", 462, 400, text = "Sali" },
    { 10508, 405, 543, text = "Ras" },
    { "watch", 380, 612, text = "Atto", task = "brill" },
})

-- The Headmaster's Study and the rooms around it, above and below (308 and 309).
local above = drawing({ 578, 84, 404, 456 }, "stone", {
    { room = viewing, 38, points("618,438 618,297") },
    { room = viewing, 14, points("634,312 660,312") },
    { room = study, 18, points("725,252 784,252 784,371 665,371 665,252 727,252") },
    { room = study, 14, points("665,312 718,312") },
    { room = secrets, 14, points("727,252 727,220") },
    { room = secrets, 48, points("727,226 727,198") },
    { room = secrets, 70, points("723,202 723,87") },
    { room = secrets, 14, points("672,110 777,110") },
    { room = secrets, 14, points("672,144 777,144") },
    { room = secrets, 14, points("672,176 777,176") },
    { room = damned, 14, points("784,310 815,310") },
    { room = damned, 50, points("812,310 840,310") },
    { room = damned, 90, points("836,307 953,307") },
    { room = damned, 18, points("950,306 975,306") },
    { room = coven, 14, points("727,371 727,398") },
    { room = coven, 51, points("727,395 727,424") },
    { room = coven, 64, points("727,420 727,534") },
    { room = coven, 16, points("728,530 728,556") },
}, {
    { "door", 618, 420, text = "Viewing Room" },
    { "stairs", 712, 312, text = "Di sotto" },
    { 10901, 725, 150, text = "Polkelt" },
    { 11261, 888, 307, text = "Krastinov" },
    { 10505, 728, 470, text = "Malicia" },
})
local below = drawing({ 550, 22, 356, 358 }, "stone", {
    { room = study, 98, points("623,203 727,203") },
    { room = shadow, 14, points("674,156 674,140") },
    { room = shadow, 55, points("674,146 674,119") },
    { room = shadow, 22, points("674,122 674,108") },
    { room = shadow, 55, points("674,111 674,67") },
    { room = shadow, 14, points("674,70 674,54") },
    { room = shadow, 26, points("673,57 673,28") },
    { room = family, 14, points("724,201 742,201") },
    { room = family, 57, points("739,200 850,200") },
    { room = ravenian, 14, points("676,250 676,264") },
    { room = ravenian, 61, points("676,260 676,308") },
    { room = ravenian, 91, points("677,305 677,344") },
    { room = ravenian, 37, points("678,342 678,372") },
}, {
    { "stairs", 647, 203, text = "Sali" },
    { 1853, 700, 203, text = "Gandling" },
    { 10502, 674, 100, text = "Illucia" },
    { 10504, 790, 201, text = "Alexei" },
    { "watch", 832, 184, text = "Atto", task = "caer" },
    { 10507, 676, 325, text = "The Ravenian" },
})

-- WalkScholomance.lua takes them from here.
addon.ScholomanceMaps = {
    entry = entry,
    hall = hall,
    jandice = jandice,
    classes = classes,
    rattlegore = rattlegore,
    lab = lab,
    above = above,
    below = below,
}

add("scholomance", {
    about = "Una scuola di negromanti sotto Caer Darrow, piena di stanze strette. Si apre con la Skeleton Key. Per arrivare in fondo serve anche la Viewing Room Key, che lascia Rattlegore.",
    order = {
        14861,
        10506,
        10503,
        11622,
        14516,
        10433,
        10432,
        10508,
        16118,
        10505,
        11261,
        10901,
        10507,
        10504,
        10502,
        1853,
    },
    parts = {
        {
            "1 · Il ponte e la prima sala",
            "Dall'entrata vai dritto sul ponte, poi giù per le scale a sinistra. La porta è lì davanti.",
            "Il Blood Steward of Kirtonos è nella sala ai piedi delle scale: lascia il Blood of Innocents.",
            draw = entry,
        },
        {
            "2 · La sala grande e il bivio",
            "Nella sala grande, a destra c'è il balcone. Metti il sangue nel braciere e appare Kirtonos: è facoltativo.",
            "Tira i gruppi uno alla volta verso l'entrata: gli incantatori ne chiamano altri.",
            "Esci in fondo alla sala grande, poi a sinistra. Al bivio: a destra Jandice, dritto la Great Ossuary, a sinistra la porta chiusa.",
            draw = hall,
        },
        {
            "3 · Jandice Barov",
            "Le scale a destra del bivio scendono da lei. È facoltativa.",
            "Attraversa la sala: Jandice è nella stanza dal lato opposto.",
            draw = jandice,
        },
        {
            "4 · Great Ossuary e Viewing Room",
            "Attraversa la Great Ossuary: in fondo a sud le scale scendono da Rattlegore.",
            "Con la sua chiave torna al bivio e apri la porta chiusa a est: dopo la scalinata, a destra, c'è la Viewing Room.",
            "Marduk e Vectus sono facoltativi. Gli studenti sono neutrali: niente danni ad area, o si rivolta tutta la sala.",
            "In fondo alla sala, a destra, si va da Ras Frostwhisper. Le scale per la cripta sono sul lato est.",
            draw = classes,
        },
        {
            "5 · Rattlegore",
            "È sotto la Great Ossuary. Lascia la Viewing Room Key: chi la prende apre la porta chiusa.",
            "Se hai già la chiave, puoi saltarlo.",
            draw = rattlegore,
        },
        {
            "6 · Il laboratorio",
            "Ras Frostwhisper, facoltativo, è al centro della sala lunga.",
            "Per la cripta risali nella Viewing Room.",
            draw = lab,
        },
        {
            "7 · La cripta, piano di sopra",
            "Arrivando nello studio: a sinistra Polkelt, di fronte Krastinov, a destra Malicia.",
            "Il balcone gira tutto attorno. Libera ogni stanza prima del suo boss. L'ordine è libero.",
            "Nella stanza di Polkelt gli zombi esplodono: allontanatevi quando muoiono.",
            draw = above,
        },
        {
            "8 · La cripta, piano di sotto",
            "Scendi le scale dello studio: a sinistra Illucia, di fronte Alexei, a destra The Ravenian.",
            "Libera tutto prima di iniziare: The Ravenian spinge e Illucia fa scappare.",
            "Morto il sesto boss, Gandling appare al centro. Bevete prima di uscire dall'ultima stanza.",
            draw = below,
        },
    },
    tips = {
        "Quasi tutto è non morto: {Sacro|Holy} e scacciamento rendono molto.",
        "Aspetta le pattuglie: le stanze sono strette e piene.",
    },
    mobs = {
        { "Reanimated Corpse", "kill", "Si rialza dopo circa 10 secondi: finitelo di nuovo.", 10481 },
        {
            "Risen Aberration",
            "watch",
            "Immune a quasi tutte le magie: servono colpi fisici o {Sacro|Holy}.",
            "Spell_Shadow_AntiMagicShell",
        },
        { "Plagued Ghoul", "move", "Morendo lascia una nube di veleno: esci.", 16447 },
    },
    bosses = {
        [10506] = {
            "Boss evocato. Servono spalle al muro e chi toglie le maledizioni.",
            "wall",
            {
                0,
                "Maledizioni",
                "dispel",
                "Toglile in fretta da tank e guaritore.",
                "Spell_Shadow_CurseOfTounges",
            },
        },
        [14861] = {
            "Togli maledizioni e veleno dal tank.",
            "simple",
            { 3609, "Paralyzing Poison", "dispel", "Paralizza: toglilo per primo." },
            { 22371, "Curse of Impotence", "dispel", "Riduce danni magici e cure." },
        },
        [10503] = {
            "Si divide in copie identiche: trovate quella vera e colpitela.",
            "adds",
            { 17773, "Summon Illusions", "kill", "Colpite ad area: le copie hanno pochissima vita." },
            { 18647, "Banish", "watch", "Il tank sparisce per poco: calma con i danni." },
            { 8282, "Curse of Blood", "dispel", "Aumenta i danni subiti." },
        },
        [11622] = {
            "Colpisce solo da vicino: spalle al muro.",
            "wall",
            { 18945, "Knock Away", "tank", "Lancia via il tank." },
            { 11876, "War Stomp", "range", "Stordisce chi è vicino." },
            steps = {
                "Uccidete prima lo scheletro che lo accompagna.",
                "Tank con le spalle al muro, distanza lontana.",
                "Raccogliete la Viewing Room Key: senza non si prosegue.",
            },
        },
        [10433] = {
            "Tienilo girato di spalle al gruppo.",
            "cleave",
            { 11609, "Cleave", "face", "Davanti solo il tank." },
            { 17695, "Defiling Aura", "heal", "Danno continuo a chi è vicino." },
            { 12040, "Shadow Shield", "dispel", "Lo scudo assorbe i danni." },
        },
        [10432] = {
            "Fuoco ad area: spostatevi.",
            "range",
            { 10216, "Flamestrike", "move", "Esci dal fuoco a terra." },
            { 13021, "Blast Wave", "range", "Brucia e rallenta chi è vicino." },
        },
        [10508] = {
            "State larghi e lontani: fa scappare e congela.",
            "range",
            { 8398, "Frostbolt Volley", "heal", "Gelo su tutto il gruppo." },
            { 18099, "Chill Nova", "range", "Colpisce chi è vicino." },
            { 6215, "Fear", "watch", "Libera la sala prima di iniziare." },
            { 16350, "Freeze", "dispel", "Congela un giocatore." },
        },
        [10505] = {
            "Interrompi le cure e togli la malattia d'ombra.",
            "interrupt",
            { 6064, "Heal", "interrupt", "Mai lasciarla finire." },
            { 25311, "Corruption", "dispel", "Dissolvi il danno nel tempo." },
            { 6146, "Slow", "dispel", "Rallenta il tank." },
        },
        [11261] = {
            "Dal 50% attacca più in fretta: tieni le difese per allora.",
            "simple",
            { 11574, "Rend", "heal", "Sanguinamento sul tank." },
            { 11130, "Knock Away", "tank", "Spalle al muro." },
            steps = {
                "Tenete stordimenti e difese per l'ultimo 50%.",
                "Chi è a distanza resta lontano: da infuriato uccide in uno o due colpi.",
                "Dal 50% tutti i danni al massimo.",
            },
            mistakes = { "Superare la minaccia del tank: chi ha poca {armatura|Armor} muore subito." },
        },
        [10901] = {
            "Infetta i giocatori: chi è colpito si allontana.",
            "spread",
            { 3586, "Volatile Infection", "spread", "Ferisce anche chi sta vicino." },
            { 5413, "Noxious Catalyst", "dispel", "Aumenta i danni di malattia." },
            { 8245, "Corrosive Acid", "face", "Davanti solo il tank." },
        },
        [10507] = {
            "Colpi frontali e spinte: girato e spalle al muro.",
            "wall",
            { 20569, "Cleave", "face", "Davanti solo il tank." },
            { 25174, "Sundering Cleave", "tank", "Riduce molto l'{armatura|Armor}." },
            { 5568, "Trample", "range", "Danno a chi è vicino." },
        },
        [10504] = {
            "Uccidi i due scheletri, poi lui.",
            "adds",
            { 17820, "Veil of Shadow", "dispel", "Riduce le cure: togli subito la maledizione." },
            { 28340, "Unholy Aura", "range", "Danno a chi gli sta vicino." },
            { 25309, "Immolate", "dispel", "Danno di fuoco nel tempo." },
            steps = {
                "Bloccate almeno uno dei due scheletri: un {sacerdote|Priest} può incatenarlo.",
                "Se sono bloccati, tutti su Alexei. Altrimenti prima loro.",
                "Un giocatore pensa solo a togliere Veil of Shadow.",
            },
            mistakes = { "Curare forte il tank con la maledizione addosso: metà della cura va persa." },
        },
        [10502] = {
            "Interrompi e tieni pronto un controllo per il compagno dominato.",
            "interrupt",
            { 14515, "Dominate Mind", "control", "Blocca il compagno, non ucciderlo." },
            { 12528, "Silence", "watch", "Zittisce il guaritore." },
            { 6215, "Fear", "watch", "Fa scappare un giocatore." },
        },
        [1853] = {
            "Manda a turno i giocatori in una stanza chiusa: uccidi i nemici ed esci.",
            "interrupt",
            { 25346, "Arcane Missiles", "interrupt", "Interrompi più lanci che puoi." },
            {
                0,
                "Portale",
                "kill",
                "Libera la stanza in fretta e torna al centro.",
                "Spell_Arcane_PortalUnderCity",
            },
            { 18702, "Curse of the Darkmaster", "dispel", "Togli la maledizione." },
            { 12040, "Shadow Shield", "watch", "Assorbe i danni." },
            steps = {
                "Entrate con mana pieno e decidete chi cura se il guaritore viene spedito via.",
                "Tenete Gandling al centro, a uguale distanza dalle stanze.",
                "Chi finisce in una stanza uccide i nemici deboli, apre la porta e torna.",
                "Se parte il tank, fermate i danni finché ritorna.",
            },
            mistakes = { "Rallentare le uccisioni nella stanza: il gruppo resta in quattro troppo a lungo." },
            draw = {
                ground = "stone",
                height = 230,
                shapes = {
                    { "area", 0.42, 0.44, 200, 180, "stone" },
                    { "arrow", 0.68, 0.24, 40, 40, "danger" },
                    { "arrow", 0.68, 0.64, 40, 40, "safe", true },
                },
                tokens = {
                    { "tank", 0.29, 0.42 },
                    { "melee", 0.55, 0.42, "interrupt" },
                    { "healer", 0.42, 0.78 },
                    { "ranged", 0.24, 0.78 },
                    { "door", 0.88, 0.22, text = "Nella stanza", color = "danger" },
                    { "kill", 0.88, 0.62, text = "Uccidi e torna", color = "danger" },
                },
                boss = 0.42,
                bossY = 0.4,
            },
        },
        [14516] = {
            "Si evoca per la missione della cavalcatura, dopo gli spiriti. Giralo lontano dal gruppo.",
            "cleave",
            {
                0,
                "Ondate di spiriti",
                "kill",
                "Uccidili tutti prima che arrivi il cavaliere.",
                "Spell_Shadow_AntiShadow",
            },
            { 7645, "Dominate Mind", "control", "Controlla un compagno: tienilo fermo senza ucciderlo." },
            { 15284, "Cleave", "face", "Davanti solo il tank." },
            { 17393, "Shadow Bolt", "heal", "Danni d'ombra su un bersaglio." },
        },
        [16118] = {
            "Si evoca con il Brazier nella stanza di Ras Frostwhisper. Raccogli i servitori.",
            "adds",
            { 27687, "Bone Minions", "tank", "Molti scheletri: il tank li raccoglie, poi danni ad area." },
            { 27695, "Bone Mages", "kill", "Lanciano magie: uccidili presto." },
            { 27688, "Bone Shield", "watch", "Assorbe i danni: continua a colpire." },
            { 20741, "Shadow Bolt Volley", "heal", "Colpisce tutto il gruppo." },
            { 8269, "Enrage", "heal", "Colpisce più forte nel finale." },
        },
    },
})
