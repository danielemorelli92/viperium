local _, addon = ...
-- The drawings of the class guides, by name (format in DungeonGuideDiagram).
-- The enemy looks left; "Tu" is the player. The spells are those of the first
-- guide that used the drawing: `icons` of a situation puts its own in their
-- place, in order (ClassGuide.scene).
local scenes = {}
addon.ClassGuideContent.scenes = scenes

local function you(x, y, kind)
    return { kind or "melee", x, y, text = "Tu", color = "gold", you = true }
end
local function enemy(x, y, text)
    return { "kill", x, y, text = text or "", color = "danger" }
end

scenes.behind = {
    height = 170,
    shapes = {
        { "cone", 0.33, 0.5, 170, 120, "danger", true },
        { "cone", 0.665, 0.5, 170, 120, "safe" },
    },
    tokens = { { "tank", 0.25, 0.5 }, enemy(0.5, 0.5, "Nemico"), you(0.7, 0.5) },
}
scenes.turned = {
    height = 190,
    shapes = {
        { "cone", 0.33, 0.5, 170, 120, "danger", true },
        { "arrow", 0.42, 0.22, 34, 34, "gold", true },
    },
    tokens = {
        you(0.28, 0.5, "tank"),
        enemy(0.5, 0.5, "Nemico"),
        { "melee", 0.66, 0.5 },
        { "healer", 0.86, 0.26 },
        { "ranged", 0.86, 0.72 },
    },
}
-- One bleed on each, the big hits on the first.
scenes.rakeAll = {
    height = 180,
    shapes = {
        { "arrow", 0.4, 0.3, 40, 40, "gold" },
        { "arrow", 0.4, 0.5, 40, 40, "gold" },
        { "arrow", 0.4, 0.7, 40, 40, "gold" },
        { "ring", 0.6, 0.5, 74, 74, "danger" },
    },
    tokens = {
        you(0.24, 0.5),
        enemy(0.6, 0.16),
        enemy(0.6, 0.5, "Principale"),
        enemy(0.6, 0.82),
        { "spell", 0.7, 0.16, spell = 9904 },
        { "spell", 0.7, 0.5, spell = 9904 },
        { "spell", 0.79, 0.5, spell = 9830 },
        { "spell", 0.7, 0.82, spell = 9904 },
    },
}
scenes.swipe = {
    height = 190,
    shapes = { { "area", 0.5, 0.5, 180, 180, "safe" } },
    tokens = {
        you(0.5, 0.5, "tank"),
        enemy(0.39, 0.3),
        enemy(0.61, 0.3),
        enemy(0.5, 0.86),
        { "spell", 0.76, 0.3, spell = 9908, text = "Tutti insieme" },
        { "spell", 0.76, 0.72, spell = 1238070, text = "Chi scappa" },
        { "healer", 0.14, 0.5 },
    },
}
-- Two enemies close together: what hits one hits the other.
scenes.cleave = {
    height = 180,
    shapes = {
        { "cone", 0.3, 0.5, 170, 120, "danger", true },
        { "area", 0.5, 0.5, 140, 168, "safe" },
    },
    tokens = {
        { "tank", 0.24, 0.5 },
        enemy(0.47, 0.3, "Nemico"),
        enemy(0.47, 0.68, "L’altro"),
        you(0.6, 0.5),
        { "spell", 0.77, 0.3, spell = 0 },
        { "spell", 0.77, 0.7, spell = 0 },
    },
}
scenes.stealth = {
    height = 170,
    shapes = {
        { "cone", 0.3, 0.5, 170, 120, "danger", true },
        { "arrow", 0.62, 0.5, 40, 40, "safe", true },
    },
    tokens = {
        enemy(0.47, 0.5, "Guarda di là"),
        you(0.76, 0.5),
        { "spell", 0.87, 0.5, spell = 9913, text = "Prowl" },
    },
}
scenes.caster = {
    height = 180,
    shapes = { { "lane", 0.6, 0.5, 170, 40, "gold" }, { "area", 0.36, 0.5, 130, 130, "danger" } },
    tokens = {
        { "tank", 0.26, 0.5 },
        enemy(0.38, 0.5, "Nemico"),
        { "healer", 0.93, 0.26 },
        you(0.78, 0.5, "ranged"),
        { "watch", 0.36, 0.14, text = "Stai fuori", color = "danger" },
    },
}
scenes.hurricane = {
    height = 190,
    shapes = { { "area", 0.36, 0.5, 176, 176, "water" } },
    tokens = {
        enemy(0.28, 0.32),
        enemy(0.44, 0.32),
        enemy(0.36, 0.52),
        enemy(0.28, 0.72),
        enemy(0.44, 0.72),
        { "spell", 0.6, 0.5, spell = 17402, text = "Hurricane" },
        you(0.84, 0.5, "ranged"),
    },
}
-- Who to heal first.
scenes.triage = {
    height = 200,
    shapes = { { "cone", 0.17, 0.5, 130, 110, "danger" } },
    tokens = {
        enemy(0.09, 0.5, "Nemico"),
        { "tank", 0.29, 0.5 },
        { "spell", 0.38, 0.32, spell = 9858 },
        { "spell", 0.38, 0.66, spell = 25299 },
        { "melee", 0.54, 0.25 },
        { "spell", 0.63, 0.25, spell = 25299 },
        { "ranged", 0.54, 0.75, text = "Vita piena" },
        you(0.86, 0.5, "healer"),
    },
}

