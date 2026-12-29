local addon, World, equal, test = ...

-- What happens when a part of the addon breaks: the others go on, and the error
-- is told once.
local function listening(run)
    local heard, before = {}, rawget(_G, "geterrorhandler")
    rawset(_G, "geterrorhandler", function()
        return function(problem)
            heard[#heard + 1] = problem
        end
    end)
    local ok, problem = pcall(run, heard)
    rawset(_G, "geterrorhandler", before)
    assert(ok, problem)
end

-- Base.lua alone: the runner makes the shared `addon.fault` strict.
local function base()
    local fresh = {}
    assert(loadfile("Viperium/Base.lua"))("Viperium", fresh)
    return fresh
end

test("a caught error goes in the debug log, or to the client once for each message", function()
    listening(function(heard)
        local fresh, logged = base(), {}
        fresh.fault("first")
        fresh.fault("first")
        fresh.fault("second")
        equal(table.concat(heard, " "), "first second")
        fresh.DebugLog = {
            capture = function(issue)
                logged[#logged + 1] = issue
            end,
        }
        fresh.fault("third")
        equal(#heard, 2)
        equal(table.concat(logged, " "), "third")
        -- As many as a broken session can need, and no more.
        for index = 1, 100 do
            fresh.guard(error, "wave " .. index)
        end
        equal(#heard, 50)
    end)
end)

test("a guarded call gives back its result and tells its failure", function()
    listening(function(heard)
        local fresh = base()
        local function divide(a, b)
            return b == 0 and error("by zero") or a / b
        end
        equal(fresh.guard(divide, 6, 3), 2)
        equal(#heard, 0)
        equal(fresh.guard(divide, 6, 0), nil)
        equal(#heard, 1)
        assert(heard[1]:find("by zero", 1, true))
    end)
end)

test("a service that breaks stops neither the others nor the session", function()
    local world = World.new()
    local core = world:connect(world:player("Leader", 1))
    world:step(3)
    assert(core:ready())
    local turns = { calendar = 0, guildCopies = 0, release = 0 }
    for name in pairs(turns) do
        local tick = core[name].tick
        core[name].tick = function(...)
            turns[name] = turns[name] + 1
            return tick(...)
        end
    end
    local function broken()
        error("a malformed row")
    end
    core.awardLog.tick, core.crafting.tick, core.crafting.start = broken, broken, broken
    listening(function(heard)
        world:step(2)
        core:rosterChanged()
        world:step(3)
        assert(core:ready() and core.refreshAt)
        for name, count in pairs(turns) do
            equal(count, 10, name)
        end
        equal(#heard, 1)
    end)
end)

test("a profile that cannot be written is told, and the next one asked for leaves", function()
    local owners, sent = { "Player-1-00000001", "Player-1-00000002" }, {}
    local sync = addon.ProfileSync.new({
        readLocal = function(owner)
            -- A reading with no moment, as a broken saved profile could hold.
            local link = owner == owners[1] and {} or { observedAt = 1000 }
            return { link = link }, { owner }, link
        end,
        send = function(message, peer)
            sent[#sent + 1] = peer .. " " .. message:sub(1, 1)
            return "sent"
        end,
    })
    listening(function(heard)
        sync:receive(("V|%016x|%s|0"):format(1, owners[1]), "First", 10)
        sync:receive(("V|%016x|%s|0"):format(2, owners[2]), "Second", 10)
        sync:tick(11, true)
        equal(#heard, 1)
        equal(table.concat(sent, ", "), "Second D")
    end)
end)
