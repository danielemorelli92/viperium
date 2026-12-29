local _, addon = ...
-- Counts how often the client tells the end of a battleground and its honor, for
-- the report of the tests. Debug builds only.

function addon.startBgAutoDiagnostic(session)
    if addon.debugBuild ~= true or addon.releaseBlocked or session.bgAutoDiagnostic then
        return
    end
    local state = { complete = 0, reward = 0, honor = 0, unknown = 0 }
    session.bgAutoDiagnostic = state
    local observer = CreateFrame("Frame")
    local function register(event)
        local ok, result = pcall(observer.RegisterEvent, observer, event)
        return ok and result ~= false
    end
    local function bump(key)
        state[key] = math.min(255, state[key] + 1)
    end
    state.completeHook = register("PVP_MATCH_COMPLETE")
    state.rewardHook = register("POST_MATCH_CURRENCY_REWARD_UPDATE")
    observer:SetScript("OnEvent", function(_, event, reward)
        if addon.debugBuild ~= true or addon.releaseBlocked then
            return
        end
        if event == "PVP_MATCH_COMPLETE" and state.completeHook then
            bump("complete")
        elseif event == "POST_MATCH_CURRENCY_REWARD_UPDATE" and state.rewardHook then
            bump("reward")
            local ok, honor = pcall(function()
                local row = session.platform:plain(reward)
                if type(row) ~= "table" then
                    return nil
                end
                local id = session.platform:plain(row.currencyType)
                if addon.isInteger(id, 1, 4294967295) then
                    return id == 1792
                end
            end)
            if not ok or honor == nil then
                bump("unknown")
            elseif honor then
                bump("honor")
            end
        end
    end)
end
