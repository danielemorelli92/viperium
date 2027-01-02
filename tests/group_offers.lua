-- The searches that wait for an answer: whom they suit, what was answered, the same
-- search started again, the silence, and what the quick panel offers.
local addon, World, equal, test = ...
local groups = assert(loadfile("tests/groups_world.lua"))(addon, equal)
local player, publish, noticeCount = groups.player, groups.publish, groups.noticeCount

local function now(core)
    return core.platform:serverTime()
end

-- The keys of what waits, in order.
local function keys(list)
    local found = {}
    for index, offer in ipairs(list) do
        found[index] = offer.key
    end
    return table.concat(found, " ")
end

local dungeon = { kind = "dungeon", activity = 81, xp = true, roles = 1 }

-- An author and a mage who reads their searches.
local function pair()
    local world = World.new()
    local a = player(world, "Author", 1, 20)
    local b, fixture = player(world, "Reader", 6, 22)
    world:step(5)
    b.roster.members[b.character].classID = 8
    return world, a, b, fixture
end

test("a search waits until it is answered, closed or joined", function()
    local world, a, b = pair()
    local key = publish(a, dungeon)
    world:step(18)
    equal(keys(b.groups:offers(now(b))), key)
    equal(keys(b.groups:calls(now(b))), key)
    equal(b.groups:unseen(now(b)), true)
    equal(#a.groups:offers(now(a)), 0)
    b.groups:seeOffers(now(b))
    equal(b.groups:unseen(now(b)), false)
    equal(#b.groups:offers(now(b)), 1)
    -- A reload keeps what waits and what was looked at.
    b.groups.offerCache = nil
    equal(b.settings.groupOffers[b.character][key].seen, true)
    b.groups:answerOffer(key, "later")
    equal(#b.groups:offers(now(b)), 0)
    for _, entry in ipairs(addon.Notifications.list(b.settings, b.character, now(b))) do
        equal(entry.read, true)
    end
    local second = publish(a, { kind = "pvp", activity = addon.SignalModel.pvp.battleground })
    world:step(18)
    equal(keys(b.groups:offers(now(b))), second)
    equal(b.groups:join(second), "signalInterestAdded")
    equal(#b.groups:offers(now(b)), 0)
    -- Who gives up is not asked again.
    equal(b.groups:setInterest(second, false), "signalInterestRemoved")
    equal(#b.groups:offers(now(b)), 0)
    a.groups:withdraw(key)
    a.groups:withdraw(second)
    world:step(6)
    equal(#b.groups:offers(now(b)), 0)
end)

test("a search calls only who finds a place in it, and when the place is there", function()
    local world, a, b = pair()
    local c = player(world, "Warrior", 7, 22)
    world:step(5)
    c.roster.members[c.character].classID = 1
    local key = publish(a, dungeon)
    local row = a.groups:get(key)
    -- Three damage dealers already: a mage has no place, a warrior neither, because
    -- the author tanks.
    local people = a.groups.people
    local taken = 3
    local function crowd(self, asked)
        local list = people(self, asked)
        for index = 1, taken do
            list[#list + 1] = { guid = "x" .. index, name = "x" .. index, roles = 4 }
        end
        return list
    end
    b.groups.people, c.groups.people = crowd, crowd
    world:step(18)
    equal(b.groups:hasPlace(key, row), false)
    equal(#b.groups:offers(now(b)), 0)
    equal(noticeCount(b, "noticeSignalDungeon"), 0)
    equal(noticeCount(c, "noticeSignalDungeon"), 0)
    taken = 2
    world:step(35)
    equal(noticeCount(b, "noticeSignalDungeon"), 1)
    equal(keys(b.groups:offers(now(b))), key)
    -- Full again: it does not ask, and comes back with the place.
    taken = 3
    world:step(1)
    equal(#b.groups:offers(now(b)), 0)
    taken = 2
    world:step(1)
    equal(#b.groups:offers(now(b)), 1)
    -- Who only heals, as they said, is not called for a place of another role.
    c.groups:chooseRoles(2)
    equal(c.groups:fittingRoles(key), 2)
    c.groups:chooseRoles(1)
    equal(c.groups:fittingRoles(key), 0)
end)

test("who left the game without closing a search neither asks nor holds its dungeon", function()
    local world, a, b = pair()
    local function presence(value)
        b.roster.members[a.character].presence = value
        b.groups.offerCache = nil
    end
    local key = publish(a, dungeon)
    world:step(18)
    equal(keys(b.groups:offers(now(b))), key)
    equal(b.groups:openFor(81, now(b)).key, key)
    presence("memberStatusOffline")
    equal(#b.groups:offers(now(b)), 0)
    equal(b.groups:openFor(81, now(b)), nil)
    presence("memberStatusOnline")
    equal(keys(b.groups:offers(now(b))), key)
    a.groups:withdraw(key)
    world:step(6)
    -- One planned for later waits for its author.
    local planned =
        publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 1, start = now(a) + 7200 })
    world:step(18)
    presence("memberStatusOffline")
    equal(keys(b.groups:offers(now(b))), planned)
end)

test("the answer carries the role that is missing when the build is another", function()
    local world, a, b = pair()
    b.roster.members[b.character].classID = 1
    b.groups.guessedRoles, b.groups.guessedAt = 4, math.huge
    local key = publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 2 })
    world:step(18)
    local people = b.groups.people
    b.groups.people = function(self, asked)
        local list = people(self, asked)
        for index = 1, 3 do
            list[#list + 1] = { guid = "x" .. index, name = "x" .. index, roles = 4 }
        end
        return list
    end
    equal(b.groups:fittingRoles(key), 1)
    equal(b.groups:join(key), "signalInterestAdded")
    b.groups.people = nil
    equal(b.groups:people(key)[2].roles, 1)
    -- With a place for the role they play, that one and nothing else.
    b.groups:setInterest(key, false)
    b.groups:join(key)
    equal(b.groups:people(key)[2].roles, 4)
end)

test("the same search started again within half an hour is no news", function()
    local world, a, b = pair()
    local function again()
        local key = publish(a, dungeon)
        world:step(18)
        return key
    end
    local first = again()
    equal(noticeCount(b, "noticeSignalDungeon"), 1)
    local offer = b.groups:offers(now(b))[1]
    offer.record.heard = true
    a.groups:withdraw(first)
    world:step(6)
    -- Not answered yet: it waits as before, without a new sound.
    local second = again()
    equal(keys(b.groups:offers(now(b))), second)
    equal(b.groups:offers(now(b))[1].record.heard, true)
    b.groups:answerOffer(second, "later")
    a.groups:withdraw(second)
    world:step(6)
    local third = again()
    equal(#b.groups:offers(now(b)), 0)
    a.groups:withdraw(third)
    world:step(6)
    -- Half an hour after the first one it is a search as any other.
    for _, record in pairs(b.settings.groupOffers[b.character]) do
        record.at = record.at - 1800
    end
    local fourth = again()
    equal(keys(b.groups:offers(now(b))), fourth)
    equal(b.groups:offers(now(b))[1].record.heard, nil)
    -- Who wanted to join the one before hears of the new one at once.
    equal(b.groups:join(fourth), "signalInterestAdded")
    a.groups:withdraw(fourth)
    world:step(6)
    local fifth = again()
    equal(keys(b.groups:calls(now(b))), fifth)
end)

test("the silence lasts until six in the morning and leaves the number", function()
    local world, a, b = pair()
    local key = publish(a, dungeon)
    world:step(18)
    local at = now(b)
    b.groups:mute(at)
    equal(b.groups:muted(at), true)
    equal(#b.groups:calls(at), 0)
    equal(b.groups:unseen(at), false)
    equal(keys(b.groups:offers(at)), key)
    b.groups:unmute()
    equal(#b.groups:calls(at), 1)
    local Date = addon.CalendarDate
    for _, case in ipairs({
        { "01/01/2027 23:30", "02/01/2027 06:00" },
        { "02/01/2027 05:59", "02/01/2027 06:00" },
        { "02/01/2027 06:00", "03/01/2027 06:00" },
        { "27/03/2027 22:00", "28/03/2027 06:00" }, -- the night of the summer time
        { "30/10/2027 22:00", "31/10/2027 06:00" }, -- and the one of the winter time
    }) do
        b.groups:mute(Date.parseRome(case[1]))
        equal(Date.format(Date.toRome(b.settings.groupMute[b.character])), case[2])
    end
    b.settings.groupMute[b.character] = at + 40 * Date.day
    equal(b.groups:muted(at), false)
end)

test("the option of the notices decides between the card, the number and nothing", function()
    local world, a, b = pair()
    publish(a, dungeon)
    world:step(18)
    local prefs = addon.Notifications.preferences(b.settings, true)
    prefs.groups = "center"
    b.groups.offerCache = nil
    equal(#b.groups:offers(now(b)), 1)
    equal(#b.groups:calls(now(b)), 0)
    prefs.groups = "off"
    b.groups.offerCache = nil
    equal(#b.groups:offers(now(b)), 0)
end)

test("nothing appears during a fight, in a dungeon or in a group, nor right after", function()
    local _, _, b = pair()
    local api, state = b.platform.api, {}
    api.InCombatLockdown = function()
        return state.combat == true
    end
    api.IsInInstance = function()
        return state.instance == true, state.instance and "party" or "none"
    end
    api.IsInGroup = function()
        return state.group == true
    end
    equal(b.groups:calm(100), true)
    for index, name in ipairs({ "combat", "instance", "group" }) do
        local at = 100 + index * 10
        state[name] = true
        local busy, away = b.groups:occupied()
        equal(busy, true)
        equal(away, name ~= "combat")
        equal(b.groups:calm(at), false)
        state[name] = nil
        equal(b.groups:calm(at + 1), false)
        equal(b.groups:calm(at + 4), true)
    end
end)

test("broken saved searches are dropped and none is kept after its end", function()
    local world, a, b = pair()
    b.settings.groupOffers = { [b.character] = { x = 3, y = {}, z = { ends = "later" } } }
    local key = publish(a, dungeon)
    world:step(18)
    equal(keys(b.groups:offers(now(b))), key)
    equal(addon.count(b.settings.groupOffers[b.character]), 1)
    b.settings.groupOffers[b.character][key].ends = now(b)
    b.groups.offerCache = nil
    equal(#b.groups:offers(now(b)), 0)
    equal(addon.count(b.settings.groupOffers[b.character]), 0)
end)

test("the quick panel offers what waits, the last dungeon and those of the level", function()
    local world, a, b = pair()
    local activities = {
        [81] = { "Spedizione", 12, 15, 25 },
        [82] = { "Bastioni", 18, 20, 26 },
        [83] = { "Cripta", 30, 35, 45 },
        [84] = { "Torre", 14, 18, 24 },
    }
    b.platform.api.C_LFGList = {
        GetAvailableActivityGroups = function()
            return {}
        end,
        GetAvailableActivities = function()
            return { 81, 82, 83, 84 }
        end,
        GetActivityInfoTable = function(id)
            local row = activities[id]
            return row
                and {
                    categoryID = 2,
                    fullName = row[1],
                    minLevel = row[2],
                    minLevelSuggestion = row[3],
                    maxLevelSuggestion = row[4],
                }
        end,
    }
    local function ids(everything)
        local found = {}
        for index, rows in ipairs({ b.groups:quickRows(now(b), everything) }) do
            local part = {}
            for at, row in ipairs(rows) do
                part[at] = row.id:gsub("dungeon/", "") .. (row.key and " open" or "")
            end
            found[index] = table.concat(part, ", ")
        end
        return table.concat(found, " | ")
    end
    -- Level 22: the middle of Bastioni and Torre is as close, Cripta is too high.
    equal(ids(), " | 82, 84, 81")
    local draft = b.groups:dungeonInput(addon.SignalReader.activity(b.platform, 82), now(b))
    equal(draft.xp, true)
    equal(draft.loot, false)
    local status, own = b.groups:publish(draft)
    equal(status, "signalPublished")
    equal(select(2, b.groups:quickRows(now(b)))[1].own, true)
    b.groups:withdraw(own)
    equal(ids(), " | 82, 84, 81")
    -- Every dungeon, also those of other levels.
    equal(ids(true), " | 82, 84, 81, 83")
    -- A search of another stands apart, and its row joins it.
    local key = publish(a, dungeon)
    world:step(18)
    equal(ids(), "81 open | 82, 84")
    equal(b.groups:quickRows(now(b))[1].key, key)
    -- Refused, it does not call any more; its dungeon still says that it is open.
    b.groups:answerOffer(key, "later")
    equal(ids(), " | 82, 84, 81 open")
    -- A planned one is no reason not to search now.
    a.groups:withdraw(key)
    world:step(6)
    publish(a, { kind = "dungeon", activity = 81, xp = true, roles = 1, start = now(a) + 7200 })
    world:step(18)
    equal(b.groups:openFor(81, now(b)), nil)
end)
