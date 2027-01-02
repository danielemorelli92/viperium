local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local texts, Race = L.rehearsalTexts, addon.CompetitionModel
local add, clock, me, identifier, guestName =
    Cases.add, Cases.clock, Cases.me, Cases.identifier, Cases.guestName
local dungeons, dungeonSignal, battlegroundSignal =
    Cases.dungeons, Cases.dungeonSignal, Cases.battlegroundSignal
local announce, calendarEvent, profiles = Cases.announce, Cases.calendarEvent, Cases.profiles
local race, enrol, points = Cases.race, Cases.enrol, Cases.points

-- Rehearsals of the guild: links, recipes and orders, the pages of a guild with
-- much and with nothing to show, and the one of the officers.

-- The window with an invented invite: nothing can be saved from here.
add("notices", "guildLink", function(stage)
    local ui = stage.ui
    ui.linkWindow = ui.linkWindow or addon.LinkWindow.new(UIParent)
    ui.linkWindow:open("D", addon.GuildLinks.url("D", "esempio"))
end)

-- The line to a player, as with the gamepad interface: nothing leaves from here.
add("notices", "whisperLine", function(stage)
    addon.WhisperWindow.open(stage.core.platform, guestName(stage, 1))
end)

-- The answer to a whisper, with the sentences ready to be sent.
add("notices", "whisperAnswer", function(stage)
    local about = { kind = "reply", text = texts.whisper }
    addon.WhisperWindow.open(stage.core.platform, guestName(stage, 2), nil, about)
end)

-- The buttons of the joystick, as the first time.
add("notices", "gamepadLesson", function(stage)
    addon.GamepadLesson.open(stage.core.platform, UIParent)
end)

add("notices", "recipeWanted", function(stage)
    local subject = L.recipeWantedBy:format(guestName(stage, 1), texts.recipe)
    stage.core:notify("noticeRecipeWanted", false, subject, "prova", "recipeExchange")
end)

add("notices", "craftReady", function(stage)
    local subject = L.craftWaits.again:format("Arcanite Bar")
    stage.core:notify("noticeCraftReady", false, subject, "prova", "crafting")
end)

add("notices", "specializationNew", function(stage)
    local subject = L.professionNames[165]
    stage.core:notify("noticeSpecialization", false, subject, "prova", "rewardRecipeMaterials", "165")
end)

add("notices", "order", function(stage)
    stage.core:notify("noticeOrder", false, nil, "prova", "crafting")
end)

local function manyRaces(stage)
    local at = clock(stage)
    local record, key = race(stage, 1, {
        title = texts.fullRace,
        start = at - 1800,
    })
    for index = 1, Race.maximumPlayers - 1 do
        enrol(record, stage.guests[index])
        points(stage, record, stage.guests[index], 40 + (index * 37) % 700)
    end
    enrol(record, me(stage))
    points(stage, record, me(stage), 512)
    for index = 2, 14 do
        race(stage, index, {
            title = texts.raceNumber:format(index),
            start = at + index * 5400,
            kind = index % 2 == 0 and Race.battleground or 5,
            zone = index % 2 == 0 and Race.anyBattleground or 1454,
            rules = { { id = 1, points = 10 } },
        })
    end
    return key
end

local function tournament(stage)
    local at, day = clock(stage), 86400
    local owner = stage.guests[1]
    local header = {
        owner = owner,
        id = identifier(1),
        revision = 1,
        first = at - 30 * day,
        finish = at + 30 * day,
        title = texts.tournament,
        stages = {},
        prizes = { 500, 250, 100 },
        placement = true,
    }
    local record = { header = header, stages = {} }
    for index = 1, 12 do
        local scores = {}
        for guest = 1, 40 do
            if (guest + index) % 3 > 0 then
                scores[stage.guests[guest]] = (guest * 31 + index * 17) % 240 + 1
            end
        end
        scores[me(stage)] = 150 + index * 5
        local id = identifier(index)
        header.stages[id] = 1
        record.stages[id] = {
            owner = owner,
            id = id,
            tournament = header.id,
            revision = 1,
            start = header.first + index * 2 * day,
            title = texts.stage:format(index),
            confirmed = true,
            scores = scores,
            double = index == 12 or nil,
        }
    end
    stage.core.competitions.tournaments:data(true)[owner .. ":" .. header.id] = record
end

local sampleNotices = {
    { "noticeOrder" },
    { "noticeRecipeFound", texts.recipe },
    { "noticeCompetitionResult", texts.race },
    { "noticeScaglieWon", texts.race, 100 },
    { "noticeRecipeAvailable", texts.recipe },
    { "noticeOrderShipped" },
}

