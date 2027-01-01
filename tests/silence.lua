local addon, World, equal, test = ...
local tools = assert(loadfile("tests/competition_tools.lua"))(addon, World, equal)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local groups = assert(loadfile("tests/groups_world.lua"))(addon, equal)

-- An event, a search, an announcement and a race of one member.
local function publish(author)
    local core = author.core
    core.platform.api.C_LFGList = {
        GetActivityInfoTable = function(id)
            return id == 81
                    and {
                        categoryID = 2,
                        fullName = "Spedizione",
                        minLevel = 12,
                        minLevelSuggestion = 15,
                        maxLevelSuggestion = 60,
                    }
                or nil
        end,
    }
    local start = tools.at(author) + 7200
    local made = { event = calendar.create(core) }
    made.search = groups.publish(core, { kind = "dungeon", activity = 81, start = start, xp = true })
    equal(core.announcements:save("Stasera alle 21", 24), "announcementSaved")
    made.race = tools.publish(core, { start = start })
    return made
end

local function has(player, made)
    local core = player.core
    return core.calendar:get(made.event) ~= nil
        and core.groups:get(made.search) ~= nil
        and addon.count(core.announcements:data() or {}) > 0
        and core.competitions:get(made.race) ~= nil
end

for _, seconds in ipairs({ 30, 300 }) do
    test(
        ("silence: who logs in during a boss of %d seconds gets everything after it"):format(seconds),
        function()
            local world, players = tools.guild(5)
            local author, late = players[1], players[5]
            local saved = tools.away(world, late)
            world:step(60)
            local made = publish(author)
            world:step(60)
            author.silenced = true
            world:step(2)
            tools.back(world, late, saved)
            world:step(seconds)
            equal(has(late, made), false)
            equal(world.refused, nil)
            author.silenced = nil
            world:step(60)
            equal(has(late, made), true)
        end
    )

    test(
        ("silence: who fights a boss of %d seconds asks for what was said meanwhile"):format(seconds),
        function()
            local world, players = tools.guild(5)
            local author, fighter = players[1], players[3]
            world:step(150)
            local inside = true
            fighter.core.platform.api.IsInInstance = function()
                return inside, inside and "raid" or "none"
            end
            fighter.silenced = true
            local made = publish(author)
            world:step(seconds)
            fighter.silenced = nil
            -- Between two bosses nobody asks.
            world.traffic = {}
            world:step(120)
            for _, packet in ipairs(world.traffic) do
                assert(packet.from ~= fighter or packet.message ~= "H", packet.prefix .. " at " .. packet.at)
            end
            equal(has(fighter, made), false)
            inside = false
            world:step(120)
            equal(has(fighter, made), true)
            -- Once for each visit.
            world.traffic = {}
            world:step(600)
            for _, packet in ipairs(world.traffic) do
                assert(packet.from ~= fighter or packet.message ~= "H", packet.prefix .. " at " .. packet.at)
            end
        end
    )
end

test("silence: what the player publishes meanwhile leaves when it ends", function()
    local world, players = tools.guild(5)
    local author, other = players[1], players[3]
    world:step(60)
    author.silenced = true
    local made = publish(author)
    world:step(900)
    equal(world.refused, nil)
    author.silenced = nil
    world:step(60)
    equal(has(other, made), true)
end)

test("silence: a refusal the client did not announce loses nothing", function()
    local world, players = tools.guild(3)
    local author, other = players[1], players[3]
    world:step(60)
    local untilAt = world.now + 20
    world.sendResult = function(packet)
        return packet.from == author and world.now < untilAt and 11 or 0
    end
    local made = publish(author)
    world:step(80)
    equal(has(other, made), true)
end)

