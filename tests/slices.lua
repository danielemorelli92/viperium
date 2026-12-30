local addon, _, equal, test = ...

-- A frame and a profile clock that a test moves by hand.
local function fixture()
    local world = { now = 0 }
    local frame = {
        SetScript = function(_, _, callback)
            world.update = callback
        end,
    }
    local platform = {
        api = {
            debugprofilestop = function()
                return world.now
            end,
        },
    }
    world.slices = addon.Slices.new(platform, frame)
    return world
end

test("a long computation gives the frame back when its budget is spent", function()
    local world = fixture()
    local steps, result = 0, nil
    world.slices:run("a", function()
        for _ = 1, 10 do
            steps, world.now = steps + 1, world.now + 1
            addon.breathe()
        end
        return "ready"
    end, function(value)
        result = value
    end)
    world.update()
    equal(steps, addon.Slices.budget)
    equal(result, nil)
    equal(world.slices:busy("a"), true)
    local frames = 1
    while world.update do
        world.update()
        frames = frames + 1
        assert(frames < 20)
    end
    equal(steps, 10)
    equal(result, "ready")
    equal(world.slices:busy("a"), false)
    -- Outside a job the same code runs in one go.
    addon.breathe()
end)

test("a burst of requests runs once more at the end, with the latest one", function()
    local world = fixture()
    local seen = {}
    local function ask(value)
        world.slices:run("a", function()
            world.now = world.now + 5
            addon.breathe()
            return value
        end, function(answer)
            seen[#seen + 1] = answer
        end)
    end
    ask(1)
    world.update()
    ask(2)
    ask(3)
    for _ = 1, 10 do
        if world.update then
            world.update()
        end
    end
    equal(#seen, 1)
    equal(seen[1], 3)
    equal(world.update, nil)
end)

test("an error or a suspended version never leaves a job behind", function()
    local world = fixture()
    local done, heard
    local fault = addon.fault
    function addon.fault(issue)
        heard = issue
    end
    world.slices:run("a", function()
        error("expected")
    end, function()
        done = "a"
    end)
    world.slices:run("b", function()
        return true
    end, function()
        done = "b"
    end)
    world.update()
    addon.fault = fault
    assert(heard:find("expected", 1, true))
    equal(done, nil)
    world.update()
    equal(done, "b")
    equal(world.update, nil)
    world.slices:run("c", function()
        done = "c"
    end)
    local blocked = addon.releaseBlocked
    addon.releaseBlocked = true
    world.update()
    addon.releaseBlocked = blocked
    equal(done, "b")
    equal(world.update, nil)
end)
