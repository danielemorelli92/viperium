-- What the members look for and offer, played at random on several clients: recipes sought
-- and offered, pieces given away, the saved lists ("Lo voglio") and the names on Discord, with
-- who leaves the game, comes back or fights a boss. In the end every client shows the same.
local addon, World, _, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela" }

-- The recipes and the pieces exist for every client, and everybody has them.
local function client(player)
    local core = player.core
    function core.recipes.metadataFor(_, item)
        return { item = item, spell = item + 500, profession = 164, rank = 100, transferable = true }
    end
    function core.gearOffers.copies()
        return setmetatable({}, {
            __index = function()
                return true
            end,
        })
    end
    function core.upgrades.resolve(_, variant)
        return { id = addon.Order.item(variant), transferable = true }
    end
end

local function back(world, player)
    world:reload(player)
    client(player)
    world:setPresence(player, 1)
end

local function recipe(player)
    local service, at = player.core.recipes, player.core.platform:serverTime()
    local kind, item = one({ "W", "O" }), 100 + number(6)
    local held = service:row(player.guid, addon.RecipeExchangeModel.key(kind, item + 500))
    if held and addon.RecipeExchangeModel.active(held, at) then
        return service:cancel(held)
    end
    local days = one({ 7, 30 })
    return service:change(kind, service:metadataFor(item), "open", at, at + days * 86400)
end

local function piece(player)
    local id = 200 + number(6)
    local held = player.core.gearOffers:find(player.guid, id, player.core.platform:serverTime())
    return player.core.gearOffers:change(("item:%d:0:0:0:0:0:0:0"):format(id), held ~= nil)
end

local function wish(player)
    local wishes, id = player.core.wishes, one({ 11815, 13164, 871, 12590, 13965 })
    if number(12) == 1 then
        return wishes:setVisible(not wishes:visible())
    end
    return wishes:get(id) and wishes:remove(id) or wishes:add(id)
end

local function discord(player)
    return player.core.discord:setName(number(5) == 1 and "" or "Nome " .. number(9))
end

local function anyRoster(service)
    local list = service:list()
    return list[1] and one(list).roster.id
end

local function roster(player, world)
    local service = player.core.raidRoster
    local id = anyRoster(service)
    if service:decides() and number(2) == 1 then
        if not id or number(6) == 1 then
            return service:create({
                content = one(addon.RaidRoster.contents),
                name = "Roster " .. number(9),
                seats = { T = number(3), H = number(3), D = number(6) },
                leads = { player.guid },
            }, one({ false, "former", id or false }) or nil)
        elseif number(6) == 1 then
            return service:change(id, { name = "Nome " .. number(9), state = one({ "o", "s", "x" }) })
        end
        return service:decide(
            id,
            { { guid = one(world.players).guid, role = one({ "T", "H", "D" }) } },
            number(3) > 1
        )
    elseif id and number(2) == 1 then
        return service:propose(id) or service:leave(id)
    end
    local today = addon.RosterWeek.today(player.core.platform:serverTime())
    return one({
        function()
            return service:toggle(today + number(7) - 1)
        end,
        function()
            return service:confirm()
        end,
        function()
            return service:always()
        end,
        function()
            return service:hours(41 + number(4), 48 + number(4), number(2) == 1 and today + 1 or nil)
        end,
    })()
end

local function pause(world, player)
    if player.core and number(2) == 1 then
        world:close(player)
        world:setPresence(player, 3)
        return "leaves the game"
    end
    back(world, player)
    return "starts the game"
end

local actions = {}
for index, action in ipairs({
    { 25, recipe },
    { 20, piece },
    { 20, wish },
    { 8, discord },
    { 20, roster },
    { 15, pause },
}) do
    actions[index] = {
        action[1],
        function(world)
            local player = one(world.players)
            if action[2] == pause then
                world:tell(player.name, pause(world, player))
            elseif player.core then
                world:tell(player.name, index, action[2](player, world))
            end
        end,
    }
