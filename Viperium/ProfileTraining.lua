local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Training = {}
addon.ProfileTraining = Training

local function money(copper)
    return L.trainingMoney:format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function value(sample)
    return type(sample) == "table" and sample.value or nil
end

local function listing(services)
    local entries = {}
    for _, service in ipairs(services) do
        local details = {}
        if service.rank and service.rank ~= "" then
            details[#details + 1] = Widgets.display(service.rank)
        elseif service.rankNumber and service.rankNumber > 0 then
            details[#details + 1] = L.profileTalentRankOnly:format(service.rankNumber)
        end
        if service.minimum and service.minimum > 0 then
            details[#details + 1] = L.profileLevelShort:format(service.minimum)
        end
        if service.cost then
            details[#details + 1] = money(service.cost)
        end
        if service.blocked then
            details[#details + 1] = L.trainingBlocked
        end
        entries[#entries + 1] = {
            title = Widgets.display(service.name),
            detail = table.concat(details, " · "),
            icon = service.icon,
            spell = service.spell,
        }
    end
    return entries
end

function Training.entries(balanceSample, bookSample, trainerSample, mode, class, level)
    local spells, trainer, balance = value(bookSample), value(trainerSample), value(balanceSample)
    local title = type(balance) == "number" and L.trainingBalance:format(money(balance))
        or L.trainingBalanceUnknown
    if mode == "known" then
        local entries = {}
        for _, spell in ipairs(spells or {}) do
            entries[#entries + 1] = {
                title = Widgets.display(spell.name),
                detail = Widgets.display(spell.rank),
                icon = spell.icon,
            }
        end
        return title, spells and L.trainingKnownCount:format(#entries) or L.trainingBookPending, entries
    elseif trainer and (not level or trainer.level >= level) then
        local missing, total, unpriced = addon.TrainingReader.missing(trainer, spells)
        local note = #missing == 0 and L.trainingNone
            or (unpriced and L.trainingPartialTotal or L.trainingTotal):format(money(total))
        return title, note, listing(missing), trainer
    end
    local missing, total = addon.TrainingReader.estimate(class, level, spells)
    if missing then
        local note = #missing == 0 and L.trainingEstimatedNone
            or L.trainingEstimatedTotal:format(money(total))
        return title, note, listing(missing), nil, true
    end
    return title, L.trainingTrainerPending, {}
end
