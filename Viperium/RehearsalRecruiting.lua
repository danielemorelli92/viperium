local _, addon = ...
local L, Cases = addon.L, addon.RehearsalCases
local add, clock, me = Cases.add, Cases.clock, Cases.me
local texts = L.rehearsalTexts.recruiting
local ORGRIMMAR, BARRENS, UNDERCITY = 1454, 1413, 1458

-- Rehearsals of the recruiting campaign: the invitation, the button on screen,
-- who answers, the end, and its pages.

local function person(at, fields)
    local result = {
        recruiter = false,
        map = 0,
        joined = at - 2400,
        sent = 0,
        replies = { 0, 0, 0, 0, 0 },
        invited = 0,
        entered = 0,
        sends = {},
        -- Nobody invented says that they are still there.
        seen = math.huge,
    }
    for key, value in pairs(fields) do
        result[key] = value
    end
    return result
end

--- Puts the player in a city, with General on, and says whether they can invite.
local function client(stage, recruiter)
    local api = stage.core.platform.api
    local maps, chat = api.C_Map or {}, api.C_ChatInfo
    stage:replace(
        api,
        "C_Map",
        setmetatable({
            GetBestMapForUnit = function()
                return ORGRIMMAR
            end,
            GetMapInfo = function(id)
                local info = stage.core.platform:read(maps.GetMapInfo, id)
                return { mapID = id, name = type(info) == "table" and info.name or nil, mapType = 3 }
            end,
        }, { __index = maps })
    )
    stage:replace(api, "Enum", setmetatable({ UIMapType = { Zone = 3 } }, { __index = api.Enum }))
    stage:replace(api, "IsInInstance", function()
        return false
    end)
    stage:replace(api, "CanGuildInvite", function()
        return recruiter
    end)
    stage:replace(api, "UnitIsAFK", function()
        return false
    end)
    stage:replace(chat, "GetChannelInfoFromIdentifier", function(index)
        local service = stage.core.recruiting
        local name = "General - " .. service:zoneName(stage.behind and BARRENS or ORGRIMMAR)
        return index == "1" and { zoneChannelID = 1, localID = 1, name = name } or nil
    end)
    -- In brackets it is the name of nobody: pasted in the real chat it invites none.
    stage:replace(stage.core.recruiting, "inviteLine", function(service, contact)
        return (addon.Recruiting.inviteLine(service, contact):gsub(" (.+)$", " (%1)"))
    end)
    -- What the player sends appears in the invented General.
    stage:replace(chat, "SendChatMessage", function(text, kind)
        if kind == "CHANNEL" then
            stage.core.recruiting:channelLine(text, nil, me(stage))
        end
        addon.Widgets.printLine(L.rehearsalNothingSent)
    end)
end

local function campaign(stage, guests)
    local at, service = clock(stage), stage.core.recruiting
    service.campaign = {
        start = at - 2412,
        starter = stage.guests[1],
        people = {
            [stage.guests[1]] = person(at, {
                recruiter = true,
                map = ORGRIMMAR,
                sent = 7,
                replies = { 2, 1, 0, 0, 0 },
                invited = 2,
                entered = 1,
                sends = { { map = ORGRIMMAR, version = 1, at = at - 540, wait = 300 } },
            }),
        },
        heard = {},
        maps = { [ORGRIMMAR] = 9, [BARRENS] = 4, [UNDERCITY] = 3 },
    }
    for index = 2, guests or 1 do
        local far = index % 2 == 0
        service.campaign.people[stage.guests[index]] = person(at, {
            recruiter = index == 3,
            map = far and BARRENS or index == 3 and UNDERCITY or 0,
            sent = index,
            replies = { 0, index % 2, 0, 0, 0 },
            sends = index < 5 and {
                {
                    map = far and BARRENS or UNDERCITY,
                    version = 2,
                    at = at - index * 260,
                    wait = 900,
                },
            } or {},
        })
    end
    return service, at
end

local function hold(service, map, at, wait, guid)
    service:table("zones", true)[map] = { at = at, wait = wait, version = 1, guid = guid }
end

local function contact(stage, index, fields)
    local at = clock(stage)
    local entry = {
        name = texts.names[index],
        classID = ({ 1, 8, 5, 3, 7, 11, 4, 8 })[index],
        text = texts.lines[index],
        state = "new",
        from = me(stage),
        version = 1,
        map = ORGRIMMAR,
        at = at,
        wrote = at,
        changed = at,
    }
    for key, value in pairs(fields or {}) do
        entry[key] = value
    end
    stage.core.recruiting:contacts(true)[addon.OutsideModel.nameKey(entry.name)] = entry
    return entry
end

Cases.recruitingClient = client

