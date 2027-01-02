local _, addon = ...
-- What Gilda › Raid di gilda has to show, for the mouse and for the joystick: the roster
-- chosen, who is in it and who asks, the evening when most are there or the date already
-- set, and the same things in words.
local L, Widgets = addon.L, addon.Widgets
local Roster, Week, Words, Date = addon.RaidRoster, addon.RosterWeek, addon.CalendarWords, addon.CalendarDate
local Squads, colors = addon.Squads, addon.Theme.colors
local text, display = L.roster, Widgets.display
local Page = {}
addon.RosterPage = Page

-- What a page shows ------------------------------------------------------------------

local function find(list, wanted)
    for _, entry in ipairs(list) do
        if entry.roster.id == wanted or entry.roster.content == wanted then
            return entry
        end
    end
end

-- The roster to show: the one asked for, by its id or by its raid, the one of the next
-- raid of the player, or the first one. Another officer may close the one asked for
-- while its page is open.
local function chosen(list, dates, wanted)
    local asked = wanted and find(list, wanted)
    if asked or Squads.raids[wanted or ""] then
        return asked
    end
    local first = list[1]
    for _, date in ipairs(dates) do
        local entry = date.roster and find(list, date.roster.id)
        if entry and entry.standing == first.standing then
            return entry
        end
    end
    return first
end

-- The next date of a roster or, without one, of a raid.
local function dateOf(dates, roster, raid)
    for _, date in ipairs(dates) do
        if roster and date.roster == roster or not roster and raid and date.raid == raid then
            return date
        end
    end
end

-- With which other roster most are, on an evening.
local function elsewhere(evening)
    local counts, name, most = {}, nil, 0
    for _, state in pairs(evening.states) do
        if state.state == "busy" then
            counts[state.name] = (counts[state.name] or 0) + 1
            if counts[state.name] > most or counts[state.name] == most and state.name < name then
                name, most = state.name, counts[state.name]
            end
        end
    end
    return name, most
end

--- choice = { wanted, day, again, list, dates }: a roster or a raid, the evening chosen,
--- whether the evenings are shown also with a date, and the rosters and the dates when they
--- were read already. Returns
---   list, dates, roster, standing, raid, date   what the page is about
---   rows, now, later                            who is in, who asks, who has to wait
---   week, today, mine, own, role                the player: evenings, days with a seat,
---                                               what is missing, the role in play
---   byDay, best, evening                        the evenings, without a date
---   found                                       who can enter (GoalsEntry), with one
---   edits                                       whether the player decides
function Page.read(core, at, choice)
    local service, me = core.raidRoster, core.character
    local shown = { rows = {}, now = {}, later = {} }
    shown.list, shown.dates = choice.list or service:list(), choice.dates or service:dates(at)
    shown.edits = service:decides(nil, true)
    local next
    for _, date in ipairs(shown.dates) do
        next = next or date.raid and date or nil
    end
    local entry = chosen(shown.list, shown.dates, choice.wanted)
    local roster = entry and entry.roster
    shown.roster, shown.standing = roster, entry and entry.standing or "out"
    if roster then
        shown.raid = roster.content ~= "dungeon" and roster.content or nil
    else
        shown.raid = Squads.raids[choice.wanted] and choice.wanted or next and next.raid or nil
    end
    shown.date = dateOf(shown.dates, roster, shown.raid)
    shown.today, shown.week = Week.today(at), service:week(me)
    local roles = service:ownRoles()
    shown.role = roles ~= "" and roles:sub(1, 1) or nil
    local taken
    taken, shown.mine = service:taken(roster, shown.dates, at)
    if roster then
        local asking
        shown.rows, asking = service:rows(roster)
        if shown.edits then
            shown.now, shown.later = service:proposals(roster, asking)
        end
        shown.own = shown.standing ~= "in" and service:entrance(roster, me) or nil
        if not shown.date or choice.again then
            local byDay, best =
                Week.evenings(shown.rows, roster.seats, shown.today, Roster.length(roster), taken, at)
            shown.byDay, shown.best = byDay, best
            shown.evening = byDay[choice.day] or best[1]
        end
    end
    if shown.date and not shown.byDay then
        shown.found = addon.GoalsEntry.read(core, shown.date, shown.rows, at)
    end
    return shown
end

