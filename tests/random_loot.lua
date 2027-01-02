-- Evenings of loot played at random on several clients: bosses, rolls, hand-overs, and who
-- reloads, loses the connection, leaves, joins or takes over the loot in the middle. Every
-- client must end with the evening of who gives the loot.
local addon, World, equal, test = ...
local Random = assert(loadfile("tests/random_world.lua"))(addon, World)
local Loot = assert(loadfile("tests/loot_world.lua"))(addon, Random, equal)
local number, one = Random.number, Random.one
local names = { "Muzio", "Zunji", "Kuro", "Brakka", "Tarma", "Vezka", "Rokhan", "Sela", "Murga" }

local bosses = {}
for _, group in ipairs(addon.DungeonCatalogue.lootGroups(Loot.raid).groups) do
    bosses[#bosses + 1] = group.kind == "boss" and group or nil
end

local function giver(world)
    return world.group[world.giver or 1]
end

-- The evening as a client has it, nil while it is out of the game.
local function nightOf(player)
    return player.core and player.core.lootNight
end

local function rolling(night)
    return night.roll ~= nil and night.roll.phase ~= "done"
end

local function pieces(night, state)
    local list = {}
    for _, piece in ipairs(night:pieces()) do
        list[#list + 1] = piece.state == state and piece or nil
    end
    return list
end

-- What may happen ----------------------------------------------------------------

local function kill(world, night)
    local boss = bosses[(world.beaten or 0) + 1]
    if not boss or night and rolling(night) then
        return
    end
    world.beaten = (world.beaten or 0) + 1
    world.body = {}
    for index = 1, number(4) do
        world.body[index] = one(boss.items)
    end
    world:tell("boss", boss.name, unpack(world.body))
    for _, player in ipairs(world.group) do
        if nightOf(player) then
            nightOf(player):won(boss.name)
        end
    end
    -- Another member may open the body first.
    local opener = number(4) == 1 and one(world.group) or giver(world)
    if nightOf(opener) then
        nightOf(opener):opened()
    end
    world:step(2)
    if nightOf(giver(world)) then
        nightOf(giver(world)):opened()
    end
end

local function assign(world, night)
    local piece = night and one(pieces(night, "N"))
    if not piece or rolling(night) or night.tie then
        return
    end
    local kind, holders = night:next(piece)
    local choice = number(6)
    if choice == 1 then
        world:tell("to the bank", piece.id)
        night:toBank(piece.id)
    elseif kind == "roll" and choice < 6 then
        world:tell("roll", piece.id, night:startRoll(piece.id))
    else
        local target = holders and holders[1] or one(world.group).guid
        world:tell("given to", target, piece.id)
        night:choose(piece.id, target)
    end
end

local function handOver(world, night)
    local piece = night and one(pieces(night, "W"))
    if piece then
        world:tell("handed over", piece.id)
        world.body = { piece.item }
        night:opened()
        night:handOver(piece.id)
    end
end

local function judge(world, night)
    if not night or not night.roll then
        return
    end
    local people = {}
    for guid in pairs(night.roll.people) do
        people[#people + 1] = guid
    end
    table.sort(people)
    local what, guid = one({ "cancel", "repeat", "accept", "turn", "leave" }), one(people)
    world:tell(what, guid)
    if what == "cancel" then
        night:cancelRoll()
    elseif what == "repeat" then
        night:repeatRoll()
    elseif guid then
        night:judge(what, guid)
    end
end

local function reload(world)
    local player = one(world.group)
    if player.core then
        world:tell("reloads", player.name)
        world:reload(player)
    end
end

local function connection(world)
    local player = one(world.players)
    if player.dropped then
        world:tell("is back", player.name)
        player.dropped = nil
        world:reload(player)
    elseif player.core and player ~= giver(world) then
        world:tell("loses the connection", player.name)
        player.dropped = true
        world:close(player)
    end
end

local function comeAndGo(world)
    local player = one(world.players)
    for index, member in ipairs(world.group) do
        if member == player then
            if player ~= giver(world) and index > (world.giver or 1) then
                world:tell("leaves the group", player.name)
                table.remove(world.group, index)
                player.grouped = nil
            end
            return
        end
    end
    world:tell("joins the group", player.name)
    world.group[#world.group + 1], player.grouped = player, true
end

local function takeOver(world)
    local index = number(#world.group)
    if world.group[index].core then
        world:tell("gives the loot", world.group[index].name)
        world.giver, world.passed = index, true
    end
end

local function fight(world)
    world:tell("a boss begins")
    for _, player in ipairs(world.group) do
        if nightOf(player) then
            nightOf(player):fight()
        end
    end
    -- The client keeps the addons silent until the boss is dead or has won.
    if number(3) > 1 then
        local fighters = { unpack(world.group) }
        for _, player in ipairs(fighters) do
            player.silenced = true
        end
        world:step(number(90))
        for _, player in ipairs(fighters) do
            player.silenced = nil
        end
        world:tell("the boss ends")
    end
end

local actions = {
    { 10, kill },
    { 35, assign },
    { 10, handOver },
    { 5, judge },
    { 6, reload },
    { 4, connection },
    { 3, comeAndGo },
    { 3, takeOver },
    { 4, fight },
}

-- Who can roll does it sooner or later, who has no addon in the chat.
local function answer(world, night)
    for _, player in ipairs(world.group) do
        local own = nightOf(player)
        if own and own:canPress() and number(3) == 1 then
            world.numbers = { number(100) }
            own:press(one({ "N", "G", "P" }))
        elseif player.plain and night and rolling(night) and number(4) == 1 then
            world:roll(player, number(100))
        end
    end
end

-- What must hold -----------------------------------------------------------------

-- Need before Greed, then the highest number.
local function best(roll)
    local guid, found
    for who, person in pairs(roll.people) do
        if person.value and not person.late and person.choice ~= "P" then
            local need = person.choice == "N"
            local first = not found or need and found.choice ~= "N"
            if first or person.choice == found.choice and person.value > found.value then
                guid, found = who, person
            end
        end
    end
    return guid
end

-- On the client that decided: the others read who won from it.
local function checkWinner(night, wrong)
    local outcome = night and night.outcome
    if outcome and outcome.given and outcome.code == "W" and not (outcome.byHand or outcome.checked) then
        outcome.checked = true
        local guid = best(outcome.roll)
        if guid and not addon.contains(outcome.winners, guid) then
            wrong("the best roll did not win")
        end
    end
end

local function described(night)
    local list = {}
    for _, piece in ipairs(night:pieces()) do
        list[piece.id] = table.concat({
            piece.item,
            piece.boss,
            piece.state,
            piece.state == "N" and piece.kind or "",
            piece.how or "",
            piece.target or "",
            piece.value or "",
        }, " ")
    end
    return list
end

local function compare(world, wrong)
    local own = nightOf(giver(world))
    local good = described(own)
    if rolling(own) then
        wrong("a roll never ends")
    end
    for _, player in ipairs(world.group) do
        local night = nightOf(player)
        local known = night and described(night) or good
        for id, text in pairs(good) do
            if known[id] ~= text then
                wrong(("%s has %s, not %s"):format(player.name, tostring(known[id]), text))
            end
        end
        for id, text in pairs(known) do
            -- Who has just taken over the loot may not have heard of all of it.
            if not good[id] and not world.passed then
                wrong(("%s has %s, which nobody gave"):format(player.name, text))
            end
        end
        if night and rolling(night) and not rolling(own) then
            wrong(player.name .. " still follows a roll that is over")
        end
    end
end

local function beat(world, wrong)
    Random.act(actions, world, nightOf(giver(world)))
    answer(world, nightOf(giver(world)))
    checkWinner(nightOf(giver(world)), wrong)
    world:step(number(3))
end

local function allBack(world)
    for _, player in ipairs(world.players) do
        if player.dropped then
            player.dropped = nil
            world:reload(player)
        end
    end
end

test("loot played at random: every client ends with the same evening", function()
    Random.play(4, function(wrong)
        local count, plain = 4 + number(5), number(3) - 1
        local raiders, choices, hard = { unpack(names, 1, count) }, {}, {}
        for index = 2, count do
            choices[index] = number(4) > 1 and { Loot.items[number(4)] } or nil
        end
        if number(3) == 1 then
            hard[Loot.items[6]] = "G"
        end
        local world, players = Loot.start(raiders, choices, hard, plain)
        world.lag = number(5)
        for index, player in ipairs(players) do
            player.plain = index > count - plain
        end
        for _ = 1, 90 do
            beat(world, wrong)
        end
        allBack(world)
        world:step(150)
        compare(world, wrong)
    end)
end)

-- Several evenings in a row ---------------------------------------------------------

-- What is known of each piece given on each evening: { [evening] = { [piece] = text } }.
local function given(evenings, list)
    for _, evening in ipairs(evenings) do
        local own = list[evening.id] or {}
        list[evening.id] = own
        for id, piece in pairs(evening.pieces) do
            own[id] = piece.state ~= "N"
                    and table.concat({
                        piece.item,
                        piece.state,
                        piece.how or "",
                        piece.target or "",
                        piece.value or "",
                    }, " ")
                or nil
        end
    end
    return list
end

local function remember(world)
    for _, player in ipairs(world.players) do
        local night = nightOf(player)
        player.seen = given({ night and night:data() }, player.seen or {})
    end
end

test("several evenings at random: every client keeps what it saw given", function()
    Random.play(2, function(wrong)
        local world = Loot.start({ unpack(names, 1, 4 + number(3)) }, {}, {})
        world.lag = number(4)
        for evening = 1, 3 do
            if evening > 1 then
                world:tell("another evening")
                allBack(world)
                world.beaten = 0
                world.now = world.now + one({ 7, 20 }) * 3600
                world:step(5)
                if number(4) == 1 then
                    takeOver(world)
                    world:step(5)
                end
                kill(world, nightOf(giver(world)))
            end
            for _ = 1, 45 do
                beat(world, wrong)
                remember(world)
            end
            world:step(40)
            remember(world)
        end
        for _, player in ipairs(world.players) do
            local night = nightOf(player)
            local kept = given(night and night:evenings() or {}, {})
            for id, own in pairs(night and player.seen or {}) do
                for piece, text in pairs(own) do
                    local now = kept[id] and kept[id][piece]
                    if now ~= text then
                        wrong(("%s saw %s and keeps %s"):format(player.name, text, tostring(now)))
                    end
                end
            end
        end
    end)
end)
