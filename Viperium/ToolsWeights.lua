local _, addon = ...
-- The arrows of Backpack+, the bags of World of Tools, where only that addon can
-- draw: they follow the weights of a scale, and a scale can be made by hand there. Who
-- keeps Viperium for the gear (ToolsOverlap) gets one with the weights of Viperium for
-- the build in play, chosen for this character alone. World of Tools reads the names of
-- the scales when it starts, so the scale counts from the next /reload (seen in 1.4.2;
-- to be seen in the game).
local Weights = {}
addon.ToolsWeights = Weights

-- World of Tools keeps this many scales at most, and no weight above this one.
local SCALES, LIMIT = 20, 999

-- Its name of each of our statistics, per point and per 1%.
local points = {
    strength = "str",
    agility = "agi",
    stamina = "sta",
    intellect = "int",
    spirit = "spi",
    armor = "armor",
    weaponDps = "dps",
    rangedDps = "rdps",
    attackPower = "ap",
    rangedAttackPower = "rap",
    feralAttackPower = "fap",
    mana = "mp5",
    defense = "def",
    blockValue = "blockv",
}
local percents = {
    crit = "crit",
    hit = "hit",
    haste = "haste",
    expertise = "exp",
    dodge = "dodge",
    parry = "parry",
    blockRating = "block",
}
local schools = { "holyDamage", "fireDamage", "natureDamage", "frostDamage", "shadowDamage", "arcaneDamage" }

local function roleOf(context, weights)
    local scale = context.scale
    if scale == "TANK" or scale == "feralBear" or context.role == "TANK" then
        return "tank"
    elseif scale == "HEALER" or context.role == "HEALER" then
        return "healer"
    elseif scale == "caster" then
        return "caster"
    elseif (weights.rangedAttackPower or 0) > 0 or context.attack == "ranged" then
        return "ranged"
    end
    return (weights.strength or 0) >= (weights.agility or 0) and "melee_str" or "melee_agi"
end

--- The weights of a context (Upgrade.context) as World of Tools writes them: the
--- weights and the role they are for. Nil without weights.
function Weights.of(context)
    local ours = context and context.weights
    if not ours then
        return nil
    end
    local role, list = roleOf(context, ours), {}
    local function set(name, value)
        if type(value) == "number" and value == value and value > 0 then
            list[name] = math.floor(math.min(LIMIT, value) * 1000 + 0.5) / 1000
        end
    end
    for stat, name in pairs(points) do
        set(name, ours[stat])
    end
    local spells = role == "caster" or role == "healer"
    for stat, name in pairs(percents) do
        local factor = context.ratingFactors and context.ratingFactors[stat]
        local value = context.percentWeights and context.percentWeights[stat]
            or factor and factor > 0 and (ours[stat] or 0) / factor
        set(spells and (stat == "crit" or stat == "hit") and "spell" .. name or name, value)
    end
    -- Spell Power gives both damage and healing: it counts once.
    if role == "healer" then
        set("heal", ours.healing or ours.spellPower)
    else
        set("sdmg", ours.spellDamage or ours.spellPower)
        set("heal", ours.healing)
    end
    local school = 0
    for _, stat in ipairs(schools) do
        school = math.max(school, ours[stat] or 0)
    end
    set("school", school)
    return next(list) and list or nil, role
end

local function character(core)
    local own = core.platform.api.WorldOfToolsCharDB
    return type(own) == "table" and own or nil
end

local function scales(core)
    local account = core.platform.api.WorldOfToolsDB
    if type(account) ~= "table" then
        return nil
    elseif type(account.bagsScales) ~= "table" then
        account.bagsScales = {}
    end
    return account.bagsScales
end

-- One for each character: the scales are of the account.
local function nameOf(core)
    local member = core.roster and core.roster.members[core.character]
    local name = member and type(member.target) == "string" and member.target:gsub('["|%c]', "") or ""
    return ("Viperium " .. (name:match("^%S+") or "")):sub(1, 40):gsub("%s+$", "")
end

local function idOf(core)
    return "viperium-" .. tostring(core.character)
end

--- The scale chosen in World of Tools for this character, false for its own choice;
--- nil where it cannot be told.
function Weights.chosen(core)
    local own = character(core)
    return own and (type(own.bagsScaleId) == "string" and own.bagsScaleId or false)
end

local function find(all, id)
    for name, entry in pairs(all) do
        if type(entry) == "table" and entry.id == id then
            return name, entry
        end
    end
end

--- Writes the scale of this character and chooses it. Only after the player kept
--- Viperium. False while the build is not known or with no room for one more.
function Weights.give(core)
    local own, all = character(core), scales(core)
    local builds = own and all and addon.GearBeside.builds(core)
    local loadout = builds and (builds.loadout or builds.active)
    local list, role = Weights.of(loadout and loadout.context)
    if not list then
        return false
    end
    local id = idOf(core)
    local known = find(all, id)
    if not known and (addon.count(all) >= SCALES or all[nameOf(core)] ~= nil) then
        return false
    end
    all[known or nameOf(core)] = { id = id, w = list, base = role }
    own.bagsScaleId = id
    return true
end

--- Chooses again the scale of before (Weights.chosen) and takes ours away.
function Weights.take(core, before)
    local own, all = character(core), scales(core)
    if not own or not all then
        return
    end
    local id = idOf(core)
    if own.bagsScaleId == id then
        own.bagsScaleId = before or nil
    end
    local known = find(all, id)
    if known then
        all[known] = nil
    end
end

--- The weights of today in the scale, while it is still the chosen one.
function Weights.renew(core)
    return Weights.chosen(core) == idOf(core) and Weights.give(core)
end
