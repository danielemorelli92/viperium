local _, addon = ...
local Paladin = { classID = 2 }
addon.PaladinUpgrade = Paladin

-- Definition spell IDs and distinct learned ranks exposed by Forever.
local retTalents = {
    [20101] = "benediction",
    [20117] = "conviction",
    [20375] = "command",
    [20920] = "command",
    [20111] = "twoHanded",
    [20049] = "vengeance",
    [20066] = "repentance",
    [1310735] = "unsealed",
    [1311074] = "judgement",
    [1311084] = "champion",
}

function Paladin.retribution(combat, talents, mode)
    if mode and mode ~= "physical" or (not mode and combat.role and combat.role ~= "DAMAGER") then
        return nil
    end
    local ranks, total = {}, 0
    for _, talent in ipairs(talents) do
        local key = retTalents[talent.spellID]
        if key then
            ranks[key] = math.max(ranks[key] or 0, talent.rank)
        end
        total = total + talent.rank
    end
    local retPoints = 0
    for _, rank in pairs(ranks) do
        retPoints = retPoints + rank
    end
    local committed = (ranks.command or retPoints >= 3) and retPoints > total - retPoints
    local role = combat.role
    local damage = role == "DAMAGER"
    if mode == "physical" or damage or committed or role == nil then
        return ranks, damage or committed
    end
end

function Paladin.weights(ranks)
    -- The WoWSims Forever weights of the Unsealed Wrath build (2026-12-25),
    -- one unit being two attack power. Vengeance and Champion are inside the
    -- measured crit and Intellect: at full ranks these give those values.
    -- Percentage weights apply when the client can convert raw ratings.
    local vengeance = 1 + math.min(ranks.vengeance or 0, 3) * 0.035
    return {
        strength = 1.2,
        agility = 0.9,
        stamina = 0.18,
        intellect = 0.30 + math.min(ranks.champion or 0, 5) * 0.05,
        attackPower = 0.5,
        spellPower = 0.73,
        spellDamage = 0.73,
        holyDamage = 0.73,
        hit = 3.36,
        expertise = 2.67,
        crit = 1.11 * vengeance,
        haste = 1.03,
        weaponDps = 7.1,
    }, { hit = 33.6, expertise = 26.7, crit = 15.5 * vengeance, haste = 10.3 }
end

function Paladin.weaponWeights(ranks)
    local specialization = 1 + math.min(ranks.twoHanded or 0, 3) * 0.02
    local command = ranks.command and 0.35 or nil
    return specialization, command
end
