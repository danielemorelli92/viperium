local addon, _, equal, test = ...
local Walk = addon.DungeonWalk
-- The dungeons of the original game, each played by its rooms and its kills.
local tools = assert(loadfile("tests/dungeon_walk_tools.lua"))(addon)
local at, journey = tools.at, tools.journey

local depths = "blackrockDepths"
local function descent(route)
    local state = Walk.run({}, depths, 1000)
    Walk.choose(state, route)
    local active = {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(depths, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    return state, enter, dead, active
end

test("Blackrock Depths asks for the way first", function()
    local state, enter = descent(nil)
    local id, plan = enter("Detention Block")
    equal(id, nil)
    equal(#plan.choose, 4)
    Walk.choose(state, "emperor")
    id, plan = enter("Detention Block")
    equal(id, "lock")
    equal(plan.choose, nil)
    equal(plan.total, 9)
    local record = { dungeonWalk = state }
    state.route = "gone"
    equal(Walk.run(record, depths, 1001).route, nil, "a way that is no more")
end)

test("The lock of the Highway never comes before what it shuts", function()
    local state, enter, dead = descent("all")
    for _, id in ipairs({ 227, 230 }) do
        dead(id)
    end
    for _, id in ipairs({ "prisoners", "corridor" }) do
        state.skipped[id] = 1000
    end
    local id, plan = enter("East Garrison")
    equal(id, "fineous", "the garrison is on the way out of the arena")
    assert(plan.step.tips["East Garrison"], "a word about the wheel")
    dead(234)
    dead(231)
    state.done.monument = 1000
    dead(232)
    state.skipped.vault = 1000
    equal(enter("East Garrison"), "baelgar")
    local open = plan.step
    plan = select(2, enter("Shadowforge City"))
    local before = plan.way
    state.done.lock = 1000
    id, plan = enter("Shadowforge City")
    equal(id, "baelgar", "still possible from the entrance")
    assert(plan.way ~= before and open ~= plan.step and plan.step.tip, "by another way")
    equal(plan.step.title, "Bael'Gar")
    dead(235)
    state.done.lock = nil
    equal(enter("East Garrison"), "lock")
end)

test("The way of the emperor goes by its rooms and its kills", function()
    local _, enter, dead = descent("emperor")
    equal(enter("East Garrison"), "lock")
    equal(enter("West Garrison"), "angerforge", "beyond the bridge the lock is open")
    dead(236)
    equal(enter("West Garrison"), "argelmach")
    dead(237)
    local id, plan = enter("The Grim Guzzler")
    equal(id, "phalanx")
    equal(#plan.asides, 2)
    equal(enter("Chamber of Enchantment"), "flamelash", "by another door")
    dead(242)
    equal(enter("Mold Foundry"), "seven")
    dead(243)
    equal(enter("The Lyceum"), "braziers")
    equal(enter("The Iron Hall"), "magmus")
    dead(244)
    dead(2790)
    id, plan = enter("The Imperial Seat")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("The way of the key turns back to the shrine", function()
    local state, enter, dead, active = descent("key")
    equal(enter("Detention Block"), "gerstahn")
    dead(227)
    local id, plan = enter("Detention Block")
    equal(id, "arena")
    equal(plan.asides[1].id, "corridor")
    active[3981] = "ready"
    equal(enter("Detention Block"), "prisoners")
    active[3981] = nil
    dead(230)
    equal(enter("Ring of the Law"), "fineous")
    equal(enter("Shrine of Thaurissan"), "shrine", "on the way")
    dead(234)
    dead(231)
    id, plan = enter("Hall of Crafting")
    equal(id, "shrine")
    equal(plan.boss[1], "monument")
    state.done.monument = 1000
    equal(enter("Shrine of Thaurissan"), "incendius")
    dead(232)
    equal(enter("Dark Iron Highway"), "baelgar")
    dead(235)
    equal(enter("Dark Iron Highway"), nil)
end)

test("A quest makes a step of a detour and says what to take", function()
    local state, enter, _, active = descent("emperor")
    active[4136] = "on"
    local _, plan = enter("The Grim Guzzler")
    equal(plan.total, 10)
    equal(#plan.asides, 1, "Hurley alone is still a detour")
    local step = Walk.of(depths, 9543)
    equal(#Walk.quests(step, active), 1)
    active[4136] = "ready"
    equal(#Walk.quests(step, active), 0)
    equal(#Walk.quests(Walk.of(depths, 9019), { [4003] = "ready" }), 1)
    Walk.go(state, step)
    local id = enter("East Garrison")
    equal(id, "ribbly")
end)

test("What the group has walked past does not come back", function()
    local _, enter, dead = descent("key")
    dead(230)
    local id, plan = enter("East Garrison")
    equal(id, "fineous", "without Gerstahn")
    equal(plan.total, 5)
    equal(plan.done, 1)
end)

test("A step chosen by hand stays in front until it is over", function()
    local state, enter, dead = descent("emperor")
    dead(236)
    local step = Walk.of(depths, 9033)
    Walk.go(state, step)
    equal(state.done[9033], nil, "open again")
    equal(enter("The Lyceum"), "angerforge")
    dead(236)
    equal(enter("The Lyceum"), "braziers")
    step = Walk.of(depths, 9537)
    Walk.go(state, step)
    Walk.skip(state, step, 1000)
    equal(enter("The Lyceum"), "braziers")
end)

test("Scholomance puts in front the room of the crypt the group is in", function()
    local school = "scholomance"
    local state = Walk.run({}, school, 1000)
    Walk.choose(state, "gandling")
    local active = {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(school, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = enter("The Reliquary")
    equal(id, "rattlegore")
    equal(plan.total, 8)
    equal(#plan.asides, 2, "Kirtonos and Jandice")
    active[5341] = "on"
    equal(enter("The Reliquary"), "southshore")
    active[5341] = nil
    dead(2811)
    id, plan = enter("The Great Ossuary")
    equal(id, "polkelt")
    assert(plan.way, "to the locked door")
    equal(enter("The Viewing Room"), "classroom", "a detour, but on the way")
    equal(enter("Headmaster's Study"), "polkelt")
    id, plan = enter("Vault of the Ravenian")
    equal(id, "ravenian", "in any order")
    equal(plan.strategy, true)
    dead(2812)
    dead(2808)
    id, plan = enter("Hall of Secrets")
    equal(id, "krastinov")
    assert(plan.way and plan.step.path["Hall of Secrets"], "back through the study")
    for _, boss in ipairs({ 2802, 2803, 2806, 2807 }) do
        dead(boss)
    end
    id, plan = enter("Headmaster's Study")
    equal(id, "gandling")
    equal(plan.strategy, true)
    dead(2801)
    id, plan = enter("Headmaster's Study")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Scholomance with every boss passes by Ras before the crypt", function()
    local school = "scholomance"
    local state = Walk.run({}, school, 1000)
    Walk.choose(state, "all")
    local function front(room)
        Walk.reach(state, room, 1000)
        return Walk.plan(state, room, {}).step.id
    end
    equal(front("The Reliquary"), "jandice")
    equal(front("The Viewing Room"), "classroom")
    assert(state.done[11622], "with a key of theirs")
    local step, boss = Walk.encounter(school, 2810)
    Walk.kill(state, step, boss[1], 1000)
    assert(state.skipped.classroom)
end)

test("Maraudon goes by the side the group came in from", function()
    local cave, state = "maraudon", nil
    local active = {}
    local function start(route)
        state = Walk.run({}, cave, 1000)
        Walk.choose(state, route)
    end
    local function enter(room)
        Walk.reach(state, room, 1000, active)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(cave, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    start("both")
    equal(enter("Foulspore Cavern"), "noxxion")
    dead(422)
    equal(enter("The Noxious Hollow"), "razorlash")
    dead(423)
    local id, plan = enter("Poison Falls")
    equal(id, "vyletongue")
    equal(plan.asides[1].id, "meshlok")
    dead(424)
    active[7044] = "ready"
    equal(enter("Vyletongue Seat"), "celebras")
    dead(425)
    equal(enter(""), "ritual")
    equal(enter("Earth Song Falls"), "gizlock")
    dead(427)
    dead(426)
    id, plan = enter("Zaetar's Grave")
    equal(id, "theradras")
    equal(plan.strategy, true)
    dead(429)
    id, plan = enter("Zaetar's Grave")
    equal(id, "rotgrip")
    assert(plan.way)
    dead(428)
    equal(enter("Zaetar's Grave"), nil)

    start("purple")
    equal(enter("The Wicked Grotto"), "vyletongue")
    equal(enter("Earth Song Falls"), "gizlock", "beyond the jump Celebras is over")
    start("scepter")
    id, plan = enter("Earth Song Falls")
    equal(id, "gizlock")
    equal(plan.total, 4)
end)

test("Lower Blackrock Spire goes by the kills and by the named rooms", function()
    local spire = "lowerBlackrockSpire"
    local state = Walk.run({}, spire, 1000)
    local function shown(room, id, level)
        local plan = Walk.plan(state, room)
        equal(plan.step.id, id)
        local step = plan.step
        equal(step.floors and step.floors[room] or step.level, level)
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(spire, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(shown("Blackrock Spire", "omokk", "ogres").total, 7)
    equal(shown("Mok'Doom", "omokk", "ogres").strategy, true)
    dead(267)
    assert(shown("Mok'Doom", "voshgajin", "ogres").way)
    assert(shown("Tazz'Alaor", "voshgajin", "trollsUp").way)
    dead(268)
    shown("Tazz'Alaor", "voone", "trollsDown")
    dead(269)
    shown("Tazz'Alaor", "smolderweb", "trollsDown")
    shown("Skitterweb Tunnels", "smolderweb", "worgs")
    dead(270)
    equal(shown("Hordemar City", "zigris", "worgs").asides[1].id, "urok")
    equal(shown("Halycon's Lair", "halycon", "worgs").strategy, true)
    dead(274)
    equal(shown("Halycon's Lair", "halycon", "worgs").boss[1], 10268)
    dead(273)
    shown("Halycon's Lair", "zigris", "worgs")
    dead(272)
    shown("Hordemar City", "wyrmthalak", "worgs")
    equal(shown("Chamber of Battle", "wyrmthalak", "arena").strategy, true)
    dead(275)
    equal(Walk.plan(state, "Chamber of Battle").step, nil)
end)

-- Kills the steps of a dungeon one after the other from a room, and returns
-- the order in which the window proposes them.
local function order(dungeon, rooms)
    local state, list = Walk.run({}, dungeon, 1000), {}
    for _ = 1, 20 do
        local room = rooms[#list + 1] or rooms[#rooms]
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room)
        if not plan.step then
            return table.concat(list, " ")
        end
        list[#list + 1] = plan.step.id
        for _, boss in ipairs(plan.step.bosses) do
            Walk.kill(state, plan.step, boss[1], 1000)
        end
    end
end

test("Wailing Caverns ends with the escort from the entrance", function()
    local gully, chasm, crag = "Screaming Gully", "Winding Chasm", "Crag of the Everliving"
    equal(
        order("wailingCaverns", { "", "Pit of Fangs", gully, chasm, crag, crag, "", "Dreamer's Rock" }),
        "anacondra cobrahn pythas skum serpentis verdan naralex mutanus"
    )
    local state = Walk.run({}, "wailingCaverns", 1000)
    equal(at(state, chasm), "pythas", "the group chose the other wing first")
    equal(at(state, crag), "anacondra", "the tunnel below the Crag proves nothing")
    local step, boss = Walk.encounter("wailingCaverns", 592)
    Walk.kill(state, step, boss[1], 1000)
    equal(select(2, at(state, "Dreamer's Rock")).step.id, "skum")
end)

test("The Deadmines passes the doors by the rooms beyond them", function()
    equal(
        order("deadmines", { "", "Mast Room", "Goblin Foundry", "", "Ironclad Cove" }),
        "rhahkzor sneed gilnid cannon smite greenskin vancleef"
    )
    local state = Walk.run({}, "deadmines", 1000)
    Walk.reach(state, "Ironclad Cove", 1000)
    equal(at(state, "Ironclad Cove"), "smite")
end)

test("Shadowfang Keep and Razorfen Kraul go by the kills alone", function()
    equal(
        order("shadowfangKeep", { "" }),
        "rethilgore adamant razorclaw silverlaine springvale odo fenrus nandos arugal"
    )
    equal(order("razorfenKraul", { "" }), "jargba aggem ramtusk roogug agathelos charlga willix")
    local state = Walk.run({}, "shadowfangKeep", 1000)
    local step, boss = Walk.encounter("shadowfangKeep", 2751)
    Walk.kill(state, step, boss[1], 1000)
    local plan = Walk.plan(state, "")
    equal(plan.step.id, "razorclaw", "who took the stairs may still go back to the kitchen")
end)

test("Stratholme goes by one side, by the other or by both", function()
    local hall = "stratholme"
    local state = Walk.run({}, hall, 1000)
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, {})
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(hall, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(#select(2, enter("King's Square")).choose, 3)
    Walk.choose(state, "living")
    local id, plan = enter("King's Square")
    equal(id, "timmy")
    equal(#plan.asides, 3)
    equal(plan.total, 5)
    equal(enter("The Hall of Lights"), "malor", "past Timmy")
    dead(476)
    equal(enter("The Hoard"), "willey")
    dead(475)
    equal(enter("The Scarlet Bastion"), "galford", "Timmy does not come back")
    id, plan = enter("The Crimson Throne")
    equal(id, "galford", "his archive comes before Balnazzar")
    assert(plan.way, "back to the library")
    dead(477)
    dead(478)
    equal(enter("The Crimson Throne"), nil)
    Walk.choose(state, "all")
    equal(enter("Festival Lane"), "key")
    equal(enter("Elders' Square"), "key")
    dead(482)
    equal(enter("Elders' Square"), "aurius")
    equal(enter("The Gauntlet"), "aurius")
    state.done.aurius = 1000
    equal(enter("The Gauntlet"), "nerubenkan")
    dead(480)
    dead(479)
    equal(enter("Slaughter Square"), "ramstein", "the square is open: Maleki is dead")
    dead(483)
    id, plan = enter("Slaughter Square")
    equal(id, "rivendare")
    equal(plan.way ~= nil, true)
    equal(select(2, enter("The Slaughter House")).strategy, true)
    dead(484)
    equal(enter("The Slaughter House"), nil)
    state = Walk.run({}, hall, 1000)
    Walk.choose(state, "undead")
    for _, fight in ipairs({
        { "nerubenkan", 480 },
        { "anastari", 479 },
        { "maleki", 481 },
        { "barthilas", 482 },
    }) do
        equal(enter("The Gauntlet"), fight[1])
        dead(fight[2])
    end
    equal(enter("The Gauntlet"), "ramstein")
    equal(Walk.encounter(hall, 2799).id, "skul", "a rare one has its strategy")
end)

test("Upper Blackrock Spire goes by its rooms, one encounter for Gyth and Rend", function()
    local spire = "upperBlackrockSpire"
    local state, active = Walk.run({}, spire, 1000), {}
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(spire, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = enter("Hall of Blackhand")
    equal(id, "runes", "the entrance hall may have this name")
    equal(plan.total, 5)
    equal(enter("Dragonspire Hall"), "runes")
    equal(enter("Hall of Binding"), "emberseer", "the door is open: the runes are out")
    dead(3062)
    active[4768] = "on"
    equal(enter("The Rookery"), "tablet")
    active[4768] = nil
    id, plan = enter("The Rookery")
    equal(id, "rend")
    equal(#plan.asides, 2)
    active[5127] = "on"
    equal(enter("Hall of Blackhand"), "goraluk")
    active[5127] = nil
    equal(enter("Blackrock Stadium"), "rend")
    dead(3063)
    assert(state.done[10339], "Gyth stands for both")
    active[5127] = "on"
    equal(enter("Blackrock Stadium"), "beast", "Goraluk is behind the group")
    dead(3068)
    id, plan = enter("The Furnace")
    equal(id, "drakkisath")
    equal(plan.asides[1].id, "valthalak")
    assert(plan.way and not plan.strategy, "the way back to the throne")
    equal(select(2, enter("Spire Throne")).strategy, true)
    dead(3069)
    id, plan = enter("Spire Throne")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Zul'Farrak goes on by the kills, without rooms", function()
    local city = "zulfarrak"
    local state = Walk.run({}, city, 1000)
    Walk.choose(state, "chief")
    local active = {}
    local function front()
        local plan = Walk.plan(state, "Zul'Farrak", active)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(city, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local id, plan = front()
    equal(id, "theka")
    equal(plan.total, 6)
    equal(#plan.asides, 1, "Antu'sul")
    dead(596)
    dead(597)
    equal(front(), "cages")
    dead(598)
    equal(front(), "stairs", "the cages were opened")
    dead(599)
    equal(front(), "weegli")
    active[2768] = "on"
    state.done.weegli = 1000
    equal(front(), "bly", "with his quest")
    active[2768] = nil
    id, plan = front()
    equal(id, "ukorz")
    equal(#plan.asides, 3)
    dead(600)
    id, plan = front()
    equal(id, nil)
    equal(plan.done, plan.total)
    Walk.choose(state, "all")
    equal(front(), "antusul")
end)

test("Uldaman goes from the three dwarves to Archaedas", function()
    local active = {}
    local enter, dead = journey("uldaman", "all", active)
    active[2284] = "on"
    equal(enter("Hall of the Keepers"), "paladin")
    active[2284] = nil
    local id, plan = enter("Hall of the Keepers")
    equal(id, "dwarves")
    equal(plan.total, 9)
    dead(548)
    equal(enter("Dig Two"), "revelosh")
    dead(547)
    id, plan = enter("Map Chamber")
    equal(id, "ironaya")
    assert(plan.way, "the staff, before the fight")
    id, plan = enter("Echomok Cavern")
    equal(id, "sentinel", "Ironaya left behind")
    equal(plan.strategy, true)
    equal(plan.asides[1].id, "annora")
    dead(1887)
    equal(enter("Temple Hall"), "keeper")
    dead(551)
    id, plan = enter("Temple Hall")
    equal(id, "galgann")
    equal(plan.step.floors["Temple Hall"], "caves")
    dead(552)
    equal(enter("The Stone Vault"), "grimlok")
    dead(553)
    equal(enter("Hall of the Crafters"), "keepers")
    id = enter("Khaz'goroth's Seat")
    equal(id, "archaedas", "beyond the door the four are dead")
    dead(554)
    id, plan = enter("Khaz'goroth's Seat")
    equal(id, nil)
    equal(plan.done, plan.total)
end)

test("Uldaman from the back starts at the Obsidian Sentinel", function()
    local enter, dead = journey("uldaman", "back")
    local id, plan = enter("")
    equal(id, "sentinel")
    equal(plan.total, 6)
    dead(552)
    id = enter("Dig Three")
    equal(id, "grimlok", "the ones passed by stay behind")
    equal(journey("uldaman", "annora")(""), "annora")
end)

-- One wing of Dire Maul: `shown` is the step in front, `dead` ends a fight.
local function maul(wing, route)
    local state, active = Walk.run({}, wing, 1000), {}
    if route then
        Walk.choose(state, route)
    end
    local function shown(id)
        local plan = Walk.plan(state, "", active)
        equal(plan.step and plan.step.id, id)
        assert(id == nil or plan.way and not plan.strategy, "the map, no room has a name")
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(wing, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function done(id)
        local step = shown(id).step
        for _, boss in ipairs(step.bosses) do
            Walk.kill(state, step, boss[1], 1000)
        end
    end
    return shown, dead, done, active, state
end

test("Dire Maul East: the whole way, or the jump without Pusillin", function()
    local shown, dead, done = maul("direMaulEast", "all")
    equal(shown("pusillin").total, 6)
    dead(2792)
    shown("lethtendris")
    dead(345)
    shown("hydrospawn")
    dead(344)
    shown("zevrim")
    dead(343)
    done("ironbark")
    equal(shown("alzzin").asides[1].id, "isalien")
    dead(346)
    shown(nil)
    shown, dead, done = maul("direMaulEast", "jump")
    done("jump")
    shown("below")
    dead(344)
    dead(343)
    done("ironbark")
    dead(346)
    equal(shown(nil).total, 5)
end)

test("Dire Maul West: the pylons by hand, all proved by Immol'thar", function()
    local shown, dead, done, active, state = maul("direMaulWest")
    done("pylon1")
    shown("tendris")
    dead(350)
    done("portico")
    equal(shown("kalendris").asides[1].id, "tsuzee")
    dead(348)
    done("pylon2")
    dead(347)
    done("pylon3")
    done("cell")
    shown("pylons")
    dead(349)
    assert(state.done.pylon4 and state.done.pylon5)
    shown("prince")
    active[7631] = "on"
    shown("dreadsteed")
    dead(2793)
    active[7703] = "on"
    equal(#Walk.quests(shown("prince").step, active), 1)
    dead(361)
    shown(nil)
end)

test("Dire Maul North: the tribute leaves the guards alive, the other way does not", function()
    local shown, dead, done, active = maul("direMaulNorth", "tribute")
    equal(shown("sneak").asides[1].id, "library")
    done("sneak")
    active[7481] = "on"
    done("library")
    for _, id in ipairs({ "key", "trap", "tannin", "suit", "disguise" }) do
        done(id)
    end
    shown("king")
    dead(368)
    done("tribute")
    shown(nil)
    shown, dead, done, active = maul("direMaulNorth", "all")
    for index, id in ipairs({ "moldar", "kreeg", "fengus" }) do
        shown(id)
        dead(361 + index)
    end
    done("courtyard")
    equal(shown("slipkik").asides[1].id, "knot")
    dead(365)
    active[5525] = "ready"
    done("knot")
    dead(366)
    shown("chorush")
    dead(368)
    shown(nil)
end)

test("Onyxia's Lair names no room: her pull is after the Warders", function()
    local state = Walk.run({}, "onyxiasLair", 1000)
    local plan = Walk.plan(state, "")
    equal(plan.step.id, "warders")
    assert(plan.way)
    local step, boss = Walk.encounter("onyxiasLair", 1084)
    equal(step.id, "onyxia")
    Walk.kill(state, step, boss[1], 1000)
    plan = Walk.plan(state, "Onyxia's Lair")
    equal(plan.step, nil)
    equal(plan.done, 2)
end)

test("Gnomeregan keeps Grubbis in front on the ledge over the Hall of Gears", function()
    local enter, dead, state = journey("gnomeregan", nil, {})
    local id, plan = enter("The Hall of Gears")
    equal(id, "grubbis")
    assert(plan.way)
    dead(2769)
    assert(state.skipped.grubbis, "nobody climbs back")
    equal(enter("The Hall of Gears"), "electrocutioner")
    dead(2770)
    equal(enter("Launch Bay"), "pummeler")
    dead(2771)
    id, plan = enter("Engineering Labs")
    equal(id, "thermaplugg")
    equal(plan.step.floors[plan.room], "bay", "down the elevator first")
    id, plan = enter("Tinkers' Court")
    equal(id, "thermaplugg")
    equal(plan.strategy, true)
    dead(2772)
    equal(enter("Tinkers' Court"), nil)
end)

test("Blackfathom Deeps goes by the kills, then by the rooms of the temple", function()
    local enter, dead = journey("blackfathomDeeps", nil, {})
    local id, plan = enter("The Pool of Ask'ar")
    equal(id, "ghamoora")
    equal(plan.strategy, true)
    dead(2697)
    equal(enter("The Pool of Ask'ar"), "sarevess")
    dead(2699)
    dead(2704)
    equal(enter(""), "lorgus")
    dead(2710)
    id, plan = enter("Moonshrine Ruins")
    equal(id, "kelris")
    equal(#plan.asides, 2)
    equal(enter("The Forgotten Pool"), "serrakis")
    dead(2766)
    equal(enter("Moonshrine Sanctum"), "braziers")
    equal(enter("Aku'mai's Lair"), "akumai")
end)

test("Razorfen Downs goes from the gong to the top of the spiral", function()
    local enter, dead = journey("razorfenDowns", nil, {})
    equal(enter("The Caller's Chamber"), "tutenkash")
    dead(2780)
    local id, plan = enter("The Murder Pens")
    equal(id, "mordresh")
    equal(plan.asides[1].id, "plaguemaw")
    dead(2782)
    equal(enter("Spiral of Thorns"), "glutton")
    dead(2784)
    id, plan = enter("Spiral of Thorns")
    equal(id, "amnennar")
    assert(plan.way)
    dead(2785)
    equal(enter("Spiral of Thorns"), nil)
end)

test("The small dungeons go boss by boss, with their detours aside", function()
    local state
    local function shown(room, id)
        local plan = Walk.plan(state, room, {})
        equal(plan.step and plan.step.id, id)
        return plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(state.key, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    state = Walk.run({}, "ragefireChasm", 1000)
    equal(shown("Cleft of Shadow", "oggleflint").total, 4)
    dead(2733)
    shown("", "bazzalan")
    dead(2734)
    dead(2735)
    shown("", nil)

    state = Walk.run({}, "stockade", 1000)
    dead(2756)
    equal(shown("", "dextren").asides[1].id, "bruegal")
    dead(2759)
    dead(2757)
    dead(2758)
    equal(shown("", "bazil").total, 5)

    state = Walk.run({}, "scarletLibrary", 1000)
    assert(shown("Huntsman's Cloister", "loksey").way)
    dead(446)
    assert(shown("Gallery of Treasures", "doan").way)
    dead(447)
    shown("Athenaeum", "key")

    state = Walk.run({}, "scarletGraveyard", 1000)
    equal(shown("Chamber of Atonement", "vishas").strategy, true)
    dead(444)
    equal(shown("Forlorn Cloister", "thalnos").asides[1].id, "rares")
    equal(shown("Honor's Tomb", "thalnos").strategy, true)
    dead(445)
    shown("Honor's Tomb", nil)

    state = Walk.run({}, "scarletArmory", 1000)
    assert(shown("Footman's Armory", "herod").way)
    equal(shown("Hall of Champions", "herod").strategy, true)

    state = Walk.run({}, "scarletCathedral", 1000)
    equal(shown("Chapel Gardens", "mograine").asides[1].id, "fairbanks")
    dead(450)
    assert(state.done[3977], "one encounter for both")
    shown("Crusader's Chapel", nil)
end)
