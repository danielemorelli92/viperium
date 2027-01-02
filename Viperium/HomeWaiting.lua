local _, addon = ...
-- What waits for the player, on top of Panoramica: an event to answer, the soft
-- reserves of a raid to choose, who asks to come into a roster, the own evenings of
-- the week, better pieces already in the bags, a new version. One line each, and none when there
-- is nothing to do.
local L, Event, Words = addon.L, addon.CalendarEvent, addon.CalendarWords
local display = addon.Widgets.display
local Waiting = {}
addon.HomeWaiting = Waiting

-- An event asks for its answer in the days just before it, so that a weekly one
-- comes up once a week.
Waiting.days = 14
local daySeconds = addon.CalendarDate.day

-- Who answered with one character is not asked again on the others.
local function answered(core, record)
    if record.responses[core.character] then
        return true
    end
    for guid in pairs(core.guild.members or {}) do
        if record.responses[guid] then
            return true
        end
    end
    return false
end

--- The next event the player may answer and has not: its record and its key.
function Waiting.event(core, at)
    local members = core.roster.members
    local own, found, foundKey = members[core.character], nil, nil
    for key, record in pairs(own and core.calendar:data() or {}) do
        local event = record.current
        local start = event.start
        if
            not event.cancelled
            and start > at
            and start < at + Waiting.days * daySeconds
            and event.cutoff >= at
            and members[event.owner]
            and Event.eligible(event, own.level)
            and (not found or start < found.current.start or (start == found.current.start and key < foundKey))
            and not answered(core, record)
        then
            found, foundKey = record, key
        end
    end
    return found, foundKey
end

--- The next raid the player comes to without a soft reserve that counts, while
--- one can choose: its record, its key and its rules. Who took fewer than allowed
--- did it on purpose.
function Waiting.reserves(core, at)
    local Reserves, found, foundKey, foundRules = addon.RaidReserves, nil, nil, nil
    for key, record in pairs(core.calendar:data() or {}) do
        local event = record.current
        if
            event.kind == "raid"
            and record.loot
            and not event.cancelled
            and event.start > at
            and event.start < at + Waiting.days * daySeconds
            and (not found or event.start < found.current.start or (event.start == found.current.start and key < foundKey))
            and Reserves.enrolled(record, core.character)
        then
            local rules = Reserves.rules(record, at)
            if rules.count > 0 and not rules.closed then
                local own = Reserves.read(core, record, at).byGuid[core.character]
                if own and own.valid == 0 then
                    found, foundKey, foundRules = record, key, rules
                end
            end
        end
    end
    return found, foundKey, foundRules
end

-- "sab 23 gen 21:00 · fino alle 20:45", with the day when it is another one.
local function choosingTime(start, closes, at)
    local text, moment = L.raidReady, Words.shortMoment(start, at)
    if not closes then
        return moment
    elseif Words.day(closes) == Words.day(start) then
        return text.untilHour:format(moment, Words.hour(closes))
    end
    return text.untilDay:format(moment, Words.nearMoment(closes, at))
end

local function identity(row)
    return row.item.identity or tostring(row.item.id)
end

--- The better pieces already in the bags (OwnedGear.toWear), while there is one
--- the player has not been shown yet.
function Waiting.pieces(core)
    local rows, seen = addon.OwnedGear.toWear(core), {}
    local shown = core.settings.shownPieces
    for _, name in ipairs(type(shown) == "table" and shown[core.character] or {}) do
        seen[name] = true
    end
    for _, row in ipairs(rows) do
        if not seen[identity(row)] then
            return rows
        end
    end
    return {}
end

--- The player goes to look at them: only another piece brings the line back.
function Waiting.shown(core, rows)
    local settings, names = core.settings, {}
    for index, row in ipairs(rows) do
        names[index] = identity(row)
    end
    settings.shownPieces = type(settings.shownPieces) == "table" and settings.shownPieces or {}
    settings.shownPieces[core.character] = names
end

--- The first roster with members who ask to come in and could, for who decides; how
--- many they are.
function Waiting.proposals(core)
    local service = core.raidRoster
    if not service:decides(nil, true) then
        return nil
    end
    for _, entry in ipairs(service:list()) do
        local now = #(service:proposals(entry.roster))
        if now > 0 then
            return entry.roster, now
        end
    end
end

--- Whether the usual evenings of the player wait for a word on this week: only of who is
--- in a roster, or asks to be.
function Waiting.week(core, at)
    local service, Week = core.raidRoster, addon.RosterWeek
    local first, week = service:list()[1], service:week(core.character)
    return first ~= nil and first.standing ~= "out" and week.usual > 0 and Week.waits(week, Week.today(at))
end

-- What the rosters wait for.
local function rosterRows(core, at, list)
    local words = L.roster.home
    local roster, count = Waiting.proposals(core)
    if roster then
        list[#list + 1] = {
            icon = "members",
            title = count == 1 and words.proposals[1]:format(display(roster.name))
                or words.proposals[2]:format(display(roster.name), count),
            button = words.see,
            page = "goals",
            target = roster.id,
        }
    end
    if Waiting.week(core, at) then
        local service = core.raidRoster
        local today = addon.RosterWeek.today(at)
        list[#list + 1] = {
            icon = "check",
            title = words.week,
            meta = addon.RosterPage.nights(service:week(core.character), today),
            button = words.confirm,
            page = "goals",
            run = function()
                return service:confirm()
            end,
        }
    end
end

--- The lines to show: { icon, title, meta, button, primary, page, target, open }.
--- `open` is called when the player follows one; `run` is what the button does in place,
--- and the line leads to the page.
function Waiting.list(core, at)
    local list = {}
    local record, key = Waiting.event(core, at)
    if record then
        local event = record.current
        list[#list + 1] = {
            icon = "calendar",
            title = L.homeEvent:format(display(event.title), Words.shortMoment(event.start, at)),
            meta = Words.missing(event, core.calendar:seating(record, at), at),
            button = L.calendarReply,
            primary = true,
            page = "calendar",
            target = key,
        }
    end
    local raid, raidKey, rules = Waiting.reserves(core, at)
    if raid then
        local name = addon.DungeonCatalogue.name(core.platform, rules.raid) or raid.current.title
        list[#list + 1] = {
            icon = "dungeon",
            title = (rules.count == 1 and L.raidReady.waitingOne or L.raidReady.waiting):format(
                display(name)
            ),
            meta = choosingTime(raid.current.start, rules.closes, at),
            button = L.raidReady.choose,
            primary = record == nil,
            page = "calendar",
            target = { reserves = raidKey },
        }
    end
    rosterRows(core, at, list)
    local pieces = Waiting.pieces(core)
    local first = pieces[1]
    if first then
        list[#list + 1] = {
            icon = "upgrades",
            title = #pieces == 1 and L.homePiece or L.homePieces:format(#pieces),
            button = L.homeSee,
            page = "upgrades",
            target = { slot = first.slot, id = first.item.id, link = first.item.link },
            open = function()
                Waiting.shown(core, pieces)
            end,
        }
    end
    local latest = core.release.latest
    if latest and latest.code > core.release.current.code then
        list[#list + 1] = {
            icon = "notifications",
            title = L.homeRelease:format(latest.text),
            meta = L.homeReleaseHow,
        }
    end
    return list
end
