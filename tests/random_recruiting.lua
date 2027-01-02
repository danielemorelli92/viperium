-- Recruiting campaigns played at random on several clients: who takes part, writes in
-- General, hands people over, invites, reloads and leaves, while outsiders answer.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local Campaign = assert(loadfile("tests/recruiting_world.lua"))(addon, Random, equal)
local number, one = Random.number, Random.one
local ORGRIMMAR, BARRENS = Campaign.orgrimmar, Campaign.barrens
local outsiders = { "Oren Dusk", "Tobin Vale", "Mirka Stone", "Hesper", "Garlok", "Nivra", "Tuskar", "Ulma" }
local lines = { "ciao, cercate gente?", "info?", "vorrei entrare", "no grazie" }
local sentences = {
    ERR_GUILD_INVITE_S = "You have invited %s to join your guild.",
    ERR_ALREADY_IN_GUILD_S = "%s is already in a guild.",
    ERR_GUILD_DECLINE_S = "%s declines your guild invitation.",
}
-- Seconds in which who starts hears the others.
local HEARS = 6

-- A member with the service of their client, nil while it is out of the game.
local function serviceOf(player)
    return player.core and player.core.recruiting
end

local function key(name)
    return addon.OutsideModel.nameKey(name)
end

local function starts(world, player)
    Campaign.client(world, player, player.map, player.index <= 3)
    for name, text in pairs(sentences) do
        player.core.platform.api[name] = text
    end
    player.startedAt = world.now
end

-- What may happen: `player` is in the game with `service` ------------------------

local function takePart(world, player, service)
    if not service:active() then
        player.startedAt = world.now
        world:tell(player.name, number(7) > 1 and service:join() or service:goAlone())
    elseif number(12) == 1 then
        world:tell(player.name, service:leave())
    end
end

local function writes(world, player, service, wrong)
    local state, said = service:status(), #player.said
    if not state or state.kind ~= "mine" or player.raids then
        return
    end
    service:send()
    local line = #player.said > said and player.said[#player.said]
    if not line then
        return
    end
    world:tell(player.name, "writes in", line.map)
    world.written = world.written or {}
    local before = world.written[line.map]
    local passed = before and line.at - before.at or 10000
    -- Two at the same moment cannot know of each other.
    -- Who was fighting needs a while to come back to the city, and hears the others meanwhile.
    local came = math.max(player.startedAt, (player.back or -60) + 60)
    local knows = passed > 8 and world.now - came > HEARS
    if knows and passed < (line.map == ORGRIMMAR and 300 or 900) - 1 then
        wrong(("%s writes in %d after %d seconds"):format(player.name, line.map, passed))
    end
    world.written[line.map] = line
end

local function moves(_, player)
    local what = number(3)
    if what == 1 then
        player.map = player.map == ORGRIMMAR and BARRENS or ORGRIMMAR
    elseif what == 2 then
        player.afk = not player.afk or nil
    else
        player.speed = number(2) == 1 and 7 or 0
    end
end

local function restarts(world, player)
    if number(2) == 1 then
        world:tell(player.name, "leaves the game")
        world:close(player)
        world:setPresence(player, 3)
    else
        world:tell(player.name, "reloads")
        world:reload(player)
        starts(world, player)
    end
end

