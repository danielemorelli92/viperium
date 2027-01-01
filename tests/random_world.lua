-- A guild for what is played at random (tests/random_*.lua). The numbers depend only on
-- the seed; each client has its own clock, and the messages arrive late, those of one
-- client in the order in which it sent them. `world.bosses` sends members to fight.
--   SEEDS=601-900 lua tests/run.lua random_loot    plays others than the usual ones
--   STORY=1 SEEDS=612-612 lua tests/run.lua ...    and tells what happens in them
local addon, World = ...
local Random = setmetatable({}, { __index = World })
Random.__index = Random

local state

--- A number from 1 to `top`.
function Random.number(top)
    state = state * 48271 % 2147483647
    return state % top + 1
end

--- One of a list, nil when it is empty.
function Random.one(list)
    return #list > 0 and list[Random.number(#list)] or nil
end

--- One of { { weight, run }, ... }; the weights are out of a hundred, and what is
--- left does nothing.
function Random.act(actions, ...)
    local at = Random.number(100)
    for _, action in ipairs(actions) do
        at = at - action[1]
        if at <= 0 then
            return action[2](...)
        end
    end
end

function Random.new()
    local world = setmetatable(World.new(), Random)
    world.flying, world.arrivals = {}, {}
    return world
end

function Random:api(player)
    local world, api = self, World.api(self, player)
    function api.GetTime()
        return world.now + player.index * 12345
    end
    local instance = api.IsInInstance
    function api.IsInInstance(...)
        if player.raids then
            return true, "raid"
        end
        return instance and instance(...)
    end
    return api
end

-- Some members go and fight bosses, all together or a few at a time: the client refuses
-- what their addon sends and does not let it hear the others (tests/silence.lua).
function Random:fight()
    local number = Random.number
    for _, player in ipairs(self.players) do
        if player.fightEnds and self.now >= player.fightEnds then
            player.silenced, player.fightEnds, player.back = nil, nil, self.now
            player.raids = number(3) > 1 or nil
        elseif player.raids and not player.silenced and number(10) == 1 then
            player.raids = nil
        end
    end
    if number(20) == 1 then
        local many, ends = number(4) == 1, self.now + 20 + number(280)
        for _, player in ipairs(self.players) do
            if player.core and number(many and 2 or 6) == 1 then
                player.silenced, player.raids, player.fightEnds = true, true, ends
            end
        end
    end
end

--- Everybody is out of the raids.
function Random:calm()
    self.bosses = nil
    for _, player in ipairs(self.players) do
        player.silenced, player.raids, player.fightEnds = nil, nil, nil
    end
end

function Random:step(seconds)
    if self.bosses then
        self:fight()
    end
    World.step(self, seconds)
end

function Random:deliver()
    local messages, flying = self.messages, self.flying
    self.messages, self.flying = {}, {}
    for _, packet in ipairs(messages) do
        for _, recipient in ipairs(self.players) do
            local way = packet.from.index .. ">" .. recipient.index
            local late = (Random.number(self.lag or 1) - 1) / 2
            self.arrivals[way] = math.max(self.now + late, self.arrivals[way] or 0)
            flying[#flying + 1] = { at = self.arrivals[way], packet = packet, recipient = recipient }
        end
    end
    for _, item in ipairs(flying) do
        if item.at > self.now then
            self.flying[#self.flying + 1] = item
        else
            self:reach(item.packet, item.recipient)
        end
    end
end

-- What the game does before it saves (MainEvents.lua, PLAYER_LOGOUT).
local function leave(core)
    if core then
        addon.NoticeSession.checkpoint(core, core.platform:serverTime(), true)
    end
end

--- A client that starts again with its saved values.
function Random:reload(player)
    leave(player.core)
    local db = player.core and player.core.db or player.saved
    player.core, player.saved = nil, nil
    return self:connect(player, db)
end

--- Out of the game, until `reload`.
function Random.close(_, player)
    leave(player.core)
    player.saved, player.core = player.core.db, nil
end

function Random:tell(...)
    if os.getenv("STORY") then
        print(math.floor(self.now), ...)
    end
end

--- Plays the seeds from 1 to `count` with `run(wrong)`, where `wrong(text)` says what
--- is not as it should be, and fails with all of it.
function Random.play(count, run)
    local first, last = (os.getenv("SEEDS") or "1-" .. count):match("^(%d+)%-(%d+)$")
    local problems = {}
    for seed = assert(tonumber(first), "SEEDS needs FIRST-LAST"), tonumber(last) do
        state = seed * 7919 + 13
        -- The identifiers and the waits of the addon too, so that a seed played alone
        -- tells the same story as among others.
        math.randomseed(seed)
        Random.number(1)
        local function wrong(text)
            problems[#problems + 1] = ("seed %d: %s"):format(seed, text)
        end
        local ok, problem = xpcall(function()
            run(wrong)
        end, debug.traceback)
        if not ok then
            wrong(problem)
        end
    end
    assert(#problems == 0, table.concat(problems, "\n"))
end

return Random
