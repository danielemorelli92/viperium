local _, addon = ...

-- Reads Honor, honorable kills and battleground wins on the player's own
-- client for battleground competitions. The pure helpers turn the client's
-- own localized combat strings into patterns; the adapters read the native
-- events and APIs, each guarded, and hand plain values to the competition
-- service. A missing string or API disables that source and shows up in the
-- diagnostics report instead of raising an error.
local Honor = {}
addon.BattlegroundHonor = Honor

-- Native global strings of CHAT_MSG_COMBAT_HONOR_GAIN on 1.60.1 (71139).
-- Kill messages also count as an honorable kill; the award line carries the
-- Honor for objectives and match rewards.
Honor.killFormats = {
    "COMBATLOG_HONORGAIN_EXHAUSTION1",
    "COMBATLOG_HONORGAIN_NO_RANK_EXHAUSTION1",
    "COMBATLOG_HONORGAIN",
    "COMBATLOG_HONORGAIN_NO_RANK",
}
Honor.awardFormats = { "COMBATLOG_HONORAWARD" }
Honor.maximumAmount = 100000
Honor.seenLines = 64

local magic = "^[%^%$%(%)%%%.%[%]%*%+%-%?]$"

--- Turns a client format string with exactly one integer conversion into an
--- anchored Lua pattern. Returns the pattern and the capture index of the
--- integer, or nil for anything else. Accepts positional conversions such as
--- "%2$d" used by some locales.
function Honor.pattern(format)
    if type(format) ~= "string" or #format == 0 or #format > 256 then
        return nil
    end
    local out, captures, amount, index = {}, 0, nil, 1
    while index <= #format do
        local char = format:sub(index, index)
        if char == "%" then
            if format:sub(index + 1, index + 1) == "%" then
                out[#out + 1], index = "%%", index + 2
            else
                local conversion, stop = format:match("^%d+%$([sd])()", index + 1)
                if not conversion then
                    conversion, stop = format:match("^([sd])()", index + 1)
                end
                if not conversion then
                    return nil
                end
                captures = captures + 1
                if conversion == "d" then
                    if amount then
                        return nil
                    end
                    amount = captures
                end
                out[#out + 1], index = conversion == "d" and "(%d+)" or "(.-)", stop
            end
        else
            out[#out + 1], index = char:find(magic) and "%" .. char or char, index + 1
        end
    end
    if not amount then
        return nil
    end
    return "^" .. table.concat(out) .. "$", amount
end

--- Builds the kill and award patterns from a table of global strings.
function Honor.patterns(globals)
    local rows = {}
    for _, group in ipairs({ { "kill", Honor.killFormats }, { "award", Honor.awardFormats } }) do
        for _, name in ipairs(group[2]) do
            local pattern, amount = Honor.pattern(globals[name])
            if pattern then
                rows[#rows + 1] = { kind = group[1], pattern = pattern, amount = amount }
            end
        end
    end
    return rows
end

--- Reads one honor chat line. Returns "kill" or "award" and the Honor amount.
function Honor.parse(text, patterns)
    if type(text) ~= "string" or #text > 512 then
        return nil
    end
    for _, row in ipairs(patterns) do
        local captures = { text:match(row.pattern) }
        if captures[1] ~= nil then
            local amount = tonumber(captures[row.amount])
            if addon.isInteger(amount, 0, Honor.maximumAmount) then
                return row.kind, amount
            end
            return nil
        end
    end
    return nil
end

-- Session counters for the diagnostics report.
function Honor.state(service)
    local state = service.honorState
    if not state then
        local api = service.platform.api
        local patterns = Honor.patterns(api)
        local hasKill, hasAward = false, false
        for _, row in ipairs(patterns) do
            hasKill, hasAward = hasKill or row.kind == "kill", hasAward or row.kind == "award"
        end
        state = {
            patterns = patterns,
            chat = hasKill and hasAward,
            seen = {},
            order = {},
            lines = 0,
            honor = 0,
            kills = 0,
            wins = 0,
            outside = 0,
            unread = 0,
            currency = 0,
            currencyAmount = 0,
        }
        service.honorState = state
    end
    return state
end

--- Whether the player stands in a battleground instance: true, false, or nil
--- when the client does not expose IsInInstance.
function Honor.inside(platform)
    local reader = platform.api.IsInInstance
    if type(reader) ~= "function" then
        return nil
    end
    local ok, inInstance, kind = pcall(reader)
    if not ok then
        return nil
    end
    inInstance, kind = platform:plain(inInstance), platform:plain(kind)
    return (inInstance == true or inInstance == 1) and kind == "pvp"
end

local function remember(state, line)
    if not addon.isInteger(line, 1, 9007199254740991) then
        return true
    end
    if state.seen[line] then
        return false
    end
    if #state.order >= Honor.seenLines then
        state.seen[table.remove(state.order, 1)] = nil
    end
    state.order[#state.order + 1], state.seen[line] = line, true
    return true
end

--- CHAT_MSG_COMBAT_HONOR_GAIN. `line` is the chat line ID used to drop a
--- repeated callback of the same message.
function Honor.chat(service, text, line)
    local platform = service.platform
    local state = Honor.state(service)
    text, line = platform:plain(text), platform:plain(line)
    local kind, amount = Honor.parse(text, state.patterns)
    if not kind then
        state.unread = state.unread + 1
        return false
    end
    if not remember(state, line) then
        return false
    end
    state.lines = state.lines + 1
    if not Honor.inside(platform) then
        state.outside = state.outside + 1
        return false
    end
    local at = platform:serverTime()
    local taken = 0
    if amount > 0 then
        state.honor = state.honor + amount
        taken = taken + service:battlegroundGain("honor", amount, at)
    end
    if kind == "kill" then
        state.kills = state.kills + 1
        taken = taken + service:battlegroundGain("kills", 1, at)
    end
    return taken > 0
end

-- The player's side in the battleground: 0 Horde, 1 Alliance.
local function faction(platform)
    local api = platform.api
    local side = platform:read(api.GetBattlefieldArenaFaction)
    if side == 0 or side == 1 then
        return side
    end
    local group = platform:read(api.UnitFactionGroup, "player")
    return (group == "Horde" and 0) or (group == "Alliance" and 1) or nil
end

--- PVP_MATCH_COMPLETE(winner) or UPDATE_BATTLEFIELD_STATUS. Without a winner
--- in the payload the native GetBattlefieldWinner is read. A win counts once
--- per battleground run.
function Honor.matchComplete(service, winner)
    local platform = service.platform
    if not Honor.inside(platform) then
        return false
    end
    winner = platform:plain(winner)
    if not addon.isInteger(winner, 0, 1) then
        winner = platform:read(platform.api.GetBattlefieldWinner)
    end
    local side = faction(platform)
    if not addon.isInteger(winner, 0, 1) or winner ~= side then
        return false
    end
    local taken = service:battlegroundGain("wins", 1, platform:serverTime())
    if taken > 0 then
        local state = Honor.state(service)
        state.wins = state.wins + 1
    end
    return taken > 0
end

--- CURRENCY_DISPLAY_UPDATE: counted for diagnostics only, so the owner can
--- compare the Honor currency change with the chat amounts in game.
function Honor.currency(service, currency, change)
    local platform = service.platform
    currency, change = platform:plain(currency), platform:plain(change)
    local constants = platform.api.Constants
    local consts = type(constants) == "table" and constants.CurrencyConsts
    local id = type(consts) == "table" and consts.CLASSIC_HONOR_CURRENCY_ID or 1901
    if currency == id and addon.isInteger(change, 1, Honor.maximumAmount) and Honor.inside(platform) then
        local state = Honor.state(service)
        state.currency, state.currencyAmount = state.currency + 1, state.currencyAmount + change
    end
end

--- Closes battleground runs when the player is outside a battleground.
function Honor.maintain(service, at)
    service:maintainBattleground(at, Honor.inside(service.platform))
end

--- Diagnostics lines.
function Honor.report(service)
    local L = addon.L
    local state = Honor.state(service)
    local instance = type(service.platform.api.IsInInstance) == "function"
    return {
        L.reportBattlegroundSources:format(state.chat and L.yes or L.no, instance and L.yes or L.no),
        L.reportBattlegroundHonor:format(state.lines, state.honor, state.kills, state.wins, state.outside),
        L.reportBattlegroundCurrency:format(state.currency, state.currencyAmount, state.unread),
    }
end