end
actions[#actions + 1] = {
    5,
    function(world)
        world.now = world.now + 600 * number(30)
    end,
}

-- What a client has of the whole guild, one line for each fact.
local function shown(player, players)
    local core, lines = player.core, {}
    local at = core.platform:serverTime()
    for _, row in ipairs(core.gearOffers:list(at)) do
        lines[#lines + 1] = ("%s gives %s"):format(row.owner, row.variant)
    end
    local discords = (core.guild.discord or {}).identities or {}
    for _, other in ipairs(players) do
        if discords[other.guid] then
            lines[#lines + 1] = other.guid .. " is on Discord as " .. discords[other.guid].name
        end
        for _, row in pairs(core.recipes:rows(other.guid) or {}) do
            if addon.RecipeExchangeModel.active(row, at) then
                lines[#lines + 1] = ("%s recipe %s %d"):format(other.guid, row.kind, row.item)
            end
        end
        local list = {}
        if other == player then
            for _, row in ipairs(core.wishes:visible() and core.wishes:list() or {}) do
                list[#list + 1] = row.id
            end
        else
            list = {
                unpack((core.wishes:data() or {})[other.guid] and core.wishes:data()[other.guid].ids or {}),
            }
        end
        local service = core.raidRoster
        for _, entry in ipairs(service:list()) do
            local id = entry.roster.id
            lines[#lines + 1] = ("%s in %s (%s, %s): %s"):format(
                other.guid,
                id,
                entry.roster.name,
                entry.roster.state,
                table.concat({ service:standing(entry.roster, other.guid) }, " ")
            )
        end
        local week, today = service:week(other.guid), addon.RosterWeek.today(at)
        for day = today, today + 6 do
            lines[#lines + 1] = ("%s on %d: %s %d %d"):format(
                other.guid,
                day,
                addon.RosterWeek.read(week, day)
            )
        end
        table.sort(list)
        lines[#lines + 1] = other.guid .. " wishes " .. table.concat(list, ",")
    end
    table.sort(lines)
    return lines
end

local function difference(own, good)
    local held, rows = {}, {}
    for _, line in ipairs(good) do
        held[line] = true
    end
    for _, line in ipairs(own) do
        rows[#rows + 1] = not held[line] and "  + " .. line or nil
        held[line] = nil
    end
    for line in pairs(held) do
        rows[#rows + 1] = "  - " .. line
    end
    table.sort(rows)
    return table.concat(rows, "\n")
end

test("recipes, pieces and wishes played at random: every client ends with the same", function()
    Random.play(4, function(wrong)
        local world, enabled = Random.new(), addon.Wishes.enabled
        -- The list is hidden for now; what is kept goes on working underneath.
        addon.Wishes.enabled = true
        for index = 1, 3 + number(5) do
            local player = world:player(names[index], index)
            player.presence = 1
            world:connect(player)
            client(player)
        end
        world:step(60)
        world.lag = number(5)
        world.bosses = number(2) == 1
        for _ = 1, 80 do
            Random.act(actions, world)
            world:step(number(25))
        end
        world:calm()
        for _, player in ipairs(world.players) do
            if not player.core then
                back(world, player)
            end
        end
        world:step(400)
        -- Everybody opens the pages.
        for _ = 1, 2 do
            for _, player in ipairs(world.players) do
                player.core.recipes:touch()
                player.core.discord:touch()
                player.core.gearOffers:touch(player.core.platform:time())
            end
            world:step(120)
        end
        local good = shown(world.players[1], world.players)
        for index = 2, #world.players do
            local rows = difference(shown(world.players[index], world.players), good)
            if rows ~= "" then
                wrong(
                    ("%s differs from %s\n%s"):format(world.players[index].name, world.players[1].name, rows)
                )
            end
        end
        addon.Wishes.enabled = enabled
    end)
end)
