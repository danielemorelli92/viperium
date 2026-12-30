-- Several roles declared by one member: profile, wire, filters, group offer
-- and the role that values equipment.
local addon, World, equal, test = ...
local Profile, Directory, Codec = addon.Profile, addon.MemberDirectory, addon.ProfileCodec
local now = 1700000000

local function roles(combat)
    return table.concat(Directory.combatRoles({ combat = combat }), " ")
end

test("a member plays every declared role, else the one of the active build", function()
    equal(roles({ role = "DAMAGER" }), "DAMAGER")
    equal(roles({ role = "DAMAGER", preferred = "TANK" }), "TANK")
    equal(roles({ role = "DAMAGER", preferred = "TANK", preferredRoles = 3 }), "TANK HEALER")
    equal(roles({}), "")
    -- An earlier version that changed the role alone wins over an old mask.
    equal(roles({ preferred = "DAMAGER", preferredRoles = 3 }), "DAMAGER")
    equal(roles({ preferred = "TANK", preferredRoles = "x" }), "TANK")
    equal(Directory.hasRole({ combat = { preferred = "TANK", preferredRoles = 3 } }, "HEALER"), true)
    equal(Directory.hasRole({ combat = { preferred = "TANK", preferredRoles = 3 } }, "DAMAGER"), false)
end)

test("equipment is valued for the declared role of the active build", function()
    local both = { preferred = "TANK", preferredRoles = 3 }
    local function played(role)
        both.role = role
        return Profile.playedRole(both)
    end
    equal(played("HEALER"), "HEALER")
    equal(played("TANK"), "TANK")
    equal(played("DAMAGER"), "TANK")
    equal(Profile.playedRole({ role = "HEALER" }), nil)
    both.role = "HEALER"
    local context = addon.Upgrade.context({ classID = 11, level = 60 }, { combat = both }, 4)
    equal(context.role, "HEALER")
end)

test("several roles travel in a record earlier versions skip", function()
    local combat = { observedAt = now, role = "HEALER", preferred = "TANK", preferredRoles = 3 }
    local body = Codec.encode({ combat = combat })
    -- The one role earlier versions read, and a skill line they ignore.
    assert(body:find("B|" .. now .. "|HEALER|HEALER|", 1, true))
    assert(body:find("W|4294967295|3|7|" .. now .. "|roles", 1, true))
    local read = Codec.decode(body, now)
    equal(read.combat.preferred, "HEALER")
    equal(roles(read.combat), "TANK HEALER")
    equal(read.combat.skills, nil)
    -- A relay hands over the same record.
    equal(Codec.encode({ combat = read.combat }), body)
    -- One role, or none, needs no record of its own.
    combat.preferredRoles = nil
    assert(not Codec.encode({ combat = combat }):find("W|", 1, true))
    -- A mask of a later version is ignored, never fatal for the profile.
    read = Codec.decode((body:gsub("|3|7|", "|9|15|")), now)
    equal(roles(read.combat), "HEALER")
end)

test("the roles of the profile are saved, survive a reading and are offered in Gruppi", function()
    local world = World.new()
    local player = world:player("Bothroles", 1)
    player.combatRole = "HEALER"
    local core = world:connect(player)
    world:step(8)
    local function combat()
        return core.profiles:localProfile(player.guid).combat
    end
    equal(core.profiles:setPreferredRoles(8), false)
    core.groups:chooseRoles(4)
    assert(core.profiles:setPreferredRoles(3))
    equal(core.groups:myRoles(), 3)
    core.profiles:markProfileDirty("combat", true)
    world:step(8)
    equal(combat().preferredRoles, 3)
    equal(combat().role, "HEALER")
    -- What is chosen for a group afterwards counts there only.
    core.groups:chooseRoles(2)
    equal(core.groups:myRoles(), 2)
    equal(roles(combat()), "TANK HEALER")
    assert(core.profiles:setPreferredRoles(4))
    equal(combat().preferred, "DAMAGER")
    equal(combat().preferredRoles, nil)
    assert(core.profiles:setPreferredRoles(0))
    equal(combat().preferred, nil)
    equal(roles(combat()), "HEALER")
end)

test("the roles and the main character chosen in the profile are told to the guild", function()
    local world = World.new()
    local player, reader = world:player("Bothroles", 1), world:player("Reader", 6)
    player.combatRole = "DAMAGER"
    local core, other = world:connect(player), world:connect(reader)
    world:step(8)
    other.profiles:requestMemberProfile(player.guid)
    world:step(35)
    equal(roles(other.profiles:memberProfile(player.guid).combat), "DAMAGER")
    local function told(change)
        local from = world.now
        assert(change())
        world:step(20)
        equal(
            world:count(from, function(packet)
                return packet.from == player and packet.message == "I"
            end),
            1
        )
        assert(other.profiles.stale[player.guid])
        other.profiles:requestMemberProfile(player.guid)
        world:step(35)
        equal(other.profiles.stale[player.guid], nil)
        return other.profiles:memberProfile(player.guid)
    end
    local saved = told(function()
        return core.profiles:setPreferredRoles(3)
    end)
    equal(roles(saved.combat), "TANK HEALER")
    saved = told(function()
        return core.profiles:setMainCharacter(player.guid)
    end)
    equal(saved.link.main, player.guid)
end)

test("the other declared role is the one an item may also be good for", function()
    local combat = { preferred = "TANK", preferredRoles = 3 }
    local service = {
        core = {
            profiles = {
                memberProfile = function()
                    return { combat = combat }
                end,
            },
        },
        loadoutOwned = function(_, _, mode)
            return { context = { scale = mode or "feralBear" } }
        end,
    }
    local member = { guid = "me", classID = 11, level = 52 }
    local names = addon.L.upgradeRoleDruid
    equal(addon.DungeonLoot.builds(service, member).other.label, names.HEALER)
    combat.preferredRoles = 5
    equal(addon.DungeonLoot.builds(service, member).other.label, names.physical)
    combat.preferredRoles = nil
    equal(addon.DungeonLoot.builds(service, member).other.label, names.physical)
end)

test("the list of members names a main profession before a secondary one", function()
    local values = {
        { id = 165, name = "Leatherworking", rank = 285 },
        { id = 393, name = "Skinning", rank = 290 },
        { id = 129, name = "First Aid", rank = 300 },
    }
    local view = setmetatable({
        profileFor = function()
            return { professions = { values = values } }
        end,
    }, { __index = addon.MembersView })
    equal(view:craftLine({}), "Skinning 290, Leatherworking 285")
    values = { values[1], values[3] }
    equal(view:craftLine({}), "Leatherworking 285")
    values = { values[2], { id = 185, name = "Cooking", rank = 120 } }
    equal(view:craftLine({}), "First Aid 300")
    values = {}
    equal(view:craftLine({}), "")
end)