--- Two the player already talks with, the second come back after a while, and `new` who
--- write for the first time. Used by the previews too.
function Cases.recruitingTalk(stage, new)
    local service, at = stage.core.recruiting, clock(stage)
    for key in pairs(service:contacts()) do
        service:contacts()[key] = nil
    end
    contact(stage, 1, { state = "written", by = me(stage), talk = at - 60, spoke = at })
    if new > 0 then
        contact(stage, 2, { state = "written", by = me(stage), talk = at, again = at })
    end
    for index = 1, new do
        contact(stage, 2 + index)
    end
end

--- The campaign that is on, with all that its pages show. Used by the previews
--- too.
function Cases.recruitingPage(stage)
    local guests = stage.guests
    local service, at = campaign(stage, 6)
    service:join()
    local own = service:own()
    own.sent, own.replies, own.invited, own.entered = 5, { 1, 0, 2, 0, 0 }, 2, 1
    own.joined = at - 2100
    own.sends = { { map = ORGRIMMAR, version = 3, at = at - 90, wait = 300 } }
    hold(service, ORGRIMMAR, at - 90, 300, me(stage))
    hold(service, BARRENS, at - 520, 900, guests[2])
    contact(stage, 1, { at = at - 40, changed = at - 40, wrote = at - 40 })
    contact(
        stage,
        2,
        { state = "open", from = guests[2], map = BARRENS, shared = true, at = at - 100, changed = at - 60 }
    )
    local talking = contact(
        stage,
        3,
        { state = "written", by = me(stage), at = at - 600, changed = at - 400, wrote = at - 600 }
    )
    talking.lines = { { at = at - 600, text = talking.text } }
    for index, text in ipairs(texts.talk) do
        talking.lines[index + 1] =
            { at = at - 500 + index * 40, by = index % 2 == 1 and me(stage) or nil, text = text }
        talking.text = index % 2 == 0 and text or talking.text
    end
    contact(stage, 4, {
        state = "otherGuild",
        by = me(stage),
        toldg = true,
        at = at - 900,
        changed = at - 700,
        wrote = at - 900,
    })
    contact(stage, 5, {
        state = "entered",
        by = guests[1],
        from = guests[1],
        at = at - 1900,
        changed = at - 1500,
        wrote = at - 1900,
    })
    -- Kept for later by another recruiter, left without a word, and a no.
    contact(stage, 6, {
        state = "thinking",
        by = guests[1],
        from = guests[1],
        at = at - 9000,
        changed = at - 7400,
        wrote = at - 9000,
    })
    contact(stage, 7, {
        state = "written",
        by = guests[1],
        from = guests[1],
        map = UNDERCITY,
        at = at - 26000,
        changed = at - 25000,
        wrote = at - 26000,
    })
    contact(stage, 8, {
        state = "refused",
        by = me(stage),
        final = true,
        map = BARRENS,
        at = at - 30000,
        changed = at - 29000,
        wrote = at - 30000,
    })
    local edits = service:table("edits", true)
    edits[1] = { key = "1", at = at - 90000, actor = guests[1], text = texts.edits[1] }
    edits[2] = { key = "2", at = at - 50000, actor = guests[2], text = texts.edits[2] }
    edits[3] = { key = "w", at = at - 7000, actor = guests[1], text = "5.12" }
    service:resetTexts()
    return service
end

--- The campaigns that are over.
function Cases.recruitingPast(stage)
    local at, service, guests = clock(stage), stage.core.recruiting, stage.guests
    local history, day = service:table("history", true), 86400
    for index = 1, 6 do
        local start = at - index * 2 * day - index * 4700
        local row = {
            start = start,
            starter = guests[index % 3 + 1],
            stop = start + 2400 + index * 1300,
            maps = { [ORGRIMMAR] = 5 + index, [BARRENS] = 2 + index % 3 },
            people = {},
            joined = {},
            solo = index % 3 == 0 or nil,
        }
        for guest = 1, row.solo and 0 or 2 + index % 3 do
            row.people[guests[guest]] = {
                recruiter = guest < 3,
                joined = start + guest * 240,
                left = row.stop,
                sent = 3 + (guest * index) % 5,
                replies = { guest % 2, index % 2, 0, 0, 0 },
                invited = guest < 3 and 1 or 0,
                entered = guest < 2 and 1 or 0,
            }
        end
        if row.solo then
            row.people[row.starter] = {
                recruiter = true,
                joined = start,
                left = row.stop,
                sent = 4,
                replies = { 1, 0, 0, 0, 0 },
                invited = 1,
                entered = 0,
            }
        elseif index % 2 == 1 then
            row.joined[guests[7 + index % 4]] = true
        end
        history[start .. ":" .. row.starter] = row
    end
