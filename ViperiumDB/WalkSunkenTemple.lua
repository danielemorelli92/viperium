local _, addon = ...
-- The way through the Temple of Atal'Hakkar, one step at a time, for the
-- window that follows the group (Viperium/DungeonWalk.lua).
--
-- The client gives no position inside an instance: only the name of the room.
-- `rooms` are those names in English, as the client's building data has them;
-- the kills come from the encounters. Everything else is ticked by hand.
--
-- Step: { id, title, level, bosses, rooms, near, way, optional, aside, proves }
--   bosses   { creature ID, encounter IDs...; name } in the order to fight them
--   rooms    being there puts the step in front, before its turn too
--   near     rooms where the strategy already shows, together with the way
--   hall     shows it in the passages without a name too
--   way      where to go from each room; [1] from everywhere else,
--            except from `rooms`, where the group has arrived
--   optional never in front unless the group goes there; `aside` offers it
--            while the steps in `during` are in front
--   proves   steps that must be over when a boss of this one dies
-- Level: { ground, height, shapes, tokens } as in DungeonGuideDiagram, and
-- rooms = { name = { x, y, width, height } }. A token `with` another boss fades
-- when that one dies.

local ring, serpents = "Hall of the Cursed", "Hall of Serpents"
local refuse, sacrifice = "The Pit of Refuse", "The Pit of Sacrifice"
local chosen, fallen, dreamer = "Lair of the Chosen", "Sanctum of the Fallen God", "Chamber of the Dreamer"

