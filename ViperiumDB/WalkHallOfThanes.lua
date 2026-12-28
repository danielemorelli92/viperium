local _, addon = ...
-- The way through the Hall of Thanes for the window that follows the group.
-- Format in WalkSunkenTemple.lua.
--
-- Three places have a name; the entrance and Plunder's hall have none. North is
-- up. The door between Anvilmar's Rest and Plunder opens when he dies, so the
-- way goes around by the east.
local rest, ingress, reliquary = "Anvilmar's Rest", "Dark Iron Ingress", "Reliquary of Kings"

addon.DungeonWalkData.hallOfThanes = {
    known = { rest, ingress, reliquary },
    ending = "In una volta dell'ultima sala c'è una leva: apre la scorciatoia per l'uscita.",
    steps = {
        {
            id = "faldrim",
            title = "Faldrim Anvilmar",
            level = "hall",
            bosses = { { 261306, 3493, name = "Faldrim Anvilmar" } },
            quests = { { 96395, "sconfiggi Faldrim, poi torna dal Ghostly Attendant", true } },
            rooms = { rest },
            way = { "Dritto fino alla grande tomba" },
            path = { { 0.35, 0.907, 0.35, 0.67 } },
            tip = "Il Ghostly Attendant, nella prima sala, dà una missione su Faldrim.",
        },
        {
            id = "magmatus",
            title = "Magmatus",
            level = "hall",
            bosses = { { 261316, 3495, name = "Magmatus" } },
            rooms = { ingress },
            way = {
                "Corridoio a sud-est, poi nella grotta",
                [rest] = "Esci a sud-est, poi su nella grotta",
            },
            path = {
                { 0.35, 0.907, 0.35, 0.67, 0.542, 0.67, 0.729, 0.639, 0.729, 0.495 },
                [rest] = { 0.396, 0.67, 0.542, 0.67, 0.729, 0.639, 0.729, 0.495 },
            },
            tip = "I barili di Seaforium esplodono: colpiteli da lontano, vicino ai nemici.",
        },
        {
            id = "plunder",
            title = "Plunder",
            level = "hall",
            bosses = { { 261311, 3494, name = "Plunder" } },
            hall = true,
            way = {
                "Dalla grotta, sala a ovest",
                [rest] = "Porta chiusa: passa dalla grotta a est",
                [ingress] = "Sali il tunnel a ovest: è nella sala",
            },
            path = {
                { 0.75, 0.454, 0.438, 0.474 },
                [rest] = { 0.396, 0.67, 0.542, 0.67, 0.729, 0.639, 0.729, 0.495, 0.688, 0.454, 0.438, 0.474 },
            },
            tip = "Tiratelo indietro nel tunnel già libero. Morto lui, si apre la porta a sud.",
        },
        {
            id = "durgen",
            title = "Durgen Dirgehammer",
            level = "hall",
            bosses = { { 261319, 3496, name = "Durgen Dirgehammer" } },
            leaves = { "faldrim", "magmatus", "plunder" },
            rooms = { reliquary },
            way = {
                "A nord, oltre il ponte",
                [rest] = "Dritto a nord, oltre il ponte",
                [ingress] = "Sala a ovest, poi a nord sul ponte",
            },
            path = {
                { 0.348, 0.423, 0.348, 0.196 },
                [rest] = { 0.348, 0.588, 0.348, 0.196 },
                [ingress] = { 0.75, 0.454, 0.348, 0.464, 0.348, 0.196 },
            },
        },
    },
    levels = {
        hall = {
            ground = "stone",
            height = 340,
            shapes = {
                { "wall", 0.348, 0.794, 54, 100, "path" },
                { "wall", 0.542, 0.67, 90, 28, "path" },
                { "wall", 0.348, 0.562, 26, 40, "path" },
                { "wall", 0.75, 0.567, 28, 60, "path" },
                { "wall", 0.521, 0.469, 90, 32, "path" },
                { "wall", 0.348, 0.289, 26, 100, "path" },
                { "area", 0.348, 0.639, 130, 70, "stone" },
                { "area", 0.75, 0.644, 90, 52, "stone" },
                { "area", 0.767, 0.433, 130, 76, "fire" },
                { "area", 0.348, 0.464, 110, 62, "stone" },
                { "area", 0.348, 0.119, 130, 76, "stone" },
            },
            tokens = {
                { "door", 0.348, 0.876, text = "Entrata" },
                { 261306, 0.348, 0.634 },
                { 261316, 0.792, 0.423 },
                { 261311, 0.348, 0.454 },
                { 261319, 0.348, 0.108 },
            },
            rooms = {
                [rest] = { 0.348, 0.639, 146, 84 },
                [ingress] = { 0.767, 0.433, 146, 90 },
                [reliquary] = { 0.348, 0.119, 146, 90 },
            },
        },
    },
}