add("scenes", "fullGuild", function(stage)
    local core, at = stage.core, clock(stage)
    local key = manyRaces(stage)
    tournament(stage)
    local rows = dungeons(stage)
    for index = 1, 24 do
        if index % 4 == 0 then
            battlegroundSignal(stage, index)
        else
            local fields = { roles = 2 ^ (index % 3) }
            local dungeon = dungeonSignal(stage, index, rows[index % #rows + 1], fields)
            for guest = 30, 29 + index % 5 do
                core.groups:acceptInterest(dungeon, 1, true, stage.guests[guest])
            end
        end
        calendarEvent(stage, index, at + index * 14400, { title = texts.eventNumber:format(index) })
        announce(stage, index, texts.announcementLong:format(index), index * 600)
    end
    for index = 1, 60 do
        local sample = sampleNotices[index % #sampleNotices + 1]
        core:notify(sample[1], true, sample[2], "prova" .. index, nil, nil, nil, sample[3])
    end
    for index, entry in ipairs(core.settings.notices[me(stage)] or {}) do
        entry.at, entry.read = at - (90 - index) * 2700, index < 40 or nil
    end
    -- Only the pages matter here, not the notices of what was just added.
    stage.quiet = true
    stage.ui.pendingNotices = nil
    stage.ui:hideNotices()
    core.settings.raceHud = false
    stage:openPage("competitions", key)
end, 63)

add("scenes", "emptyGuild", function(stage)
    stage:openPage("competitions")
end)

-- What the guild reached, in Panoramica: two to congratulate, in a guild that has
-- something else to show. Nothing is written in the chat from here.
add("scenes", "milestones", function(stage)
    local core, at = stage.core, clock(stage)
    local rows = {}
    for index, kind in ipairs({ "level", "craft" }) do
        local guid = stage.guests[index]
        rows[index] = {
            kind = kind,
            guid = guid,
            name = guestName(stage, index),
            subject = kind == "craft" and 171 or nil,
            at = at - index * 7200,
        }
    end
    core.guild.diary = { milestones = rows }
    stage:openPage("overview")
end, 4)

-- Who came and who left, for the page of the officers.
local function movement(stage, at)
    local function row(index, from, to)
        return {
            guid = stage.guests[index] or "Player-1-" .. index,
            name = guestName(stage, index),
            class = ({ 1, 3, 5, 7, 8, 9 })[index % 6 + 1],
            level = 20 + index * 3,
            from = at - from * 86400,
            to = at - to * 86400,
        }
    end
    local gone = row(3, 4, 2)
    gone.guid, gone.name, gone.came =
        "Player-1-0000BEEF", texts.goneMember, { at - 20 * 86400, at - 19 * 86400 }
    return {
        since = at - 60 * 86400,
        members = {},
        came = { row(1, 1, 1), row(2, 5, 3), row(4, 40, 40), row(5, 45, 44), row(6, 50, 50) },
        left = { gone },
    }
end

-- What an invented member shares of its equipment: at the last level the first
-- places of the list of its class, one of them empty and one from the bank.
local function boardGear(index, member)
    local Data, PreRaid = addon.PreRaidData, addon.PreRaid
    if (member.level or 0) < Data.level then
        return {
            state = "under",
            empty = index % 3,
            old = index * 5 % 7,
            taken = member.level and member.level >= addon.GearShare.near and index % 5 or nil,
        }
    elseif index % 6 == 0 then
        return { state = "pvp" }
    end
    local builds = Data.roles[member.classID] or {}
    local build = builds.physical or builds.caster or builds.HEALER or "warriorFury"
    local helds, gaps = { "worn", "bank", "bags" }, {}
    for place = 1, index % 7 do
        local slot = Data.slots[(index + place * 3) % #Data.slots + 1]
        local id = PreRaid.piece(build, slot)
        if id then
            gaps[#gaps + 1] = {
                slot = slot,
                id = id,
                own = place ~= 2 and PreRaid.piece("warriorProtection", slot) or nil,
                held = helds[place % 3 + 1],
                percent = 9 - place,
            }
        end
    end
    return { state = "full", percent = 100 - #gaps * 6, build = build, gaps = gaps }
end

add("scenes", "guildBoard", function(stage)
    local core, at = stage.core, clock(stage)
    local keys = { "sunkenTemple", "maraudon", "blackrockDepths", "onyxiasLair" }
    local crafts = { 171, 164, 165, 197, 202 }
    profiles(stage, function(index, member)
        local runs = { since = at - 40 * 86400 }
        for run = 1, index % 4 do
            -- Even members were there with the one before them.
            local group = math.floor(index / 2)
            runs[run] = {
                key = keys[(group + run) % #keys + 1],
                at = at - run * 86400 - group * 700,
                mates = index % 5 == 0 and 1 or 2,
            }
        end
        member.lastOnline = member.presence == "memberStatusOffline" and { unit = "days", value = index }
            or nil
        return {
            combat = {
                observedAt = at - index * 7200,
                role = ({ "DAMAGER", "HEALER", "DAMAGER", "TANK" })[index % 4 + 1],
                runs = runs,
                gear = boardGear(index, member),
            },
            equipment = {},
            professions = {
                observedAt = at,
                values = {
                    {
                        slot = 1,
                        id = crafts[index % #crafts + 1],
                        name = L.professionNames[crafts[index % #crafts + 1]],
                        rank = math.min(300, 220 + index * 9),
                        maximum = 300,
                        observedAt = at,
                    },
                },
            },
        }
    end)
    local shared = {}
    for index = 1, 9 do
        shared[index] = {
            owner = stage.guests[index],
            status = index % 3 == 0 and "open" or "completed",
            quantity = 1,
            sent = 0,
            received = 0,
            method = 1,
            created = at - index * 86400,
            changed = at - index * 43200,
            expires = at + 5 * 86400,
        }
    end
    stage:setOrders(shared)
    core.guild.diary = movement(stage, at)
    function core.policy.displayModerates()
        return true
    end
    stage:openPage("guildBoard")
end, 24)
