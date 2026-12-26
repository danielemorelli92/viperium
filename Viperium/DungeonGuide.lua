local _, addon = ...
-- Strategy guide of every dungeon and raid: the way through, the enemies to
-- watch and the encounters. The texts are in DungeonGuideLow, Mid, High and
-- Raids. An encounter without an entry has no published guide for Forever,
-- and the page says so instead of guessing.
local Guide = {}
addon.DungeonGuide = Guide

-- What to do about an ability: the chip style on the card.
Guide.actions = {
    interrupt = "red",
    kill = "red",
    move = "red",
    tank = "gold",
    face = "gold",
    kite = "gold",
    heal = "green",
    dispel = "green",
    spread = "sky",
    stack = "sky",
    range = "sky",
    control = "sky",
    slow = "sky",
    watch = "grey",
}

-- Where everyone stands: each has a drawing in DungeonGuideDiagram.
Guide.plans = {
    "simple",
    "cleave",
    "sides",
    "wall",
    "range",
    "spread",
    "stack",
    "adds",
    "control",
    "interrupt",
    "move",
    "kite",
    "swap",
}

local entries = {}

-- An ability or an enemy as a card. `icon` is the picture of a card named
-- after a creature or an event: a spell ID or a file of Interface\\Icons.
local function card(name, action, advice, spell, icon)
    return {
        name = name,
        action = action,
        advice = advice,
        spell = spell ~= 0 and spell or nil,
        icon = icon,
    }
end

-- The abilities of a list from its first ability on, also added to `all`.
local function abilities(row, first, all)
    local list = {}
    for index = first, #row do
        local ability = row[index]
        local made = card(ability[2], ability[3], ability[4], ability[1], ability[5])
        list[#list + 1], all[#all + 1] = made, made
    end
    return list
end

--- Registers the guide of an instance (format in DungeonGuideLow.lua). A
--- complete guide also has `about`, the `order` of its encounters and, instead of the route, `parts` with a
--- map each; its encounters may have steps, mistakes and phases with their own
--- drawing (GuideSunkenTemple.lua).
function Guide.add(key, data)
    local entry = {
        about = data.about,
        parts = data.parts,
        order = data.order,
        route = data.route or {},
        tips = data.tips or {},
        mobs = {},
        bosses = {},
    }
    -- An enemy keeps its own name: the spell only gives the picture.
    for _, mob in ipairs(data.mobs or {}) do
        entry.mobs[#entry.mobs + 1] = card(mob[1], mob[2], mob[3], nil, mob[4])
    end
    for id, row in pairs(data.bosses) do
        local boss = {
            summary = row[1],
            plan = row[2],
            abilities = {},
            steps = row.steps,
            mistakes = row.mistakes,
            draw = row.draw,
            classic = row.classic,
            roles = { tank = row.tank, healer = row.healer, damage = row.damage },
        }
        boss.common = abilities(row, 3, boss.abilities)
        for index, phase in ipairs(row.phases or {}) do
            boss.phases = boss.phases or {}
            boss.phases[index] = {
                title = phase[1],
                text = phase[2],
                draw = phase.draw,
                abilities = abilities(phase, 3, boss.abilities),
            }
        end
        entry.bosses[id] = boss
    end
    entries[key] = entry
end

function Guide.get(key)
    return entries[key]
end

--- The strategy of an encounter, or nil when no guide describes it.
function Guide.boss(key, id)
    local entry = entries[key]
    return entry and entry.bosses[id]
end

--- The names of the boss abilities without a spell: { [name] = true }. Some
--- are events or creatures, the others are looked for in game (FieldData).
function Guide.unnamed()
    local names = {}
    for _, entry in pairs(entries) do
        for _, boss in pairs(entry.bosses) do
            for _, ability in ipairs(boss.abilities) do
                if not ability.spell then
                    names[ability.name] = true
                end
            end
        end
    end
    return names
end

--- Name and icon of a card's spell as the client knows them. A card without
--- one takes the spell of that name somebody saw in an instance (`field`),
--- or keeps its name and takes its own icon. What follows the name, such as
--- who casts it (" · Baelin"), stays.
function Guide.spell(platform, ability, field)
    local spells = platform.api.C_Spell
    local spell = ability.spell or field and field:ability(ability.name)
    if spell and spells then
        local name = platform:read(spells.GetSpellName, spell)
        name = addon.Profile.validText(name, 80) and name
        return name and name .. (ability.name:match(" · .+$") or "") or ability.name,
            platform:read(spells.GetSpellTexture, spell)
    end
    local icon = ability.icon
    if type(icon) == "number" then
        icon = spells and platform:read(spells.GetSpellTexture, icon)
    elseif icon then
        icon = "Interface\\Icons\\" .. icon
    end
    return ability.name, icon
end
