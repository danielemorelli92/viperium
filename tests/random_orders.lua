-- The orders of the artisans played at random on several clients: who asks, who takes them
-- on, hands over, ships and receives, while anyone leaves the game and comes back. In the end
-- every client shows the same orders, and a personal one is known only to the two it concerns.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local Order = addon.Order
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }
local profession, artisans = 197, 3

local function items()
    return {
        GetItemInfo = function(item)
            local name = "Fixture fabric"
            return name, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, item == 200 and 1 or 2
        end,
    }
end

-- The profile of an artisan as the game gives it.
local function learn(core)
    local at = core.platform:serverTime()
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    profile.professions = {
        observedAt = at,
        values = {
            { slot = 1, id = profession, name = "Sartoria", rank = 70, maximum = 75, observedAt = at },
        },
    }
    local output = { item = 123, minimum = 1, maximum = 1 }
    local recipe = { name = "Tessuto", observedAt = at, output = output }
    profile.recipes = { [profession] = { name = "Sartoria", values = { [12] = recipe } } }
    equal(core.crafting:setRegistration(profession, true), "craftSaved")
end

local function online(world)
    local rows = {}
    for _, player in ipairs(world.players) do
        rows[#rows + 1] = player.core and player or nil
    end
    return one(rows)
end

local function api(world, player)
    local own = Random.api(world, player)
    own.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    own.C_Item = items()
    return own
end

local function create(world, player)
    local target = number(3) == 1 and world.players[number(artisans)].guid or nil
    local order, status = player.core.crafting:create({
        target = target,
        item = "123",
        quantity = number(5),
        profession = profession,
        recipe = 12,
        method = number(3) - 1,
        duration = number(2),
        reason = "Quest",
        notes = "",
        materials = number(2) == 1 and "401:10:7" or "",
    })
    if order and order.target then
        world.personal[order.id] = { owner = order.owner, target = order.target }
    end
    return order and order.id:sub(-4) or status
end

local actions = {
    "claim",
    "confirm",
    "release",
    "extend",
    "method",
    "cancel",
    "moderate",
    "public",
    "wait",
    "work",
    "sent",
    "receive",
    "material",
    "refund",
    "returned",
}

-- One of the actions that the page offers this member now.
local function act(world, player)
    local service, now = player.core.crafting, player.core.platform:serverTime()
    local choices = {}
    for _, order in ipairs(service:list()) do
        for _, action in ipairs(actions) do
            local quantity = (action == "extend" or action == "method") and number(3) or number(5)
            quantity = action == "method" and quantity - 1 or quantity
            local argument = { quantity = quantity, row = order.materials[1] and 1 or 0 }
            local free = action == "claim"
                and order.status == "open"
                and Order.open(order, now)
                and service:eligible(player.guid, order)
                and order.owner ~= player.guid
                and (not order.target or order.target == player.guid)
            local rare = action == "cancel"
                or action == "moderate"
                or action == "release"
                or action == "extend"
                or action == "method"
            if
                (not rare or number(6) == 1)
                and (
                    free
                    or action ~= "claim"
                        and Order.canApply(
                            order,
                            player.guid,
                            action,
                            argument,
                            now,
                            service:canModerate(player.guid)
                        )
                )
            then
                choices[#choices + 1] = { order = order, action = action, argument = argument }
            end
        end
    end
    local choice = one(choices)
    if not choice then
        return
    end
    local order, argument = choice.order, choice.argument
    local status = service:act(order, choice.action, argument.quantity, argument.row)
    if choice.action == "public" and status == "craftSaved" then
        world.personal[order.id] = nil
    end
    return choice.action, order.id:sub(-4), status
end

local function register(_, player)
    if player.index <= artisans then
        local service = player.core.crafting
        return service:setRegistration(profession, not service:registered(player.guid, profession))
    end
end

local function pass(world)
    world.now = world.now + number(4) * 3600
end

local function pause(world, player)
    if number(2) == 1 then
        world:close(player)
        world:setPresence(player, 3)
        return "leaves the game"
    end
    for _, other in ipairs(world.players) do
        if not other.core then
            world:reload(other)
            world:setPresence(other, 1)
            return other.name, "comes back"
        end
    end
end

local plan = { { 14, create }, { 62, act }, { 1, register }, { 2, pass }, { 14, pause } }
for _, action in ipairs(plan) do
    local run = action[2]
    action[2] = function(world)
        local player = online(world)
        if player then
            world:tell(player.name, run(world, player))
        end
    end
end

-- What a client shows of each order; the personal ones apart.
local function shown(core, world, personal)
    local lines, now = {}, core.platform:serverTime()
    for _, order in ipairs(core.crafting:list()) do
        if (world.personal[order.id] ~= nil) == personal and Order.state(order, now) ~= "expired" then
            lines[#lines + 1] = ("%s of %s: %s, revision %d, by %s, %d sent, %d received"):format(
                order.id:sub(-4),
                order.owner:sub(-1),
                Order.state(order, now),
                order.revision,
                tostring(order.assignee),
                order.sent,
                order.received
            )
        end
    end
    table.sort(lines)
    return lines
end

test("orders played at random: every client ends with the same", function()
    Random.play(4, function(wrong)
        local world = Random.new()
        world.api, world.personal = api, {}
        for index = 1, 4 + number(4) do
            local player = world:player(names[index], index < 3 and index or 6)
            player.level, player.presence = 60, 1
        end
        for _, player in ipairs(world.players) do
            world:connect(player)
        end
        world:step(8)
        for index = 1, artisans do
            learn(world.players[index].core)
        end
        world:step(4)
        for _, player in ipairs(world.players) do
            for index = 1, artisans do
                if index ~= player.index then
                    player.core.profiles:requestMemberProfile(world.players[index].guid)
                    world:step(12)
                end
            end
        end
        world.lag = number(5)
        world.bosses = os.getenv("BOSSES") ~= nil
        for _ = 1, 90 do
            Random.act(plan, world)
            world:step(number(25))
        end
        world:calm()
        for _, player in ipairs(world.players) do
            if not player.core then
                world:reload(player)
                world:setPresence(player, 1)
            end
        end
        world:step(300)
        -- Everybody opens the page, which asks for what is missing. Somebody served just
        -- before is not answered again for ten minutes.
        for _ = 1, 2 do
            world.now = world.now + 600
            for _, player in ipairs(world.players) do
                player.core.crafting:touch()
            end
            world:step(120)
        end
        local first = table.concat(shown(world.players[1].core, world, false), "\n")
        for _, player in ipairs(world.players) do
            local own = table.concat(shown(player.core, world, false), "\n")
            if own ~= first then
                wrong(("%s shows\n%s\nand not\n%s"):format(player.name, own, first))
            end
            for _, order in ipairs(player.core.crafting:list()) do
                local known = world.personal[order.id]
                if known and known.owner ~= player.guid and known.target ~= player.guid then
                    wrong(player.name .. " sees a personal order of others")
                end
            end
        end
        for id, order in pairs(world.personal) do
            local sides = {}
            for _, player in ipairs(world.players) do
                if player.guid == order.owner or player.guid == order.target then
                    for _, line in ipairs(shown(player.core, world, true)) do
                        sides[line] = line:sub(1, 4) == id:sub(-4) and (sides[line] or 0) + 1 or nil
                    end
                end
            end
            for line, count in pairs(sides) do
                if count ~= 2 then
                    wrong("only one of the two sees " .. line)
                end
            end
            for _, packet in ipairs(world.traffic) do
                if packet.channel == "GUILD" and packet.message:find(id, 1, true) then
                    wrong("the guild was told of a personal order: " .. packet.message)
                end
            end
        end
    end)
end)
