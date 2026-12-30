local _, addon = ...
local add = addon.DungeonGuideContent.add

-- Complete guide of Maraudon. Format in GuideSunkenTemple.lua. The maps are floor
-- plans (DungeonPlans in GuideContents.lua) in pixels of the client's maps of the
-- two floors, 280 and 281; WalkMaraudon.lua uses the same ones.
local drawing, points = addon.DungeonPlans.drawing, addon.DungeonPlans.points

local cavern, hollow = "Foulspore Cavern", "The Noxious Hollow"
local grotto, seat, poison = "The Wicked Grotto", "Vyletongue Seat", "Poison Falls"
local earth, grave = "Earth Song Falls", "Zaetar's Grave"

local caves = drawing({ 124, 26, 672, 604 }, "cave", {
    -- The orange side: from the portal around the big cave, then the pool of Noxxion.
    { room = cavern, 18, points("622,186 615,166 612,146") },
    { room = cavern, 34, points("620,132 602,138 575,146") },
    { room = cavern, 26, points("575,146 548,168 520,186 487,209 452,240 418,275 411,290 418,307 436,316") },
    { room = cavern, 24, points("436,316 462,314 483,302") },
    { room = cavern, 46, points("395,240 418,252") },
    { room = cavern, 64, points("482,284 530,246") },
    { room = cavern, 30, points("536,228 508,222 488,206 471,188 466,172 471,150") },
    { room = cavern, 24, points("482,164 516,158 540,152") },
    { room = hollow, 34, points("474,150 449,130 430,112") },
    { room = hollow, 76, points("370,72 388,96 392,120") },
    { room = hollow, 46, points("376,118 372,176") },
    { room = hollow, 40, points("400,120 420,152 394,176") },
    { tint = "slime", over = true, 52, points("362,66") },
    -- Down to Razorlash in the far west.
    { room = cavern, 24, points("364,180 354,204 338,239 326,262 305,264 259,244 215,238 180,228") },
    { room = cavern, 48, points("163,226") },
    { room = cavern, 24, points("200,238 213,254 216,274 214,296 226,308 260,296 290,294 338,294") },
    -- Along the edge of the Poison Falls.
    { tint = "slime", 40, points("158,392 214,392 246,374 270,360 326,364") },
    { tint = "slime", 26, points("326,372 350,394 378,392") },
    { tint = "slime", 62, points("228,428 254,436") },
    { tint = "slime", 30, points("240,440 244,500 246,560") },
    { tint = "slime", 38, points("254,602") },
    { room = poison, 30, points("338,294 374,314 394,342 412,366 416,384 402,401 382,416 362,440") },
    { room = poison, 24, points("362,440 346,446 314,437 292,444 270,464 250,493") },
    { room = poison, 22, points("196,440 222,452") },
    { room = poison, 20, points("216,419") },
    { room = poison, 20, points("258,421") },
    -- The purple side: always on the upper path.
    { room = grotto, 26, points("768,438 762,420 750,418 719,432 708,430 692,412 672,400") },
    { room = grotto, 50, points("660,412 652,440 680,470 700,440") },
    { room = grotto, 22, points("672,400 638,392 620,383 604,364 590,354") },
    { room = grotto, 38, points("582,328 556,326 530,332") },
    { room = grotto, 50, points("508,342 508,372") },
    { room = grotto, 26, points("508,372 501,410 496,436 492,507 487,544 478,562 454,575 384,578") },
    { room = grotto, 40, points("576,400 552,416") },
    { room = grotto, 30, points("552,416 558,446 590,450 606,478") },
    { room = grotto, 52, points("514,520 516,556") },
    { room = grotto, 32, points("520,570 534,596 560,622") },
    -- Vyletongue Seat, over its pool.
    { tint = "lake", 34, points("346,552 398,556") },
    { tint = "lake", 32, points("358,560 362,604") },
    { room = seat, 22, points("384,578 362,556 364,534 408,532 414,520 392,508 380,492") },
    { room = seat, 32, points("378,472") },
    { room = seat, 26, points("384,502 336,510 320,522 313,534 310,569 303,592 288,598") },
    { room = grotto, 20, points("288,598 268,586 262,566 268,536 262,514 250,493") },
}, {
    { "door", 622, 184, text = "Arancione", color = "fire" },
    { 13282, 362, 64, text = "Noxxion" },
    { 12258, 163, 226, text = "Razorlash" },
    { 12237, 258, 416, text = "Meshlok" },
    { "door", 766, 438, text = "Viola" },
    { 12236, 378, 468, text = "Vyletongue" },
    { "stairs", 178, 396, text = "Celebras", task = 12225 },
})

local river = {
    { 32, points("284,156 285,214") },
    { 22, points("226,193 270,187") },
    { room = earth, 38, points("250,252 262,238 306,238 318,254") },
    { tint = "lake", over = true, 18, points("284,152 285,230") },
    { tint = "lake", over = true, 12, points("224,193 280,186") },
    { tint = "lake", over = true, 18, points("258,240 310,240") },
}
local pool = drawing({ 116, 8, 330, 256 }, "cave", {
    { 18, points("292,28 275,36 256,54 248,70") },
    { 42, points("246,80 246,118") },
    { tint = "slime", over = true, 34, points("246,82 246,116") },
    { 42, points("238,132 238,158") },
    { 32, points("250,140 272,166") },
    unpack(river),
}, {
    { "arrow", 292, 28, text = "Arrivo" },
    { 12225, 246, 92, text = "Celebras" },
    { "stairs", 280, 236, text = "Salto" },
})

