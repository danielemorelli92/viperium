local _, addon = ...
-- The way through Gnomeregan for the window that follows the group. Format in
-- WalkSunkenTemple.lua. North is up.
--
-- "The Hall of Gears" is also the ledge above it, on the way to Grubbis: until
-- he is dead the group is taken to be up there. The elevator joins two floors
-- called "Engineering Labs": the map is the upper one. The Clean Zone opens off the
-- south-west of the ledge and goes down to The Dormitory, which has a door to the
-- south of the hall.
local run, gears, bay = "The Clockwerk Run", "The Hall of Gears", "Launch Bay"
local clean, dorm = "The Clean Zone", "The Dormitory"
local labs, court = "Engineering Labs", "Tinkers' Court"

-- The maps are floor plans in the pixels of the client's own maps (uiMapID 226 to
-- 229), and
-- the ways are in the same pixels (DungeonPlans in GuideContents.lua).
local drawing, map = addon.DungeonPlans.drawing, addon.DungeonPlans.map

-- Points of a path one after the other.
local function join(...)
    local path = {}
    for _, points in ipairs({ ... }) do
        for _, value in ipairs(points) do
            path[#path + 1] = value
        end
    end
    return path
end

local top = drawing({ 285, 160, 580, 470 }, "stone", {
    { 24, 643, 180, 628, 225, 585, 275, room = run },
    { 24, 585, 275, 585, 385, 545, 422, 455, 422, 410, 380, 410, 300, room = gears },
    { 20, 470, 246, 535, 246, room = gears },
    { 12, 535, 246, 585, 285, room = gears },
    { 9, 412, 322, 465, 330, room = gears },
    { 16, 462, 330, 533, 330, room = gears },
    { 20, 495, 300, 495, 372, room = gears },
    { 32, 574, 395, 605, 442, 650, 472, 745, 462, room = gears },
    { 52, 768, 452, 796, 440 },
    { 52, 768, 452 },
    { 52, 796, 440 },
    { 16, 762, 440, 758, 402, 778, 384 },
    { 16, 778, 470, 792, 508 },
    { 17, 437, 400, 410, 426, 380, 398, 352, 404, 352, 430, room = clean },
    { 17, 410, 426, 433, 455, 418, 492, 378, 455, 338, 500, 437, 590, room = clean },
    { 40, 437, 588, 492, 588, room = dorm },
}, {
    { "door", 643, 185, text = "Entrata" },
    { "watch", 566, 332, text = "Salto", number = 1 },
    { "watch", 412, 480, text = "Clean Zone", number = 2 },
    { 7361, 780, 446, text = "Grubbis" },
})

local hall = drawing({ 85, 190, 815, 425 }, "stone", {
    { 206, 760, 307, room = gears },
    { 38, 665, 308, 585, 310, 550, 335, 540, 400, 520, 440, 490, 458, 370, 458 },
    { 68, 396, 456, 438, 456 },
    { 38, ring = { 245, 450, 124 }, room = bay },
    { 26, 130, 432, 220, 450, room = bay },
    { 66, 245, 452, room = bay },
    { 16, 332, 548, 350, 588, 428, 540 },
    { 20, 757, 400, 757, 445, room = dorm },
    { 124, 702, 491, 864, 491, room = dorm },
    { 90, 622, 398, 672, 452, room = clean },
    { 18, 680, 453, 715, 453, room = clean },
}, {
    { 7079, 760, 305, text = "Fallout" },
    { "watch", 838, 303, text = "", number = 1 },
    { 6235, 245, 450, text = "Electrocutioner" },
    { "watch", 645, 422, text = "Clean Zone", number = 2 },
    { "move", 826, 512, text = "Kernobee" },
})

local lower = drawing({ 170, 85, 730, 560 }, "stone", {
    { 176, 277, 185, room = bay },
    { 118, 277, 185, tint = "dark", over = true },
    { 28, 322, 244, 372, 318 },
    { 42, 338, 382, 412, 312 },
    { 16, 405, 318, 455, 285 },
    { 22, 345, 375, 376, 428 },
    {
        16,
        376,
        428,
        525,
        446,
        520,
        500,
        512,
        585,
        500,
        598,
        372,
        580,
        358,
        560,
        366,
        480,
        376,
        428,
        room = labs,
    },
    { 30, 430, 434, 480, 440, room = labs },
    { 30, 368, 480, 364, 528, room = labs },
    { 32, 410, 585, 460, 592, room = labs },
    { 30, 520, 500, 516, 548, room = labs },
    { 20, 526, 454, 492, 476, room = labs },
    { 17, 526, 446, 580, 406 },
    { 34, 576, 400, 636, 482 },
    { 17, 628, 490, 735, 490, 746, 470, 750, 436, 765, 430, 850, 430, 856, 415, 856, 318 },
}, {
    { "arrow", 277, 185, text = "Dal salto" },
    { 6229, 434, 587, text = "Pummeler" },
    { "stairs", 494, 474, text = "Ascensore" },
    { "door", 562, 419, text = "Chiusa" },
    { "door", 858, 320, text = "Retro" },
})

local tinkers = drawing({ 165, 88, 690, 540 }, "stone", {
    { 142, 675, 548, room = labs },
    { 18, 640, 572, 612, 585, 550, 527, 505, 545, 480, 520, 437, 472 },
    { 30, 440, 470, 300, 434, 276, 420, 268, 388, 286, 300 },
    { 30, 430, 468, 460, 432, 474, 358 },
    { 196, 315, 200, room = court },
    { 24, 288, 145, tint = "dark", over = true },
    { 24, 341, 145, tint = "dark", over = true },
    { 24, 258, 184, tint = "dark", over = true },
    { 24, 371, 184, tint = "dark", over = true },
    { 24, 268, 235, tint = "dark", over = true },
    { 24, 361, 235, tint = "dark", over = true },
}, {
    { "stairs", 700, 528, text = "Ascensore" },
    { 6228, 278, 418, text = "Ambassador" },
    { 7800, 314, 197, text = "Thermaplugg" },
    { "watch", 404, 122, text = "Cassaforte", number = 1 },
})

local fromPortal = { 643, 185, 628, 225, 585, 275 }
local toGrubbis = { 585, 275, 583, 350, 574, 400, 605, 445, 650, 472, 735, 465, 770, 450 }
-- West out of the hall, round the bay and along the way to the platform.
local toBay = {
    660,
    311,
    575,
    312,
    550,
    335,
    540,
    400,
    520,
    440,
    490,
    458,
    369,
    455,
    355,
    397,
    333,
    362,
    290,
    335,
    245,
    326,
    200,
    335,
    157,
    362,
    130,
    405,
    130,
    432,
    215,
    448,
}
local toPummeler = {
    277,
    185,
    310,
    214,
    326,
    250,
    366,
    315,
    366,
    340,
    345,
    375,
    376,
    428,
    366,
    480,
    358,
    560,
    372,
    580,
    425,
    587,
}
local toLift = { 425, 587, 500, 598, 512, 585, 520, 500, 526, 455, 498, 473 }
local toAmbassador = { 700, 528, 675, 548, 612, 585, 550, 527, 505, 545, 437, 472, 300, 434, 278, 418 }

addon.DungeonWalkData.gnomeregan = {
    known = { run, gears, bay, clean, dorm, labs, court },
    steps = {
        {
            id = "grubbis",
            title = "Emi Shortfuse e Grubbis",
            level = "top",
            bosses = { { 7361, 2768, 2925, name = "Grubbis" } },
            tip = "Parlate con Emi per iniziare. Recuperate mana fra un'ondata e l'altra.",
            way = { "Non saltare: a sinistra, poi in fondo", [gears] = "Non saltare: prosegui fino a Emi" },
            path = { join(fromPortal, toGrubbis), [gears] = toGrubbis },
        },
        {
            id = "viscous",
            title = "Viscous Fallout",
            level = "top",
            floors = { [gears] = "gears" },
            leaves = { "grubbis" },
            bosses = { { 7079, 2769, 2928, name = "Viscous Fallout" } },
            tip = "Prima ripulite la sala, poi tiratelo da solo.",
            near = { gears },
            way = {
                "Torna alla sala e salta sull'ingranaggio",
                [run] = "A sinistra, poi salta sull'ingranaggio",
            },
            path = {
                { 770, 450, 735, 465, 650, 472, 605, 445, 574, 400, 583, 350, 575, 330 },
                [run] = join(fromPortal, { 583, 320, 575, 330 }),
            },
        },
        {
            id = "electrocutioner",
            title = "Electrocutioner 6000",
            level = "gears",
            bosses = { { 6235, 2770, 2927, name = "Electrocutioner 6000" } },
            quests = {
                { 2951, "Sparklematic 5200: Clean Zone, dalla Dormitory" },
                { 4602, "Sparklematic 5200: Clean Zone, dalla Dormitory" },
                { 2904, "Kernobee è nella Dormitory, a sud della sala: va scortato" },
            },
            tip = "Lascia la Workshop Key: apre l'entrata sul retro.",
            rooms = { bay },
            way = {
                "Tunnel a ovest, piattaforma al centro",
                [gears] = "Tunnel a ovest, piattaforma al centro",
                [clean] = "Giù per la Dormitory, poi nella sala",
                [dorm] = "Su nella sala, poi il tunnel a ovest",
            },
            path = {
                join({ 841, 303, 760, 307 }, toBay),
                [gears] = join({ 841, 303, 760, 307 }, toBay),
                [clean] = join({ 640, 425, 700, 452, 757, 452, 757, 390, 720, 330 }, toBay),
                [dorm] = join({ 840, 522, 780, 470, 757, 445, 757, 390, 720, 330 }, toBay),
            },
        },
        {
            id = "pummeler",
            title = "Crowd Pummeler 9-60",
            level = "bay",
            bosses = { { 6229, 2771, 2899, name = "Crowd Pummeler 9-60" } },
            rooms = { labs },
            way = { "Salta giù nella baia, poi a sud", [bay] = "Salta giù nella baia, poi a sud" },
            path = { toPummeler, [bay] = toPummeler },
        },
        {
            id = "ambassador",
            title = "Dark Iron Ambassador",
            level = "court",
            optional = true,
            during = { "thermaplugg" },
            aside = "Dark Iron Ambassador, se c'è",
            bosses = { { 6228, name = "Dark Iron Ambassador" } },
            tip = "È raro: se non lo vedete, saltatelo.",
            way = { "Nel tunnel verso Thermaplugg" },
            path = { toAmbassador },
        },
        {
            id = "thermaplugg",
            title = "Mekgineer Thermaplugg",
            level = "court",
            floors = { [labs] = "bay", [bay] = "bay" },
            bosses = { { 7800, 2772, 2940, name = "Mekgineer Thermaplugg" } },
            quests = {
                { 2841, "combinazione dal boss, poi apri la cassaforte", true },
            },
            tip = "Decidete chi preme i pulsanti sulle colonne: fermano le bombe.",
            rooms = { court },
            way = {
                "Tunnel in fondo, sempre lato sinistro",
                [labs] = "Ascensore giù, poi il tunnel a ovest",
                [bay] = "A sud, poi ascensore in fondo",
            },
            path = {
                join(toAmbassador, { 270, 388, 285, 310, 313, 212 }),
                [labs] = toLift,
                [bay] = join(toPummeler, toLift),
            },
        },
    },
    floors = { { "top", "Entrata" }, { "gears", "Sala" }, { "bay", "Baia" }, { "court", "Fine" } },
    levels = { top = map(top), gears = map(hall), bay = map(lower), court = map(tinkers) },
    -- After a wipe: from the Crowd Pummeler to the lift in the corner of his hall.
    back = {
        roads = { { "gears", { 215, 448, 245, 452, 266, 470 } }, { "bay", join(toPummeler, toLift) } },
        links = { { "gears", 266, 470, "bay", 277, 185 }, { "bay", 498, 473, "court", 700, 528 } },
    },
}

addon.DungeonPlans.place(addon.DungeonWalkData.gnomeregan)
