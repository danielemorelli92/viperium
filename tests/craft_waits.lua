-- The crafts that can be made once every few days (CraftWaits): what is read, when
-- it is said, what the others see.
local addon, World, equal, test = ...
local Waits, Codec = addon.CraftWaits, addon.ProfileCodec
local DAY = 86400
local ARCANITE, MOONCLOTH, LEGIONITE, POTION = 17187, 18560, 1234567, 17551

-- An alchemist with the window open; `waits` is what the game answers.
local function alchemist()
    local world = World.new()
    world:player("Leader", 1)
    world:player("Alchemist", 2)
    local cores = {}
    for index, player in ipairs(world.players) do
        player.classID, player.level = 8, 60
        cores[index] = world:connect(player)
    end
    world:step(6)
    local core, waits = cores[2], {}
    local trades = core.platform.api.C_TradeSkillUI
    trades.GetRecipeCooldown = function(recipe)
        local wait = waits[recipe]
        if type(wait) == "table" then
            return unpack(wait, 1, 4)
        end
        return wait, false, 0, 0
    end
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    local values = {}
    for recipe, name in pairs({
        [ARCANITE] = "Transmute: Arcanite",
        [LEGIONITE] = "Transmute: Legionite",
        [POTION] = "Major Mana Potion",
    }) do
        values[recipe] = { name = name, output = { item = recipe }, observedAt = 1 }
    end
    profile.recipes = { [171] = { name = "Alchemy", observedAt = 1, values = values } }
    profile.professions =
        { observedAt = 1, values = { { id = 171, name = "Alchemy", rank = 300, maximum = 300 } } }
    profile.combat = { observedAt = core.platform:serverTime(), role = "DAMAGER" }
    local learned = addon.RecipeReader.learnedState
    addon.RecipeReader.learnedState = function(_, skill)
        return skill == 171
    end
    core.profiles.markProfileDirty = function() end
    local service = Waits.of(core)
    local function look(opened)
        service:changed(opened)
        world:step(4)
    end
    return core,
        cores[1],
        world,
        waits,
        look,
        profile,
        function()
            addon.RecipeReader.learnedState = learned
        end
end

local function notices(core)
    local rows = {}
    for _, row in ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime())) do
        if row.key == "noticeCraftReady" then
            rows[#rows + 1] = row
        end
    end
    return rows
end

test("waits: what the client hides or does not say is no reading", function()
    local secret = {}
    local function remaining(answer, api)
        api = api or {}
        api.C_TradeSkillUI = { GetRecipeCooldown = answer }
        return Waits.remaining({ api = api }, 1)
    end
    equal(remaining(nil), nil)
    equal(
        remaining(function()
            error("not for addons")
        end),
        nil
    )
    equal(
        remaining(function()
            return secret
        end, {
            issecretvalue = function(value)
                return value == secret
            end,
        }),
        nil
    )
    equal(
        remaining(function()
            return "soon"
        end),
        nil
    )
    equal(remaining(function() end), 0)
    equal(
        remaining(function()
            return 5000, true, 0, 0
        end),
        5000
    )
    equal(
        remaining(function()
            return 5000, false, 1, 2
        end),
        0
    )
end)

test("waits: read with the window open, said once when over, known recipes or not", function()
    local core, _, world, waits, look, profile, restore = alchemist()
    look(true)
    local first = profile.waits[ARCANITE]
    assert(first.ready <= core.platform:serverTime(), "ready at the first reading")
    equal(profile.waits[LEGIONITE], nil)
    equal(profile.waits[POTION], nil)
    equal(#notices(core), 0, "nothing was waited for")
    -- Both made: the list does not have Legionite, the game does.
    waits[ARCANITE], waits[LEGIONITE], waits[POTION] = 2 * DAY, 20 * 3600, 30
    look(true)
    local at = core.platform:serverTime()
    assert(math.abs(profile.waits[ARCANITE].ready - at - 2 * DAY) < 10)
    assert(profile.waits[LEGIONITE] and not profile.waits[POTION])
    -- A window that is not ready yet answers as if there were no wait.
    waits[ARCANITE] = nil
    look()
    assert(profile.waits[ARCANITE].ready > at + DAY)
    Waits.of(core):closed()
    world.now = world.now + 21 * 3600
    world:step(8)
    equal(#notices(core), 1)
    equal(notices(core)[1].subject, "Puoi rifare Transmute: Legionite")
    world.now = world.now + 2 * DAY
    world:step(16)
    equal(#notices(core), 2)
    world:step(16)
    equal(#notices(core), 2)
    -- Alchemy is gone, and its waits with it.
    profile.recipes[171] = nil
    world:step(16)
    equal(next(profile.waits), nil)
    restore()
end)

test("waits: only a registered artisan shares them, in lines that others skip", function()
    local core, leader, world, waits, look, profile, restore = alchemist()
    waits[ARCANITE] = 2 * DAY
    look(true)
    world:step(16)
    equal(profile.combat.waits, nil)
    core.crafting:acceptRegistration(core.character, 171, core.platform:serverTime(), true)
    world:step(16)
    local ready = profile.combat.waits[ARCANITE]
    assert(ready > core.platform:serverTime() + DAY)
    local at = core.platform:serverTime()
    local body = Codec.encode({ combat = profile.combat })
    assert(body:find(ARCANITE .. ":" .. ready, 1, true), body)
    equal(assert(Codec.decode(body, at)).combat.waits[ARCANITE], ready)
    -- As many lines as the ones set aside for it, and nothing forged.
    local many = {}
    for index = 1, 60 do
        many[index] = at
    end
    local count = 0
    local combat =
        assert(Codec.decode(Codec.encode({ combat = { observedAt = at, waits = many } }), at)).combat
    for _ in pairs(combat.waits) do
        count = count + 1
    end
    equal(count, Waits.limit)
    combat = {}
    for _, text in ipairs({ "junk", "1:0", "0:5", "5:" .. at + 99 * DAY, "5" }) do
        Waits.add(combat, text, at)
    end
    equal(combat.waits, nil)
    -- What the leader reads beside the artisan.
    function leader.profiles.memberProfile()
        return { combat = { waits = { [ARCANITE] = ready } } }
    end
    equal(Waits.line(leader, { { guid = core.character } }, ARCANITE), "tra 2 giorni")
    equal(Waits.line(leader, { { guid = core.character } }, MOONCLOTH), nil)
    world.now = world.now + 3 * DAY
    equal(Waits.line(leader, { { guid = core.character } }, ARCANITE), "pronto")
    equal(Waits.line(leader, { { guid = core.character }, { guid = "x" } }, ARCANITE), "2 pronti")
    core.crafting:acceptRegistration(core.character, 171, at + 10, false)
    world:step(16)
    equal(profile.combat.waits, nil)
    restore()
end)

test("waits: the words of a wait", function()
    equal(Waits.words(100, 100), "pronto")
    equal(Waits.words(100 + 1800, 100), "tra un’ora")
    equal(Waits.words(100 + 5 * 3600, 100), "tra 5 ore")
    equal(Waits.words(100 + DAY + 1, 100), "tra 2 giorni")
end)
