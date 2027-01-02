local _, addon = ...
-- The way through the Temple of Atal'Hakkar, one step at a time, for the
-- window that follows the group (Viperium/DungeonWalk.lua).
--
-- The client gives no position inside an instance: only the name of the room.
-- `rooms` are those names in English, as the client's building data has them;
-- the kills come from the encounters. Everything else is ticked by hand.
--
-- The words are captions of a few words: the drawings do the explaining.
--
-- Data: { entrance, landings, known, steps, levels, floors, ending }.
-- `floors` are the levels to choose from under the map, { level, name }; a level
-- has `room` when that room stands for all of it. `overview` is the level that shows the
-- whole dungeon, over the ways to choose from. `ending` is what is
-- left to do when every step is over.
-- Step: { id, title, level, bosses, rooms, near, way, path, ... }
--   bosses   { creature ID, encounter IDs...; name } in the order to fight them
--   list     the bosses are ticked by hand, by clicking them on the map
--   rooms    being there puts the step in front, before its turn too
--   near     rooms where its strategy shows too, without being in front there
--   hall     shows it in the passages without a name too
--   way      the caption for each room; [1] for everywhere else. In `rooms`
--            and `near` a room without a caption shows the strategy
--   path     the way on the map of the level from each room: x, y, x, y...
--   signs    more shapes on that map for a room; [1] for everywhere else
--   ramps    ramps drawn on the map: { foot x, y, top x, y, width }; close: their tokens there
--   zoom     the width of the close view in pixels of the client's map, on a small floor; that
--            of the whole floor for a step that needs all of its way
--   stay     the room of its floor: after the kill the group is still there, also
--            where the client gives another name
--   floors   the level to show instead, for the rooms that are on another floor
--   optional never in front unless the group goes there; `aside` offers it
--            while the steps in `during` are in front
--   first    optional, but proposed until a boss is dead
--   proves   steps that must be over when a boss of this one dies, on the way chosen; the things
--            to do already when his fight starts
--   door     the way to take from the entrance hall, with its caption. The
--            hall has no name: a place without one is taken for it, unless
--            the last named room is in `beyond`
--   from     other rooms where the hall is drawn: the door the group will
--            come out of
--   quests   { quest, caption, true to show it when complete too }: the caption
--            shows to who has the quest, and a detour becomes a step
--   needs    a step only for who has one of these quests
--   leaves   steps passed over when this one is over: the group is beyond them
--   walk     only road: no step of its own in the list and in the count. The window gives it the
--            title of the step it leads to and the captions of both, and it closes when the
--            fight of that step starts
--   over     rooms beyond it: being there proves that it is done
--   says     what a creature says or does when it is done, in English: hearing it closes it
--   tip      one advice under the map; `tips` another one for a room
--   after    steps to do before, because this one shuts the way to them: until
--            then being in its room does not put it in front
--   shut     what changes when the step `by` is over before this one and has
--            shut its way: { by, way, path, tip, floors }
-- A thing to do without a boss is a name in place of the creature: { "lock" }. It
-- is ticked by hand, by `says`, by `over`, by handing in a quest marked true in `quests`
-- or by having the item `item`; a token of the map with `task` is its place.
-- routes: the ways to choose from, { id, name, about, steps, detours, ending }.
-- `steps` are in the order to do them, which may differ from way to way.
-- `detours` are the steps not needed on that way. `item` or `quest`, with
-- `itemText` or `questText`, tell the player that a way suits him.
-- landings: balconies reached from the rooms of `ring`, over the hall `below`,
-- as long as `step` is open. Coming from a room of `floor` the group is down in
-- the hall. After the ring a place without a name is still part of it for
-- `passage` seconds, fights left out.
-- entrance: that hall as seen when coming in: its doors from the left, each
-- with its `path` from the middle, and the portal.
-- back: the way back after a wipe (DungeonWalkReturn.lua) goes over the ways of the
-- steps; this adds what they do not draw. { portal, roads, links, walls }:
--   portal   { level, x, y }, the entrance; without it, where the first step
--            starts. A route may have its own
--   roads    { level, path }
--   links    { level, x, y, level, x, y, way, item, gives, need }: from a map to another,
--            with a caption; only with the item, or once the step `gives` is over;
--            only once the step `need` is over. They replace those worked out
--            for the map they lead to
--   walls    { level, x, y, by }: a road shut there when the step `by` is over
-- A step may say `at`, the room where it is when it has no `rooms`; a level `name`
-- shows on the way back when it is not in `floors`.
-- Level: { ground, height, shapes, tokens } as in DungeonGuideDiagram, and
-- rooms = { name = { x, y, width, height } }. A token `with` another boss fades
-- when that one dies.