test("silence: who asked while another fought is answered when that one comes out", function()
    local world, players = tools.guild(5)
    local author, other = players[1], players[3]
    world:step(150)
    for _, player in ipairs({ author, other }) do
        player.inside = true
        player.core.platform.api.IsInInstance = function()
            return player.inside, player.inside and "raid" or "none"
        end
        player.silenced = true
    end
    world:step(5)
    author.silenced = nil
    local made = publish(author)
    world:step(60)
    equal(has(other, made), false)
    author.silenced = true
    world:step(5)
    -- This question reaches only who did not write the event, nor the rest.
    other.silenced, other.inside = nil, false
    world:step(120)
    world.traffic = {}
    author.silenced, author.inside = nil, false
    world:step(180)
    equal(has(other, made), true)
    -- One packet to the guild and one back, not one for each member.
    equal(
        world:count(0, function(packet)
            return packet.message:sub(1, 1) == "Z"
        end),
        2
    )
end)

test("silence: a question that leaves as another starts to fight is answered too", function()
    local world, players = tools.guild(5)
    local author, other = players[1], players[3]
    world:step(150)
    other.silenced = true
    world:step(5)
    local made = publish(author)
    world:step(60)
    other.silenced = nil
    local before = other.core.silence.askedAt
    while other.core.silence.askedAt == before do
        world:step(0.5)
    end
    -- The question is written, and still waits its turn in the queue.
    author.silenced = true
    world:step(120)
    equal(has(other, made), false)
    author.silenced = nil
    world:step(180)
    equal(has(other, made), true)
end)

test("silence: a question lost in a fight is not hidden by one of another service after it", function()
    local world, players = tools.guild(5)
    local author, other = players[1], players[3]
    world:step(150)
    author.inside = true
    author.core.platform.api.IsInInstance = function()
        return author.inside, author.inside and "raid" or "none"
    end
    other.silenced = true
    world:step(5)
    local event = calendar.create(author.core)
    world:step(60)
    author.silenced = true
    world:step(5)
    other.silenced = nil
    world:step(120)
    author.silenced = nil
    world:step(20)
    other.core.announcements.transport:enqueue({ "H" })
    world:step(20)
    equal(other.core.calendar:get(event), nil)
    author.inside = false
    world:step(180)
    equal(other.core.calendar:get(event) ~= nil, true)
end)

test("silence: who logs in during a boss is answered also when it says something first", function()
    local world, players = tools.guild(5)
    local author, late = players[1], players[5]
    local saved = tools.away(world, late)
    world:step(60)
    local made = publish(author)
    world:step(60)
    author.silenced = true
    world:step(5)
    tools.back(world, late, saved)
    world:step(60)
    author.silenced = nil
    -- A word of it, heard at once, is not the question it asked before.
    late.core.sync:enqueue("B", "0123456789abcdef", nil, world.now, world.now + 20)
    world:step(60)
    equal(has(late, made), true)
end)

test("silence: a tournament made during a fight reaches who fought", function()
    local world, players = tools.guild(5)
    local author, fighter = players[1], players[3]
    local inside = true
    world:step(150)
    fighter.core.platform.api.IsInInstance = function()
        return inside, inside and "raid" or "none"
    end
    fighter.silenced = true
    world:step(2)
    local at = author.core.platform:serverTime()
    local own = author.core.competitions.tournaments
    equal(own:create("Torneo d'inverno", at - 3600, at + 86400, nil), "tournamentSaved")
    world:step(60)
    fighter.silenced, inside = nil, false
    world:step(120)
    equal(#fighter.core.competitions.tournaments:list(), 1)
end)

test("silence: after a night of many attempts who comes out tells of the last one too", function()
    local world, players = tools.guild(3)
    local fighter, inside = players[3], true
    world:step(150)
    fighter.core.platform.api.IsInInstance = function()
        return inside, inside and "raid" or "none"
    end
    for _ = 1, 20 do
        fighter.silenced = true
        world:step(5)
        fighter.silenced = nil
        world:step(5)
    end
    local ended = fighter.core.platform:serverTime() - 6
    inside, world.traffic = false, {}
    world:step(90)
    local told
    for _, packet in ipairs(world.traffic) do
        told = packet.from == fighter and packet.message:match("^Z|.*|(%d+)$") or told
    end
    assert(told and tonumber(told) >= ended, tostring(told))
end)
