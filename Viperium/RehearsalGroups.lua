local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local texts = L.rehearsalTexts
local add, clock, me, guestName, noNeeds = Cases.add, Cases.clock, Cases.me, Cases.guestName, Cases.noNeeds
local signal, dungeons, dungeonSignal, battlegroundSignal =
    Cases.signal, Cases.dungeons, Cases.dungeonSignal, Cases.battlegroundSignal

-- Rehearsals of the groups: the notices of a search and of a call for help, the
-- companions looked for outside the guild and the page Compagni.

add("notices", "dungeon", function(stage)
    stage.needs = noNeeds()
    dungeonSignal(stage, 1, dungeons(stage)[1])
end)

add("notices", "dungeonNeeded", function(stage)
    local rows, at = dungeons(stage), clock(stage)
    local needs = stage.core.groups.needs
    local chosen
    for _, dungeon in ipairs(rows) do
        chosen = chosen or needs:dungeon(dungeon, at).strong and dungeon
    end
    stage.message = chosen and L.rehearsalRealNeeds or L.rehearsalSampleNeeds
    if not chosen then
        chosen = rows[1]
        local sample = noNeeds()
        sample.strong, sample.any = true, true
        sample.quests[1] = { id = 1, name = texts.quest }
        local key = addon.GroupNeeds.dungeonKey(stage.core, chosen)
        local drops = addon.DungeonCatalogue.drops(key) or {}
        for index = 1, math.min(3, #drops) do
            sample.items[index] = { id = drops[index] }
        end
        stage.needs = sample
    end
    dungeonSignal(stage, 1, chosen)
end)

add("notices", "questHelp", function(stage)
    local context = stage.core.groups:questContext(clock(stage))
    local id = context.ids[1]
    if not id then
        stage.message = L.rehearsalNoQuest
        return
    end
    local level = stage.core.groups:level() or 60
    signal(stage, 1, {
        kind = "help",
        quests = { id },
        questNames = { context.names[id] },
        minimum = level,
        low = level,
        high = 100,
    })
end)

add("notices", "battleground", function(stage)
    battlegroundSignal(stage, 1)
end)

-- Two searches that start during a fight: nothing before its end, then one at a
-- time.
add("notices", "groupBusy", function(stage)
    stage.needs = noNeeds()
    stage.combat = true
    stage:after(1, function()
        dungeonSignal(stage, 1, dungeons(stage)[1])
        battlegroundSignal(stage, 2)
    end)
    stage:after(7, function()
        stage.combat = nil
    end)
end)

add("notices", "groupQuick", function(stage)
    stage.needs = noNeeds()
    dungeonSignal(stage, 1, dungeons(stage)[1])
    stage:after(0.5, function()
        stage.ui.groupQuick:open()
    end)
end)

add("notices", "groupSearch", function(stage)
    stage.needs = noNeeds()
    -- The last one is already in the player's group.
    stage.grouped = stage.guests[3]
    local key
    -- The window sounds only for a search that starts now.
    stage:after(1, function()
        key = dungeonSignal(stage, 1, dungeons(stage)[1], { owner = me(stage), roles = 4 })
    end)
    for index, roles in ipairs({ 1, 2, 4 }) do
        stage:after(3 + (index - 1) * 7, function()
            local guest = stage.guests[index]
            stage.core.roster.members[guest].level = stage.core.groups:level()
            stage.core.groups:acceptInterest(key, 1, true, guest)
            stage.core.groups:acceptInterestRoles(key, 1, roles, guest)
        end)
    end
end)

-- Who the invented group finder lists around a level, for one dungeon.
local function outsiders(stage, dungeon)
    local notes = texts.outsideNotes
    local level = stage.core.groups:level() or 60
    local zone
    for _, name in pairs(stage.core.outside:nearNames({ activity = dungeon.id, activityName = dungeon.name })) do
        zone = name ~= dungeon.name and name or zone or name
    end
    local function alone(name, class, role, shift, area, note, style)
        return {
            name = name,
            class = class,
            level = math.max(dungeon.low, math.min(60, level - shift)),
            area = area,
            roles = { [role] = true },
            comment = note,
            style = style,
        }
    end
    local function group(name, area, note, counts, members)
        members[1].name, members[1].area = name, area
        for index, person in ipairs(members) do
            person.name, person.level = person.name or ("Prova " .. index), level
        end
        return {
            name = name,
            class = members[1].class,
            level = level,
            area = area,
            comment = note,
            members = members,
            counts = counts,
        }
    end
    return {
        alone("Kaelis Thorne", "MAGE", "dps", 0, zone, notes[1], 2),
        alone("Rokhan Vale", "HUNTER", "dps", 1, "Orgrimmar", notes[2], 3),
        alone("Mirel Ashdown", "WARLOCK", "dps", 0, "Undercity"),
        alone("Tarn Mossmane", "DRUID", "healer", 2, "Thunder Bluff", nil, 1),
        alone("Oren Dusk", "PRIEST", "healer", 0, "Orgrimmar", notes[3]),
        group("Harlan Reed", zone, notes[4], { TANK = 0, HEALER = 1, DAMAGER = 3 }, {
            { class = "PALADIN", role = "HEALER" },
            { class = "MAGE", role = "DAMAGER" },
            { class = "ROGUE", role = "DAMAGER" },
            { class = "HUNTER", role = "DAMAGER" },
        }),
        group("Sefa Windmere", nil, notes[5], { TANK = 0, HEALER = 1, DAMAGER = 2 }, {
            { class = "DRUID", role = "HEALER" },
            { class = "WARLOCK", role = "DAMAGER" },
            { class = "WARRIOR", role = "DAMAGER" },
        }),
        group("Dorn Ashvale", nil, nil, { TANK = 1, HEALER = 0, DAMAGER = 1 }, {
            { class = "SHAMAN", role = "DAMAGER" },
            { class = "WARRIOR", role = "TANK" },
        }),
    }
end

-- The player's own search, started `age` seconds ago, with two members already
-- in the party.
local function ownSearch(stage, age, roles)
    local dungeon = dungeons(stage)[1]
    local key = dungeonSignal(stage, 1, dungeon, {
        owner = me(stage),
        roles = roles,
        created = clock(stage) - age,
        changed = clock(stage) - age,
    })
    local party = {}
    for index, role in ipairs({ "HEALER", "DAMAGER" }) do
        local guest = stage.guests[index]
        party[index] = { guid = guest, name = guestName(stage, index), role = role }
        stage.core.groups:acceptInterest(key, 1, true, guest)
        stage.core.groups:acceptInterestRoles(key, 1, role == "HEALER" and 2 or 4, guest)
    end
    return key, dungeon, party
end

add("notices", "outsideSearch", function(stage)
    stage.needs = noNeeds()
    local _, _, party = ownSearch(stage, 720, 1)
    stage:invent({ party = party, entry = {} })
    -- Two people from outside take the last places: the search closes itself.
    for index, name in ipairs({ "Kaelis Thorne", "Rokhan Vale" }) do
        stage:after(4 + index * 4, function()
            party[#party + 1] = {
                guid = "Player-9-0000000" .. index,
                name = name,
                class = index == 1 and "MAGE" or "HUNTER",
                level = 60,
                role = "DAMAGER",
            }
        end)
    end
end)

-- The page of the own search, with who the game would list outside the guild.
add("scenes", "outsidePlayers", function(stage)
    stage.needs = noNeeds()
    local key, dungeon, party = ownSearch(stage, 720, 1)
    local third = stage.guests[3]
    stage.core.groups:acceptInterest(key, 1, true, third)
    stage.core.groups:acceptInterestRoles(key, 1, 4, third)
    stage:invent({
        party = party,
        listings = outsiders(stage, dungeon),
        -- Who is written to answers after a moment.
        reply = function(name)
            stage:after(stage.core.platform:time() - stage.startedAt + 2, function()
                stage.finder.answer("CHAT_MSG_WHISPER", texts.outsideReply, name)
            end)
        end,
    })
    stage:openPage("groups", key)
    stage.core.outside:search(key)
    stage.finder.answer("CHAT_MSG_WHISPER", texts.outsideFirst, "Oren Dusk")
end)

-- Who can be helped and who can help, with pieces the client knows.
add("scenes", "helpMates", function(stage)
    stage:openPage("groups")
    local view = stage.window.views.groups
    view:openShellTab("help")
    local help, guests = view.help, stage.guests
    if not help then
        return
    end
    for name, value in pairs({
        advance = function()
            return false
        end,
        done = true,
        recipes = true,
        found = {
            {
                kind = "gear",
                guid = guests[1],
                slot = "WristSlot",
                item = 15077,
                materials = { state = "all" },
            },
            {
                kind = "old",
                guid = guests[2],
                slot = "HandsSlot",
                item = 8347,
                materials = { state = "some", id = 4304, count = 6, others = 2 },
            },
            { kind = "bag", guid = guests[5], worn = 6, item = 4245, materials = { state = "all" } },
            { kind = "enchant", guid = guests[3], slots = { "ChestSlot", "BackSlot" }, count = 2 },
        },
        offers = {
            {
                guid = guests[4],
                item = 8347,
                comparison = { slot = "HandsSlot", delta = 9.9, item = { link = "item:8347:0" } },
            },
        },
    }) do
        stage:replace(help.service, name, value)
    end
    help:refresh()
end)
