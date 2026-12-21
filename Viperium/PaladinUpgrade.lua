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
    if mode and mode ~= "physical" or (not mode and combat.preferred and combat.preferred ~= "DAMAGER") then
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
    local role = combat.preferred or combat.role
    local damage = role == "DAMAGER"
    if mode == "physical" or damage or committed or role == nil then
        return ranks, damage or committed
    end
end

function Paladin.weights(ranks)
    -- Planning weights for a hybrid melee build. Percentage weights apply
    -- when the client can convert raw ratings at the character's level.
    local vengeance = 1 + math.min(ranks.vengeance or 0, 3) * 0.035
    return {
        strength = 1,
        agility = 0.55,
        stamina = 0.18,
        intellect = 0.30 + math.min(ranks.champion or 0, 5) * 0.05,
        attackPower = 0.45,
        spellPower = 0.65,
        spellDamage = 0.65,
        holyDamage = 0.65,
        hit = 0.95,
        expertise = 0.85,
        crit = 0.72 * vengeance,
        haste = 0.65,
        weaponDps = 5.2,
    }, { hit = 25, crit = 14 * vengeance, haste = 13 }
end

function Paladin.weaponWeights(ranks)
    local specialization = 1 + math.min(ranks.twoHanded or 0, 3) * 0.02
    local command = ranks.command and 0.35 or nil
    return specialization, command
end
