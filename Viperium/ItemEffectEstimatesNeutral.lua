local _, addon = ...
-- The lines of an item that are known and worth nothing to the score. A line
-- that matches one of these patterns is read, and counts zero.
local Estimates = addon.ItemEffectEstimates

local nothing = {}
local function neutral()
    return nothing
end

local lines = {
    -- What strikes only from afar, mana for who is struck (no tank weighs it), a
    -- random potion, dispels, an imp, bonuses only against one creature type or
    -- while bleeding.
    "^reduces ranged damage taken by ",
    "^when struck in combat, drain %d+ mana from the attacker$",
    "chance when struck in combat to gain %d+ mana per 5 sec ",
    "^when struck in combat, has a chance to energize you for ",
    "when one of your spells is resisted$",
    "^reach into the bag and hope for the best$",
    "^reduces the mana cost of purify and cleanse ",
    " mana per 5 sec to your imp$",
    "^judgement casts against %a+ reduce ",
    "^shock casts against %a+ reduce ",
    "^increases %a+ by %d+ while affected by a bleed$",
    "^increases armor by %d+ for %d+ sec but cannot cast spells or attack ",
    "^transform all enemies within %d+ yds into ",
    "^call upon nature's protection for %d+ sec%. the first enemy ",
    -- Raids, crafts and player versus player: control, travel, one school of
    -- magic, one creature type or place, protection from a pushback.
    "^gives you a %d+%% chance to avoid interruption ",
    "^hamstring rage cost reduced ",
    "^increases the speed of your ghost wolf ",
    "^reduces the cost of your hamstring ",
    "^increases the radius of ",
    "^decreases the cooldown of kick ",
    "^decreases the cooldown of feign death ",
    "^reduces the cooldown of grounding totem ",
    "^reduces the cooldown of your shifting power ",
    "^increases all resistances by %d+ and ",
    "^increases resistances to all schools ",
    "^increases your spell resistances ",
    "^increases fire resistance by ",
    "^your spells pierce %d+ magical resistances",
    "^enemy is inflicted with the bleakwood curse ",
    "^reflects %a+ spells back ",
    "^reduces your damage taken by %d+%% in the battle ring ",
    "^protects the wearer from being fully engulfed ",
    "^increases your damage against undead ",
    "^harmful spell casts and attacks against furbolg ",
    "^harmful spell casts against demons ",
    "^melee and ranged attacks against demons ",
    "^summon loren ravenlock ",
    "^blasts enemies in front of you with the power of wind, fire",
    "^causes nearby players to dance$",
    "^place a traveler's sign ",
    "^receive cenarius' gift ",
    "^in a forest or grassland, ",
    "^melee attacks deal %d+ additional %a+ damage against frozen targets$",
    "^increases strength by %d+ while carrying a full inventory$",
    "^when struck by a harmful spell, the caster of that spell ",
    "^gives the wearer a %d+%% chance of being able to resurrect ",
    "^prevents an attack that would otherwise kill you",
    "^on landing a killing blow that grants experience ",
    "^chance to embed a seed into enemy ",
    "^your well fed buffs metabolize ",
    "^increases your pet's armor ",
    "^increases your pet's maximum health ",
    "^gives invisibility ",
    "^heal your pet for ",
    "^absorb up to %d+ damage and stun yourself ",
    "^increases intellect by %d+ at night$",
    "^jumper cables ",
    "^while equipped, the wearer suffers less damage from falls$",
    "^knocks down all nearby enemies ",
    "^disorients the target",
    "^transforms? ",
    "^returns you to ",
    "^calls forth anathema$",
    "^calls forth benediction$",
    "^creates a portal",
    "^safely transport yourself ",
    "^rips the dimensional walls ",
    "^turns the target into a chicken ",
    "^disrupt a magnetic field ",
    "^lets you walk on water ",
    "^gain the ability to walk on water ",
    "^charms? t",
    "^fear all demons ",
    "^engage in mental combat ",
    "^finds the nearest treasure chest",
    "^right click to summon ",
    "^you feel at peace ",
    "^removes ",
    "^conjures a lily root ",
    "^casts your summon voidwalker spell ",
    "^reduces the mana cost of your next revive pet ",
    "^your next melee or ranged attack within %d+ sec will root ",
    "^refreshes the cooldown of fire ward ",
    "^perform a propellerstorm",
    " mana over %d+ sec%. must remain seated while drinking$",
    -- It only adds to the damage the weapon's own proc already counts.
    "^movement can generate static electricity$",
}

local rules = {}
for index, line in ipairs(lines) do
    rules[index] = { line, neutral }
end
Estimates.add(rules)
