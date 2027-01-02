local _, addon = ...
local L = addon.L

-- The sweep of Diagnostica > Blocchi: opens the pages of the addon and the
-- windows of the client that it uses, one a second, and after each one reads
-- whether the client's gamepad values carry the mark of Viperium
-- (GameWindows.lua). The step that leaves it is the cause of a later refusal.
local Sweep = { pace = 1, wait = 8 }
Sweep.__index = Sweep
addon.BlockedSweep = Sweep

--- `done()` is called after each step, to draw the rows.
function Sweep.new(core, ui, done)
    return setmetatable({ core = core, ui = ui, done = done, rows = {} }, Sweep)
end

local function firstQuest(platform)
    local log = platform.api.C_QuestLog
    if type(log) ~= "table" then
        return nil
    end
    for index = 1, platform:read(log.GetNumQuestLogEntries) or 0 do
        local info = platform:read(log.GetInfo, index)
        if type(info) == "table" and not info.isHeader and addon.Profile.id(info.questID) then
            return info.questID
        end
    end
end

-- The windows of the client, as the buttons of the pages open them. A step
-- returns false when this character has nothing to open. The profession window
-- is not here: it wants a real click, and a timer would be refused.
local windows = {
    {
        "lists",
        function(self)
            self.found = addon.GameWindows.listed(self.core.platform)
            return true
        end,
    },
    {
        "map",
        function(self)
            local maps = self.core.platform.api.C_Map
            local map = maps and self.core.platform:read(maps.GetBestMapForUnit, "player")
            return addon.WorldMap.show(self.core.platform, map)
        end,
    },
    {
        "quest",
        function(self)
            local quest = firstQuest(self.core.platform)
            return quest ~= nil and addon.Navigation.openQuest(self.core.platform, quest)
        end,
    },
    {
        "menu",
        function(self)
            self.ui:show()
            self.ui:navigate("diagnostics")
            local menu = self.ui.diagnostics and self.ui.diagnostics.characterMenu
            if not menu or not menu.SetMenuOpen then
                return false
            end
            menu:SetMenuOpen(true)
            menu:SetMenuOpen(false)
            return true
        end,
    },
    {
        "whisper",
        function(self)
            local platform, roster = self.core.platform, self.core.roster
            local own = roster and roster.members[self.core.character]
            if not own or not own.target then
                return false
            end
            -- To oneself, and nothing is sent: the line stays empty.
            addon.GameWindows.whisper(platform, own.target)
            if addon.WhisperWindow.frame then
                addon.WhisperWindow.frame:Hide()
            end
            return true
        end,
    },
}

function Sweep:steps()
    local steps, seen = {}, {}
    for _, group in ipairs(addon.Shell.groups) do
        for _, name in ipairs(group.pages) do
            local page = name:match("^%w+")
            if not seen[page] and page ~= "diagnostics" and addon.pageAvailable(page) then
                seen[page] = true
                steps[#steps + 1] = {
                    L.blockedPage:format(addon.Shell.caption(group)),
                    function()
                        self.ui:navigate(page)
                        return true
                    end,
                }
            end
        end
    end
    for _, window in ipairs(windows) do
        steps[#steps + 1] = { L.blockedActions[window[1]], window[2] }
    end
    -- A refusal comes only when the target changes: time for it to happen.
    steps[#steps + 1] = {
        L.blockedAfter,
        function()
            return true
        end,
        Sweep.wait,
    }
    return steps
end

local function set(list)
    local result = {}
    for _, name in ipairs(list) do
        result[name] = true
    end
    return result
end

--- Starts it. Returns the reason when it cannot, else nil.
function Sweep:start()
    local timer = self.core.platform.api.C_Timer
    if self.running then
        return nil
    elseif self.core.platform:inCombat() then
        return "blockedCombat"
    elseif not addon.GameWindows.gamepad(self.core.platform) then
        return "blockedNoGamepad"
    elseif type(timer) ~= "table" or type(timer.After) ~= "function" then
        return "blockedNoGamepad"
    end
    self.running, self.rows, self.index = true, {}, 0
    self.queue = self:steps()
    -- What is marked already has an older cause: a fresh /reload clears it.
    local before = addon.GameWindows.marks(self.core.platform)
    self.known = set(before)
    if before[1] then
        self.rows[1] = { name = L.blockedBefore, state = "error", marks = before }
    end
    self:next()
    return nil
end

function Sweep:finish()
    self.running = nil
    self.ui:show()
    self.ui:navigate("diagnostics")
    self.done()
end

function Sweep:next()
    self.index = self.index + 1
    local step = self.queue[self.index]
    if not step or addon.releaseBlocked then
        return self:finish()
    elseif self.core.platform:inCombat() then
        self.rows[#self.rows + 1] = { name = L.blockedCombat, state = "warn", marks = {} }
        return self:finish()
    end
    local refusals = addon.GameWindows.refusals
    local opened = addon.guard(step[2], self)
    self.core.platform.api.C_Timer.After(step[3] or Sweep.pace, function()
        local fresh = self.found or {}
        self.found = nil
        for _, name in ipairs(addon.GameWindows.marks(self.core.platform)) do
            if not self.known[name] then
                self.known[name] = true
                fresh[#fresh + 1] = name
            end
        end
        local refused = addon.GameWindows.refusals > refusals
        self.rows[#self.rows + 1] = {
            name = step[1],
            state = (fresh[1] or refused) and "error" or opened and "ok" or "skipped",
            marks = fresh,
            refused = refused,
        }
        self:next()
    end)
end