local function answers(world, player)
    local name = one(outsiders)
    if world.came[name] then
        return
    end
    -- Who writes to somebody goes on with them, most times.
    for _, other in ipairs(world.players) do
        local contact = other.core and serviceOf(other):contacts()[key(name)]
        if contact and contact.by == other.guid and number(4) > 1 then
            player = other
        end
    end
    world:tell(name, "writes to", player.name)
    serviceOf(player):whispered(one(lines), name, "", ("Player-7-%08X"):format(#name), false)
end

local function invites(world, service, contact)
    local name = contact.name
    service:inviteLine(contact)
    service:systemLine(sentences.ERR_GUILD_INVITE_S:format(name))
    contact.refusedBy = nil
    local what = number(4)
    if what == 1 then
        service:systemLine(sentences.ERR_GUILD_DECLINE_S:format(name))
    elseif what == 2 then
        service:systemLine(sentences.ERR_ALREADY_IN_GUILD_S:format(name))
    elseif what == 3 and not world.came[name] then
        world.came[name] = true
        world:step(1 + number(20))
        local newcomer = world:player(name, 6)
        newcomer.classID, newcomer.level = 3, 34
        for _, player in ipairs(world.players) do
            if player.core then
                player.core:rosterChanged()
            end
        end
        world:tell(name, "comes in")
    end
end

local function decides(world, player, service)
    local list = service:talks()
    for _, entry in ipairs(service:cards()) do
        list[#list + 1] = entry.contact
    end
    local contact = one(list)
    if not contact then
        return
    end
    local what =
        one({ "write", "wroteTo", "pass", "take", "think", "refuse", "discard", "hide", "invite", "invite" })
    if contact.state == "entered" then
        what = "hide"
    end
    world:tell(player.name, what, contact.name)
    if what == "wroteTo" then
        service:wroteTo(contact.name, "ciao!")
    elseif what ~= "invite" then
        service[what](service, contact)
        contact.refusedBy = (what == "refuse" or what == "discard") and player.guid or contact.refusedBy
    elseif player.index <= 3 then
        invites(world, service, contact)
    end
end

local actions = {
    { 15, takePart },
    { 35, writes },
    { 8, moves },
    { 4, restarts },
    { 16, answers },
    { 20, decides },
}

-- What must hold -----------------------------------------------------------------

-- One box for each person, and none for who had a no.
local function checkBoxes(player, wrong)
    local seen = {}
    local function box(contact)
        if seen[contact] then
            wrong(("%s has a card and a line for %s"):format(player.name, contact.name))
        elseif contact.final and contact.refusedBy == player.guid then
            wrong(("%s sees %s again after a no"):format(player.name, contact.name))
        end
        seen[contact] = true
    end
    for _, entry in ipairs(serviceOf(player):cards()) do
        box(entry.contact)
    end
    for _, contact in ipairs(serviceOf(player):talks()) do
        box(contact)
    end
end

-- The recruiters agree on who takes care of whom, and who came in counts once.
local function compare(world, wrong)
    local known, entered = {}, 0
    for index, player in ipairs(world.players) do
        local service = serviceOf(player)
        if service and service.joined then
            entered = entered + service:own().entered
            for name, contact in pairs(index <= 3 and service:contacts() or {}) do
                local other = known[name]
                local told = contact.shared and not contact.dropped and not contact.unkept
                if told and other and (other.state ~= contact.state or other.by ~= contact.by) then
                    wrong(("%s is %s here, %s there"):format(contact.name, contact.state, other.state))
                end
                known[name] = told and contact or other
            end
        end
    end
    if entered > addon.count(world.came) then
        wrong(("%d counted, %d came in"):format(entered, addon.count(world.came)))
    end
end

test("campaigns played at random: one box for each, one message for each wait", function()
    Random.play(4, function(wrong)
        local maps = {}
        for index = 1, 5 do
            maps[index] = number(3) == 1 and BARRENS or ORGRIMMAR
        end
        local world, players = Campaign.guild(maps)
        world.lag, world.came = number(4), {}
        for index = 1, 5 do
            starts(world, players[index])
        end
        world.bosses = os.getenv("BOSSES") ~= nil
        for _ = 1, 220 do
            local player = players[number(5)]
            if player.core then
                Random.act(actions, world, player, serviceOf(player), wrong)
            elseif number(5) < 3 then
                world:tell(player.name, "is back")
                world:reload(player)
                starts(world, player)
                world:setPresence(player, nil)
            end
            for index = 1, 5 do
                if players[index].core then
                    checkBoxes(players[index], wrong)
                end
            end
            world:step(number(20))
        end
        world:calm()
        world:step(30)
        compare(world, wrong)
    end)
end)
