-- "Lo voglio": the saved list, what the guild hears of it, the road through the
-- followed pieces and the ways to save one from the game.
local addon, World, equal, test = ...
local Wishes, Road = addon.Wishes, addon.WishRoad
-- The list is hidden for now; what is kept goes on working underneath.
Wishes.enabled = true

local function guild(names)
    local world, cores, players = World.new(), {}, {}
    for index, name in ipairs(names) do
        players[index] = world:player(name, index)
        cores[index] = world:connect(players[index])
    end
    world:step(60)
    return world, cores, players
end

test("wishes: the list saves, follows twelve at most and lets go", function()
    local _, cores = guild({ "Alfa" })
    local wishes = cores[1].wishes
    equal(wishes:add(11815), "saved")
    equal(wishes:add(11815), "known")
    equal(wishes:add("11815"), "unavailable")
    equal(wishes:add(-1), "unavailable")
    equal(wishes:follow(999, true), false)
    for id = 1, 12 do
        equal(wishes:add(id), "saved")
        equal(wishes:follow(id, true), true)
    end
    equal(wishes:follow(11815, true), false)
    equal(wishes:follow(12, true), true)
    equal(wishes:follow(3, false), true)
    equal(wishes:follow(11815, true), true)
    local ids = wishes:followed()
    equal(#ids, 12)
    equal(ids[1], 1)
    equal(ids[12], 11815)
    equal(#wishes:list(), 13)
    equal(wishes:remove(1), true)
    equal(wishes:remove(1), false)
    equal(#wishes:followed(), 11)
    -- Damaged saved data opens as an empty list.
    cores[1].settings.wishes[cores[1].character] = 7
    equal(#wishes:list(), 0)
    equal(wishes:add(5), "saved")
end)

test("wishes: the list has an end, and an owned piece leaves it", function()
    local _, cores = guild({ "Alfa" })
    local core, wishes = cores[1], cores[1].wishes
    for id = 1, Wishes.capacity do
        wishes:add(id)
    end
    equal(wishes:add(11815), "full")
    local found, bags = {}, {}
    core.wishFound = function(id)
        found[#found + 1] = id
    end
    local original = addon.ItemSteps.owned
    addon.ItemSteps.owned = function(_, id)
        return bags[id]
    end
    bags[7], bags[11815] = "bags", "worn"
    wishes:dirty()
    wishes:tick(core.platform:time() + 2, false)
    local again = wishes:add(11815)
    addon.ItemSteps.owned = original
    equal(#found, 1)
    equal(found[1], 7)
    equal(wishes:get(7), nil)
    equal(again, "owned")
end)

test("wishes: the guild sees who looks for a piece, until the option is off", function()
    local world, cores = guild({ "Alfa", "Beta" })
    local a, b = cores[1], cores[2]
    a.wishes:add(11815)
    a.wishes:add(13164)
    world:step(60)
    local rows = b.wishes:seekers(11815)
    equal(#rows, 1)
    equal(rows[1].guid, a.character)
    equal(rows[1].online, true)
    equal(#b.wishes:seekersIn("blackrockDepths"), 1)
    equal(#b.wishes:seekersIn("lowerBlackrockSpire")[1].items, 1)
    equal(#b.wishes:seekersIn("stratholme"), 0)
    -- Never oneself.
    equal(#a.wishes:seekers(11815), 0)
    -- Who comes later asks for what it missed.
    local newcomer = world:player("Tardi", 5)
    local late = world:connect(newcomer)
    world:setPresence(newcomer, nil)
    world:step(120)
    equal(#late.wishes:seekers(13164), 1)
    a.wishes:setVisible(false)
    a.wishes:add(871)
    world:step(60)
    equal(#b.wishes:seekers(11815), 0)
    equal(#b.wishes:seekers(871), 0)
    equal(#a.wishes:list(), 3)
    a.wishes:setVisible(true)
    world:step(60)
    equal(#b.wishes:seekers(871), 1)
end)

test("wishes: what a changed client sends is refused or stays its own", function()
    local world, cores, players = guild({ "Alfa", "Beta" })
    local a, b = cores[1], cores[2]
    local at = b.platform:serverTime()
    local unpack = Wishes.codec.unpack
    equal(unpack(("W|%d|5,6"):format(at), at).ids[2], 6)
    equal(#unpack(("W|%d|"):format(at), at).ids, 0)
    equal(unpack(("W|%d|5,5"):format(at), at), nil)
    equal(unpack(("W|%d|0"):format(at), at), nil)
    equal(unpack(("W|%d|99999999"):format(at), at), nil)
    equal(unpack(("W|%d|5;6"):format(at), at), nil)
    equal(unpack(("W|%d|5"):format(at + 1000), at), nil)
    local many = {}
    for id = 1, Wishes.shared + 1 do
        many[id] = id
    end
    equal(unpack(Wishes.codec.pack(at, many), at), nil)
    local function inject(sender, body)
        for _, frame in ipairs(addon.RecordWire.frames(body)) do
            b:receive(Wishes.prefix, b.release:encode(frame), "GUILD", sender)
        end
    end
    inject(players[1].name, ("W|%d|42"):format(at))
    equal(b.wishes:seekers(42)[1].guid, a.character)
    -- An older list does not come back, and strangers are not heard.
    inject(players[1].name, ("W|%d|43"):format(at - 50))
    equal(#b.wishes:seekers(43), 0)
    inject("Estraneo-Reame", ("W|%d|44"):format(at))
    equal(#b.wishes:seekers(44), 0)
    -- Members gone and lists nobody confirms are dropped.
    b.guild.wishes["Player-0-FFFF"] = { at = at, heard = at, ids = { 1 } }
    b.guild.wishes["Player-0-FFFE"] = "x"
    b.wishes:prune(at)
    equal(b.guild.wishes["Player-0-FFFF"], nil)
    equal(b.guild.wishes["Player-0-FFFE"], nil)
    equal(b.guild.wishes[a.character] ~= nil, true)
    b.wishes:prune(at + Wishes.lifetime + 1)
    equal(b.guild.wishes[a.character], nil)
    world:step(1)
end)

local places = {
    [1] = { dungeon = "blackrockDepths", effort = "short" },
    [2] = { dungeon = "blackrockDepths", effort = "short" },
    [3] = { dungeon = "lowerBlackrockSpire", effort = "short" },
    [4] = { dungeon = "upperBlackrockSpire", effort = "short" },
    [5] = { dungeon = "upperBlackrockSpire", effort = "short" },
    [6] = { dungeon = "hyjalSummit", raid = "hyjalSummit", effort = "long" },
    [7] = { meanwhile = true, effort = "long" },
    [8] = { meanwhile = true, effort = "guild" },
    [9] = { zone = 1434, effort = "now" },
    [10] = { dungeon = "stratholme", effort = "short" },
    [11] = { effort = "long", meanwhile = true },
}
for id, fact in pairs(places) do
    fact.id = id
end
local function facts(id)
    return places[id]
end

local function order(ids, gates, level)
    local road = Road.order(ids, facts, function(key)
        return gates[key] or {}
    end, level)
    local keys = {}
    for index, step in ipairs(road.steps) do
        keys[index] = step.key
    end
    return table.concat(keys, " "), road
end

test("wish road: the simplest first, and the place that opens another one before it", function()
    local gates = {
        upperBlackrockSpire = { access = "ubrs" },
        hyjalSummit = { raid = true },
    }
    local keys, road = order({ 6, 4, 5, 3, 1, 2, 7, 8, 9 }, gates, 60)
    equal(keys, "zone:1434 lowerBlackrockSpire blackrockDepths upperBlackrockSpire hyjalSummit")
    equal(road.steps[2].opens, "upperBlackrockSpire")
    equal(#road.meanwhile, 2)
    equal(road.meanwhile[1].id, 8)
    -- With the access done only the pieces count, at the same level.
    keys, road = order({ 3, 4, 5, 1, 2, 10 }, {}, 60)
    equal(keys, "blackrockDepths upperBlackrockSpire lowerBlackrockSpire stratholme")
    equal(road.steps[3].opens, nil)
    -- A lower dungeon is simpler, and what asks for a key waits.
    keys = order({ 4, 5, 3, 1, 10 }, {
        blackrockDepths = { level = 52, need = { title = "Key" } },
        stratholme = { level = 58 },
        lowerBlackrockSpire = { level = 55 },
        upperBlackrockSpire = { level = 59 },
    }, 60)
    equal(keys, "lowerBlackrockSpire stratholme upperBlackrockSpire blackrockDepths")
end)

test("wish road: what the level does not allow yet waits", function()
    local gates = { blackrockDepths = { level = 48 }, stratholme = { level = 45 } }
    local keys, road = order({ 1, 2, 10 }, gates, 46)
    equal(keys, "stratholme level:48 blackrockDepths")
    equal(road.steps[2].climb .. " " .. road.steps[2].from, "48 46")
    equal(road.steps[2].unlocks[1].key .. " " .. #road.steps[2].unlocks, "blackrockDepths 1")
    -- Without a level nothing waits.
    equal((order({ 1, 2, 10 }, gates)), "stratholme blackrockDepths")
    -- An opener above the level still comes before what it opens.
    keys = order({ 3, 4 }, {
        lowerBlackrockSpire = { level = 55 },
        upperBlackrockSpire = { access = "ubrs" },
    }, 50)
    equal(keys, "level:55 lowerBlackrockSpire upperBlackrockSpire")
end)

-- What Daniele saw at level 56: the pieces of a dungeon drop, but the chain that
-- changes them asks for level 58, so another dungeon comes first.
test("wish road: every build does first what it can finish, with the levels between", function()
    local Data, chain = addon.PreRaidData, addon.PieceCostData.chain.level
    local climbs, handIns = 0, 0
    for index, classID in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do
        local world = World.new()
        local core = world:connect(world:player("Ordine", index))
        world:step(4)
        core.roster.members[core.character].classID = classID
        local cache = {}
        local function read(id)
            cache[id] = cache[id] or Road.facts(core, id)
            return cache[id]
        end
        local function gate(key)
            return Road.gate(core, key)
        end
        for _, build in ipairs(addon.BisRoad.builds(core)) do
            for _, list in ipairs({ Data.lists[build], Data.raid[build] }) do
                local ids = {}
                for _, id in ipairs(list) do
                    ids[#ids + 1] = id ~= 0 and id or nil
                end
                for _, level in ipairs({ 30, 52, 56, 58, 60 }) do
                    local reached, count, seen = level, 0, {}
                    for _, step in ipairs(Road.order(ids, read, gate, level).steps) do
                        if step.climb then
                            assert(step.climb > reached and step.climb <= 60, build)
                            assert(#step.unlocks > 0 and step.from == level, build)
                            reached, climbs = step.climb, climbs + 1
                        else
                            count, seen[step.key] = count + 1, true
                            assert((step.gate.level or 0) <= reached, build)
                            assert(not step.after or seen[step.after.key], build)
                            for _, fact in ipairs(step.pieces) do
                                assert(not fact.target or reached >= chain, build)
                                handIns = handIns + (fact.target and 1 or 0)
                            end
                        end
                    end
                    assert(count > 0, build)
                end
            end
        end
    end
    assert(climbs > 100 and handIns > 100, climbs .. " " .. handIns)
end)

test("wish road: a long piece is skipped only for an open raid, never a wished one", function()
    local stops = {
        { slot = "A", state = "missing", pre = 11, raid = 6 },
        { slot = "B", state = "missing", pre = 10, raid = 6 },
        { slot = "C", state = "pre", pre = 1, raid = 6, raidOwned = "worn" },
    }
    local function open()
        return true
    end
    local function text(ids)
        return table.concat(ids, " ")
    end
    local ids, skipped = Road.pieces("raid", { 3 }, stops, facts, open)
    equal(text(ids), "3 6 10")
    equal(skipped[1].id, 11)
    equal(skipped[1].instead, 6)
    ids, skipped = Road.pieces("raid", { 11 }, stops, facts, open)
    equal(text(ids), "11 6 10")
    equal(#skipped, 0)
    ids, skipped = Road.pieces("raid", {}, stops, facts, function()
        return false
    end)
    equal(text(ids), "11 6 10")
    equal(#skipped, 0)
    equal(text((Road.pieces("pre", { 3 }, stops, facts, open))), "3 11 10")
    equal(text((Road.pieces("own", { 3 }, stops, facts, open))), "3")
end)

test("wish road: the catalogues say where the real pieces are", function()
    local _, cores = guild({ "Alfa" })
    local core = cores[1]
    equal(Road.facts(core, 11815).dungeon, "blackrockDepths")
    equal(Road.facts(core, 13164).dungeon, "lowerBlackrockSpire")
    -- A quest that ends in a dungeon is a piece of the dungeon.
    equal(Road.facts(core, 13965).dungeon, "upperBlackrockSpire")
    equal(Road.facts(core, 19325).meanwhile, true)
    -- An item nobody knows raises nothing.
    equal(Road.facts(core, 9999998).meanwhile, true)
    core.wishes:add(11815)
    core.wishes:follow(11815, true)
    local road = Road.read(core, "own", nil, {})
    equal(road.steps[1].dungeon, "blackrockDepths")
    equal(road.total, 1)
    equal(Road.read(core, "raid", { state = "reading" }, {}).unread, true)
end)

test("bis road: a goal without a choice follows the list, and found pieces count", function()
    local world = World.new()
    local core = world:connect(world:player("Goal", 1))
    world:step(4)
    local bis = addon.BisRoad.of(core)
    equal(bis:mode(), "pre")
    core.wishes:add(11815)
    core.wishes:add(13164)
    core.wishes:follow(11815, true)
    core.wishes:follow(13164, true)
    equal(bis:mode(), "own")
    local owned, road = addon.ItemSteps.owned, bis:read()
    equal(road.goals.own.done .. "/" .. road.goals.own.total, "0/2")
    addon.ItemSteps.owned = function(_, id)
        return id == 11815 and "bags" or nil
    end
    core.wishes:collect()
    addon.ItemSteps.owned = owned
    road = bis:read()
    equal(road.goals.own.done .. "/" .. road.goals.own.total, "1/2")
    -- Panoramica hears it only after its own reading.
    bis.character = core.character
    local card = assert(bis:card())
    equal(card.page .. " " .. card.count, "bisRoad 1 pezzo su 2")
    equal(card.fraction, 0.5)
    -- An empty list begins again.
    core.wishes:remove(13164)
    core.wishes:add(13164)
    equal(core.wishes:got(), 0)
end)

local Game = assert(loadfile("tests/game.lua"))()

-- A game with the tooltips, the dressing room and the keys, `bound`.
local function capture(shown, bound)
    local hooks = {}
    hooks.game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            game.wishes = shown
            local env = game.env
            env.TooltipDataProcessor = {
                AddTooltipPostCall = function(_, run)
                    hooks.post = run
                end,
            }
            env.Enum = setmetatable({ TooltipDataType = { Item = 0 } }, { __index = env.Enum })
            function env.hooksecurefunc(name, run)
                if name == "DressUpItemLink" then
                    hooks.dress = run
                end
            end
            function env.DressUpItemLink() end
            env.DressUpFrame = env.CreateFrame("Frame", nil, env.UIParent)
            env.DressUpFrame:SetSize(450, 545)
            env.ItemRefTooltip = env.CreateFrame("GameTooltip", nil, env.UIParent)
            for _, tip in ipairs({ env.GameTooltip, env.ItemRefTooltip }) do
                function tip:AddLine(text)
                    self.said = (self.said or "") .. text .. ";"
                end
                function tip:AddDoubleLine(left, right)
                    self.said = (self.said or "") .. left .. "=" .. right .. ";"
                end
            end
            function env.GetBindingKey(name)
                return bound[name]
            end
            function env.GetBindingAction(key)
                return key == "ALT-V" and bound.VIPERIUM_WISH == key and "VIPERIUM_WISH" or ""
            end
            function env.SetBinding(key, name)
                bound.VIPERIUM_WISH = name and key or nil
                return true
            end
            function env.SaveBindings(set)
                bound.saved = set
            end
            function env.GetCurrentBindingSet()
                return 1
            end
        end,
    })
    -- What an item is worth has its own tests (gain_tooltip).
    hooks.game.core.settings.gainRows = false
    return hooks.game, hooks
end

test("wishes: the key, the chat link and the dressing room save a piece", function()
    local bound = {}
    local game, hooks = capture(true, bound)
    local env, core, ui, post, dress = game.env, game.core, game.ui, hooks.post, hooks.dress
    -- Three real pieces of equipment, as the client describes them.
    local instant = env.C_Item.GetItemInfoInstant
    function env.C_Item.GetItemInfoInstant(id)
        if id == 11815 or id == 13164 or id == 13340 then
            return id, nil, nil, "INVTYPE_TRINKET", 134400, 4, 0
        end
        return instant(id)
    end
    -- The invented bags hold one of everything.
    function game.runtime.ItemSteps.owned() end
    game.tick(3)
    equal(bound.VIPERIUM_WISH, "ALT-V")
    equal(bound.saved, 1)
    local ids = { 11815, 13164, 13340 }
    local tip = env.GameTooltip
    function tip.GetItem()
        return "Hand of Justice", "|Hitem:11815::|h[x]|h"
    end
    tip:Show()
    env.ViperiumWish()
    assert(core.wishes:get(ids[1]), "the key saves the item under the pointer")
    local toast = ui.wishCard.toast
    assert(toast:IsShown())
    equal(toast.text:GetText(), game.runtime.L.wish.saved)
    -- Annulla takes it out again, Guidami follows it.
    toast.second:Click()
    equal(core.wishes:get(ids[1]), nil)
    env.ViperiumWish()
    toast.main:Click()
    equal(#core.wishes:followed(), 1)
    post(tip, { id = ids[1] })
    equal(tip.said, game.runtime.L.wish.inList .. ";")
    -- The link of the chat has its button.
    env.ItemRefTooltip:Show()
    post(env.ItemRefTooltip, { id = ids[2] })
    equal(env.ItemRefTooltip.said, game.runtime.L.wish.want .. "=ALT-V;")
    -- The option takes the row away and leaves the key; what is in the list says so.
    core.settings.wishRow, env.ItemRefTooltip.said, tip.said = false, nil, nil
    post(env.ItemRefTooltip, { id = ids[2] })
    equal(env.ItemRefTooltip.said, nil)
    post(tip, { id = ids[1] })
    equal(tip.said, game.runtime.L.wish.inList .. ";")
    core.settings.wishRow = nil
    ui.wishCapture.link:Click()
    assert(core.wishes:get(ids[2]))
    ui.wishCapture.link:Click()
    equal(core.wishes:get(ids[2]), nil)
    env.DressUpFrame:Show()
    dress("|Hitem:13340::|h[x]|h")
    assert(ui.wishCapture.dress:IsShown())
    ui.wishCapture.dress.button:Click()
    assert(core.wishes:get(ids[3]))
    -- The pages show them.
    ui:show()
    ui:navigate("bisRoad", nil, "wishes")
    game.tick(1)
    local bis = ui.bisRoad
    equal(bis.tab, "wishes")
    equal(#bis.pages.wishes.cards, 2)
    ui:navigate("bisRoad", nil, "todo")
    game.tick(1)
    equal(bis.bis:read().mode, "own")
    assert(bis.pages.todo.next:IsShown())
    -- Another goal is one click away and stays chosen.
    bis.pages.todo.goals[2]:Click()
    equal(core.settings.wishMode, "raid")
    equal(bis.bis:read().mode, "raid")
    bis.pages.todo.goals[3]:Click()
    equal(core.settings.wishMode, "own")
    -- The menu opens it on what to do; the page of the raids holds only those.
    bis:open("gear")
    ui:navigate("bisRoad")
    equal(bis.tab, "todo")
    ui:navigate("goals")
    game.tick(1)
    assert(ui.goals.band:IsShown())
    ui:navigate("bisRoad")
    -- Twelve are followed: the thirteenth asks for a place.
    for id = 1, 11 do
        core.wishes:add(id)
        core.wishes:follow(id, true)
    end
    ui:wishes():follow(ids[3])
    local chooser = ui.wishCard.chooser
    assert(chooser:IsShown())
    chooser.icons[1]:Click()
    chooser.main:Click()
    assert(not chooser:IsShown())
    assert(core.wishes:get(ids[3]).followed and not core.wishes:get(ids[1]).followed)
    -- The key was given once: taken away, it stays away.
    bound.VIPERIUM_WISH = nil
    ui.wishCapture.bound = nil
    game.tick(2)
    equal(bound.VIPERIUM_WISH, nil)
end)

test("wishes: while the list is hidden nothing shows it, and what was saved stays", function()
    local bound = { VIPERIUM_WISH = "ALT-V" }
    local game, hooks = capture(false, bound)
    local env, core, ui, runtime = game.env, game.core, game.ui, game.runtime
    local me = core.character
    local saved = { items = { [11815] = { at = 5, followed = 1 } }, changed = 5 }
    core.settings.wishes, core.settings.wishMode = { [me] = saved }, "own"
    core.settings.wishKeys = { [me] = true }
    ui.wishCapture.bound = nil
    function runtime.ItemSteps.owned()
        return "bags"
    end
    core.wishes:dirty()
    game.tick(3)
    -- The key is free again, and a found piece does not leave the list.
    equal(bound.VIPERIUM_WISH, nil)
    equal(core.settings.wishKeys[me], nil)
    equal(env.ViperiumWish, nil)
    equal(saved.items[11815].followed, 1)
    equal(#core.wishes:list() + #core.wishes:followed(), 0)
    equal(core.wishes:add(13164), "unavailable")
    -- The guild neither hears nor is heard.
    equal(core.wishes.transport, nil)
    for guid in pairs(core.roster.members) do
        core.guild.wishes = { [guid] = { at = 1, heard = 1, ids = { 11815 } } }
    end
    equal(#core.wishes:seekers(11815), 0)
    -- An older version still talks about it.
    local other
    for guid, member in pairs(core.roster.members) do
        other = guid ~= me and member.name or other
    end
    for _, text in ipairs({ "H", "W|5|11815", "D|broken" }) do
        core:receive(Wishes.prefix, text, "GUILD", other or "Vecchia-Reame")
    end
    equal(core.wishes.transport, nil)
    -- No line, no button.
    equal(hooks.dress, nil)
    for _, tip in ipairs({ env.GameTooltip, env.ItemRefTooltip }) do
        tip:Show()
        hooks.post(tip, { id = 11815 })
        equal(tip.said, nil)
    end
    equal(ui.wishCapture.link, nil)
    ui:show()
    ui:navigate("bisRoad", nil, "wishes")
    game.tick(1)
    local bis = ui.bisRoad
    equal(bis.tab, "todo")
    equal(bis.pages.wishes, nil)
    equal(#bis.pages.todo.goals, 2)
    equal(bis.bis:read().mode, "pre")
    -- Nothing drawn says its name, on any page.
    local function words()
        for _, object in ipairs(game.client.objects) do
            local text = object.GetText and object:GetText()
            local visible = type(text) == "string" and object.IsVisible and object:IsVisible()
            assert(not visible or not text:find("[Ll]o voglio»") and text ~= "Lo voglio", text)
        end
    end
    for _, page in ipairs({
        "overview",
        "bisRoad",
        "upgrades",
        "dungeonLoot",
        "options",
        "diagnostics",
        "search",
    }) do
        ui:navigate(page)
        game.tick(1)
        words()
    end
    for _, release in ipairs(runtime.L.releaseChanges) do
        for _, note in ipairs(release) do
            assert(not table.concat(note, " "):find("[Ll]o voglio"), release.version)
        end
    end
    assert(not runtime.L.rehearsalCases.wishList)
end)

Wishes.enabled = false
