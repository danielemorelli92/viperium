local addon, _, equal, test = ...
local Walk = addon.DungeonWalk
-- The dungeons and the raid new in Forever, each played by its rooms and its kills.
local tools = assert(loadfile("tests/dungeon_walk_tools.lua"))(addon)
local journey = tools.journey

-- Seen in the game on 2026-12-28: after Katerina the room was the dungeon.
test("After a kill below, Alcaz Prison stays on the floor below", function()
    local prison, below, unnamed = "alcazPrison", "Maximum Security", "Alcaz Prison"
    local state = Walk.run({}, prison, 1000)
    local function enter(room)
        local plan = Walk.plan(state, room)
        Walk.note(state, room, plan.step.id)
        return Walk.plan(state, room)
    end
    local function dead(id)
        local step, boss = Walk.encounter(prison, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    dead(3410)
    dead(3403)
    equal(enter(unnamed).room, unnamed)
    dead(3418)
    equal(enter(unnamed).room, below)
    enter(below)
    equal(enter(unnamed).room, below, "the last hall may have no name")
    dead(3409)
    equal(enter(unnamed).room, below)
    enter(below)
    equal(enter(unnamed).room, unnamed, "back up the stairs")
    dead(3418)
    Walk.leave(state)
    equal(enter(unnamed).room, unnamed, "in again through the portal")
end)

test("Alcaz Prison goes by the kills above and by the room below", function()
    local prison, below = "alcazPrison", "Maximum Security"
    local state = Walk.run({}, prison, 1000)
    local function dead(id)
        local step, boss = Walk.encounter(prison, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function shown(room, id)
        local plan = Walk.plan(state, room)
        equal(plan.step.id, id)
        equal(plan.door, nil)
        equal(plan.strategy, false)
        assert(plan.way, "the map, with the strategy behind a button")
        return plan
    end
    equal(shown("", "cazass").total, 5)
    dead(3410)
    shown("", "wrex")
    dead(3403)
    shown("", "katerina")
    equal(shown(below, "katerina").arrived, true)
    dead(3418)
    shown("", "blazeroar")
    shown(below, "blazeroar")
    dead(3409)
    assert(shown(below, "questioner").way:find("Mason", 1, true))
    shown("", "questioner")
    dead(3415)
    local plan = Walk.plan(state, "")
    equal(plan.step, nil)
    equal(plan.done, 5)
end)

-- Checks what each room shows after the kills before it: { encounters..., }
-- then { room, step, level, whether it is the strategy }.
local function follow(dungeon, stages)
    local state = Walk.run({}, dungeon, 1000)
    for _, stage in ipairs(stages) do
        if type(stage) == "number" then
            local step, boss = Walk.encounter(dungeon, stage)
            Walk.kill(state, step, boss[1], 1000)
        else
            local plan = Walk.plan(state, stage[1])
            equal(plan.step and plan.step.id, stage[2], stage[1])
            if plan.step then
                local floors = plan.step.floors
                equal(floors and floors[stage[1]] or plan.step.level, stage[3], stage[2])
                equal(plan.strategy, stage[4] == true, stage[2])
                assert(plan.strategy or plan.way, stage[2])
            end
        end
    end
end

test("Hall of Thanes goes around by the cave to Plunder", function()
    follow("hallOfThanes", {
        { "", "faldrim", "hall" },
        { "Anvilmar's Rest", "faldrim", "hall", true },
        3493,
        { "Anvilmar's Rest", "magmatus", "hall" },
        { "Dark Iron Ingress", "magmatus", "hall", true },
        3495,
        { "Dark Iron Ingress", "plunder", "hall" },
        { "The Hall of Thanes", "plunder", "hall" },
        { "", "plunder", "hall", true },
        3494,
        { "", "durgen", "hall" },
        { "Reliquary of Kings", "durgen", "hall", true },
        3496,
        { "Reliquary of Kings" },
    })
end)

test("Ruins of Lordaeron goes around the palace, Viktor also last", function()
    follow("ruinsOfLordaeron", {
        { "", "witherfang", "ruins" },
        { "King's Alley", "witherfang", "ruins", true },
        3353,
        { "King's Alley", "baron", "ruins" },
        3355,
        { "Lordamere Overlook", "viktor", "ruins" },
        { "Market Street", "abandoned", "ruins", true },
        3357,
        { "Market Street", "bjork", "ruins" },
        3412,
        { "Lordaeron Graveyard", "rathmael", "ruins", true },
        3354,
        { "Lordaeron Graveyard", "viktor", "ruins" },
        3411,
        { "Lordamere Overlook" },
    })
end)

test("Excavation Site leaves Highland Horror aside", function()
    follow("excavationWetlands", {
        { "", "saltspine", "wetlands" },
        { "Lost Marsh", "saltspine", "wetlands", true },
        3480,
        { "Lost Marsh", "shadetooth", "wetlands" },
        { "Stalker's Thicket", "shadetooth", "wetlands", true },
        3481,
        { "Lost Dig Site", "guardian", "wetlands" },
        { "Site of the Guardian", "guardian", "wetlands", true },
        3482,
        { "Site of the Guardian" },
    })
end)

test("In the City of Dalaran the room puts its boss in front", function()
    follow("cityOfDalaran", {
        { "Sewer", "atrexis", "sewers" },
        { "The Underbelly", "atrexis", "sewers", true },
        3311,
        { "The Underbelly", "anomaly", "sewers" },
        { "Dalaran", "anomaly", "city" },
        { "Path of Renewal", "enigma", "city", true },
        3301,
        { "Magus Commerce Exchange", "sentinel", "city", true },
        3302,
        3298,
        { "The Violet Hold", "devourer", "city", true },
        { "Runeweaver Square", "ancient", "city", true },
        3300,
        { "Cantrips & Crows", "ancient", "sewers" },
        3299,
        { "The Violet Citadel", "shade", "city" },
        3303,
        { "Dalaran" },
    })
    local state = Walk.run({}, "cityOfDalaran", 1000)
    local plan = Walk.plan(state, "", { [96987] = "on" })
    equal(plan.total, 8, "the tome is a step for who has its quest")
end)

test("Shaper's Terrace follows the four panels and offers the rest", function()
    local crater = "shapersTerrace"
    local active = {}
    local function start(route)
        local state = Walk.run({}, crater, 1000)
        Walk.choose(state, route)
        return state,
            function(room)
                Walk.reach(state, room, 1000)
                local plan = Walk.plan(state, room, active)
                Walk.note(state, room, plan.step and plan.step.id)
                return plan.step and plan.step.id, plan
            end,
            function(id)
                local step, boss = Walk.encounter(crater, id)
                Walk.kill(state, step, boss[1], 1000)
            end
    end
    local plains = "The Verdant Plains"
    local _, enter, dead = start("nanaya")
    local id, plan = enter(plains)
    equal(id, "cinder")
    equal(plan.total, 6)
    equal(plan.asides[1].id, "titanosaur")
    id, plan = enter("Ruby Spring")
    equal(id, "cinder")
    equal(plan.strategy, true)
    equal(enter("Watcher's Overlook"), "snowtalon", "in any order")
    dead(3503)
    dead(3597)
    id, plan = enter("Walk of Communion")
    equal(id, "vitrix")
    assert(plan.way, "to the cave")
    dead(3600)
    id, plan = enter("Walk of Communion")
    equal(id, "venomridge", "the two raptors are a detour")
    equal(plan.asides[1].id, "hunters")
    dead(3501)
    equal(enter("Botanical Grounds"), "bolt")
    dead(3505)
    active[95926], active[97049] = "on", "on"
    equal(enter(plains), "fragment")
    equal(enter("Pillar of Assimilation"), "nanaya")
    active[95926], active[97049] = nil, nil
    dead(3502)
    id, plan = enter("Pillar of Assimilation")
    equal(id, nil)
    equal(plan.done, plan.total)
    _, enter, dead = start("all")
    dead(3503)
    equal(enter(plains), "titanosaur")
    for _, encounter in ipairs({ 3498, 3597, 3600, 3499 }) do
        dead(encounter)
    end
    equal(enter(plains), "matriarch")
    dead(3507)
    id, plan = enter("Shaper's Plateau")
    equal(id, "thunderhoof")
    equal(plan.asides[1].id, "kingop")
end)

test("Krol'dok goes by the kills, Toof by the one of Mugg too", function()
    for _, room in ipairs({ "", "Krol'dok Stronghold" }) do
        local enter, dead, state = journey("kroldokStronghold", "all")
        local id, plan = enter(room)
        equal(id, "grox")
        equal(plan.total, 6)
        equal(plan.strategy, false)
        dead(3452)
        equal(enter(room), "ashka", "Grox passed by")
        dead(3449)
        equal(enter(room), "toof", "Ashka passed by")
        dead(3451)
        assert(state.done[264773], "Mugg is beyond the bridge of Toof")
        id, plan = enter(room)
        equal(id, nil)
        equal(plan.done, plan.total)
    end
end)

test("The key of Krol'dok leaves out Nar'gurk and the bridge", function()
    local enter, dead, state = journey("kroldokStronghold", "key")
    local id, plan = enter("")
    equal(id, "zarmok")
    equal(plan.asides[1].id, "grox")
    dead(3452)
    id, plan = enter("")
    equal(id, "gate")
    equal(plan.asides[1].id, "ashka")
    Walk.kill(state, plan.step, "gate", 1000)
    id, plan = enter("")
    equal(id, "mugg")
    equal(plan.asides[1].id, "kroog")
    equal(plan.total, 3)
end)

test("Blackmaw Hold goes by its rooms outside and by the kills inside", function()
    local hold = "blackmawHold"
    local state = Walk.run({}, hold, 1000)
    Walk.choose(state, "all")
    local function enter(room)
        local plan = Walk.plan(state, room, {})
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(hold, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    equal(enter(""), "impaan")
    local id, plan = enter("Festering Grotto")
    equal(id, "withermaw", "the cave first")
    assert(plan.way and plan.step.floors["Festering Grotto"] == "grotto")
    dead(3315)
    equal(enter("Bonesnout's Thicket"), "bonesnout")
    dead(3322)
    id, plan = enter("Defiled Peak")
    equal(id, "impaan")
    equal(plan.strategy, true)
    dead(3316)
    equal(enter("Bonesnout's Thicket"), "spirit")
    equal(enter("Blackmaw Hold"), "spirit")
    dead(3336)
    id, plan = enter("Blackmaw Hold")
    equal(id, "north", "the way down, by hand")
    Walk.kill(state, plan.step, "north", 1000)
    equal(enter("Blackmaw Hold"), "bloodmane")
    dead(3327)
    equal(enter("Blackmaw Hold"), "descent")
    dead(3323)
    assert(state.done.descent, "the Behemoth proves it")
    equal(enter("Blackmaw Hold"), "varrox")
    dead(3334)
    id, plan = enter("Blackmaw Hold")
    equal(id, nil)
    equal(plan.done, 9)
end)

test("Straight to Varrox: the bridge, the jump and two fights", function()
    local state = Walk.run({}, "blackmawHold", 1000)
    Walk.choose(state, "varrox")
    local plan = Walk.plan(state, "Bonesnout's Thicket", {})
    equal(plan.step.id, "jump", "Bonesnout is not on this way")
    equal(plan.total, 3)
    Walk.kill(state, plan.step, "jump", 1000)
    equal(Walk.plan(state, "Blackmaw Hold", {}).step.id, "behemoth")
end)

test("The Barrow Deeps goes in the order of the entrance, then through the prison", function()
    local deeps, state = "barrowDeeps", nil
    local function enter(room)
        Walk.reach(state, room, 1000)
        local plan = Walk.plan(state, room)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(deeps, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local function start(route)
        state = Walk.run({}, deeps, 1000)
        Walk.choose(state, route)
    end
    start("north")
    for _, stop in ipairs({
        { 3483, "well" },
        { 3489, "khalith" },
        { 3484, "amethrax" },
        { 3491, "chillhowl" },
    }) do
        equal(enter("Shimmering Cavern"), stop[2])
        dead(stop[1])
    end
    equal(enter("Lair of the Seer"), "tangleclaw")
    dead(3486)
    equal(enter("Lair of the Seer"), nil)
    start("south")
    for _, stop in ipairs({ { 3486, "tangleclaw" }, { 3491, "chillhowl" }, { 3484, "amethrax" } }) do
        equal(enter("Blackmaw Den"), stop[2])
        dead(stop[1])
    end
    local id, plan = enter("Fungi Forest")
    equal(id, "khalith")
    assert(plan.way)
    id, plan = enter("Silken Hollow")
    equal(id, "khalith")
    equal(plan.strategy, true)
    dead(3489)
    equal(enter("Silken Hollow"), "well")
    Walk.choose(state, "prison")
    equal(enter("Shimmering Cavern"), "gate")
    equal(enter("Vor'danaar Prison"), "dellynar", "inside, the door is open")
    equal(enter("Prison of Desire"), "ravus", "either side first")
    dead(3485)
    equal(enter("Prison of Desire"), "dellynar")
    dead(3487)
    equal(enter("Vor'danaar Prison"), "sonya")
    dead(3490)
    id, plan = enter("Seat of the Raven")
    equal(id, "revive")
    equal(plan.strategy, false)
    assert(plan.way)
    id, plan = enter("Vault of Chains")
    equal(id, "umbrinoth", "the passage is open")
    equal(plan.strategy, true)
    dead(3488)
    equal(enter("Vault of Chains"), nil)
end)

test("Every room of the Barrow Deeps has its way and a line on the map it shows", function()
    local data = addon.DungeonWalkData.barrowDeeps
    local caves = { "Fungi Forest", "Silken Hollow", "Lucent Grotto", "Shimmering Cavern" }
    caves[5], caves[6] = "Blackmaw Den", "Lair of the Seer"
    for _, step in ipairs(data.steps) do
        for _, room in ipairs(caves) do
            equal((step.floors or {})[room] or step.level, "caves", step.id .. " " .. room)
            local arrived = step.rooms and step.rooms[1] == room
            assert(arrived or step.way[room] or step.id == "khalith" and step.way[1], step.id .. " " .. room)
            assert(arrived or step.path[room] or step.path[1], step.id .. " " .. room)
        end
    end
end)

test("The three wings of Hyjal Summit go in the order chosen", function()
    local raid, state = "hyjalSummit", nil
    local active = {}
    local function start(route)
        state = Walk.run({}, raid, 1000)
        Walk.choose(state, route)
    end
    local function enter(room)
        Walk.reach(state, room, 1000, active)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id)
        local step, boss = Walk.encounter(raid, id)
        Walk.kill(state, step, boss[1], 1000)
    end
    local starts = { north = "gloomlurker", east = "decay", south = "anara" }
    for route, first in pairs(starts) do
        start(route)
        local id, plan = enter("The Rootspire")
        equal(id, "bandalar")
        equal(plan.total, 13)
        dead(3337)
        equal(enter("Hyjal Summit"), first, "no room says the name of the raid")
    end
    start("south")
    dead(3337)
    equal(enter("Verdant Labyrinth"), "decay", "the wing the group is in goes first")
    equal(enter("Southern Peaks"), "anara")
    for _, id in ipairs({ 3341, 3342 }) do
        dead(id)
    end
    equal(enter(""), "stillwind")
    dead(3343)
    local id, plan = enter("Southern Peaks")
    equal(id, "gloomlurker")
    assert(plan.way and plan.step.path["Southern Peaks"], "back to the first platform")
    dead(3338)
    equal(enter("The Undergrove"), "gharalis")
    id, plan = enter("The Sunken Monolith")
    equal(id, "gharalis")
    equal(plan.strategy, true)
    dead(3345)
    equal(enter("Hyjal Caverns"), "kathris")
    equal(select(2, enter("Burial Chamber")).strategy, true)
    dead(3346)
    id, plan = enter("Burial Chamber")
    equal(id, "decay")
    equal(plan.step.floors["Burial Chamber"], "undergrove", "first out of the cave")
    -- A change of mind: what is dead stays dead.
    Walk.choose(state, "east")
    equal(enter(""), "decay")
    id, plan = enter("Emerald Antechamber")
    equal(id, "council", "the hall opens only after the three wings")
    equal(plan.done, 10)
    dead(3347)
    dead(3348)
    id, plan = enter("Emerald Antechamber")
    equal(id, "wildKing")
    assert(plan.way)
    equal(select(2, enter("Pinnacle of the Dream")).strategy, true)
    dead(3349)
    equal(enter("Pinnacle of the Dream"), nil)

    start("last")
    id, plan = enter("The Rootspire")
    equal(id, "council")
    equal(plan.total, 3)
end)

test("The Drowned City asks for the two pearls until the barrier is behind", function()
    local enter, dead, state = journey("drownedCity", nil, {})
    equal(enter("Sunken Hollow"), "zulalai")
    dead(3474)
    equal(enter("Flooded Shrine"), "vartaka")
    equal(enter("Altar of the Serpent"), "dreadrise", "in any order")
    dead(3475)
    equal(enter("Deep Archives"), "pearlSouth")
    equal(enter("Ataal'Byzal"), "elemental")
    equal(enter("Eternal Amphitheater"), "marrow")
    assert(state.done.pearlSouth and state.done.pearlNorth)
    dead(3478)
    equal(enter("Eternal Amphitheater"), "dreadrise", "still to be done")
    local id, plan = enter("Abyssal Dais")
    equal(id, "minloth")
    equal(plan.strategy, true)
end)