addon.DungeonWalkData = {
    sunkenTemple = {
        known = { ring, serpents, refuse, sacrifice, chosen, fallen, dreamer },
        steps = {
            {
                id = "basement",
                title = "Il sotterraneo di Atal'alarion",
                level = "basement",
                optional = true,
                during = { "defenders" },
                aside = "Atal'alarion: dall'ingresso prendi la scala che scende.",
                bosses = { { 8580, 2814, 2952, 3582 } },
                rooms = { refuse, serpents },
                way = {
                    "Dall'ingresso vai avanti e a sinistra, poi scendi le scale.",
                    [serpents] = "Libera i sei balconi e clicca le statue in ordine: sud, nord, sud-ovest, sud-est, nord-ovest, nord-est. Poi scendi nel fondo.",
                },
            },
            {
                id = "defenders",
                title = "I sei difensori",
                level = "ring",
                bosses = {
                    { 5714, name = "Loro" },
                    { 5713, name = "Gasher" },
                    { 5717, name = "Mijan" },
                    { 5712, name = "Zolo" },
                    { 5716, name = "Zul'Lor" },
                    { 5715, name = "Hukku" },
                },
                list = true,
                rooms = { ring },
                way = {
                    "Dall'ingresso sali le scale fino all'anello alto.",
                    [ring] = "Gira sempre nello stesso verso. A ogni maschera di pietra scendi la scala, uccidi il difensore e risali.",
                    [serpents] = "Torna all'ingresso, poi sali le scale fino all'anello alto.",
                    [refuse] = "Torna all'ingresso, poi sali le scale fino all'anello alto.",
                    [sacrifice] = "Risali verso l'ingresso: prima servono i sei difensori sull'anello alto.",
                },
            },
            {
                id = "jammalan",
                title = "Jammal'an e Ogom",
                level = "pit",
                bosses = { { 5710, 488, 3589 } },
                proves = { "defenders" },
                rooms = { chosen },
                near = { sacrifice },
                way = {
                    "Scendi nella sala con il buco al centro, poi vai a est.",
                    [ring] = "Salta giù dal balcone di un difensore, tutti insieme e il tank per primo.",
                    [sacrifice] = "Vai a est, lontano dal buco al centro.",
                    [fallen] = "Torna nella sala con il buco e attraversala verso est.",
                },
            },
            {
                id = "drakes",
                title = "Dreamscythe e Weaver",
                level = "pit",
                bosses = { { 5721, 486, 3588 }, { 5720, 487, 3587 } },
                proves = { "defenders", "jammalan" },
                near = { sacrifice, chosen },
                way = {
                    "Torna nella sala con il buco al centro: ora volano lì.",
                    [chosen] = "Torna a ovest, nella sala con il buco: ora volano lì.",
                    [sacrifice] = "Tirali uno alla volta contro una parete, lontano dal buco.",
                },
            },
            {
                id = "avatar",
                title = "Avatar of Hakkar",
                level = "pit",
                optional = true,
                during = { "drakes", "guards" },
                aside = "Avatar of Hakkar: la sala a ovest. Serve l'Egg of Hakkar.",
                bosses = { { 8443, 492, 2956, 3583 } },
                rooms = { fallen },
                way = { "Dalla sala con il buco vai a ovest." },
            },
            {
                id = "guards",
                title = "Morphaz e Hazzas",
                level = "pit",
                bosses = { { 5719, 490, 3586 }, { 5722, 491, 3585 } },
                proves = { "defenders", "jammalan" },
                near = { sacrifice },
                hall = true,
                way = {
                    "Dalla sala con il buco prendi il corridoio a sud.",
                    [chosen] = "Torna nella sala con il buco e prendi il corridoio a sud.",
                    [fallen] = "Torna nella sala con il buco e prendi il corridoio a sud.",
                },
            },
            {
                id = "eranikus",
                title = "Shade of Eranikus",
                level = "pit",
                bosses = { { 5709, 493, 2959, 3584 } },
                proves = { "defenders", "jammalan" },
                rooms = { dreamer },
                hall = true,
                way = {
                    "In fondo al corridoio a sud gira a sinistra. Prima uccidi ogni draconico rimasto.",
                },
            },
        },
        levels = {
            basement = {
                ground = "water",
                height = 230,
                shapes = {
                    { "corridor", 0.5, 0.5, 216, 216, "stone" },
                    { "pit", 0.5, 0.5, 96, 96, "water" },
                },
                tokens = {
                    { 8580, 0.5, 0.5 },
                    { "snake", 0.5, 0.87, number = 1, text = "" },
                    { "snake", 0.5, 0.13, number = 2, text = "" },
                    { "snake", 0.35, 0.7, number = 3, text = "" },
                    { "snake", 0.65, 0.7, number = 4, text = "" },
                    { "snake", 0.35, 0.3, number = 5, text = "" },
                    { "snake", 0.65, 0.3, number = 6, text = "" },
                },
                rooms = {
                    [serpents] = { 0.5, 0.5, 262, 226 },
                    [refuse] = { 0.5, 0.5, 116, 116 },
                },
            },
            ring = {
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
                    { 5712, 0.5, 0.8, text = "Zolo" },
                    { 5716, 0.415, 0.57, text = "Zul'Lor" },
                    { 5715, 0.28, 0.32, text = "Hukku" },
                },
                rooms = { [ring] = { 0.5, 0.48, 214, 214 } },
            },
            pit = {
                ground = "temple",
                height = 330,
                shapes = {
                    { "wall", 0.5, 0.29, 390, 34, "path" },
                    { "wall", 0.5, 0.67, 40, 170, "path" },
                    { "wall", 0.62, 0.86, 120, 34, "path" },
                    { "area", 0.5, 0.29, 176, 176, "stone" },
                    { "area", 0.862, 0.29, 140, 104, "stone" },
                    { "area", 0.14, 0.29, 104, 104, "stone" },
                    { "area", 0.76, 0.84, 96, 92, "stone" },
                    { "pit", 0.5, 0.29, 56, 56, "dark" },
                },
                tokens = {
                    { 5721, 0.41, 0.27 },
                    { 5720, 0.59, 0.27 },
                    { 5710, 0.82, 0.27 },
                    { 5711, 0.92, 0.27, with = 5710 },
                    { 8443, 0.14, 0.27 },
                    { 5719, 0.445, 0.68 },
                    { 5722, 0.555, 0.68 },
                    { 5709, 0.76, 0.83 },
                },
                rooms = {
                    [sacrifice] = { 0.5, 0.29, 186, 186 },
                    [chosen] = { 0.862, 0.29, 150, 114 },
                    [fallen] = { 0.14, 0.29, 114, 114 },
                    [dreamer] = { 0.76, 0.84, 106, 102 },
                },
            },
        },
    },
}
