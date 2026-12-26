local _, addon = ...
-- The class quests of the Warrior (format in ClassGuideQuests.lua, sources in REFERENCES.md).
if not addon.ClassGuide.wanted(1) then
    return
end
addon.ClassGuideQuests.add(1, {
    names = {
        [71] = "Defensive Stance",
        [355] = "Taunt",
        [7386] = "Sunder Armor",
    },
    chains = {
        {
            id = "defensive",
            name = "Posizione di difesa",
            level = 10,
            group = "alone",
            icon = { spell = 71 },
            about = "Insegna la posizione per difendere il gruppo e le prime due abilità da tank. "
                .. "Falla appena arrivi al 10: serve in ogni dungeon.",
            rewards = {
                { spell = 71, "Meno danni subiti e più minaccia: la posizione del tank." },
                { spell = 7386, "Riduce l'armatura del nemico e lo tiene su di te." },
                { spell = 355, "Costringe un nemico ad attaccarti." },
                { item = 7326, "Ascia a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7328, "Mazza a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7327, "Pugnale.", choice = true, races = { 2, 6, 8 } },
                { item = 7329, "Spada a una mano.", choice = true, races = { 2, 6, 8 } },
                { item = 7115, "Ascia a una mano.", choice = true, races = { 5 } },
                { item = 7117, "Mazza a una mano.", choice = true, races = { 5 } },
                { item = 7116, "Pugnale.", choice = true, races = { 5 } },
                { item = 7118, "Spada a una mano.", choice = true, races = { 5 } },
                { item = 275290, "La ricompensa della missione.", races = { 34 } },
            },
            paths = {
                {
                    races = { 2, 6, 8 },
                    steps = {
                        {
                            1505,
                            "Veteran Uzzek",
                            "Prendi la lettera dall'istruttore dei guerrieri e porta la risposta a Uzzek, "
                                .. "al confine tra Durotar e le Barrens.",
                        },
                        {
                            1498,
                            "Path of Defense",
                            "Uccidi le lucertole di Thunder Ridge, a Durotar, finché hai 5 scaglie. "
                                .. "Al ritorno impari la posizione e le due abilità.",
                            items = { { 6486, 5 } },
                            warn = "Le lucertole colpiscono anche da lontano con i fulmini: affrontane una alla volta.",
                        },
                        {
                            1502,
                            "Thun'grim Firegaze",
                            "Sali sulla collina a est del Crocevia: Thun'grim ha il campo sulla cima.",
                        },
                        {
                            1503,
                            "Forged Steel",
                            "Apri la cassa di ferro nel campo dei quilboar a nord-ovest e riporta l'acciaio. "
                                .. "Poi scegli una delle quattro armi.",
                            items = { { 6534, 1 } },
                            pins = { { 1413, 55, 26.6, "Cassa di ferro" } },
                        },
                    },
                },
                {
                    races = { 5 },
                    steps = {
                        {
                            1818,
                            "Speak with Dillinger",
                            "Parla con Dillinger a Brill, vicino al cimitero.",
                        },
                        {
                            1819,
                            "Ulag the Cleaver",
                            "Usa la pietra con il teschio accanto al mausoleo a nord: esce Ulag, livello 11. "
                                .. "Uccidilo e torna da Dillinger per imparare la posizione.",
                            warn = "Arriva con la vita piena: appena usi la pietra Ulag attacca.",
                        },
                        {
                            1820,
                            "Speak with Coleman",
                            "Coleman Farthing è nella locanda di Brill.",
                        },
                        {
                            1821,
                            "Agamand Heirlooms",
                            "Prendi le quattro armi di famiglia dalle rastrelliere nella cripta degli Agamand, "
                                .. "a nord dei mulini.",
                            items = { { 7566, 1 }, { 7567, 1 }, { 7568, 1 }, { 7569, 1 } },
                            group = "help",
                            warn = "La cripta è piena di non morti ravvicinati: in due è molto più sicura.",
                        },
                        {
                            1822,
                            "Heirloom Weapon",
                            "Parla di nuovo con Coleman e scegli una delle quattro armi.",
                        },
                    },
                },
                {
                    races = { 34 },
                    steps = {
                        {
                            94003,
                            "The Skybreaker Bulwark",
                            "Uccidi Zaal Stormshield al santuario di Akir e riporta lo scudo a Seena.",
                            items = { { 263993, 1 } },
                        },
                    },
                },
            },
        },
    },
})