-- Player versus player.
scenes.flag = {
    ground = "temple",
    height = 210,
    shapes = {
        { "corridor", 0.2, 0.5, 150, 80, "path" },
        { "corridor", 0.8, 0.5, 150, 80, "path" },
        { "area", 0.5, 0.5, 210, 170, "safe" },
        { "arrow", 0.31, 0.5, 34, 34, "gold" },
        { "arrow", 0.68, 0.5, 34, 34, "gold" },
    },
    tokens = {
        { "watch", 0.07, 0.5, text = "Bandiera", color = "danger" },
        { "spell", 0.21, 0.32, spell = 768, text = "Al chiuso" },
        { "spell", 0.5, 0.27, spell = 783, text = "All’aperto" },
        { "spell", 0.5, 0.72, spell = 9634, text = "Se ti prendono" },
        { "spell", 0.79, 0.32, spell = 768, text = "Al chiuso" },
        { "door", 0.93, 0.5, text = "La tua base", color = "safe" },
    },
}
scenes.pillar = {
    height = 180,
    shapes = {
        { "lane", 0.32, 0.5, 170, 40, "danger" },
        { "wall", 0.52, 0.5, 30, 110, "stone", 1 },
    },
    tokens = {
        { "range", 0.14, 0.5, text = "Chi lancia", color = "danger" },
        you(0.64, 0.5, "healer"),
        { "spell", 0.78, 0.5, spell = 9858, text = "Curati qui" },
    },
}
scenes.kite = {
    height = 180,
    shapes = {
        { "ring", 0.28, 0.5, 96, 96, "safe" },
        { "arrow", 0.52, 0.5, 40, 40, "gold" },
    },
    tokens = {
        enemy(0.28, 0.5, "Bloccato"),
        { "spell", 0.4, 0.2, spell = 9853, text = "Entangling Roots" },
        you(0.68, 0.5, "ranged"),
        { "spell", 0.85, 0.5, spell = 25298, text = "Da lontano" },
    },
}
scenes.guard = {
    height = 190,
    shapes = { { "area", 0.38, 0.5, 170, 170, "gold" }, { "arrow", 0.56, 0.5, 38, 38, "safe", true } },
    tokens = {
        { "door", 0.38, 0.5, text = "La base", color = "gold" },
        enemy(0.38, 0.12, "Chi la prende"),
        you(0.7, 0.5),
        { "spell", 0.82, 0.5, spell = 9913, text = "Nascosto" },
    },
}
scenes.backline = {
    height = 190,
    shapes = { { "arrow", 0.3, 0.5, 40, 40, "danger" }, { "area", 0.8, 0.5, 130, 130, "safe" } },
    tokens = {
        enemy(0.14, 0.26),
        enemy(0.14, 0.72),
        { "melee", 0.46, 0.28 },
        { "tank", 0.46, 0.7 },
        { "spell", 0.6, 0.5, spell = 25299, text = "Prima dei colpi" },
        you(0.8, 0.5, "healer"),
    },
}
scenes.healerFirst = {
    height = 190,
    shapes = {
        { "ring", 0.24, 0.5, 80, 80, "danger" },
        { "arrow", 0.42, 0.5, 40, 40, "gold", true },
    },
    tokens = {
        { "heal", 0.24, 0.5, text = "Il guaritore", color = "danger" },
        enemy(0.6, 0.18),
        enemy(0.6, 0.8),
        you(0.56, 0.5),
        { "spell", 0.8, 0.5, spell = 9827, text = "Pounce" },
    },
}

-- Getting to the enemy.
scenes.charge = {
    height = 170,
    shapes = { { "lane", 0.45, 0.5, 190, 40, "gold" } },
    tokens = {
        you(0.2, 0.5),
        { "spell", 0.44, 0.24, spell = 11578 },
        enemy(0.7, 0.5, "Nemico"),
        { "spell", 0.83, 0.5, spell = 7373 },
    },
}
-- The ability that stops a cast.
scenes.interrupt = {
    height = 170,
    shapes = { { "lane", 0.36, 0.5, 170, 40, "danger", true } },
    tokens = {
        { "range", 0.62, 0.5, text = "Chi lancia", color = "danger" },
        { "ranged", 0.16, 0.5, text = "Un compagno" },
        you(0.76, 0.5),
        { "spell", 0.62, 0.18, spell = 6554, text = "Fermalo" },
    },
}
-- The pet holds the enemy, the player stays away.
scenes.pet = {
    height = 180,
    shapes = { { "lane", 0.58, 0.5, 120, 40, "gold", true }, { "ring", 0.2, 0.5, 100, 100, "danger" } },
    tokens = {
        enemy(0.2, 0.5, "Nemico"),
        { "spell", 0.4, 0.5, spell = 0, text = "Il tuo compagno" },
        you(0.76, 0.5, "ranged"),
        { "spell", 0.88, 0.5, spell = 0 },
    },
}
-- An aura or totems: who stands inside gets them.
scenes.circle = {
    height = 200,
    shapes = { { "area", 0.42, 0.5, 190, 180, "safe" } },
    tokens = {
        enemy(0.2, 0.5, "Nemico"),
        { "tank", 0.3, 0.32 },
        { "melee", 0.34, 0.72 },
        { "spell", 0.44, 0.5, spell = 0 },
        you(0.53, 0.3),
        { "spell", 0.53, 0.7, spell = 0 },
        { "ranged", 0.8, 0.5, text = "Troppo lontano" },
    },
}
-- One enemy out of the fight while the group kills the others.
scenes.control = {
    height = 180,
    shapes = { { "ring", 0.24, 0.3, 80, 80, "safe" }, { "arrow", 0.62, 0.62, 38, 38, "gold", true } },
    tokens = {
        enemy(0.24, 0.3, "Fuori gioco"),
        { "spell", 0.37, 0.3, spell = 0 },
        enemy(0.46, 0.62, "Prima lui"),
        { "melee", 0.74, 0.4 },
        you(0.84, 0.66, "ranged"),
    },
}
