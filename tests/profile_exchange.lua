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
    return #addon.CraftCatalog.search(core.crafting, what)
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
