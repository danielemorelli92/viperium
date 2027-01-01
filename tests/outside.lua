local addon, World, equal, test = ...
local Model, Codec, Signal = addon.OutsideModel, addon.SignalWire, addon.SignalModel
local none = function()
    return false
end

local function names(rows)
    local list = {}
    for index, row in ipairs(rows) do
        list[index] = row.name
    end
    return table.concat(list, ",")
end

-- A guild member whose client shows the invented group finder of the
-- rehearsals, with an own dungeon search already started.
local function player(world, name, order, source)
    local fixture = world:player(name, order)
    local core = world:connect(fixture)
    fixture.level, fixture.presence = 20, 1
    source = source or {}
    source.party, source.listings = source.party or {}, source.listings or {}
    source.invites, source.whispers = {}, {}
    local api = core.platform.api
    api.UnitLevel = function()
        return fixture.level
    end
    api.C_Map = {
        GetBestMapForUnit = function()
            return 10
        end,
        GetMapInfo = function()
            return { name = "Durotar", mapType = 3 }
        end,
    }
    local finder = addon.RehearsalFinder.new(source, function(...)
        if not source.silent then
            core.outside:observe(...)
        end
    end)
    for field, read in pairs(finder:party(api)) do
        api[field] = read
    end
    api.C_LFGList = finder:list({
        GetActivityInfoTable = function(id)
            local titles = { [81] = "Spedizione", [82] = "Altra spedizione" }
            return titles[id]
                    and {
                        categoryID = 2,
                        fullName = titles[id],
                        minLevel = 12,
                        minLevelSuggestion = 15,
                        maxLevelSuggestion = 25,
                    }
                or nil
        end,
    })
    api.C_ChatInfo = setmetatable({
        InChatMessagingLockdown = function()
            return source.lockdown == true
        end,
        SendChatMessage = function(text, kind, _, target)
            source.whispers[#source.whispers + 1] = { text = text, kind = kind, target = target }
        end,
    }, { __index = api.C_ChatInfo })
    function core.platform.inviteToParty(_, target)
        source.invites[#source.invites + 1] = target
        return true
    end
    return core, source, finder, fixture
end

local function start(core, roles, activity)
    local status, key =
        core.groups:publish({ kind = "dungeon", activity = activity or 81, xp = true, roles = roles or 1 })
    equal(status, "signalPublished")
    core.outside:reset()
    return assert(key)
end

local function listed(name, class, role, level, more)
    local row = { name = name, class = class, roles = { [role] = true }, level = level }
    for field, value in pairs(more or {}) do
        row[field] = value
    end
    return row
end

local function outsider(index, name, role)
    return { guid = "Player-900-0000000" .. index, name = name, class = "MAGE", level = 20, role = role }
end

test("outside names and lines are plain text", function()
    equal(Model.nameKey("Kaelis-Thorne"), "kaelis thorne")
    equal(Model.nameKey("Kaelis Thorne"), "kaelis thorne")
    equal(Model.nameKey("a|Hplayer:x|h"), nil)
    equal(Model.nameKey("a\nb"), nil)
    equal(Model.nameKey(""), nil)
    equal(Model.nameKey(nil), nil)
    equal(Model.plainText(" |cffff0000|Hitem:1|h[Spada]|h|r ora |TInterface\\x:0|t"), "[Spada] ora")
    equal(Model.plainText("a|b\nc"), "a b c")
    equal(Model.plainText("  "), nil)
    equal(Model.plainText({}), nil)
    -- The cut never leaves half a character.
    equal(Model.plainText(("a"):rep(9) .. "è", 10), ("a"):rep(9))
end)

test("outside filters keep the right players and groups", function()
    local filter = Model.filter({ low = 15, high = 25, minimum = 12 })
    equal(filter.low, 15)
    equal(Model.filter({ low = 0, high = 70, minimum = 12 }).high, 60)
    local function person(name, roles, level, more)
        local row = { name = name, key = name, roles = roles, level = level, classID = 8, size = 1 }
        for field, value in pairs(more or {}) do
            row[field] = value
        end
        return row
    end
    local rows = {
        person("low", 4, 14),
        person("high", 4, 26),
        person("healer", 2, 20),
        person("far", 4, 22),
        person("near", 4, 16, { near = true }),
        person("hidden", 0, nil),
        person("gone", 4, 20, { gone = true }),
        person("member", 4, 20),
        person("quick", 4, 20, { style = 3 }),
    }
    local function known(key)
        return key == "member"
    end
    equal(names(Model.players(rows, filter, 4, known)), "near,far,quick,hidden")
    filter.style = 1
    equal(names(Model.players(rows, filter, 4, known)), "near,far,hidden")
    filter.classes[1] = true
    equal(names(Model.players(rows, filter, 4, known)), "")

    filter = Model.filter({ low = 15, high = 25, minimum = 12 })
    local function group(name, size, tanks, healers, damage)
        return person(name, 1, 20, {
            group = true,
            size = size,
            counts = { T = tanks, H = healers, D = damage },
        })
    end
    local groups =
        { group("a", 4, 0, 1, 3), group("b", 3, 1, 1, 1), group("c", 2, 0, 1, 1), group("d", 5, 0, 1, 4) }
    equal(names(Model.groups(groups, filter, 1, 1, none)), "a,c")
    equal(names(Model.groups(groups, filter, 1, 2, none)), "c")
    equal(names(Model.groups(groups, filter, 4, 1, none)), "b,c")
    equal(names(Model.groups(groups, filter, 1, 4, none)), "")
end)

test("the guild comes first: the outside search waits ten minutes or nobody left", function()
    local row = { created = 100, start = 100 }
    equal(Model.due(row, 699, 2, 3), false)
    equal(Model.due(row, 700, 2, 3), true)
    equal(Model.due(row, 101, 2, 0), true)
    equal(Model.due(row, 900, 0, 0), false)
    equal(Model.due({ created = 100, start = 900 }, 800, 2, 0), false)
end)

test("the outside search reads what the finder lists and nothing it hides", function()
    local world = World.new()
    local source = {
        listings = {
            listed("Kaelis Thorne", "MAGE", "dps", 20, { comment = "|cffff0000ciao|r" }),
            listed("Me Myself", "MAGE", "dps", 20, { own = true }),
            listed(nil, "MAGE", "dps", 20),
            listed("Secret Level", "MAGE", "dps", "hidden"),
            listed("Friend Fixture", "MAGE", "dps", 20),
        },
    }
    local a = player(world, "Author", 1, source)
    player(world, "Friend", 6)
    world:step(6)
    world.secret = "hidden"
    local key = start(a)
    local service = a.outside
    equal(service:search(key), nil)
    equal(service.pending, nil)
    -- A guild member is on the left side already; a hidden level drops nobody.
    equal(names(service:players()), "Kaelis Thorne,Secret Level")
    equal(service.listings[1].comment, "ciao")
    equal(service.listings[4].level, nil)
    -- Another search waits its pause, and only the leader of a party searches.
    equal(service:search(key), "outsideWait")
    world.now = world.now + 3
    a.platform.api.IsInGroup = function()
        return true
    end
    a.platform.api.UnitIsGroupLeader = function()
        return false
    end
    equal(service:search(key), "outsideLeader")
    a.platform.api.UnitIsGroupLeader = function()
        return true
    end
    source.lockdown = true
    equal(service:search(key), "outsideLocked")
    source.lockdown = nil
    a.platform.api.C_LFGList = nil
    equal(service:search(key), "outsideNoFinder")
    equal(service:search("nothing"), "signalUnavailable")
end)

test("a listing that changes is read at once and drawn at the next pass", function()
    local world = World.new()
    local source = { listings = { listed("Kaelis Thorne", "MAGE", "dps", 20) } }
    local a = player(world, "Author", 1, source)
    world:step(6)
    local service = a.outside
    service:search(start(a))
    local version = service.version or 0
    source.listings[1].comment = "arrivo subito"
    for _ = 1, 3 do
        equal(service:observe("LFG_LIST_SEARCH_RESULT_UPDATED", 1), false)
    end
    equal(service:players()[1].comment, "arrivo subito")
    equal(service.version, version + 3)
    source.listings[1].gone = true
    equal(service:observe("LFG_LIST_SEARCH_RESULT_UPDATED", 1), false)
    equal(#service:players(), 0)
    -- A listing of another search changes nothing here.
    equal(service:observe("LFG_LIST_SEARCH_RESULT_UPDATED", 7), false)
    equal(service.version, version + 4)
end)

test("an outside search that never answers or is refused ends", function()
    local world = World.new()
    local a, source = player(world, "Author", 1)
    world:step(6)
    local key = start(a)
    source.silent = true
    equal(a.outside:search(key), nil)
    equal(a.outside:tick(a.platform:serverTime()), false)
    world.now = world.now + 16
    equal(a.outside:tick(a.platform:serverTime()), true)
    equal(a.outside.failed, true)
    a.platform.api.C_LFGList.Search = function()
        error("blocked")
    end
    equal(a.outside:search(key), "outsideFailed")
    equal(a.outside.pending, nil)
    -- An answer nobody asked for is another addon's search.
    equal(a.outside:observe("LFG_LIST_SEARCH_RESULTS_RECEIVED"), false)
end)

test("outside invites respect the places of the guild and their pause", function()
    local world = World.new()
    local a, source = player(
        world,
        "Author",
        1,
        { party = { outsider(1, "One X", "HEALER"), outsider(2, "Two X", "DAMAGER") } }
    )
    local b = player(world, "Friend", 6)
    world:step(6)
    local key = start(a)
    world:step(5)
    local mage = { key = "kaelis thorne", name = "Kaelis Thorne", roles = 4 }
    local other = { key = "rokhan vale", name = "Rokhan Vale", roles = 4 }
    equal(a.outside:invite(mage), "groupsInvited")
    equal(a.outside:state(mage.key), "invited")
    equal(a.outside:invite(other), "outsidePause")
    equal(#source.invites, 1)
    world.now = world.now + 91
    equal(a.outside:state(mage.key), nil)
    equal(a.outside:invite({ key = "one x", name = "One X" }), "groupsAlreadyInGroup")
    -- The member who wants to join keeps a place before entering the party.
    local _, count = a.outside:free(key)
    equal(count, 2)
    equal(b.groups:setInterest(key, true, 4), "signalInterestAdded")
    world:step(6)
    _, count = a.outside:free(key)
    equal(count, 1)
    source.party[3] = outsider(3, "Three X", "DAMAGER")
    a.outside.members = nil
    equal(a.outside:invite(other), "outsideNoPlace")
    equal(#source.invites, 1)
    equal(a.outside:invite({}), "groupsInviteUnavailable")
end)

test("asking a group sends one whisper from a click", function()
    local world = World.new()
    local a, source = player(world, "Author", 1, {
        listings = {
            listed("Harlan Reed", "PALADIN", "healer", 20, {
                counts = { TANK = 0, HEALER = 1, DAMAGER = 1 },
                members = {
                    { name = "Harlan Reed", class = "PALADIN", role = "HEALER", level = 20 },
                    { class = "MAGE", role = "DAMAGER" },
                },
            }),
        },
    })
    world:step(6)
    local key = start(a)
    equal(a.outside:search(key), nil)
    local group = assert(a.outside:groupsOpen()[1])
    equal(#source.whispers, 0)
    equal(a.outside:ask(group), "outsideAsked")
    equal(#source.whispers, 1)
    equal(source.whispers[1].kind, "WHISPER")
    equal(source.whispers[1].target, "Harlan Reed")
    equal(#source.whispers[1].text <= Model.maxText, true)
    equal(a.outside:ask(group), "outsideAsked")
    equal(#source.whispers, 1)
end)

test("only who was met here opens a conversation", function()
    local world = World.new()
    local a = player(world, "Author", 1, { listings = { listed("Kaelis Thorne", "MAGE", "dps", 20) } })
    player(world, "Friend", 6)
    world:step(6)
    local key = start(a)
    local service = a.outside
    equal(service:heard("oro in vendita", "Gold Seller", false), false)
    equal(service:observe("CHAT_MSG_WHISPER", "ciao", "Kaelis Thorne"), false)
    equal(service:search(key), nil)
    local changed, wrote = service:observe("CHAT_MSG_WHISPER", "|Hitem:1|h[Spada]|h ciao", "Kaelis-Thorne")
    equal(changed and wrote, true)
    equal(service.chats[1].lines[1].text, "[Spada] ciao")
    equal(service:unreadCount(), 1)
    equal(service:say(service.chats[1], "vieni"), nil)
    -- The client repeats the sent line once: it is not written twice.
    equal(service:observe("CHAT_MSG_WHISPER_INFORM", "vieni", "Kaelis Thorne"), false)
    equal(#service.chats[1].lines, 2)
    equal(service:observe("CHAT_MSG_WHISPER_INFORM", "subito", "Kaelis Thorne"), true)
    equal(#service.chats[1].lines, 3)
    service:seen(service.chats[1])
    equal(service:unreadCount(), 0)
    -- A listed group hears everybody except the guild, whose chat is elsewhere.
    equal(service:publish(2), "outsidePublishing")
    equal(service:heard("ciao", "Friend Fixture", false), false)
    equal(service:heard("posso?", "New Person", false), true)
    -- Lines and conversations are bounded, and hidden text is not kept.
    for index = 1, 60 do
        service:heard("riga " .. index, "New Person", false)
    end
    equal(#service.chats[1].lines, 40)
    for index = 1, 40 do
        service:heard("ciao", "Person " .. index, false)
    end
    equal(#service.chats, 20)
    world.secret = "segreto"
    equal(service:observe("CHAT_MSG_WHISPER", "segreto", "New Person"), false)
end)

test("the group is listed, refused and removed", function()
    local world = World.new()
    local a, source, finder = player(world, "Author", 1)
    world:step(6)
    equal(a.outside:publish(1), "signalUnavailable")
    start(a)
    equal(a.outside:publish(1), "outsidePublishing")
    equal(finder.entry.activityIDs[1], 81)
    equal(finder.entry.newPlayerFriendly, true)
    equal(a.outside.publishing, nil)
    equal(a.outside:publish(1), "outsideListedAlready")
    equal(a.outside:unlist(), "outsideUnlisted")
    equal(a.outside:listed(), false)
    -- Refused by event, by silence and by an error: the game's window remains.
    source.silent = true
    a.platform.api.C_LFGList.CreateListing = function()
        return true
    end
    equal(a.outside:publish(2), "outsidePublishing")
    equal(a.outside:publish(2), "outsideWait")
    equal(a.outside:observe("LFG_LIST_ENTRY_CREATION_FAILED"), true)
    equal(a.outside.refused, true)
    equal(a.outside:publish(2), "outsidePublishing")
    world.now = world.now + 7
    a.outside:tick(a.platform:serverTime())
    equal(a.outside.refused, true)
    a.platform.api.C_LFGList.CreateListing = function()
        error("blocked")
    end
    equal(a.outside:publish(2), "outsidePublishFailed")
    equal(a.outside:openNative(), "outsideNoFinder")
end)

test("a refused listing is not told on the page of the next search", function()
    local world = World.new()
    local a = player(world, "Author", 1)
    world:step(6)
    local first = start(a)
    a.outside:select(first)
    a.platform.api.C_LFGList.CreateListing = function()
        return false
    end
    equal(a.outside:publish(2), "outsidePublishFailed")
    a.outside:select(first)
    equal(a.outside.refused, true)
    equal(a.outside:stop(first), "signalWithdrawn")
    local status, second = a.groups:publish({ kind = "dungeon", activity = 82, xp = true, roles = 1 })
    equal(status, "signalPublished")
    a.outside:select(second)
    equal(a.outside.refused, nil)
end)

test("the guild learns how many places outsiders hold, never who", function()
    local world = World.new()
    local a, source = player(world, "Author", 1)
    local b, stranger = player(world, "Friend", 6), player(world, "Stranger", 6)
    world:step(6)
    local key = start(a)
    world:step(6)
    assert(b.groups:get(key))
    local before = #world.traffic
    source.party[1] = outsider(1, "Kaelis Thorne", "HEALER")
    a.outside.members = nil
    a.outside:tick(a.platform:serverTime())
    world:step(6)
    local seats = b.groups:outsiders()[key]
    equal(seats.H, 1)
    local people = b.groups:people(key)
    equal(#people, 2)
    equal(people[2].name, addon.L.outsideMember)
    equal(people[2].outsider, true)
    for index = before + 1, #world.traffic do
        equal(world.traffic[index].wire:find("Kaelis", 1, true), nil)
    end
    -- Hostile packets: another sender, an old revision, counts out of range.
    local owner, id = key:match("^(.*):(.*)$")
    local forged = Codec.outsiders(owner, id, 9, { T = 1, H = 1, D = 3 })
    b.groups:receive(forged, "GUILD", stranger.character, world.now)
    equal(b.groups:outsiders()[key].T, 0)
    equal(b.groups:acceptOutsiders(key, seats.revision, { T = 1, H = 0, D = 0 }, owner), false)
    equal(b.groups:acceptOutsiders("other:1", 9, { T = 1, H = 0, D = 0 }, owner), false)
    equal(Codec.decodeOutsiders(forged), key)
    for _, bad in ipairs({
        "X|" .. owner .. "|" .. id .. "|0|0|0|1",
        "X|" .. owner .. "|" .. id .. "|1|2|0|1",
        "X|" .. owner .. "|" .. id .. "|1|0|0|4",
        "X|" .. owner .. "|" .. id .. "|1|0|0|1|Kaelis",
        "X|" .. owner .. "|zz|1|0|0|1",
        "X|nobody|" .. id .. "|1|0|0|1",
    }) do
        equal(Codec.decodeOutsiders(bad), nil)
    end
    -- They leave: the place is free again for everybody.
    source.party[1] = nil
    a.outside.members = nil
    a.outside:tick(a.platform:serverTime())
    world:step(6)
    equal(b.groups:outsiders()[key].H, 0)
    equal(#b.groups:people(key), 1)
end)

test("a party member the client hides is not told as an outsider", function()
    local world = World.new()
    local a, source = player(world, "Author", 1, { party = { { name = "Kaelis Thorne", role = "DAMAGER" } } })
    world:step(6)
    local key = start(a)
    a.outside:tick(a.platform:serverTime())
    equal(a.groups:outsiders()[key], nil)
    source.party[1].guid = "Player-900-00000001"
    a.outside.members = nil
    a.outside:tick(a.platform:serverTime())
    equal(a.groups:outsiders()[key].D, 1)
end)

test("the last place taken stops the search of the guild", function()
    local world = World.new()
    local a, source = player(world, "Author", 1)
    local b = player(world, "Friend", 6)
    world:step(6)
    local key = start(a)
    world:step(6)
    for index, role in ipairs({ "HEALER", "DAMAGER", "DAMAGER" }) do
        source.party[index] = outsider(index, "Person " .. index, role)
    end
    a.outside.members = nil
    a.outside:tick(a.platform:serverTime())
    equal(a.outside.finished, nil)
    source.party[4] = outsider(4, "Person 4", "DAMAGER")
    a.outside.members = nil
    a.outside:tick(a.platform:serverTime())
    -- The search stays a moment for who took the last place.
    equal(a.outside.finished, nil)
    world:step(13)
    equal(a.outside:tick(a.platform:serverTime()), true)
    equal(#a.outside.finished.people, 5)
    equal(a.groups:get(key), nil)
    world:step(6)
    equal(b.groups:get(key), nil)
    -- Someone leaves: the finished state goes, nothing reopens by itself.
    source.party[4] = nil
    a.outside.members = nil
    equal(a.outside:tick(a.platform:serverTime()), true)
    equal(a.outside.finished, nil)
    equal(a.groups:get(key), nil)
    equal(Signal.active(nil, 0) or false, false)
end)

test("a whisper after the search is over opens no conversation and makes no sound", function()
    local world = World.new()
    local source = { listings = { listed("Kaelis Thorne", "MAGE", "dps", 20) } }
    local a = player(world, "Author", 1, source)
    world:step(4)
    local key = start(a)
    equal(a.outside:search(key), nil)
    equal(#a.outside:players(), 1)
    equal(a.groups:withdraw(key), "signalWithdrawn")
    local changed, wrote = a.outside:observe("CHAT_MSG_WHISPER", "ciao", "Kaelis Thorne")
    equal(changed, false)
    equal(wrote, nil)
    equal(#a.outside.chats, 0)
end)

test("stopping a listed search takes its listing out of the game", function()
    local world = World.new()
    local a = player(world, "Author", 1)
    world:step(4)
    local key = start(a)
    equal(a.outside:publish(2), "outsidePublishing")
    equal(a.outside:listed(), true)
    equal(a.outside:stop(key), "signalWithdrawn")
    equal(a.outside:listed(), false)
    -- A listing that the game keeps is told to the player, who can remove it.
    key = start(a)
    equal(a.outside:publish(2), "outsidePublishing")
    a.platform.api.C_LFGList.RemoveListing = function()
        error("blocked")
    end
    local status, listing = a.outside:stop(key)
    equal(status, "signalWithdrawn")
    equal(listing, "outsideUnlistFailed")
end)

test("members who log in together all learn the open searches", function()
    local world = World.new()
    local a = player(world, "Author", 1)
    local late, fixtures, saved = {}, {}, {}
    for i = 1, 4 do
        local core, _, _, fixture = player(world, "Late" .. i, 6)
        late[i], fixtures[i] = core, fixture
    end
    for _, o in ipairs(world.players) do
        if o.core then
            o.core:rosterChanged(false)
        end
    end
    world:step(20)
    for i = 1, 4 do
        saved[i] = late[i].db
        world:logout(fixtures[i])
    end
    world:step(5)
    local key = start(a)
    world:step(20)
    local again = {}
    for i = 1, 4 do
        again[i] = world:connect(fixtures[i], saved[i])
        for _, name in ipairs({ "UnitLevel", "C_Map", "C_LFGList" }) do
            again[i].platform.api[name] = late[i].platform.api[name]
        end
        world:setPresence(fixtures[i], 1)
    end
    world:step(40)
    for i = 1, 4 do
        equal(again[i].groups:get(key) ~= nil, true)
    end
end)

test("a group asked for one dungeon can be asked for the next one", function()
    local world = World.new()
    local listing = listed("Kaelis Thorne", "MAGE", "dps", 20, {
        counts = { T = 0, H = 1, D = 1 },
        party = { { name = "Mira Vale", class = "PRIEST", role = "healer", level = 20 } },
    })
    local source = { listings = { listing } }
    local a = player(world, "Author", 1, source)
    world:step(4)
    local key = start(a)
    a.outside:search(key)
    equal(
        a.outside:ask({
            key = "kaelis thorne",
            name = "Kaelis Thorne",
            size = 2,
            group = true,
            counts = { T = 0, H = 1, D = 1 },
        }),
        "outsideAsked"
    )
    equal(#source.whispers, 1)
    a.groups:withdraw(key)
    world:step(3600)
    local second = start(a, 1, 82)
    a.outside:select(second)
    equal(a.outside:state("kaelis thorne"), nil)
    a.outside:ask({
        key = "kaelis thorne",
        name = "Kaelis Thorne",
        size = 2,
        group = true,
        counts = { T = 0, H = 1, D = 1 },
    })
    equal(#source.whispers, 2)
end)

test("an older search gives back the places of the outsiders", function()
    local world = World.new()
    local source = { party = { outsider(1, "Kaelis Thorne", "DAMAGER") } }
    local a = player(world, "Author", 1, source)
    local b = player(world, "Bea", 6)
    world:step(8)
    local first = start(a)
    world:step(12)
    local second = start(a, 1, 82)
    world:step(12)
    local function tick(n)
        for _ = 1, n do
            a.outside:tick(a.platform:serverTime())
            world:step(1)
        end
    end
    a.outside:select(first)
    tick(12)
    equal(b.groups:outsiders()[first].D, 1)
    a.outside:select(second)
    tick(12)
    equal(b.groups:outsiders()[second].D, 1)
    equal(b.groups:outsiders()[first].D, 0)
end)

test("two lines sent quickly appear once each", function()
    local world = World.new()
    local a = player(world, "Author", 1, { silent = true })
    world:step(4)
    local key = start(a)
    a.outside:select(key)
    local chat = a.outside:chat({ key = "kaelis thorne", name = "Kaelis Thorne" })
    a.outside:say(chat, "uno")
    a.outside:say(chat, "due")
    a.outside:observe("CHAT_MSG_WHISPER_INFORM", "uno", "Kaelis Thorne")
    a.outside:observe("CHAT_MSG_WHISPER_INFORM", "due", "Kaelis Thorne")
    equal(#chat.lines, 2)
end)

test("the first message to a new stranger waits its pause, an answer does not", function()
    local world = World.new()
    local source =
        { listings = { listed("Kaelis Thorne", "MAGE", "dps", 20), listed("Mira Vale", "MAGE", "dps", 20) } }
    local a = player(world, "Author", 1, source)
    world:step(4)
    local key = start(a)
    a.outside:search(key)
    local first = a.outside:chat({ key = "kaelis thorne", name = "Kaelis Thorne" })
    local second = a.outside:chat({ key = "mira vale", name = "Mira Vale" })
    equal(a.outside:say(first, "ciao"), nil)
    equal(a.outside:say(first, "ci sei?"), nil)
    equal(a.outside:say(second, "ciao"), "outsidePause")
    equal(#source.whispers, 2)
    world:step(3)
    equal(a.outside:say(second, "ciao"), nil)
    equal(#source.whispers, 3)
end)

test("an answer that arrives before its search waits for it", function()
    local world = World.new()
    local a = player(world, "Author", 1)
    local _, _, _, bea = player(world, "Bea", 6)
    local c = player(world, "Carlo", 6)
    world:step(6)
    local key = start(a)
    local row = a.groups:get(key)
    c.groups:receive(Codec.interest(row.owner, row.id, 1, true), "WHISPER", bea.guid, 1)
    c.groups:receive(Codec.interestRoles(row.owner, row.id, 1, 2), "WHISPER", bea.guid, 1)
    equal(#c.groups:interestRoster(key), 0)
    world:step(20)
    equal(#c.groups:interestRoster(key), 1)
    equal(c.groups:people(key)[2].roles, 2)
end)

local function mate(core, role)
    return { guid = core.character, name = "Mate", class = "PRIEST", level = 20, role = role }
end

local function rounds(world, cores, count)
    for _ = 1, count or 12 do
        for _, core in ipairs(cores) do
            core.outside.members = nil
            core.outside:tick(core.platform:serverTime())
        end
        world:step(1)
    end
end

-- The client takes the roles an addon sets, or refuses them.
local function roles(core, source, refuses)
    local api, set = core.platform.api, {}
    local read, mine = api.UnitGroupRolesAssigned, "DAMAGER"
    api.UnitGroupRolesAssigned = function(unit)
        return unit == "player" and mine or read(unit)
    end
    api.UnitSetRole = function(unit, role)
        set[#set + 1] = unit .. "=" .. role
        if refuses then
            return false
        elseif unit == "player" then
            mine = role
        else
            source.party[tonumber(unit:sub(6))].role = role
        end
        return true
    end
    return set, function(role)
        mine = role
    end
end

local function free(core, key)
    local left, count = core.outside:free(key)
    return ("%d%d%d %d"):format(left.T, left.H, left.D, count)
end

test("who is in the party holds a place for everybody, with or without an answer", function()
    local world = World.new()
    local a, aParty = player(world, "Author", 1)
    local b, bParty = player(world, "Bea", 6)
    local c = player(world, "Carla", 6)
    local d = player(world, "Dino", 6)
    world:step(6)
    local key = start(a, 2)
    world:step(6)
    equal(b.groups:setInterest(key, true, 1), "signalInterestAdded")
    world:step(6)
    equal(free(c, key), "003 3")
    -- The picture of the owner: a tank who leads, the author, a stranger and a
    -- member of the guild who never answered.
    local stranger = outsider(1, "Weeda Lock", "DAMAGER")
    aParty.party = { mate(b, "TANK"), stranger, mate(d, "DAMAGER") }
    bParty.party = { mate(a, "HEALER"), stranger, mate(d, "DAMAGER") }
    b.outside.members = nil
    equal(free(b, key), "001 1")
    rounds(world, { a, b })
    for _, core in ipairs({ a, b, c }) do
        equal(free(core, key), "001 1")
        equal(#core.groups:people(key), 4)
    end
    -- The member who only came along sees their own name in the group.
    equal(#d.groups:people(key), 4)
    local found
    for _, person in ipairs(d.groups:people(key)) do
        found = found or person.own
    end
    equal(found, true)
    -- Who logs in later learns it too.
    a.groups:recover(c.character, world.now + 60, a.platform:serverTime())
    -- They leave.
    aParty.party, bParty.party = {}, {}
    rounds(world, { a, b })
    equal(free(c, key), "003 3")
end)

test("a party packet is taken only from the author and only when whole", function()
    local world = World.new()
    local a, b = player(world, "Author", 1), player(world, "Bea", 6)
    local c = player(world, "Carla", 6)
    world:step(6)
    local key = start(a)
    world:step(6)
    local owner, id = key:match("^(.*):(.*)$")
    local packet = Codec.party(owner, id, 3, Codec.partyList({ [c.character] = 4 }))
    b.groups:receive(packet, "GUILD", c.character, world.now)
    equal(b.groups:parties()[key], nil)
    b.groups:receive(packet, "GUILD", a.character, world.now)
    equal(b.groups:parties()[key].members[c.character], 4)
    equal(b.groups:acceptParty(key, 3, {}, a.character), false)
    local head = "P|" .. owner .. "|" .. id .. "|4|"
    for _, bad in ipairs({
        head .. c.character .. "=8",
        head .. c.character .. "=0",
        head .. owner .. "=1",
        head .. c.character .. "=1," .. c.character .. "=1",
        head .. c.character .. "=1,",
        head .. "Weeda=1",
        "P|" .. owner .. "|" .. id .. "|0|",
    }) do
        equal(Codec.decodeParty(bad), nil)
    end
    equal(Codec.decodeParty(head), key)
end)

test("who is in the party is seated before who would like to join", function()
    local here = { roles = 7, present = true, name = "here" }
    local other = { roles = 1, present = true, name = "second tank" }
    local seats, others, left = Signal.seat({
        { roles = 1, name = "wants" },
        { roles = 1, present = true, name = "tank" },
        other,
        here,
    })
    equal(seats.T[1].name, "tank")
    equal(others[1].name, "wants")
    equal(left.T + left.H + left.D, 2)
end)

test("the role of the search becomes the role in the party", function()
    local world = World.new()
    local a, aParty = player(world, "Author", 1)
    local b, bParty = player(world, "Bea", 6)
    world:step(6)
    local key = start(a, 2)
    world:step(6)
    b.groups:setInterest(key, true, 1)
    world:step(6)
    aParty.party = { mate(b, "TANK") }
    bParty.party = { mate(a, "DAMAGER") }
    local set, byHand = roles(a, aParty)
    a.platform.inCombat = function()
        return true
    end
    rounds(world, { a }, 3)
    equal(#set, 0)
    a.platform.inCombat = function()
        return false
    end
    rounds(world, { a }, 3)
    equal(table.concat(set, ","), "player=HEALER")
    -- What the player changes by hand stays.
    byHand("DAMAGER")
    rounds(world, { a }, 10)
    equal(#set, 1)
    -- Until they choose again in the addon.
    a.groups:chooseRoles(2)
    rounds(world, { a }, 2)
    equal(#set, 2)
    -- Who leads waits for the other client, then sets the role once.
    local led = roles(b, bParty)
    rounds(world, { b }, 3)
    equal(table.concat(led, ","), "player=TANK")
    rounds(world, { b }, 10)
    equal(table.concat(led, ","), "player=TANK,party1=HEALER")
    bParty.party[1].role = "DAMAGER"
    rounds(world, { b }, 10)
    equal(#led, 2)
end)

test("a role the client refuses is asked again only by a choice", function()
    local world = World.new()
    local a, source = player(world, "Author", 1, { party = { outsider(1, "Kaelis Thorne", "DAMAGER") } })
    world:step(6)
    start(a, 2)
    local set = roles(a, source, true)
    rounds(world, { a }, 15)
    equal(table.concat(set, ","), "player=HEALER")
    a.groups:chooseRoles(2)
    rounds(world, { a }, 15)
    equal(#set, 2)
end)

test("who takes the last place gets the role too, whoever sees the party first", function()
    local world = World.new()
    local cores, sources = {}, {}
    for index, name in ipairs({ "Author", "Bea", "Carla", "Dino", "Elio" }) do
        cores[index], sources[index] = player(world, name, index == 1 and 1 or 6)
    end
    world:step(6)
    local key = start(cores[1], 2)
    world:step(6)
    for index, role in ipairs({ false, 1, 4, 4, 4 }) do
        if role then
            cores[index].groups:setInterest(key, true, role)
        end
    end
    world:step(6)
    local function party(count)
        for index = 1, count do
            sources[index].party = {}
            for other = 1, count do
                if other ~= index then
                    table.insert(sources[index].party, mate(cores[other], "DAMAGER"))
                end
            end
        end
    end
    party(4)
    rounds(world, cores, 3)
    local set = roles(cores[5], sources[5])
    cores[5].platform.api.UnitGroupRolesAssigned = function()
        return "NONE"
    end
    party(5)
    rounds(world, { cores[1] }, 2)
    rounds(world, { cores[5] }, 2)
    equal(table.concat(set, ","), "player=DAMAGER")
    rounds(world, cores, 14)
    equal(cores[5].groups:get(key), nil)
end)

test("a role changed by hand outlives a loading screen and another leader", function()
    local world = World.new()
    local a, aParty = player(world, "Author", 1)
    local b, bParty = player(world, "Bea", 6)
    world:step(6)
    local key = start(a, 2)
    world:step(6)
    b.groups:setInterest(key, true, 1)
    world:step(6)
    aParty.party, bParty.party = { mate(b, "TANK") }, { mate(a, "HEALER") }
    local set, byHand = roles(a, aParty)
    rounds(world, { a }, 3)
    equal(table.concat(set, ","), "player=HEALER")
    byHand("DAMAGER")
    a.outside:reset()
    rounds(world, { a }, 10)
    equal(#set, 1)
    -- Bea sees the role of the author, then leads when it has changed.
    local leads = false
    b.platform.api.UnitIsGroupLeader = function()
        return leads
    end
    local led = roles(b, bParty)
    rounds(world, { b }, 3)
    bParty.party[1].role, leads = "DAMAGER", true
    rounds(world, { b }, 12)
    equal(table.concat(led, ","), "player=TANK")
end)

test("where the client hides the choice of a role the addon asks nothing", function()
    local world = World.new()
    local a, source = player(world, "Author", 1, { party = { outsider(1, "Kaelis Thorne", "DAMAGER") } })
    world:step(6)
    start(a, 2)
    local set = roles(a, source)
    a.platform.api.CanShowSetRoleButton = function()
        return false
    end
    rounds(world, { a }, 5)
    equal(#set, 0)
    a.platform.api.CanShowSetRoleButton = nil
    rounds(world, { a }, 2)
    equal(#set, 1)
end)
