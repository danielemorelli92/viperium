-- A guild for what is played at random (tests/random_*.lua). The numbers depend only on
-- the seed; each client has its own clock, and the messages arrive late, those of one
-- client in the order in which it sent them.
--   SEEDS=601-900 lua tests/run.lua random_loot    plays others than the usual ones
--   STORY=1 SEEDS=612-612 lua tests/run.lua ...    and tells what happens in them
local _, World = ...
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
    return api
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

--- A client that starts again with its saved values.
function Random:reload(player)
    local db = player.core and player.core.db or player.saved
    player.core, player.saved = nil, nil
    return self:connect(player, db)
end

--- Out of the game, until `reload`.
function Random.close(_, player)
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