--- Everybody whose equipment the page wants to know: the player, who comes to the date
--- and who asks for a place.
function Page.guids(core, shown, team)
    local guids = { core.character }
    for _, guid in ipairs(team and team.guids or {}) do
        guids[#guids + 1] = guid
    end
    for _, list in ipairs({ shown.now, shown.later }) do
        for _, row in ipairs(list) do
            guids[#guids + 1] = row.guid
        end
    end
    return guids
end

--- Asks, in the background, for the profiles that never arrived or are old.
function Page.request(core, shown)
    local guids = {}
    for _, list in ipairs({ shown.rows, shown.now, shown.later }) do
        for _, row in ipairs(list) do
            guids[#guids + 1] = row.ready and row.guid or nil
        end
    end
    core.profiles:requestOld(guids)
end

-- In words ------------------------------------------------------------------------------

function Page.contentName(core, content)
    if content == "dungeon" then
        return text.dungeon
    end
    return display(addon.DungeonCatalogue.name(core.platform, content) or "")
end

--- "sab 23", or "oggi".
function Page.shortDay(day, today)
    if day == today then
        return text.today
    end
    local _, _, number, _, _, weekday = Date.parts(day * Date.day)
    return ("%s %d"):format(L.calendarWeekdays[weekday]:lower(), number)
end

--- "sabato 23".
function Page.longDay(day)
    local _, _, number, _, _, weekday = Date.parts(day * Date.day)
    return ("%s %d"):format(L.calendarWeekdayNames[weekday], number)
end

local function at(forms, half)
    local hour = Week.hour(half)
    return forms[(hour == "1" or hour == "1:30") and 2 or 1]:format(hour)
end

--- "dalle 21 alle 24".
function Page.hours(from, till)
    return text.from:format(Week.hour(from)) .. " " .. at(text.till, till)
end

--- The seats and who leads: "10 posti · lo guidano Muzio e Aurelia".
function Page.about(core, roster)
    local names = {}
    for _, guid in ipairs(roster.leads) do
        local member = core.roster.members[guid]
        names[#names + 1] = member and Widgets.memberName(member) or nil
    end
    local leads = names[1] and text.leads[#names == 1 and 1 or 2]:format(Words.list(names)) or nil
    return addon.joined(text.line:format(Roster.capacity(roster)), leads)
end

-- "l’80%", "il 70%".
local function share(percent)
    local elided = percent == 8 or percent == 11 or percent >= 80 and percent < 90
    return text.share[elided and 2 or 1]:format(percent)
end

--- Why a member cannot come in yet, for who decides, and its color.
function Page.entrance(core, roster, row)
    local found, words = row.entrance, text.entrance
    local lack = found.lacks[1]
    if lack == "level" then
        return words.level:format(row.level), colors.goldTitle
    elseif lack == "access" then
        local _, done, total = addon.EntryShare.opens(core, row.guid, roster.content)
        return words.access:format(done, total), colors.goldTitle
    elseif lack == "gear" then
        return words.gear:format(found.percent, share(found.enough)), colors.goldTitle
    elseif found.unknown[1] then
        return found.unknown[1] == "access" and words.unknownAccess or words.unknownGear, colors.muted
    end
    return words.ready, colors.successText
end

--- What the player still misses, nil when nothing that is known.
function Page.lacks(core, roster, own)
    local lack = own and own.lacks[1]
    if lack == "level" then
        return text.lacks.level:format(core.roster.members[core.character].level or 0)
    elseif lack == "access" then
        local _, done, total = addon.EntryShare.opens(core, core.character, roster.content)
        return text.lacks.access:format(done, total)
    elseif lack == "gear" then
        return text.lacks.gear:format(own.percent, share(own.enough))
    end
end

--- When a member is free: "ven, sab 21-24, dom 22-24", "non l’ha detto".
function Page.nights(week, today)
    local names, others, said = {}, {}, false
    for day = today, today + Week.days - 1 do
        local state, from, till = Week.read(week, day)
        said = said or state ~= "unsaid"
        if state == "can" or state == "usual" then
            local name = Page.shortDay(day, today):match("^%S+")
            if from ~= week.from or till ~= week.till then
                others[#others + 1] = text.span:format(name, Week.hour(from), Week.hour(till))
            else
                names[#names + 1] = name
            end
        end
    end
    if names[1] then
        local usual = text.span:format(table.concat(names, ", "), Week.hour(week.from), Week.hour(week.till))
        table.insert(others, 1, usual)
    elseif not others[1] then
        return said and text.states.no or text.states.unsaid
    end
    return table.concat(others, ", ")
end

--- The one thing to know of a member on an evening, and its color.
function Page.state(found, raid)
    local words = text.states
    if found.state == "busy" then
        return words.busy:format(display(found.name)), addon.Theme.chipStyles.sky[3]
    elseif found.state == "lock" then
        return addon.GoalsEntry.line(raid, { state = "busy", til = found.til })
    elseif found.state == "from" then
        return text.from:format(Week.hour(found.hour)), colors.goldTitle
    elseif found.state == "until" then
        return at(text.untilHour, found.hour), colors.goldTitle
    end
    local tone = found.state == "can" and colors.successText
        or found.state == "usual" and colors.goldTitle
        or colors.muted
    return words[found.state], tone
end

--- "Mancano 1 Tank e 1 DPS".
function Page.lacking(lacks)
    local people, total = Words.people(lacks)
    if total == 0 then
        return Words.sentence(L.goalsSeatsFull)
    end
    return (total == 1 and L.calendarMissingOne or L.calendarMissing):format(people)
end

--- "8 possono", "nessuno può".
function Page.can(total)
    return total == 0 and text.nobodyCan or Widgets.counted(text.can, total)
end

--- "sabato 23: 8 possono, 2 «di solito», 6 sono con The Barrow Deeps".
function Page.summary(evening)
    local words = Page.can(evening.total)
    if evening.usual > 0 then
        words = words .. Widgets.counted(text.usually, evening.usual)
    end
    local name, count = elsewhere(evening)
    if count > 0 then
        name = display(name)
        words = words
            .. (count == 1 and text.elsewhere[1]:format(name) or text.elsewhere[2]:format(count, name))
    end
    return text.summary:format(Page.longDay(evening.day), words)
end

--- How a roster stands, for its tab: its next date and how the player is in it.
function Page.card(entry, dates, now)
    local date = dateOf(dates, entry.roster)
    local status = text.status[entry.standing]
    if entry.standing == "out" and entry.roster.state ~= "o" then
        status = text.closed
    end
    return date and Words.shortMoment(date.event.start, now) or text.noDate, status, date ~= nil
end

-- What is done ---------------------------------------------------------------------------

--- Any member of the guild, to add to a roster or to take away.
function Page.pick(core, picker, roster, done)
    local service, rows = core.raidRoster, {}
    for guid, member in pairs(core.roster.members) do
        if member.target then
            local standing = service:standing(roster, guid)
            rows[#rows + 1] = {
                id = guid,
                name = member.target,
                detail = standing == "in" and text.remove or standing == "out" and text.add or text.asks,
            }
        end
    end
    picker:open(text.edit, function(query)
        return (addon.NameCatalog.results(rows, query))
    end, function(row)
        local inside = service:standing(roster, row.id) == "in"
        done(Page.decide(core, roster, { { guid = row.id } }, not inside))
    end)
end

--- Lets members in with the role they play, or sets them aside.
function Page.decide(core, roster, rows, inside)
    local wanted = {}
    for index, row in ipairs(rows) do
        local roles = row.roles or Roster.rolesOf(core.profiles:memberProfile(row.guid))
        wanted[index] = { guid = row.guid, role = roles ~= "" and roles:sub(1, 1) or nil }
    end
    return core.raidRoster:decide(roster.id, wanted, inside)
end

--- Those among the proposals that «Accetta i pronti» lets in.
function Page.ready(roster, now)
    local rows = {}
    for _, row in ipairs(Roster.measures(roster) and now or {}) do
        if row.entrance.state == "ready" then
            rows[#rows + 1] = row
        end
    end
    return rows
end

--- What the form of the calendar starts from, for an evening of a roster.
function Page.plan(roster, evening, now)
    return {
        roster = roster.id,
        content = roster.content,
        title = roster.name,
        seats = roster.seats,
        start = evening and Week.moment(evening.day, evening.start, now) or nil,
        day = evening and evening.day * Date.day or nil,
    }
end

--- New events of a raid: they belong to the roster they were made for or, when more than
--- one has that raid, to the one `picker` asks for.
function Page.assign(core, picker, keys, raid, wanted)
    local service, rows = core.raidRoster, {}
    local function link(id)
        for _, key in ipairs(keys) do
            service:link(key, id)
        end
    end
    if wanted then
        link(wanted)
        return
    end
    for _, entry in ipairs(raid and service:decides() and service:list() or {}) do
        if entry.roster.content == raid then
            rows[#rows + 1] = {
                id = entry.roster.id,
                name = entry.roster.name,
                detail = text.whichDetail:format(#(service:rows(entry.roster))),
            }
        end
    end
    if #rows > 1 then
        picker:open(text.which, function(query)
            return (addon.NameCatalog.results(rows, query))
        end, function(row)
            link(row.id)
        end)
    end
end
