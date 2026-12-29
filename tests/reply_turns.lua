local addon, World, equal, test = ...

test("who asks during a pause keeps its place, with the time of the question", function()
    local at, presence, members = 1000, "memberStatusOnline", {}
    local core = {
        roster = { members = members },
        platform = {
            serverTime = function()
                return at
            end,
        },
    }
    for _, name in ipairs({ "a", "b", "c", "d", "e" }) do
        members[name] = { presence = presence }
    end
    local free, served = 0, {}
    local turns = addon.ReplyTurns.new(core, function(sender, now, _, since)
        if now < free then
            return false
        end
        free = now + 5
        served[#served + 1] = sender .. since
    end)
    for _, sender in ipairs({ "a", "b", "c", "d", "e" }) do
        turns:ask(sender, 0, at)
    end
    equal(table.concat(served, " "), "a1000")
    -- One of them leaves the guild, one goes offline and one keeps only the app.
    members.c, members.d.presence = nil, "memberStatusOffline"
    members.e.presence = "memberStatusMobile"
    for now = 1, 40 do
        at = 1000 + now
        turns:tick(now)
    end
    equal(table.concat(served, " "), "a1000 b1000")
    equal(next(turns.waiting), nil)
    turns:ask("a", 41, at)
    equal(served[3], "a1040")
end)

test("every service that pauses between two answers serves who asks meanwhile", function()
    local world = World.new()
    local core = world:connect(world:player("Source", 5))
    local first, second = world:player("First", 5), world:player("Second", 5)
    world:connect(first)
    world:connect(second)
    world:step(100)
    local services = { gearOffers = core.gearOffers, recipes = core.recipes }
    for _, name in ipairs({ "announcements", "calendar", "discord", "groups" }) do
        services[name] = core[name].transport
    end
    for name, service in pairs(services) do
        local now, at = world.now, core.platform:serverTime()
        service.turns:ask(first.guid, now, at)
        service.turns:ask(second.guid, now, at)
        assert(service.turns.waiting[second.guid], name .. " forgets who asks during its pause")
    end
    world:step(40)
    for name, service in pairs(services) do
        equal(next(service.turns.waiting) == nil and name, name)
    end
end)