local ring, serpents = "Hall of the Cursed", "Hall of Serpents"
local refuse, sacrifice = "The Pit of Refuse", "The Pit of Sacrifice"
local chosen, fallen, dreamer = "Lair of the Chosen", "Sanctum of the Fallen God", "Chamber of the Dreamer"

-- The floor above the hall: its passages have no name either.
local beyond = { sacrifice, chosen, fallen, dreamer }
local upstairs = { 1, "Corridoio 3: sali" }

-- The floor of the dragons, from the guide; its icons go without a name.
local pit = setmetatable({ rooms = {}, tokens = {} }, { __index = addon.SunkenTemplePit })
for index, token in ipairs(addon.SunkenTemplePit.tokens) do
    pit.tokens[index] = { token[1], token[2], token[3], with = token.with }
end
addon.SunkenTemplePit = nil

-- The ways there, in pixels of that floor.
local function way(...)
    return addon.DungeonPlans.path(pit, { ... })
end
local fall = way(552, 344)

addon.DungeonWalkData = {
    sunkenTemple = {
        -- North at the top, like the minimap: one comes in from there.
        entrance = {
            ground = "temple",
            height = 250,
            shapes = {
                { "wall", 0.66, 0.69, 44, 90, "path" },
                { "wall", 0.34, 0.69, 44, 90, "path" },
                { "wall", 0.86, 0.41, 110, 44, "path" },
                { "wall", 0.14, 0.41, 110, 44, "path" },
                { "wall", 0.5, 0.33, 290, 130, "path" },
            },
            doors = {
                { "stairs", 0.9, 0.38, number = 3, text = "Draghi", path = { 0.6, 0.41, 0.8, 0.41 } },
                { "stairs", 0.66, 0.76, number = 2, text = "Difensori", path = { 0.64, 0.46, 0.66, 0.6 } },
                { "stairs", 0.34, 0.76, number = 1, text = "Atal'alarion", path = { 0.36, 0.46, 0.34, 0.6 } },
                { "stairs", 0.1, 0.38, text = "Ritorno", path = { 0.4, 0.41, 0.2, 0.41 } },
            },
            portal = { "door", 0.5, 0.17, text = "Entrata", path = { 0.5, 0.36 } },
        },
        landings = {
            { ring = serpents, below = refuse, step = "basement", passage = 45 },
            {
                ring = ring,
                below = sacrifice,
                step = "defenders",
                floor = { chosen, fallen, dreamer },
                passage = 180,
            },
        },
        known = { ring, serpents, refuse, sacrifice, chosen, fallen, dreamer },
        steps = {
            {
                id = "basement",
                title = "Il sotterraneo di Atal'alarion",
                level = "basement",
                optional = true,
                first = true,
                door = { 3, "Corridoio 1: scendi" },
                during = { "defenders" },
                aside = "Atal'alarion: corridoio 1",
                bosses = { { 8580, 2814, 2952, 3582 } },
                quests = {
                    { 3447, "le sei statue in ordine, poi l'Idol of Hakkar" },
                    { 3446, "tocca l'Altar of Hakkar in fondo alla sala", true },
                    { 9053, "prendi la Putrid Vine da Atal'alarion" },
                },
                rooms = { refuse, serpents },
                way = {
                    "Corridoio 1: scendi",
                    [serpents] = "Clicca le statue da 1 a 6, poi scendi",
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
                quests = {
                    { 1445, "20 Fetish of Hakkar dai troll" },
                    { 8413, "prendete le Voodoo Feather dai sei" },
                    { 8422, "prendete le Voodoo Feather dai sei" },
                    { 8425, "prendete le Voodoo Feather dai sei" },
                },
                rooms = { ring },
                door = { 2, "Corridoio 2: sali in cima" },
                way = {
                    "Sali all'anello alto",
                    [ring] = "In senso orario. Clicca chi è morto",
                    [serpents] = "Torna su, poi corridoio 2",
                    [refuse] = "Esci a nord, poi corridoio 2",
                    [sacrifice] = "Esci a nord, poi corridoio 2",
                },
                from = { [serpents] = 3, [refuse] = 4, [sacrifice] = 1 },
                signs = {
                    [ring] = {
                        { "arrow", 0.6, 0.15, 52, 52, "safe" },
                        { "arrow", 0.4, 0.82, 52, 52, "safe", true },
                    },
                },
            },
            {
                id = "jammalan",
                title = "Jammal'an e Ogom",
                level = "pit",
                bosses = { { 5710, 488, 3589 } },
                quests = { { 1446, "prendi la testa di Jammal'an" } },
                proves = { "defenders" },
                rooms = { chosen },
                door = upstairs,
                beyond = { ring, sacrifice, chosen, fallen, dreamer },
                way = {
                    "Giù nella sala, poi esci a sud-est",
                    [ring] = "Salta giù dal balcone",
                    [sacrifice] = "Esci a sud-est e gira a nord",
                    [fallen] = "Torna indietro, poi a est",
                },
                path = {
                    [ring] = way(560, 348, 620, 380, 702, 428, 766, 428, 766, 380),
                    [sacrifice] = way(501, 220, 560, 260, 572, 340, 620, 380, 702, 428, 766, 428, 766, 380),
                    [fallen] = way(
                        238,
                        362,
                        238,
                        428,
                        300,
                        428,
                        420,
                        358,
                        501,
                        372,
                        584,
                        358,
                        620,
                        380,
                        702,
                        428,
                        766,
                        428,
                        766,
                        380
                    ),
                },
                signs = { [ring] = { { "fall", fall[1], fall[2], 50, 50, "safe" } } },
            },
            {
                id = "drakes",
                title = "Dreamscythe e Weaver",
                level = "pit",
                bosses = { { 5721, 486, 3588 }, { 5720, 487, 3587 } },
                proves = { "defenders", "jammalan" },
                near = { sacrifice },
                door = upstairs,
                beyond = beyond,
                way = { "Torna alla sala con il buco" },
                path = { [chosen] = way(766, 366, 766, 428, 702, 428, 600, 368, 560, 336) },
            },
            {
                id = "avatar",
                title = "Avatar of Hakkar",
                level = "pit",
                optional = true,
                during = { "drakes", "guards" },
                aside = "Avatar of Hakkar: a ovest",
                bosses = { { 8443, 492, 2956, 3583 } },
                quests = { { 3528, "usa l'uovo qui, poi riempilo dal boss" } },
                rooms = { fallen },
                way = { "Esci a sud-ovest e gira a nord" },
                path = { [sacrifice] = way(440, 346, 300, 428, 236, 428, 236, 350) },
            },
            {
                id = "guards",
                title = "Morphaz e Hazzas",
                level = "pit",
                bosses = { { 5719, 490, 3586 }, { 5722, 491, 3585 } },
                quests = {
                    { 8232, "prendi il Tooth of Morphaz" },
                    { 8236, "prendi la Azure Key da Morphaz" },
                    { 8253, "prendi l'Arcane Shard da Morphaz" },
                    { 8257, "prendi il Blood of Morphaz" },
                },
                proves = { "defenders", "jammalan" },
                hall = true,
                door = upstairs,
                beyond = beyond,
                way = { "Corridoio a sud" },
                path = {
                    [sacrifice] = way(501, 366, 501, 548),
                    [chosen] = way(766, 366, 766, 428, 702, 428, 600, 368, 501, 390, 501, 548),
                    [fallen] = way(238, 362, 238, 428, 300, 428, 420, 358, 501, 390, 501, 548),
                },
            },
            {
                id = "eranikus",
                title = "Shade of Eranikus",
                level = "pit",
                bosses = { { 5709, 493, 2959, 3584 } },
                quests = { { 3373, "metti l'essenza nella Essence Font, qui", true } },
                proves = { "defenders", "jammalan" },
                rooms = { dreamer },
                door = upstairs,
                beyond = beyond,
                way = { "In fondo al corridoio, a sinistra" },
                path = { way(501, 420, 501, 582, 634, 582) },
            },
        },
        floors = {
            { "basement", "Sotto" },
            { "ring", "Anello" },
            { "pit", "Draghi" },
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
                    { "snake", 0.5, 0.13, number = 2, text = "Nord" },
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
            pit = pit,
        },
    },
}