-- Ramp 1 climbs back over itself: at its top the way down to Gizlock and, on the
-- other side, the fork: up to Landslide or down to the princess.
local ramps = {
    { 22, points("320,406 338,406 352,391 364,384 382,387 408,400 424,404 442,401 454,390 455,376 444,372") },
    { 20, points("444,372 430,383 416,390 409,416 400,421 384,417") },
    { 22, points("384,417 368,397 366,382 379,365 398,355") },
    { 42, points("413,336") },
    { 24, points("384,417 409,434 432,453 456,448 461,466 456,484 441,498") },
}
local lake = {
    { room = earth, 74, points("272,284 302,284") },
    { room = earth, 78, points("264,316 322,318") },
    { room = earth, 34, points("262,340 254,372") },
    { room = earth, 62, points("290,346 322,344") },
    { room = earth, 40, points("304,366 316,398") },
    { tint = "lake", over = true, 46, points("286,270 284,290 300,318 306,344") },
    { tint = "lake", over = true, 24, points("258,316 262,344") },
}
local gizlock = {
    { 18, points("424,384 434,374 449,348 458,339") },
    { 34, points("480,342 510,340 528,346") },
    { 24, points("532,348 539,362 538,384 526,388 498,381 490,388 490,403 500,412 538,408 539,428") },
    { 34, points("522,444 536,440") },
}
local island = {
    { room = grave, 104, points("254,524") },
    { room = grave, 46, points("250,484 232,502 222,524 230,556 256,574 286,560") },
    { room = grave, 34, points("326,502 392,502") },
    { room = grave, 38, points("334,554 372,560 424,546") },
    { room = grave, 54, points("478,538 506,536") },
    { room = grave, 24, points("506,544 556,546") },
    { tint = "lake", over = true, 26, points("250,484 230,502 220,524 228,554 256,574 290,562 298,540") },
    { tint = "lake", over = true, 22, points("324,500 392,500") },
    { tint = "lake", over = true, 24, points("300,552 334,556 372,562 424,550") },
    { tint = "lake", over = true, 38, points("480,538 506,536") },
    { tint = "lake", over = true, 12, points("506,544 552,546") },
    { room = grave, 26, points("284,522 318,520 361,526 392,520 421,507 446,500 490,498") },
    { room = grave, 20, points("442,506 446,560 456,600") },
}
local function join(...)
    local strokes = {}
    for _, list in ipairs({ ... }) do
        for _, stroke in ipairs(list) do
            strokes[#strokes + 1] = stroke
        end
    end
    return strokes
end

local falls = drawing({ 200, 222, 384, 266 }, "cave", join(river, lake, ramps, gizlock), {
    { "stairs", 280, 246, text = "Cascata" },
    { "stairs", 352, 391, text = "Rampa" },
    { "move", 384, 417, text = "Bivio" },
    { 13601, 536, 436, text = "Gizlock" },
    { 12203, 413, 326, text = "Landslide" },
    { "arrow", 460, 456, text = "In fondo", task = 12201 },
})
local princess = drawing({ 184, 300, 384, 296 }, "cave", join(ramps, island), {
    { "move", 384, 417, text = "Bivio" },
    { 12203, 413, 330, text = "Landslide" },
    { 12201, 256, 520, text = "Theradras" },
    { 13596, 413, 548, text = "Rotgrip" },
})

-- Before the walks are read.
addon.MaraudonMaps = { caves = caves, pool = pool, falls = falls, princess = princess }

add("maraudon", {
    about = "Grotte grandi con due ingressi e una terza strada più breve. Il giro completo è lungo: con lo Scepter of Celebras si arriva direttamente alla parte finale. Seguimi, dentro il dungeon, vi chiede da che parte siete entrati.",
    order = { 13282, 12258, 12236, 12237, 12225, 13601, 12203, 12201, 13596 },
    parts = {
        {
            "1 · I due lati",
            "Superate le grotte esterne la strada si divide: a destra i cristalli arancioni, per Noxxion; a sinistra quelli viola, per Vyletongue.",
            "Lato arancione: girate attorno alla grande grotta, poi la pozza di Noxxion a nord e Razorlash in fondo a ovest.",
            "Lato viola: restate in alto, senza scendere le rampe, fino a Vyletongue Seat.",
            "I due lati si uniscono alle Poison Falls. Lì gira Meshlok, raro. Dal bordo a ovest si salta giù, da Celebras.",
            "Il salto è senza ritorno: prima finite l'altro lato, se vi serve.",
            "Morto Celebras fate la sua missione: lo Scepter of Celebras vi risparmia tutto questo la prossima volta.",
            draw = caves,
        },
        {
            "2 · Celebras",
            "Si atterra nella sua grotta. Dopo di lui l'acqua porta alla cascata: si salta di nuovo.",
            "Con lo scettro si arriva direttamente alla cascata.",
            draw = pool,
        },
        {
            "3 · Earth Song Falls",
            "Dalla cascata andate a sud, nella grotta, e salite la prima rampa.",
            "In cima una strada scende a est da Gizlock.",
            "La seconda rampa porta al bivio, oltre il ponte: a destra Landslide, nel punto più alto, a sinistra Princess Theradras.",
            draw = falls,
        },
        {
            "4 · Zaetar's Grave",
            "Dal bivio scendete a sud, poi a ovest fino alla principessa.",
            "Rotgrip nuota sotto il suo ponte: morta lei, saltate in acqua. Prima uccidete le idre.",
            "Da Rotgrip si arriva a Gizlock anche a nuoto: la pozza di fronte alla principessa, poi la rampa.",
            draw = princess,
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
                "Guaritori e distanza alla massima portata: Dust Field non li raggiunge.",
                "Durante Dust Field la mischia viene spinta via: aspettate e tornate insieme.",
                "Chi può toglie la paura al tank per primo.",
            },
            tank = "Portala in fondo alla piattaforma, contro la parete.",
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
