local _, addon = ...
local PlayedTime = {}
addon.PlayedTime = PlayedTime

-- Reads the character's played time once per login without the chat line of
-- /played: the chat windows stop listening to TIME_PLAYED_MSG for the time of
-- one answer and listen again right after it. Private statistics only
-- (SPECIFICATION S3), nothing is shown or sent.
local DELAY, TIMEOUT = 12, 10
PlayedTime.__index = PlayedTime

function PlayedTime.new(platform)
    return setmetatable({ platform = platform, muted = {} }, PlayedTime)
end

function PlayedTime:restore()
    local muted = self.muted
    self.muted, self.waiting = {}, nil
    for _, frame in ipairs(muted) do
        frame:RegisterEvent("TIME_PLAYED_MSG")
    end
end

function PlayedTime:request()
    local api = self.platform.api
    if self.waiting or type(api.RequestTimePlayed) ~= "function" then
        return false
    end
    self.waiting = true
    local count = addon.isInteger(api.NUM_CHAT_WINDOWS, 1, 50) and api.NUM_CHAT_WINDOWS or 10
    for index = 1, count do
        local frame = api["ChatFrame" .. index]
        if
            type(frame) == "table"
            and type(frame.IsEventRegistered) == "function"
            and self.platform:read(frame.IsEventRegistered, frame, "TIME_PLAYED_MSG") == true
        then
            frame:UnregisterEvent("TIME_PLAYED_MSG")
            self.muted[#self.muted + 1] = frame
        end
    end
    -- Without an answer the chat listens again and nothing is recorded.
    api.C_Timer.After(TIMEOUT, function()
        if self.waiting then
            self:restore()
        end
    end)
    if not pcall(api.RequestTimePlayed) then
        self:restore()
        return false
    end
    return true
end

-- Once per session, away from the login burst.
function PlayedTime:enter()
    local timer = self.platform.api.C_Timer
    if self.scheduled or type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    self.scheduled = true
    timer.After(DELAY, function()
        if not addon.releaseBlocked then
            self:request()
        end
    end)
end

-- After every frame has had this event: the chat windows can listen again.
function PlayedTime:answered()
    if self.waiting then
        self.platform.api.C_Timer.After(0, function()
            self:restore()
        end)
    end
end
