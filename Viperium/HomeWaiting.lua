local _, addon = ...
-- What waits for the player, on top of Panoramica: an event to answer, better
-- pieces already in the bags, a new version. One line each, and none when there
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

local function identity(row)
    return row.item.identity or tostring(row.item.id)
end

--- The better pieces already in the bags ({ slot, item }), while there is one
--- the player has not been shown yet.
function Waiting.pieces(core)
    local service, member = core.upgrades, core.roster.members[core.character]
    if not service or not member or core.profiles.equipmentComparisonPending then
        return {}
    end
    service:loadoutOwned(member)
    local rows, seen = addon.OwnedGear.toWear(service), {}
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

--- The lines to show: { icon, title, meta, button, primary, page, target, open }.
--- `open` is called when the player follows one.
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
