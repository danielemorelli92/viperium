-- The profiles of the others stay current: what is told to the guild, what is
-- asked for after an absence, and who is asked first.
local addon, World, equal, test, copy = ...
local prefix = addon.ProfileSync.prefix

-- Opens the window of a profession with these recipes, as the client shows it.
local function open(player, skill, name, recipes)
    local pane = {
        profession = { professionID = skill, professionName = name },
        ids = {},
        known = {},
        outputs = {},
        requirements = {},
    }
    for id, label in pairs(recipes) do
        pane.ids[#pane.ids + 1] = id
        pane.known[id] = { name = label, learned = true }
        pane.requirements[id] = {}
        pane.outputs[id] = {
            recipeID = id,
            quantityMin = 1,
            quantityMax = 1,
            outputItemID = 1000 + id,
            reagentSlotSchematics = {},
        }
    end
    player.recipePane = pane
    player.core.profiles:setRecipePane(true)
end

local function rows(core, what)
    local catalog = addon.CraftCatalog
    return #catalog.filter(core.crafting, catalog.read(core.crafting), what)
end

-- Keeps the catalogue open for so many seconds, or until it lists the recipe.
local function browse(world, core, what, seconds)
    core.crafting:touch()
    for _ = 1, seconds do
        if rows(core, what) > 0 then
            return true
        end
        world:step(1)
    end
    return false
end

-- An artisan of two professions, of which only the first was ever opened, and a
-- member who has read the profile.
local function artisanAndReader()
    local world = World.new()
    local maker, reader = world:player("Maker", 1), world:player("Reader", 6)
    maker.professionSlots = { [1] = 1, [2] = 2 }
    maker.professions = {
        [1] = { id = 197, name = "Tailoring", rank = 70, maximum = 75 },
        [2] = { id = 333, name = "Enchanting", rank = 70, maximum = 75 },
    }
    local a, b = world:connect(maker), world:connect(reader)
    world:step(3)
    open(maker, 197, "Tailoring", { [12] = "Linen Cloak" })
    world:step(1)
    equal(a.crafting:setRegistration(197, true), "craftSaved")
    equal(a.crafting:setRegistration(333, true), "craftSaved")
    world:step(20)
    assert(browse(world, b, "Linen Cloak", 60))
    world:step(30)
    return world, maker, reader
end

local function sent(world, player, from, pattern)
    return world:count(from, function(packet)
        return packet.from == player and packet.prefix == prefix and packet.message:find(pattern) ~= nil
    end)
end

local function reconnect(world, player, saved)
    local core = world:connect(player, saved or copy(player.core.db), false)
    world:setPresence(player, 1)
    world:step(40)
    return core
end

test("the recipes of a second profession are told, the same list read again is not", function()
    local world, maker, reader = artisanAndReader()
    local from = world.now
    for _ = 1, 20 do
        open(maker, 197, "Tailoring", { [12] = "Linen Cloak" })
        world:step(3)
    end
    equal(sent(world, maker, from, "^I$"), 0)
    from = world.now
    open(maker, 333, "Enchanting", { [40] = "Runed Copper Rod" })
    world:step(5)
    equal(sent(world, maker, from, "^I$"), 1)
    assert(browse(world, reader.core, "Runed Copper Rod", 60))
    equal(sent(world, reader, from, "^V|"), 1)
end)

test("a notice heard before a reload still asks for the profile after it", function()
    local world, maker, reader = artisanAndReader()
    open(maker, 197, "Tailoring", { [12] = "Linen Cloak", [13] = "Woolen Cape" })
    world:step(20)
    assert(reader.core.profiles.stale[maker.guid])
    local core = reconnect(world, reader)
    local from = world.now
    assert(browse(world, core, "Woolen Cape", 60))
    equal(sent(world, reader, from, "^V|"), 1)
    -- Read in full: the next reload asks for nothing.
    core = reconnect(world, reader)
    from = world.now
    assert(browse(world, core, "Woolen Cape", 1))
    world:step(60)
    browse(world, core, "Nothing of the kind", 60)
    equal(sent(world, reader, from, "^V|"), 0)
end)

test("a recipe learned while a member was offline is asked for when they are back", function()
    for _, artisanLeaves in ipairs({ false, true }) do
        local world, maker, reader = artisanAndReader()
        local saved = copy(reader.core.db)
        world:logout(reader)
        world:step(60)
        open(maker, 197, "Tailoring", { [12] = "Linen Cloak", [13] = "Woolen Cape" })
        world:step(60)
        local core
        if artisanLeaves then
            -- The artisan is away when the member logs in, and comes back later.
            local own = copy(maker.core.db)
            world:logout(maker)
            core = reconnect(world, reader, saved)
            equal(rows(core, "Woolen Cape"), 0)
            reconnect(world, maker, own)
        else
            core = reconnect(world, reader, saved)
        end
        local from = world.now
        assert(browse(world, core, "Woolen Cape", 60))
        equal(sent(world, reader, from - 41, "^V|"), 1)
    end
end)

test("an artisan who registers makes an older reading of the profile count as old", function()
    local world = World.new()
    local maker, reader = world:player("Maker", 1), world:player("Reader", 6)
    maker.professionSlots = { [1] = 1 }
    maker.professions = { [1] = { id = 197, name = "Tailoring", rank = 70, maximum = 75 } }
    world:connect(maker)
    world:connect(reader)
    world:step(3)
    open(maker, 197, "Tailoring", { [12] = "Linen Cloak" })
    world:step(5)
    reader.core.profiles:requestMemberProfile(maker.guid)
    world:step(20)
    assert(reader.core.profiles:memberProfile(maker.guid).recipes[197].values[12])
    local saved = copy(reader.core.db)
    world:logout(reader)
    open(maker, 197, "Tailoring", { [12] = "Linen Cloak", [13] = "Woolen Cape" })
    world:step(20)
    equal(maker.core.crafting:setRegistration(197, true), "craftSaved")
    world:step(20)
    assert(browse(world, reconnect(world, reader, saved), "Woolen Cape", 60))
end)

test("a learned recipe makes an artisan's profile read once, not twice", function()
    local world, maker, reader = artisanAndReader()
    local core = reader.core
    local from = world.now
    addon.UpgradeRecipeNotice.learned(maker.core.profiles, 13)
    open(maker, 197, "Tailoring", { [12] = "Linen Cloak", [13] = "Woolen Cape" })
    for _ = 1, 120 do
        rows(core, "Woolen Cape")
        world:step(1)
    end
    equal(rows(core, "Woolen Cape"), 1)
    equal(sent(world, maker, from, "^I$"), 1)
    equal(sent(world, maker, from, "^U|197|13|"), 1)
    equal(sent(world, reader, from, "^V|"), 1)
end)

-- So many members in the game, each with a profile to read.
local function gathering(names)
    local world, players = World.new(), {}
    for index, name in ipairs(names) do
        local player = world:player(name, index == 1 and 1 or 6)
        player.presence, player.combatRole = 1, "DAMAGER"
        world:connect(player)
        players[name] = player
    end
    world:step(40)
    return world, players
end

-- The question about a member's profile, as a pattern.
local function question(player)
    return "^V|%x+|" .. player.guid:gsub("%-", "%%-")
end

-- Seconds until a member's profile has arrived, up to a limit.
local function waited(world, core, player, limit)
    for seconds = 0, limit do
        if core.profiles:memberProfile(player.guid) then
            return seconds
        end
        world:step(1)
    end
end

test("the page of a member in the game does not wait for the absent ones", function()
    for _, absent in ipairs({ 1, 9 }) do
        local names = { "Reader", "Present", "Other", "Third", "Fourth" }
        for index = 1, absent do
            names[#names + 1] = "Absent" .. index
        end
        local world, players = gathering(names)
        for index = 1, absent do
            world:logout(players["Absent" .. index])
        end
        world:step(5)
        local core, from = players.Reader.core, world.now
        for index = 1, absent do
            core.profiles:requestMemberProfile(players["Absent" .. index].guid)
            world:step(1)
        end
        core.profiles:requestMemberProfile(players.Other.guid)
        assert(assert(waited(world, core, players.Other, 20)) <= 5)
        -- The first to be asked for the absent ones: silent for a while.
        core.profiles:requestMemberProfile(players.Fourth.guid)
        assert(assert(waited(world, core, players.Fourth, 20)) <= 16)
        world:step(600)
        -- The last page opened was not left out: the first one gave its place.
        assert(sent(world, players.Reader, from, question(players["Absent" .. absent])) > 0)
        equal(#core.profiles.transport.requests, 0)
        -- Nobody is asked twice while they still ignore the reader.
        local last = {}
        for _, packet in ipairs(world.traffic) do
            if packet.from == players.Reader and packet.prefix == prefix and packet.at > from then
                assert(not last[packet.target] or packet.at - last[packet.target] >= 14)
                last[packet.target] = packet.at
            end
        end
    end
end)

test("an absent member who comes in is asked at once", function()
    local world, players = gathering({ "Reader", "Present", "Absent" })
    local own = copy(players.Absent.core.db)
    world:logout(players.Absent)
    world:step(5)
    local core = players.Reader.core
    core.profiles:requestMemberProfile(players.Absent.guid)
    world:step(3)
    equal(core.profiles:memberProfile(players.Absent.guid), nil)
    world:connect(players.Absent, own, false)
    world:setPresence(players.Absent, 1)
    world:step(3)
    core.profiles:requestMemberProfile(players.Absent.guid)
    assert(assert(waited(world, core, players.Absent, 20)) <= 5)
    equal(#core.profiles.transport.requests, 0)
end)

test("a member who does not answer does not keep the background from the others", function()
    local world, players = gathering({ "Reader", "Silent", "Artisan" })
    local core = players.Reader.core
    players.Silent.core = nil -- In the game, but the client answers no more.
    local from, read = world.now, nil
    for second = 0, 1200, 2 do
        for _, name in ipairs({ "Silent", "Artisan" }) do
            if not core.profiles:memberProfile(players[name].guid) then
                core.profiles:requestMemberProfile(players[name].guid, true)
            elseif not read then
                read = second
            end
        end
        world:step(2)
    end
    assert(read and read <= 40)
    -- Two attempts each time, with a pause that grows up to ten minutes.
    local attempts = sent(world, players.Reader, from, question(players.Silent))
    assert(attempts >= 8 and attempts <= 12, attempts)
end)

test("a profile that cannot be read does not come again and again", function()
    local world, players = gathering({ "Reader", "Strange", "Artisan" })
    local core, decode = players.Reader.core, addon.ProfileCodec.decode
    players.Strange.core.profiles:localProfile(players.Strange.guid).lastLogoutAt = 1
    addon.ProfileCodec.decode = function(body, at)
        return not body:find("^L|1~") and decode(body, at) or nil
    end
    local from = world.now
    for _ = 0, 1200, 2 do
        core.profiles:requestOld({ players.Strange.guid, players.Artisan.guid })
        world:step(2)
    end
    addon.ProfileCodec.decode = decode
    equal(core.profiles:memberProfile(players.Strange.guid), nil)
    assert(core.profiles:memberProfile(players.Artisan.guid))
    local attempts = sent(world, players.Reader, from, question(players.Strange))
    assert(attempts >= 4 and attempts <= 6, attempts)
end)

test("the queue of a busy member keeps nobody else waiting", function()
    local world, players = gathering({ "Reader", "Busy", "Second", "Artisan", "Page", "Absent" })
    world:logout(players.Absent)
    local profile = players.Busy.core.profiles:localProfile(players.Busy.guid)
    profile.recipes = { [197] = { name = "Tailoring", values = {} } }
    for id = 1, 200 do
        profile.recipes[197].values[id] = { name = string.rep("a", 100) .. id, observedAt = 1800000000 }
    end
    players.Second.core.profiles:requestMemberProfile(players.Busy.guid)
    world:step(3)
    local core = players.Reader.core
    core.profiles:requestMemberProfile(players.Busy.guid, true)
    world:step(4)
    assert(core.profiles.transport.requests[1].queued)
    core.profiles:requestMemberProfile(players.Page.guid)
    core.profiles:requestMemberProfile(players.Artisan.guid, true)
    assert(assert(waited(world, core, players.Page, 20)) <= 5)
    assert(assert(waited(world, core, players.Artisan, 20)) <= 5)
    equal(core.profiles:memberProfile(players.Busy.guid), nil)
    -- And the busy one answers in the end.
    assert(waited(world, core, players.Busy, 400))
    world:step(60)
    -- Who may know nothing of an absent member is not waited for either.
    local from = world.now
    players.Second.core.profiles:requestMemberProfile(players.Busy.guid)
    world:step(3)
    core.profiles:requestMemberProfile(players.Absent.guid)
    world:step(130)
    equal(sent(world, players.Busy, from, "^B|"), 1)
    equal(#core.profiles.transport.requests, 0)
end)
