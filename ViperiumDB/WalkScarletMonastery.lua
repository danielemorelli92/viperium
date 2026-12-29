local _, addon = ...
-- The ways through the four wings of the Scarlet Monastery for the window that
-- follows the group. Format in WalkSunkenTemple.lua. The maps are floor plans in
-- pixels of the client's own, uiMapID 302 to 305 (DungeonPlans in GuideContents.lua),
-- so are the ways; the guides show them too.
--
-- The wings are one instance for the client: DungeonLootModel tells them apart. The
-- rooms are the names of its building data; none was seen in the game yet. The
-- first hall of each wing has no name.
local guides, walks = addon.DungeonGuideContent.entries, addon.DungeonWalkData
local Plans = addon.DungeonPlans

-- The guide of a wing shows its way as one part with the map.
local function part(key, map)
    local text = { "Il percorso", draw = map }
    for _, line in ipairs(guides[key].route) do
        text[#text + 1] = line
    end
    guides[key].parts, guides[key].route = { text }, nil
end

local hearts = { 1113, "20 Heart of Zeal dai nemici Scarlet" }
local key = 7146

-- Graveyard ------------------------------------------------------------------

local atonement, cloister, tomb = "Chamber of Atonement", "Forlorn Cloister", "Honor's Tomb"
local graveyard = Plans.drawing({ 160, 235, 720, 360 }, "stone", {
    { 14, 845, 553, 834, 545, 830, 528, 765, 528 },
    { 20, 760, 430, 760, 546 },
    { 14, 762, 437, 738, 437 },
    { 28, 682, 382, 682, 456, room = atonement },
    { 28, 725, 382, 725, 456, room = atonement },
    { 24, 667, 397, 743, 397, room = atonement },
    { 24, 667, 437, 743, 437, room = atonement },
    { 14, 672, 398, 648, 398 },
    { 20, 646, 356, 646, 418 },
    { 13, 648, 377, 560, 377 },
    { 203, 297, 376, 443, 376, room = cloister },
    { 57, 237, 304, 300, 304, room = cloister },
    { 57, 237, 449, 300, 449, room = cloister },
    { 172, 440, 376, 535, 376, room = cloister },
    { 104, 532, 377, 567, 377, room = cloister },
    { 44, 298, 376, 400, 376, tint = "path", over = true },
    { 24, 400, 377, 567, 377, tint = "path", over = true },
    { 16, 208, 345, 286, 345, room = tomb },
    { 24, 208, 402, 286, 402, room = tomb },
    { 14, 218, 340, 218, 410, room = tomb },
    { 14, 272, 340, 272, 410, room = tomb },
    { 12, 215, 377, 300, 377, room = tomb },
    { 24, 242, 377, room = tomb },
}, {
    { 3983, 725, 396, text = "Vishas" },
    { 4543, 248, 390, text = "Thalnos" },
    { 6488, 208, 302, text = "Champion" },
    { 6489, 440, 432, text = "Ironspine" },
    { 6490, 292, 462, text = "Azshir" },
    { "door", 843, 552, text = "Entrata" },
})
part("scarletGraveyard", graveyard)

walks.scarletGraveyard = {
    known = { atonement, cloister, tomb },
    steps = {
        {
            id = "vishas",
            title = "Interrogator Vishas",
            level = "graveyard",
            bosses = { { 3983, 444, name = "Interrogator Vishas" } },
            rooms = { atonement },
            quests = { hearts },
            way = { "Segui il corridoio, prima sala" },
            path = { { 843, 552, 834, 545, 830, 528, 760, 528, 760, 437, 727, 437, 725, 408 } },
            tip = "Vorrel Sengutz, nella sala di Vishas, dà la missione Vorrel's Revenge.",
        },
        {
            id = "rares",
            title = "I tre rari",
            level = "graveyard",
            optional = true,
            list = true,
            during = { "thalnos" },
            aside = "I rari del cimitero",
            bosses = {
                { 6489, name = "Ironspine" },
                { 6490, name = "Azshir the Sleepless" },
                { 6488, name = "Fallen Champion" },
            },
            way = { "Fra le tombe. Clicca chi è morto", [cloister] = "Fra le tombe. Clicca chi è morto" },
            path = { { 560, 377, 500, 395, 430, 430, 425, 455, 330, 458, 262, 462 } },
            tip = "Non ci sono mai tutti e tre: finito il giro, «Fatto».",
        },
        {
            id = "thalnos",
            title = "Bloodmage Thalnos",
            level = "graveyard",
            leaves = { "vishas" },
            bosses = { { 4543, 445, 2779, 2818, name = "Bloodmage Thalnos" } },
            rooms = { tomb },
            way = {
                "Attraversa il cimitero, cripta a ovest",
                [cloister] = "La cripta è in fondo, a ovest",
            },
            path = {
                { 725, 397, 646, 397, 646, 377, 560, 377, 400, 377, 300, 377, 256, 377 },
                [cloister] = { 560, 377, 400, 377, 300, 377, 256, 377 },
            },
        },
    },
    levels = { graveyard = Plans.map(graveyard) },
}
Plans.place(walks.scarletGraveyard)

-- Library --------------------------------------------------------------------

local huntsman, gallery, athenaeum = "Huntsman's Cloister", "Gallery of Treasures", "Athenaeum"
local library = Plans.drawing({ 86, 65, 835, 580 }, "stone", {
    { 14, 130, 163, 147, 160, 148, 118, 205, 118 },
    { 34, 205, 84, 205, 368 },
    { 16, 205, 333, 250, 333 },
    { 156, 240, 400, 400, 400, room = huntsman },
    { 98, 270, 400, 370, 400, tint = "hall", over = true },
    { 14, 308, 470, 308, 530 },
    { 74, 262, 563, 332, 563 },
    { 14, 395, 411, 445, 411 },
    { 34, 453, 230, 453, 455 },
    { 34, 383, 270, 415, 270 },
    { 10, 412, 270, 440, 270 },
    { 12, 465, 268, 500, 266 },
    { 66, 527, 92, 527, 310, room = gallery },
    { 38, 436, 131, 474, 131, room = gallery },
    { 10, 470, 131, 500, 131, room = gallery },
    { 38, 436, 200, 474, 200, room = gallery },
    { 10, 470, 200, 500, 200, room = gallery },
    { 12, 555, 131, 580, 131 },
    { 104, 576, 131, 674, 131 },
    { 12, 670, 131, 692, 131 },
    { 104, 688, 131, 785, 131 },
    { 12, 780, 131, 805, 131 },
    { 74, 837, 90, 837, 308, room = athenaeum },
    { 12, 837, 300, 837, 326, room = athenaeum },
    { 104, 837, 320, 837, 418, room = athenaeum },
    { 14, 837, 412, 837, 440, room = athenaeum },
    { 130, 835, 499, room = athenaeum },
}, {
    { 3974, 297, 562, text = "Loksey" },
    { 6487, 835, 497, text = "Doan" },
    { "door", 132, 163, text = "Entrata" },
})
part("scarletLibrary", library)

-- The two side rooms with the books of the quests.
local function books(from)
    local signs = {
        { "ring", 456, 200, 44, 44, "gold" },
        { "ring", 837, 112, 44, 44, "gold" },
    }
    return { unpack(signs, from) }
end

walks.scarletLibrary = {
    known = { huntsman, gallery, athenaeum },
    ending = "Con la Scarlet Key si aprono Armory e Cathedral, dalla sala d'ingresso.",
    steps = {
        {
            id = "loksey",
            title = "Houndmaster Loksey",
            level = "library",
            bosses = { { 3974, 446, name = "Houndmaster Loksey" } },
            rooms = { huntsman },
            quests = { { 1048, "sconfiggi Houndmaster Loksey" }, hearts },
            way = {
                "Segui il corridoio fino al cortile",
                [huntsman] = "Nel cortile piccolo, a sud",
                [gallery] = "Torna al cortile, poi a sud",
                [athenaeum] = "Torna al cortile, poi a sud",
            },
            path = {
                { 132, 163, 147, 160, 148, 118, 205, 118, 205, 333, 250, 334 },
                [huntsman] = { 250, 334, 256, 462, 307, 464, 308, 530, 299, 550 },
                [gallery] = {
                    527,
                    200,
                    524,
                    265,
                    455,
                    268,
                    453,
                    411,
                    392,
                    411,
                    340,
                    455,
                    308,
                    464,
                    308,
                    530,
                    299,
                    550,
                },
                [athenaeum] = { 837, 200, 837, 131, 524, 131, 524, 265, 455, 268, 453, 411, 392, 411 },
            },
        },
        {
            id = "doan",
            title = "Arcanist Doan",
            level = "library",
            bosses = { { 6487, 447, name = "Arcanist Doan" } },
            rooms = { athenaeum },
            quests = {
                { 1160, "Beginnings of the Undead Threat: prima stanza segnata" },
                { 1049, "Compendium of the Fallen: seconda stanza segnata" },
                { 1951, "Rituals of Power: seconda stanza segnata" },
                hearts,
            },
            way = {
                "Esci a est e segui i corridoi",
                [huntsman] = "Esci a est e segui i corridoi",
                [gallery] = "Avanti a nord, poi a est",
                [athenaeum] = "In fondo a sud, nella sala rotonda",
            },
            path = {
                {
                    299,
                    550,
                    308,
                    530,
                    308,
                    464,
                    340,
                    455,
                    392,
                    411,
                    453,
                    411,
                    455,
                    268,
                    524,
                    265,
                    524,
                    131,
                    837,
                    131,
                    837,
                    480,
                },
                [gallery] = { 524, 200, 524, 131, 837, 131, 837, 480 },
                [athenaeum] = { 837, 200, 837, 480 },
            },
            signs = { books(1), [athenaeum] = books(2) },
            tip = "A metà vita prepara Detonation: tutti ai bordi o dietro un pilastro.",
        },
        {
            id = "key",
            title = "The Scarlet Key",
            level = "library",
            bosses = { { "key", item = key } },
            way = { "Nel forziere, dietro Arcanist Doan" },
            signs = { { { "ring", 835, 545, 50, 50, "gold" } } },
            tip = "Apre Armory e Cathedral: prendetela tutti.",
        },
    },
    levels = { library = Plans.map(library) },
}
Plans.place(walks.scarletLibrary)

-- Armory ---------------------------------------------------------------------

local training, footman = "Training Grounds", "Footman's Armory"
local crusader, champions = "Crusader's Armory", "Hall of Champions"
local armory = Plans.drawing({ 425, 20, 575, 655 }, "stone", {
    { 22, 595, 629, 652, 629 },
    { 14, 634, 622, 634, 600 },
    { 86, 673, 480, 673, 604, room = training },
    { 14, 677, 486, 677, 434 },
    { 66, 729, 322, 729, 436, room = footman },
    { 32, 668, 421, 700, 421, room = footman },
    { 32, 758, 337, 796, 337, room = footman },
    { 16, 731, 357, tint = "dark", over = true },
    { 16, 731, 401, tint = "dark", over = true },
    { 14, 783, 328, 783, 264 },
    { 66, 729, 158, 729, 274, room = crusader },
    { 32, 758, 258, 796, 258, room = crusader },
    { 32, 664, 173, 700, 173, room = crusader },
    { 16, 731, 194, tint = "dark", over = true },
    { 16, 731, 237, tint = "dark", over = true },
    { 14, 677, 164, 677, 135 },
    { 20, 660, 134, 812, 134 },
    { 14, 788, 130, 788, 100 },
    { 74, 788, 70, room = champions },
}, {
    { 3975, 788, 68, text = "Herod" },
    { "door", 608, 630, text = "Entrata" },
})
part("scarletArmory", armory)

local toHerod = {
    { 608, 630 },
    { 634, 624 },
    { 636, 598 },
    { 672, 518 },
    { 677, 480 },
    { 677, 432 },
    { 690, 419 },
    { 712, 384 },
    { 748, 376 },
    { 762, 340 },
    { 783, 330 },
    { 783, 262 },
    { 716, 257 },
    { 708, 230 },
    { 748, 212 },
    { 748, 182 },
    { 736, 173 },
    { 677, 172 },
    { 677, 136 },
    { 788, 134 },
    { 788, 86 },
}
-- The rest of the way from one of its corners.
local function from(corner)
    local path = {}
    for index = corner, #toHerod do
        path[#path + 1], path[#path + 2] = toHerod[index][1], toHerod[index][2]
    end
    return path
end

walks.scarletArmory = {
    known = { training, footman, crusader, champions },
    ending = "Arrivano più di 20 reclute: restate uniti e usate gli attacchi ad area.",
    steps = {
        {
            id = "herod",
            title = "Herod",
            level = "armory",
            bosses = { { 3975, 448, name = "Herod" } },
            rooms = { champions },
            quests = { { 1048, "sconfiggi Herod" }, hearts },
            way = {
                "Una sola strada, fino alla sala rotonda",
                [training] = "Attraversa il cortile, esci a nord",
                [footman] = "Attraversa la sala, poi a nord",
                [crusader] = "Attraversa la sala, poi a nord",
            },
            path = { from(1), [training] = from(3), [footman] = from(7), [crusader] = from(12) },
            tip = "Quando gira su sé stesso scappate tutti, anche il tank. Chi attacca a distanza stia sulle scale.",
        },
    },
    levels = { armory = Plans.map(armory) },
}
Plans.place(walks.scarletArmory)

-- Cathedral ------------------------------------------------------------------

local gardens, chapel = "Chapel Gardens", "Crusader's Chapel"
local cathedral = Plans.drawing({ 245, 72, 500, 588 }, "stone", {
    { 14, 622, 614, 604, 608, 600, 585 },
    { 18, 478, 583, 618, 583 },
    { 14, 492, 583, 492, 556 },
    { 122, 492, 452, 492, 562, room = gardens },
    { 172, 492, 325, 492, 430, room = gardens },
    { 14, 520, 424, 520, 458, room = gardens },
    { 14, 464, 424, 464, 458, room = gardens },
    { 60, 492, 390, tint = "water", over = true },
    { 28, 492, 395, 492, 506, tint = "water", over = true },
    { 40, 492, 292, 492, 330 },
    { 88, 490, 212, 490, 298, room = chapel },
    { 38, 398, 198, 585, 198, room = chapel },
    { 84, 490, 155, 490, 200, room = chapel },
    { 13, 408, 158, 408, 184 },
    { 13, 434, 158, 434, 184 },
    { 11, 492, 158, 492, 125, room = chapel },
    { 40, 493, 109, room = chapel },
    { 22, 544, 163, 582, 163 },
    { 9, 573, 166, 573, 184 },
}, {
    { 3976, 489, 190, text = "Mograine" },
    { 3977, 493, 110, text = "Whitemane" },
    { 4542, 566, 160, text = "Fairbanks" },
    { "door", 620, 613, text = "Entrata" },
})
part("scarletCathedral", cathedral)

local toChapel = {
    620,
    613,
    604,
    608,
    600,
    585,
    492,
    582,
    492,
    556,
    526,
    535,
    521,
    480,
    520,
    424,
    552,
    408,
    555,
    385,
    545,
    350,
    505,
    330,
    492,
    306,
}

walks.scarletCathedral = {
    known = { gardens, chapel },
    steps = {
        {
            id = "fairbanks",
            title = "High Inquisitor Fairbanks",
            level = "cathedral",
            optional = true,
            during = { "mograine" },
            aside = "Fairbanks: stanza segreta",
            bosses = { { 4542, 449, name = "High Inquisitor Fairbanks" } },
            way = {
                "Lato destro: la torcia apre la porta",
                [gardens] = "Entra nella cappella, poi a destra",
            },
            path = {
                { 492, 306, 505, 280, 530, 215, 566, 204, 573, 182, 570, 166 },
                [gardens] = toChapel,
            },
            tip = "La torcia al muro apre la porta. Lui sembra morto finché non lo toccate.",
        },
        {
            id = "mograine",
            title = "Mograine e Whitemane",
            level = "cathedral",
            -- One encounter for the client: it ends when both are dead.
            bosses = {
                { 3976, 450, name = "Scarlet Commander Mograine" },
                { 3977, name = "High Inquisitor Whitemane" },
            },
            proves = { "mograine" },
            quests = { { 1048, "sconfiggi Mograine e Whitemane" }, hearts },
            way = {
                "Attraversa il cortile, poi la cappella",
                [chapel] = "Svuotala tutta, poi tira Mograine",
            },
            path = { toChapel },
            tip = "Morto lui arriva Whitemane: vi addormenta e lo resuscita. Poi uccidete lei e interrompete le cure.",
        },
    },
    levels = { cathedral = Plans.map(cathedral) },
}

walks.scarletCathedral.back = { portal = { "cathedral", 620, 613 } }
Plans.place(walks.scarletCathedral)
