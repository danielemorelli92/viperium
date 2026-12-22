local _, addon = ...
local Evidence = {}
addon.RewardEvidence = Evidence

-- Callers pass observations of the current character, not guesses based on
-- stale or linked professions. Only a successful relevant read is "observed".
function Evidence.profession(observed, learned, readable, name)
    if observed == true then
        return nil
    end
    if learned == false then
        return { reason = "rewardProfessionNotLearned" }
    end
    if learned == true and readable == true and addon.Profile.validText(name, 128) then
        return { action = "rewardOpenProfession", name = name }
    end
    return { reason = "rewardMissingObservation" }
end

function Evidence.external()
    return { reason = "rewardMissingExternalEvidence" }
end