end

--- What each zone and hour gave in the last weeks.
function Cases.recruitingYields(stage)
    local yields, today = stage.core.recruiting:yields(true), (addon.Recruiting.slot(clock(stage)))
    for index = 1, 56 do
        local day, guest = today - index, stage.guests[index % 3 + 1]
        local weekend = addon.Recruiting.weekday(day) > 5
        local band, cells = 5 + index % 3, {}
        local map = ({ ORGRIMMAR, BARRENS, ORGRIMMAR, UNDERCITY })[index % 4 + 1]
        cells[map .. "." .. band] = {
            sent = weekend and 14 or 8,
            replies = (weekend and 3 or 1) + (band == 7 and 1 or 0) + (map == ORGRIMMAR and 1 or 0),
            entered = index % 5 == 0 and 1 or 0,
            levels = index % 5 == 0 and { 12 + index % 33 } or {},
        }
        if index % 19 == 0 then
            cells["1456.4"] = { sent = 6, replies = 1, entered = 0, levels = {} }
        end
        yields[day .. ":" .. guest] = { day = day, author = guest, at = day * 86400, cells = cells }
    end
end

add("notices", "recruitInvite", function(stage)
    client(stage, false)
    campaign(stage, 2)
end)

add("notices", "recruitTurn", function(stage)
    client(stage, true)
    local service, at = campaign(stage, 2)
    service:join()
    -- The wait of the city is almost over; then the turn goes back and forth.
    hold(service, ORGRIMMAR, at - 292, 300, stage.guests[1])
    -- As after a border: General is of the other zone for a while.
    stage:after(34, function()
        stage.behind = true
    end)
    stage:after(42, function()
        stage.behind = nil
    end)
end)

add("notices", "recruitAnswer", function(stage)
    client(stage, true)
    local service = campaign(stage, 3)
    service:join()
    local function only(index, fields)
        for key in pairs(service:contacts()) do
            service:contacts()[key] = nil
        end
        contact(stage, index, fields)
    end
    only(1)
    stage:after(10, function()
        -- Five minutes after a chat opened and left empty.
        only(1, { state = "open" })
    end)
    stage:after(20, function()
        only(2, { state = "open", from = stage.guests[2], map = BARRENS, shared = true })
    end)
    stage:after(30, function()
        only(3, { state = "otherGuild", by = me(stage) })
    end)
    stage:after(40, function()
        -- The player talks with one, another who had left comes back and a third is new.
        Cases.recruitingTalk(stage, 2)
    end)
end)

add("notices", "recruitWelcome", function(stage)
    client(stage, true)
    local service = campaign(stage, 3)
    service:join()
    contact(stage, 5, { state = "entered", by = me(stage), member = stage.guests[2] })
end)

add("notices", "recruitBox", function(stage)
    client(stage, true)
    local service, api = campaign(stage, 3), stage.core.platform.api
    service:join()
    stage:replace(api, "ERR_GUILD_INVITE_S", "%s: invito di prova")
    local answer = contact(stage, 1)
    stage.ui.recruitHud:invite(answer)
    stage:after(12, function()
        service:systemLine(api.ERR_GUILD_INVITE_S:format(answer.name))
    end)
end)

add("notices", "recruitHelper", function(stage)
    client(stage, false)
    local service = campaign(stage, 2)
    service:join()
    local answer = contact(stage, 1)
    -- Whether or not the player passes it, a recruiter takes care of it.
    stage:after(14, function()
        answer.state, answer.by, answer.shared = "taken", stage.guests[1], true
        answer.changed = clock(stage)
        answer.shut = nil
    end)
end)

add("notices", "recruitLast", function(stage)
    client(stage, true)
    local service = campaign(stage)
    service:join()
    service.campaign.people[stage.guests[1]].left = clock(stage)
    contact(stage, 1, { state = "written", by = me(stage) })
    stage.ui.recruitHud:leave()
    stage:after(10, function()
        stage.ui.recruitHud.card.leaving = nil
        service.askUntil = stage.core.platform:time() + 120
    end)
end)

add("scenes", "recruitStyle", function(stage)
    client(stage, false)
    campaign(stage, 3)
    stage.ui:refreshFloating()
    stage.ui.recruitHud:join()
end)

add("scenes", "recruitPage", function(stage)
    client(stage, true)
    -- The first member leads the invented guild: this one writes the texts too.
    function stage.core.policy.displayDirects()
        return true
    end
    stage.core.policy.displayModerates = stage.core.policy.displayDirects
    Cases.recruitingPage(stage)
    Cases.recruitingPast(stage)
    Cases.recruitingYields(stage)
    stage:openPage("recruiting")
end)
